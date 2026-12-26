import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 按钮观感：实心（主行动）/ 面（次级）/ 静音（弱化）
enum CuButtonKind { solid, plain, quiet }

/// 按钮高度三档：compact(28) / standard(36) / large(44)
enum CuButtonSize { compact, standard, large }

class CuButton extends StatelessWidget {
  const CuButton({
    super.key,
    required this.label,
    this.icon,
    this.kind = CuButtonKind.solid,
    this.size = CuButtonSize.standard,
    this.danger = false,
    this.onTap,
    this.enabled = true,
    this.expanded = false,
    this.hint,
  });

  final String label;
  final IconData? icon;
  final CuButtonKind kind;
  final CuButtonSize size;

  /// 危险标识：面不变，底 / 字换成危险的语义色
  final bool danger;
  final VoidCallback? onTap;
  final bool enabled;

  /// 撑满可用宽度、内容居中（任务卡底部那排等宽按钮用）
  ///
  /// 非 expanded 时按钮按内容定宽；但父级给了固定宽 / stretch 时内容同样居中
  final bool expanded;

  /// 悬停提示（可选）
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final (height, iconSize, horizontalPadding, gap) = switch (size) {
      CuButtonSize.compact => (
        AppControlHeight.compact,
        16.0,
        10.0,
        6.0,
      ),
      CuButtonSize.standard => (
        AppControlHeight.standard,
        18.0,
        14.0,
        CuSpace.sm,
      ),
      CuButtonSize.large => (
        AppControlHeight.large,
        20.0,
        20.0,
        CuSpace.sm,
      ),
    };
    final (background, foreground) = switch (kind) {
      CuButtonKind.solid =>
        enabled
            ? (
                danger ? skin.danger : skin.accent,
                danger ? skin.onDanger : skin.onAccent,
              )
            : (
                danger
                    ? skin.danger.withAlpha((0.12 * 255).round())
                    : skin.solidDisabledSurface,
                skin.textDisabled,
              ),
      CuButtonKind.plain => (
        enabled ? skin.sunken : skin.standardDisabledSurface,
        enabled
            ? (danger ? skin.dangerText : skin.textPrimary)
            : skin.textDisabled,
      ),
      CuButtonKind.quiet => (
        Colors.transparent,
        enabled
            ? (danger ? skin.dangerText : skin.textSecondary)
            : skin.textDisabled,
      ),
    };
    // 实心上的状态要更明显，而且是「压暗」而不是按主题方向（见 solidHoverOn）
    final solid = kind == CuButtonKind.solid && enabled;

    final button = ReboundContainer(
      onTap: enabled ? (onTap ?? () {}) : null,
      backgroundColor: background,
      hoverColor: !enabled
          ? Colors.transparent
          : solid
          ? skin.solidHoverOn(background)
          : skin.hoverOn(background),
      highlightColor: !enabled
          ? Colors.transparent
          : solid
          ? skin.solidPressedOn(background)
          : skin.pressedOn(background),
      pressedScale: 0.96,
      borderRadius: BorderRadius.circular(CuRadius.control),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      // 文字样式走 Text.style 合并环境样式；整层换 DefaultTextStyle 会把字体族一起丢掉
      child: SizedBox(
        height: height,
        child: IconTheme(
          data: IconThemeData(color: foreground, size: iconSize),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            // 内容始终居中：父级用固定宽 / stretch 把按钮撑得比内容宽时不贴左
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: gap,
            children: [
              if (icon != null) Icon(icon),
              if (expanded)
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CuType.item.copyWith(
                      fontSize: size == CuButtonSize.compact ? 12.5 : null,
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  label,
                  style: CuType.item.copyWith(
                    fontSize: size == CuButtonSize.compact ? 12.5 : null,
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final hintText = hint;
    if (hintText == null || hintText.isEmpty) return button;
    return HintLayer(hint: hintText, child: button);
  }
}
