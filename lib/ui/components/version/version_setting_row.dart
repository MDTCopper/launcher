import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的统一设置行：左侧标题 + 一句说明，右侧一个控件
///
/// 行高只有两档常量：横屏 / 宽屏下控件与标题同一行，统一 [height]；窄屏把
/// 分段 / 下拉 / 输入框这类宽控件折到第二行，统一 [stackedHeight]。同一分组里
/// 同类行高一致，靠这两个常量保证，不在调用点各写高度
///
/// 开关与只读文字这类窄控件始终走单行模式，窄屏下也不折行
class VersionSettingRow extends StatelessWidget {
  const VersionSettingRow({
    super.key,
    required this.title,
    required this.description,
    required this.control,
    this.controlWidth,
    this.stacked = false,
  });

  /// 单行行高
  static const double height = 64;

  /// 窄屏「标题说明在上、宽控件在下」的行高
  static const double stackedHeight = 108;

  /// 三格分段这类宽控件的默认占宽
  static const double controlWidthWide = 300;

  final String title;

  /// 一句话说明：取设置适配表 / 旧 tooltip 的口径，一行内说清这个开关做什么
  final String description;

  final Widget control;

  /// 单行模式下控件占宽；为空按控件固有宽（开关 / 只读文字 / 按钮）
  final double? controlWidth;

  /// 窄屏折行模式：标题说明在上、控件在下
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final titleBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
        ),
        Text(
          description,
          // 窄屏 / 堆叠行有第二行可用，说明尽量给全；宽屏一行本来就放得下
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );

    if (stacked) {
      return SizedBox(
        height: stackedHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.group),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              titleBlock,
              const SizedBox(height: AppSpacing.tight),
              SizedBox(width: double.infinity, child: control),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.group),
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(child: titleBlock),
            if (controlWidth != null)
              SizedBox(width: controlWidth, child: control)
            else
              control,
          ],
        ),
      ),
    );
  }
}
