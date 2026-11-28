import 'dart:async';

import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 底部弹层里的一个操作项
///
/// [children] 非空时这一项是子菜单入口：点击进入下一级，不触发 [onTap]；
/// 递归下去支持多级，叶子项才回调
class CuBottomSheetAction {
  const CuBottomSheetAction({
    required this.label,
    this.onTap,
    this.icon,
    this.leading,
    this.danger = false,
    this.enabled = true,
    this.checked = false,
    this.dividerAbove = false,
    this.children,
  });

  final String label;

  /// 叶子项选中后的回调；有 [children] 的入口项不回调
  final VoidCallback? onTap;
  final IconData? icon;

  /// 自定义前置组件（例如版本图标），优先于 [icon]
  final Widget? leading;

  /// 危险动作：文案与图标走危险色
  final bool danger;

  final bool enabled;

  /// 选中态：行尾显示勾
  final bool checked;

  /// 这一项上方画一条分组分割线
  final bool dividerAbove;

  /// 子菜单项；非空时点击进入下一级
  final List<CuBottomSheetAction>? children;
}

/// 底部滑出菜单：替代长按 / 右键的二级菜单，下拉框（DropdownLayer / CuSelect）不用它
///
/// 从底部滑入，遮罩淡入；点外部 / Esc / 返回键收起，选中后等收起动画播完再回调；
/// 操作项过多时可滚动，顶部有拖动条外观（拖动关闭暂未支持）
///
/// 底部安全区：面板背景延伸到屏幕底，内容与最后一行整体留在
/// `MediaQuery.viewPadding.bottom` 之上，桌面无安全区时不留空
///
/// 多级菜单：同一面板内推入下一级，标题行左侧出现返回；Esc / 返回键逐级收起，
/// 叶子项选中后整串收起并只回调一次
///
/// 默认策略：窄屏（[AppBreakpoints.isPortraitLayout]）或显式要求的二级菜单用它；
/// 桌面宽屏的右键 / 长按菜单仍走 [ContextMenu]
abstract final class CuBottomSheetMenu {
  /// 入场 / 出场时长
  static const Duration enterDuration = Duration(milliseconds: 240);
  static const Duration exitDuration = Duration(milliseconds: 150);

  /// 入场 / 出场曲线
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeIn;

  /// 探针 / 样张用的结构 key
  static const Key sheetKey = ValueKey('cuBottomSheet');
  static const Key handleKey = ValueKey('cuBottomSheetHandle');
  static const Key titleKey = ValueKey('cuBottomSheetTitle');
  static const Key backKey = ValueKey('cuBottomSheetBack');

  /// 宽屏下的最大宽度（窄屏直接铺满）
  static const double _maxWidth = 560;

  /// 弹出底部菜单
  static Future<void> show(
    BuildContext context, {
    String? title,
    required List<CuBottomSheetAction> actions,
  }) {
    assert(actions.isNotEmpty, '底部菜单至少要有一个操作项');
    final colors = AppColors.of(context);
    return Navigator.of(context).push<void>(
      _CuBottomSheetRoute(
        barrierColor: colors.barrier,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
        body: _CuBottomSheetView(title: title, actions: actions),
      ),
    );
  }

  /// 用 [ContextMenuEntry] 列表直接弹底部菜单，便于从 [ContextMenu] 平迁
  ///
  /// 第一个 [ContextMenuHeader] 作为标题；[ContextMenuAction] 映射成操作项；
  /// [ContextMenuDivider] 变成下一项上方的分割线；[ContextMenuSubmenu] 递归映射成
  /// 子菜单入口，子级里的标题 / 分割线同样保留
  static Future<void> showFromContextEntries(
    BuildContext context, {
    required List<ContextMenuEntry> entries,
  }) {
    final parsed = _parseEntries(entries);
    return show(context, title: parsed.title, actions: parsed.actions);
  }

