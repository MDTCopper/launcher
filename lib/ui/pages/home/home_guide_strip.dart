import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 主页新手引导横条（对照 onboarding_guide_design.md）
///
/// - 独立位于 [HomeBoard] 正上方，不占用看板卡片配额；
/// - 根据真实环境状态自然判定完成（如已有版本、已登录账号），单卡可关闭，全部完成或收起后平滑折叠至 0 高度；
/// - 桌面端横排展示 2~3 张轻引导卡（悬停显示关闭 `×`），窄屏单卡轮换，绝不挤压看板与启动区。
class HomeGuideStrip extends StatefulWidget {
  const HomeGuideStrip({
    super.key,
    required this.hasAnyVersion,
    required this.onOpenVersionSelect,
    required this.onOpenAccount,
    required this.onStartEditBoard,
  });

  final bool hasAnyVersion;
  final VoidCallback onOpenVersionSelect;
  final VoidCallback onOpenAccount;
  final VoidCallback onStartEditBoard;

  /// 在帮助页 / 设置页可调用此方法重新唤出主页引导横条
  static void reopenAll() {
    config.setting.customSetting.remove(_dismissedAllKey);
    config.setting.customSetting.remove(_dismissedIdsKey);
    config.save();
  }

  static const _dismissedAllKey = 'home_guide_dismissed_all';
  static const _dismissedIdsKey = 'home_guide_dismissed_ids';

  @override
  State<HomeGuideStrip> createState() => _HomeGuideStripState();
}

@immutable
class _GuideItem {
  const _GuideItem({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _HomeGuideStripState extends State<HomeGuideStrip> {
  int _narrowIndex = 0;

  bool get _dismissedAll =>
      config.setting.customSetting[HomeGuideStrip._dismissedAllKey] == true;

  Set<String> get _dismissedIds {
    final raw = config.setting.customSetting[HomeGuideStrip._dismissedIdsKey];
    if (raw is List) {
      return raw.map((e) => '$e').toSet();
    }
    return <String>{};
  }

  void _dismissOne(String id) {
    final next = Set<String>.of(_dismissedIds)..add(id);
    config.setting.customSetting[HomeGuideStrip._dismissedIdsKey] = next
        .toList();
    config.save();
    setState(() {});
  }

  void _dismissAllGuide() {
    config.setting.customSetting[HomeGuideStrip._dismissedAllKey] = true;
    config.save();
    setState(() {});
  }

  List<_GuideItem> _activeItems() {
    if (_dismissedAll) return const [];
    final dismissed = _dismissedIds;
    final items = <_GuideItem>[
      if (!widget.hasAnyVersion && !dismissed.contains('get_version'))
        _GuideItem(
          id: 'get_version',
          icon: CuIcons.download,
          title: AppLocalizations.of(context).homeGuideInstallTitle,
          subtitle: AppLocalizations.of(context).homeGuideInstallSub,
          onTap: widget.onOpenVersionSelect,
        ),
      if (!AccountManager.instance.isLoggedIn &&
          !dismissed.contains('connect_account'))
        _GuideItem(
          id: 'connect_account',
          icon: CuIcons.cloudSync,
          title: AppLocalizations.of(context).homeGuideCloudTitle,
          subtitle: AppLocalizations.of(context).homeGuideCloudSub,
          onTap: widget.onOpenAccount,
        ),
      if (!dismissed.contains('customize_board'))
        _GuideItem(
          id: 'customize_board',
          icon: CuIcons.dashboardCustomize,
          title: AppLocalizations.of(context).homeGuideBoardTitle,
          subtitle: AppLocalizations.of(context).homeGuideBoardSub,
          onTap: () {
            _dismissOne('customize_board');
            widget.onStartEditBoard();
          },
        ),
    ];
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AccountManager.instance.snapshot,
      builder: (context, _) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        final items = _activeItems();
        final visible = items.isNotEmpty;

        return AnimatedSize(
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topLeft,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: !visible
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 520) {
                      return _buildNarrowStrip(context, items);
                    }
                    return _buildWideStrip(context, items);
                  },
                ),
              ),
      ),
    );
      },
    );
  }

  Widget _buildWideStrip(BuildContext context, List<_GuideItem> items) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            Icon(
              CuIcons.explore,
              size: AppIconSize.inline,
              color: colors.accentText,
            ),
            Text(
              AppLocalizations.of(context).homeGuideTitle,
              style: textTheme.labelMedium?.copyWith(
                color: colors.itemSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            CuPressable(
              borderRadius: AppRadius.controlShape,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.tight,
                vertical: AppSpacing.inline,
              ),
              onTap: _dismissAllGuide,
              child: Text(
                AppLocalizations.of(context).homeGuideCollapseAll,
                style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.group,
          runSpacing: AppSpacing.related,
          children: [
            for (final item in items)
              SizedBox(
                width: 220,
                height: 70,
                child: _GuideCard(
                  item: item,
                  hoverOnlyClose: isDesktop,
                  onDismiss: () => _dismissOne(item.id),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildNarrowStrip(BuildContext context, List<_GuideItem> items) {
    final safeIndex = _narrowIndex.clamp(0, items.length - 1);
    final current = items[safeIndex];
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        Row(
          children: [
            Icon(
              CuIcons.explore,
              size: AppIconSize.inline,
              color: colors.accentText,
            ),
            const SizedBox(width: AppSpacing.tight),
            Text(
              AppLocalizations.of(context).homeGuideTitleProgress(safeIndex + 1, items.length),
              style: textTheme.labelSmall?.copyWith(
                color: colors.itemSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (items.length > 1)
              CuIconButton.compact(
                icon: CuIcons.chevronRight,
                iconSize: 16,
                hint: AppLocalizations.of(context).homeGuideNextHint,
                onTap: () => setState(
                  () => _narrowIndex = (safeIndex + 1) % items.length,
                ),
              ),
            CuIconButton.compact(
              icon: CuIcons.close,
              iconSize: 16,
              hint: AppLocalizations.of(context).homeGuideDismissHint,
              onTap: _dismissAllGuide,
            ),
          ],
        ),
        SizedBox(
          height: 68,
          child: _GuideCard(
            item: current,
            hoverOnlyClose: false,
            onDismiss: () => _dismissOne(current.id),
          ),
        ),
      ],
    );
  }
}

class _GuideCard extends StatefulWidget {
  const _GuideCard({
    required this.item,
    required this.hoverOnlyClose,
    required this.onDismiss,
  });

  final _GuideItem item;
  final bool hoverOnlyClose;
  final VoidCallback onDismiss;

  @override
  State<_GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends State<_GuideCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showClose = !widget.hoverOnlyClose || _hovered;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: CuFrostedPanel(
        style: CuFrostedStyle.subtle,
        borderRadius: AppRadius.panelShape,
        child: CuPressable(
          onTap: widget.item.onTap,
          borderRadius: AppRadius.panelShape,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: AppSpacing.related,
          ),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Container(
                width: AppControlHeight.compact,
                height: AppControlHeight.compact,
                decoration: BoxDecoration(
                  color: colors.indicatorBackground,
                  borderRadius: AppRadius.controlShape,
                ),
                child: Icon(
                  widget.item.icon,
                  size: 16,
                  color: colors.accentText,
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      widget.item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      widget.item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.itemSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedOpacity(
                opacity: showClose ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 140),
                child: IgnorePointer(
                  ignoring: !showClose,
                  child: CuIconButton.compact(
                    icon: CuIcons.close,
                    iconSize: 15,
                    onTap: widget.onDismiss,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
