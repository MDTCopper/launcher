import 'dart:ui' as ui;

import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/pages/design/template_widgets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 输入框对齐对照：同一段汉字、同一套主题下，三种输入实现的「盒中心 / 行盒 /
/// 汉字 ink 上下沿」摆在一起，方便肉眼判断哪一种看起来不在中间
///
/// 参与对照的三类：
/// - `CuTextField`：内核输入框（反解行高 + 字形重心光学居中）
/// - `TemplateTextField`：设计层输入框（2026-11-27 起薄委托 `CuTextField`）
/// - 裸 `TextField`：Material 默认内衬（没有项目令牌与光学居中）
///
/// 每行右侧给数值：上留白 = ink 上沿到盒顶、下留白 = ink 下沿到盒底；
/// 两者相等 = 视觉居中。数值由渲染后的 `RenderEditable` 与 4x 光栅量出的
/// 字形 ink 反推，不是写死的
enum InputAlignKind {
  cu('CuTextField 内核'),
  template('TemplateTextField 设计层'),
  raw('裸 TextField（未走内核）');

  const InputAlignKind(this.label);

  final String label;
}

/// 对照组：38 / 44 / 48 三档高度 + 焦点态
class InputAlignCompare extends StatelessWidget {
  const InputAlignCompare({super.key, this.showGuides = true});

  static const heights = <double>[38, 44, 48];

  /// 是否画参考线（探针量像素时关掉，避免线本身被当成文字墨迹）
  final bool showGuides;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.section,
      children: [
        for (final height in heights)
          _AlignGroup(height: height, focused: false, showGuides: showGuides),
        _AlignGroup(height: 48, focused: true, showGuides: showGuides),
        Text(
          '读法：虚线是控件盒中心线，两条实线是文字 ink 的上下沿。'
          '实线关于虚线对称 = 视觉居中；裸 TextField 是 Material 默认内衬，'
          '文字会被默认 contentPadding 顶低一截，看起来就会觉得「没居中」',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.itemSecondary,
          ),
        ),
      ],
    );
  }
}

class _AlignGroup extends StatelessWidget {
  const _AlignGroup({
    required this.height,
    required this.focused,
    required this.showGuides,
  });

  final double height;
  final bool focused;
  final bool showGuides;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final title = focused
        ? 'H = 48 · 焦点态（2px 强调色描边）'
        : 'H = ${height.toInt()}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(color: colors.itemHint),
        ),
        for (final kind in InputAlignKind.values)
          _AlignRow(
            kind: kind,
            height: height,
            focused: focused,
            showGuides: showGuides,
          ),
      ],
    );
  }
}

/// 单类对照：一种输入实现的 38 / 44 / 48 三档（截图 / 排查用）
class InputAlignKindCompare extends StatelessWidget {
  const InputAlignKindCompare({
    super.key,
    required this.kind,
    this.showGuides = true,
  });

  final InputAlignKind kind;
  final bool showGuides;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.section,
      children: [
        Text(
          kind.label,
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.itemPrimary,
          ),
        ),
        for (final height in InputAlignCompare.heights)
          _AlignRow(
            kind: kind,
            height: height,
            focused: false,
            showGuides: showGuides,
          ),
      ],
    );
  }
}

/// 一行对照：左侧名称 / 中间输入框 + 参考线 / 右侧数值
class _AlignRow extends StatefulWidget {
  const _AlignRow({
    required this.kind,
    required this.height,
    required this.focused,
    required this.showGuides,
  });

  final InputAlignKind kind;
  final double height;
  final bool focused;
  final bool showGuides;

  @override
  State<_AlignRow> createState() => _AlignRowState();
}

class _AlignRowState extends State<_AlignRow> {
  final GlobalKey _slotKey = GlobalKey();
  final TextEditingController _controller = TextEditingController(
    text: '搜索版本名称',
  );
  final FocusNode _focusNode = FocusNode();

  _Measurement? _measurement;