  static ({String? title, List<CuBottomSheetAction> actions}) _parseEntries(
    List<ContextMenuEntry> entries,
  ) {
    String? title;
    final actions = <CuBottomSheetAction>[];
    var dividerAbove = false;
    for (final entry in entries) {
      switch (entry) {
        case ContextMenuHeader(:final label):
          title ??= label;
        case ContextMenuDivider():
          dividerAbove = actions.isNotEmpty;
        case ContextMenuAction():
          actions.add(
            CuBottomSheetAction(
              label: entry.label,
              icon: entry.icon,
              leading: entry.leading,
              danger: entry.danger,
              enabled: entry.enabled,
              checked: entry.checked,
              dividerAbove: dividerAbove,
              onTap: entry.onSelected ?? () {},
            ),
          );
          dividerAbove = false;
        case ContextMenuSubmenu():
          final nested = _parseEntries(entry.entries);
          actions.add(
            CuBottomSheetAction(
              label: entry.label,
              icon: entry.icon,
              leading: entry.leading,
              enabled: entry.enabled,
              dividerAbove: dividerAbove,
              children: nested.actions,
            ),
          );
          dividerAbove = false;
      }
    }
    return (title: title, actions: actions);
  }
}

class _CuBottomSheetRoute extends PopupRoute<void> {
  _CuBottomSheetRoute({
    required this.body,
    required Color barrierColor,
    required String? barrierLabel,
  }) : _barrierColor = barrierColor,
       _barrierLabel = barrierLabel;

  final Widget body;
  final Color _barrierColor;
  final String? _barrierLabel;

  /// 曲线挂在路由上，dispose 时一起释放
  CurvedAnimation? _transition;

  @override
  Duration get transitionDuration => CuBottomSheetMenu.enterDuration;

  @override
  Duration get reverseTransitionDuration => CuBottomSheetMenu.exitDuration;

  @override
  Color? get barrierColor => _barrierColor;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => _barrierLabel;

  @override
  Curve get barrierCurve => CuBottomSheetMenu.enterCurve;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => body;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 下滑距离按面板自身高度（Align 放在过渡里，child 只占面板高）：
    // 反向时 reverseCurve 取 easeOut，换算到「下滑进度」就是 easeIn（先慢后快）
    final curved = _transition ??= CurvedAnimation(
      parent: animation,
      curve: CuBottomSheetMenu.enterCurve,
      reverseCurve: Curves.easeOut,
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _transition?.dispose();
    super.dispose();
  }
}

/// 单层菜单：标题 + 操作项；子菜单在同一个面板里压栈
class _SheetLevel {
  const _SheetLevel({this.title, required this.actions});

  final String? title;
  final List<CuBottomSheetAction> actions;
}

class _CuBottomSheetView extends StatefulWidget {
  const _CuBottomSheetView({required this.title, required this.actions});

  final String? title;
  final List<CuBottomSheetAction> actions;

  @override
  State<_CuBottomSheetView> createState() => _CuBottomSheetViewState();
}

class _CuBottomSheetViewState extends State<_CuBottomSheetView> {
  /// 菜单层级栈：最后一个是当前页
  late final List<_SheetLevel> _levels = [
    _SheetLevel(title: widget.title, actions: widget.actions),
  ];

  /// 下一层推入方向：true 前进（从右进），false 返回（从左进）
  bool _forward = true;

  /// 已经在收起流程里：防止连续点击重复回调 / 重复 pop
  bool _closing = false;

  void _activate(CuBottomSheetAction action) {
    if (!action.enabled || _closing) return;
    final children = action.children;
    if (children != null && children.isNotEmpty) {
      setState(() {
        _forward = true;
        _levels.add(_SheetLevel(title: action.label, actions: children));
      });
      return;
    }
    _closeWith(action.onTap);
  }

  void _popLevel() {
    if (_levels.length <= 1) return;
    setState(() {
      _forward = false;
      _levels.removeLast();
    });
  }

