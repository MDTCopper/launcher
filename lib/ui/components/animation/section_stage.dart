import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:flutter/material.dart';

/// 页内分项舞台：自带现造 `enter / exit` 控制器与退场队列，内部自动注册 [StageScope]
///
/// 使用方式：把分项子树（带上区分分项的 [Key]）放进 [child]，内部卡片用 [StageItem] 标好槽位即可：
/// - 首次挂载默认 `enter = 1.0`，完全放行给外层路由舞台（不干扰页面首入）
/// - 分项切换时为新段现造 `enter (0 → 1)`，旧段原树挪进退场队列并挂独立 `exit (1 → 0)` 淡出；
///   半途被快速连切打断时**不强行停掉旧段的 `enter`**，让 `enter` 保持惯性、`exit` 独立淡出，
///   消除定格真空期与曲线方向硬切跳帧
/// - 通过条目私有的 [GlobalKey] 在同一帧内把旧段原位迁移到 `Positioned` 覆盖层，
///   避免旧段卸载重挂（不重跑 `initState` / 不重扫磁盘）
/// - 支持任意多层嵌套（二次分项舞台自动挂接上层舞台父链）
class SectionStage extends StatefulWidget {
  const SectionStage({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.exitDuration = const Duration(milliseconds: 140),
    this.exitCurve = Curves.easeOutQuad,
    this.intervals = StageTimeline.section,
    this.slideOffset = const Offset(0, 0.018),
    this.slidePixels = const Offset(0, 18),
    this.exitOffset = Offset.zero,
    this.exitPixels = Offset.zero,
    this.parentSlotOffset = 0,
    this.animateHeight = true,
    this.animateInitial = false,
  });

  /// 当前激活的分项内容；切换分项时需改变 [Key] 或类型以触发舞台切换
  final Widget child;

  /// 新段入场总时长
  final Duration duration;

  /// 旧段淡出总时长（默认 132ms ≈ 240ms × 0.55，退清不拖尾）
  final Duration exitDuration;

  /// 旧段退场透明度曲线（默认 `easeOutQuad`：配合接力起跑窗顺滑退清，避免与新段重叠产生双影闪动）
  final Curve exitCurve;

  /// 槽位时间轴预设（默认渐近衰减，支持任意多元素）
  final StageTimeline intervals;

  /// 新段各槽位默认比例入场偏移（兼容旧比例位移）
  final Offset slideOffset;

  /// 新段各槽位默认逻辑像素入场偏移（不受卡片 / 行高度差异影响）
  final Offset slidePixels;

  /// 旧段退场时的整体比例附加偏移（默认原地淡出，不抢视觉）
  final Offset exitOffset;

  /// 旧段退场时的整体逻辑像素偏移（与 [slidePixels] 成对使用，支持按页签方向左/右滑出）
  final Offset exitPixels;

  /// 向上传递到外层路由舞台的槽位偏移（本分项区排在页头 / 工具栏之后时指定）
  final int parentSlotOffset;

  /// 是否用 [AnimatedSize] 随新段高度平滑过渡
  final bool animateHeight;

  /// 首次挂载时是否立即播放入场动画；默认 false（首入交由外层路由舞台驱动）
  final bool animateInitial;

  @override
  State<SectionStage> createState() => _SectionStageState();
}

/// 单条活跃 / 退场中的分项条目，独享自己的进出控制器与入场方向快照
class _SectionEntry {
  _SectionEntry({
    required this.child,
    required this.enterController,
    required this.slideOffset,
    required this.slidePixels,
  });

  /// 内部迁移键：从主槽迁入 `Positioned` 退场层时复用同一棵 Element 树，不触发 remount
  final GlobalKey contentKey = GlobalKey();

  Widget child;
  final AnimationController enterController;

  /// 入场方向快照：快速反向连切时，旧条目继续沿原方向走完惯性、绝不中途反折
  final Offset slideOffset;
  final Offset slidePixels;

