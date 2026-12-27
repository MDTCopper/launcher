import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的统一设置行：标题 + 最多两行说明 + 一个控件
///
/// 布局规则（先看这一行的控件类型，再看实际可用宽度与说明行数）：
/// - 窄布局（[narrow]）**只对「能自然拉伸的控件」强制上下布局**：输入框、分段、
///   下拉头、滑条这类控件整行宽才自然；按钮 / 开关 / 只读值不适合拉伸，
///   窄屏仍保持左右布局（标题说明在左、控件在右、垂直居中），控件不整行宽
/// - 单行布局：可用宽 ≥ [inlineMinWidthFor]；说明在左侧最多 [maxDescriptionLines] 行
/// - 说明在单行宽度下会超过 [maxDescriptionLines] 行：转上下布局，给说明整行宽度
/// - 上下布局文本上限：标题 1 行 + 说明 2 行 = [maxStackedTextLines] 行；
///   超过说明文案太长，测试钩子 [debugInfos] 会把这类行记下来
class VersionSettingRow extends StatelessWidget {
  const VersionSettingRow({
    super.key,
    required this.title,
    this.description = '',
    required this.control,
    this.controlWidth,
    this.wideControlWidth,
    this.controlMinWidth = 110,
    this.stacked,
    this.narrow = false,
    this.controlKind,
    this.stretchControl,
    this.fullWidthDescription = false,
  });

  /// 说明最多显示的行数（单行 / 上下布局都一样，不靠省略号截断）
  static const int maxDescriptionLines = 2;

  /// 上下布局的文本行数上限：标题 1 行 + 说明 2 行
  static const int maxStackedTextLines = maxDescriptionLines + 1;

  /// 单行布局最小行高：上下衬 8×2 + 控件热区 48
  static const double height = 64;

  /// 上下布局在说明满两行、控件 48 高时的高度（估算口径）
  static const double stackedHeight = 122;

  /// 单行布局时标题 + 说明至少保留的宽度
  static const double titleMinWidth = 200;

  /// 窄屏下「不可拉伸控件」单行布局的最小行宽（标题 + 间距 + 按钮/开关）
  static const double narrowInlineMinWidth = 240;

  /// 三格分段这类宽控件的默认占宽
  static const double controlWidthWide = 300;

  /// 标题块与控件之间的间距
  static const double gap = AppSpacing.related;

  /// 上下布局里标题块与控件的间距
  static const double stackedGap = AppSpacing.tight;

  /// 标题 / 说明的单行高度（与设计层字号对应，估算与测量共用）
  static const double titleLineHeight = 20;
  static const double descriptionLineHeight = 16;

  final String title;

  /// 说明：最多 [maxDescriptionLines] 行；为空时这一行只显示标题
  final String description;

  final Widget control;

  /// 宽控件占宽（分段 / 下拉 / 输入框）；为空时按 [controlMinWidth] 参与阈值
  final double? controlWidth;

  /// 宽屏（窗口宽度 >= [wideWindowBreakpoint]）时替代 [controlWidth] 的占宽；
  /// 为 null 时不启用宽屏加宽
  final double? wideControlWidth;

  /// 宽屏加宽阈值：只有显式传 [wideControlWidth] 的行才受影响
  static const double wideWindowBreakpoint = 1200;

  /// 窄控件（开关 / 按钮 / 只读值）参与阈值计算的最小宽
  final double controlMinWidth;

  /// 强制布局：true 强制上下布局、false 强制单行；
  /// 为空（默认）时按这一行的实际可用宽度与说明行数自动判断
  final bool? stacked;

  /// 窄布局（窗口窄 / 竖屏）：可拉伸控件强制上下布局，按钮 / 开关保持左右
  final bool narrow;

  /// 控件类别覆盖：自定义组合控件无法从类型推断时由调用方声明
  /// （`button` / `switch` / `textfield` / `segment` / `select` / `group` / `readonly`）
  final String? controlKind;

  /// 是否「可自然拉伸」覆盖：与 [controlKind] 配套，决定窄屏是否强制上下
  final bool? stretchControl;

  /// 单行模式下说明文字是否占满整行可用宽度（不受右侧控件挤压）
  final bool fullWidthDescription;

