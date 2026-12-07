import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 主页看板卡片类型（后续新卡片直接在这里追加，再于 [HomeBoard] 注册模板构建）
enum HomeBoardCardId {
  recentPlay('recent_play', '最近游玩', Icons.schedule_rounded, HomeBoardCardSpan.single),
  onlineStatus('online_status', '联机状态', Icons.public_outlined, HomeBoardCardSpan.single),
  quickSwitch('quick_switch', '快捷切换', Icons.bolt_rounded, HomeBoardCardSpan.wide),
  instanceDigest('instance_digest', '实例概览', Icons.inventory_2_outlined, HomeBoardCardSpan.single),
  cloudSync('cloud_sync', '云存档', Icons.cloud_done_outlined, HomeBoardCardSpan.wide);

  const HomeBoardCardId(
    this.storageKey,
    this.label,
    this.icon,
    this.defaultSpan,
  );

  final String storageKey;
  final String label;
  final IconData icon;
  final HomeBoardCardSpan defaultSpan;

  /// 默认启用的首批轻量看板组合（保持主页大面积留白）
  static const List<HomeBoardCardId> defaultEnabled = [
    HomeBoardCardId.recentPlay,
    HomeBoardCardId.onlineStatus,
    HomeBoardCardId.cloudSync,
  ];

  static HomeBoardCardId? fromStorageKey(String key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return null;
  }
}

/// 看板卡片占用的栅格跨度：窄卡（1×1）或宽卡（2×1）
enum HomeBoardCardSpan {
  single('single'),
  wide('wide');

  const HomeBoardCardSpan(this.storageKey);
  final String storageKey;

  HomeBoardCardSpan get toggled =>
      this == HomeBoardCardSpan.single ? HomeBoardCardSpan.wide : HomeBoardCardSpan.single;

  static HomeBoardCardSpan? fromStorageKey(Object? key) {
    if (key == 'single') return HomeBoardCardSpan.single;
    if (key == 'wide') return HomeBoardCardSpan.wide;
    return null;
  }
}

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
/// 统一固定列宽与行高，支持窄卡（1×1）与宽卡（2×1）两档形态；
/// 进入 [editing] 模式后可像手机桌面一样直接拖拽调整卡片顺序、切换窄/宽尺寸或增删卡片。
class HomeBoard extends StatelessWidget {
  const HomeBoard({
    super.key,
    required this.enabledCards,
    required this.selectedVersion,
    required this.recentVersions,
    required this.onSelectVersion,
    required this.onOpenVersionSelect,
    this.cardSpans = const {},
    this.cloudCardBuilder,
    this.editing = false,
    this.onReorder,
    this.onToggleSpan,
    this.onRemoveCard,
    this.onShowAddCardMenu,
    this.onExitEdit,
    this.fixedColumns,
  });

  final List<HomeBoardCardId> enabledCards;
  final Mindustry? selectedVersion;
  final List<Mindustry> recentVersions;
  final ValueChanged<Mindustry> onSelectVersion;
  final VoidCallback onOpenVersionSelect;

  /// 各卡片自定义的窄/宽尺寸覆写（未指定时回退到 [HomeBoardCardId.defaultSpan]）
  final Map<HomeBoardCardId, HomeBoardCardSpan> cardSpans;

  /// 云存档卡片真实构建器（按当前窄/宽跨度渲染，正式收编进看板体系）
  final Widget Function(HomeBoardCardSpan span)? cloudCardBuilder;

  /// 编辑主页看板模式（拖拽排序 + 切窄/宽 + 移除 + 添加）
  final bool editing;
  final void Function(int oldIndex, int newIndex)? onReorder;
  final ValueChanged<HomeBoardCardId>? onToggleSpan;
  final ValueChanged<HomeBoardCardId>? onRemoveCard;
  final void Function(BuildContext buttonContext)? onShowAddCardMenu;
  final VoidCallback? onExitEdit;

  /// 固定列数并铺满可用宽度：竖屏紧凑布局用；为空时按可用宽度自动分列
  final int? fixedColumns;

  static const double _cardHeight = 104.0;
  static const double _gap = AppSpacing.group;
  static const double _singleWidth = 184.0;
  static const Duration _layoutAnimDuration = Duration(milliseconds: 280);
  static const Duration _editAnimDuration = Duration(milliseconds: 200);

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

