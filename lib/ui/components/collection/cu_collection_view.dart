import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 集合内容展示视图：卡片网格 / 单卡列表
///
/// 供版本选择、模组管理、模组浏览器等需要多视图切换的列表页共用
enum CuCollectionViewMode { cards, list }

/// 统一工具栏搜索框：基于 [CuTextField]，与版本选择页搜索框同高同观感
///
/// 输入为空时尾部显示放大镜图标，有内容时自动切换为可点击清除按钮；
/// 高度默认 `40.0`（与 [CuSegment] / [CuViewModeSwitch] 自然高一致），与工具栏同排齐平
class CuSearchField extends StatelessWidget {
  const CuSearchField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText,
    this.height = 40.0,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hintText;
  final double height;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  void _handleClear() {
    controller.clear();
    onChanged?.call('');
    onClear?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return CuTextField(
          controller: controller,
          focusNode: focusNode,
          height: height,
          hint: hintText ?? (context.maybeL10n ?? AppL10n.current).commonSearchEllipsis,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          suffix: Icon(
            hasText ? CuIcons.close : CuIcons.search,
            size: AppIconSize.inline,
            color: hasText ? colors.itemSecondary : colors.itemHint,
          ),
          onSuffixTap: hasText ? _handleClear : null,
        );
      },
    );
  }
}

/// 视图切换分段：卡片 / 列表，默认高度 `40.0`（与 [CuSegment] 自然高及 [CuSearchField] 齐平）
class CuViewModeSwitch extends StatelessWidget {
  const CuViewModeSwitch({
    super.key,
    required this.mode,
    required this.onChanged,
    this.width = 176,
    this.height = 40.0,
    this.cardsLabel,
    this.listLabel,
  });

  final CuCollectionViewMode mode;
  final ValueChanged<CuCollectionViewMode> onChanged;
  final double width;
  final double height;
  final String? cardsLabel;
  final String? listLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CuSegment(
        options: [
          cardsLabel ?? (context.maybeL10n ?? AppL10n.current).viewModeCards,
          listLabel ?? (context.maybeL10n ?? AppL10n.current).viewModeList,
        ],
        icons: const [Icons.grid_view_rounded, Icons.view_agenda_outlined],
        value: mode == CuCollectionViewMode.cards ? 0 : 1,
        onChanged: (index) => onChanged(
          index == 0 ? CuCollectionViewMode.cards : CuCollectionViewMode.list,
        ),
      ),
    );
  }
}

/// 通用多视图集合容器：在「响应式卡片网格」与「单卡细分隔列表」之间切换
///
/// 适用场景：已安装模组、版本列表、模组浏览器等；
/// - 卡片模式按可用宽度与 [cardMinWidth] 自动分列，末行补齐占位，保持等宽网格，
///   按对角波（row + col）通过 [StageItem] 景深浮现与对称退场
/// - 列表模式默认用独立背景卡片层 + 圆角裁剪承托整列，行间绘制 1px 细分隔线，
///   背景卡与各行通过 [StageItem] 逐槽浮现
/// - 切换视图（或 [stageKey] 变化）由 [SectionStage] 驱动，自动继承上层路由与分项舞台
class CuCollectionView<T> extends StatelessWidget {
  const CuCollectionView({
    super.key,
    required this.items,
    required this.mode,
    required this.cardBuilder,
    required this.rowBuilder,
    this.header,
    this.empty,
    this.loading = false,
    this.skeletonBuilder,
    this.cardMinWidth = 290,
    this.maxColumns = 3,
    this.cardSpacing = AppSpacing.related,
    this.listWrappedInCard = true,
    this.showListDividers = true,
    this.lazy = true,
    this.listItemExtent,
    this.estimatedListItemExtent = 64.0,
    this.cardRowExtent,
    this.estimatedCardRowExtent = 140.0,
    this.cacheExtent = 300.0,
    this.stageKey,
    this.stageDirection = StageDirection.vertical,
    this.stageDuration = const Duration(milliseconds: 460),
    this.stageExitDuration = const Duration(milliseconds: 260),
    this.parentSlotOffset = 0,
  });

  final List<T> items;
  final CuCollectionViewMode mode;
  final Widget Function(BuildContext context, T item, int index) cardBuilder;
  final Widget Function(BuildContext context, T item, int index) rowBuilder;

  /// 可选顶栏：列表模式下嵌在单卡顶部（带底部分隔线），卡片模式下排在网格上方
  final Widget? header;

  /// 无数据 / 无匹配时的空态组件
  final Widget? empty;

  /// 加载中标记；配合 [skeletonBuilder] 使用
  final bool loading;

