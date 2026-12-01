import 'package:copper_launcher/ui/util/route/route_trail.dart'
    show CuTransitionKind;
import 'package:flutter/material.dart';

/// 舞台槽位时间轴配置：把「槽位序号」映射为动画进度上的 `[begin, end]` 区间
///
/// 两种步长模式：
/// - [StageTimeline.linear]：线性等步长，超出 [maxSlots] 按末槽夹住（路由转场使用，保既有探针数值）
/// - [StageTimeline.asymptotic]：渐近衰减步长，槽位再多起跑点也严格落在 `[slotStart, slotStart + staggerBudget)` 内，
///   前排层次清晰、后排收密成连贯水波，永不越界、永不硬撞墙（页内换段与大集合使用）
@immutable
class StageTimeline {
  /// 线性步长构造：用于固定几档槽位的路由入场 / 退场
  const StageTimeline.linear({
    required this.slotStart,
    required double slotStep,
    required this.slotSpan,
    required int maxSlots,
    this.enterCurve = Curves.easeOutCubic,
    this.popExitEndStart = 1.0,
    this.popExitStep = 0.03,
    this.popExitSpan = 0.28,
    this.coverExitStep = 0.03,
    this.coverExitSpan = 0.24,
    this.revealEndStart = 0.66,
    this.revealStep = 0.055,
    this.revealSpan = 0.42,
  }) : _slotStep = slotStep,
       _maxSlots = maxSlots,
       _staggerBudget = null,
       _halfPoint = null;

  /// 渐近衰减构造：适合路由转场、页内换段与任意数量元素的卡片网格 / 长列表
  ///
  /// 公式：`begin = slotStart + staggerBudget * (slot / (slot + halfPoint))`
  const StageTimeline.asymptotic({
    required this.slotStart,
    required double staggerBudget,
    required this.slotSpan,
    double halfPoint = 3.0,
    this.enterCurve = Curves.easeOutCubic,
    this.popExitEndStart = 1.0,
    this.popExitStep = 0.18,
    this.popExitSpan = 0.26,
    this.coverExitStep = 0.16,
    this.coverExitSpan = 0.24,
    this.revealEndStart = 0.78,
    this.revealStep = 0.32,
    this.revealSpan = 0.42,
  }) : _slotStep = 0,
       _maxSlots = 4,
       _staggerBudget = staggerBudget,
       _halfPoint = halfPoint;

  /// 路由转场预设（渐近错峰，支持任意槽位数量，1x 速度下首尾层次清晰、不撞硬墙）
  static const StageTimeline route = StageTimeline.asymptotic(
    slotStart: 0.20,
    staggerBudget: 0.42,
    slotSpan: 0.38,
    halfPoint: 3.5,
  );

  /// 页内分项 & 多元素集合预设：0~18% 留给旧段无遮挡退场接力，随后前排拉开错位、后排渐近收密永不越界
  static const StageTimeline section = StageTimeline.asymptotic(
    slotStart: 0.18,
    staggerBudget: 0.34,
    slotSpan: 0.48,
    halfPoint: 3.0,
  );

  final double slotStart;
  final double slotSpan;
  final Curve enterCurve;

  final double _slotStep;
  final int _maxSlots;
  final double? _staggerBudget;
  final double? _halfPoint;

  final double popExitEndStart;
  final double popExitStep;
  final double popExitSpan;
  final double coverExitStep;
  final double coverExitSpan;
  final double revealEndStart;
  final double revealStep;
  final double revealSpan;

  double _asymptoticRatio(int slot) {
    final safeSlot = slot < 0 ? 0 : slot;
    return safeSlot == 0 ? 0.0 : safeSlot / (safeSlot + _halfPoint!);
  }

  /// 正向入场（0 → 1）区间
  Interval enter(int slot, {Curve? curve}) {
    final safeSlot = slot < 0 ? 0 : slot;
    final double begin;
    if (_staggerBudget != null) {
      final maxBegin = (1.0 - slotSpan).clamp(0.0, 0.9);
      begin = (slotStart + _staggerBudget * _asymptoticRatio(safeSlot)).clamp(
        0.0,
        maxBegin,
      );
    } else {
      final clamped = safeSlot.clamp(0, _maxSlots);
      begin = (slotStart + clamped * _slotStep).clamp(0.0, 0.58);
    }
    final end = (begin + slotSpan).clamp(begin + 0.1, 1.0);
    return Interval(begin, end, curve: curve ?? enterCurve);
  }

