import 'package:flutter/material.dart';

/// 路由转场语义：平级入口切换走纵向轻景深，子页下钻走横向克制视差
enum CuTransitionKind { rootSwitch, pushDrill }

/// 舞台标准动效曲线集：高初速起手、干脆衰减收尾、零过冲回弹
abstract final class StageCurves {
  /// 入场位移 / 缩放曲线（类 easeOutExpo）：前 20% 时间完成约 65% 行程，起手利落、收尾丝滑
  static const Curve enterMotion = Cubic(0.16, 1.0, 0.3, 1.0);

  /// 入场显影曲线：比位移略早显影，避免滑行中段半透明发虚
  static const Curve enterOpacity = Cubic(0.12, 0.85, 0.35, 1.0);

  /// 退场 / 被覆盖曲线：加速离场、不拖泥带水
  static const Curve exitMotion = Curves.easeInCubic;

  /// 上层弹出时下层回露曲线：与入场一致的利落衰减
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

  /// 无位移指令（纯原地淡入 / 缩放）
  static const StageDirection none = StageDirection();

  /// 路由下钻：右侧压入、向左退让；弹出逆向向右退清、返回从左侧回露
  static const StageDirection drill = StageDirection(
    enter: Offset(1.25, 0),
    exit: Offset(-0.90, 0),
  );

  /// 根路由切换 / 纵向轻浮：下方浮入、向上退让（排序 / 视图 / 目录 / 平级切换）
  static const StageDirection vertical = StageDirection(
    enter: Offset(0, 0.95),
    exit: Offset(0, -0.80),
  );

  /// 从上方落入、向下退去
  static const StageDirection fromTop = StageDirection(
    enter: Offset(0, -0.95),
    exit: Offset(0, 0.80),
  );

  /// 向右推进（如切到右侧分类页签）：新段从右滑入、旧段向左滑出
  static const StageDirection fromRight = StageDirection(
    enter: Offset(1.35, 0),
    exit: Offset(-1.10, 0),
  );

  /// 向左回退（如切到左侧分类页签）：新段从左滑入、旧段向右滑出
  static const StageDirection fromLeft = StageDirection(
    enter: Offset(-1.35, 0),
    exit: Offset(1.10, 0),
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
    this.revealEndStart = 0.72,
    this.revealStep = 0.28,
    this.revealSpan = 0.40,
  }) : _slotStep = 0,
       _maxSlots = 4,
       _staggerBudget = staggerBudget,
       _halfPoint = halfPoint;

  /// 路由转场预设（渐近错峰，10% 起跑窗立刻响应，首尾层次鲜明、不拖沓）
  static const StageTimeline route = StageTimeline.asymptotic(
    slotStart: 0.10,
    staggerBudget: 0.36,
    slotSpan: 0.44,
    halfPoint: 2.8,
  );

  /// 页内分项 & 多元素集合预设：
  /// - 退场由独立 `exitController` 驱动，满程 `[0, 1]` 按槽位错峰水波退清（先让肉眼看清退场位移）
  /// - 入场留出 0~12% 紧凑接力起跑窗，旧段刚推开即顺滑接棒，避免冷场发懒
  static const StageTimeline section = StageTimeline.asymptotic(
    slotStart: 0.12,
    staggerBudget: 0.28,
    slotSpan: 0.52,
    halfPoint: 2.5,
    coverExitStep: 0.22,
    coverExitSpan: 0.72,
    coverExitMaxEnd: 1.0,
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
    this.slideOffset = const Offset(0, 0.032),
    this.coverExitOffset = Offset.zero,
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
    final direction = switch (transitionKind) {
      CuTransitionKind.rootSwitch => StageDirection.vertical,
      CuTransitionKind.pushDrill => StageDirection.drill,
    };
    final enterOffset = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, 0.045),
      CuTransitionKind.pushDrill => const Offset(0.048, 0),
    };
    final coverOffset = switch (transitionKind) {
      CuTransitionKind.rootSwitch => const Offset(0, -0.036),
      CuTransitionKind.pushDrill => const Offset(-0.038, 0),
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
