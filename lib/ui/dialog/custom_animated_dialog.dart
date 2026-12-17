import 'dart:ui';

import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

import '../util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

enum DialogAnimation { fade, slide, popup, leapOut }

Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)
matchAnimation(DialogAnimation animationType) {
  switch (animationType) {
    case DialogAnimation.fade:
      return (context, animation1, animation2, child) {
        return Text('todo 淡入淡出弹窗');
      };
    case DialogAnimation.slide:
      return (context, animation1, animation2, child) {
        return Text('todo 划入划出弹窗');
      };
    case DialogAnimation.popup:
      return (context, animation1, animation2, child) {
        return Text('todo 弹入');
      };
    case DialogAnimation.leapOut:
      return (context, animation1, animation2, child) {
        final position =
            Tween<Offset>(begin: Offset(0.0, 0.15), end: Offset.zero).animate(
              CurvedAnimation(
                parent: animation1,
                curve: Curves.easeOutBack,
                //reverseCurve: Curves.easeIn,
              ),
            );

        final opacity = CurvedAnimation(
          parent: animation1,
          curve: Interval(0.2, 0.8),
        );

        final turns = Tween(begin: -0.025, end: 0.0).animate(
          CurvedAnimation(
            parent: animation1,
            curve: Interval(0.2, 0.8, curve: Curves.easeOutBack),
          ),
        );

        return SlideTransition(
          position: position,
          child: FadeTransition(
            opacity: opacity,
            child: RotationTransition(
              turns: turns,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 2,
                  sigmaY: 2,
                  tileMode: TileMode.mirror,
                ),
                child: child,
              ),
            ),
          ),
        );
      };
  }
}

Future<T?> showAnimatedDialog<T extends Object?>({
  BuildContext? context,
  DialogAnimation animationType = DialogAnimation.leapOut,
  bool barrierDismissible = true,
  String barrierLabel = '',
  Color barrierColor = const Color(0x80000000),
  Duration transitionDuration = const Duration(milliseconds: 350),
  required Widget Function(BuildContext, Animation<double>, Animation<double>)
  pageBuilder,
  bool useRootNavigator = true,
  bool fullscreenDialog = false,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  bool? requestFocus,
}) {
  context = PageKeyProvider.shellKey.currentContext ?? context;
  if (context == null) throw StateError('Context没有找到，请提供Context或在AppShell中使用');
  return showGeneralDialog<T>(
    transitionDuration: transitionDuration,
    context: context,
    barrierLabel: barrierLabel,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    useRootNavigator: useRootNavigator,
    fullscreenDialog: fullscreenDialog,
    requestFocus: requestFocus,
    anchorPoint: anchorPoint,
    routeSettings: routeSettings,
    transitionBuilder: matchAnimation(animationType),
    pageBuilder: pageBuilder,
  );
}

enum ConfirmationType { warning, notification }

/// 旧确认弹窗入口：薄委托 [CuDialog.show]，保留签名避免一次性改爆调用点
///
/// 与旧行为的两点差异：遮罩统一用皮肤 barrier（不再给警告单独染红）；
/// [action] 在对话框关闭后执行（先关再跑回调，回调里推新弹层不会被连带关掉）
Future<T?> showConfirmationPopup<T extends Object?>({
  BuildContext? context,
  required ConfirmationType type,
  String? title,
  required String content,
  Widget? widgetContent,
  required VoidCallback action,
}) async {
  final warning = type == ConfirmationType.warning;
  await CuDialog.show(
    context,
    kind: warning ? CuDialogKind.warning : CuDialogKind.confirm,
    title: title ?? (context?.maybeL10n ?? AppL10n.current).commonConfirm,
    message: widgetContent == null ? content : null,
    content: widgetContent,
    actions: [
      CuDialogAction(label: (context?.maybeL10n ?? AppL10n.current).commonCancel),
      CuDialogAction(
        label: (context?.maybeL10n ?? AppL10n.current).commonConfirm,
        style: warning
            ? CuDialogActionStyle.danger
            : CuDialogActionStyle.primary,
        onTap: action,
      ),
    ],
    // 旧入口点遮罩一直可关，薄委托不动这个行为
    barrierDismissible: true,
  );
  return null;
}

Future<T?> showDefaultDialogPopup<T extends Object?>({
  required Widget Function(BuildContext, Animation<double>, Animation<double>)
  pageBuilder,
  BoxConstraints? constraints,
  EdgeInsetsGeometry? padding,
  ({double? width, double? height})? boxRate,
}) {
  final key = PageKeyProvider.shellKey;
  final context = key.currentContext;
  if (context == null) throw Exception('未找到全局 context');
  final theme = Theme.of(context);
  final colors = AppColors.of(context);

  final size = MediaQuery.of(context).size;

  final width = (boxRate?.width ?? 0.75) * size.width;
  final height = (boxRate?.height ?? 0.6) * size.height;

  final c = constraints ?? BoxConstraints(maxWidth: width, maxHeight: height);

  return showAnimatedDialog<T>(
    context: context,
    pageBuilder: (context, a1, a2) {
      return Center(
        child: Material(
          elevation: 8,
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(8),
              border: Border(
                top: BorderSide(color: colors.border, width: 1.5),
                left: BorderSide(color: colors.border, width: 0.75),
                right: BorderSide(color: colors.border, width: 0.75),
              ),
            ),
            child: ConstrainedBox(
              constraints: c,
              child: pageBuilder.call(context, a1, a2),
            ),
          ),
        ),
      );
    },
  );
}
