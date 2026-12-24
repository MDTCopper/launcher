import 'package:flutter/material.dart';

/// 路由转场语义：平级入口切换走纵向轻景深，子页下钻走横向克制视差
enum CuTransitionKind { rootSwitch, pushDrill }

/// 舞台标准动效曲线集（「柔和推入」：标准减速入场、60% 早显影、加速离场、85% 淡出）
abstract final class StageCurves {
  /// 入场位移 / 缩放曲线：标准减速，舒展稳落
  static const Curve enterMotion = Curves.easeOutCubic;

  /// 入场显影曲线：在槽位前 60% 内完成显影，避免后段半透明发虚
  static const Curve enterOpacity = Interval(
    0.0,
    0.60,
    curve: Curves.easeOutCubic,
  );

  /// 退场 / 被覆盖位移曲线：加速离场、干脆利落
  static const Curve exitMotion = Curves.easeInCubic;

  /// 退场 / 被覆盖淡出曲线：在槽位前 85% 内退清透明度
  static const Curve exitOpacity = Interval(
    0.0,
    0.85,
    curve: Curves.easeInCubic,
  );

  /// 上层弹出时下层回露曲线：与入场一致的标准减速
  static const Curve revealMotion = enterMotion;
}

/// 动画中枢降级判定：系统或应用关闭动画时跳过舞台过渡
bool cuStageMotionEnabled(BuildContext context) =>
    !MediaQuery.disableAnimationsOf(context);

/// 舞台空间大方向指挥（与 [StageTimeline] 对偶的纯值对象，不含控制器也不绘制动画）
///
/// 舞台只通过它向子级下达「入场从哪边来 / 退场往哪边去」的方向指令；
/// 具体走多少像素、配什么曲线、是否叠缩放或忽略方向，全部由各 [StageItem] 预设自行解读
@immutable
class StageDirection {
  const StageDirection({
    this.enter = Offset.zero,
    this.exit = Offset.zero,
  });

  /// 无位移指令（原地「中心缩放」：排序 / 视图切换等无明确方向替换）
  static const StageDirection none = StageDirection();

  /// 路由下钻（柔和推入：入场 1.0×=128px、退场 -0.5625×=-72px）
  static const StageDirection drill = StageDirection(
    enter: Offset(1.0, 0),
    exit: Offset(-0.5625, 0),
  );

  /// 根路由切换 / 纵向柔和推入：下方浮入 128px、向上退让 72px
  static const StageDirection vertical = StageDirection(
    enter: Offset(0, 1.0),
    exit: Offset(0, -0.5625),
  );

  /// 从上方落入、向下退去
  static const StageDirection fromTop = StageDirection(
    enter: Offset(0, -1.0),
    exit: Offset(0, 0.5625),
  );

  /// 向右推进（如切到右侧分类页签）：新段从右滑入 128px、旧段向左滑出 72px
  static const StageDirection fromRight = StageDirection(
    enter: Offset(1.0, 0),
    exit: Offset(-0.5625, 0),
  );

  /// 向左回退（如切到左侧分类页签）：新段从左滑入 128px、旧段向右滑出 72px
  static const StageDirection fromLeft = StageDirection(
    enter: Offset(-1.0, 0),
    exit: Offset(0.5625, 0),
  );

  /// 按前进 / 回退布尔值快速取水平切换方向（适合页签 / 步骤切换）
  static StageDirection horizontal({required bool forward}) =>
      forward ? fromRight : fromLeft;

  /// 按前进方向与轴向统一生成切换指令：横向走左/右，纵向走下/上
  static StageDirection step({
    required bool forward,
    required bool horizontal,
  }) {
    if (horizontal) return StageDirection.horizontal(forward: forward);
    return forward ? vertical : fromTop;
  }

  /// 入场起始方向向量（乘以 Item 预设的基准位移像素得出真实偏移）
  final Offset enter;

  /// 退场 / 被覆盖去向向量
  final Offset exit;

  /// 是否包含有效方向指令
  bool get isZero => enter == Offset.zero && exit == Offset.zero;

  /// 是否以纵向为主轴（如上下切换、目录切换）
  bool get isVerticalDominant =>
      enter.dy.abs() > enter.dx.abs() || exit.dy.abs() > exit.dx.abs();

  /// 缩放整组方向强度（如微调某层舞台偏轻或偏重）
  StageDirection scaled(double factor) =>
      StageDirection(enter: enter * factor, exit: exit * factor);

  @override
  bool operator ==(Object other) =>
      other is StageDirection && other.enter == enter && other.exit == exit;