  /// 加载态骨架构建器（给出当前视图与列数）
  final Widget Function(
    BuildContext context,
    CuCollectionViewMode mode,
    int columns,
  )?
  skeletonBuilder;

  /// 卡片模式下单列最小宽度，用于动态算列数
  final double cardMinWidth;

  /// 卡片模式最大列数
  final int maxColumns;

  /// 卡片之间的横纵间距
  final double cardSpacing;

  /// 列表模式是否用统一圆角卡片容器包裹
  final bool listWrappedInCard;

  /// 列表模式行间是否绘制细分隔线
  final bool showListDividers;

  /// 是否启用视口懒加载；量少且不规则的列表可设为 false 走全量渲染
  final bool lazy;

  /// 列表模式固定行高；不传时按 [estimatedListItemExtent] 实测缓存
  final double? listItemExtent;

  /// 列表模式不定高时的预估行高
  final double estimatedListItemExtent;

  /// 卡片模式固定行高；不传时按 [estimatedCardRowExtent] 实测缓存
  final double? cardRowExtent;

  /// 卡片模式不定高时的预估行高
  final double estimatedCardRowExtent;

  /// 懒加载视口上下缓冲像素
  final double cacheExtent;

  /// 视图切换动画 Key；不传时默认按 [mode] + 加载/空态生成
  final Key? stageKey;

  /// 内层视图舞台的空间方向指挥
  final StageDirection stageDirection;

  /// 视图切换入场总时长
  final Duration stageDuration;

  /// 视图切换退场总时长
  final Duration stageExitDuration;

  /// 向上传递到父舞台的槽位偏移
  final int parentSlotOffset;

  /// 按可用宽度计算卡片列数（供外部骨架或估算逻辑复用同一套断点）
  static int gridColumns(
    double availableWidth, {
    double cardMinWidth = 290,
    int maxColumns = 3,
    double spacing = AppSpacing.related,
  }) {
    if (availableWidth <= 0 || maxColumns <= 1) return 1;
    final raw = ((availableWidth + spacing) / (cardMinWidth + spacing)).floor();
    return raw.clamp(1, maxColumns);
  }