  /// 选中叶子项：先让路由播完收起动画，再真正 pop 并回调
  ///
  /// [ModalRoute.animation] 在 pop 后从 1 反向到 0（150ms，下滑 + 遮罩淡出），
  /// 到 dismissed 时说明动画已经播完，这时再回调，避免先回调把新页面盖上来
  void _closeWith(VoidCallback? after) {
    if (_closing) return;
    _closing = true;
    final animation = ModalRoute.of(context)?.animation;
    Navigator.of(context).pop();
    if (animation == null) {
      after?.call();
      return;
    }
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.dismissed) return;
      animation.removeStatusListener(listener);
      after?.call();
    }

    animation.addStatusListener(listener);
  }

  void _dismiss() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    // 应用内窄屏底部导航（磨砂浮岛 / 收纳圆球）是压在内容上的：有它时整块面板
    // 抬到浮岛上方，而不是被浮岛盖住；没有它（桌面 / 横屏）再按系统安全区处理
    final navState = ShellBottomNavInsets.of(context);
    final navActive = navState.active && navState.bottomReserve > 0;
    // 面板抬升：导航栏 bottomReserve 已含底部安全区，面板底边直接贴浮岛上方
    final navLift = navActive ? navState.bottomReserve : 0.0;
    // 系统安全区：只在没有应用内导航时兜底，避免重复留白
    final bottomInset = navActive
        ? 0.0
        : MediaQuery.viewPaddingOf(context).bottom;
    final radius = BorderRadius.vertical(top: Radius.circular(AppRadius.panel));
    final level = _levels.last;

    final sheet = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_levels.length > 1) {
          _popLevel();
        } else {
          _dismiss();
        }
      },
      child: Padding(
        // 面板整体上移：盖住导航浮岛的那段留出来给浮岛
        padding: EdgeInsets.only(bottom: navLift),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: CuBottomSheetMenu._maxWidth,
            maxHeight: size.height * 0.78,
          ),
          child: Focus(
            autofocus: true,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                if (_levels.length > 1) {
                  _popLevel();
                } else {
                  _dismiss();
                }
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Container(
              key: CuBottomSheetMenu.sheetKey,
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.cardBackground,
                borderRadius: radius,
                border: Border(top: BorderSide(color: colors.border)),
                boxShadow: [
                  BoxShadow(
                    color: colors.shadow,
                    blurRadius: 24,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHandle(colors),
                    if (level.title != null || _levels.length > 1)
                      _buildTitleRow(theme, colors, level),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: CuBottomSheetMenu.enterCurve,
                        switchOutCurve: CuBottomSheetMenu.exitCurve,
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                ...previousChildren,
                                ?currentChild,
                              ],
                            ),
                        transitionBuilder: _buildLevelTransition,
                        child: KeyedSubtree(
                          key: ValueKey(_levels.length),
                          child: CuSingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _buildItems(theme, colors, level),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 底部安全区：背景铺到屏幕底，内容整体抬到系统条之上
                    SizedBox(height: bottomInset),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return sheet;
  }

  /// 子菜单推入 / 返回的横滑：前进从右进，返回从左进
  Widget _buildLevelTransition(Widget child, Animation<double> animation) {
    final begin = Offset(_forward ? 0.08 : -0.08, 0);
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: begin,
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  Widget _buildHandle(AppColors colors) {
    return Padding(
      key: CuBottomSheetMenu.handleKey,
      padding: const EdgeInsets.only(
        top: AppSpacing.related,
        bottom: AppSpacing.tight,
      ),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: colors.itemHint.withAlpha(120),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleRow(
    ThemeData theme,
    AppColors colors,
    _SheetLevel level,
  ) {
    return Padding(
      key: CuBottomSheetMenu.titleKey,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.group,
        AppSpacing.tight,
        AppSpacing.group,
        AppSpacing.related,
      ),
      child: Row(
        children: [
          if (_levels.length > 1) ...[
            CuPressable(
              key: CuBottomSheetMenu.backKey,
              borderRadius: AppRadius.controlShape,
              padding: const EdgeInsets.all(AppSpacing.tight),
              onTap: _popLevel,
              child: Icon(
                Icons.arrow_back_rounded,
                size: AppIconSize.inline,
                color: colors.itemSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.tight),
          ],
          Expanded(
            child: Text(
              level.title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildItems(
    ThemeData theme,
    AppColors colors,
    _SheetLevel level,
  ) {
    final rows = <Widget>[];
    for (var index = 0; index < level.actions.length; index++) {
      final action = level.actions[index];
      if (action.dividerAbove && index > 0) {
        rows.add(
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.group,
              vertical: AppSpacing.tight,
            ),
            color: colors.border,
          ),
        );
      }
      rows.add(_buildItem(theme, colors, action));
    }
    return rows;
  }

  Widget _buildItem(
    ThemeData theme,
    AppColors colors,
    CuBottomSheetAction action,
  ) {
    final color = !action.enabled
        ? colors.itemHint
        : action.danger
        ? colors.error
        : colors.itemPrimary;
    final iconColor = !action.enabled
        ? colors.itemHint
        : action.danger
        ? colors.error
        : colors.itemSecondary;
    final leading = action.leading;
    final hasChildren = action.children?.isNotEmpty ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: CuPressable(
        onTap: action.enabled ? () => _activate(action) : null,
        enabled: action.enabled,
        borderRadius: AppRadius.itemShape,
        hoverColor: colors.highBackgroundOnCard,
        // 水波：桌面/安卓 M3 默认的 InkSparkle 在深色卡面上几乎看不见，
        // 这里换成传统 InkRipple 并用强调色提高透明度，和列表点击观感一致
        splashFactory: InkRipple.splashFactory,
        rippleColor: colors.interactive.withAlpha(64),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppControlHeight.item),
          child: Row(
            children: [
              if (leading != null)
                SizedBox(
                  width: AppIconSize.item,
                  height: AppIconSize.item,
                  child: leading,
                )
              else if (action.icon != null)
                SizedBox(
                  width: AppIconSize.item,
                  child: Icon(
                    action.icon,
                    size: AppIconSize.item,
                    color: iconColor,
                  ),
                ),
              if (leading != null || action.icon != null)
                const SizedBox(width: AppSpacing.related),
              Expanded(
                child: Text(
                  action.label,
                  style: theme.textTheme.bodyLarge?.copyWith(color: color),
                ),
              ),
              if (action.checked)
                Icon(
                  Icons.check_rounded,
                  size: AppIconSize.inline,
                  color: colors.interactive,
                ),
              if (hasChildren)
                Icon(
                  Icons.chevron_right_rounded,
                  size: AppIconSize.inline,
                  color: colors.itemHint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 二级菜单适配器：窄屏长按 / 右键出底部菜单，桌面宽屏保持 ContextMenuField
///
/// 用来平迁原来直接包 `ContextMenuField` 的二级菜单；选择型下拉控件不受影响
class CuContextMenuOrSheet extends StatelessWidget {
  const CuContextMenuOrSheet({
    super.key,
    required this.menuBuilder,
    required this.child,
    this.positionDelegate,
    this.style = const ContextMenuStyle(),
  });

  final List<ContextMenuEntry> Function(BuildContext context) menuBuilder;
  final Widget child;
  final ContextMenuPositionDelegate? positionDelegate;
  final ContextMenuStyle style;

  void _openSheet(BuildContext context) {
    unawaited(
      CuBottomSheetMenu.showFromContextEntries(
        context,
        entries: menuBuilder(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
      return ContextMenuField(
        positionDelegate: positionDelegate,
        style: style,
        menuBuilder: menuBuilder,
        child: child,
      );
    }
    // 窄屏：右键与长按都改成底部菜单
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if ((event.buttons & kSecondaryButton) == 0) return;
        _openSheet(context);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (_) => _openSheet(context),
        child: child,
      ),
    );
  }
}
