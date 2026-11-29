import 'package:copper_launcher/ui/components/percent_bar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/theme/seed_tones.dart';
import 'package:flutter/material.dart';
import 'package:material_color_utilities/hct/hct.dart';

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
  /// （明度递减，见 [CuPercentBarTones]）
  final Color? color;

  final String? label;

  /// 探针 / 外部测量用：会给一段等宽的空盒子挂上它，方便读段宽
  final Key? key;
}

/// PercentBar 段色派生（用户 2026-11-29 口径：「PercentBar 颜色分配按照主题色
/// 明度递减」）
///
/// 规则：
/// - 取基色（主题强调色 `AppColors.interactive`）的 **HCT 色相 / 色度**，只动 tone
///   （HCT tone = CIE L*，感知明度；不用 HSL，避免同色相不同色系的深浅观感不一致）；
/// - 第 0 段 = 基色本身（最亮），之后每段 tone 递减 [defaultStep]；
/// - 暗色主题 tone 下限 42（再暗在深色轨道上看不清），亮色下限 26；
/// - 若与轨道底色对比度不足 [minContrast]，沿「远离轨道明度」的方向逐档挪 tone，
///   保证亮 / 暗两套主题都看得清。
///
/// 2026-11-29 用户反馈「不够明显」→ 把步长从 10 提高到 [defaultStep]（−22 tone）：
/// 实测相邻段（已占用 / 将为游戏分配）对比度从 ~1.3 提到 ~1.9，一眼能分开，
/// 同时仍在同一色相族内、亮暗两套都对轨道可辨；18 / 28 两档仅留样张备选。
abstract final class CuPercentBarTones {
  /// 每段递减的 tone 步长（默认档：用户反馈「不够明显」后由 10 调大到 22）
  ///
  /// 只改这一个常量即可切换档位；`tmp/memory_tones_steps/` 里有 18 / 22 / 28
  /// 三档 × 亮暗共 6 张对比样张。
  static const double defaultStep = 22;

  /// 旧步长（保留给需要细分的场景）
  static const double step = defaultStep;

  /// 暗色主题下最低 tone（深色轨道上还能看清）
  static const double minToneDark = 42;

  /// 亮色主题下最低 tone（浅色轨道上还能看清）
  static const double minToneLight = 26;

  /// 与轨道底色的最低对比度（WCAG 1.4.11 非文本元素 3:1 太严，视觉可辨取 1.5）
  static const double minContrast = 1.5;

  /// 第 [index] 段的派生色
  static Color at(
    Color base,
    int index, {
    required bool dark,
    Color? trackColor,
    double step = defaultStep,
  }) {
    final baseHct = Hct.fromInt(base.toARGB32());
    final ramp = ToneRamp(baseHct.hue, baseHct.chroma);
    final low = dark ? minToneDark : minToneLight;
    var tone = (baseHct.tone - step * index).clamp(low, 100.0);

    if (trackColor == null) return Color(ramp.at(tone));

    // 对比度兜底：往「远离轨道明度」的方向挪 tone
    final trackIsLight = toneLuminance(trackColor.toARGB32()) >= 0.5;
    final away = trackIsLight ? -1.0 : 1.0;
    var color = Color(ramp.at(tone));
    var guard = 0;
    while (toneContrast(color.toARGB32(), trackColor.toARGB32()) <
            minContrast &&
        guard < 60) {
      final next = (tone + away).clamp(0.0, 100.0);
      if (next == tone) break;
      tone = next;
      color = Color(ramp.at(tone));
      guard++;
    }
    return color;
  }

  /// 一次派生 [count] 段（第 0 段最亮，依次变暗）
  static List<Color> list(
    Color base,
    int count, {
    required bool dark,
    Color? trackColor,
    double step = defaultStep,
  }) => [
    for (var i = 0; i < count; i++)
      at(base, i, dark: dark, trackColor: trackColor, step: step),
  ];
}

/// 项目 `PercentBar` 的 copper 化包装
///
/// 行为与底座一致：按 [segments] 顺序从左往右叠段，剩余部分用 [trackColor] 铺底；
/// copper 化做四件事：
/// - 整条两端用 [AppRadius.pill] 圆角收口（段与段之间不圆角，切口干净）
/// - 高度 / 轨道底色 / 段色全部走 token（不裸写颜色）
/// - 段色默认按 [baseColor]（主题强调色）+ 段顺序**明度递减**派生
///   （步长 [toneStep]，默认 [CuPercentBarTones.defaultStep]）
/// - 给每段挂可选 [CuPercentBarSegment.key]，方便测量和探针断言
class CuPercentBar extends StatelessWidget {
  const CuPercentBar({
    super.key,
    required this.total,
    required this.segments,
    this.height = 10,
    this.trackColor,
    this.baseColor,
    this.toneStep = CuPercentBarTones.defaultStep,
  });

  final double total;
  final List<CuPercentBarSegment> segments;
  final double height;
  final Color? trackColor;

  /// 段色派生基色；不传取当前主题强调色
  final Color? baseColor;

  /// 段色 tone 递减步长（样张 / 特殊场景可覆盖；默认 22）
  final double toneStep;

  /// 探针 / 外部测量用的整条 key
  static const Key trackKey = ValueKey('cu-percent-bar-track');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final safeTotal = total <= 0 ? 1.0 : total;
    final effectiveTrack = trackColor ?? colors.lowBackgroundOnCard;
    final base = baseColor ?? colors.interactive;
    final tones = CuPercentBarTones.list(
      base,
      segments.length,
      dark: dark,
      trackColor: effectiveTrack,
      step: toneStep,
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
