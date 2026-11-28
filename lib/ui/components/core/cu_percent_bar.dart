import 'package:copper_launcher/ui/components/percent_bar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 一段占比数据
class CuPercentBarSegment {
  const CuPercentBarSegment({
    required this.value,
    required this.color,
    this.label,
    this.key,
  });

  final double value;
  final Color color;
  final String? label;

  /// 探针 / 外部测量用：会给一段等宽的空盒子挂上它，方便读段宽
  final Key? key;
}

/// 项目 `PercentBar` 的 copper 化包装（用户 2026-11-28：「使用项目的 PercentBar
/// 进行 copper 化」「多项数据叠起来，按顺序……就是给这个条加一个圆角」）
///
/// 行为与底座一致：按 [segments] 顺序从左往右叠段，剩余部分用 [trackColor] 铺底；
/// copper 化只做三件事：
/// - 整条两端用 [AppRadius.pill] 圆角收口（段与段之间不圆角，切口干净）
/// - 高度 / 轨道底色 / 段色全部走 token（不裸写颜色）
/// - 给每段挂可选 [CuPercentBarSegment.key]，方便测量和探针断言
class CuPercentBar extends StatelessWidget {
  const CuPercentBar({
    super.key,
    required this.total,
    required this.segments,
    this.height = 10,
    this.trackColor,
  });

  final double total;
  final List<CuPercentBarSegment> segments;
  final double height;
  final Color? trackColor;

  /// 剩余（未占用）段底色默认取卡面低背景
  static const Key trackKey = ValueKey('cu-percent-bar-track');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final safeTotal = total <= 0 ? 1.0 : total;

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
                    backgroundColor: trackColor ?? colors.lowBackgroundOnCard,
                    dataList: [
                      for (final segment in segments)
                        PercentBarData(
                          value: segment.value.clamp(0.0, safeTotal),
                          color: segment.color,
                          label: segment.label,
                        ),
                    ],
                  ),
                ),
                // 每段一段等比空盒子（不绘制），只用于测量 / 探针读宽度
                for (var i = 0; i < segments.length; i++)
                  if (segments[i].key != null)
                    Positioned(
                      left: width *
                          segments
                              .take(i)
                              .fold<double>(0.0, (sum, s) => sum + s.value) /
                          safeTotal,
                      top: 0,
                      bottom: 0,
                      width: width *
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
