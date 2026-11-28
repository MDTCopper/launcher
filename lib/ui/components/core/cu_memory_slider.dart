import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 内存上限滑条（M3 竖杠风格，用户 2026-11-28 定）
///
/// 结构（左右对称，竖杠居中）：
/// - 中间一根**竖杠** thumb（宽 [thumbWidth]，待机高 [thumbHeightIdle]，长按时长高到
///   [thumbHeightMerged] 并盖住横线端点）
/// - 左右各一条**横线轨道**（高 [lineHeight]，圆角），竖杠两侧留固定间隙
///   [gapIdle]；长按时两侧横线向竖杠靠拢到 [gapMerged]=0，看起来和竖杠连成一体
/// - 左侧 = 激活侧（强调色，长度跟着竖杠走），右侧 = 未激活侧（弱色）
/// - 离散档位点：轨道上按档位画小点；档位点间距 < [stopMinSpacing] 时**整组隐藏**
///   （太密没有信息量，M3 也是这个思路）；连续模式（[divisions]<=0）不画点
///
/// 交互：
/// - 点击轨道：动画 [tapAnimation]（180ms）把竖杠移到该值；离散档位下移到最近的
///   合法档位（即「近似动到目标位置附近」）
/// - 拖动竖杠/轨道：竖杠跟手，值连续回调（页面侧仍按档位吸附落库）
/// - 长按竖杠：上方弹数值气泡（不遮轨道），同时横线靠拢 + 竖杠变高；
///   松手反向收回（时长对称 [mergeAnimation]）
/// - 键盘：获得焦点后左右方向键按档位步进（-1 / +1 档），页内 Tab 可聚焦
class CuMemorySlider extends StatefulWidget {
  const CuMemorySlider({
    super.key,
    required this.value,
    required this.divisions,
    required this.valueLabel,
    required this.minLabel,
    required this.maxLabel,
    required this.onChanged,
    this.title = '自定义内存上限',
    this.enabled = true,
  });

  /// 归一化位置 0~1（= rank / divisions）
  final double value;

  /// 档位数（>=1 时按离散档位处理；<=0 视为连续）
  final int divisions;

  /// 当前值的展示文案（带单位，如 `4 GB`），长按气泡和标题行右侧都用它
  final String valueLabel;

  final String minLabel;
  final String maxLabel;

  /// 归一化位置变化（点击后动画结束才回调一次；拖动时连续回调）
  final ValueChanged<double> onChanged;

  final String title;
  final bool enabled;

  // ── 尺寸令牌（用户口径：竖杠比横线高很多；横线两侧有间隔）──
  /// 竖杠宽度
  static const double thumbWidth = 4;

  /// 竖杠待机高度
  static const double thumbHeightIdle = 28;

  /// 长按合并后的竖杠高度（盖住横线端点）
  static const double thumbHeightMerged = 36;

  /// 横线高度
  static const double lineHeight = 4;

  /// 待机时竖杠与横线的间隙
  static const double gapIdle = 8;

  /// 长按合并后的间隙
  static const double gapMerged = 0;

  /// 轨道交互带高度（横线垂直居中）
  static const double trackBandHeight = 44;

  /// 数值气泡高度
  static const double bubbleHeight = 22;

  /// 气泡与轨道带之间的固定间距（气泡不遮轨道）
  static const double bubbleGap = 4;

  /// 档位点最小间距：小于它就整组隐藏（约 10dp，太密看不清且没信息量）
  static const double stopMinSpacing = 10;

  /// 档位点直径
  static const double stopDotSize = 3;

  /// 点击轨道后竖杠滑到目标的时长
  static const Duration tapAnimation = Duration(milliseconds: 180);

  /// 长按合并 / 松手收回的时长
  static const Duration mergeAnimation = Duration(milliseconds: 200);

  /// 键盘步进的时长
  static const Duration keyAnimation = Duration(milliseconds: 150);

  static const Key designKey = ValueKey('version-setting-memory-slider-design');
  static const Key trackKey = ValueKey('version-setting-memory-slider-track');
  static const Key inactiveLineKey = ValueKey(
    'version-setting-memory-slider-inactive',
  );
  static Key stopDotKey(int index) =>
      ValueKey('version-setting-memory-slider-stop-$index');
  static const Key fillKey = ValueKey('version-setting-memory-slider-fill');
  static const Key handleKey = ValueKey('version-setting-memory-slider-handle');
  static const Key valueKey = ValueKey('version-setting-memory-slider-value');
  static const Key bubbleKey = ValueKey('version-setting-memory-slider-bubble');

