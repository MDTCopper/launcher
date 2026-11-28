import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 内存占用与分配：**一条**轨道同时表达「系统占用」与「将为游戏分配」
///
/// 2026-11-28 用户口径：「使用项目的 PercentBar 进行 copper 化」「就是多项数据叠起来，
/// 按顺序，比如现在所有占用了多少，接着分配占用跟在所有占用后面……就是给这个条加一个圆角」。
///
/// 实现：底座仍是 `components/percent_bar.dart` 的 [PercentBar]，外面套
/// [CuPercentBar] 做 copper 化（整条两端圆角、轨道/段色/高度走 token）。
/// 段顺序固定：**已占用在前，本次分配紧跟其后**，剩余为未占用；不再有第二条
/// 「系统已用」轨，文案用「已占用」而不是「系统已用」。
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
          // 轨道底色：卡面低背景
          trackColor: colors.lowBackgroundOnCard,
          segments: [
            CuPercentBarSegment(
              value: usedGB,
              color: colors.itemSecondary.withValues(alpha: 0.55),
              label: '已占用',
              key: usedFillKey,
            ),
            CuPercentBarSegment(
              value: allocatedGB,
              color: colors.interactive,
              label: '将为游戏分配',
              key: allocatedFillKey,
            ),
          ],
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
