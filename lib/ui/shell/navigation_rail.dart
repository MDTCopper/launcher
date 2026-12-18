import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/vars.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/app_colors.dart';
import 'parts/rail_resize_handle.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/components/scroll/scroll_fade_mask.dart';

/// 导航栏中的一个条目
class RailItem {
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String route;
  final VoidCallback? onTap;

  /// 只在开发构建存在的页：竖屏底部导航不占格子，留在桌面式左栏里
  final bool debugOnly;

  const RailItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
    required this.route,
    this.onTap,
    this.debugOnly = false,
  });

  IconData iconFor(bool selected) => selected ? (selectedIcon ?? icon) : icon;
}

class RailSection {
  final String? label;
  final List<RailItem> items;
  const RailSection({this.label, required this.items});
}

///与AppShell高度耦合，本质就是它的附属组件
class NavigationRail extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final void Function(String route) onNavigate;
  final String currentRoute;
  final String currentRootRoute;

  final List<RailSection> sections;
  final List<RailItem> itemsAtBottom;

  final double width;
  final double collapseWidth;

  const NavigationRail({
    super.key,

    required this.navigatorKey,
    required this.currentRoute,
    required this.currentRootRoute,
    required this.onNavigate,

    required this.sections,
    this.itemsAtBottom = const [],

    this.width = RailWidths.normal,
    this.collapseWidth = RailWidths.folded,
  });

  @override
  State<StatefulWidget> createState() => NavigationRailState();
}

class NavigationRailState extends State<NavigationRail> {
  /// 顶部 logo / 返回键那一截的高度，同时也是窗口拖拽区
  static const double _windowDragAreaHeight = 40;

  bool get canPop => widget.navigatorKey.currentState?.canPop() ?? false;

  bool get collapse => config.setting.personalizationOptions.navigationCollapse;

  set collapse(bool value) {
    config.setting.personalizationOptions.navigationCollapse = value;
    config.save();
  }

  /// 拖动中的实时宽度；null 表示不在拖
  double? _dragWidth;

  /// 展开档宽度：只有 140 一档，本轮不持久化（重启回 [RailWidths.normal]）
  double _expandedWidth = RailWidths.normal;

  /// 当前实际宽度
  double get _width =>
      _dragWidth ?? (collapse ? widget.collapseWidth : _expandedWidth);

  /// 内容按折叠排版还是展开排版：拖动中跟着阈值走，松手结果提前可见
  bool get _contentCollapse =>
      _dragWidth != null ? _dragWidth! < RailWidths.foldThreshold : collapse;

  /// 拖动中：宽度即时跟手，先关掉宽度动画
  void _onWidthPreview(double width) {
    if (_dragWidth == width) return;
    setState(() => _dragWidth = width);
  }

  /// 松手：吸附到折叠 / 展开两档之一，折叠与否写回配置
  void _onSettled(double width) {
    final collapsed = width <= widget.collapseWidth;
    setState(() {
      _dragWidth = null;
      if (!collapsed) _expandedWidth = width;
    });
    if (collapsed != collapse) collapse = collapsed;
  }

  // ── Logo , 拖拽区 , 返回按钮 ──
  Widget _buildTop() {
    return Stack(
      alignment: .centerLeft,
      children: [
        Positioned.fill(
          child: GestureDetector(
            onPanStart: (_) => windowManager.startDragging(),
          ),
        ),
        Container(
          height: _windowDragAreaHeight,
          // 折叠档 52 的顶部内衬：左右各 14，内容宽 24，正好放下 24 图标并让中心落在
          // rail 中心（26）；展开档维持 12，与导航项图标列保持一致
          padding: EdgeInsets.symmetric(horizontal: _contentCollapse ? 14 : 12),
          alignment: .centerLeft,
          child: AnimatedSwitcher(
            duration: animationDuration,
            transitionBuilder: SwitcherBuilders.slideOver(fix: true),
            layoutBuilder: (currentChild, previousChildren) {
              return Stack(
                alignment: .centerLeft,
                children: [...previousChildren, ?currentChild],
              );
            },
            child: canPop ? _buildBackButton() : _buildLogo(),
          ),
        ),
      ],
    );
  }

