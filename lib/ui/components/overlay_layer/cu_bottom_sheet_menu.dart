import 'dart:async';

import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 底部弹层里的一个操作项
class CuBottomSheetAction {
  const CuBottomSheetAction({
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.danger = false,
    this.enabled = true,
    this.checked = false,
    this.dividerAbove = false,
  });

  final String label;
  final VoidCallback onTap;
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
}

/// 底部滑出菜单：替代长按 / 右键的二级菜单，下拉框（DropdownLayer / CuSelect）不用它
///
/// 从底部滑入，遮罩淡入；点外部 / Esc 收起，选中后自动收起并回调；
/// 操作项过多时可滚动，顶部有拖动条外观（拖动关闭暂未支持）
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
  /// [ContextMenuDivider] 变成下一项上方的分割线；子菜单暂不展开
  static Future<void> showFromContextEntries(
    BuildContext context, {
    required List<ContextMenuEntry> entries,
  }) {
    String? title;
    final actions = <CuBottomSheetAction>[];
    var dividerAbove = false;
    for (final entry in entries) {
      if (entry is ContextMenuHeader) {
        title ??= entry.label;
      } else if (entry is ContextMenuAction) {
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
      } else if (entry is ContextMenuDivider) {
        dividerAbove = actions.isNotEmpty;
      }
    }
    return show(context, title: title, actions: actions);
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
    final curved = _transition ??= CurvedAnimation(
      parent: animation,
      curve: CuBottomSheetMenu.enterCurve,
      reverseCurve: CuBottomSheetMenu.exitCurve,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    );
  }

  @override
  void dispose() {
    _transition?.dispose();
    super.dispose();
  }
}

class _CuBottomSheetView extends StatefulWidget {
  const _CuBottomSheetView({required this.title, required this.actions});

  final String? title;
  final List<CuBottomSheetAction> actions;

  @override
  State<_CuBottomSheetView> createState() => _CuBottomSheetViewState();
}

class _CuBottomSheetViewState extends State<_CuBottomSheetView> {
  void _select(CuBottomSheetAction action) {
    if (!action.enabled) return;
    Navigator.of(context).pop();
    action.onTap();
  }

  void _dismiss() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final radius = BorderRadius.vertical(top: Radius.circular(AppRadius.panel));

    return Align(
      alignment: Alignment.bottomCenter,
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
              _dismiss();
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
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHandle(colors),
                    if (widget.title != null) _buildTitle(theme, colors),
                    Flexible(
                      child: CuSingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _buildItems(theme, colors),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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

  Widget _buildTitle(ThemeData theme, AppColors colors) {
    return Padding(
      key: CuBottomSheetMenu.titleKey,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.group,
        AppSpacing.tight,
        AppSpacing.group,
        AppSpacing.related,
      ),
      child: Text(
        widget.title!,
        style: theme.textTheme.titleMedium?.copyWith(
          color: colors.itemPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  List<Widget> _buildItems(ThemeData theme, AppColors colors) {
    final rows = <Widget>[];
    for (var index = 0; index < widget.actions.length; index++) {
      final action = widget.actions[index];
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: ReboundContainer(
        onTap: action.enabled ? () => _select(action) : null,
        borderRadius: AppRadius.itemShape,
        hoverColor: colors.highBackgroundOnCard,
        backgroundColor: Colors.transparent,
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
