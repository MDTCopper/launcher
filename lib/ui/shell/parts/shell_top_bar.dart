import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/shell/parts/account_chip.dart';
import 'package:copper_launcher/ui/shell/parts/task_drawer_opener.dart';
import 'package:copper_launcher/ui/shell/parts/window_close_button.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/material.dart';

import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:window_manager/window_manager.dart';

import 'shell_breadcrumb.dart';

/// 外壳顶栏：40 高、可拖窗
///
/// 横屏：账户 → 面包屑 → 任务入口 → 窗控；竖屏：copper 标记 / 返回 → 账户 → 页名居中 → 任务入口 → 窗控
///
/// 行为全部由外部传入（点回调），外壳状态与路由跳转留在 `AppShell` 里；
/// 配色吃 [AppColors]，跟主题种子色一起变
class ShellTopBar extends StatelessWidget {
  const ShellTopBar({
    super.key,
    required this.crumbs,
    required this.accountName,
    required this.avatarUrl,
    required this.unread,
    required this.onAccountTap,
    this.onDoubleTap,
    this.isPortrait = false,
    this.canPop = false,
    this.onBack,
    this.pageTitle = '',
  });

  /// 竖屏窄于这一档时账户入口只留头像与角标，给居中的页名让出空间
  static const double _accountCompactWidth = 400;

  /// 面包屑（越靠右越当前）
  final List<ShellBreadcrumb> crumbs;

  final String accountName;
  final String? avatarUrl;
  final int unread;
  final VoidCallback onAccountTap;

  /// 双击顶栏空白拖拽区的回调；null 表示不响应双击
  final VoidCallback? onDoubleTap;

  /// 竖屏外壳：顶栏改成分段布局，不显示面包屑
  final bool isPortrait;

  /// 内层导航还能返回：竖屏左侧把 copper 标记换成返回键
  final bool canPop;

  final VoidCallback? onBack;

  /// 竖屏中间显示的当前页面名称
  final String pageTitle;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // 半透明卡面：让背景光效透出来
    final barColor = colors.cardBackground.withAlpha(70);

    return Container(
      height: 40,
      decoration: BoxDecoration(color: barColor),
      child: isPortrait
          ? _buildPortraitBar(context)
          : _buildLandscapeBar(context, barColor),
    );
  }

  // ── 横屏：账户 → 面包屑 → 任务入口 → 窗控 ──

  Widget _buildLandscapeBar(BuildContext context, Color barColor) {
    return Stack(
      alignment: Alignment.center,
      children: [
        if (isDesktop)
          Positioned.fill(
            child: GestureDetector(
              onPanStart: (_) => windowManager.startDragging(),
            ),
          ),
        Row(
          children: [
            const SizedBox(width: AppSpacing.related),
            AccountChip(
              name: accountName,
              avatarUrl: avatarUrl,
              unread: unread,
              onTap: onAccountTap,
            ),

            // 面包屑只占内容宽度，右侧空白留给拖窗；整段都能起手拖窗口
            // 双击挂这一层：面包屑的滚动视图会吃掉命中，只挂在底层背景上时
            // 双击压在面包屑上没反应
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: isDesktop
                    ? (_) => windowManager.startDragging()
                    : null,
                onDoubleTap: onDoubleTap,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ShellBreadcrumbBar(
                    crumbs: crumbs,
                    fadeColor: barColor,
                  ),
                ),
              ),
            ),
            _buildTrailing(context),
          ],
        ),
      ],
    );
  }

  // ── 竖屏：左 copper / 返回 + 账户，中页名，右任务入口 + 窗控 ──

  Widget _buildPortraitBar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _accountCompactWidth;
        return Stack(
          children: [
            // 拖窗与双击挂整条空白带；页名在下一层且不吃命中
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: isDesktop
                    ? (_) => windowManager.startDragging()
                    : null,
                onDoubleTap: onDoubleTap,
              ),
            ),
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _PortraitBarLayout(),
                children: [
                  LayoutId(
                    id: _PortraitBarSlot.leading,
                    child: _buildLeading(context, compact),
                  ),
                  LayoutId(
                    id: _PortraitBarSlot.title,
                    child: IgnorePointer(child: _buildPageTitle(context)),
                  ),
                  LayoutId(
                    id: _PortraitBarSlot.trailing,
                    child: _buildTrailing(context, compact: compact),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// 竖屏左侧：copper 标记，能返回时换成返回键；紧跟账户入口
  Widget _buildLeading(BuildContext context, bool compact) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.related),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          canPop ? _buildBackButton(context) : _buildLogo(),
          AccountChip(
            name: accountName,
            avatarUrl: avatarUrl,
            unread: unread,
            onTap: onAccountTap,
            compact: compact,
          ),
        ],
      ),
    );
  }

  /// 竖屏左上的品牌标记：跟左栏 logo 一样按主题色取图
  Widget _buildLogo() {
    final theme = config.setting.personalizationOptions.themeColor;
    final icon = switch (theme) {
      ThemeColor.copper => Images.copper,
      ThemeColor.titanium => Images.titanium,
      ThemeColor.thorium => Images.thorium,
      ThemeColor.plastanium => Images.plastanium,
    };

    return ClipRRect(
      borderRadius: AppRadius.controlShape,
      child: Image.asset(
        icon,
        width: AppIconSize.item,
        height: AppIconSize.item,
      ),
    );
  }

  /// 竖屏返回键：图标与行为跟左栏顶部那个返回键一致
  Widget _buildBackButton(BuildContext context) {
    final colors = AppColors.of(context);

    return ReboundButton(
      backgroundColor: Colors.transparent,
      borderRadius: AppRadius.controlShape,
      onTap: onBack,
      child: Icon(
        Icons.arrow_back,
        size: AppIconSize.item,
        color: colors.itemSecondary,
      ),
    );
  }

  /// 竖屏中间：当前页面名称，单行省略
  Widget _buildPageTitle(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Text(
      pageTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
    );
  }

  /// 右侧入口：任务列表 + 桌面端窗控（最小化 / 关闭）
  ///
  /// [compact] 窄档：省掉末尾呼吸间距与窗控内衬，把宽度让给居中的页名
  Widget _buildTrailing(BuildContext context, {bool compact = false}) {
    final colors = AppColors.of(context);
    final buttonPadding = compact
        ? EdgeInsets.zero
        : const EdgeInsets.all(AppSpacing.inline);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TaskDrawerOpener(),
        if (isDesktop) ...[
          const SizedBox(width: AppSpacing.tight),
          ReboundButton(
            backgroundColor: Colors.transparent,
            padding: buttonPadding,
            onTap: () => windowManager.minimize(),
            child: Icon(
              Icons.remove,
              color: colors.itemSecondary,
              size: AppIconSize.item,
            ),
          ),

          const SizedBox(width: AppSpacing.tight),
          const WindowCloseButton(),
        ],
        if (!compact) const SizedBox(width: AppSpacing.related),
      ],
    );
  }
}

