import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的统一设置行：标题 + 最多两行说明 + 一个控件
///
/// 布局规则（先看这一行的实际可用宽度，再看说明要几行）：
/// - 窄布局（[narrow]）：一律上下布局，标题说明在上、控件占满下方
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
    this.controlMinWidth = 110,
    this.stacked,
    this.narrow = false,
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

  /// 窄控件（开关 / 按钮 / 只读值）参与阈值计算的最小宽
  final double controlMinWidth;

  /// 兼容旧调用：true 强制上下布局、false 强制单行；
  /// 为空（默认）时按这一行的实际可用宽度与说明行数自动判断
  final bool? stacked;

  /// 窄布局（窗口窄 / 竖屏）：一律上下布局
  final bool narrow;

  /// 当前是不是窄布局（与三档骨架同一判定：竖屏或桌面宽度 < 600）
  static bool isNarrowLayout(BuildContext context) =>
      AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));

  /// 单行布局所需的最小行宽：标题最小宽 + 间距 + 控件宽
  static double inlineMinWidthFor({
    double? controlWidth,
    double controlMinWidth = 110,
  }) => titleMinWidth + gap + (controlWidth ?? controlMinWidth);

  /// 说明在指定宽度下会排几行：与真实 [Text] 同参测量，探针与估算共用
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

  /// 探针钩子：最近一帧每个设置行的测量结果；测试里先 clear 再 pump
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
        final hasDescription = description.isNotEmpty;
        final inlineDescWidth = width - gap - (controlWidth ?? controlMinWidth);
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

        final useStacked =
            narrow ||
            (stacked ?? false) ||
            width <
                inlineMinWidthFor(
                  controlWidth: controlWidth,
                  controlMinWidth: controlMinWidth,
                ) ||
            inlineLines > maxDescriptionLines;

        debugInfos.add(
          VersionSettingRowDebugInfo(
            title: title,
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

        if (useStacked) {
          return _buildStacked(context, titleStyle, descriptionStyle);
        }
        return _buildInline(context, titleStyle, descriptionStyle);
      },
    );
  }

  /// 单行：标题说明在左、控件在右并垂直居中；最小高度 [height]
  Widget _buildInline(
    BuildContext context,
    TextStyle? titleStyle,
    TextStyle? descriptionStyle,
  ) {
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
            if (controlWidth != null)
              SizedBox(width: controlWidth, child: control)
            else
              control,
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
          SizedBox(width: double.infinity, child: control),
        ],
      ),
    );
  }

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
          maxLines: 1,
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
    required this.layout,
    required this.inlineLines,
    required this.stackedLines,
    required this.renderedLines,
    required this.tooLong,
    required this.description,
  });

  final String title;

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
