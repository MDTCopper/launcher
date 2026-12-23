import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 图标按钮（统一 8px 圆角 + 36px 常规 / 28px 紧凑两档）
class CuIconButton extends StatelessWidget {
  const CuIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.size = AppControlHeight.standard,
    this.iconSize = 18,
    this.plain = false,
    this.hint,
    this.rotationTurns = 0.0,
  });

  /// 紧凑档（28×28，图标 18px）：用于顶栏工具、卡片角标小钮、行内次级小钮
  const CuIconButton.compact({
    super.key,
    required this.icon,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.iconSize = 18,
    this.plain = false,
    this.hint,
    this.rotationTurns = 0.0,
  }) : size = AppControlHeight.compact;

  final IconData icon;
  final VoidCallback? onTap;
  final bool enabled;
  final bool selected;

  /// 热区边长，默认常规档 36（与 CuButton / 输入框齐平）；紧凑场景用 [CuIconButton.compact]（28）
  final double size;

  final double iconSize;

  /// 是否带底色
  final bool plain;

  final String? hint;

  /// 图标旋转圈数（收纳按钮用：展开 0 圈、收起 0.5 圈）
  final double rotationTurns;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final isSelected = selected || plain;
    final foreground = isSelected && enabled
        ? skin.accentText
        : (enabled ? skin.textSecondary : skin.textDisabled);
    Widget iconWidget = Icon(icon, size: iconSize, color: foreground);
    if (rotationTurns != 0) {
      iconWidget = AnimatedRotation(
        turns: rotationTurns,
        duration: const Duration(milliseconds: 250),
        curve: Curves.ease,
        child: iconWidget,
      );
    }
    final button = ReboundContainer(
      onTap: enabled ? (onTap ?? () {}) : null,
      pressedScale: 0.94,
      borderRadius: BorderRadius.circular(CuRadius.control),
      backgroundColor: isSelected ? skin.selected : Colors.transparent,
      highlightColor: enabled ? skin.pressed : Colors.transparent,
      padding: EdgeInsets.all((size - iconSize) / 2),
      child: iconWidget,
    );
    final hintText = hint;
    if (hintText != null && hintText.isNotEmpty) {
      return HintLayer(hint: hintText, child: button);
    }
    return button;
  }
}