  /// 探针 / 截图用：按「类型 + 高度 + 是否焦点」定位这一格
  ValueKey<String> get _fieldKey => ValueKey(
    'input-align-field-${widget.kind.name}-${widget.height.toInt()}'
    '-${widget.focused ? 'focus' : 'normal'}',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleMeasure());
  }

  @override
  void didUpdateWidget(covariant _AlignRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind || oldWidget.height != widget.height) {
      _measurement = null;
      _scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  Future<void> _measure() async {
    if (!mounted) return;
    final slot = _slotKey.currentContext;
    if (slot is! Element) return;
    final renderEditable = _findRenderEditable(slot);
    final slotBox = slot.findRenderObject();
    if (renderEditable == null || slotBox is! RenderBox) return;
    final span = renderEditable.text;
    final style = (span is TextSpan ? span.style : null) ?? const TextStyle();
    final ink = await _inkMetrics(style);
    if (!mounted || ink == null) return;

    // 行盒顶 = RenderEditable 的顶（单行）；baseline 按同一样式用 TextPainter 量
    final painter = TextPainter(
      text: TextSpan(text: _sample, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final baselineInLine = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();

    final editableTop =
        renderEditable.localToGlobal(Offset.zero).dy -
        slotBox.localToGlobal(Offset.zero).dy;
    final editableLeft =
        renderEditable.localToGlobal(Offset.zero).dx -
        slotBox.localToGlobal(Offset.zero).dx;
    final inkTop = editableTop + baselineInLine - ink.ascent;
    final inkBottom = editableTop + baselineInLine + ink.descent;
    setState(() {
      _measurement = _Measurement(
        inkTop: inkTop,
        inkBottom: inkBottom,
        lineHeight: renderEditable.size.height,
        width: slotBox.size.width,
        textLeft: editableLeft,
        textRight: editableLeft + renderEditable.size.width,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final skin = TemplateSkin.fromAppColors(
      colors: colors,
      dark: theme.brightness == Brightness.dark,
    );
    _measurement ??= null;
    return Row(
      spacing: AppSpacing.related,
      children: [
        SizedBox(
          width: 148,
          child: Text(
            widget.kind.label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.itemSecondary,
            ),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 260,
              child: Stack(
                key: _slotKey,
                children: [
                  SizedBox(
                    key: _fieldKey,
                    height: widget.height,
                    width: 260,
                    child: _buildField(skin),
                  ),
                  if (_measurement != null && widget.showGuides)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _AlignLinePainter(
                            height: widget.height,
                            inkTop: _measurement!.inkTop,
                            inkBottom: _measurement!.inkBottom,
                            textLeft: _measurement!.textLeft,
                            textRight: _measurement!.textRight,
                            centerColor: colors.interactive,
                            inkColor: colors.success,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            _measurement == null
                ? '测量中…'
                : _measurement!.describe(widget.height),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.itemSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildField(TemplateSkin skin) {
    final focusNode = widget.focused ? _focusNode : null;
    final autofocus = widget.focused;
    switch (widget.kind) {
      case InputAlignKind.cu:
        return CuTextField(
          controller: _controller,
          focusNode: focusNode,
          autofocus: autofocus,
        );
      case InputAlignKind.template:
        return TemplateTextField(
          skin: skin,
          controller: _controller,
        );
      case InputAlignKind.raw:
        return TextField(
          controller: _controller,
          focusNode: focusNode,
          autofocus: autofocus,
          style: TemplateType.item,
          decoration: const InputDecoration(),
        );
    }
  }
}

class _Measurement {
  const _Measurement({
    required this.inkTop,
    required this.inkBottom,
    required this.lineHeight,
    required this.width,
    required this.textLeft,
    required this.textRight,
  });

  final double inkTop;
  final double inkBottom;
  final double lineHeight;
  final double width;
  final double textLeft;
  final double textRight;

  String describe(double height) {
    final up = inkTop.toStringAsFixed(1);
    final down = (height - inkBottom).toStringAsFixed(1);
    final inkHeight = (inkBottom - inkTop).toStringAsFixed(1);
    final line = lineHeight.toStringAsFixed(1);
    return '上 $up · 下 $down · ink 高 $inkHeight · 行盒 $line';
  }
}

/// 参考线：盒中心（虚线）/ ink 上下沿（实线）
///
/// 画线时跳过文字占的横向区间，免得盖住字本身
class _AlignLinePainter extends CustomPainter {
  const _AlignLinePainter({
    required this.height,
    required this.inkTop,
    required this.inkBottom,
    required this.textLeft,
    required this.textRight,
    required this.centerColor,
    required this.inkColor,
  });

  final double height;
  final double inkTop;
  final double inkBottom;
  final double textLeft;
  final double textRight;
  final Color centerColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final left = 6.0;
    final right = size.width - 6;
    void dashed(double y) {
      final paint = Paint()
        ..color = centerColor.withAlpha(120)
        ..strokeWidth = 1;
      var x = left;
      while (x < right) {
        canvas.drawLine(Offset(x, y), Offset((x + 5).clamp(x, right), y), paint);
        x += 9;
      }
    }

    void solid(double y, Color color) {
      final paint = Paint()
        ..color = color.withAlpha(120)
        ..strokeWidth = 1;
      canvas.drawLine(Offset(left, y), Offset(right, y), paint);
    }

    // 盒中心在最上层（研究对齐时先看它），ink 线用成功色；
    // 半透明压过文字但还看得清字
    solid(inkTop, inkColor);
    solid(inkBottom, inkColor);
    dashed(height / 2);
  }

  @override
  bool shouldRepaint(covariant _AlignLinePainter oldDelegate) =>
      oldDelegate.height != height ||
      oldDelegate.inkTop != inkTop ||
      oldDelegate.inkBottom != inkBottom ||
      oldDelegate.textLeft != textLeft ||
      oldDelegate.textRight != textRight ||
      oldDelegate.centerColor != centerColor ||
      oldDelegate.inkColor != inkColor;
}

// ── 量测：字形 ink 相对 baseline 的上下沿（4x 光栅，只算一遍）───────────────

const String _sample = '搜索版本名称';

typedef _InkMetrics = ({double ascent, double descent});

final Map<String, Future<_InkMetrics?>> _inkCache = {};

Future<_InkMetrics?> _inkMetrics(TextStyle style) {
  final key =
      '${style.fontFamily}|${style.fontSize}|${style.fontWeight}|'
      '${style.fontStyle}|${style.letterSpacing}';
  return _inkCache.putIfAbsent(key, () => _measureInk(style));
}

Future<_InkMetrics?> _measureInk(TextStyle style) async {
  const scale = 4.0;
  TextPainter? painter;
  ui.Picture? picture;
  ui.Image? image;
  try {
    final probe = style.copyWith(
      height: null,
      leadingDistribution: TextLeadingDistribution.proportional,
      color: const Color(0xFF000000),
    );
    painter = TextPainter(
      text: TextSpan(text: _sample, style: probe),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final width = (painter.width * scale).ceil() + 2;
    final height = (painter.height * scale).ceil() + 2;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    painter.paint(canvas, Offset.zero);
    picture = recorder.endRecording();
    image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data?.buffer.asUint8List();
    if (bytes == null) return null;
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
    if (top < 0) return null;
    final inkTop = top / scale;
    final inkBottom = (bottom + 1) / scale;
    return (ascent: baseline - inkTop, descent: inkBottom - baseline);
  } catch (_) {
    // 量不出来就退回字体 ascent / descent 的近似值，别让演示页空白
    final fontSize = style.fontSize ?? 14;
    return (ascent: fontSize * 0.84, descent: fontSize * 0.14);
  } finally {
    image?.dispose();
    picture?.dispose();
    painter?.dispose();
  }
}

RenderEditable? _findRenderEditable(Element element) {
  final renderObject = element.renderObject;
  if (renderObject is RenderEditable) return renderObject;
  RenderEditable? found;
  element.visitChildren((child) {
    found ??= _findRenderEditable(child);
  });
  return found;
}

/// 回归护栏：真实工具栏槽位（`SizedBox(48) + OutlinedTextField → CuTextField`）
///
/// 用户 2026-11-27 截图的症状是「外框 48、内容按 38 贴顶」，上留白 13 / 下留白 21。
/// 这里把同一条委托链摆出来并读回数值：外框 / 内核 / 内层输入区都应是 48，
/// 上下留白差 ≤1；下面一行复刻旧构建的失败态，方便对照
class InputKernelHeightGuard extends StatefulWidget {
  const InputKernelHeightGuard({super.key});

  @override
  State<InputKernelHeightGuard> createState() => _InputKernelHeightGuardState();
}

class _InputKernelHeightGuardState extends State<InputKernelHeightGuard> {
  final GlobalKey _slotKey = GlobalKey();
  final TextEditingController _controller = TextEditingController(
    text: '搜索版本名称',
  );

  double? _outerHeight;
  double? _kernelHeight;
  double? _innerHeight;
  double? _editableTopGap;
  double? _editableBottomGap;

  bool get _pass =>
      _outerHeight != null &&
      _kernelHeight != null &&
      _innerHeight != null &&
      (_outerHeight! - 48).abs() < 0.6 &&
      (_kernelHeight! - _outerHeight!).abs() < 0.6 &&
      (_innerHeight! - _outerHeight!).abs() < 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _measure() {
    if (!mounted) return;
    final slot = _slotKey.currentContext;
    if (slot is! Element) return;
    final outer = slot.findRenderObject();
    final kernel = _findRenderBoxOf<CuTextField>(slot);
    final inner = _findRenderBoxOf<TextField>(slot);
    final editable = _findRenderEditable(slot);
    if (outer is! RenderBox || kernel == null || inner == null) return;
    final origin = outer.localToGlobal(Offset.zero);
    final editableTop = editable == null
        ? null
        : editable.localToGlobal(Offset.zero).dy - origin.dy;
    final editableHeight = editable?.size.height;
    setState(() {
      _outerHeight = outer.size.height;
      _kernelHeight = kernel.size.height;
      _innerHeight = inner.size.height;
      _editableTopGap = editableTop;
      _editableBottomGap = (editableTop == null || editableHeight == null)
          ? null
          : outer.size.height - editableTop - editableHeight;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final pass = _pass;
    final statusColor = pass ? colors.success : colors.error;
    final lines = <String>[
      '外框 ${_fmt(_outerHeight)} / 内核 ${_fmt(_kernelHeight)} / '
          '内层 TextField ${_fmt(_innerHeight)}',
      if (_editableTopGap != null && _editableBottomGap != null)
        'EditableText 行盒高 ${_fmt(_editableTopGap! + _editableBottomGap!)}，'
            '上留白 ${_fmt(_editableTopGap!)} / 下留白 ${_fmt(_editableBottomGap!)}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            SizedBox(
              width: 148,
              child: Text(
                '真实委托链（48 槽位）',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
            ),
            SizedBox(
              key: _slotKey,
              width: 260,
              height: 48,
              child: OutlinedTextField(
                controller: _controller,
                decoration: const OutlinedInputDecoration(
                  hintText: '搜索版本名称、发行号或路径…',
                ),
              ),
            ),
            Expanded(
              child: Text(
                pass ? '✓ 通过' : '✗ 失败',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        for (final line in lines)
          Text(
            line,
            style: theme.textTheme.labelSmall?.copyWith(color: statusColor),
          ),
        Builder(
          builder: (context) {
            final media = MediaQuery.of(context);
            final density = theme.visualDensity;
            return Text(
              '运行环境：dpr ${media.devicePixelRatio.toStringAsFixed(2)} · '
              'textScaler ${media.textScaler.scale(1.0).toStringAsFixed(2)} · '
              '主题密度 (${density.horizontal}, ${density.vertical})'
              '（内核内衬固定按 standard 排，桌面 compact 不会顶偏）',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.itemHint,
              ),
            );
          },
        ),
        Row(
          spacing: AppSpacing.related,
          children: [
            SizedBox(
              width: 148,
              child: Text(
                '旧构建失败态（复刻）',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
            ),
            Container(
              width: 260,
              height: 48,
              decoration: BoxDecoration(
                color: colors.lowBackgroundOnCard,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: colors.error),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  height: 38,
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  color: colors.error.withAlpha(30),
                  child: Center(
                    child: Text(
                      '内容 38 贴顶',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Text(
                '上留白 ≈13 / 下留白 ≈21（用户截图）',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _fmt(double? value) =>
      value == null ? '?' : value.toStringAsFixed(1);
}

RenderBox? _findRenderBoxOf<T extends Widget>(Element element) {
  final renderObject = element.renderObject;
  if (element.widget is T && renderObject is RenderBox) return renderObject;
  RenderBox? found;
  element.visitChildren((child) {
    found ??= _findRenderBoxOf<T>(child);
  });
  return found;
}
