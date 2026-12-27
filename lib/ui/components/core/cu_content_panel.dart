import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 标准内容卡：**标题在卡片之外**（设计层 `TemplateSection` 的口径），
/// 卡体 = 卡面底 + 圆角 + 1px 描边 + 12 模糊阴影；标题左缩进 4、与卡相距 8。
///
/// 页面里「一块内容」统一用它：
/// - 标题行在卡外（[title] / [subtitle] / [trailing]）
/// - 卡内默认内衬 12（[padding]），多条内容用 [children] + [spacing]
/// - [flush]：列表整块贴边（内衬归零，[headerDivider] 在标题行下加线需要卡内标题）
class CuContentPanel extends StatelessWidget {
  const CuContentPanel({
    super.key,
    this.title,
    this.subtitle,
    this.titleHelpTooltip,
    this.trailing,
    this.child,
    this.children = const [],
    this.padding = const EdgeInsets.all(CuSpace.md),
    this.spacing = CuSpace.sm,
    this.divider = false,
    this.flush = false,
    this.margin = const EdgeInsets.only(bottom: CuSpace.md),
  });

  final String? title;
  final String? subtitle;
  final String? titleHelpTooltip;
  final Widget? trailing;
  final Widget? child;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final bool divider;
  final bool flush;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);

    Widget? body;
    if (child != null) {
      body = flush ? child : Padding(padding: padding, child: child);
    } else if (children.isNotEmpty) {
      final column = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: divider ? 0 : spacing,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (divider && i > 0)
              Divider(height: 1, thickness: 1, color: skin.border),
            children[i],
          ],
        ],
      );
      Widget content = flush ? column : Padding(padding: padding, child: column);
      if (divider) {
        content = CuListTileStyle(
          borderRadius: BorderRadius.zero,
          child: content,
        );
      }
      body = content;
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CuSpace.sm,
        children: [
          if (title != null || subtitle != null || trailing != null)
            Padding(
              padding: const EdgeInsets.only(left: CuSpace.xs),
              child: Row(
                spacing: CuSpace.sm,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: CuSpace.xxs,
                      children: [
                        if (title != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: CuSpace.xs,
                            children: [
                              Flexible(
                                child: Text(
                                  title!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CuType.section.copyWith(
                                    color: skin.textPrimary,
                                  ),
                                ),
                              ),
                              if (titleHelpTooltip != null &&
                                  titleHelpTooltip!.isNotEmpty)
                                _TitleHelpButton(message: titleHelpTooltip!),
                            ],
                          ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: CuType.caption.copyWith(
                              color: skin.textTertiary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: skin.surface,
              borderRadius: BorderRadius.circular(CuRadius.card),
              border: Border.all(color: skin.border),
              boxShadow: [
                BoxShadow(
                  color: skin.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CuRadius.card),
              child: body ?? const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

/// 标题旁无背景问号提示按钮：单击/点按即展示 Tooltip 解释
class _TitleHelpButton extends StatefulWidget {
  const _TitleHelpButton({required this.message});

  final String message;

  @override
  State<_TitleHelpButton> createState() => _TitleHelpButtonState();
}

class _TitleHelpButtonState extends State<_TitleHelpButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return Tooltip(
      message: widget.message,
      triggerMode: TooltipTriggerMode.tap,
      preferBelow: false,
      verticalOffset: 12,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      showDuration: const Duration(seconds: 6),
      decoration: BoxDecoration(
        color: skin.surface,
        borderRadius: BorderRadius.circular(CuRadius.control),
        border: Border.all(color: skin.border),
        boxShadow: [
          BoxShadow(
            color: skin.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      textStyle: CuType.caption.copyWith(
        color: skin.textPrimary,
        height: 1.45,
      ),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(
            CuIcons.helpCircle,
            size: 15,
            color: _hovered ? skin.textPrimary : skin.textTertiary,
          ),
        ),
      ),
    );
  }
}