  HomeBoardCardSpan _spanOf(HomeBoardCardId id) =>
      cardSpans[id] ?? id.defaultSpan;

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
    if (enabledCards.isEmpty && !editing) return const SizedBox.shrink();

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final layoutDuration = disableAnimations
        ? Duration.zero
        : _layoutAnimDuration;
    final editDuration = disableAnimations ? Duration.zero : _editAnimDuration;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth <= 0) return const SizedBox.shrink();

        final columns = fixedColumns ?? _columnCountFor(maxWidth);
        final rows = _packRows(enabledCards, columns);
        final unitWidth = fixedColumns == null
            ? _unitWidthFor(maxWidth, columns)
            : _filledWidthFor(maxWidth, columns);

        // 计算每张激活卡片的精确栅格矩形与容器总尺寸，驱动 AnimatedPositioned 平滑重排
        final cells = <({
          HomeBoardCardId cardId,
          double left,
          double top,
          double width,
          HomeBoardCardSpan effectiveSpan,
          int slot,
        })>[];

        var top = 0.0;
        var gridWidth = 0.0;
        for (final row in rows) {
          var left = 0.0;
          for (final cardId in row) {
            final isWide =
                _spanOf(cardId) == HomeBoardCardSpan.wide && columns >= 2;
            final width = _widthFor(cardId, unitWidth, columns);
            cells.add((
              cardId: cardId,
              left: left,
              top: top,
              width: width,
              effectiveSpan: isWide
                  ? HomeBoardCardSpan.wide
                  : HomeBoardCardSpan.single,
              // 使用固定槽位号，避免拖拽排序时改变 slot 触发 StageItem 重绑或重播淡入
              slot: cardId.index + 1,
            ));
            left += width + _gap;
          }
          if (row.isNotEmpty) {
            gridWidth = math.max(gridWidth, left - _gap);
          }
          top += _cardHeight + _gap;
        }
        final gridHeight = rows.isEmpty ? 0.0 : top - _gap;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: editDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: editing
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: _gap),
                      child: AnimatedOpacity(
                        opacity: editing ? 1.0 : 0.0,
                        duration: editDuration,
                        curve: Curves.easeOutCubic,
                        child: _buildEditBar(context),
                      ),
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
            AnimatedSize(
              duration: editDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: enabledCards.isEmpty && editing
                  ? Padding(
                      padding: EdgeInsets.only(bottom: rows.isEmpty ? 0 : _gap),
                      child: _buildEmptyEditPlaceholder(context),
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
            if (cells.isNotEmpty)
              AnimatedContainer(
                duration: layoutDuration,
                curve: Curves.easeOutCubic,
                width: gridWidth,
                height: gridHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final cell in cells)
                      AnimatedPositioned(
                        key: ValueKey('board-cell-${cell.cardId}'),
                        duration: layoutDuration,
                        curve: Curves.easeOutCubic,
                        left: cell.left,
                        top: cell.top,
                        width: cell.width,
                        height: _cardHeight,
                        child: _buildGridCell(
                          context,
                          cardId: cell.cardId,
                          width: cell.width,
                          effectiveSpan: cell.effectiveSpan,
                          slot: cell.slot,
                          editDuration: editDuration,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildEditBar(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasHidden = enabledCards.length < HomeBoardCardId.values.length;

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Wrap(
        spacing: AppSpacing.related,
        runSpacing: AppSpacing.related,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              Icon(
                Icons.drag_indicator_rounded,
                size: AppIconSize.inline,
                color: colors.accentText,
              ),
              Flexible(
                child: Text(
                  '编辑主页看板 · 拖动排序 / 切尺寸',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (hasHidden && onShowAddCardMenu != null)
            Builder(
              builder: (buttonContext) => CuButton(
                label: '添加卡片',
                icon: Icons.add_rounded,
                kind: CuButtonKind.plain,
                size: CuButtonSize.compact,
                onTap: () => onShowAddCardMenu!(buttonContext),
              ),
            ),
          CuButton(
            label: '完成',
            icon: Icons.check_rounded,
            kind: CuButtonKind.solid,
            size: CuButtonSize.compact,
            onTap: onExitEdit,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyEditPlaceholder(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.section),
      child: Text(
        '当前没有启用任何看板卡片，点击上方「添加卡片」加入主页。',
        style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }

  Widget _buildGridCell(
    BuildContext context, {
    required HomeBoardCardId cardId,
    required double width,
    required HomeBoardCardSpan effectiveSpan,
    required int slot,
    required Duration editDuration,
  }) {
    final colors = AppColors.of(context);
    final currentSpan = _spanOf(cardId);
    final card = _buildCard(context, cardId, effectiveSpan);
    final framedTile = _buildEditableCardFrame(
      context,
      cardId: cardId,
      span: currentSpan,
      editDuration: editDuration,
      child: IgnorePointer(ignoring: editing, child: card),
    );

    return StageItem(
      key: ValueKey(cardId),
      slot: slot,
      offset: const Offset(0, 0.08),
      exitOffset: const Offset(0, -0.09),
      scale: 0.965,
      child: DragTarget<HomeBoardCardId>(
        key: ValueKey('board-edit-$cardId'),
        onWillAcceptWithDetails: (details) =>
            editing && details.data != cardId,
        onAcceptWithDetails: (details) {
          final from = enabledCards.indexOf(details.data);
          final to = enabledCards.indexOf(cardId);
          if (from != -1 && to != -1 && from != to) {
            onReorder?.call(from, to);
          }
        },
        builder: (context, candidateData, _) {
          final isTarget = editing && candidateData.isNotEmpty;
          return AnimatedContainer(
            duration: editDuration,
            curve: Curves.easeOutCubic,
            width: width,
            height: _cardHeight,
            decoration: BoxDecoration(
              borderRadius: AppRadius.panelShape,
              border: Border.all(
                color: !editing
                    ? Colors.transparent
                    : isTarget
                    ? colors.interactive
                    : colors.interactive.withValues(alpha: 0.42),
                width: isTarget ? 2 : 1,
              ),
            ),
            child: Draggable<HomeBoardCardId>(
              data: cardId,
              maxSimultaneousDrags: editing ? 1 : 0,
              feedback: Material(
                color: Colors.transparent,
                child: Opacity(
                  opacity: 0.90,
                  child: Transform.scale(
                    scale: 1.03,
                    child: SizedBox(
                      width: width,
                      height: _cardHeight,
                      child: framedTile,
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.30, child: framedTile),
              child: MouseRegion(
                cursor: editing
                    ? SystemMouseCursors.grab
                    : MouseCursor.defer,
                child: framedTile,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEditableCardFrame(
    BuildContext context, {
    required HomeBoardCardId cardId,
    required HomeBoardCardSpan span,
    required Duration editDuration,
    required Widget child,
  }) {
    final colors = AppColors.of(context);
    final isWide = span == HomeBoardCardSpan.wide;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          right: AppSpacing.tight,
          top: AppSpacing.tight,
          child: IgnorePointer(
            ignoring: !editing,
            child: AnimatedOpacity(
              opacity: editing ? 1.0 : 0.0,
              duration: editDuration,
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: editing ? 1.0 : 0.90,
                duration: editDuration,
                curve: Curves.easeOutCubic,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.cardBackground.withValues(alpha: 0.92),
                    borderRadius: AppRadius.controlShape,
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CuIconButton.compact(
                        icon: isWide
                            ? Icons.width_normal_outlined
                            : Icons.width_wide_outlined,
                        iconSize: 16,
                        hint: isWide ? '切换为窄卡 (1×1)' : '切换为宽卡 (2×1)',
                        onTap: () => onToggleSpan?.call(cardId),
                      ),
                      CuIconButton.compact(
                        icon: Icons.close_rounded,
                        iconSize: 16,
                        hint: '移除卡片',
                        onTap: () => onRemoveCard?.call(cardId),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(
    BuildContext context,
    HomeBoardCardId id,
    HomeBoardCardSpan span,
  ) {
    return switch (id) {
      HomeBoardCardId.recentPlay => _buildRecentPlayCard(context),
      HomeBoardCardId.onlineStatus => _buildOnlineStatusCard(context),
      HomeBoardCardId.quickSwitch => _buildQuickSwitchCard(context),
      HomeBoardCardId.instanceDigest => _buildInstanceDigestCard(context),
      HomeBoardCardId.cloudSync =>
        cloudCardBuilder?.call(span) ?? _buildCloudSyncCard(context),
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
