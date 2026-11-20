import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/shell/navigation_rail.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart' hide NavigationRail;

/// 竖屏底部导航：把 [NavigationRail] 的根入口映射成底部格子
///
/// 与左栏同源，入口不多不少；开发专用页（[RailItem.debugOnly]）留在桌面左栏，
/// 免得几格塞进一排小图标。Release 构建恰好是主页 / 联机 / Mindustry / 社区资源 / 设置
class ShellBottomNav extends StatelessWidget {
  const ShellBottomNav({
    super.key,
    required this.sections,
    required this.itemsAtBottom,
    required this.currentRootRoute,
    required this.onNavigate,
  });

  final List<RailSection> sections;
  final List<RailItem> itemsAtBottom;
  final String currentRootRoute;
  final ValueChanged<String> onNavigate;

  /// 栏高 58：图标 20 + 标签一行 + 上下内衬，正好是拇指热区
  static const double _barHeight = 58;

  List<RailItem> get _bottomItems => [
    for (final section in sections)
      for (final item in section.items)
        if (!item.debugOnly) item,
    for (final item in itemsAtBottom)
      if (!item.debugOnly) item,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // 全面屏底部手势条占的是一条底部安全区，让栏底色继续铺满
    final safe = MediaQuery.viewPaddingOf(context);

    return Container(
      height: _barHeight + safe.bottom,
      padding: EdgeInsets.only(
        left: AppSpacing.related,
        right: AppSpacing.related,
        bottom: safe.bottom,
      ),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        border: Border(
          top: BorderSide(color: colors.border, width: AppBorderWidth.hairline),
        ),
      ),
      child: Row(
        children: [
          for (final item in _bottomItems)
            Expanded(
              child: _buildCell(
                context,
                item: item,
                selected: item.route == currentRootRoute,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCell(
    BuildContext context, {
    required RailItem item,
    required bool selected,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return CuPressable(
      onTap: () {
        item.onTap?.call();
        onNavigate(item.route);
      },
      borderRadius: AppRadius.itemShape,
      backgroundColor: selected
          ? colors.selectedBackground
          : Colors.transparent,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.inline,
        vertical: AppSpacing.tight,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSpacing.inline,
        children: [
          Icon(
            item.icon,
            size: AppIconSize.item,
            color: selected ? colors.accentText : colors.itemSecondary,
          ),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: selected ? colors.accentText : colors.itemSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
