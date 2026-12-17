import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/shell/parts/account_chip.dart';
import 'package:copper_launcher/ui/shell/parts/task_drawer_opener.dart';
import 'package:copper_launcher/ui/shell/parts/window_close_button.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';

import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:window_manager/window_manager.dart';

import 'shell_breadcrumb.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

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
    this.onWindowMenu,
    this.onDragStart,
    this.isPortrait = false,
    this.canPop = false,
    this.onBack,
    this.pageTitle = '',
    this.titleMenuOptions = const [],
  });

  /// 竖屏窄于这一档时账户入口只留头像与角标，给居中的页名让出空间
  static const double _accountCompactWidth = 400;
  static const double _leadingIconSlotSize =
      AppIconSize.item + 2 * AppSpacing.tight;
  static const _portraitSwitchDuration = Duration(milliseconds: 180);
  static final _leadingTransition = SwitcherBuilders.slideOver(
    offset: const Offset(-0.22, 0),
    fix: true,
  );

  /// 面包屑（越靠右越当前）
  final List<ShellBreadcrumb> crumbs;

  final String accountName;
  final String? avatarUrl;
  final int unread;
  final VoidCallback onAccountTap;

  /// 右键顶栏可拖区弹出窗口菜单（形态切换 / 系统窗口操作）
  final void Function(Offset globalPosition)? onWindowMenu;

  /// 左键拖动顶栏开始的回调；null 时走 windowManager.startDragging
  final VoidCallback? onDragStart;

  /// 竖屏外壳：顶栏分段布局，不显示面包屑
  final bool isPortrait;

  /// 内层导航还能返回：竖屏左侧把 copper 标记换成返回键
  ///
  /// 图形与热区用同一个判据 `canPop && onBack != null`，两者不会各显各的
  final bool canPop;

  final VoidCallback? onBack;

  /// 竖屏中间显示的当前页面名称
  final String pageTitle;

  /// 竖屏顶栏标题下拉切换项（非空时标题变为可点切换胶囊，弹出菜单直接段内换段）
  final List<PageTopBarSectionOption> titleMenuOptions;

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
    // 空白带与面包屑区两层都挂右键，用同一个闸去重，一次右键只弹一次
    final gate = _MenuTriggerGate();
    return Stack(
      alignment: Alignment.center,
      children: [
        if (isDesktop)
          Positioned.fill(
            child: _TopBarDragArea(
              gate: gate,
              onWindowMenu: onWindowMenu,
              onDragStart: onDragStart,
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
            // 右键菜单也挂在这层：空白区与面包屑都算可拖区，落在控件上的右键
            // 由控件自己的识别器接走
            Expanded(
              child: _TopBarDragArea(
                gate: gate,
                onWindowMenu: onWindowMenu,
                onDragStart: onDragStart,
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
            // 拖窗与右键菜单挂整条空白带；页名在下一层且不吃命中
            Positioned.fill(
              child: _TopBarDragArea(
                onWindowMenu: onWindowMenu,
                onDragStart: onDragStart,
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
                    child: titleMenuOptions.isEmpty
                        ? IgnorePointer(child: _buildPageTitle(context))
                        : _buildPageTitleSwitcher(context),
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
          _buildLeadingIcon(context),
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

  Widget _buildLeadingIcon(BuildContext context) {
    final colors = AppColors.of(context);
    final canGoBack = canPop && onBack != null;
    return SizedBox.square(
      dimension: _leadingIconSlotSize,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 仅图形参与退场；返回不可用时立即移除焦点、热区与提示浮层
          if (canGoBack) _buildBackButton(),
          IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: _portraitSwitchDuration,
                  transitionBuilder: _leadingTransition,
                  child: canGoBack
                      ? Icon(
                          CuIcons.arrowBack,
                          size: AppIconSize.item,
                          color: colors.itemSecondary,
                        )
                      : _buildLogo(),
                ),
              ),
            ),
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
      ThemeColor.system => Images.copper,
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
  Widget _buildBackButton() {
    final l10n = AppL10n.current;
    return HintLayer(
      hint: l10n.shellBack,
      preferPosition: HintPosition.bottom,
      child: Semantics(
        label: l10n.shellBack,
        button: true,
        child: CuPressable(
          borderRadius: AppRadius.controlShape,
          onTap: onBack,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  /// 竖屏中间可切换标题：钻入页内分段后点击直接弹出分段菜单换段
  Widget _buildPageTitleSwitcher(BuildContext context) {
    final colors = AppColors.of(context);
    return Builder(
      builder: (buttonContext) {
        final l10n = buttonContext.maybeL10n ?? AppL10n.current;
        return HintLayer(
        hint: l10n.shellSwitchSection,
        preferPosition: HintPosition.bottom,
        child: Semantics(
          label: l10n.shellSwitchSectionA11y(pageTitle),
          button: true,
          child: CuPressable(
            key: const ValueKey('shell_top_bar_section_switcher'),
            borderRadius: AppRadius.controlShape,
            onTap: () => _openTitleMenu(buttonContext),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.tight,
                vertical: 3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.inline,
                children: [
                  Flexible(child: _buildPageTitle(context)),
                  Icon(
                    CuIcons.chevronDown,
                    size: 14,
                    color: colors.itemSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      },
    );
  }

  void _openTitleMenu(BuildContext buttonContext) {
    if (titleMenuOptions.isEmpty) return;
    ContextMenu.showBelow(
      context: buttonContext,
      relocateOnReopen: false,
      entries: [
        for (final option in titleMenuOptions)
          ContextMenuAction(
            label: option.label,
            icon: option.icon,
            checked: option.selected,
            onSelected: option.onSelected,
          ),
      ],
    );
  }

  /// 竖屏中间：当前页面名称，单行省略
  Widget _buildPageTitle(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AnimatedSwitcher(
      duration: _portraitSwitchDuration,
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      transitionBuilder: _buildTitleTransition,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.center,
        children: [
          for (final child in previousChildren)
            ExcludeSemantics(key: child.key, child: child),
          if (currentChild != null)
            ExcludeSemantics(
              key: currentChild.key,
              excluding: false,
              child: currentChild,
            ),
        ],
      ),
      child: Text(
        pageTitle,
        key: ValueKey(pageTitle),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
      ),
    );
  }

  // 标题只淡入淡出，不做位移；淡出未完成时再次换页也不会闪回旧内容
  static Widget _buildTitleTransition(
    Widget child,
    Animation<double> animation,
  ) {
    return FadeTransition(opacity: animation, child: child);
  }

  /// 右侧入口：任务列表 + 桌面端窗控（最小化 / 关闭）
  ///
  /// 宽窄屏统一按 `AppControlHeight.compact`（28×28）与 `AppRadius.controlShape`（8px）等大等距，
  /// 不再靠缩窄单个按钮的内衬来省宽度，保证顶栏全部控件尺寸与圆角完全齐平
  Widget _buildTrailing(BuildContext context, {bool compact = false}) {
    final colors = AppColors.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TaskDrawerOpener(),
        if (isDesktop) ...[
          const SizedBox(width: AppSpacing.tight),
          SizedBox(
            width: AppControlHeight.compact,
            height: AppControlHeight.compact,
            child: CuPressable(
              borderRadius: AppRadius.controlShape,
              onTap: () => windowManager.minimize(),
              child: Center(
                child: Icon(
                  CuIcons.remove,
                  color: colors.itemSecondary,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.tight),
          const WindowCloseButton(),
        ],
        SizedBox(width: compact ? AppSpacing.tight : AppSpacing.related),
      ],
    );
  }
}

/// 顶栏可拖区：左键拖动窗口，右键弹窗口菜单
///
/// 右键在 pointer down 时直接回调（和项目 [ContextMenuField] 的口径一致），
/// 拖动仍交给左键 pan，两套手势不抢；移动端没有窗口也不影响，回调由外壳决定
class _TopBarDragArea extends StatelessWidget {
  const _TopBarDragArea({
    this.gate,
    this.onWindowMenu,
    this.onDragStart,
    this.child,
  });

  final _MenuTriggerGate? gate;
  final void Function(Offset globalPosition)? onWindowMenu;
  final VoidCallback? onDragStart;
  final Widget? child;

  void _startDrag() {
    final callback = onDragStart;
    if (callback != null) {
      callback();
      return;
    }
    if (isDesktop) windowManager.startDragging();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if ((event.buttons & kSecondaryMouseButton) == 0) return;
        if (gate != null && !gate!.accept(event)) return;
        onWindowMenu?.call(event.position);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: isDesktop ? (_) => _startDrag() : null,
        child: child,
      ),
    );
  }
}

/// 同一次右键按下只让一层响应：横屏空白带与面包屑层会同时收到事件
class _MenuTriggerGate {
  int? _pointer;
  Duration? _timeStamp;

  bool accept(PointerDownEvent event) {
    if (_pointer == event.pointer && _timeStamp == event.timeStamp) return false;
    _pointer = event.pointer;
    _timeStamp = event.timeStamp;
    return true;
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
