import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// 汉字字形视觉重心的光学修正
///
/// **行盒居中 ≠ 视觉居中**：CJK 字形没有西文那种降部，行盒上下居中之后，
/// 汉字墨迹整体会比行盒中心低 0.8~1.2px（随字体 / 字重 / 字号变化，msyh 约 1.1、
/// Noto Sans SC 约 0.6）。用户看到的就是「输入框内容没居中」。
///
/// 这里不写死像素：拿同一套 [TextStyle] 把一段汉字样本画进 [ui.Picture]（4x 光栅），
/// 读像素量出汉字 ink 的 top / bottom，取中点相对行盒中心的偏移量，即「文本需要
/// 上移多少」。每个 (字族, 字号, 字重, 字距, 行高, 缩放) 只量一次：
/// 首次异步量（首帧用 0，量完通知重建，位移 ≤1px 看不出来），之后同步命中缓存。
class CuOpticalCenter extends ChangeNotifier {
  CuOpticalCenter._();

  static final CuOpticalCenter instance = CuOpticalCenter._();

  /// 汉字样本：常用字形，覆盖全角墨迹上下沿；不含标点（标点会把 ink 框拉偏）
  static const String _sample = '汉字搜索版本名称最近添加';

  /// 光栅倍率：4x 让 ink 上下沿的量化误差 ≤0.125px
  static const double _rasterScale = 4;

  final Map<String, double> _shift = <String, double>{};
  final Map<String, Future<void>> _pending = <String, Future<void>>{};

  /// 文本需要向上移动的像素数（0 表示还没量出来 / 量失败）
  double shiftFor(TextStyle style, TextScaler textScaler) {
    final key = _keyOf(style, textScaler);
    final cached = _shift[key];
    if (cached != null) return cached;
    _pending.putIfAbsent(key, () => _measure(key, style, textScaler));
    return 0;
  }

  /// 探针 / 预热用：等该样式的修正量量完（测试里需在 runAsync 中 await）
  Future<void> ensureMeasured(TextStyle style, TextScaler textScaler) {
    final key = _keyOf(style, textScaler);
    if (_shift.containsKey(key)) return Future<void>.value();
    return _pending.putIfAbsent(key, () => _measure(key, style, textScaler));
  }

  String _keyOf(TextStyle style, TextScaler textScaler) {
    final fallback = style.fontFamilyFallback?.join(',') ?? '';
    return '${style.fontFamily}|$fallback|${style.fontSize}|'
        '${style.fontWeight}|${style.fontStyle}|${style.letterSpacing}|'
        '${style.height}|${textScaler.scale(100).toStringAsFixed(2)}';
  }

  Future<void> _measure(String key, TextStyle style, TextScaler textScaler) async {
    var shift = 0.0;
    try {
      final painter = TextPainter(
        text: TextSpan(
          text: _sample,
          style: style.copyWith(color: const Color(0xFF000000)),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      final lineCenter = painter.height / 2;
      final width = (painter.width * _rasterScale).ceil() + 2;
      final height = (painter.height * _rasterScale).ceil() + 2;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(_rasterScale);
      painter.paint(canvas, Offset.zero);
      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      picture.dispose();
      painter.dispose();
      final bytes = data?.buffer.asUint8List();
      if (bytes != null) {
        var top = -1;
        var bottom = -1;
        for (var y = 0; y < height; y++) {
          var hasInk = false;
          for (var x = 0; x < width; x++) {
            if (bytes[(y * width + x) * 4 + 3] > 8) {
              hasInk = true;
              break;
            }
          }
          if (hasInk) {
            if (top < 0) top = y;
            bottom = y;
          }
        }
        if (top >= 0) {
          final inkCenter = (top + bottom + 1) / (2 * _rasterScale);
          shift = inkCenter - lineCenter;
        }
      }
    } catch (_) {
      shift = 0;
    }
    _shift[key] = shift.clamp(-3.0, 3.0);
    notifyListeners();
  }
}

/// 把文字按汉字光学重心向上补偿：只影响绘制，不改布局、不引发布局跳动
///
/// 用法：`CuOpticalText(style: 文字样式, child: Text(...))`
class CuOpticalText extends StatefulWidget {
  const CuOpticalText({
    super.key,
    required this.style,
    required this.child,
  });

  /// 实际绘制文字的样式（颜色可不同，光学量只看字族 / 字号 / 字重）
  final TextStyle style;

  final Widget child;

  @override
  State<CuOpticalText> createState() => _CuOpticalTextState();
}

class _CuOpticalTextState extends State<CuOpticalText> {
  double _shift = 0;

  /// 实际绘制用的样式：光学校正只看字族 / 字号 / 字重，字族往往来自上层 DefaultTextStyle
  TextStyle? _resolvedStyle;
  TextScaler _textScaler = TextScaler.noScaling;

  @override
  void initState() {
    super.initState();
    CuOpticalCenter.instance.addListener(_onOpticalChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolvedStyle = DefaultTextStyle.of(context).style.merge(widget.style);
    _textScaler = MediaQuery.textScalerOf(context);
    _refresh();
  }

  @override
  void didUpdateWidget(covariant CuOpticalText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _refresh();
  }

  void _onOpticalChange() {
    if (!mounted) return;
    final shift = CuOpticalCenter.instance.shiftFor(
      _resolvedStyle ?? widget.style,
      _textScaler,
    );
    if ((shift - _shift).abs() > 0.001) {
      setState(() => _shift = shift);
    }
  }

  void _refresh() {
    _shift = CuOpticalCenter.instance.shiftFor(
      _resolvedStyle ?? widget.style,
      _textScaler,
    );
  }

  @override
  void dispose() {
    CuOpticalCenter.instance.removeListener(_onOpticalChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_shift == 0) return widget.child;
    return Transform.translate(offset: Offset(0, -_shift), child: widget.child);
  }
}
