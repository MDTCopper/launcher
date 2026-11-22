import 'package:copper_launcher/ui/page_framwork/page_switcher.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 主页面内容区的三档布局宽度形态
enum MainLayoutTier {
  /// 窄屏（竖屏 / 紧凑外壳）
  narrow,

  /// 标准横屏
  standard,

  /// 宽屏工作台
  wide,
}

/// 页内侧边栏停靠方向
enum MainRailSide { left, right }

/// 按窗口方向与当前页面可用宽判定三档布局形态
MainLayoutTier mainLayoutTierOf(
  BuildContext context,
  double maxWidth, {
  double wideBreakpoint = MainPageLayout.defaultWideBreakpoint,
}) {
  if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
    return MainLayoutTier.narrow;
  }
  if (maxWidth >= wideBreakpoint) return MainLayoutTier.wide;
  return MainLayoutTier.standard;
}

/// 页面主布局骨架：支持窄屏 / 标准 / 宽屏三态自适应，三态模式默认以左侧边栏为主
///
/// - 既有调用方（`MainPageLayout(page: ..., navigationRail: ...)`）保持原行为不变
/// - 传三态槽位（[narrowTopBar] / [standardTopBar] / [standardNavigationRail] /
///   [wideNavigationRail]）时，按 [MainLayoutTier] 硬切布局；主内容区始终落在稳定的
///   `Column` 槽位内，切窄屏 / 标准 / 宽屏时不卸载正文状态也不丢失滚动位置
class MainPageLayout extends StatelessWidget {
  /// 默认宽屏阈值（基于页面自身可用宽）
  static const double defaultWideBreakpoint = 840;

  final Widget? page;

  /// 按当前三档布局构建正文内容；与 [page] 二选一
  final Widget Function(BuildContext context, MainLayoutTier tier)? pageBuilder;

  /// 通用侧边栏（标准与宽屏共用；可被 [standardNavigationRail] / [wideNavigationRail] 覆盖）
  final Widget? navigationRail;

  /// 标准横屏侧边栏（通常较窄）；未传时回落 [navigationRail]
  final Widget? standardNavigationRail;

  /// 宽屏侧边栏；未传时回落 [navigationRail]
  final Widget? wideNavigationRail;

  /// 窄屏顶部条（侧栏收起后放页内分类/目录切换）
  final Widget? narrowTopBar;

  /// 标准横屏顶部条；传入且未传 [standardNavigationRail] 时自动转到顶部布局
  final Widget? standardTopBar;

  /// 侧边栏位置；三态模式默认在左侧，旧接口不传时保持右侧兼容既有页面
  final MainRailSide? railSide;

  /// 宽屏判定阈值
  final double wideBreakpoint;

  /// 是否用 [PageSwitcher] 包裹正文；页面自带切换动画或需硬切时可关掉
  final bool usePageSwitcher;

  /// 可选外层右缘覆盖层（例如贴在整页最右侧的独立自绘滚动条）
  final Widget? rightEdgeOverlay;

  const MainPageLayout({
    super.key,
    this.page,
    this.pageBuilder,
    this.navigationRail,
    this.standardNavigationRail,
    this.wideNavigationRail,
    this.narrowTopBar,
    this.standardTopBar,
    this.railSide,
    this.wideBreakpoint = defaultWideBreakpoint,
    this.usePageSwitcher = true,
    this.rightEdgeOverlay,
  }) : assert(page != null || pageBuilder != null, 'page 与 pageBuilder 不能同时为空');

  bool get _hasAdaptiveSlots =>
      pageBuilder != null ||
      standardNavigationRail != null ||
      wideNavigationRail != null ||
      narrowTopBar != null ||
      standardTopBar != null ||
      rightEdgeOverlay != null;

  Widget _wrapBody(Widget content) {
    return usePageSwitcher ? PageSwitcher(child: content) : content;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (!_hasAdaptiveSlots) {
      final rail = navigationRail;
      final side = railSide ?? MainRailSide.right;
      return Row(
        children: [
          if (rail != null && side == MainRailSide.left) ...[
            rail,
            VerticalDivider(width: 1, thickness: 1, color: colors.border),
          ],
          Expanded(child: _wrapBody(page!)),
          if (rail != null && side == MainRailSide.right) ...[
            VerticalDivider(width: 1, thickness: 1, color: colors.border),
            rail,
          ],
        ],
      );
    }

    final side = railSide ?? MainRailSide.left;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tier = mainLayoutTierOf(
          context,
          constraints.maxWidth,
          wideBreakpoint: wideBreakpoint,
        );
        final Widget? topBar = switch (tier) {
          MainLayoutTier.narrow => narrowTopBar,
          MainLayoutTier.standard => standardTopBar,
          MainLayoutTier.wide => null,
        };
        final Widget? rail = switch (tier) {
          MainLayoutTier.narrow => null,
          MainLayoutTier.standard =>
            standardNavigationRail ??
                (standardTopBar == null ? navigationRail : null),
          MainLayoutTier.wide => wideNavigationRail ?? navigationRail,
        };

        final bodyContent = pageBuilder?.call(context, tier) ?? page!;
        // 无论有无 topBar 都保持同一层 Column 结构，跨断点切换时不重建正文滚动视图
        final Widget mainPane = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?topBar,
            Expanded(child: _wrapBody(bodyContent)),
          ],
        );

        Widget layout = Row(
          children: [
            if (rail != null && side == MainRailSide.left) ...[
              rail,
              VerticalDivider(width: 1, thickness: 1, color: colors.border),
            ],
            Expanded(child: mainPane),
            if (rail != null && side == MainRailSide.right) ...[
              VerticalDivider(width: 1, thickness: 1, color: colors.border),
              rail,
            ],
          ],
        );

        if (rightEdgeOverlay != null) {
          layout = Stack(
            fit: StackFit.expand,
            children: [layout, rightEdgeOverlay!],
          );
        }
        return layout;
      },
    );
  }
}
