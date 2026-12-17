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
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 主页看板卡片类型（后续新卡片直接在这里追加，再于 [HomeBoard] 注册模板构建）
enum HomeBoardCardId {
  recentPlay('recent_play', '最近游玩', Icons.schedule_rounded, HomeBoardCardSpan.single),
  onlineStatus('online_status', '联机状态', CuIcons.globe, HomeBoardCardSpan.single),
  quickSwitch('quick_switch', '快捷切换', Icons.bolt_rounded, HomeBoardCardSpan.wide),
  instanceDigest('instance_digest', '实例概览', Icons.inventory_2_outlined, HomeBoardCardSpan.single),
  cloudSync('cloud_sync', '云存档', CuIcons.cloudDone, HomeBoardCardSpan.wide);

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
class HomeBoard extends StatefulWidget {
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

  @override
  State<HomeBoard> createState() => _HomeBoardState();
}

class _HomeBoardState extends State<HomeBoard> with TickerProviderStateMixin {
  late final AnimationController _layoutController;
  late final AnimationController _editBarController;
  late final AnimationController _emptyPlaceholderController;
  late final CurvedAnimation _editBarCurve;
  late final CurvedAnimation _emptyPlaceholderCurve;
  bool _suppressLayoutNotify = false;
  double? _lastMaxWidth;
  int? _lastFixedColumns;

  Map<HomeBoardCardId, Rect> _fromRects = const {};
  Map<HomeBoardCardId, Rect> _toRects = const {};
  Size _fromSize = Size.zero;
  Size _toSize = Size.zero;

  bool get _showEmptyPlaceholder =>
      widget.editing && widget.enabledCards.isEmpty;

