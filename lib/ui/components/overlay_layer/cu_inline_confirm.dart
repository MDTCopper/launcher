import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 轻量危险动作的二次确认气泡：替代确认对话框，用在比对话框轻的地方
///
/// 桌面与移动端统一为点击触发：单击触发控件弹出气泡，点确认才执行，
/// 点取消 / 再次点击触发控件 / 点空白 / 按 Esc 收起
///
/// 触发控件自身的点击由本组件接管，只负责开关气泡，不会执行任何动作；
/// 因此 child 只做视觉展示，不要再挂真实回调
class CuInlineConfirm extends StatefulWidget {
  const CuInlineConfirm({
    super.key,
    required this.hint,
    required this.confirmLabel,
    required this.onConfirm,
    required this.child,
  });

  /// 气泡进出场时长
  static const Duration animationDuration = Duration(milliseconds: 140);

  static const Key bubbleKey = ValueKey('cuInlineConfirmBubble');
  static const Key confirmKey = ValueKey('cuInlineConfirmConfirm');
  static const Key cancelKey = ValueKey('cuInlineConfirmCancel');

  /// 气泡里的后果说明
  final String hint;

  /// 气泡里的确认按钮文案
  final String confirmLabel;

  /// 点气泡确认后执行
  final VoidCallback onConfirm;

  /// 触发控件（通常是危险色的图标按钮 / 文字按钮）
  final Widget child;

  @override
  State<CuInlineConfirm> createState() => _CuInlineConfirmState();
}

class _CuInlineConfirmState extends State<CuInlineConfirm> {
  final PopupOverlayController _controller = PopupOverlayController();
  bool _open = false;

  void _show() {
    if (!mounted || _open) return;
    _open = true;
    _controller.open();
  }

  void _dismiss() {
    if (!_open) return;
    _open = false;
    _controller.dismiss();
  }

  void _onTriggerTap() {
    if (_open) {
      _dismiss();
    } else {
      _show();
    }
  }

  void _confirm() {
    _dismiss();
    widget.onConfirm();
  }

  @override
  Widget build(BuildContext context) {
    // 触发控件只留视觉：指针事件全部由外层接管，点它只开关气泡
    final Widget trigger = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTriggerTap,
        child: IgnorePointer(child: widget.child),
      ),
    );

    return PopupOverlay(
      controller: _controller,
      animation: _buildAnimation,
      positionDelegate: const _InlineConfirmPositionDelegate(gap: 8),
      animationDuration: CuInlineConfirm.animationDuration,
      screenPadding: const EdgeInsets.all(12),
      // 点外面只收起气泡，不让点击落到下面的控件上
      dismissOnTapOutside: true,
      consumeTapOutside: true,
      // 触发控件的点击由 _onTriggerTap 管，支持 Esc 收起
      dismissOnAnchorTap: false,
      dismissOnEsc: true,
      onClose: () {
        if (!mounted) return;
        _open = false;
      },
      overlayChildBuilder: (context, anchorRect) => _buildBubble(context),
      child: trigger,
    );
  }

  Widget _buildAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final curve = animation.status == AnimationStatus.reverse
            ? Curves.easeIn
            : Curves.easeOutCubic;
        final t = curve.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildBubble(BuildContext context) {
    final colors = AppColors.of(context);
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;
    final maxBubbleWidth = math
        .min(300.0, MediaQuery.sizeOf(context).width - 24)
        .clamp(160.0, 300.0);

    return ConstrainedBox(
      key: CuInlineConfirm.bubbleKey,
      constraints: BoxConstraints(
        minWidth: math.min(220.0, maxBubbleWidth),
        maxWidth: maxBubbleWidth,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.group),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: skin.shadow,
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related + 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.tight + 2,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: skin.danger,
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.hint,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemPrimary,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AppSpacing.tight,
              children: [
                CuButton(
                  key: CuInlineConfirm.cancelKey,
                  label: '取消',
                  kind: CuButtonKind.quiet,
                  onTap: _dismiss,
                ),
                CuButton(
                  key: CuInlineConfirm.confirmKey,
                  label: widget.confirmLabel,
                  kind: CuButtonKind.solid,
                  danger: true,
                  onTap: _confirm,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 气泡定位：优先放触发控件上方，放不下再翻到下方；横向居中并夹在屏幕内
class _InlineConfirmPositionDelegate extends PopupOverlayPositionDelegate {
  const _InlineConfirmPositionDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    var top = anchorRect.top - childSize.height - gap;
    if (top < padding.top) top = anchorRect.bottom + gap;
    var left = anchorRect.center.dx - childSize.width / 2;
    left = left
        .clamp(
          padding.left,
          math.max(
            padding.left,
            overlaySize.width - padding.right - childSize.width,
          ),
        )
        .toDouble();
    top = top
        .clamp(
          padding.top,
          math.max(
            padding.top,
            overlaySize.height - padding.bottom - childSize.height,
          ),
        )
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _InlineConfirmPositionDelegate || oldDelegate.gap != gap;
}
