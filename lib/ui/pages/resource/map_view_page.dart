import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_api.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_meta.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/map_download_task.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// mindustry.top 社区地图站
///
/// 列表按 offset 翻页（站点每页 15 条，越界返回 400 由 api 层折算成空列表）；
/// 搜索走服务端 `search` 参数；玩法 / 版本没有筛选参数，只能筛已加载条目——
/// 版本选项也取自已加载条目（站点按最新发布排序，翻到后面才见老版本）
class MapViewPage extends StatefulWidget {
  const MapViewPage({super.key});

  /// 测试注入：拦截地图详情拉取，避免用例里发真实网络请求
  @visibleForTesting
  static Future<MindustryTopMapDetail> Function(int mapId)?
      debugDetailLoader;

  /// 测试注入：预填地图缓存与缩略图占位，避免用例里发真实网络请求
  @visibleForTesting
  static void debugSeedMapsForTesting(
    List<MindustryTopMapMeta> maps, {
    bool hasMore = false,
  }) {
    _MapListCache.maps
      ..clear()
      ..addAll(maps);
    _MapListCache.hasMore = hasMore;
    for (final map in maps) {
      _MapPreviewImageState._futureCache[map.previewUrl] =
          Future<Uint8List?>.value();
    }
  }

  @override
  State<MapViewPage> createState() => _MapViewPageState();
}

/// 玩法模式的中文名（页签与瓦片共用）
String _modeLabel(MindustryTopMapMode mode) => switch (mode) {
  MindustryTopMapMode.survive => AppL10n.current.mapModeSurvival,
  MindustryTopMapMode.pvp => 'PVP',
  MindustryTopMapMode.sandbox => AppL10n.current.mapModeSandbox,
  MindustryTopMapMode.attack => AppL10n.current.mapModeAttack,
  MindustryTopMapMode.unknown => AppL10n.current.mapModeUnknown,
};

/// 已加载地图列表的进程内缓存：资源页切 tab / 离开再回来时复用，不从头拉
///
/// 只缓存**未搜索**的默认列表——搜索结果是一次性的，不落缓存；
/// 点「刷新」会清空重拉并覆盖这里
class _MapListCache {
  static final List<MindustryTopMapMeta> maps = [];
  static bool hasMore = true;
}

class _MapViewPageState extends State<MapViewPage> {
  /// 视图模式（卡片 / 列表）持久化键
  static const String _viewModePageKey = 'resource_maps';

  /// 页签顺序：全部 + 四种玩法（未知玩法不占页签，仍可在列表里看到）
  static const List<MindustryTopMapMode> _tabModes = [
    MindustryTopMapMode.survive,
    MindustryTopMapMode.pvp,
    MindustryTopMapMode.sandbox,
    MindustryTopMapMode.attack,
  ];

  /// 已加载的地图（跨页累积，翻页在此基础上继续取）
  final List<MindustryTopMapMeta> _maps = [];

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  /// 选中的玩法模式（null = 不限）
  MindustryTopMapMode? _modeFilter;

  /// 选中的游戏版本（null = 不限）；选项取自已加载条目
  String? _versionFilter;

  CuCollectionViewMode _viewMode = CuCollectionViewMode.list;

  StageDirection _stageDirection = StageDirection.none;

  bool _loading = false;

  /// 还能继续翻页：上一页拿满了 [MindustryTopMapApi.pageSize] 条
  bool _hasMore = true;

  /// 网络类失败；与「没有更多」分开，好给重试入口
  String? _error;

