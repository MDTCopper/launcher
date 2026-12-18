import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 通用子页 / 分项入口行：图标 + 标题 + 副标题 + 可选尾部信息 + 右向箭头（整行可点击）
///
/// 统一窄屏分项目录（设置 / 资源）与卡片内子页钻入入口（移动端运行环境、转到版本设置、
/// 安卓桥参数、开源许可等）的交互与视觉样式：
/// - 放在 [CuListPanel] 内时自动继承 [CuListTileStyle] 的 `BorderRadius.zero`，贴边铺满；
/// - 放在 [VersionSettingCard] / [CuContentPanel] 等有内衬的卡片内时自动带 `AppRadius.item` 圆角。
class CuEntryTile extends StatelessWidget {
  const CuEntryTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.trailingIcon = CuIcons.chevronRight,
    this.onTap,
    this.enabled = true,
    this.padding,
    this.borderRadius,
    this.hint,
  });

  /// 主标题
  final String title;

  /// 可选副标题 / 状态摘要
  final String? subtitle;

  /// 左侧图标（与 [leading] 互斥；同时传入时优先 [leading]）
  final IconData? icon;

  /// 自定义左侧组件（如头像、徽标等）
  final Widget? leading;

  /// 右向箭头前的附加组件（如状态徽标、计数等）
  final Widget? trailing;

  /// 最右侧指示图标，默认 [CuIcons.chevronRight]；传 `null` 隐藏
  final IconData? trailingIcon;

  final VoidCallback? onTap;
  final bool enabled;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final leadingWidget =
        leading ??
        (icon == null
            ? null
            : Icon(
                icon,
                size: AppIconSize.item,
                color: enabled ? colors.itemSecondary : colors.itemHint,
              ));

    final arrow = trailingIcon == null
        ? null
        : Icon(
            trailingIcon,
            size: AppIconSize.inline,
            color: colors.itemHint,
          );

    final Widget? trailingWidget;
    if (trailing != null && arrow != null) {
      trailingWidget = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [trailing!, arrow],
      );
    } else {
      trailingWidget = trailing ?? arrow;
    }

    return CuListTile(
      leading: leadingWidget,
      title: Text(title),
      subtitle: subtitle == null || subtitle!.isEmpty ? null : Text(subtitle!),
      trailing: trailingWidget,
      enabled: enabled,
      onTap: onTap,
      padding:
          padding ??
          const EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: AppSpacing.related + 2,
          ),
      borderRadius: borderRadius,
      hint: hint,
    );
  }
}
