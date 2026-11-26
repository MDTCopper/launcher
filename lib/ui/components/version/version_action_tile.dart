import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本域的列表操作行：图标 + 文字 + 点击，危险项用错误色。
///
/// 提炼自版本选择页宽屏侧栏底部的操作列表（添加目录 / 导入本地游戏 /
/// 扫描 Steam 版）：列表行排版（内衬 8、图标 20、圆角 8）与目录条目一致，
/// 直接调用页面原有操作、不经过二级菜单。
///
/// 第二个使用方：版本设置页的操作区（版本信息面板下方的操作随后会从横排
/// 按钮改为同款列表行）——两处共用同一套行高 / 语义色 / 按压反馈。
/// 只做排版，业务动作由 [onTap] 传入。
class VersionActionTile extends StatelessWidget {
  const VersionActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 破坏性操作（如删除）：图标与文字用 [AppColors.error]
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final color = danger ? colors.error : colors.itemPrimary;
    return CuPressable(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.related),
      // 列表行圆角走条目级令牌（与目录条目 / 菜单项同档）
      borderRadius: BorderRadius.circular(AppRadius.item),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(icon, size: AppIconSize.item, color: color),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelLarge?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