  AnimationController? exitController;
  CurvedAnimation? exitCurved;
  CurvedAnimation? exitMoveCurved;
  Animation<double>? exitOpacity;
  Animation<Offset>? exitSlide;
  Animation<Offset>? exitTranslate;
  bool disposed = false;

  void dispose() {
    if (disposed) return;
    disposed = true;
    enterController.dispose();
    exitCurved?.dispose();
    exitMoveCurved?.dispose();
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
      slideOffset: widget.slideOffset,
      slidePixels: widget.slidePixels,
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
      slideOffset: widget.slideOffset,
      slidePixels: widget.slidePixels,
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

  /// 将当前分项移入退场队列：不停止其 `enterController`，独立启动 `exitController`
  void _moveCurrentToOutgoing() {
    final outgoing = _currentEntry;
    if (outgoing.enterController.value <= 0.01) {
      outgoing.dispose();
      return;
    }

    final enterProgress = outgoing.enterController.value;
    final isShortExit = enterProgress < _shortExitThreshold;
    final exitDuration = isShortExit ? _shortExitDuration : widget.exitDuration;

    final exitController = AnimationController(
      vsync: this,
      duration: exitDuration,
    );
    final exitCurved = CurvedAnimation(
      parent: exitController,
      curve: widget.exitCurve,
    );
    final exitMoveCurved = CurvedAnimation(
      parent: exitController,
      curve: Curves.easeOutQuad,
    );
    outgoing.exitController = exitController;
    outgoing.exitCurved = exitCurved;
    outgoing.exitMoveCurved = exitMoveCurved;
    outgoing.exitOpacity = ReverseAnimation(exitCurved);
    // 半途被打断的旧段本身仍在沿 enter 轴移动：按其已完成比例收敛额外退场位移，
    // 防止 enter 惯性与 exit 位移同向叠加造成突然 2 倍加速
    if (!isShortExit) {
      final motionScale = enterProgress >= 0.99
          ? 1.0
          : (enterProgress * enterProgress).clamp(0.0, 1.0);
      if (widget.exitPixels != Offset.zero) {
        outgoing.exitTranslate = Tween<Offset>(
          begin: Offset.zero,
          end: widget.exitPixels * motionScale,
        ).animate(exitMoveCurved);
      } else if (widget.exitOffset != Offset.zero) {
        outgoing.exitSlide = Tween<Offset>(
          begin: Offset.zero,
          end: widget.exitOffset * motionScale,
        ).animate(exitMoveCurved);
      }
    }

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
    // 退场旧段在下（先绘），当前新段在上（后绘），避免退场残影反压在正在入场的新内容上方；
    // 关闭裁剪防止高段切矮段时旧段下缘被硬切一刀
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

  /// 条目本体：挂私有 [GlobalKey] + [StageScope]，迁移进退场覆盖层时不卸载子树
  Widget _buildScopedEntry(_SectionEntry entry) {
    return KeyedSubtree(
      key: entry.contentKey,
      child: StageScope(
        timeline: entry.enterController,
        intervals: widget.intervals,
        slideOffset: entry.slideOffset,
        slidePixels: entry.slidePixels,
        parentSlotOffset: widget.parentSlotOffset,
        child: entry.child,
      ),
    );
  }

  /// 退场覆盖层：不占尺寸、屏蔽事件，按独立 `exit` 轴平滑淡出
  Widget _buildOutgoingEntry(_SectionEntry outgoing) {
    Widget content = _buildScopedEntry(outgoing);
    if (outgoing.exitTranslate != null) {
      content = StageTranslateTransition(
        offset: outgoing.exitTranslate!,
        child: content,
      );
    } else if (outgoing.exitSlide != null) {
      content = SlideTransition(position: outgoing.exitSlide!, child: content);
    }
    return Positioned(
      key: ObjectKey(outgoing),
      left: 0,
      top: 0,
      right: 0,
      child: IgnorePointer(
        child: FadeTransition(opacity: outgoing.exitOpacity!, child: content),
      ),
    );
  }
}
