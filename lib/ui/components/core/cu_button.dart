import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/pages/design/template_widgets.dart';
import 'package:flutter/material.dart';

/// 按钮观感：实心（主行动）/ 面（次级）/ 静音（弱化）
enum CuButtonKind { solid, plain, quiet }

/// 按钮高度三档：compact(28) / standard(36) / large(44)
enum CuButtonSize { compact, standard, large }

/// 内核按钮：**直接复用设计层 [TemplateButton]**（视觉真源），
/// 保证实心/面/静音三档、28/36/44 三档固定高、8px 统一圆角、悬停压暗、按下更深一档、禁用态与设计样张一致。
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
  final bool danger;
  final VoidCallback? onTap;
  final bool enabled;
  final bool expanded;

  /// 悬停提示（可选）
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final button = TemplateButton(
      skin: cuSkinOf(context),
      label: label,
      icon: icon ?? Icons.circle_outlined,
      kind: switch (kind) {
        CuButtonKind.solid => TemplateButtonKind.solid,
        CuButtonKind.plain => TemplateButtonKind.plain,
        CuButtonKind.quiet => TemplateButtonKind.quiet,
      },
      size: switch (size) {
        CuButtonSize.compact => TemplateButtonSize.compact,
        CuButtonSize.standard => TemplateButtonSize.standard,
        CuButtonSize.large => TemplateButtonSize.large,
      },
      danger: danger,
      onTap: onTap,
      enabled: enabled,
      expanded: expanded,
    );

    final hintText = hint;
    if (hintText == null || hintText.isEmpty) return button;
    return HintLayer(hint: hintText, child: button);
  }
}
