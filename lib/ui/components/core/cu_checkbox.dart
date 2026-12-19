import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 复选胶囊高度档位：compact(28) / standard(36)
enum CuCheckboxSize { compact, standard }

/// 复选组件（核心原子控件）
///
/// 两种形态共享同一套铜色视觉语言与回弹交互：
/// - **带文字 / 图标**：呈现为可切换的圆角胶囊按钮（参考版本克隆页的多选按钮：
///   未选为沉底面，选中为实心主题色 + 左侧勾选图标平滑动效，整块可点）；
/// - **纯方框（无文字无图标）**：呈现为 20×20 柔角方框，适用于列表多选槽位。
///
/// [value] 支持三态：`true` 选中 / `false` 未选 / `null` 半选（不变）。
class CuCheckbox extends StatelessWidget {
  const CuCheckbox({
    super.key,
    required this.value,
    this.label,
    this.icon,
    this.onChanged,
    this.enabled = true,
    this.hint,
    this.iconColor,
    this.size = CuCheckboxSize.standard,
  });

  /// `true` 选中 / `false` 未选 / `null` 半选（不变）
  final bool? value;
  final String? label;
  final IconData? icon;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final String? hint;
  final Color? iconColor;
  final CuCheckboxSize size;

  bool get _hasPillContent => label != null || icon != null;

  void _handleTap() {
    if (!enabled || onChanged == null) return;
    onChanged!(value != true);
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final canTap = enabled && onChanged != null;

    Widget widget = _hasPillContent
        ? _buildPill(skin, canTap: canTap)
        : _buildBox(skin, canTap: canTap);

    final hintText = hint;
    if (hintText != null && hintText.isNotEmpty) {
      widget = HintLayer(hint: hintText, child: widget);
    }
    return CuPressableHoverGuard(active: canTap, child: widget);
  }

  Widget _buildPill(TemplateSkin skin, {required bool canTap}) {
    final checked = value == true;
    final indeterminate = value == null;

    final (height, iconSize, horizontalPadding, gap) = switch (size) {
      CuCheckboxSize.compact => (AppControlHeight.compact, 15.0, 10.0, 6.0),
      CuCheckboxSize.standard => (
        AppControlHeight.standard,
        16.0,
        14.0,
        TemplateSpace.sm,
      ),
    };

    final Color background;
    final Color foreground;
    final Color? borderColor;
    if (!enabled) {
      background = checked
          ? skin.solidDisabledSurface
          : skin.standardDisabledSurface;
      foreground = skin.textDisabled;
      borderColor = checked ? null : skin.controlBorderDisabled;
    } else if (checked) {
      background = skin.accent;
      foreground = skin.onAccent;
      borderColor = null;
    } else if (indeterminate) {
      background = skin.accentTint;
      foreground = skin.onAccentTint;
      borderColor = skin.accent;
    } else {
      background = skin.sunken;
      foreground = skin.textPrimary;
      borderColor = skin.border;
    }

    final solidHover = checked && enabled;
    final radius = BorderRadius.circular(TemplateRadius.control);
    final showStatusIcon = checked || indeterminate;
    final statusIcon = indeterminate ? CuIcons.remove : CuIcons.check;

    return ReboundContainer(
      onTap: canTap ? _handleTap : null,
      pressedScale: 0.96,
      borderRadius: radius,
      backgroundColor: background,
      hoverColor: !canTap
          ? Colors.transparent
          : solidHover
          ? skin.solidHoverOn(background)
          : skin.hoverOn(background),
      highlightColor: !canTap
          ? Colors.transparent
          : solidHover
          ? skin.solidPressedOn(background)
          : skin.pressedOn(background),
      padding: EdgeInsets.zero,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        decoration: BoxDecoration(
          borderRadius: radius,
          // 始终保留 1px 边框占位，避免选中/未选切换时水平宽度跳变 2px
          border: Border.all(
            color: borderColor ?? Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (icon != null)
              Padding(
                padding: EdgeInsets.only(right: label != null ? gap : 0),
                child: SizedBox(
                  width: iconSize,
                  height: iconSize,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 140),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.78, end: 1.0)
                            .animate(animation),
                        child: child,
                      ),
                    ),
                    child: showStatusIcon
                        ? Icon(
                            statusIcon,
                            key: ValueKey('status_$indeterminate'),
                            size: iconSize,
                            color: foreground,
                          )
                        : Icon(
                            icon,
                            key: const ValueKey('leading_icon'),
                            size: iconSize,
                            color: enabled
                                ? (iconColor ?? skin.textSecondary)
                                : skin.textDisabled,
                          ),
                  ),
                ),
              )
            else
              AnimatedSize(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: showStatusIcon
                    ? Padding(
                        padding: EdgeInsets.only(right: gap),
                        child: Icon(
                          statusIcon,
                          size: iconSize,
                          color: foreground,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            if (label != null)
              Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    (size == CuCheckboxSize.compact
                            ? TemplateType.caption
                            : TemplateType.item)
                        .copyWith(
                          color: foreground,
                          // 保持字重一致，避免选中态文字宽度变化导致邻近元素抖动
                          fontWeight: FontWeight.w500,
                        ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBox(TemplateSkin skin, {required bool canTap}) {
    const boxSize = 20.0;
    const boxRadius = BorderRadius.all(Radius.circular(6));
    final checked = value == true;
    final indeterminate = value == null;

    final Color fill;
    final Color? border;
    if (!enabled) {
      fill = value == false ? skin.standardDisabledSurface : skin.solidDisabledSurface;
      border = checked ? null : skin.controlBorderDisabled;
    } else if (indeterminate) {
      fill = skin.accentTint;
      border = skin.accent;
    } else if (checked) {
      fill = skin.accent;
      border = null;
    } else {
      fill = skin.sunken;
      border = skin.controlBorder;
    }

    final solidHover = checked && enabled;

    return ReboundContainer(
      onTap: canTap ? _handleTap : null,
      pressedScale: 0.9,
      borderRadius: boxRadius,
      backgroundColor: fill,
      hoverColor: !canTap
          ? Colors.transparent
          : solidHover
          ? skin.solidHoverOn(fill)
          : skin.hoverOn(fill),
      highlightColor: !canTap
          ? Colors.transparent
          : solidHover
          ? skin.solidPressedOn(fill)
          : skin.pressedOn(fill),
      padding: EdgeInsets.zero,
      child: Container(
        width: boxSize,
        height: boxSize,
        decoration: BoxDecoration(
          borderRadius: boxRadius,
          // 始终保留 1.5px 边框占位，避免边框突然出现/消失
          border: Border.all(color: border ?? Colors.transparent, width: 1.5),
        ),
        child: Center(
          child: AnimatedScale(
            scale: value == false ? 0.5 : 1.0,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: value == false ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              child: Icon(
                indeterminate ? CuIcons.remove : CuIcons.check,
                size: 13,
                color: !enabled
                    ? skin.textDisabled
                    : indeterminate
                    ? skin.onAccentTint
                    : skin.onAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
