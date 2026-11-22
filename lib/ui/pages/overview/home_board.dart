import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 主页看板卡片类型（后续新卡片直接在这里追加，再于 [HomeBoard] 注册模板构建）
enum HomeBoardCardId {
  recentPlay('recent_play', '最近游玩', Icons.schedule_rounded),
  onlineStatus('online_status', '联机状态', Icons.public_outlined),
  quickSwitch('quick_switch', '快捷切换', Icons.bolt_rounded),
  instanceDigest('instance_digest', '实例概览', Icons.inventory_2_outlined),
  cloudSync('cloud_sync', '云存档', Icons.cloud_done_outlined);

  const HomeBoardCardId(this.storageKey, this.label, this.icon);

  final String storageKey;
  final String label;
  final IconData icon;

  /// 默认启用的首批轻量看板组合（保持主页大面积留白）
  static const List<HomeBoardCardId> defaultEnabled = [
    HomeBoardCardId.recentPlay,
    HomeBoardCardId.onlineStatus,
  ];

  static HomeBoardCardId? fromStorageKey(String key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return null;
  }
}

/// 看板卡片占用的栅格跨度
enum HomeBoardCardSpan { single, wide }

/// 看板单卡的统一模板外壳：定高对齐 + 一致的标题栏与底部元信息结构
class HomeBoardCardTemplate extends StatelessWidget {
  const HomeBoardCardTemplate({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.trailing,
    this.footer,
    this.leadingDotColor,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final Widget body;
  final Widget? trailing;
  final String? footer;
  final Color? leadingDotColor;
  final VoidCallback? onTap;

  static const double _statusDotSize = AppSpacing.related;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (leadingDotColor != null) ...[
                Container(
                  width: _statusDotSize,
                  height: _statusDotSize,
                  decoration: BoxDecoration(
                    color: leadingDotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.related),
              ] else ...[
                Icon(icon, size: AppIconSize.inline, color: colors.accentText),
                const SizedBox(width: AppSpacing.tight),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.related),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: body),
          ),
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.tight),
            Text(
              footer!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ],
      ),
    );

    final interactiveChild = onTap == null
        ? content
        : CuPressable(
            onTap: onTap,
            borderRadius: AppRadius.panelShape,
            child: content,
          );

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      child: interactiveChild,
    );
  }
}

/// 主页模数栅格看板区
///
/// 统一列宽与行高，让卡片横竖严丝合缝对齐；空列或未启用任何卡片时不占空间
class HomeBoard extends StatelessWidget {
  const HomeBoard({
    super.key,
    required this.enabledCards,
    required this.selectedVersion,
    required this.recentVersions,
    required this.onSelectVersion,
    required this.onOpenVersionSelect,
    this.fixedColumns,
  });

  final List<HomeBoardCardId> enabledCards;
  final Mindustry? selectedVersion;
  final List<Mindustry> recentVersions;
  final ValueChanged<Mindustry> onSelectVersion;
  final VoidCallback onOpenVersionSelect;

  /// 固定列数并铺满可用宽度：竖屏紧凑布局用；为空时按可用宽度自动分列
  final int? fixedColumns;

  static const double _cardHeight = 104.0;
  static const double _gap = AppSpacing.group;
  static const double _singleWidth = 180.0;

  /// 按可用宽度决定栅格列数：默认窗口最多 2~3 列，宽屏可到 3 列并保持克制留白
  int _columnCountFor(double maxWidth) {
    if (maxWidth >= _singleWidth * 3 + _gap * 2) return 3;
    if (maxWidth >= _singleWidth * 2 + _gap) return 2;
    return 1;
  }

  double _unitWidthFor(double maxWidth, int columns) {
    final availablePerCol = math.max(
      0.0,
      (maxWidth - _gap * (columns - 1)) / columns,
    );
    return availablePerCol < _singleWidth ? availablePerCol : _singleWidth;
  }