  Widget _buildLogo() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final theme = config.setting.personalizationOptions.themeColor;
    final icon = switch (theme) {
      ThemeColor.copper => Images.copper,
      ThemeColor.titanium => Images.titanium,
      ThemeColor.thorium => Images.thorium,
      ThemeColor.plastanium => Images.plastanium,
      ThemeColor.system => Images.copper,
    };
    return Row(
      key: ValueKey('logo'),
      children: [
        AnimatedSwitcher(
          duration: animationDuration,
          transitionBuilder: SwitcherBuilders.slideOver(),
          child: Image.asset(icon, key: ValueKey(icon), width: 24, height: 24),
        ),
        // 文字始终保留并淡入淡出；折叠档 Expanded 收到 0 宽自然退场，
        // 不会像固定占位那样把图标挤出中心
        Expanded(
          child: AnimatedOpacity(
            duration: animationDuration,
            curve: Curves.ease,
            opacity: _contentCollapse ? 0.0 : 1.0,
            child: Padding(
              padding: EdgeInsetsGeometry.only(left: 8),
              child: Text(
                'Copper',
                style: textTheme.titleLarge?.copyWith(
                  color: colors.interactive,
                  fontWeight: FontWeight.w900,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBackButton() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return CuPressable(
      borderRadius: BorderRadius.circular(4),
      backgroundColor: Colors.transparent,
      // 不靠按钮内衬定位：折叠档内容宽只有 24（图标宽），4px 内衬会把图标挤出边界
      padding: EdgeInsets.zero,
      onTap: () {
        if (canPop) {
          widget.navigatorKey.currentState?.pop();
        }
      },
      child: Row(
        children: [
          // 展开档补 4 间距（保持箭头原来所在的第 16 列），折叠档收为 0 让箭头居中
          AnimatedSize(
            duration: animationDuration,
            curve: Curves.ease,
            child: SizedBox(width: _contentCollapse ? 0 : 4),
          ),
          Icon(CuIcons.arrowBack, color: colors.itemSecondary),
          Expanded(
            child: AnimatedOpacity(
              duration: animationDuration,
              curve: Curves.ease,
              opacity: _contentCollapse ? 0.0 : 1.0,
              child: Padding(
                padding: EdgeInsetsGeometry.only(left: 8),
                child: Text(
                  (context.maybeL10n ?? AppL10n.current).shellBack,
                  style: textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 导航视图  ──
  Widget _buildMenuView() {
    final colors = Theme.of(context).extension<AppColors>()!;

    Widget child = Stack(
      children: [
        Column(
          mainAxisAlignment: .end,
          children: [
            Expanded(child: _buildRouteView()),
            Divider(color: colors.border, indent: 16, endIndent: 16),
            _buildBottomItems(),
          ],
        ),
        //禁用遮罩，点击可返回主页
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !canPop,
            child: GestureDetector(
              onTap: () {
                if (canPop) {
                  widget.navigatorKey.currentState?.popUntil(
                    (route) => route.isFirst,
                  );
                }
              },
              child: AnimatedOpacity(
                duration: animationDuration,
                opacity: canPop ? 1.0 : 0.0,
                child: ColoredBox(color: colors.cardBackground.withAlpha(185)),
              ),
            ),
          ),
        ),
      ],
    );

    return child;
  }

  Widget _buildRouteView() {
    final sections = widget.sections;
    final currentRoute = widget.currentRootRoute;
    final onNavigate = widget.onNavigate;

    List<Widget> buildSection(RailSection section) {
      return [
        _SectionHeader(
          section: section,
          collapse: _contentCollapse,
          collapsedInnerWidth: widget.collapseWidth - 16,
        ),
        ...section.items.map<Widget>(
          (item) => NavigationTile(
            icon: Icon(item.iconFor(currentRoute == item.route), size: 20),
            content: item.label,
            collapse: _contentCollapse,
            selected: currentRoute == item.route,
            hintPosition: .right,
            onTap: () {
              item.onTap?.call();
              onNavigate(item.route);
            },
          ),
        ),
      ];
    }

    Widget child = Column(
      spacing: 4,
      crossAxisAlignment: .start,
      children: [for (final section in sections) ...buildSection(section)],
    );

    child = ScrollFadeSurface(
      color: AppColors.of(context).cardBackground,
      child: CuSingleChildScrollView(
        showScrollbar: false,
        padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: child,
      ),
    );

    return child;
  }

  Widget _buildBottomItems() {
    final currentRoute = widget.currentRootRoute;
    final onNavigate = widget.onNavigate;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        spacing: 4,
        crossAxisAlignment: .start,
        children: [
          for (final item in widget.itemsAtBottom)
            NavigationTile(
              icon: Icon(item.iconFor(currentRoute == item.route), size: 20),
              content: item.label,
              collapse: _contentCollapse,
              selected: currentRoute == item.route,
              hintPosition: .right,
              onTap: () {
                item.onTap?.call();
                onNavigate(item.route);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AnimatedContainer(
      // 拖动中宽度跟手（动画会拖泥带水），松手吸附时才走宽度动画
      duration: _dragWidth == null
          ? const Duration(milliseconds: 300)
          : Duration.zero,
      curve: Curves.ease,
      width: _width,
      child: ColoredBox(
        color: colors.cardBackground,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                _buildTop(),
                Expanded(child: _buildMenuView()),
              ],
            ),
            // 右边界拖拽调宽（薄条 / 提示 / 遮罩画在浮层里）
            Positioned.fill(
              child: RailResizeHandle(
                width: _width,
                foldedWidth: widget.collapseWidth,
                normalWidth: widget.width,
                topInset: _windowDragAreaHeight,
                onWidthPreview: _onWidthPreview,
                onSettled: _onSettled,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组标题：展开态左对齐显示分组名；折叠态若分组名能在窄列内完整放下
/// （如中文「概览」「发现」或其它简短词），保持显示并平滑居中；放不下时
/// （如英文 Overview / Discover）淡出为细横线。两种形态固定同一高度，
/// 折叠时不改变侧边栏整体高度。
class _SectionHeader extends StatelessWidget {
  final RailSection section;
  final bool collapse;
  final double collapsedInnerWidth;

  const _SectionHeader({
    required this.section,
    required this.collapse,
    required this.collapsedInnerWidth,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final divider = Divider(
      key: const ValueKey('rail-section-divider'),
      height: 8,
      color: colors.border,
      indent: 8,
      endIndent: 8,
    );
    final label = section.label;
    if (label == null) return divider;

    final textStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: colors.itemHint,
      letterSpacing: 1.2,
      overflow: TextOverflow.ellipsis,
    );
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(textStyle);
    final painter = TextPainter(
      text: TextSpan(text: label, style: effectiveStyle),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final labelWidth = painter.width;
    final headerHeight = painter.height + 4;
    painter.dispose();

    final fitsInCollapsed = labelWidth <= collapsedInnerWidth;
    if (fitsInCollapsed) {
      return SizedBox(
        width: double.infinity,
        height: headerHeight,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: AnimatedAlign(
            duration: animationDuration,
            curve: Curves.ease,
            alignment: collapse ? Alignment.center : Alignment.centerLeft,
            child: AnimatedPadding(
              duration: animationDuration,
              curve: Curves.ease,
              padding: EdgeInsets.only(left: collapse ? 0 : 2),
              child: Text(label, maxLines: 1, style: textStyle),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 0, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedOpacity(
                  duration: animationDuration,
                  curve: Curves.ease,
                  opacity: collapse ? 0.0 : 1.0,
                  child: Text(label, maxLines: 1, style: textStyle),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              duration: animationDuration,
              curve: Curves.ease,
              opacity: collapse ? 1.0 : 0.0,
              child: divider,
            ),
          ),
        ],
      ),
    );
  }
}
