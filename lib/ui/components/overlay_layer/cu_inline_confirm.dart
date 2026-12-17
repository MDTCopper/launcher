import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// [CuInlineConfirm] 的外部控制器：传入后触发控件保留自身悬停 / 按压 / 波纹反馈，
/// 由调用方在 `onTap` 中调用 [toggle] / [open] / [dismiss] 控制气泡显隐。
class CuInlineConfirmController {
  _CuInlineConfirmState? _state;

  bool get isOpen => _state?._open ?? false;

  void open() => _state?._show();

  void dismiss() => _state?._dismiss();

  void toggle() => _state?._onTriggerTap();

  void _attach(_CuInlineConfirmState state) {
    _state = state;
  }

  void _detach(_CuInlineConfirmState state) {
    if (_state == state) {
      _state = null;
    }
  }
}

/// 轻量危险动作的二次确认气泡：替代确认对话框，用在比对话框轻的地方
///
/// 桌面与移动端统一为点击触发：单击触发控件弹出气泡，点确认才执行，
/// 点取消 / 再次点击触发控件 / 点空白 / 按 Esc 收起
///
/// - 传入 [controller] 时：保留 [child] 原生悬停、按压与波纹反馈，由调用方在
///   `onTap` 中调用 `controller.toggle()`；
/// - 未传 [controller] 时：触发控件自身的点击由本组件接管，只负责开关气泡，
///   child 只做视觉展示。
class CuInlineConfirm extends StatefulWidget {
  const CuInlineConfirm({
    super.key,
    required this.hint,
    required this.confirmLabel,
    required this.onConfirm,
    required this.child,
    this.controller,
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

  /// 可选外部控制器：传入后不屏蔽 [child] 指针事件，保留其悬停与波纹反馈
  final CuInlineConfirmController? controller;

  @override
  State<CuInlineConfirm> createState() => _CuInlineConfirmState();
}

class _CuInlineConfirmState extends State<CuInlineConfirm> {
  final PopupOverlayController _controller = PopupOverlayController();
  bool _open = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(covariant CuInlineConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    super.dispose();
  }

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
    // 传入 controller 时保留 child 原生悬停与波纹；否则由外层接管点击
    final Widget trigger = widget.controller != null
        ? widget.child
        : MouseRegion(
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
      // 触发控件的点击由 _onTriggerTap 管，支持 Esc 收起；锚点自身微缩/微扩时不关闭
      dismissOnAnchorTap: false,
      dismissOnAnchorResize: false,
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
        .min(312.0, MediaQuery.sizeOf(context).width - 24)
        .clamp(160.0, 312.0);

    return ConstrainedBox(
      key: CuInlineConfirm.bubbleKey,
      constraints: BoxConstraints(maxWidth: maxBubbleWidth),
      child: IntrinsicWidth(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 11),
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
            spacing: AppSpacing.related + 2,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: AppSpacing.tight + 2,
                children: [
                  Icon(
                    CuIcons.warning,
                    size: 18,
                    color: skin.danger,
                  ),
                  Flexible(
                    child: Text(
                      widget.hint,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: (textTheme.bodyMedium ?? const TextStyle())
                          .copyWith(
                            fontSize: 13.5,
                            color: colors.itemPrimary,
                            height: 1.4,
                          ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: AppSpacing.tight,
                children: [
                  CuButton(
                    key: CuInlineConfirm.cancelKey,
                    label: (context.maybeL10n ?? AppL10n.current).commonCancel,
                    icon: CuIcons.close,
                    kind: CuButtonKind.quiet,
                    size: CuButtonSize.compact,
                    onTap: _dismiss,
                  ),
                  CuButton(
                    key: CuInlineConfirm.confirmKey,
                    label: widget.confirmLabel,
                    icon: Icons.circle_outlined,
                    kind: CuButtonKind.solid,
                    size: CuButtonSize.compact,
                    danger: true,
                    onTap: _confirm,
                  ),
                ],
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