  /// 固定列数时铺满可用宽度：不再把单卡压到 [_singleWidth]，窄屏也左右撑满
  double _filledWidthFor(double maxWidth, int columns) =>
      math.max(0.0, (maxWidth - _gap * (columns - 1)) / columns);

  HomeBoardCardSpan _spanOf(HomeBoardCardId id) => switch (id) {
    HomeBoardCardId.quickSwitch => HomeBoardCardSpan.wide,
    _ => HomeBoardCardSpan.single,
  };

  double _widthFor(HomeBoardCardId id, double unitWidth, int columns) {
    final span = _spanOf(id) == HomeBoardCardSpan.wide && columns >= 2 ? 2 : 1;
    return math.max(0.0, unitWidth * span + _gap * (span - 1));
  }

  /// 按列宽顺序装箱，保证宽卡独占 2 格不破坏竖向列线
  List<List<HomeBoardCardId>> _packRows(
    List<HomeBoardCardId> items,
    int columns,
  ) {
    final rows = <List<HomeBoardCardId>>[];
    var currentRow = <HomeBoardCardId>[];
    var used = 0;

    for (final item in items) {
      final span = _spanOf(item) == HomeBoardCardSpan.wide && columns >= 2
          ? 2
          : 1;
      if (used + span > columns && currentRow.isNotEmpty) {
        rows.add(currentRow);
        currentRow = <HomeBoardCardId>[];
        used = 0;
      }
      currentRow.add(item);
      used += span;
    }
    if (currentRow.isNotEmpty) rows.add(currentRow);
    return rows;
  }

  Mindustry? _latestPlayedVersion(List<Mindustry> versions) {
    Mindustry? latest;
    for (final version in versions) {
      final time = version.lastLaunchTime;
      if (time == null) continue;
      if (latest == null || time.isAfter(latest.lastLaunchTime!)) {
        latest = version;
      }
    }
    return latest;
  }

  (String, String) _formatPlayDuration(Duration duration) {
    if (duration.inMinutes < 60) {
      return ('${duration.inMinutes}', '分钟');
    }
    final hours = duration.inMinutes / 60.0;
    return (hours.toStringAsFixed(1), '小时');
  }

