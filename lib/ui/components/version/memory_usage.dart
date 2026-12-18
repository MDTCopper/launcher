import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 内存占用与分配条（**内存领域组件**，不属于 core/`cu_` 通用内核）
///
/// 命名/位置（2026-11-29 用户定「cu_xxx 是底层通用组件 core，其他组件是从这里
/// 开始延伸的」）：放到 `components/version/` 并改名 [MemoryUsageBar]——
/// 它只服务「版本设置 · 启动设置」的内存卡，和 `version/` 下其它版本域组件同层。
///
/// 一条轨道同时表达「已占用」与「将为游戏分配」：
/// - 底座 `components/percent_bar.dart` → [CuPercentBar] copper 化（整条两端圆角、
///   轨道/高度走 token）；
/// - 段顺序固定：**已占用在前，本次分配紧跟其后**，剩余为未占用；
/// - 段色不再各传各的：统一由主题强调色按段顺序**明度递减**派生
///   （`CuPercentBarTones`，第 0 段最亮），亮 / 暗主题都保证与轨道可辨。
class MemoryUsageBar extends StatelessWidget {
  const MemoryUsageBar({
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

  static const Key trackKey = ValueKey('memory-usage-track');
  static const Key usedFillKey = ValueKey('memory-usage-used-fill');
  static const Key allocatedFillKey = ValueKey('memory-usage-allocated-fill');

  /// 已占用比例（0~1）
  double get usedRatio => totalGB <= 0 ? 0 : (usedGB / totalGB).clamp(0.0, 1.0);

  /// 分配比例（0~1）
  double get allocatedRatio =>
      totalGB <= 0 ? 0 : (allocatedGB / totalGB).clamp(0.0, 1.0);

  String _usedText(BuildContext context) =>
      usedLabel ??
      (context.maybeL10n ?? AppL10n.current).memoryUsedSummary(
        usedGB.toStringAsFixed(1),
        totalGB.toStringAsFixed(1),
        (usedRatio * 100).toStringAsFixed(1),
      );

  String _allocatedText(BuildContext context) =>
      allocatedLabel ??
      (context.maybeL10n ?? AppL10n.current).memoryAllocatedSummary(
        allocatedGB.toStringAsFixed(1),
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // 多段顺序叠放时，段宽按「总量」缩放；「已占用 + 本次分配」超过物理总量时
    // （分配超过当前可用内存，页面上另有红字提示）把分母抬到两者之和，
    // 保证两段按顺序铺完、不溢出；正常情况下分母就是 totalGB
    final scale = usedGB + allocatedGB > totalGB
        ? usedGB + allocatedGB
        : totalGB;
    final secondaryStyle = textTheme.bodySmall?.copyWith(
      color: colors.itemSecondary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        CuPercentBar(
          key: trackKey,
          total: scale,
          height: height,
          // 轨道底色：卡面低背景；段色由主题强调色按顺序明度递减派生
          trackColor: colors.lowBackgroundOnCard,
          baseColor: colors.interactive,
          segments: [
            CuPercentBarSegment(
              value: usedGB,
              label: (context.maybeL10n ?? AppL10n.current).memoryUsedLabel,
              key: usedFillKey,
            ),
            CuPercentBarSegment(
              value: allocatedGB,
              label: (context.maybeL10n ?? AppL10n.current).memoryAllocatedLabel,
              key: allocatedFillKey,
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.inline,
          children: [
            Text(_usedText(context), style: secondaryStyle),
            Text(_allocatedText(context), style: secondaryStyle),
          ],
        ),
      ],
    );
  }
}