  @override
  int get hashCode => Object.hash(enter, exit);
}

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
    this.enterCurve = StageCurves.enterMotion,
    this.popExitEndStart = 1.0,
    this.popExitStep = 0.03,
    this.popExitSpan = 0.28,
    this.coverExitStep = 0.03,
    this.coverExitSpan = 0.24,
    this.coverExitMaxEnd = 0.42,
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
    this.enterCurve = StageCurves.enterMotion,
    this.popExitEndStart = 1.0,
    this.popExitStep = 0.16,
    this.popExitSpan = 0.28,
    this.coverExitStep = 0.14,
    this.coverExitSpan = 0.24,
    this.coverExitMaxEnd = 0.40,
    this.revealEndStart = 0.74,
    this.revealStep = 0.28,
    this.revealSpan = 0.40,
  }) : _slotStep = 0,
       _maxSlots = 4,
       _staggerBudget = staggerBudget,
       _halfPoint = halfPoint;

  /// 路由转场预设总时长（与 [CuPageRoute] 及动态背景切页动画共用同一真源）
  static const Duration routeDuration = Duration(milliseconds: 610);

  /// 路由转场预设（「柔和推入」：总时长 610ms｜退场 0~45% 弱错峰 20% 统一离场｜入场 25~100% 强错峰 50% 舒展铺开）
  static const StageTimeline route = StageTimeline.asymptotic(
    slotStart: 0.25,
    staggerBudget: 0.375,
    slotSpan: 0.375,
    halfPoint: 2.2,
    popExitEndStart: 1.0,
    popExitStep: 0.09,
    popExitSpan: 0.36,
    coverExitStep: 0.09,
    coverExitSpan: 0.36,
    coverExitMaxEnd: 0.45,
    revealEndStart: 0.75,
    revealStep: 0.375,
    revealSpan: 0.375,
  );

  /// 页内分项 & 多元素集合预设（起跑 12%、错峰 34%、跨度 46%，保证页内切换层次清晰）
  static const StageTimeline section = StageTimeline.asymptotic(
    slotStart: 0.12,
    staggerBudget: 0.34,
    slotSpan: 0.46,
    halfPoint: 2.2,
    coverExitStep: 0.18,
    coverExitSpan: 0.78,
    coverExitMaxEnd: 1.0,
  );

  /// 按 [factor] 缩放错峰预算（如纵向场景温和收敛至 `0.60x`）
  StageTimeline scaledStagger(double factor) {
    final safeFactor = factor.clamp(0.0, 1.5);
    if (_staggerBudget == null) {
      return StageTimeline.linear(
        slotStart: slotStart,
        slotStep: _slotStep * safeFactor,
        slotSpan: slotSpan,
        maxSlots: _maxSlots,
        enterCurve: enterCurve,
        popExitEndStart: popExitEndStart,
        popExitStep: popExitStep * safeFactor,
        popExitSpan: popExitSpan,
        coverExitStep: coverExitStep * safeFactor,
        coverExitSpan: coverExitSpan,
        coverExitMaxEnd: coverExitMaxEnd,
        revealEndStart: revealEndStart,
        revealStep: revealStep * safeFactor,
        revealSpan: revealSpan,
      );
    }
    return StageTimeline.asymptotic(
      slotStart: slotStart,
      staggerBudget: _staggerBudget * safeFactor,
      slotSpan: slotSpan,
      halfPoint: _halfPoint!,
      enterCurve: enterCurve,
      popExitEndStart: popExitEndStart,
      popExitStep: popExitStep * safeFactor,
      popExitSpan: popExitSpan,
      coverExitStep: coverExitStep * safeFactor,
      coverExitSpan: coverExitSpan,
      coverExitMaxEnd: coverExitMaxEnd,
      revealEndStart: revealEndStart,
      revealStep: revealStep * safeFactor,
      revealSpan: revealSpan,
    );
  }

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
  final double coverExitMaxEnd;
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

  /// 被新页覆盖退场 / 分项退场（overlayTimeline 0 → 1）区间
  Interval coverExit(int slot, {Curve curve = Curves.easeInCubic}) {
    final double begin;
    if (_staggerBudget != null) {
      final maxBegin = (coverExitMaxEnd - coverExitSpan).clamp(0.0, 0.8);
      begin = (coverExitStep * _asymptoticRatio(slot)).clamp(0.0, maxBegin);
    } else {
      final clamped = slot.clamp(0, _maxSlots);
      begin = (clamped * coverExitStep).clamp(0.0, 0.12);
    }
    final end = (begin + coverExitSpan).clamp(begin + 0.1, coverExitMaxEnd);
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
      other.coverExitMaxEnd == coverExitMaxEnd &&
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
    coverExitMaxEnd,
    revealEndStart,
    revealStep,
    revealSpan,
  );
}

/// 单层舞台作用域快照：只持本层时钟、节拍与方向指挥，并通过 [parent] 串起任意多层父舞台链
@immutable
class StageData {
  /// 舞台链推荐深度上限（route + fold + data + view = 4 层）；超出时调试期告警
  static const int maxChainDepth = 4;

