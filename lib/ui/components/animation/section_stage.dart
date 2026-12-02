import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:flutter/material.dart';

/// 页内分项舞台：纯粹的控制器提供者 + 退场队列管理器，自身**不包任何动画组件**
///
/// 职责边界：
/// - 舞台只负责「指挥」：为每次切段现造独立的 `enter / exit` 控制器，并把
///   [intervals]（时间节拍）与 [direction]（大方向指令）通过 [StageScope] 广播下去
/// - 全部入场与退场表演（淡入淡出、像素位移、景深缩放、槽位波纹、自定义曲线）
///   100% 由子树内的各个 [StageItem] 自行解读并执行
/// - 首次挂载默认 `enter = 1.0`，完全放行给外层路由舞台（不干扰页面首入）
/// - 半途快速连切时不停止旧段的 `enterController`，独立启动 `exitController` 并注入
///   `StageScope.overlayTimeline`，由 `StageItem` 的 `StageMotion` 处处连续接管；
///   旧段通过私有 [GlobalKey] 原位迁移进 `Positioned` 退场层，绝不卸载重挂子树
class SectionStage extends StatefulWidget {
  const SectionStage({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 380),
    this.exitDuration = const Duration(milliseconds: 240),
    this.intervals = StageTimeline.section,
    this.direction = StageDirection.vertical,
    this.parentSlotOffset = 0,
    this.animateHeight = true,
    this.animateInitial = false,
  });

  /// 当前激活的分项内容；切换分项时需改变 [Key] 或类型以触发舞台切换
  final Widget child;

  /// 新段入场总时长
  final Duration duration;

  /// 旧段退场总时长（通过 `StageScope.overlayTimeline` 交由子级 `StageItem` 按槽位退清）
  final Duration exitDuration;

  /// 槽位时间轴指挥（默认渐近衰减接力窗，入场与退场对称错峰）
  final StageTimeline intervals;

  /// 空间大方向指挥（如横向切分类 / 纵向切排序与视图 / 原地淡入）
  final StageDirection direction;

  /// 向上传递到外层路由舞台的槽位偏移（本分项区排在页头 / 工具栏之后时指定）
  final int parentSlotOffset;

  /// 是否用 [AnimatedSize] 随新段高度平滑过渡
  final bool animateHeight;

  /// 首次挂载时是否立即播放入场动画；默认 false（首入交由外层路由舞台驱动）
  final bool animateInitial;

  @override
  State<SectionStage> createState() => _SectionStageState();
}

/// 单条活跃 / 退场中的分项条目，独享自己的进出控制器与方向快照
class _SectionEntry {
  _SectionEntry({
    required this.child,
    required this.enterController,
    required this.direction,
  });

  /// 内部迁移键：从主槽迁入 `Positioned` 退场层时复用同一棵 Element 树，不触发 remount
  final GlobalKey contentKey = GlobalKey();

  Widget child;
  final AnimationController enterController;

  /// 本条目的方向指令快照：入场方向创建时锁定，退场方向在切走那一刻按新切换方向写入
  StageDirection direction;

  AnimationController? exitController;
  bool disposed = false;

  void dispose() {
    if (disposed) return;
    disposed = true;
    enterController.dispose();
    exitController?.dispose();
  }
}

class _SectionStageState extends State<SectionStage>
    with TickerProviderStateMixin {
  /// 极端狂点时同时保留的最大退场层数，超出时立刻清理最老一层
  static const int _maxOutgoingEntries = 3;

  /// 极短残影阈值：新段尚未明显浮出即被切走时，用更短时间迅速收掉
  static const double _shortExitThreshold = 0.15;
  static const Duration _shortExitDuration = Duration(milliseconds: 60);

  late _SectionEntry _currentEntry;
  final List<_SectionEntry> _outgoingEntries = <_SectionEntry>[];

  @override
  void initState() {
    super.initState();
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.animateInitial ? 0.0 : 1.0,
    );
    _currentEntry = _SectionEntry(
      child: widget.child,
      enterController: controller,
      direction: widget.direction,
    );
    if (widget.animateInitial) {
      _currentEntry.enterController.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant SectionStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (Widget.canUpdate(widget.child, _currentEntry.child)) {
      _currentEntry.child = widget.child;
      return;
    }

    _moveCurrentToOutgoing();
    final nextController = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 0.0,
    );
    _currentEntry = _SectionEntry(
      child: widget.child,
      enterController: nextController,
      direction: widget.direction,
    );
    nextController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _currentEntry.dispose();
    for (final entry in _outgoingEntries) {
      entry.dispose();
    }
    _outgoingEntries.clear();
    super.dispose();
  }

  /// 将当前分项移入退场队列：不停止 `enterController`，把独立 `exitController` 注入 `StageScope`
  void _moveCurrentToOutgoing() {
    final outgoing = _currentEntry;
    final enterProgress = outgoing.enterController.value;
    if (enterProgress <= 0.01) {
      outgoing.dispose();
      return;
    }

    final isShortExit = enterProgress < _shortExitThreshold;
    final exitDuration = isShortExit ? _shortExitDuration : widget.exitDuration;
    final exitController = AnimationController(
      vsync: this,
      duration: exitDuration,
    );
    outgoing.exitController = exitController;

    // 保留旧条目创建时的 enter 方向（不反折半途入场惯性），
    // exit 方向取本次切换指令并按入场完成度收敛，防止半途打断时同向叠加加速
    final exitScale = isShortExit
        ? 0.0
        : (enterProgress >= 0.99
              ? 1.0
              : (enterProgress * enterProgress).clamp(0.0, 1.0));
    outgoing.direction = StageDirection(
      enter: outgoing.direction.enter,
      exit: widget.direction.exit * exitScale,
    );

    exitController.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      if (outgoing.disposed) return;
      _outgoingEntries.remove(outgoing);
      outgoing.dispose();
      if (mounted) setState(() {});
    });

    _outgoingEntries.add(outgoing);
    while (_outgoingEntries.length > _maxOutgoingEntries) {
      final oldest = _outgoingEntries.removeAt(0);
      oldest.dispose();
    }

    exitController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    // 退场旧段在下（先绘），当前新段在上（后绘）；关闭裁剪避免高段切矮段时退场底部被硬切
    final stack = Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        for (final outgoing in _outgoingEntries) _buildOutgoingEntry(outgoing),
        _buildScopedEntry(_currentEntry),
      ],
    );

    if (!widget.animateHeight) return stack;
    return AnimatedSize(
      duration: widget.duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: stack,
    );
  }

  /// 条目本体：挂私有 [GlobalKey] + [StageScope]，纯透传时钟与方向指挥，零外层动画组件
  Widget _buildScopedEntry(_SectionEntry entry) {
    return KeyedSubtree(
      key: entry.contentKey,
      child: StageScope(
        timeline: entry.enterController,
        overlayTimeline: entry.exitController,
        intervals: widget.intervals,
        direction: entry.direction,
        parentSlotOffset: widget.parentSlotOffset,
        child: entry.child,
      ),
    );
  }

  /// 退场占位层：不占尺寸、屏蔽交互，退场动画完全交由子级 [StageItem] 自行演出
  Widget _buildOutgoingEntry(_SectionEntry outgoing) {
    return Positioned(
      key: ObjectKey(outgoing),
      left: 0,
      top: 0,
      right: 0,
      child: IgnorePointer(child: _buildScopedEntry(outgoing)),
    );
  }
}