  /// 多视图入场槽位换算：列表按行序递增，卡片网格按左上→右下对角波（row + col）降维
  static int waveSlot(int index, {required int columns, int baseSlot = 0}) {
    if (columns <= 1) return baseSlot + index;
    final row = index ~/ columns;
    final col = index % columns;
    return baseSlot + row + col;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = gridColumns(
          constraints.maxWidth,
          cardMinWidth: cardMinWidth,
          maxColumns: maxColumns,
          spacing: cardSpacing,
        );
        final effectiveStageId =
            stageKey ?? 'cu-collection-${mode.name}-$loading-${items.isEmpty}';

        return SectionStage(
          stageId: effectiveStageId,
          duration: stageDuration,
          exitDuration: stageExitDuration,
          intervals: StageTimeline.section,
          direction: stageDirection,
          parentSlotOffset: parentSlotOffset,
          animateHeight: false,
          child: _buildStage(context, columns: columns),
        );
      },
    );
  }

  Widget _buildStage(BuildContext context, {required int columns}) {
    if (loading && skeletonBuilder != null) {
      final skeleton = skeletonBuilder!(context, mode, columns);
      final body = mode == CuCollectionViewMode.list && listWrappedInCard
          ? _buildStaticListCardShell(context, body: skeleton)
          : (header != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.related,
                    children: [header!, skeleton],
                  )
                : skeleton);
      return StageItem(
        slot: 0,
        transitionBuilder: StageTransitions.depthSlide(
          enterBegin: 0.98,
          exitEnd: 0.985,
        ),
        child: body,
      );
    }

    if (items.isEmpty) {
      final emptyWidget = empty ?? const SizedBox.shrink();
      return StageItem(
        slot: 0,
        transitionBuilder: StageTransitions.depthSlide(
          enterBegin: 0.98,
          exitEnd: 0.985,
        ),
        child: _buildStaticListCardShell(context, body: emptyWidget),
      );
    }

    if (mode == CuCollectionViewMode.cards) {
      return _buildCardGrid(context, columns: columns);
    }
    return _buildListView(context);
  }

  Widget _buildCardGrid(BuildContext context, {required int columns}) {
    final snapshot = List<T>.unmodifiable(items);
    final rowCount = (snapshot.length + columns - 1) ~/ columns;
    final baseSlot = header != null ? 1 : 0;

    Widget buildGridRow(BuildContext rowContext, int rowIndex) {
      final start = rowIndex * columns;
      final end = (start + columns).clamp(0, snapshot.length);
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: cardSpacing,
        children: [
          for (var itemIndex = start; itemIndex < end; itemIndex++)
            Expanded(
              child: StageItem(
                slot: waveSlot(itemIndex, columns: columns, baseSlot: baseSlot),
                transitionBuilder: StageTransitions.depthSlide(),
                child: cardBuilder(rowContext, snapshot[itemIndex], itemIndex),
              ),
            ),
          for (var pad = end - start; pad < columns; pad++)
            const Expanded(child: SizedBox.shrink()),
        ],
      );
      if (cardRowExtent != null) {
        return SizedBox(height: cardRowExtent, child: row);
      }
      return IntrinsicHeight(child: row);
    }

    final Widget grid = lazy
        ? CuLazyColumn(
            itemCount: rowCount,
            itemExtent: cardRowExtent,
            estimatedItemExtent: estimatedCardRowExtent,
            spacing: cardSpacing,
            cacheExtent: cacheExtent,
            cacheKey: Object.hash(stageKey, columns, snapshot.length),
            itemBuilder: buildGridRow,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: cardSpacing,
            children: [
              for (var rowIndex = 0; rowIndex < rowCount; rowIndex++)
                buildGridRow(context, rowIndex),
            ],
          );

    if (header == null) return grid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.fadeSlide(),
          child: header!,
        ),
        grid,
      ],
    );
  }

  Widget _buildListView(BuildContext context) {
    final colors = AppColors.of(context);
    final snapshot = List<T>.unmodifiable(items);
    final baseSlot = (listWrappedInCard || header != null) ? 1 : 0;

    Widget buildListItem(BuildContext rowContext, int index) {
      return StageItem(
        slot: waveSlot(index, columns: 1, baseSlot: baseSlot),
        transitionBuilder: StageTransitions.fadeSlide(
          enterBegin: 0.98,
          exitEnd: 0.985,
        ),
        child: rowBuilder(rowContext, snapshot[index], index),
      );
    }

    Widget buildDivider(BuildContext _, int index) => StageItem(
      slot: waveSlot(index, columns: 1, baseSlot: baseSlot),
      transitionBuilder: StageTransitions.fadeSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: Divider(
        height: AppBorderWidth.hairline,
        thickness: AppBorderWidth.hairline,
        color: colors.border,
      ),
    );

    final Widget rawRows = lazy
        ? CuLazyColumn(
            itemCount: snapshot.length,
            itemExtent: listItemExtent,
            estimatedItemExtent: estimatedListItemExtent,
            spacing: showListDividers ? AppBorderWidth.hairline : 0.0,
            cacheExtent: cacheExtent,
            cacheKey: Object.hash(stageKey, snapshot.length),
            dividerBuilder: showListDividers ? buildDivider : null,
            itemBuilder: buildListItem,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < snapshot.length; index++) ...[
                buildListItem(context, index),
                if (showListDividers && index < snapshot.length - 1)
                  buildDivider(context, index),
              ],
            ],
          );
    final Widget rows = showListDividers
        ? CuListTileStyle(borderRadius: BorderRadius.zero, child: rawRows)
        : rawRows;

    if (!listWrappedInCard) {
      if (header == null) return rows;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.fadeSlide(
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: header!,
          ),
          rows,
        ],
      );
    }

    // 列表背景卡面与内部行分离铺在 Stack 中：卡面挂 slot 0 独立景深浮现，
    // 顶栏与各行顺延错峰，不产生嵌套双倍压暗或双倍位移
    return Stack(
      children: [
        Positioned.fill(
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.decoratedDepthSlide(
              decoration: _cardShellDecoration(colors),
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        ClipRRect(
          borderRadius: AppRadius.panelShape,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (header != null)
                StageItem(
                  slot: 0,
                  transitionBuilder: StageTransitions.fadeSlide(
                    enterBegin: 0.98,
                    exitEnd: 0.985,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header!,
                      Divider(
                        height: AppBorderWidth.hairline,
                        thickness: AppBorderWidth.hairline,
                        color: colors.border,
                      ),
                    ],
                  ),
                ),
              rows,
            ],
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardShellDecoration(AppColors colors) {
    return BoxDecoration(
      color: colors.cardBackground,
      borderRadius: AppRadius.panelShape,
      border: Border.all(
        color: colors.border,
        width: AppBorderWidth.hairline,
      ),
      boxShadow: [
        BoxShadow(
          color: colors.shadow,
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// 静态单卡外壳（骨架态 / 空态由外层单个 [StageItem] 整体驱动，避免内外嵌套）
  Widget _buildStaticListCardShell(
    BuildContext context, {
    required Widget body,
  }) {
    final colors = AppColors.of(context);
    return Container(
      decoration: _cardShellDecoration(colors),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            header!,
            Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
          ],
          body,
        ],
      ),
    );
  }
}