  @override
  void initState() {
    super.initState();
    _layoutController = AnimationController(
      vsync: this,
      duration: HomeBoard._layoutAnimDuration,
      value: 1.0,
    )..addListener(_onLayoutTick);
    _editBarController = AnimationController(
      vsync: this,
      duration: HomeBoard._editAnimDuration,
      value: widget.editing ? 1.0 : 0.0,
    );
    _editBarCurve = CurvedAnimation(
      parent: _editBarController,
      curve: Curves.easeOutCubic,
    );
    _emptyPlaceholderController = AnimationController(
      vsync: this,
      duration: HomeBoard._editAnimDuration,
      value: _showEmptyPlaceholder ? 1.0 : 0.0,
    );
    _emptyPlaceholderCurve = CurvedAnimation(
      parent: _emptyPlaceholderController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant HomeBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (oldWidget.editing != widget.editing) {
      if (disableAnimations) {
        _editBarController.value = widget.editing ? 1.0 : 0.0;
      } else if (widget.editing) {
        _editBarController.forward();
      } else {
        _editBarController.reverse();
      }
    }
    final hadEmpty = oldWidget.editing && oldWidget.enabledCards.isEmpty;
    if (hadEmpty != _showEmptyPlaceholder) {
      if (disableAnimations) {
        _emptyPlaceholderController.value = _showEmptyPlaceholder ? 1.0 : 0.0;
      } else if (_showEmptyPlaceholder) {
        _emptyPlaceholderController.forward();
      } else {
        _emptyPlaceholderController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _editBarCurve.dispose();
    _emptyPlaceholderCurve.dispose();
    _editBarController.dispose();
    _emptyPlaceholderController.dispose();
    _layoutController
      ..removeListener(_onLayoutTick)
      ..dispose();
    super.dispose();
  }

  void _onLayoutTick() {
    if (_suppressLayoutNotify || !mounted) return;
    setState(() {});
  }

  double get _easedT => Curves.easeOutCubic.transform(_layoutController.value);

  Size _currentSize() => Size.lerp(_fromSize, _toSize, _easedT) ?? _toSize;

  Rect _currentRectFor(HomeBoardCardId id, Rect fallback) {
    final from = _fromRects[id];
    final to = _toRects[id] ?? fallback;
    if (from == null) return to;
    return Rect.lerp(from, to, _easedT) ?? to;
  }

  bool _rectsEqual(
    Map<HomeBoardCardId, Rect> a,
    Map<HomeBoardCardId, Rect> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  /// 按可用宽度决定栅格列数：默认窗口最多 2~3 列，宽屏可到 3 列并保持克制留白
  int _columnCountFor(double maxWidth) {
    if (maxWidth >= HomeBoard._singleWidth * 3 + HomeBoard._gap * 2) return 3;
    if (maxWidth >= HomeBoard._singleWidth * 2 + HomeBoard._gap) return 2;
    return 1;
  }

  double _unitWidthFor(double maxWidth, int columns) {
    final availablePerCol = math.max(
      0.0,
      (maxWidth - HomeBoard._gap * (columns - 1)) / columns,
    );
    return availablePerCol < HomeBoard._singleWidth
        ? availablePerCol
        : HomeBoard._singleWidth;
  }

  /// 固定列数时铺满可用宽度：不再把单卡压到 [_singleWidth]，窄屏也左右撑满
  double _filledWidthFor(double maxWidth, int columns) =>
      math.max(0.0, (maxWidth - HomeBoard._gap * (columns - 1)) / columns);

  HomeBoardCardSpan _spanOf(HomeBoardCardId id) =>
      widget.cardSpans[id] ?? id.defaultSpan;

  double _widthFor(HomeBoardCardId id, double unitWidth, int columns) {
    final span = _spanOf(id) == HomeBoardCardSpan.wide && columns >= 2 ? 2 : 1;
    return math.max(0.0, unitWidth * span + HomeBoard._gap * (span - 1));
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
      return ('${duration.inMinutes}', AppL10n.current.homeBoardUnitMinutes);
    }
    final hours = duration.inMinutes / 60.0;
    return (hours.toStringAsFixed(1), AppL10n.current.homeBoardUnitHours);
  }

  String _formatRelativeTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return AppL10n.current.homeBoardJustNow;
    if (diff.inHours < 1) return AppL10n.current.homeBoardMinutesAgo(diff.inMinutes);
    if (diff.inDays < 1) return AppL10n.current.homeBoardHoursAgo(diff.inHours);
    if (diff.inDays < 7) return AppL10n.current.homeBoardDaysAgo(diff.inDays);
    return '${time.month}/${time.day}';
  }

  Widget _buildCollapsibleSection({
    required AnimationController controller,
    required Animation<double> curve,
    required bool visible,
    required Widget child,
  }) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, builtChild) {
        if (!visible && controller.value == 0.0) {
          return const SizedBox.shrink();
        }
        return SizeTransition(
          alignment: Alignment.topCenter,
          sizeFactor: curve,
          child: FadeTransition(opacity: curve, child: builtChild),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enabledCards.isEmpty && !widget.editing) {
      _lastMaxWidth = null;
      _lastFixedColumns = null;
      return const SizedBox.shrink();
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final editDuration = disableAnimations
        ? Duration.zero
        : HomeBoard._editAnimDuration;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCollapsibleSection(
          controller: _editBarController,
          curve: _editBarCurve,
          visible: widget.editing,
          child: Padding(
            padding: const EdgeInsets.only(bottom: HomeBoard._gap),
            child: _buildEditBar(context),
          ),
        ),
        _buildCollapsibleSection(
          controller: _emptyPlaceholderController,
          curve: _emptyPlaceholderCurve,
          visible: _showEmptyPlaceholder,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: widget.enabledCards.isEmpty ? 0 : HomeBoard._gap,
            ),
            child: _buildEmptyEditPlaceholder(context),
          ),
        ),
        if (widget.enabledCards.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              if (maxWidth <= 0) return const SizedBox.shrink();

              final columns = widget.fixedColumns ?? _columnCountFor(maxWidth);
              final rows = _packRows(widget.enabledCards, columns);
              final unitWidth = widget.fixedColumns == null
                  ? _unitWidthFor(maxWidth, columns)
                  : _filledWidthFor(maxWidth, columns);

              // 计算每张激活卡片的精确目标矩形与容器总尺寸
              final targetRects = <HomeBoardCardId, Rect>{};
              final spanMap = <HomeBoardCardId, HomeBoardCardSpan>{};

              var top = 0.0;
              var gridWidth = 0.0;
              for (final row in rows) {
                var left = 0.0;
                for (final cardId in row) {
                  final isWide =
                      _spanOf(cardId) == HomeBoardCardSpan.wide && columns >= 2;
                  final width = _widthFor(cardId, unitWidth, columns);
                  targetRects[cardId] = Rect.fromLTWH(
                    left,
                    top,
                    width,
                    HomeBoard._cardHeight,
                  );
                  spanMap[cardId] = isWide
                      ? HomeBoardCardSpan.wide
                      : HomeBoardCardSpan.single;
                  left += width + HomeBoard._gap;
                }
                if (row.isNotEmpty) {
                  gridWidth = math.max(gridWidth, left - HomeBoard._gap);
                }
                top += HomeBoard._cardHeight + HomeBoard._gap;
              }
              final gridHeight = rows.isEmpty ? 0.0 : top - HomeBoard._gap;
              final targetSize = Size(gridWidth, gridHeight);

              final isFirstLayout = _lastMaxWidth == null;
              final isResize =
                  !isFirstLayout &&
                  ((maxWidth - _lastMaxWidth!).abs() > 0.5 ||
                      widget.fixedColumns != _lastFixedColumns);

              _suppressLayoutNotify = true;
              try {
                if (isFirstLayout || isResize || disableAnimations) {
                  // 窗口/可用宽度变化或禁用动画时：立即中止任何进行中的重排补间并直达新终态
                  if (_layoutController.isAnimating) {
                    _layoutController.stop();
                  }
                  _layoutController.value = 1.0;
                  _fromRects = targetRects;
                  _toRects = targetRects;
                  _fromSize = targetSize;
                  _toSize = targetSize;
                } else if (!_rectsEqual(_toRects, targetRects) ||
                    _toSize != targetSize) {
                  // 可用宽度未变、仅看板自身调整（拖拽排序 / 切宽窄 / 增删）：从当前实时插值起跑 280ms 动画
                  final snapshot = <HomeBoardCardId, Rect>{};
                  for (final entry in targetRects.entries) {
                    snapshot[entry.key] = _toRects.containsKey(entry.key)
                        ? _currentRectFor(entry.key, entry.value)
                        : entry.value;
                  }
                  _fromRects = snapshot;
                  _toRects = targetRects;
                  _fromSize = _currentSize();
                  _toSize = targetSize;
                  _layoutController.duration = HomeBoard._layoutAnimDuration;
                  _layoutController.forward(from: 0.0);
                }
              } finally {
                _suppressLayoutNotify = false;
              }

              _lastMaxWidth = maxWidth;
              _lastFixedColumns = widget.fixedColumns;

              final gridSize = _currentSize();
              return SizedBox(
                width: gridSize.width,
                height: gridSize.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final entry in targetRects.entries)
                      Builder(
                        builder: (context) {
                          final cardId = entry.key;
                          final rect = _currentRectFor(cardId, entry.value);
                          return Positioned(
                            key: ValueKey('board-cell-$cardId'),
                            left: rect.left,
                            top: rect.top,
                            width: rect.width,
                            height: rect.height,
                            child: _buildGridCell(
                              context,
                              cardId: cardId,
                              width: rect.width,
                              effectiveSpan: spanMap[cardId]!,
                              slot: cardId.index + 1,
                              editDuration: editDuration,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildEditBar(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasHidden =
        widget.enabledCards.length < HomeBoardCardId.values.length;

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
                  AppLocalizations.of(context).homeBoardEditHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (hasHidden && widget.onShowAddCardMenu != null)
            Builder(
              builder: (buttonContext) => CuButton(
                label: AppLocalizations.of(context).homeBoardAddCard,
                icon: CuIcons.add,
                kind: CuButtonKind.plain,
                size: CuButtonSize.compact,
                onTap: () => widget.onShowAddCardMenu!(buttonContext),
              ),
            ),
          CuButton(
            label: AppLocalizations.of(context).commonDone,
            icon: CuIcons.check,
            kind: CuButtonKind.solid,
            size: CuButtonSize.compact,
            onTap: widget.onExitEdit,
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
        AppLocalizations.of(context).homeBoardEmptyMessage,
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
      child: IgnorePointer(ignoring: widget.editing, child: card),
    );

    return StageItem(
      slot: slot,
      offset: const Offset(0, 0.08),
      exitOffset: const Offset(0, -0.09),
      scale: 0.965,
      child: DragTarget<HomeBoardCardId>(
        onWillAcceptWithDetails: (details) =>
            widget.editing && details.data != cardId,
        onAcceptWithDetails: (details) {
          final from = widget.enabledCards.indexOf(details.data);
          final to = widget.enabledCards.indexOf(cardId);
          if (from != -1 && to != -1 && from != to) {
            widget.onReorder?.call(from, to);
          }
        },
        builder: (context, candidateData, _) {
          final isTarget = widget.editing && candidateData.isNotEmpty;
          return AnimatedContainer(
            duration: editDuration,
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: AppRadius.panelShape,
              border: Border.all(
                color: !widget.editing
                    ? Colors.transparent
                    : isTarget
                    ? colors.interactive
                    : colors.interactive.withValues(alpha: 0.42),
                width: isTarget ? 2 : 1,
              ),
            ),
            child: Draggable<HomeBoardCardId>(
              data: cardId,
              maxSimultaneousDrags: widget.editing ? 1 : 0,
              feedback: Material(
                color: Colors.transparent,
                child: Opacity(
                  opacity: 0.90,
                  child: Transform.scale(
                    scale: 1.03,
                    child: SizedBox(
                      width: width,
                      height: HomeBoard._cardHeight,
                      child: framedTile,
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.30, child: framedTile),
              child: MouseRegion(
                cursor: widget.editing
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
            ignoring: !widget.editing,
            child: AnimatedOpacity(
              opacity: widget.editing ? 1.0 : 0.0,
              duration: editDuration,
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: widget.editing ? 1.0 : 0.90,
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
                        hint: isWide ? AppLocalizations.of(context).homeBoardSwitchNarrowHint : AppLocalizations.of(context).homeBoardSwitchWideHint,
                        onTap: () => widget.onToggleSpan?.call(cardId),
                      ),
                      CuIconButton.compact(
                        icon: CuIcons.close,
                        iconSize: 16,
                        hint: AppLocalizations.of(context).homeBoardRemoveCardHint,
                        onTap: () => widget.onRemoveCard?.call(cardId),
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
        widget.cloudCardBuilder?.call(span) ?? _buildCloudSyncCard(context),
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
        ? AppLocalizations.of(context).homeBoardNoPlayRecord
        : '${_formatRelativeTime(latest.lastLaunchTime!)} · ${latest.tag}';

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.recentPlay.icon,
      title: AppLocalizations.of(context).homeBoardRecentPlay,
      trailing: Text(
        AppLocalizations.of(context).homeBoardTotalLabel,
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
      title: AppLocalizations.of(context).homeBoardOnlineStatus,
      leadingDotColor: colors.itemHint,
      trailing: _buildTemplateChip(context, AppLocalizations.of(context).homeBoardPreviewChip),
      body: Text(
        AppLocalizations.of(context).homeBoardOnlinePending,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
      ),
      footer: AppLocalizations.of(context).homeBoardOnlineFooter,
    );
  }

  Widget _buildQuickSwitchCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final current = widget.selectedVersion;
    final candidates = <Mindustry>[
      ?current,
      ...widget.recentVersions.take(current == null ? 2 : 1),
    ];

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.quickSwitch.icon,
      title: AppLocalizations.of(context).homeBoardQuickSwitch,
      trailing: Text(
        AppLocalizations.of(context).homeBoardVersionCount(candidates.length),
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
      onTap: widget.onOpenVersionSelect,
      borderRadius: AppRadius.itemShape,
      backgroundColor: colors.lowBackgroundOnCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Row(
        children: [
          Icon(
            CuIcons.add,
            size: AppIconSize.inline,
            color: colors.accentText,
          ),
          const SizedBox(width: AppSpacing.related),
          Expanded(
            child: Text(
              AppLocalizations.of(context).homeBoardSelectOrDownload,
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
        ? AppLocalizations.of(context).commonCurrent
        : version.lastLaunchTime == null
        ? version.release
        : _formatRelativeTime(version.lastLaunchTime!);

    return CuPressable(
      onTap: active ? null : () => widget.onSelectVersion(version),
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
    final version = widget.selectedVersion;
    final modeLabel = version == null
        ? AppLocalizations.of(context).homeBoardNoVersionSelected
        : version.steam
        ? AppLocalizations.of(context).homeBoardSteamInstance
        : version.isolation
        ? AppLocalizations.of(context).homeBoardIsolatedDir
        : AppLocalizations.of(context).homeBoardSharedDir;

    return HomeBoardCardTemplate(
      icon: HomeBoardCardId.instanceDigest.icon,
      title: AppLocalizations.of(context).homeBoardInstanceDigest,
      trailing: _buildTemplateChip(context, AppLocalizations.of(context).homeBoardPreviewChip),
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
      title: AppLocalizations.of(context).homeBoardCloudSync,
      trailing: _buildTemplateChip(context, AppLocalizations.of(context).homeBoardPreviewChip),
      body: Text(
        AppLocalizations.of(context).homeBoardCloudPending,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.titleMedium?.copyWith(color: colors.itemPrimary),
      ),
      footer: AppLocalizations.of(context).homeBoardCloudFooter,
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
