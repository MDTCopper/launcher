import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本域的分组 / 段落标题行：可选图标 + 标题 + 右对齐尾部内容。
///
/// 提炼自版本选择页的两处手写排版与版本设置页的分节卡标题：
/// 1. 版本选择页宽屏侧栏顶部的「目录列表 / 分类列表」标题行（尾部放刷新按钮）；
/// 2. 版本设置页分节卡的标题行（icon + 标题 + 右侧说明文字，随后替换其私有
///    `_SectionHeader` 即可复用本组件）。
///
/// 只负责排版与语义色（16 图标用 [AppColors.itemHint]，标题默认
/// [TextTheme.titleSmall] + [AppColors.itemPrimary]）；点击、刷新状态等
/// 单页逻辑由调用方通过 [trailing] 传入，不做业务抽象。
class VersionSectionHeader extends StatelessWidget {
  const VersionSectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.trailing = const <Widget>[],
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.related,
      AppSpacing.related,
      AppSpacing.related,
      AppSpacing.inline,
    ),
    this.titleStyle,
    this.iconColor,
    this.trailingSpacing = AppSpacing.related,
  });

  /// 标题文案（如「目录列表」「分类列表」「启动设置」）
  final String title;

  /// 标题前的图标；不给就只出文字
  final IconData? icon;

  /// 右对齐的尾部内容（按钮 / 说明文字），与标题同一行
  final List<Widget> trailing;

  /// 标题行整体内衬；默认左右 8，适合放进卡面里
  final EdgeInsetsGeometry padding;

  /// 标题文字样式；默认 titleSmall + itemPrimary
  final TextStyle? titleStyle;

  /// 图标颜色；默认 itemHint
  final Color? iconColor;

  /// 尾部多个元素之间的间距
  final double trailingSpacing;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final style =
        titleStyle ?? textTheme.titleSmall?.copyWith(color: colors.itemPrimary);
    return Padding(
      padding: padding,
      child: Row(
        spacing: AppSpacing.related,
        children: [
          if (icon != null)
            Icon(
              icon,
              size: AppIconSize.inline,
              color: iconColor ?? colors.itemHint,
            ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (trailing.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: trailingSpacing,
              children: trailing,
            ),
        ],
      ),
    );
  }
}
