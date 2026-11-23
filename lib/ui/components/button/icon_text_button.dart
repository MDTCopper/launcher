import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 动作的重量：一个视图里只该有一个 [ActionWeight.primary]
///
/// 四级只差底色与前景，几何完全一样；依据见 `.project_status/components.md`
/// 的「视觉重心与动作分级」；注意 [danger] 是**语义**（破坏性）借了这一档表达，
/// 将来若要「轻量的危险」（红字不实心）再拆成独立的语义参数
enum ActionWeight { primary, secondary, tertiary, danger }

/// 无状态的图标 + 文本按钮（基于 [CuPressable]，变色反馈、不缩放）
///
/// 与 [ActionButton]（有选中态）区分：无选中状态，适合不持久的操作入口
/// 图标与文本共色（按 [weight] 取），尺寸按内容收缩
///
/// 内容始终居中：父级用固定宽 / stretch 把按钮撑得比内容宽时不贴左
///
/// 禁用 = [onTap] 与 [onLongTap] 都不给：前景置灰、实心档丢掉底色、不再浮出
class IconTextButton extends StatelessWidget {
  final IconData icon;
  final String content;
  final double? width;
  final double? heigth;
  final VoidCallback? onTap;
  final VoidCallback? onLongTap;
  final double? pressedScale;
  final double hoverElevation;
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final ActionWeight weight;

  /// 图标字形的视觉补偿（逻辑像素，默认 0）
  ///
  /// 有些图标字形的 ink 本身在 18×18 槽里左右不对称（例如三角、箭头类），
  /// 内容盒虽然居中、看起来仍偏；给这个参数就在绘制上把图标横向挪一点，
  /// 不参与布局（按钮尺寸、图标与文字的间距都不变），默认 0 保持原观感
  final double iconOpticalOffset;

  const IconTextButton({
    super.key,
    this.width,
    this.heigth,
    required this.icon,
    required this.content,
    this.onTap,
    this.onLongTap,
    this.pressedScale,
    this.hoverElevation = 2,
    this.backgroundColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.margin,
    this.borderRadius,
    this.weight = ActionWeight.secondary,
    this.iconOpticalOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final (weightBackground, weightForeground) = switch (weight) {
      // 实心档就用 interactive：浅色 copper700 / 暗色 copper600
      // 它的白字对比只有 2.95:1（不达标），但换成更深的 interactiveHigh 会发闷，
      // 用户 2026-10-05 选「宁可发白也不要发闷」；两头兼顾要 copper800，见 components.md
      ActionWeight.primary => (colors.interactive, colors.itemOnInteractive),
      ActionWeight.secondary => (
        colors.highBackgroundOnCard,
        colors.itemSecondary,
      ),
      // 三级不给主题色：主题色文字会比中性底 + 灰字的二级更抢眼，层级会倒挂
      ActionWeight.tertiary => (Colors.transparent, colors.itemSecondary),
      // danger 只有 colors.error 这一档可用（更深的那档在 Palette 层，
      // 按分层规矩 Widget 不能直接取）⇒ 它的对比度问题留给色板那一轮
      ActionWeight.danger => (colors.error, colors.itemOnInteractive),
    };

    final enabled = onTap != null || onLongTap != null;
    // 实心档禁用时丢掉底色，免得一个点不动的按钮还在抢注意力
    final filled =
        weight == ActionWeight.primary || weight == ActionWeight.danger;
    final background = !enabled && filled
        ? colors.lowBackgroundOnCard
        : (backgroundColor ?? weightBackground);
    final itemColor = enabled ? weightForeground : colors.itemHint;

    Widget child = CuPressable(
      backgroundColor: background,
      padding: padding,
      margin: margin,
      borderRadius: borderRadius ?? BorderRadius.circular(4),
      onTap: onTap,
      onLongTap: onLongTap,
      child: IconTheme(
        data: IconTheme.of(context).copyWith(color: itemColor),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          // 内容始终居中：父级把按钮撑宽时（固定宽 / stretch）不贴左
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (iconOpticalOffset == 0)
              Icon(icon, size: 18)
            else
              Transform.translate(
                offset: Offset(iconOpticalOffset, 0),
                child: Icon(icon, size: 18),
              ),
            const SizedBox(width: 8),
            Text(
              content,
              style: theme.textTheme.bodyMedium?.copyWith(color: itemColor),
            ),
          ],
        ),
      ),
    );

    if (width != null || heigth != null) {
      child = SizedBox(width: width, height: heigth, child: child);
    }

    return child;
  }
}
