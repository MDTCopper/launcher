part of '../version_setting.dart';

/// 启动设置性能卡：自定义内存上限滑条

/// 内存滑条（第二代）：自绘轨道，明确已填充段 + 圆手柄，拖动按内存档位吸附
///
/// 两套设计（[VersionSettingPage.memorySliderStyle] 切换）：
/// - `style 1`（默认）：细轨道 + 已填充段 + 圆手柄，数值放在标题行右侧
/// - `style 2`：手柄上浮数值气泡，标题行右侧不放数值
///
/// 位置按 GB 线性显示；拖动 / 点击横坐标先换成 GB，再吸附到最近的可用档位
/// 自定义内存上限：简单轨道 + 已填充段 + 圆手柄 + 数值
///
/// 回归收敛版：只保留一条轨道、一段填充、一个手柄和右侧数值；
/// 不做第二轨 / 不做气泡 / 不做刻度点。按 GB 线性映射并吸附 [memoryRankList] 档位。
class _MemorySlider extends StatelessWidget {
  const _MemorySlider({
    required this.value,
    required this.divisions,
    required this.minLabel,
    required this.maxLabel,
    required this.onChanged,
  });

  final double value;
  final int divisions;
  final String minLabel;
  final String maxLabel;
  final ValueChanged<double> onChanged;

  static const double trackHeight = 6;
  static const double handleSize = 16;

  double get _ratio => value.clamp(0.0, 1.0);

  int get _rank => divisions <= 0 ? 0 : (_ratio * divisions).round();

  double get _selectedGB =>
      memoryRankList[_rank.clamp(0, memoryRankList.length - 1)];

  double get _minGB => memoryRankList.first;

  double get _maxGB =>
      memoryRankList[divisions.clamp(0, memoryRankList.length - 1)];

  /// 轨道上的显示比例：按 GB 线性，手柄位置与数值直观对应
  double get _visualRatio {
    final span = _maxGB - _minGB;
    if (span <= 0) return 0;
    return ((_selectedGB - _minGB) / span).clamp(0.0, 1.0);
  }

  String get _valueLabel => _selectedGB % 1 == 0
      ? '${_selectedGB.toStringAsFixed(0)} GB'
      : '${_selectedGB.toStringAsFixed(1)} GB';

  /// 点击 / 拖动：横坐标 → GB → 最近的可用档位（吸附）
  void _handleDrag(double dx, double width) {
    if (width <= 0) return;
    final raw = (dx / width).clamp(0.0, 1.0);
    final gb = _minGB + raw * (_maxGB - _minGB);
    var rank = memoryRankList.indexWhere((element) => element >= gb);
    if (rank < 0) rank = memoryRankList.length - 1;
    final clampedRank = rank.clamp(0, divisions);
    onChanged(divisions <= 0 ? 0.0 : clampedRank / divisions);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      key: const ValueKey('version-setting-memory-slider-design'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: Text(
                '自定义内存上限',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                ),
              ),
            ),
            Text(
              _valueLabel,
              key: const ValueKey('version-setting-memory-slider-value'),
              style: textTheme.bodySmall?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SizedBox(
          height: 28,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final handleLeft = (_visualRatio * width - handleSize / 2).clamp(
                0.0,
                (width - handleSize).clamp(0.0, width),
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                onHorizontalDragUpdate: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        key: const ValueKey(
                          'version-setting-memory-slider-track',
                        ),
                        height: trackHeight,
                        width: width,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(
                                color: colors.highBackgroundOnCard,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: width * _visualRatio,
                              child: ColoredBox(
                                key: const ValueKey(
                                  'version-setting-memory-slider-fill',
                                ),
                                color: colors.interactive,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: handleLeft,
                      top: (28 - handleSize) / 2,
                      child: Container(
                        key: const ValueKey(
                          'version-setting-memory-slider-handle',
                        ),
                        width: handleSize,
                        height: handleSize,
                        decoration: BoxDecoration(
                          color: colors.interactive,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.cardBackground,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Row(
          children: [
            Text(
              minLabel,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
            const Spacer(),
            Text(
              maxLabel,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ],
    );
  }
}
