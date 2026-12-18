import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 下拉选项
class CuSelectOption<T> {
  const CuSelectOption({
    required this.value,
    required this.label,
    this.icon,
    this.labelTrailing,
    this.subtitle,
    this.hint,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// 第一行文字后的尾部小部件（如类型标签）；为 null 时不占位
  final Widget? labelTrailing;

  /// 第二行文字（如路径 / 备注）；为 null 时条目保持单行
  final String? subtitle;

  /// 悬停时展示的完整文字（走项目 HintLayer 口径）；为 null 时不挂提示
  final String? hint;
}

/// 内核下拉选择：复用项目既有的 [DropdownLayer]（展开面板、选中态、外点关闭、
/// 上下键 + Enter 都在它那），这里只把 [CuSelectOption] 映射成 [DropdownOption]
///
/// 头部与输入框、按钮同一档：高度 [kCuControlHeight]、圆角 `TemplateRadius.controlOuter`、
/// 1px 控件描边，展开时换 2px 强调色描边 + 强调色软底；不用官方 MenuAnchor
///
/// 需要两行内容（头部第二行 / 选项第二行）时只多传 [headSubtitle]、[headHint]、
/// [CuSelectOption.subtitle]、[CuSelectOption.hint] 四个可选参数；面板仍是
/// [DropdownLayer] 的标准面板
///
/// 需要排序方向切换时，传入 [sortDescending] 与 [onSortOrderChanged]：
/// 头部仅保留当前方向的轻量指示箭头；展开下拉面板后，顶部会呈现一条独立的升降序
/// 切换选项（带旋转过渡与分割线），点击即可在下拉框内直接切换降序 / 升序。
class CuSelect<T> extends StatelessWidget {
  const CuSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint,
    this.enabled = true,
    this.expanded = false,
    this.width,
    this.consumeTapOutside = false,
    this.headSubtitle,
    this.headHint,
    this.headTrailing,
    this.sortDescending,
    this.onSortOrderChanged,
    this.sortDescendingLabel,
    this.sortAscendingLabel,
    this.sortDescendingHint,
    this.sortAscendingHint,
  });

  final List<CuSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? hint;
  final bool enabled;

  /// 撑满可用宽度
  final bool expanded;

  /// 自定义宽度；为空时按 [expanded] 决定（撑满或 240）
  final double? width;

  /// 菜单展开时是否吞掉外部点击（不传给下层页面）；默认 false 透传
  final bool consumeTapOutside;

  /// 头部第二行文字（如选中项的路径）；为 null 时头部保持单行
  final String? headSubtitle;

  /// 头部悬停时展示的完整文字（走项目 HintLayer 口径）；为 null 时不挂提示
  final String? headHint;

  /// 头部第一行文字后的尾部小部件（如类型标签）；为 null 时默认树不变
  final Widget? headTrailing;

  /// 非空时启用内置排序方向切换（`true` 降序 / `false` 升序），作为下拉框内部选项呈现
  final bool? sortDescending;

  /// 切换排序方向回调（点击下拉菜单内排序方向选项或重复点选当前项触发）
  final ValueChanged<bool>? onSortOrderChanged;

  /// 下拉框内部选项的降序显示文案（默认读 l10n `modListOrderDesc`）
  final String? sortDescendingLabel;

  /// 下拉框内部选项的升序显示文案（默认读 l10n `modListOrderAsc`）
  final String? sortAscendingLabel;

  /// 降序态悬停提示
  final String? sortDescendingHint;

  /// 升序态悬停提示
  final String? sortAscendingHint;

