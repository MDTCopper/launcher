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
    this.stageId,
    this.duration = const Duration(milliseconds: 610),
    this.exitDuration = const Duration(milliseconds: 275),
    this.intervals = StageTimeline.section,
    this.direction = StageDirection.vertical,
    this.parentSlotOffset = 0,
    this.animateHeight = false,
    this.clipContent = false,
    this.animateInitial = false,
  });

  /// 页内常规分项 / 目录 / 筛选舞台（「柔和推入」：入 610ms / 退 275ms=45%）
  factory SectionStage.section({
    Key? key,
    Object? stageId,
    required Widget child,
    StageDirection direction = StageDirection.vertical,
    StageTimeline intervals = StageTimeline.section,
    int parentSlotOffset = 0,
    bool animateHeight = false,
    bool clipContent = false,
    bool animateInitial = false,
  }) {
    return SectionStage(
      key: key,
      stageId: stageId,
      direction: direction,
      intervals: intervals,
      parentSlotOffset: parentSlotOffset,
      animateHeight: animateHeight,
      clipContent: clipContent,
      animateInitial: animateInitial,
      duration: const Duration(milliseconds: 610),
      exitDuration: const Duration(milliseconds: 275),
      child: child,
    );
  }

  /// 集合视图形态切换舞台（卡片 ↔ 列表，无明确方向默认走「中心缩放」：入 610ms / 退 275ms）
  factory SectionStage.view({
    Key? key,
    Object? stageId,
    required Widget child,
    StageDirection direction = StageDirection.none,
    StageTimeline intervals = StageTimeline.section,
    int parentSlotOffset = 0,
    bool animateHeight = false,
    bool clipContent = false,
    bool animateInitial = false,
  }) {
    return SectionStage(
      key: key,
      stageId: stageId,
      direction: direction,
      intervals: intervals,
      parentSlotOffset: parentSlotOffset,
      animateHeight: animateHeight,
      clipContent: clipContent,
      animateInitial: animateInitial,
      duration: const Duration(milliseconds: 610),
      exitDuration: const Duration(milliseconds: 275),
      child: child,
    );
  }

  /// 当前激活的分项内容；建议同时传 [stageId]，未传时以 [child] 的 Key / 类型变化判定切换
  final Widget child;

  /// 显式切换语义标识：变化即触发舞台进退场切换，调用点无需手包 `KeyedSubtree`
  final Object? stageId;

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

  /// 是否用 [AnimatedSize] 随新段高度平滑过渡（默认 false，保留阴影与边缘滑出不被裁剪）
  final bool animateHeight;

  /// 是否裁剪超出容器边界的退场内容（默认 false，避免削断卡片阴影与滑移轨迹）
  final bool clipContent;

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
  double? snapshotHeight;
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

  /// 纵向切换默认错峰倍率：温和收敛纵向波浪，同时保留清晰可见的逐卡错峰层次
  static const double defaultVerticalStaggerScale = 0.80;

  /// 极短残影阈值：新段尚未明显浮出即被切走时，用更短时间迅速收掉
  static const double _shortExitThreshold = 0.15;
  static const Duration _shortExitDuration = Duration(milliseconds: 60);

  late _SectionEntry _currentEntry;
  final List<_SectionEntry> _outgoingEntries = <_SectionEntry>[];
  bool _motionEnabled = true;

  Widget _wrapChild(Widget child, Object? stageId) =>
      stageId == null ? child : KeyedSubtree(key: ValueKey(stageId), child: child);

  @override
  void initState() {
    super.initState();
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.animateInitial ? 0.0 : 1.0,
    );
    _currentEntry = _SectionEntry(
      child: _wrapChild(widget.child, widget.stageId),
      enterController: controller,
      direction: widget.direction,
    );
    if (widget.animateInitial) {
      _currentEntry.enterController.forward(from: 0.0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = cuStageMotionEnabled(context);
    if (_motionEnabled == enabled) return;
    _motionEnabled = enabled;
    if (!enabled) {
      _currentEntry.enterController.value = 1.0;
      for (final entry in _outgoingEntries) {
        entry.dispose();
      }
      _outgoingEntries.clear();
    }
  }

  @override
  void didUpdateWidget(covariant SectionStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wrappedChild = _wrapChild(widget.child, widget.stageId);
    final switched = widget.stageId != null
        ? widget.stageId != oldWidget.stageId
        : !Widget.canUpdate(wrappedChild, _currentEntry.child);
    if (!switched) {
      _currentEntry.child = wrappedChild;
      return;
    }

    if (!_motionEnabled) {
      // 关闭动画时直接原地切清：不建退场队列、首帧即就位
      _currentEntry.dispose();
      for (final entry in _outgoingEntries) {
        entry.dispose();
      }
      _outgoingEntries.clear();
      _currentEntry = _SectionEntry(
        child: wrappedChild,
        enterController: AnimationController(
          vsync: this,
          duration: widget.duration,
          value: 1.0,
        ),
        direction: widget.direction,
      );
      return;
    }

    _moveCurrentToOutgoing();
    final nextController = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 0.0,
    );
    _currentEntry = _SectionEntry(
      child: wrappedChild,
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
    final renderBox = context.findRenderObject();
    if (renderBox is RenderBox && renderBox.hasSize) {
      outgoing.snapshotHeight = renderBox.size.height;
    }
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

  double? get _preservedOutgoingHeight {
    if (_outgoingEntries.isEmpty) return null;
    double? maxH;
    for (final entry in _outgoingEntries) {
      final h = entry.snapshotHeight;
      if (h != null && (maxH == null || h > maxH)) {
        maxH = h;
      }
    }
    return maxH;
  }

  @override
  Widget build(BuildContext context) {
    // 退场旧段在下（先绘），当前新段在上（后绘）；默认关闭裁剪避免削断卡片阴影与滑移轨迹
    // 当高内容切向矮内容时，在退场完成前维持旧高度，避免退场子树底部被立刻截断消失
    final preservedHeight = _motionEnabled ? _preservedOutgoingHeight : null;
    Widget stack = Stack(
      alignment: Alignment.topCenter,
      clipBehavior: widget.clipContent ? Clip.hardEdge : Clip.none,
      children: [
        for (final outgoing in _outgoingEntries) _buildOutgoingEntry(outgoing),
        _buildScopedEntry(_currentEntry),
      ],
    );
    if (preservedHeight != null) {
      stack = ConstrainedBox(
        constraints: BoxConstraints(minHeight: preservedHeight),
        child: stack,
      );
    }

    final content = widget.clipContent ? ClipRect(child: stack) : stack;
    if (!widget.animateHeight || !_motionEnabled) return content;
    return AnimatedSize(
      duration: widget.duration,
      curve: StageCurves.enterMotion,
      alignment: Alignment.topCenter,
      clipBehavior: widget.clipContent ? Clip.hardEdge : Clip.none,
      child: content,
    );
  }

  /// 条目本体：挂私有 [GlobalKey] + [StageScope]，纯透传时钟与方向指挥，零外层动画组件
  Widget _buildScopedEntry(_SectionEntry entry) {
    final effectiveIntervals = entry.direction.isVerticalDominant
        ? widget.intervals.scaledStagger(_SectionStageState.defaultVerticalStaggerScale)
        : widget.intervals;
    return KeyedSubtree(
      key: entry.contentKey,
      child: StageScope(
        timeline: entry.enterController,
        overlayTimeline: entry.exitController,
        intervals: effectiveIntervals,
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
