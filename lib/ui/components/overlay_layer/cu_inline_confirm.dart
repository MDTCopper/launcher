import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 轻量危险动作的二次确认气泡：替代确认对话框，用在比对话框轻的地方
///
/// 桌面：悬停触发控件 [hoverDelay] 后浮出气泡；触摸：单击触发控件浮出；
/// 气泡 = 一句后果说明 + 确认按钮，点确认才执行，移开鼠标 / 点空白收起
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

  /// 悬停后冒气泡的延迟（仅桌面鼠标）
  static const Duration hoverDelay = Duration(milliseconds: 320);

  /// 鼠标离开触发控件 / 气泡后的收起宽限，够鼠标跨过中间的缝隙
  static const Duration hideGrace = Duration(milliseconds: 180);

  /// 气泡进出场时长
  static const Duration animationDuration = Duration(milliseconds: 140);

  static const Key bubbleKey = ValueKey('cuInlineConfirmBubble');
  static const Key confirmKey = ValueKey('cuInlineConfirmConfirm');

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
  Timer? _showTimer;
  Timer? _hideTimer;
  bool _open = false;

  @override
  void dispose() {
    _showTimer?.cancel();
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleShow() {
    _cancelHide();
    if (_open || _showTimer != null) return;
    _showTimer = Timer(CuInlineConfirm.hoverDelay, () {
      _showTimer = null;
      _show();
    });
  }

  void _scheduleHide() {
    _showTimer?.cancel();
    _showTimer = null;
    if (!_open || _hideTimer != null) return;
    _hideTimer = Timer(CuInlineConfirm.hideGrace, () {
      _hideTimer = null;
      _dismiss();
    });
  }

  void _cancelHide() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  void _show() {
    if (!mounted || _open) return;
    _open = true;
    _controller.open();
  }

  void _dismiss() {
    _showTimer?.cancel();
    _showTimer = null;
    _cancelHide();
    if (!_open) return;
    _open = false;
    _controller.dismiss();
  }

  void _onTriggerTap() {
    if (_open) {
      _dismiss();
    } else {
      _cancelHide();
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
    Widget trigger = IgnorePointer(child: widget.child);
    // 鼠标悬停和触摸点击同时支持：没有鼠标的设备收不到 hover，走点击路径
    trigger = MouseRegion(
      onEnter: (_) => _scheduleShow(),
      onExit: (_) => _scheduleHide(),
      child: trigger,
    );
    trigger = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onTriggerTap,
      child: trigger,
    );

    return PopupOverlay(
      controller: _controller,
      animation: _buildAnimation,
      positionDelegate: const _InlineConfirmPositionDelegate(gap: 8),
      animationDuration: CuInlineConfirm.animationDuration,
      // 点外面只收起气泡，不让点击落到下面的控件上
      dismissOnTapOutside: true,
      consumeTapOutside: true,
      // 触发控件的点击由 _onTriggerTap 管，Esc 不抢页面焦点
      dismissOnAnchorTap: false,
      dismissOnEsc: false,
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
    final textTheme = Theme.of(context).textTheme;
    return MouseRegion(
      // 鼠标从触发控件移进气泡时取消收起，气泡里的按钮才点得到
      onEnter: (_) => _cancelHide(),
      onExit: (_) => _scheduleHide(),
      child: ConstrainedBox(
        key: CuInlineConfirm.bubbleKey,
        constraints: const BoxConstraints(maxWidth: 240),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: AppSpacing.related,
          ),
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: BorderRadius.circular(AppRadius.item),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.related,
            children: [
              Text(
                widget.hint,
                style: textTheme.labelMedium?.copyWith(
                  color: colors.itemSecondary,
                  height: 1.5,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: CuButton(
                  key: CuInlineConfirm.confirmKey,
                  label: widget.confirmLabel,
                  icon: Icons.check_rounded,
                  kind: CuButtonKind.solid,
                  danger: true,
                  onTap: _confirm,
                ),
              ),
            ],
          ),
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