  const StageData({
    required this.timeline,
    required this.intervals,
    this.direction = StageDirection.none,
    this.slideOffset = Offset.zero,
    this.overlayTimeline,
    this.coverExitOffset = Offset.zero,
    this.reverseOnTimelineDismiss = false,
    this.parentSlotOffset = 0,
    this.parent,
  });

  /// 本层主时间轴（0 → 1 入场；路由层同时负责 1 → 0 弹出退场）
  final Animation<double> timeline;

  /// 本层覆盖 / 退场次轴（路由被覆盖 & 回露，或 `SectionStage` 独立退场 0 → 1）
  final Animation<double>? overlayTimeline;

  /// 本层槽位时间轴指挥
  final StageTimeline intervals;

  /// 本层空间大方向指挥（由各 `StageItem` 预设自行解读位移幅度与形态）
  final StageDirection direction;

  /// 兼容旧比例偏移调用方的默认入场位移
  final Offset slideOffset;

  /// 兼容旧比例偏移调用方的默认退场位移
  final Offset coverExitOffset;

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
      other.direction == direction &&
      other.slideOffset == slideOffset &&
      other.coverExitOffset == coverExitOffset &&
      other.reverseOnTimelineDismiss == reverseOnTimelineDismiss &&
      other.parentSlotOffset == parentSlotOffset &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(
    timeline,
    overlayTimeline,
    intervals,
    direction,
    slideOffset,
    coverExitOffset,
    reverseOnTimelineDismiss,
    parentSlotOffset,
    parent,
  );
}

/// 统一舞台作用域载体：纯「指挥台」，只分发时钟 + [StageTimeline] + [StageDirection]，自身不画任何动画
///
/// - 路由层用 [StageScope.route]（新舞台起点，[inheritParent] 为 false）
/// - 页内分项用 [SectionStage]（自带 `enter / exit` 控制器并内部注册本组件，[inheritParent] 为 true）
/// - 自定义驱动源可直接传自己的 [timeline] 给本组件
class StageScope extends StatelessWidget {
  const StageScope({
    super.key,
    required this.timeline,
    required this.child,
    this.overlayTimeline,
    this.intervals = StageTimeline.section,
    this.direction = StageDirection.vertical,
    this.slideOffset = const Offset(0, 0.045),
    this.coverExitOffset = Offset.zero,
    this.reverseOnTimelineDismiss = false,
    this.parentSlotOffset = 0,
    this.inheritParent = true,
  });

  /// 路由总舞台入口：接管路由 [animation] 与 [secondaryAnimation]，开启独立舞台链
  ///
  /// [transitionKind] 决定本页入场 / 自身弹出的方向；[coverTransitionKind] 决定本页被
  /// 上层路由覆盖退场 / 上层弹出回露的方向（未传时默认跟随 [transitionKind]），避免
  /// 根路由压入子页时错误沿纵向退场。
  factory StageScope.route({
    Key? key,
    required Animation<double> animation,
    required Animation<double> secondaryAnimation,
    required CuTransitionKind transitionKind,
    CuTransitionKind? coverTransitionKind,
    required Widget child,
  }) {
    final effectiveCoverKind = coverTransitionKind ?? transitionKind;
    final enterBase = switch (transitionKind) {
      CuTransitionKind.rootSwitch => StageDirection.vertical,
      CuTransitionKind.pushDrill => StageDirection.drill,
    };
    final coverBase = switch (effectiveCoverKind) {
      CuTransitionKind.rootSwitch => StageDirection.vertical,
      CuTransitionKind.pushDrill => StageDirection.drill,
    };
    final direction = StageDirection(
      enter: enterBase.enter,
      exit: coverBase.exit,
    );
    final enterOffset = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, 0.056),
      CuTransitionKind.pushDrill => const Offset(0.060, 0),
    };
    final coverOffset = switch (effectiveCoverKind) {
      CuTransitionKind.rootSwitch => const Offset(0, -0.044),
      CuTransitionKind.pushDrill => const Offset(-0.048, 0),
    };
    return StageScope(
      key: key,
      timeline: animation,
      overlayTimeline: secondaryAnimation,
      intervals: StageTimeline.route,
      direction: direction,
      slideOffset: enterOffset,
      coverExitOffset: coverOffset,
      reverseOnTimelineDismiss: true,
      inheritParent: false,
      child: child,
    );
  }

  final Animation<double> timeline;
  final Animation<double>? overlayTimeline;
  final StageTimeline intervals;
  final StageDirection direction;
  final Offset slideOffset;
  final Offset coverExitOffset;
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
        direction: direction,
        slideOffset: slideOffset,
        coverExitOffset: coverExitOffset,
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
