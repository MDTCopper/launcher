import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 板块内容卡片内通用的可展开折叠区块（归属 panel 组合层）
///
/// 统一封装「可点击标题行（图标 + 标题平滑过渡 + 旋转指示箭头）+ 淡入分割线 +
/// [CuExpand] 丝滑展开正文」，适用于云存档高级操作、联机高级选项/规则说明等场景。
///
/// 支持两种状态管理方式：
/// - **受控模式**：传入 [expanded] 与 [onChanged]；
/// - **非受控模式**：不传 [expanded]，由组件内部以 [initiallyExpanded] 维护状态。
class ExpandableSection extends StatefulWidget {
  const ExpandableSection({
    super.key,
    required this.title,
    required this.child,
    this.expandedTitle,
    this.subtitle,
    this.icon,
    this.trailing,
    this.expanded,
    this.initiallyExpanded = false,
    this.onChanged,
    this.showDivider = true,
    this.headerPadding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.tight,
      vertical: AppSpacing.related,
    ),
    this.contentPadding = const EdgeInsets.only(top: AppSpacing.group),
  });

  /// 收起态标题（未提供 [expandedTitle] 时展开态也沿用此标题）
  final String title;

  /// 展开态标题（可选）；与 [title] 不同时自动播放柔和交叉淡入淡出
  final String? expandedTitle;

  /// 标题下方补充说明（可选）
  final String? subtitle;

  /// 左侧图标（可选）
  final IconData? icon;

  /// 标题与右侧箭头之间的附加徽标/操作（可选）
  final Widget? trailing;

  /// 展开后的正文内容
  final Widget child;

  /// 受控展开状态；为 null 时走内部非受控状态
  final bool? expanded;

  /// 非受控模式的初始展开状态
  final bool initiallyExpanded;

  /// 展开状态切换回调
  final ValueChanged<bool>? onChanged;

  /// 展开时是否在标题行与正文之间淡入一条细分割线
  final bool showDivider;

  final EdgeInsetsGeometry headerPadding;
  final EdgeInsetsGeometry contentPadding;

  @override
  State<ExpandableSection> createState() => _ExpandableSectionState();
}

class _ExpandableSectionState extends State<ExpandableSection> {
  late bool _internalExpanded = widget.initiallyExpanded;

  bool get _isExpanded => widget.expanded ?? _internalExpanded;

  void _toggle() {
    final next = !_isExpanded;
    if (widget.expanded == null) {
      setState(() => _internalExpanded = next);
    }
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final expanded = _isExpanded;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final effectiveTitle =
        expanded && widget.expandedTitle != null
            ? widget.expandedTitle!
            : widget.title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CuPressable(
          borderRadius: AppRadius.itemShape,
          backgroundColor: expanded
              ? colors.highBackgroundOnCard.withAlpha(110)
              : Colors.transparent,
          padding: widget.headerPadding,
          onTap: _toggle,
          child: Row(
            spacing: AppSpacing.related,
            children: [
              if (widget.icon != null)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: expanded
                        ? colors.interactive.withAlpha(28)
                        : colors.highBackgroundOnCard,
                    borderRadius: BorderRadius.circular(AppRadius.item),
                  ),
                  child: Icon(
                    widget.icon,
                    size: AppIconSize.inline,
                    color: expanded ? colors.interactive : colors.itemSecondary,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    AnimatedSwitcher(
                      duration: duration,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previousChildren, ?currentChild],
                      ),
                      child: Text(
                        effectiveTitle,
                        key: ValueKey(effectiveTitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
                      Text(
                        widget.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.trailing != null) widget.trailing!,
              AnimatedRotation(
                turns: expanded ? 0.5 : 0.0,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: Icon(
                  CuIcons.chevronDown,
                  size: AppIconSize.item,
                  color: expanded ? colors.interactive : colors.itemHint,
                ),
              ),
            ],
          ),
        ),
        CuExpand(
          expanded: expanded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showDivider)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.tight),
                  child: Divider(
                    height: AppBorderWidth.hairline,
                    thickness: AppBorderWidth.hairline,
                    color: colors.border,
                  ),
                ),
              Padding(padding: widget.contentPadding, child: widget.child),
            ],
          ),
        ),
      ],
    );
  }
}