  @override
  State<CuMemorySlider> createState() => _CuMemorySliderState();
}

class _CuMemorySliderState extends State<CuMemorySlider>
    with TickerProviderStateMixin {
  /// 当前显示位置（拖动 / 动画期间用它，不直接读 widget.value）
  late double _display = _clamp(widget.value);

  /// 是否正在滑动动画（点击轨道 / 键盘）
  bool _sliding = false;

  /// 长按合并进度 0=分离 1=合并（横线靠拢 + 竖杠变高 + 气泡出现）
  late final AnimationController _merge = AnimationController(
    vsync: this,
    duration: CuMemorySlider.mergeAnimation,
  );

  /// 点击 / 键盘的滑动动画
  late final AnimationController _slide = AnimationController.unbounded(
    vsync: this,
  );

  bool _dragging = false;
  final FocusNode _focusNode = FocusNode(debugLabel: 'CuMemorySlider');

  static double _clamp(double v) => v.clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _slide.addListener(() {
      setState(() => _display = _clamp(_slide.value));
    });
  }

  @override
  void didUpdateWidget(covariant CuMemorySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 拖动 / 动画期间以本组件的显示值为准；空闲时跟随外部值（页面吸附后的值）
    if (!_dragging && !_sliding) {
      final next = _clamp(widget.value);
      if ((next - _display).abs() > 0.0001) setState(() => _display = next);
    }
  }

  @override
  void dispose() {
    _merge.dispose();
    _slide.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  double get _ratio => widget.divisions <= 0 ? 0 : 1 / widget.divisions;

  /// 归一化位置 → 最近合法档位的归一化位置
  double _snap(double value) {
    if (widget.divisions <= 0) return _clamp(value);
    final rank = (value * widget.divisions).round().clamp(0, widget.divisions);
    return rank / widget.divisions;
  }

  void _emit(double normalized) {
    if (!widget.enabled) return;
    widget.onChanged(_clamp(normalized));
  }

  /// 点击轨道：视觉上滑动到最近档位（离散）或点击位置（连续），
  /// 值**立即**落库（避免数据滞后），动画只负责竖杠移动
  Future<void> _onTapTrack(double dx, double width) async {
    if (!widget.enabled || width <= 0 || _dragging) return;
    _focusNode.requestFocus();
    final raw = _clamp(dx / width);
    final target = _snap(raw);
    _sliding = true;
    _emit(target);
    await _slide.animateTo(
      target,
      duration: CuMemorySlider.tapAnimation,
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;
    _sliding = false;
  }

  /// 拖动（轨道 / 竖杠都支持）：跟手更新，不等到松手
  void _onDragStart(DragStartDetails details) {
    if (!widget.enabled) return;
    _slide.stop();
    _dragging = true;
    _focusNode.requestFocus();
  }

  void _onDragUpdate(DragUpdateDetails details, double width) {
    if (!widget.enabled || width <= 0) return;
    final next = _clamp(details.localPosition.dx / width);
    setState(() => _display = next);
    _emit(next);
  }

  void _onDragEnd(DragEndDetails details) {
    _dragging = false;
    // 页面会按档位吸附并回传，下一次 didUpdateWidget 对齐
  }

  void _onLongPressStart(LongPressStartDetails details, double width) {
    if (!widget.enabled) return;
    _focusNode.requestFocus();
    _merge.forward();
  }

  void _onLongPressMove(LongPressMoveUpdateDetails details, double width) {
    if (!widget.enabled || width <= 0) return;
    final next = _clamp(details.localPosition.dx / width);
    setState(() => _display = next);
    _emit(next);
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    _merge.reverse();
  }

  /// 键盘：左右方向键按档位步进
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final step = _ratio == 0 ? 0.0 : _ratio;
    double next;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      next = _clamp(_display - step);
    } else if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      next = _clamp(_display + step);
    } else {
      return KeyEventResult.ignored;
    }
    final target = _snap(next);
    _sliding = true;
    _emit(target);
    _slide
        .animateTo(
          target,
          duration: CuMemorySlider.keyAnimation,
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (!mounted) return;
          _sliding = false;
        });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _onKey,
      child: Column(
        key: CuMemorySlider.designKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              Text(
                widget.valueLabel,
                key: CuMemorySlider.valueKey,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: _merge,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: CuMemorySlider.bubbleHeight +
                      CuMemorySlider.bubbleGap +
                      CuMemorySlider.trackBandHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: CuMemorySlider.trackBandHeight,
                        child: _buildTrack(context, colors, width),
                      ),
                      if (_merge.value > 0)
                        _buildBubble(context, colors, textTheme, width),
                    ],
                  ),
                );
              },
            ),
          ),
          Row(
            children: [
              Text(
                widget.minLabel,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
              const Spacer(),
              Text(
                widget.maxLabel,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrack(BuildContext context, AppColors colors, double width) {
    final mergeT = _merge.value;
    final gap = CuMemorySlider.gapIdle +
        (CuMemorySlider.gapMerged - CuMemorySlider.gapIdle) * mergeT;
    final thumbHeight = CuMemorySlider.thumbHeightIdle +
        (CuMemorySlider.thumbHeightMerged - CuMemorySlider.thumbHeightIdle) *
            mergeT;
    final centerX = width * _display;
    final halfThumb = CuMemorySlider.thumbWidth / 2;
    final leftEnd = (centerX - halfThumb - gap).clamp(0.0, width);
    final rightStart = (centerX + halfThumb + gap).clamp(0.0, width);
    final centerY = CuMemorySlider.trackBandHeight / 2;

    final stops = <Widget>[];
    if (widget.divisions > 0) {
      final spacing = width / widget.divisions;
      if (spacing >= CuMemorySlider.stopMinSpacing) {
        final dot = CuMemorySlider.stopDotSize;
        for (var i = 0; i <= widget.divisions; i++) {
          final x = spacing * i;
          // M3 口径：档位点只画在**未激活侧**（右侧）。激活侧被实色横线盖住，
          // 再叠点会变成「虚线」，不好看；竖杠 / 间隙范围内也不画。
          if (x < rightStart) continue;
          stops.add(
            Positioned(
              left: (x - dot / 2).clamp(0.0, width - dot),
              top: centerY - dot / 2,
              child: Container(
                key: CuMemorySlider.stopDotKey(i),
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: colors.itemHint,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          );
        }
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (detail) => _onTapTrack(detail.localPosition.dx, width),
      onHorizontalDragStart: _onDragStart,
      onHorizontalDragUpdate: (detail) => _onDragUpdate(detail, width),
      onHorizontalDragEnd: _onDragEnd,
      child: Stack(
        key: CuMemorySlider.trackKey,
        children: [
          // 左侧 = 激活侧
          Positioned(
            left: 0,
            top: centerY - CuMemorySlider.lineHeight / 2,
            width: leftEnd,
            height: CuMemorySlider.lineHeight,
            child: DecoratedBox(
              key: CuMemorySlider.fillKey,
              decoration: BoxDecoration(
                color: colors.interactive,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          // 右侧 = 未激活侧
          Positioned(
            left: rightStart,
            right: 0,
            top: centerY - CuMemorySlider.lineHeight / 2,
            height: CuMemorySlider.lineHeight,
            child: DecoratedBox(
              key: CuMemorySlider.inactiveLineKey,
              decoration: BoxDecoration(
                color: colors.highBackgroundOnCard,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          ...stops,
          // 竖杠 thumb：长按后变高（盖住横线端点）
          Positioned(
            left: (centerX - halfThumb).clamp(0.0, width - CuMemorySlider.thumbWidth),
            top: centerY - thumbHeight / 2,
            width: CuMemorySlider.thumbWidth,
            height: thumbHeight,
            child: GestureDetector(
              key: CuMemorySlider.handleKey,
              behavior: HitTestBehavior.opaque,
              onLongPressStart: (detail) =>
                  _onLongPressStart(detail, width),
              onLongPressMoveUpdate: (detail) =>
                  _onLongPressMove(detail, width),
              onLongPressEnd: _onLongPressEnd,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.interactive,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  // 待机时用 1px 卡面描边把竖杠从横线里「分」出来（2px 会把
                  // 4px 宽的竖杠吃没，实拍会看不见）；长按合并时描边渐隐到 0，
                  // 横线直接贴上竖杠，视觉上连成一体
                  border: Border.all(
                    color: colors.cardBackground,
                    width: 1 * (1 - mergeT),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(
    BuildContext context,
    AppColors colors,
    TextTheme textTheme,
    double width,
  ) {
    const bubbleWidth = 64.0;
    final centerX = width * _display;
    final left = (centerX - bubbleWidth / 2).clamp(0.0, (width - bubbleWidth).clamp(0.0, width));
    final t = CurvedAnimation(parent: _merge, curve: Curves.easeOutCubic).value;
    return Positioned(
      key: CuMemorySlider.bubbleKey,
      left: left,
      top: (1 - t) * 6,
      width: bubbleWidth,
      height: CuMemorySlider.bubbleHeight,
      child: Opacity(
        opacity: t,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Text(
            widget.valueLabel,
            style: textTheme.bodySmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
