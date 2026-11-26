import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的统一设置行：左侧标题 + 一句说明，右侧一个控件
///
/// 布局规则（按**这一行实际可用宽度**判断，不看窗口档位）：
/// - 可用宽 ≥ [inlineMinWidthFor]：标题 / 说明在左、控件在右，控件垂直居中
/// - 不够时改成上下两段：标题 + 说明在上、控件在下
///
/// 高度规则：单行布局最小 [height]（上下衬 8×2 + 开关热区 48）；
/// 上下布局固定 [stackedHeight]（上下衬 8×2 + 标题说明 38 + 间距 4 + 控件最高 48）
class VersionSettingRow extends StatelessWidget {
  const VersionSettingRow({
    super.key,
    required this.title,
    required this.description,
    required this.control,
    this.controlWidth,
    this.controlMinWidth = 110,
    this.stacked,
  });

  /// 单行布局的最小行高：上下衬 8×2 + 内容最高 48（开关热区）
  static const double height = 64;

  /// 上下布局的固定行高：上下衬 8×2 + 标题说明 38 + 间距 4 + 控件最高 48
  static const double stackedHeight = 108;

  /// 单行布局时标题 + 说明至少保留的宽度
  static const double titleMinWidth = 200;

  /// 三格分段这类宽控件的默认占宽
  static const double controlWidthWide = 300;

  /// 标题块与控件之间的间距
  static const double gap = AppSpacing.related;

  /// 上下布局里标题块与控件的间距
  static const double stackedGap = AppSpacing.tight;

  final String title;

  /// 一句话说明：**单行**，超宽省略，不换行撑高
  final String description;

  final Widget control;

  /// 宽控件占宽（分段 / 下拉 / 输入框）；为空时按 [controlMinWidth] 参与阈值
  final double? controlWidth;

  /// 窄控件（开关 / 按钮 / 只读值）参与阈值计算的最小宽
  final double controlMinWidth;

  /// 兼容旧调用：true 强制上下布局、false 强制单行；
  /// 为空（新调用默认）时按这一行的实际可用宽度自动判断
  final bool? stacked;

  /// 单行布局所需的最小行宽：标题最小宽 + 间距 + 控件宽
  static double inlineMinWidthFor({
    double? controlWidth,
    double controlMinWidth = 110,
  }) => titleMinWidth + gap + (controlWidth ?? controlMinWidth);

  /// 这一档可用宽下是否走上下布局
  bool isStackedAt(double availableWidth) =>
      stacked ??
      (availableWidth <
          inlineMinWidthFor(
            controlWidth: controlWidth,
            controlMinWidth: controlMinWidth,
          ));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (isStackedAt(constraints.maxWidth)) {
          return _buildStacked(context);
        }
        return _buildInline(context);
      },
    );
  }

  /// 单行：标题说明在左、控件在右并垂直居中；高度固定 [height]
  Widget _buildInline(BuildContext context) {
    return SizedBox(
      height: height,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _buildTitleBlock(context)),
              const SizedBox(width: gap),
              if (controlWidth != null)
                SizedBox(width: controlWidth, child: control)
              else
                control,
            ],
          ),
        ),
      ),
    );
  }

  /// 上下两段：标题 + 说明在上、控件在下，行高固定
  Widget _buildStacked(BuildContext context) {
    return SizedBox(
      height: stackedHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: stackedGap,
            children: [
              _buildTitleBlock(context),
              SizedBox(width: double.infinity, child: control),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleBlock(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
        ),
        Text(
          description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }
}