  String _formatRelativeTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${time.month}/${time.day}';
  }

  @override
  Widget build(BuildContext context) {
    if (enabledCards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth <= 0) return const SizedBox.shrink();

        final columns = fixedColumns ?? _columnCountFor(maxWidth);
        final rows = _packRows(enabledCards, columns);
        final unitWidth = fixedColumns == null
            ? _unitWidthFor(maxWidth, columns)
            : _filledWidthFor(maxWidth, columns);

        final slotIndexMap = <HomeBoardCardId, int>{
          for (var i = 0; i < enabledCards.length; i++) enabledCards[i]: i + 1,
        };

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: _gap,
          children: [
            for (final row in rows)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: _gap,
                children: [
                  for (final cardId in row)
                    SizedBox(
                      width: _widthFor(cardId, unitWidth, columns),
                      height: _cardHeight,
                      child: AppearItem(
                        key: ValueKey(cardId),
                        slot: slotIndexMap[cardId] ?? 1,
                        onceKey: 'home-board-${cardId.storageKey}',
                        offset: const Offset(0, 0.08),
                        exitOffset: const Offset(0, -0.09),
                        scale: 0.965,
                        child: _buildCard(context, cardId),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, HomeBoardCardId id) {
    return switch (id) {
      HomeBoardCardId.recentPlay => _buildRecentPlayCard(context),
      HomeBoardCardId.onlineStatus => _buildOnlineStatusCard(context),
      HomeBoardCardId.quickSwitch => _buildQuickSwitchCard(context),
      HomeBoardCardId.instanceDigest => _buildInstanceDigestCard(context),
      HomeBoardCardId.cloudSync => _buildCloudSyncCard(context),
    };
  }

  Widget _buildRecentPlayCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final versions = config.versionOptions.versionFolds
        .expand((fold) => fold.versions)
        .toList();
    final totalDuration = versions.fold<Duration>(
      Duration.zero,
      (sum, item) => sum + (item.playTime ?? Duration.zero),
    );
    final latest = _latestPlayedVersion(versions);
    final (valueText, unitText) = _formatPlayDuration(totalDuration);
    final footerText = latest == null
        ? '启动一次游戏后开始统计'
        : '${_formatRelativeTime(latest.lastLaunchTime!)} · ${latest.tag}';

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.recentPlay.icon,
      title: '最近游玩',
      trailing: Text(
        '累计',
        style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              valueText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.headlineLarge?.copyWith(
                color: colors.itemPrimary,
                height: 1.0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.tight),
          Text(
            unitText,
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ],
      ),
      footer: footerText,
    );
  }

  Widget _buildOnlineStatusCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.onlineStatus.icon,
      title: '联机状态',
      leadingDotColor: colors.itemHint,
      trailing: _buildTemplateChip(context, '模板'),
      body: Text(
        '待接入联机状态',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
      ),
      footer: '后续展示好友在线与联机房间',
    );
  }

  Widget _buildQuickSwitchCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final current = selectedVersion;
    final candidates = <Mindustry>[
      ?current,
      ...recentVersions.take(current == null ? 2 : 1),
    ];

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.quickSwitch.icon,
      title: '快捷切换',
      trailing: Text(
        '${candidates.length} 个版本',
        style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
      ),
      body: candidates.isEmpty
          ? _buildEmptyQuickSwitchRow(context)
          : Row(
              spacing: AppSpacing.related,
              children: [
                for (final version in candidates)
                  Expanded(
                    child: _buildQuickVersionItem(
                      context,
                      version: version,
                      active: version.id == current?.id,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildEmptyQuickSwitchRow(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return CuPressable(
      onTap: onOpenVersionSelect,
      borderRadius: AppRadius.itemShape,
      backgroundColor: colors.lowBackgroundOnCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Row(
        children: [
          Icon(
            Icons.add_rounded,
            size: AppIconSize.inline,
            color: colors.accentText,
          ),
          const SizedBox(width: AppSpacing.related),
          Expanded(
            child: Text(
              '选择或下载一个游戏版本',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickVersionItem(
    BuildContext context, {
    required Mindustry version,
    required bool active,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final meta = active
        ? '当前'
        : version.lastLaunchTime == null
        ? version.release
        : _formatRelativeTime(version.lastLaunchTime!);

    return CuPressable(
      onTap: active ? null : () => onSelectVersion(version),
      borderRadius: AppRadius.itemShape,
      backgroundColor: active
          ? colors.indicatorBackground
          : colors.lowBackgroundOnCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.inline,
        children: [
          Text(
            version.tag,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (active ? textTheme.titleSmall : textTheme.bodySmall)
                ?.copyWith(
                  color: active ? colors.onAccentTint : colors.itemPrimary,
                ),
          ),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: active ? colors.onAccentTint : colors.itemHint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstanceDigestCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final version = selectedVersion;
    final modeLabel = version == null
        ? '未选择版本'
        : version.steam
        ? 'Steam 实例'
        : version.isolation
        ? '独立隔离目录'
        : '共享默认目录';

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.instanceDigest.icon,
      title: '实例概览',
      trailing: _buildTemplateChip(context, '模板'),
      body: Text(
        version == null ? '--' : version.release,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.headlineMedium?.copyWith(color: colors.itemPrimary),
      ),
      footer: modeLabel,
    );
  }

  Widget _buildCloudSyncCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.cloudSync.icon,
      title: '云存档',
      trailing: _buildTemplateChip(context, '模板'),
      body: Text(
        '待接入云同步',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
      ),
      footer: '后续展示最近同步与备份状态',
    );
  }

  Widget _buildTemplateChip(BuildContext context, String label) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.tight,
        vertical: AppSpacing.inline,
      ),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.controlShape,
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
      ),
    );
  }
}