  /// 请求序号：搜索 / 刷新之后，旧请求回来不许覆盖新结果
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _viewMode = PageViewModeStore.read(
      _viewModePageKey,
      defaultMode: CuCollectionViewMode.list,
    );
    // 有缓存就复用，不再从头拉；要重来点「刷新」
    if (_MapListCache.maps.isEmpty) {
      _loadMore(reset: true);
    } else {
      _maps.addAll(_MapListCache.maps);
      _hasMore = _MapListCache.hasMore;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// 拉一页地图；[reset] 为 true 时清空重来（搜索 / 刷新，可抢占在途旧请求）
  Future<void> _loadMore({bool reset = false}) async {
    if (_loading && !reset) return;
    final seq = ++_requestSeq;
    final search = _searchController.text.trim();
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _maps.clear();
        _hasMore = true;
      }
    });

    try {
      final page = await MindustryTopMapApi.list(
        begin: reset ? 0 : _maps.length,
        search: search,
      );
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _maps.addAll(page);
        _hasMore = page.length >= MindustryTopMapApi.pageSize;
        _loading = false;
      });
      _cacheIfDefault(search);
    } catch (error) {
      if (!mounted || seq != _requestSeq) return;
      MindustryTopMapApi.logFailure(error, context: '列表');
      setState(() {
        _error = AppL10n.current.mapFetchFailedMsg;
        _loading = false;
      });
    }
  }

  /// 默认列表（未搜索）才写缓存，搜索结果不落
  void _cacheIfDefault(String search) {
    if (search.isNotEmpty) return;
    _MapListCache.maps
      ..clear()
      ..addAll(_maps);
    _MapListCache.hasMore = _hasMore;
  }

  /// 保留当前搜索与筛选重新拉取列表
  void _reloadCurrent() {
    _searchDebounce?.cancel();
    setState(() {
      _stageDirection = StageDirection.none;
    });
    _loadMore(reset: true);
  }

  /// 清空筛选并重新拉默认列表
  void _refresh() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _stageDirection = StageDirection.none;
      _modeFilter = null;
      _versionFilter = null;
    });
    _loadMore(reset: true);
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _loadMore(reset: true);
    });
  }

  void _submitSearch() {
    _searchDebounce?.cancel();
    _loadMore(reset: true);
  }

  void _setModeFilter(MindustryTopMapMode? mode) {
    if (mode == _modeFilter) return;
    final prevIdx = _modeFilter == null ? 0 : _tabModes.indexOf(_modeFilter!) + 1;
    final nextIdx = mode == null ? 0 : _tabModes.indexOf(mode) + 1;
    setState(() {
      _stageDirection = StageDirection.step(
        forward: nextIdx > prevIdx,
        horizontal: true,
      );
      _modeFilter = mode;
    });
  }

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() {
      _stageDirection = StageDirection.none;
      _viewMode = mode;
    });
    unawaited(PageViewModeStore.write(_viewModePageKey, mode));
  }

  static int _compareVersionLabelsDesc(String a, String b) {
    final pa = a.replaceFirst(RegExp(r'^[vV]'), '').split('.');
    final pb = b.replaceFirst(RegExp(r'^[vV]'), '').split('.');
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final na = i < pa.length ? int.tryParse(pa[i]) ?? -1 : 0;
      final nb = i < pb.length ? int.tryParse(pb[i]) ?? -1 : 0;
      if (na != nb) return nb.compareTo(na);
    }
    return b.compareTo(a);
  }

  /// 已加载条目里出现过的游戏版本（去重；按版本号数值降序）
  List<String> get _availableVersions {
    final versions = <String>{};
    for (final map in _maps) {
      final tag = map.gameVersionTag;
      if (tag != null) versions.add(tag.label);
    }
    return versions.toList()..sort(_compareVersionLabelsDesc);
  }

  /// 玩法 / 版本筛过之后真正展示的条目
  List<MindustryTopMapMeta> get _visibleMaps => [
    for (final map in _maps)
      if ((_modeFilter == null || map.mode == _modeFilter) &&
          (_versionFilter == null ||
              map.gameVersionTag?.label == _versionFilter))
        map,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = AppBreakpoints.isPortraitLayout(
          MediaQuery.sizeOf(context),
        );
        final compact = narrow || constraints.maxWidth < 640;
        final stackToolbar = narrow || constraints.maxWidth < 560;
        final pagePadding = narrow ? AppSpacing.group : AppSpacing.section;
        final availableWidth = constraints.maxWidth - pagePadding * 2;

        return CuListView(
          key: const PageStorageKey<String>('map-view-scroll'),
          padding: EdgeInsets.fromLTRB(
            pagePadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            _sectionEnter(0, _buildIdentityCard(compact: compact)),
            const SizedBox(height: AppSpacing.group),
            _sectionEnter(
              1,
              _buildToolbar(compact: compact, stackToolbar: stackToolbar),
            ),
            const SizedBox(height: AppSpacing.group),
            if (_error != null && _visibleMaps.isNotEmpty)
              _sectionEnter(
                2,
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.group),
                  child: CuNotice(
                    tone: CuNoticeTone.danger,
                    icon: CuIcons.cloudOff,
                    text: _error!,
                    action: CuButton(
                      label: AppLocalizations.of(context).commonRetry,
                      icon: CuIcons.refresh,
                      kind: CuButtonKind.quiet,
                      size: CuButtonSize.compact,
                      onTap: _loadMore,
                    ),
                  ),
                ),
              ),
            _buildCollection(
              compact: compact,
              stackToolbar: stackToolbar,
              availableWidth: availableWidth,
              parentSlotOffset:
                  (_error != null && _visibleMaps.isNotEmpty) ? 3 : 2,
            ),
            const SizedBox(height: AppSpacing.group),
            _sectionEnter(
              (_error != null && _visibleMaps.isNotEmpty) ? 4 : 3,
              _buildFooter(),
            ),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 页内块级入场：身份卡 / 工具栏 / 集合各自的舞台槽位
  Widget _sectionEnter(int slot, Widget child) => StageItem(
    slot: slot,
    transitionBuilder: StageTransitions.fadeSlide(),
    child: child,
  );

  /// 顶部身份 / 数据来源卡：可点瓦片开菜单，底部统计行 + 刷新
  Widget _buildIdentityCard({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final target = config.versionOptions.selectedVersion;

    final header = Builder(
      builder: (anchorContext) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.tight,
          AppSpacing.tight,
          AppSpacing.tight,
          0,
        ),
        child: CuPressable(
          onTap: () => _openSourceMenu(anchorContext),
          borderRadius: AppRadius.itemShape,
          padding: const EdgeInsets.all(AppSpacing.related),
          child: Row(
            spacing: AppSpacing.group,
            children: [
              Container(
                width: AppControlHeight.standard,
                height: AppControlHeight.standard,
                decoration: BoxDecoration(
                  color: colors.lowBackgroundOnCard,
                  borderRadius: AppRadius.itemShape,
                  border: Border.all(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
                child: Icon(
                  CuIcons.globe,
                  size: AppIconSize.item,
                  color: colors.itemSecondary,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Row(
                      spacing: AppSpacing.related,
                      children: [
                        Flexible(
                          child: Text(
                            AppLocalizations.of(context).mapHeroTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (compact
                                    ? textTheme.titleMedium
                                    : textTheme.titleLarge)
                                ?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        CuBadge(
                          label: AppLocalizations.of(context).mapSourceBadge,
                          tone: CuBadgeTone.accent,
                        ),
                      ],
                    ),
                    Text(
                      compact
                          ? AppLocalizations.of(context).mapSourceCompact
                          : AppLocalizations.of(context).mapSourceFull,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemHint,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                CuIcons.chevronDown,
                size: AppIconSize.item,
                color: colors.itemSecondary,
              ),
            ],
          ),
        ),
      ),
    );

    final stats = Text(
      '${AppLocalizations.of(context).mapStatsLine(_maps.length, _visibleMaps.length)}${target == null ? AppLocalizations.of(context).mapStatsNoTarget : AppLocalizations.of(context).mapStatsTarget(target.tag)}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
    );

    final card = CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.tight,
              AppSpacing.related,
              AppSpacing.related,
            ),
            child: Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: stats),
                CuIconButton(
                  icon: CuIcons.refresh,
                  size: AppControlHeight.compact,
                  iconSize: AppIconSize.inline,
                  hint: AppLocalizations.of(context).mapRefreshHint,
                  onTap: _loading ? null : _refresh,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return card;
  }

  /// 打开数据来源菜单：窄屏走底部菜单，桌面走正下方上下文菜单
  void _openSourceMenu(BuildContext anchorContext) {
    final entries = <ContextMenuEntry>[
      ContextMenuHeader(AppLocalizations.of(context).mapSourceMenuHeader),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: CuIcons.refresh,
        label: AppLocalizations.of(context).mapRefreshHint,
        onSelected: _reloadCurrent,
      ),
      ContextMenuAction(
        icon: CuIcons.filterOff,
        label: AppLocalizations.of(context).mapClearAndRefresh,
        onSelected: _refresh,
      ),
    ];
    if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
      CuBottomSheetMenu.showFromContextEntries(context, entries: entries);
      return;
    }
    ContextMenu.showBelow(
      context: anchorContext,
      entries: entries,
      relocateOnReopen: true,
    );
  }

  /// 分类页签 + 搜索 / 版本筛选 / 视图切换工具栏
  Widget _buildToolbar({
    required bool compact,
    required bool stackToolbar,
  }) {
    final selectedTab = _modeFilter == null
        ? 0
        : _tabModes.indexOf(_modeFilter!) + 1;
    final tabs = CuTabBar(
      tabs: [AppLocalizations.of(context).commonAll, for (final mode in _tabModes) _modeLabel(mode)],
      value: selectedTab.clamp(0, _tabModes.length),
      onTap: (index) =>
          _setModeFilter(index == 0 ? null : _tabModes[index - 1]),
    );

    final searchField = CuSearchField(
      controller: _searchController,
      hintText: compact ? AppLocalizations.of(context).mapSearchCompact : AppLocalizations.of(context).mapSearchFull,
      onChanged: _onSearchChanged,
      onSubmitted: (_) => _submitSearch(),
      onClear: _submitSearch,
    );

    final versionSelect = CuSelect<String>(
      value: _versionFilter ?? '',
      expanded: stackToolbar,
      width: stackToolbar ? null : 168,
      hint: AppLocalizations.of(context).modListVersionHint,
      options: [
        CuSelectOption(value: '', label: AppLocalizations.of(context).mapAllVersions, icon: CuIcons.layers),
        for (final version in _availableVersions)
          CuSelectOption(value: version, label: version, icon: CuIcons.memoryChip),
      ],
      onChanged: (value) => setState(() {
        _stageDirection = StageDirection.none;
        _versionFilter = value.isEmpty ? null : value;
      }),
    );

    final viewSwitch = CuViewModeSwitch(
      mode: _viewMode,
      onChanged: _setViewMode,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        tabs,
        if (stackToolbar) ...[
          searchField,
          versionSelect,
        ] else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: searchField),
              versionSelect,
              viewSwitch,
            ],
          ),
      ],
    );
  }

  /// 地图集合：错峰入场 + 卡片 / 列表双视图 + 加载 / 空态 / 错误态
  Widget _buildCollection({
    required bool compact,
    required bool stackToolbar,
    required double availableWidth,
    required int parentSlotOffset,
  }) {
    final isLoading = _loading && _maps.isEmpty;
    final visible = _visibleMaps;
    final effectiveMode = stackToolbar
        ? CuCollectionViewMode.list
        : _viewMode;

    return CuCollectionView<MindustryTopMapMeta>(
      items: isLoading ? const [] : visible,
      mode: effectiveMode,
      loading: isLoading,
      cardMinWidth: 260,
      maxColumns: 3,
      stageKey: ValueKey(
        'map-view-${effectiveMode.name}-${isLoading ? 'loading' : 'ready'}-${_modeFilter?.name ?? 'all'}-${_versionFilter ?? 'all'}',
      ),
      stageDirection: _stageDirection,
      parentSlotOffset: parentSlotOffset,
      header: isLoading
          ? null
          : _buildCollectionHeader(
              compact: compact,
              availableWidth: availableWidth,
              effectiveMode: effectiveMode,
            ),
      skeletonBuilder: (context, mode, _) => mode == CuCollectionViewMode.list
          ? _buildLoadingContent()
          : _buildLoadingState(),
      empty: _error != null
          ? CuErrorState(
              title: AppLocalizations.of(context).mapFetchFailedTitle,
              message: _error!,
              action: CuButton(
                label: AppLocalizations.of(context).commonRetry,
                icon: CuIcons.refresh,
                onTap: _loadMore,
              ),
            )
          : CuEmptyState(
              icon: CuIcons.map,
              title: _maps.isEmpty ? AppLocalizations.of(context).mapEmptyNoneTitle : AppLocalizations.of(context).mapEmptyNoMatchTitle,
              message: _maps.isEmpty
                  ? AppLocalizations.of(context).mapEmptyNoneMsg
                  : AppLocalizations.of(context).mapEmptyNoMatchMsg,
              action: CuButton(
                kind: CuButtonKind.plain,
                label: AppLocalizations.of(context).commonClearFilters,
                icon: CuIcons.filterOff,
                onTap: _refresh,
              ),
            ),
      rowBuilder: (context, map, index) =>
          _buildMapRow(map: map, compact: compact),
      cardBuilder: (context, map, index) =>
          _buildMapCard(map: map, compact: compact),
    );
  }

  Widget _buildLoadingContent() {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.page),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            const DotMatrixLoading(size: 64),
            Text(
              AppLocalizations.of(context).versionSelectLoadingList,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.itemHint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    final colors = AppColors.of(context);
    return Container(
      key: const ValueKey('map-view-loading'),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: _buildLoadingContent(),
    );
  }

  /// 集合顶栏：数量统计 + 交互提示（列表模式嵌在卡头内，卡片模式平铺在网格上方）
  Widget _buildCollectionHeader({
    required bool compact,
    required double availableWidth,
    required CuCollectionViewMode effectiveMode,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard =
        effectiveMode == CuCollectionViewMode.list || _visibleMaps.isEmpty;
    // 说明行只在真正宽屏出现，标准 / 窄屏把宽度留给统计文案，避免挤压
    final showHint = !compact && availableWidth >= 900;

    return Padding(
      padding: inListCard
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.section,
              vertical: AppSpacing.group,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.inline,
              vertical: AppSpacing.inline,
            ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Text(
            AppLocalizations.of(context).mapSectionTitle,
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              _loading
                  ? AppLocalizations.of(context).commonLoading
                  : AppLocalizations.of(context).mapSectionStats(_maps.length, _visibleMaps.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showHint)
            Flexible(
              child: Text(
                (Platform.isAndroid || Platform.isIOS)
                    ? AppLocalizations.of(context).mapSectionHintTouch
                    : AppLocalizations.of(context).mapSectionHintDesktop,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
              ),
            ),
        ],
      ),
    );
  }

  /// 列表行：缩略图 + 名称 / 玩法 / 版本 + 简介，桌面端行尾直接下载、窄屏长按唤起操作菜单
  Widget _buildMapRow({
    required MindustryTopMapMeta map,
    required bool compact,
  }) {
    final cleanName = removeColorTags(map.name).trim();
    final description = removeColorTags(map.description).trim();

    return CuListTile(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.related,
      ),
      leading: _MapPreviewImage(
        url: map.previewUrl,
        width: compact ? 64 : 92,
        height: compact ? 44 : 58,
        borderRadius: AppRadius.item,
      ),
      title: Row(
        spacing: AppSpacing.tight,
        children: [
          Flexible(
            child: Text(
              cleanName.isEmpty ? map.name : cleanName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          CuBadge(label: _modeLabel(map.mode), tone: CuBadgeTone.neutral),
          if (map.gameVersionTag case final versionTag?)
            CuBadge(label: versionTag.label, tone: CuBadgeTone.note),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.inline,
        children: [
          Text(
            description.isEmpty ? AppLocalizations.of(context).mapNoDescription : description,
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            map.sizeText,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.of(context).itemHint,
            ),
          ),
        ],
      ),
      trailing: compact
          ? null
          : CuButton(
              label: AppLocalizations.of(context).commonDownload,
              icon: CuIcons.download,
              kind: CuButtonKind.plain,
              size: CuButtonSize.standard,
              onTap: () => _downloadMap(map),
            ),
      onTap: () => _showMapDetail(map),
      onLongPress: compact ? () => _openMapRowMenu(map) : null,
    );
  }

  void _openMapRowMenu(MindustryTopMapMeta map) {
    final l10n = AppLocalizations.of(context);
    final cleanName = removeColorTags(map.name).trim();
    CuBottomSheetMenu.showFromContextEntries(
      context,
      entries: [
        ContextMenuHeader(cleanName.isEmpty ? map.name : cleanName),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.download,
          label: l10n.commonDownload,
          onSelected: () => _downloadMap(map),
        ),
        ContextMenuAction(
          icon: CuIcons.info,
          label: l10n.mapViewDetails,
          onSelected: () => _showMapDetail(map),
        ),
      ],
    );
  }

  /// 卡片视图：预览图 + 名称 / 标签 + 简介 + 下载
  Widget _buildMapCard({
    required MindustryTopMapMeta map,
    required bool compact,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final cleanName = removeColorTags(map.name).trim();
    final description = removeColorTags(map.description).trim();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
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
      ),
      child: CuPressable(
        onTap: () => _showMapDetail(map),
        borderRadius: AppRadius.panelShape,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              color: colors.lowBackgroundOnCard,
              child: _MapPreviewImage(
                url: map.previewUrl,
                width: double.infinity,
                height: 116,
                borderRadius: 0,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.group),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.related,
                children: [
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      Expanded(
                        child: Text(
                          cleanName.isEmpty ? map.name : cleanName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      CuBadge(
                        label: _modeLabel(map.mode),
                        tone: CuBadgeTone.neutral,
                      ),
                    ],
                  ),
                  Text(
                    description.isEmpty ? AppLocalizations.of(context).mapNoDescription : description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      if (map.gameVersionTag case final versionTag?)
                        CuBadge(
                          label: versionTag.label,
                          tone: CuBadgeTone.note,
                        ),
                      Expanded(
                        child: Text(
                          map.sizeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ),
                      CuButton(
                        label: AppLocalizations.of(context).commonDownload,
                        icon: CuIcons.download,
                        kind: CuButtonKind.plain,
                        size: CuButtonSize.compact,
                        onTap: () => _downloadMap(map),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 列表尾部：加载中 / 加载更多 / 已经到底
  Widget _buildFooter() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (_maps.isEmpty) return const SizedBox.shrink();
    if (_loading) {
      return const Center(child: DotMatrixLoading(size: 40));
    }
    if (_error == null && _hasMore) {
      return Center(
        child: CuButton(
          kind: CuButtonKind.plain,
          label: AppLocalizations.of(context).commonLoadMore,
          icon: CuIcons.chevronDown,
          onTap: _loadMore,
        ),
      );
    }
    if (!_hasMore) {
      return Center(
        child: Text(
          AppLocalizations.of(context).commonEndOfList,
          style: textTheme.labelMedium?.copyWith(color: colors.itemHint),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// 点瓦片看详情：列表里只有站点给的摘要，作者 / 保存时间 / 波次 / 依赖 mod
  /// 这些得拉一次详情接口，弹窗里先展示已知信息、详情回来再补
  Future<void> _showMapDetail(MindustryTopMapMeta map) {
    final cleanName = removeColorTags(map.name).trim();
    return CuDialog.showPanel<void>(
      context,
      title: cleanName.isEmpty ? map.name : cleanName,
      icon: CuIcons.map,
      maxWidth: 540,
      contentMaxHeight: 480,
      builder: (_) => _MapDetailBody(map: map),
      footerBuilder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: l10n.commonClose,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.pop(dialogContext),
              ),
              CuButton(
                label: l10n.mapDownloadToCurrent,
                icon: CuIcons.download,
                kind: CuButtonKind.solid,
                onTap: () {
                  Navigator.pop(dialogContext);
                  _downloadMap(map);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// 下载地图到当前选中版本的地图目录
  ///
  /// 地图是"资源"，所以和资源导入一样受 v126 门禁约束：数据目录指不过去的版本
  /// 放进去游戏也读不到
  Future<void> _downloadMap(MindustryTopMapMeta map) async {
    final version = config.versionOptions.selectedVersion;
    if (version == null) {
      showFeedbackNotice(
        tone: CuNoticeTone.warning,
        icon: CuIcons.info,
        title: AppL10n.current.mapPickVersionTitle,
        content: AppL10n.current.mapPickVersionContent,
        groupKey: 'map_download_gate',
      );
      return;
    }
    if (!version.supportsResourceImport) {
      showFeedbackNotice(
        tone: CuNoticeTone.danger,
        icon: CuIcons.error,
        title: AppL10n.current.mapUnsupportedTitle,
        content: AppL10n.current.mapUnsupportedContent(version.tag),
        groupKey: 'map_download_gate',
      );
      return;
    }

    final cleanName = removeColorTags(map.name).trim();
    final savePath = p.join(
      version.mapsPath,
      '${WindowsFileNameValidator.sanitizeFileName(cleanName.isEmpty ? map.name : cleanName)}.msav',
    );
    addTask(MapDownloadTask(map: map, version: version, savePath: savePath));
  }
}

/// 地图预览图：走 [cio] 拉字节（跟随代理设置），带进程内缓存
///
/// 缩略图不大，缓存整张字节即可；取过但失败的也记住（null），避免滚回去反复重试
/// Future 一起缓存：FutureBuilder 的 future 若在 build 里新建，每次重建都会重发请求
class _MapPreviewImage extends StatefulWidget {
  const _MapPreviewImage({
    required this.url,
    this.width = 96,
    this.height = 60,
    this.borderRadius = 4,
  });

  final String url;

  ///显示尺寸：列表里是小缩略图，卡片与详情弹窗里放大用（字节缓存共用，不会重复下载）
  final double width;
  final double height;
  final double borderRadius;

  @override
  State<_MapPreviewImage> createState() => _MapPreviewImageState();
}

class _MapPreviewImageState extends State<_MapPreviewImage> {
  static final Map<String, Future<Uint8List?>> _futureCache = {};

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final framed = widget.borderRadius > 0;
    return Container(
      width: widget.width,
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: framed ? BorderRadius.circular(widget.borderRadius) : null,
        border: framed
            ? Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              )
            : null,
      ),
      child: FutureBuilder<Uint8List?>(
        future: _futureCache.putIfAbsent(widget.url, _fetch),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null || bytes.isEmpty) {
            return Center(
              child: Icon(
                CuIcons.map,
                size: widget.height >= 120 ? 32 : 22,
                color: colors.itemHint,
              ),
            );
          }
          final dpr = MediaQuery.devicePixelRatioOf(context);
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            //按显示尺寸解码：列表里几十张缩略图，按原图分辨率解一遍太浪费
            cacheWidth: widget.width.isFinite
                ? (dpr * widget.width).round()
                : null,
          );
        },
      ),
    );
  }

  Future<Uint8List?> _fetch() async {
    try {
      final res = await cio.get<Uint8List>(
        widget.url,
        responseType: ResponseType.bytes,
      );
      final data = res.data;
      if (res.statusCode != 200 || data == null || data.isEmpty) return null;
      return data;
    } catch (_) {
      return null;
    }
  }
}

/// 地图详情弹窗内容
class _MapDetailBody extends StatefulWidget {
  const _MapDetailBody({required this.map});

  final MindustryTopMapMeta map;

  @override
  State<_MapDetailBody> createState() => _MapDetailBodyState();
}

class _MapDetailBodyState extends State<_MapDetailBody> {
  late final Future<MindustryTopMapDetail> _detail =
      MapViewPage.debugDetailLoader?.call(widget.map.id) ??
      MindustryTopMapApi.detail(widget.map.id);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final map = widget.map;
    final description = removeColorTags(map.description).trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: _MapPreviewImage(
              url: map.previewUrl,
              width: double.infinity,
              height: 184,
              borderRadius: AppRadius.item,
            ),
          ),
        ),
        Wrap(
          spacing: AppSpacing.tight,
          runSpacing: AppSpacing.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CuBadge(label: _modeLabel(map.mode), tone: CuBadgeTone.accent),
            if (map.gameVersionTag case final versionTag?)
              CuBadge(label: versionTag.label, tone: CuBadgeTone.note),
            CuBadge(label: map.sizeText, tone: CuBadgeTone.neutral),
          ],
        ),
        FutureBuilder<MindustryTopMapDetail>(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return CuNotice(
                tone: CuNoticeTone.warning,
                text: l10n.mapDetailFailed,
              );
            }
            final detail = snapshot.data;
            if (detail == null) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.group,
                  vertical: AppSpacing.related,
                ),
                decoration: BoxDecoration(
                  color: colors.lowBackgroundOnCard,
                  borderRadius: AppRadius.itemShape,
                  border: Border.all(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
                child: Row(
                  spacing: AppSpacing.related,
                  children: [
                    const DotMatrixLoading(size: 24),
                    Flexible(
                      child: Text(
                        l10n.mapDetailLoading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.itemSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return _buildDetailRows(theme, colors, l10n, detail);
          },
        ),
        if (description.isNotEmpty)
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.itemPrimary,
              height: 1.4,
            ),
          ),
      ],
    );
  }

  /// 详情段：这些字段随游戏版本增减（来自 .msav 内的 tags），缺哪个就少哪行
  Widget _buildDetailRows(
    ThemeData theme,
    AppColors colors,
    AppLocalizations l10n,
    MindustryTopMapDetail detail,
  ) {
    final info = detail.mapInfo;
    final author = detail.user?.name == null
        ? null
        : removeColorTags(detail.user!.name).trim();
    final internalName = info.mapName == null
        ? null
        : removeColorTags(info.mapName!).trim();
    final cleanMapName = removeColorTags(widget.map.name).trim();
    final savedAt = info.savedAt;

    final rows = <String>[
      if (author != null && author.isNotEmpty) l10n.mapMetaAuthor(author),
      if (internalName != null &&
          internalName.isNotEmpty &&
          internalName != cleanMapName)
        l10n.mapMetaInternalName(internalName),
      if (info.gameBuild != null) l10n.mapMetaBuild('${info.gameBuild}'),
      if (savedAt != null)
        l10n.mapMetaSavedAt(savedAt.toString().split('.').first),
      if (info.wave != null) l10n.mapMetaWave('${info.wave}'),
      if (info.mods.isNotEmpty) l10n.mapMetaMods(info.mods.join(', ')),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related + 2,
      ),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          for (final row in rows)
            Text(
              row,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.itemSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
