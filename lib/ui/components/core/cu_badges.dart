import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 徽标 / 状态签：列表项右侧、列表卡角标、状态点后面的文字都用它
enum CuBadgeTone { neutral, accent, success, warning, danger, note }

class CuBadge extends StatelessWidget {
  const CuBadge({
    super.key,
    required this.label,
    this.tone = CuBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final CuBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final (color, textColor) = switch (tone) {
      CuBadgeTone.neutral => (skin.textTertiary, skin.textSecondary),
      CuBadgeTone.accent => (skin.accent, skin.accentText),
      CuBadgeTone.success => (skin.success, skin.success),
      CuBadgeTone.warning => (skin.warning, skin.warning),
      CuBadgeTone.danger => (skin.danger, skin.dangerText),
      CuBadgeTone.note => (skin.note, skin.noteText),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withAlpha((0.14 * 255).round()),
          skin.surface,
        ),
        borderRadius: BorderRadius.circular(CuRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: icon == null
            ? Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: CuType.micro.copyWith(color: textColor),
              )
            : Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: CuSpace.xs),
                        child: Icon(icon, size: 12, color: textColor),
                      ),
                    ),
                    TextSpan(text: label),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: CuType.micro.copyWith(color: textColor),
              ),
      ),
    );
  }
}

/// 状态点：在线 / 忙碌 / 离开 / 离线
enum CuStatusTone { online, busy, away, offline }

/// 状态点（可带文字）：好友在线点、服务连通性、任务状态灯
class CuStatusDot extends StatelessWidget {
  const CuStatusDot({
    super.key,
    this.tone = CuStatusTone.online,
    this.size = 8,
    this.label,
  });

  final CuStatusTone tone;
  final double size;
  final String? label;

  Color _color(CuSkin skin) => switch (tone) {
    CuStatusTone.online => skin.success,
    CuStatusTone.busy => skin.warning,
    CuStatusTone.away => skin.note,
    CuStatusTone.offline => skin.textTertiary,
  };

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: _color(skin), shape: BoxShape.circle),
    );
    if (label == null) return dot;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: CuSpace.xs,
      children: [
        dot,
        Text(
          label!,
          style: CuType.caption.copyWith(color: skin.textSecondary),
        ),
      ],
    );
  }
}

/// 数字徽章 / 未读圆点：导航栏角标、标签页计数
class CuCountBadge extends StatelessWidget {
  const CuCountBadge({
    super.key,
    this.count = 0,
    this.max = 99,
    this.dotOnly = false,
    this.tone = CuBadgeTone.accent,
  });

  final int count;
  final int max;

  /// 只要一个点（有未读但不想报数）
  final bool dotOnly;
  final CuBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final (bg, fg) = switch (tone) {
      CuBadgeTone.neutral => (skin.textTertiary, skin.surface),
      CuBadgeTone.success => (
        skin.success,
        skin.dark ? skin.sunken : skin.surface,
      ),
      CuBadgeTone.warning => (
        skin.warning,
        skin.dark ? skin.sunken : skin.surface,
      ),
      CuBadgeTone.danger => (skin.danger, skin.onDanger),
      CuBadgeTone.note => (
        skin.note,
        skin.dark ? skin.sunken : skin.surface,
      ),
      CuBadgeTone.accent => (skin.accent, skin.onAccent),
    };
    if (dotOnly) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      );
    }
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CuRadius.pill),
      ),
      // Center(widthFactor: 1) 让它按内容收窄：只给 alignment 的话，Wrap 里会被拉满整行
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          count > max ? '$max+' : '$count',
          style: CuType.micro.copyWith(color: fg),
        ),
      ),
    );
  }
}

/// 胶囊标签：版本 tag、模组标签、可点选筛选项
class CuChip extends StatelessWidget {
  const CuChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.onClose,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final background = selected ? skin.accentTint : Colors.transparent;
    final foreground = selected ? skin.onAccentTint : skin.textSecondary;
    final borderColor = selected ? Colors.transparent : skin.border;
    return ReboundContainer(
      onTap: onTap,
      pressedScale: 0.96,
      borderRadius: BorderRadius.circular(CuRadius.pill),
      backgroundColor: background,
      hoverColor: onTap == null ? Colors.transparent : skin.hoverOn(background),
      highlightColor: onTap == null ? Colors.transparent : skin.pressed,
      padding: const EdgeInsets.symmetric(
        horizontal: CuSpace.sm,
        vertical: CuSpace.xs,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CuRadius.pill),
          border: Border.all(color: borderColor),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: CuSpace.sm,
          vertical: 3,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: CuSpace.xs,
          children: [
            if (icon != null) Icon(icon, size: 13, color: foreground),
            Text(
              label,
              style: CuType.caption.copyWith(color: foreground),
            ),
            if (onClose != null)
              GestureDetector(
                onTap: onClose,
                child: Icon(CuIcons.close, size: 12, color: foreground),
              ),
          ],
        ),
      ),
    );
  }
}
