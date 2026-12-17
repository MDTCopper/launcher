import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// 汉字字形在行盒里「光学垂直居中」的行高修正
///
/// **行盒居中 ≠ 视觉居中**：CJK 字形没有西文那种降部，字体 ascent / descent 也不对称
/// （msyh 14px：自然行盒 20、baseline 16.03，汉字 ink 4.25..18.00，墨迹重心比行盒
/// 中心低 1.1px）。只把行盒放到盒中间，汉字看起来就偏低；光标跟随行盒，也就跟着偏。
///
/// 这里不写死像素：拿同一套 [TextStyle] 把一段汉字样本画进 [ui.Picture]（4x 光栅），
/// 读像素量出汉字 ink 的 top / bottom，再结合 [TextPainter] 的 baseline / 自然行高，
/// 反解出「让 ink 中点正好落在行盒中心」所需行高：
///
///   baseline = 行高 × (ascent / 自然行高)（Flutter 行高按 ascent 比例分内衬）
///   令 ink 中点 = 行高 / 2，即可解出行高
///
/// 反解出的行高再按 [TextStyle.height] 的乘数形式应用给调用方。行盒本身在控件里
/// 居中 ⇒ 文字、光标、多行留白都自然对称，不再需要位移补偿。
///
/// 每个 (字族, 字号, 字重, 字距, 缩放) 只量一次：首次异步量，量完 notify 重建；
/// 量失败不缓存，下次再试。
class CuOpticalCenter extends ChangeNotifier {
  CuOpticalCenter._();

  static final CuOpticalCenter instance = CuOpticalCenter._();

  /// 需要汉字光学行高修正的脚本语种（无西文降部）
  static const Set<String> _cjkLanguageCodes = <String>{'zh', 'ja', 'ko'};

  /// 汉字样本：常用字形，覆盖全角墨迹上下沿；不含标点（标点会把 ink 框拉偏）
  static const String _cjkSample = '汉字搜索版本名称最近添加';

  /// 拉丁样本：覆盖大写与常见小写主体墨迹（不含标点与降部，避免把行内短标签重心拉偏）
  static const String _latinSample = 'Cards List Default Custom';

  /// 光栅倍率：4x 让 ink 上下沿的量化误差 ≤0.125px
  static const double _rasterScale = 4;

  /// 行高相对自然行高的合理区间（防止某个字体算出离谱值把行距压扁 / 拉飞）
  static const double _minRatio = 0.72;
  static const double _maxRatio = 1.3;

  final Map<String, double> _heightFactor = <String, double>{};
  final Map<String, Future<void>> _pending = <String, Future<void>>{};

  /// 当前语言是否使用 CJK 样本（未传 [locale] 时默认按中文处理）
  static bool isCjkLocale(ui.Locale? locale) {
    if (locale == null) return true;
    return _cjkLanguageCodes.contains(locale.languageCode.toLowerCase());
  }

  /// 当前语言对应的光学采样文本：CJK 与拉丁分别采样，避免字体 ascent/cap-height 不对称导致视觉偏下
  static String sampleForLocale(ui.Locale? locale) =>
      isCjkLocale(locale) ? _cjkSample : _latinSample;

  /// 光学行高乘数（直接给 [TextStyle.height]）；尚未量完返回 null
  double? heightFactor(
    TextStyle style,
    TextScaler textScaler, {
    ui.Locale? locale,
  }) {
    final cjk = isCjkLocale(locale);
    final key = _keyOf(style, textScaler, cjk: cjk);
    final cached = _heightFactor[key];
    if (cached != null) return cached;
    _pending.putIfAbsent(
      key,
      () => _measure(key, style, textScaler, sampleForLocale(locale)),
    );
    return null;
  }

  /// 测试 / 预热用：等该样式的光学行高量完（测试里需在 runAsync 中 await）
  Future<void> ensureMeasured(
    TextStyle style,
    TextScaler textScaler, {
    ui.Locale? locale,
  }) {
    final cjk = isCjkLocale(locale);
    final key = _keyOf(style, textScaler, cjk: cjk);
    if (_heightFactor.containsKey(key)) return Future<void>.value();
    return _pending.putIfAbsent(
      key,
      () => _measure(key, style, textScaler, sampleForLocale(locale)),
    );
  }

  String _keyOf(TextStyle style, TextScaler textScaler, {required bool cjk}) {
    final fallback = style.fontFamilyFallback?.join(',') ?? '';
    final script = cjk ? 'cjk' : 'latin';
    return '$script|${style.fontFamily}|$fallback|${style.fontSize}|'
        '${style.fontWeight}|${style.fontStyle}|${style.letterSpacing}|'
        '${textScaler.scale(100).toStringAsFixed(2)}';
  }

  Future<void> _measure(
    String key,
    TextStyle style,
    TextScaler textScaler,
    String sample,
  ) async {
    double? factor;
    TextPainter? painter;
    ui.Picture? picture;
    ui.Image? image;
    try {
      final probeStyle = style.copyWith(
        height: null,
        // 主题的 TextTheme 默认 leadingDistribution = even（额外行距上下平分），
        // 那种分布下 ink 相对行盒中心是常量、改行高也修不动；这里统一按 proportional
        // 推导，调用方应用光学行高时也一并改成 proportional，口径一致
        leadingDistribution: TextLeadingDistribution.proportional,
        color: const Color(0xFF000000),
      );
      painter = TextPainter(
        text: TextSpan(text: sample, style: probeStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      final natural = painter.height;
      final baseline = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      if (natural > 0) {
        final width = (painter.width * _rasterScale).ceil() + 2;
        final height = (natural * _rasterScale).ceil() + 2;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(_rasterScale);
        painter.paint(canvas, Offset.zero);
        picture = recorder.endRecording();
        image = await picture.toImage(width, height);
        final data = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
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
            final inkTop = top / _rasterScale;
            final inkBottom = (bottom + 1) / _rasterScale;
            final inkCenter = (inkTop + inkBottom) / 2;
            // Flutter 的行高内衬按 ascent 比例分配：baseline = h * ascent / natural
            final ascentRatio = baseline / natural;
            final gain = ascentRatio - 0.5;
            if (gain > 0.05) {
              final inkToBaseline = baseline - inkCenter;
              final wanted = inkToBaseline / gain;
              final inkHeight = inkBottom - inkTop;
              final minHeight = inkHeight + 0.75;
              final clamped = wanted.clamp(
                natural * _minRatio < minHeight
                    ? minHeight
                    : natural * _minRatio,
                natural * _maxRatio,
              );
              final fontSize = textScaler.scale(style.fontSize ?? 14);
              if (fontSize > 0) factor = clamped / fontSize;
            }
          }
        }
      }
    } catch (_) {
      factor = null;
    } finally {
      image?.dispose();
      picture?.dispose();
      painter?.dispose();
    }
    if (factor == null) {
      // 量失败不缓存：去掉 pending，下次 build 会重试
      _pending.remove(key);
      return;
    }
    _heightFactor[key] = factor;
    notifyListeners();
  }
}