/// 竖屏顶栏的三个槽位
enum _PortraitBarSlot { leading, title, trailing }

/// 竖屏顶栏的三段布局：左右贴边，页名在整条顶栏里水平居中
///
/// 页名最大宽度按两侧较宽的一边对称留白算，既保居中又不与两侧控件相撞
class _PortraitBarLayout extends MultiChildLayoutDelegate {
  _PortraitBarLayout();

  static const double _titleGap = AppSpacing.related;

  /// 页名的最小可见宽度
  ///
  /// 对称留白在 360 宽 + 有任务在跑时会被挤成 0（两侧都按较宽那边让位）；
  /// 低于这个值就改在两侧之间的剩余区间里居中，宁可偏离整条顶栏的正中也不让页名消失
  static const double _minTitleWidth = 60;

  @override
  void performLayout(Size size) {
    final leading = layoutChild(
      _PortraitBarSlot.leading,
      BoxConstraints.loose(size),
    );
    final trailing = layoutChild(
      _PortraitBarSlot.trailing,
      BoxConstraints.loose(size),
    );

    final side = math.max(leading.width, trailing.width);
    final symmetricWidth = size.width - 2 * (side + _titleGap);
    final centeredInBar = symmetricWidth >= _minTitleWidth;
    final available = math.max(
      0.0,
      centeredInBar
          ? symmetricWidth
          : size.width - leading.width - trailing.width - 2 * _titleGap,
    );

    final title = layoutChild(
      _PortraitBarSlot.title,
      BoxConstraints(maxWidth: available, maxHeight: size.height),
    );

    positionChild(
      _PortraitBarSlot.leading,
      Offset(0, (size.height - leading.height) / 2),
    );
    positionChild(
      _PortraitBarSlot.trailing,
      Offset(size.width - trailing.width, (size.height - trailing.height) / 2),
    );

    final double titleLeft;
    if (centeredInBar) {
      titleLeft = (size.width - title.width) / 2;
    } else {
      final left = leading.width + _titleGap;
      final right = size.width - trailing.width - _titleGap;
      titleLeft = left + math.max(0.0, (right - left - title.width) / 2);
    }
    positionChild(
      _PortraitBarSlot.title,
      Offset(titleLeft, (size.height - title.height) / 2),
    );
  }

  @override
  bool shouldRelayout(_PortraitBarLayout oldDelegate) => false;
}
