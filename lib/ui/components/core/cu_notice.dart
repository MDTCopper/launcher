import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

enum CuNoticeTone { info, success, warning, danger, note }

/// 提示条：靠底色与左边一道强调线，不靠描边把整条圈起来
///
/// 2026-11-05 补：语气（info / success / warning / danger）、可关闭、行内动作——
/// 覆盖度审计 P0-10（原来的静态一条替代不了错误 / 成功这些场景）
class CuNotice extends StatelessWidget {
  const CuNotice({
    super.key,
    required this.text,
    this.tone = CuNoticeTone.info,
    this.icon,
    this.title,
    this.action,
    this.onClose,
  });

  final String text;
  final CuNoticeTone tone;

  /// 不给就按语气取默认图标
  final IconData? icon;
  final String? title;

  /// 行内动作，一般是一个安静的按钮
  final Widget? action;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final (bar, iconColor) = switch (tone) {
      CuNoticeTone.info => (skin.accent, skin.accentText),
      CuNoticeTone.success => (skin.success, skin.success),
      CuNoticeTone.warning => (skin.warning, skin.warning),
      CuNoticeTone.danger => (skin.danger, skin.dangerText),
      CuNoticeTone.note => (skin.note, skin.noteText),
    };
    final resolvedIcon =
        icon ??
        switch (tone) {
          CuNoticeTone.info => CuIcons.info,
          CuNoticeTone.success => CuIcons.checkCircle,
          CuNoticeTone.warning => CuIcons.warning,
          CuNoticeTone.danger => CuIcons.error,
          CuNoticeTone.note => CuIcons.lightbulb,
        };
    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        if (title != null)
          Text(
            title!,
            style: CuType.item.copyWith(
              color: skin.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        Text(
          text,
          style: CuType.caption.copyWith(
            color: skin.textSecondary,
          ),
        ),
      ],
    );

    final closeButton = onClose == null
        ? null
        : CuIconButton(
            icon: CuIcons.close,
            size: 24,
            iconSize: 14,
            hint: '关闭',
            onTap: onClose,
          );

    // 外面不再自带边距：它是卡里的一项，间距由卡片自己（`TemplateSection.spacing`）管
    return DecoratedBox(
      decoration: BoxDecoration(
        color: skin.sunken,
        borderRadius: BorderRadius.circular(CuRadius.card),
        border: Border(left: BorderSide(color: bar, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CuSpace.lg,
          vertical: CuSpace.md,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context)) ||
                constraints.maxWidth < 460;
            if (action != null && compact) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: CuSpace.sm,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: CuSpace.md,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(resolvedIcon, size: 18, color: iconColor),
                      ),
                      Expanded(child: textBlock),
                      if (closeButton != null) closeButton,
                    ],
                  ),
                  Align(alignment: Alignment.centerRight, child: action!),
                ],
              );
            }

            return Row(
              spacing: CuSpace.md,
              children: [
                Icon(resolvedIcon, size: 18, color: iconColor),
                Expanded(child: textBlock),
                if (action != null) action!,
                if (closeButton != null) closeButton,
              ],
            );
          },
        ),
      ),
    );
  }
}

