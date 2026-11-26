import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 内存占用与分配：**一条**轨道同时表达「系统占用」与「将为游戏分配」
///
/// 轨道从左到右：
/// - 中性色段：系统当前已占用（含全局占用），按 `usedGB / totalGB` 取比例
/// - 强调色段：本游戏分配到的内存，按 `allocatedGB / totalGB` 取比例（画在已占用段之上，
///   分配超出占用时单独露出来）
/// - 剩余为未占用
///
/// 只保留这一条，不再有第二条「系统已用」轨；文字用「已占用」而不是「系统已用」
class CuMemoryUsage extends StatelessWidget {
  const CuMemoryUsage({
    super.key,
    required this.totalGB,
    required this.usedGB,
    required this.allocatedGB,
    this.height = 10,
    this.usedLabel,
    this.allocatedLabel,
  });

  /// 轨道底条高度
  final double height;

  final double totalGB;
  final double usedGB;
  final double allocatedGB;

  /// 左侧说明：默认「已占用 x / y GB（z%）」
  final String? usedLabel;

  /// 右侧说明：默认「将为游戏分配 x GB」
  final String? allocatedLabel;

  static const Key trackKey = ValueKey('cu-memory-usage-track');
  static const Key usedFillKey = ValueKey('cu-memory-usage-used-fill');
  static const Key allocatedFillKey = ValueKey(
    'cu-memory-usage-allocated-fill',
  );

  /// 已占用比例（0~1）
  double get usedRatio => totalGB <= 0 ? 0 : (usedGB / totalGB).clamp(0.0, 1.0);

  /// 分配比例（0~1）
  double get allocatedRatio =>
      totalGB <= 0 ? 0 : (allocatedGB / totalGB).clamp(0.0, 1.0);

  String get _usedText =>
      usedLabel ??
      '已占用 ${usedGB.toStringAsFixed(1)} / ${totalGB.toStringAsFixed(1)} GB'
          '（${(usedRatio * 100).toStringAsFixed(1)}%）';

  String get _allocatedText =>
      allocatedLabel ?? '将为游戏分配 ${allocatedGB.toStringAsFixed(1)} GB';

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final secondaryStyle = textTheme.bodySmall?.copyWith(
      color: colors.itemSecondary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: SizedBox(
                key: trackKey,
                height: height,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: colors.lowBackgroundOnCard),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: width * usedRatio,
                      child: ColoredBox(
                        key: usedFillKey,
                        color: colors.itemSecondary.withValues(alpha: 0.55),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: width * allocatedRatio,
                      child: ColoredBox(
                        key: allocatedFillKey,
                        color: colors.interactive,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(child: Text(_usedText, style: secondaryStyle)),
            Text(_allocatedText, style: secondaryStyle),
          ],
        ),
      ],
    );
  }
}
