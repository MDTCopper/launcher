import 'package:copper_launcher/ui/components/percent_bar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 一段占比数据
class CuPercentBarSegment {
  const CuPercentBarSegment({
    required this.value,
    this.color,
    this.label,
    this.key,
  });

  final double value;

  /// 指定段色；为 null 时按 [CuPercentBar.baseColor] + 段顺序自动派生
  /// （不透明度叠加，见 [CuPercentBarTones]）
  final Color? color;

  final String? label;

  /// 探针 / 外部测量用：会给一段等宽的空盒子挂上它，方便读段宽
  final Key? key;
}

/// PercentBar 段色派生（用户 2026-11-29 纠正口径：「不是色调暗下去，而是与背景颜色的
/// **不透明度叠加**效果：暗色是变暗，亮色是变亮」）
///
/// 公式：
/// ```
/// α_i    = clamp(1 − alphaStep · i, minAlpha, 1)     // 第 0 段不透明 = 基色本身
/// color_i = Color.alphaBlend(base.withAlpha(α_i), backdrop)
/// ```
/// - 第 0 段 α=1 → 就是主题强调色本身；
/// - 之后每段少 [defaultAlphaStep] 的不透明度，露出更多背景色；
/// - **暗色主题**背景是深色 → 后面的段越叠越暗；
/// - **亮色主题**背景是浅色 → 后面的段越叠越亮（和旧 HCT tone 一律变暗的方向相反）；
/// - backdrop 用条**实际所在的底色**（[CuPercentBar.backdropColor]，未传时取
///   [CuPercentBar.trackColor]，再未传取卡面 `AppColors.cardBackground`）。
///
/// α 步长取值：0.45。实测（亮色主题、低背景 (233,225,220) 为底）：
/// - step 0.20 → 相邻段对比度只有 1.20，两段几乎分不开；
/// - step 0.30 → 1.32，仍低于「可辨」门限 1.5；
/// - step 0.40 → 1.43；
/// - **step 0.45 → 1.50 ✓**（暗色主题同时为 2.06，更宽裕）。
/// 只改 [defaultAlphaStep] 一个常量即可整体调档。
abstract final class CuPercentBarTones {
  /// 每段不透明度递减步长（第 0 段 α=1，之后每段 −0.45）
  static const double defaultAlphaStep = 0.45;

  /// 最低不透明度（段很多时也不会完全消失）
  static const double minAlpha = 0.05;

  /// 相邻段 / 段与背景的最低对比度（WCAG 非文本 3:1 太严，视觉可辨取 1.5）
  static const double minContrast = 1.5;

  /// 第 [index] 段的不透明度（第 0 段 = 1）
  static double alphaAt(int index, {double alphaStep = defaultAlphaStep}) =>
      (1.0 - alphaStep * index).clamp(minAlpha, 1.0);

  /// 第 [index] 段：基色按 [alphaAt] 叠到 [backdrop] 上后的实色
  static Color at(
    Color base,
    int index, {
    required Color backdrop,
    double alphaStep = defaultAlphaStep,
  }) {
    final alpha = alphaAt(index, alphaStep: alphaStep);
    if (alpha >= 1.0) return base;
    return Color.alphaBlend(base.withValues(alpha: alpha), backdrop);
  }

  /// 一次派生 [count] 段（第 0 段 = 基色，之后不透明度依次递减）
  static List<Color> list(
    Color base,
    int count, {
    required Color backdrop,
    double alphaStep = defaultAlphaStep,
  }) => [
    for (var i = 0; i < count; i++)
      at(base, i, backdrop: backdrop, alphaStep: alphaStep),
  ];
}

/// 项目 `PercentBar` 的 copper 化包装
///
/// 行为与底座一致：按 [segments] 顺序从左往右叠段，剩余部分用 [trackColor] 铺底；
/// copper 化做四件事：
/// - 整条两端用 [AppRadius.pill] 圆角收口（段与段之间不圆角，切口干净）
/// - 高度 / 轨道底色 / 段色全部走 token（不裸写颜色）
/// - 段色默认按 [baseColor]（主题强调色）+ 段顺序做**不透明度叠加**派生
///   （暗色变暗、亮色变亮，步长 [alphaStep]）
/// - 给每段挂可选 [CuPercentBarSegment.key]，方便测量和探针断言
class CuPercentBar extends StatelessWidget {
  const CuPercentBar({
    super.key,
    required this.total,
    required this.segments,
    this.height = 10,
    this.trackColor,
    this.backdropColor,
    this.baseColor,
    this.alphaStep = CuPercentBarTones.defaultAlphaStep,
  });

  final double total;
  final List<CuPercentBarSegment> segments;
  final double height;

  /// 轨道（未占用部分）底色
  final Color? trackColor;

  /// 段色叠加用的背景色；不传时用 [trackColor]，再未传取卡面
  final Color? backdropColor;

  /// 段色派生基色；不传取当前主题强调色
  final Color? baseColor;

  /// 每段不透明度递减步长（样张 / 特殊场景可覆盖）
  final double alphaStep;

  /// 探针 / 外部测量用的整条 key
  static const Key trackKey = ValueKey('cu-percent-bar-track');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final safeTotal = total <= 0 ? 1.0 : total;
    final effectiveTrack = trackColor ?? colors.lowBackgroundOnCard;
    final backdrop = backdropColor ?? trackColor ?? colors.cardBackground;
    final base = baseColor ?? colors.interactive;
    final tones = CuPercentBarTones.list(
      base,
      segments.length,
      backdrop: backdrop,
      alphaStep: alphaStep,
    );

    return SizedBox(
      key: trackKey,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              children: [
                Positioned.fill(
                  child: PercentBar(
                    total: safeTotal,
                    height: height,
                    backgroundColor: effectiveTrack,
                    dataList: [
                      for (var i = 0; i < segments.length; i++)
                        PercentBarData(
                          value: segments[i].value.clamp(0.0, safeTotal),
                          color: segments[i].color ?? tones[i],
                          label: segments[i].label,
                        ),
                    ],
                  ),
                ),
                // 每段一段等比空盒子（不绘制），只用于测量 / 探针读宽度
                for (var i = 0; i < segments.length; i++)
                  if (segments[i].key != null)
                    Positioned(
                      left:
                          width *
                          segments
                              .take(i)
                              .fold<double>(0.0, (sum, s) => sum + s.value) /
                          safeTotal,
                      top: 0,
                      bottom: 0,
                      width:
                          width *
                          segments[i].value.clamp(0.0, safeTotal) /
                          safeTotal,
                      child: IgnorePointer(
                        child: SizedBox.expand(key: segments[i].key),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}