  /// 弹出退场（1 → 0）区间（路由 pop 用）
  Interval popExit(int slot, {Curve curve = Curves.easeOutCubic}) {
    final double end;
    if (_staggerBudget != null) {
      final minEnd = (popExitSpan + 0.46).clamp(0.56, popExitEndStart);
      end = (popExitEndStart - popExitStep * _asymptoticRatio(slot)).clamp(
        minEnd,
        1.0,
      );
    } else {
      final clamped = slot.clamp(0, _maxSlots);
      end = (popExitEndStart - clamped * popExitStep).clamp(0.72, 1.0);
    }
    final begin = (end - popExitSpan).clamp(0.40, end - 0.1);
    return Interval(begin, end, curve: curve);
  }

  /// 被新页覆盖退场（overlayTimeline 0 → 1）区间
  Interval coverExit(int slot, {Curve curve = Curves.easeInCubic}) {
    final double begin;
    if (_staggerBudget != null) {
      final maxBegin = (0.42 - coverExitSpan).clamp(0.0, 0.24);
      begin = (coverExitStep * _asymptoticRatio(slot)).clamp(0.0, maxBegin);
    } else {
      final clamped = slot.clamp(0, _maxSlots);
      begin = (clamped * coverExitStep).clamp(0.0, 0.12);
    }
    final end = (begin + coverExitSpan).clamp(begin + 0.1, 0.42);
    return Interval(begin, end, curve: curve);
  }

  /// 下层页返回回露（overlayTimeline 1 → 0）区间
  Interval reveal(int slot, {Curve curve = Curves.easeInCubic}) {
    final double end;
    if (_staggerBudget != null) {
      final minEnd = (revealSpan + 0.02).clamp(0.32, revealEndStart);
      end = (revealEndStart - revealStep * _asymptoticRatio(slot)).clamp(
        minEnd,
        revealEndStart,
      );
    } else {
      final clamped = slot.clamp(0, _maxSlots);
      end = (revealEndStart - clamped * revealStep).clamp(0.42, 0.66);
    }
    final begin = (end - revealSpan).clamp(0.0, end - 0.1);
    return Interval(begin, end, curve: curve);
  }

  @override
  bool operator ==(Object other) =>
      other is StageTimeline &&
      other.slotStart == slotStart &&
      other.slotSpan == slotSpan &&
      other.enterCurve == enterCurve &&
      other._slotStep == _slotStep &&
      other._maxSlots == _maxSlots &&
      other._staggerBudget == _staggerBudget &&
      other._halfPoint == _halfPoint &&
      other.popExitEndStart == popExitEndStart &&
      other.popExitStep == popExitStep &&
      other.popExitSpan == popExitSpan &&
      other.coverExitStep == coverExitStep &&
      other.coverExitSpan == coverExitSpan &&
      other.revealEndStart == revealEndStart &&
      other.revealStep == revealStep &&
      other.revealSpan == revealSpan;

  @override
  int get hashCode => Object.hash(
    slotStart,
    slotSpan,
    enterCurve,
    _slotStep,
    _maxSlots,
    _staggerBudget,
    _halfPoint,
    popExitEndStart,
    popExitStep,
    popExitSpan,
    coverExitStep,
    coverExitSpan,
    revealEndStart,
    revealStep,
    revealSpan,
  );
}

/// 单层舞台作用域快照：只持本层时钟，并通过 [parent] 串起任意多层父舞台链
@immutable
class StageData {
  const StageData({
    required this.timeline,
    required this.intervals,
    required this.slideOffset,
    this.overlayTimeline,
    this.coverExitOffset = Offset.zero,
    this.slidePixels = Offset.zero,
    this.coverExitPixels = Offset.zero,
    this.reverseOnTimelineDismiss = false,
    this.parentSlotOffset = 0,
    this.parent,
  });

  /// 本层主时间轴（0 → 1 入场；路由层同时负责 1 → 0 弹出退场）
  final Animation<double> timeline;

  /// 本层覆盖次轴（仅路由层有：被新页覆盖 0 → 1 / 返回回露 1 → 0）
  final Animation<double>? overlayTimeline;

  /// 本层槽位区间表
  final StageTimeline intervals;

  /// 本层默认入场比例位移方向（兼容既有比例偏移调用方）
  final Offset slideOffset;

  /// 本层被覆盖退场的默认比例位移方向
  final Offset coverExitOffset;

  /// 本层默认入场逻辑像素位移（不受控件宽窄影响，全页动量一致）
  final Offset slidePixels;

  /// 本层被覆盖退场的默认逻辑像素位移
  final Offset coverExitPixels;

  /// [timeline] 反向（1 → 0）时是否走 [StageTimeline.popExit] 曲线
  final bool reverseOnTimelineDismiss;

  /// 向上传递到外层父舞台时附加的槽位偏移（让子舞台内部从 0 起跑、在外层路由里排在页头之后）
  final int parentSlotOffset;

  /// 外层父舞台；为空表示本层已是舞台链起点（如路由根层）
  final StageData? parent;