  Widget? _buildHeadTrailing(TemplateSkin skin) {
    final descending = sortDescending;
    if (descending == null) return headTrailing;
    final indicator = AnimatedRotation(
      turns: descending ? 0.0 : 0.5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: Icon(
        CuIcons.arrowDown,
        size: 13,
        color: enabled ? skin.textSecondary : skin.textDisabled,
      ),
    );
    if (headTrailing == null) return indicator;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TemplateSpace.xs,
      children: [headTrailing!, indicator],
    );
  }

  Widget _buildSortOrderMenuOption(
    BuildContext context,
    TemplateSkin skin,
    bool descending,
  ) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final colors = AppColors.of(context);
    final label = descending
        ? (sortDescendingLabel ?? l10n.modListOrderDesc)
        : (sortAscendingLabel ?? l10n.modListOrderAsc);
    final tooltip = descending ? sortDescendingHint : sortAscendingHint;
    final canToggle = enabled && onSortOrderChanged != null;

    Widget row = CuPressable(
      onTap: canToggle ? () => onSortOrderChanged!(!descending) : null,
      borderRadius: BorderRadius.circular(TemplateRadius.control),
      backgroundColor: Colors.transparent,
      hoverColor: skin.hoverOn(skin.surface),
      pressedColor: skin.pressedOn(skin.surface),
      rippleColor: colors.splash,
      padding: const EdgeInsets.symmetric(
        horizontal: TemplateSpace.sm + TemplateSpace.xxs,
        vertical: TemplateSpace.sm - 1,
      ),
      child: Row(
        spacing: TemplateSpace.sm,
        children: [
          AnimatedRotation(
            turns: descending ? 0.0 : 0.5,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: Icon(
              CuIcons.arrowDown,
              size: AppIconSize.inline,
              color: skin.textSecondary,
            ),
          ),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TemplateType.item.copyWith(
                color: skin.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Icon(
            CuIcons.swapVert,
            size: 14,
            color: skin.textSecondary,
          ),
        ],
      ),
    );

    if (tooltip != null && tooltip.isNotEmpty) {
      row = HintLayer(hint: tooltip, child: row);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TemplateSpace.xs,
            vertical: TemplateSpace.xxs,
          ),
          child: Container(height: 1, color: skin.border),
        ),
      ],
    );
  }

  Widget? _optionTrailing(TemplateSkin skin, CuSelectOption<T> option) {
    return option.labelTrailing;
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final descending = sortDescending;
    final hasSortOption = descending != null && onSortOrderChanged != null;

    Widget select = DropdownLayer<T>(
      initialValue: value,
      hintText: hint ?? (context.maybeL10n ?? AppL10n.current).commonPleaseSelect,
      headSubtitle: headSubtitle,
      headHint: headHint,
      headTrailing: _buildHeadTrailing(skin),
      topWidget: hasSortOption
          ? (ctx, _) => _buildSortOrderMenuOption(ctx, cuSkinOf(ctx), descending)
          : null,
      options: [
        for (final option in options)
          DropdownOption(
            value: option.value,
            label: option.label,
            labelTrailing: _optionTrailing(skin, option),
            subtitle: option.subtitle,
            hint: option.hint,
            leading: option.icon == null
                ? null
                : Icon(
                    option.icon,
                    size: AppIconSize.inline,
                    color: skin.textSecondary,
                  ),
          ),
      ],
      onSelect: (next) {
        if (next == value && descending != null && onSortOrderChanged != null) {
          onSortOrderChanged!(!descending);
          return;
        }
        onChanged(next);
      },
      width: width ?? (expanded ? double.infinity : 240),
      // 单行条目按 40、两行条目按 58 估算总高；带内部排序选项时多预留 48px
      menuHeight: (options.fold<double>(
                0,
                (sum, option) =>
                    sum +
                    ((option.subtitle == null && option.hint == null)
                        ? 40.0
                        : 58.0),
              ) +
              (hasSortOption ? 48.0 : 0.0))
          .clamp(80.0, 320.0),
      consumeTapOutside: consumeTapOutside,
    );

    if (!enabled) {
      // IgnorePointer 只挡指针，键盘 / 焦点遍历仍能把下拉打开：真禁用要连焦点一起排掉
      select = ExcludeFocus(
        child: IgnorePointer(
          child: Semantics(
            enabled: false,
            child: Opacity(opacity: 0.5, child: select),
          ),
        ),
      );
    }
    return select;
  }
}
