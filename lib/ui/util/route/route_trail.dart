import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:copper_launcher/ui/components/animation/stage_scope.dart'
    show CuTransitionKind;

/// 页面回写到顶栏的那部分内容
///
/// [suffix] 拼在本页路由段后面，[sections] 是页内分项，按顺序追加在本页路由段之后；
/// 都不是路由，页内分项只做展示
/// 顶栏段内切换菜单的一项（用于窄屏钻入分段后直接切换同页其他分段）
@immutable
class PageTopBarSectionOption {
  const PageTopBarSectionOption({
    required this.label,
    this.icon,
    this.selected = false,
    this.onSelected,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  bool operator ==(Object other) {
    return other is PageTopBarSectionOption &&
        other.label == label &&
        other.icon == icon &&
        other.selected == selected;
  }

  @override
  int get hashCode => Object.hash(label, icon, selected);
}

@immutable
class PageTopBarTrail {
  const PageTopBarTrail({
    this.suffix,
    this.sections = const [],
    this.onBack,
    this.sectionOptions = const [],
  });

  final String? suffix;
  final List<String> sections;
  final VoidCallback? onBack;
  final List<PageTopBarSectionOption> sectionOptions;

  @override
  bool operator ==(Object other) {
    return other is PageTopBarTrail &&
        other.suffix == suffix &&
        listEquals(other.sections, sections) &&
        other.onBack == onBack &&
        listEquals(other.sectionOptions, sectionOptions);
  }

  @override
  int get hashCode => Object.hash(
    suffix,
    Object.hashAll(sections),
    onBack,
    Object.hashAll(sectionOptions),
  );
}

/// 单个路由的顶栏回写通道
///
/// 由壳在 pageBuilder 里按路由创建，页面通过 [PageTopBar] 写；壳监听变化重建顶栏
class PageTopBarController extends ValueNotifier<PageTopBarTrail> {
  PageTopBarController() : super(const PageTopBarTrail());

  bool _disposed = false;

  void setSuffix(String? suffix) {
    if (_disposed || value.suffix == suffix) return;
    value = PageTopBarTrail(
      suffix: suffix,
      sections: value.sections,
      onBack: value.onBack,
      sectionOptions: value.sectionOptions,
    );
  }

  void setSections(List<String> sections) {
    if (_disposed || listEquals(value.sections, sections)) return;
    value = PageTopBarTrail(
      suffix: value.suffix,
      sections: sections,
      onBack: value.onBack,
      sectionOptions: value.sectionOptions,
    );
  }

  void setBackHandler(VoidCallback? onBack) {
    if (_disposed || value.onBack == onBack) return;
    value = PageTopBarTrail(
      suffix: value.suffix,
      sections: value.sections,
      onBack: onBack,
      sectionOptions: value.sectionOptions,
    );
  }

  void setSectionOptions(List<PageTopBarSectionOption> options) {
    if (_disposed || listEquals(value.sectionOptions, options)) return;
    value = PageTopBarTrail(
      suffix: value.suffix,
      sections: value.sections,
      onBack: value.onBack,
      sectionOptions: options,
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}

/// 把单个路由的回写通道挂到页面树上
class PageTopBarScope extends InheritedWidget {
  const PageTopBarScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final PageTopBarController controller;

  @override
  bool updateShouldNotify(covariant PageTopBarScope oldWidget) =>
      oldWidget.controller != controller;
}

/// 页面改顶栏的入口
///
/// 页面只能改自己那一段：后缀与页内分项；改不了前面的路由层级，也不能越权修改别页
class PageTopBar {
  const PageTopBar._(this._controller);

  final PageTopBarController _controller;

  static PageTopBar of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PageTopBarScope>();
    assert(scope != null, '当前页面不在可回写顶栏的路由里');
    return PageTopBar._(scope!.controller);
  }

  /// 本页路由段的后缀，如版本 tag / 模组名；传 null 清掉
  void setSuffix(String? suffix) => _controller.setSuffix(suffix);

  /// 本页路由段之后追加的页内分项，只展示、不参与路由跳转
  void setSections(List<String> sections) => _controller.setSections(sections);

  /// 注册页内返回拦截（用于窄屏页内钻取退回上级分项）；传 null 解除拦截
  void setBackHandler(VoidCallback? onBack) =>
      _controller.setBackHandler(onBack);

  /// 注册顶栏段内切换菜单（用于窄屏钻入分段后直接切换同页其他分段）；传空解除
  void setSectionOptions(List<PageTopBarSectionOption> options) =>
      _controller.setSectionOptions(options);

  static PageTopBar? maybeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PageTopBarScope>();
    return scope == null ? null : PageTopBar._(scope.controller);
  }
}

/// 栈里一条路由的展示信息
@immutable
class RouteTrailEntry {
  const RouteTrailEntry({
    required this.route,
    required this.label,
    this.suffix,
    this.sections = const [],
  });

  final PageRoute<dynamic> route;

  /// 路由表里的段名
  final String label;

  /// 动态后缀，页面回写优先，push 时 arguments 里的 title 兜底
  final String? suffix;

  /// 页内分项
  final List<String> sections;

  /// 顶栏里显示的整段文字
  String get displayLabel =>
      suffix == null || suffix!.isEmpty ? label : '$label - $suffix';
}

/// 面包屑的一段
sealed class BreadcrumbSegment {
  const BreadcrumbSegment(this.label);

  final String label;
}

/// 路由段：对应栈里的一条路由，可以点回那一层
class RouteBreadcrumb extends BreadcrumbSegment {
  const RouteBreadcrumb(
    super.label, {
    required this.route,
    required this.isCurrent,
  });

  final PageRoute<dynamic> route;
  final bool isCurrent;
}

/// 页内分项：用方框标出来，不可点
class InPageBreadcrumb extends BreadcrumbSegment {
  const InPageBreadcrumb(super.label);
}

/// 把路由栈展开成面包屑：每条路由一个路由段，后面跟它自己的页内分项
List<BreadcrumbSegment> buildBreadcrumb(List<RouteTrailEntry> entries) {
  final segments = <BreadcrumbSegment>[];
  for (var index = 0; index < entries.length; index++) {
    final entry = entries[index];
    segments.add(
      RouteBreadcrumb(
        entry.displayLabel,
        route: entry.route,
        isCurrent: index == entries.length - 1,
      ),
    );
    for (final section in entry.sections) {
      segments.add(InPageBreadcrumb(section));
    }
  }
  return segments;
}

/// 路由统一入场 / 退场时间轴作用域（薄包装 [StageScope.route]）
///
/// 由 [CuPageRoute] 注入页面树；页内元素（如 [StageItem] / 看板卡 / 启动区）同时绑定
/// 路由的 [animation]（入场 & 弹出退场）与 [secondaryAnimation]（被覆盖退场 & 返回回露），
/// 让整页与页内元素共享同一根时钟、绝不脱节也不闪烁
class PageEntranceScope extends StatelessWidget {
  const PageEntranceScope({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.transitionKind,
    this.coverTransitionKind,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final CuTransitionKind transitionKind;
  final CuTransitionKind? coverTransitionKind;
  final Widget child;

  /// 旧线性槽位常量（已由 [StageTimeline.route] 渐近预设替代，保留作兼容）
  @Deprecated('使用 StageTimeline.route')
  static const double slotStart = 0.32;
  @Deprecated('使用 StageTimeline.route')
  static const double slotStep = 0.055;
  @Deprecated('使用 StageTimeline.route')
  static const double slotSpan = 0.42;
  @Deprecated('使用 StageTimeline.route')
  static const int maxStaggerSlots = 4;

  @Deprecated('使用 StageScope.maybeOf')
  static StageData? maybeOf(BuildContext context) =>
      StageScope.maybeOf(context);

  @Deprecated('使用 StageTimeline.route.enter')
  static Interval enterIntervalForSlot(
    int slot, {
    Curve curve = Curves.easeOutCubic,
  }) => StageTimeline.route.enter(slot, curve: curve);

  @Deprecated('使用 StageTimeline.route.popExit')
  static Interval popExitIntervalForSlot(
    int slot, {
    Curve curve = Curves.easeOutCubic,
  }) => StageTimeline.route.popExit(slot, curve: curve);

  @Deprecated('使用 StageTimeline.route.coverExit')
  static Interval coverExitIntervalForSlot(
    int slot, {
    Curve curve = Curves.easeInCubic,
  }) => StageTimeline.route.coverExit(slot, curve: curve);

  @Deprecated('使用 StageTimeline.route.reveal')
  static Interval revealIntervalForSlot(
    int slot, {
    Curve curve = Curves.easeInCubic,
  }) => StageTimeline.route.reveal(slot, curve: curve);

  @Deprecated('使用 StageDirection')
  Offset defaultSlideOffset({double magnitude = 0.028}) {
    return switch (transitionKind) {
      CuTransitionKind.rootSwitch => Offset(0, magnitude),
      CuTransitionKind.pushDrill => Offset(magnitude, 0),
    };
  }

  @Deprecated('使用 StageDirection')
  Offset defaultCoverExitOffset({double magnitude = 0.024}) {
    return switch (transitionKind) {
      CuTransitionKind.rootSwitch => Offset(0, -magnitude),
      CuTransitionKind.pushDrill => Offset(-magnitude, 0),
    };
  }

  @override
  Widget build(BuildContext context) {
    return StageScope.route(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      transitionKind: transitionKind,
      coverTransitionKind: coverTransitionKind,
      child: child,
    );
  }
}

/// 内层导航栈用的页面路由：带一条顶栏回写通道与统一转场时间轴
///
/// 保持 `opaque: true`：转场期间双页同台完成清场与浮现，结束后立即把下层旧页 offstage，
/// 既防止旧页内容残留压在底下，也避免下层继续消耗渲染资源；常驻流光与网格背景位于外层壳中不受影响
class CuPageRoute extends PageRouteBuilder<dynamic> {
  CuPageRoute({
    required RouteSettings super.settings,
    required this.trailController,
    required super.pageBuilder,
    required super.transitionsBuilder,
    this.transitionKind = CuTransitionKind.pushDrill,
    ValueNotifier<CuTransitionKind>? coverTransitionKind,
    super.transitionDuration = StageTimeline.routeDuration,
    super.reverseTransitionDuration = StageTimeline.routeDuration,
    super.opaque = true,
  }) : coverTransitionKind =
           coverTransitionKind ?? ValueNotifier<CuTransitionKind>(transitionKind);

  final PageTopBarController trailController;
  final CuTransitionKind transitionKind;

  /// 覆盖在当前路由之上的下一条路由转场类型：
  /// 例如根路由压入子页时切换为 [CuTransitionKind.pushDrill]，让本页横向退场与回露
  final ValueNotifier<CuTransitionKind> coverTransitionKind;

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute is CuPageRoute) {
      coverTransitionKind.value = nextRoute.transitionKind;
    }
  }

  @override
  void dispose() {
    trailController.dispose();
    coverTransitionKind.dispose();
    super.dispose();
  }

  /// 全屏吞掉页面空白点击
  ///
  /// PageRoute 的透明 ModalBarrier 在 dismissible=false 时收到点击会播
  /// `SystemSoundType.alert`（Windows 上就是系统提示音）；页内空白区若没有
  /// 可点面接住点击，就会一直下传到这里响一声。统一在本路由最外层包一层
  /// 不透明命中层，让空白点击被页面自己吃掉；按钮 / 列表 / 滚动等子级手势
  /// 在竞技场里优先获胜，不影响正常交互
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      ),
    );
  }
}