  /// 展开从最近层到最外层的整条作用域链
  List<StageData> toChain() {
    final chain = <StageData>[];
    StageData? cursor = this;
    while (cursor != null) {
      chain.add(cursor);
      cursor = cursor.parent;
    }
    return chain;
  }

  @override
  bool operator ==(Object other) =>
      other is StageData &&
      other.timeline == timeline &&
      other.overlayTimeline == overlayTimeline &&
      other.intervals == intervals &&
      other.slideOffset == slideOffset &&
      other.coverExitOffset == coverExitOffset &&
      other.slidePixels == slidePixels &&
      other.coverExitPixels == coverExitPixels &&
      other.reverseOnTimelineDismiss == reverseOnTimelineDismiss &&
      other.parentSlotOffset == parentSlotOffset &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(
    timeline,
    overlayTimeline,
    intervals,
    slideOffset,
    coverExitOffset,
    slidePixels,
    coverExitPixels,
    reverseOnTimelineDismiss,
    parentSlotOffset,
    parent,
  );
}

/// 统一舞台作用域载体：接收外部控制器，向上自动挂接父链并向下广播给所有 [StageItem]
///
/// 自身不创建控制器，只负责「把时钟注册为作用域」：
/// - 路由层用 [StageScope.route]（新舞台起点，[inheritParent] 为 false）
/// - 页内分项用 [SectionStage]（自带控制器并内部包好本组件，[inheritParent] 为 true）
/// - 自定义驱动源可直接传自己的 [timeline] 给本组件
class StageScope extends StatelessWidget {
  const StageScope({
    super.key,
    required this.timeline,
    required this.child,
    this.overlayTimeline,
    this.intervals = StageTimeline.section,
    this.slideOffset = const Offset(0, 0.018),
    this.coverExitOffset = Offset.zero,
    this.slidePixels = Offset.zero,
    this.coverExitPixels = Offset.zero,
    this.reverseOnTimelineDismiss = false,
    this.parentSlotOffset = 0,
    this.inheritParent = true,
  });

  /// 路由总舞台入口：接管路由 [animation] 与 [secondaryAnimation]，开启独立舞台链
  factory StageScope.route({
    Key? key,
    required Animation<double> animation,
    required Animation<double> secondaryAnimation,
    required CuTransitionKind transitionKind,
    required Widget child,
  }) {
    final enterOffset = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, 0.028),
      CuTransitionKind.pushDrill => const Offset(0.028, 0),
    };
    final coverOffset = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, -0.024),
      CuTransitionKind.pushDrill => const Offset(-0.024, 0),
    };
    final enterPixels = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, 24),
      CuTransitionKind.pushDrill => const Offset(38, 0),
    };
    final coverPixels = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, -18),
      CuTransitionKind.pushDrill => const Offset(-28, 0),
    };
    return StageScope(
      key: key,
      timeline: animation,
      overlayTimeline: secondaryAnimation,
      intervals: StageTimeline.route,
      slideOffset: enterOffset,
      coverExitOffset: coverOffset,
      slidePixels: enterPixels,
      coverExitPixels: coverPixels,
      reverseOnTimelineDismiss: true,
      inheritParent: false,
      child: child,
    );
  }

  final Animation<double> timeline;
  final Animation<double>? overlayTimeline;
  final StageTimeline intervals;
  final Offset slideOffset;
  final Offset coverExitOffset;
  final Offset slidePixels;
  final Offset coverExitPixels;
  final bool reverseOnTimelineDismiss;
  final int parentSlotOffset;
  final bool inheritParent;
  final Widget child;

  /// 读取树上最近的舞台作用域数据（O(1) 精确类型查找）
  static StageData? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_StageInherited>()?.data;
  }

  @override
  Widget build(BuildContext context) {
    final parent = inheritParent ? StageScope.maybeOf(context) : null;
    return _StageInherited(
      data: StageData(
        timeline: timeline,
        overlayTimeline: overlayTimeline,
        intervals: intervals,
        slideOffset: slideOffset,
        coverExitOffset: coverExitOffset,
        slidePixels: slidePixels,
        coverExitPixels: coverExitPixels,
        reverseOnTimelineDismiss: reverseOnTimelineDismiss,
        parentSlotOffset: parentSlotOffset,
        parent: parent,
      ),
      child: child,
    );
  }
}

/// 唯一底层 InheritedWidget，保证 `dependOnInheritedWidgetOfExactType` 恒 O(1) 命中最近一层
class _StageInherited extends InheritedWidget {
  const _StageInherited({required this.data, required super.child});

  final StageData data;

  @override
  bool updateShouldNotify(covariant _StageInherited oldWidget) =>
      oldWidget.data != data;
}