  /// 当前是不是窄布局（与三档骨架同一判定：竖屏或桌面宽度 < 600）
  static bool isNarrowLayout(BuildContext context) =>
      AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));

  /// 单行布局所需的最小行宽：标题最小宽 + 间距 + 控件宽
  static double inlineMinWidthFor({
    double? controlWidth,
    double controlMinWidth = 110,
  }) => titleMinWidth + gap + (controlWidth ?? controlMinWidth);

  /// 说明在指定宽度下会排几行：与真实 [Text] 同参测量，测试与估算共用
  static int descriptionLines({
    required String text,
    required TextStyle? style,
    required double maxWidth,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    if (maxWidth <= 0) return maxDescriptionLines + 2;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: null,
    )..layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  /// 测试钩子：最近一帧每个设置行的测量结果；测试里先 clear 再 pump
  @visibleForTesting
  static final List<VersionSettingRowDebugInfo> debugInfos =
      <VersionSettingRowDebugInfo>[];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = AppColors.of(context);
        final textTheme = Theme.of(context).textTheme;
        final textScaler = MediaQuery.textScalerOf(context);
        final titleStyle = textTheme.bodyMedium?.copyWith(
          color: colors.itemPrimary,
        );
        final descriptionStyle = textTheme.bodySmall?.copyWith(
          color: colors.itemHint,
        );

        final width = constraints.maxWidth;
        final effectiveControlWidth = _effectiveControlWidth(context);
        final kind = _controlKindOf(control);
        final stretchControl = _isStretchControl(kind);
        final effectiveMinControlWidth =
            effectiveControlWidth ??
            (kind == 'switch' ? 56.0 : controlMinWidth);
        final hasDescription = description.isNotEmpty;
        final inlineDescWidth = fullWidthDescription
            ? width
            : width - gap - effectiveMinControlWidth;
        final inlineLines = hasDescription
            ? descriptionLines(
                text: description,
                style: descriptionStyle,
                maxWidth: inlineDescWidth,
                textScaler: textScaler,
              )
            : 0;
        final stackedLines = hasDescription
            ? descriptionLines(
                text: description,
                style: descriptionStyle,
                maxWidth: width,
                textScaler: textScaler,
              )
            : 0;
        final narrowInlineTooTight =
            narrow &&
            !stretchControl &&
            (width < math.max(narrowInlineMinWidth, controlMinWidth + 140) ||
                width * 0.55 < controlMinWidth);
        // 开关控件不落到左下角堆叠：若行内说明超过 2 行，改用「标题+右开关 / 下方全宽说明」
        final switchOverflowToFullWidthDesc =
            kind == 'switch' &&
            stacked == null &&
            inlineLines > maxDescriptionLines;
        final effectiveFullWidthDescription =
            fullWidthDescription || switchOverflowToFullWidthDesc;

        // 窄屏只强制「可拉伸控件」上下布局；按钮 / 开关等保持左右布局，
        // 若空间不足以容纳右侧控件或说明超过 2 行（非开关），则自动切上下布局
        final useStacked =
            (narrow && stretchControl) ||
            (stacked ?? false) ||
            (!narrow &&
                width <
                    inlineMinWidthFor(
                      controlWidth: effectiveControlWidth,
                      controlMinWidth: controlMinWidth,
                    )) ||
            narrowInlineTooTight ||
            (!switchOverflowToFullWidthDesc &&
                inlineLines > maxDescriptionLines);

        assert(() {
          if (debugInfos.length >= 128) {
            debugInfos.removeAt(0);
          }
          debugInfos.add(
            VersionSettingRowDebugInfo(
              title: title,
              controlKind: kind,
              stretchControl: stretchControl,
              layout: useStacked ? 'stacked' : 'inline',
              inlineLines: inlineLines,
              stackedLines: stackedLines,
              renderedLines: useStacked
                  ? stackedLines.clamp(0, maxDescriptionLines)
                  : inlineLines.clamp(0, maxDescriptionLines),
              tooLong: useStacked && stackedLines > maxDescriptionLines,
              description: description,
            ),
          );
          return true;
        }());

        if (useStacked) {
          return _buildStacked(context, titleStyle, descriptionStyle);
        }
        return _buildInline(
          context,
          titleStyle,
          descriptionStyle,
          width,
          effectiveControlWidth,
          effectiveFullWidthDescription: effectiveFullWidthDescription,
        );
      },
    );
  }

  /// 宽屏时改用 [wideControlWidth]（未传则仍是 [controlWidth]）
  double? _effectiveControlWidth(BuildContext context) {
    if (wideControlWidth == null) return controlWidth;
    final windowWidth = MediaQuery.sizeOf(context).width;
    return windowWidth >= wideWindowBreakpoint ? wideControlWidth : controlWidth;
  }

  /// 单行：标题说明在左、控件在右并垂直居中；最小高度 [height]
  ///
  /// 窄屏下不可拉伸控件（按钮 / 开关 / 只读值）限宽并右对齐，控件按自身尺寸
  /// 摆放、不拉满整行；可拉伸控件本来就走上下布局，不会走到这里
  Widget _buildInline(
    BuildContext context,
    TextStyle? titleStyle,
    TextStyle? descriptionStyle,
    double width,
    double? effectiveControlWidth, {
    bool effectiveFullWidthDescription = false,
  }) {
    final kind = _controlKindOf(control);
    final stretchControl = _isStretchControl(kind);
    final Widget controlBox;
    if (effectiveControlWidth != null) {
      controlBox = SizedBox(width: effectiveControlWidth, child: control);
    } else if (narrow && !stretchControl) {
      controlBox = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width * 0.55),
        child: Align(
          alignment: Alignment.centerRight,
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: control,
        ),
      );
    } else {
      controlBox = control;
    }
    if (effectiveFullWidthDescription && description.isNotEmpty) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.inline,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                  const SizedBox(width: gap),
                  controlBox,
                ],
              ),
              Text(
                description,
                maxLines: maxDescriptionLines,
                overflow: TextOverflow.ellipsis,
                style: descriptionStyle,
              ),
            ],
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _buildTitleBlock(context, titleStyle, descriptionStyle),
            ),
            const SizedBox(width: gap),
            controlBox,
          ],
        ),
      ),
    );
  }

  /// 上下两段：标题 + 最多两行说明在上、控件在下
  Widget _buildStacked(
    BuildContext context,
    TextStyle? titleStyle,
    TextStyle? descriptionStyle,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: stackedGap,
        children: [
          _buildTitleBlock(context, titleStyle, descriptionStyle),
          if (_isStretchControl(_controlKindOf(control)))
            SizedBox(width: double.infinity, child: control)
          else
            Align(alignment: Alignment.centerLeft, child: control),
        ],
      ),
    );
  }

  /// 控件类别：测试按类别统计窄屏布局，也用来判定「是否可自然拉伸」
  static String _controlKindOf(Widget control) {
    if (control is CuTextField) return 'textfield';
    if (control is CuSegment) return 'segment';
    if (control is AdaptiveSelect) return 'select';
    if (control is CuSelect) return 'select';
    if (control is CuSwitch) return 'switch';
    if (control is CuButton) return 'button';
    if (control is Wrap) return 'group';
    return 'readonly';
  }

  /// 能自然拉伸的控件：输入框 / 分段 / 下拉头（滑条直接挂在卡片里，不在行内）
  static bool _isStretchControl(String kind) =>
      kind == 'textfield' || kind == 'segment' || kind == 'select';

  Widget _buildTitleBlock(
    BuildContext context,
    TextStyle? titleStyle,
    TextStyle? descriptionStyle,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: titleStyle,
        ),
        if (description.isNotEmpty)
          Text(
            description,
            maxLines: maxDescriptionLines,
            overflow: TextOverflow.ellipsis,
            style: descriptionStyle,
          ),
      ],
    );
  }
}

/// 单行测量结果（测试用）
@visibleForTesting
class VersionSettingRowDebugInfo {
  const VersionSettingRowDebugInfo({
    required this.title,
    required this.controlKind,
    required this.stretchControl,
    required this.layout,
    required this.inlineLines,
    required this.stackedLines,
    required this.renderedLines,
    required this.tooLong,
    required this.description,
  });

  final String title;

  /// 控件类别：`button` / `switch` / `textfield` / `segment` / `select` /
  /// `group`（多按钮组）/ `readonly`
  final String controlKind;

  /// 控件是否能自然拉伸（决定窄屏是否强制上下布局）
  final bool stretchControl;

  /// `inline` / `stacked`
  final String layout;

  /// 按单行布局左侧说明宽算出来的行数
  final int inlineLines;

  /// 按整行宽（上下布局）算出来的行数
  final int stackedLines;

  /// 实际显示行数（封顶 [VersionSettingRow.maxDescriptionLines]）
  final int renderedLines;

  /// 上下布局下仍超过两行：文案太长
  final bool tooLong;

  final String description;
}
