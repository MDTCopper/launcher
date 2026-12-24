import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/selection/multi_check_group.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/overlay_layer/back_to_top_layer.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/pager.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:string_similarity/string_similarity.dart';

import '../../../core/app_config.dart';
import '../../vars.dart';
import '../setting/setting_page.dart';

/// 模组浏览页面：官方 GitHub 模组列表的检索 / 筛选 / 排序 / 翻页
class ModViewPage extends StatefulWidget {
  const ModViewPage({super.key});

  /// 列表拉取入口调用次数（含快照命中）；resize 不应增长
  @visibleForTesting
  static int debugListFetchCalls = 0;

  /// 真实网络请求次数；resize / 筛选切换不应增长
  @visibleForTesting
  static int debugNetworkListRequests = 0;

  /// 图标网络请求次数（字节缓存命中不计）
  @visibleForTesting
  static int debugIconRequests = 0;

  /// 列表行 / 卡片构建次数
  @visibleForTesting
  static int debugRowBuilds = 0;

  /// 页面 State 初始化次数：跨档 resize 不应增长
  @visibleForTesting
  static int debugInitCount = 0;

  @visibleForTesting
  static void debugResetCounters() {
    debugListFetchCalls = 0;
    debugNetworkListRequests = 0;
    debugIconRequests = 0;
    debugRowBuilds = 0;
    debugInitCount = 0;
    _ModIconBytesCache.reset();
  }

  /// 测试注入：模拟当前选中游戏版本（没有真实版本配置时用于验证不兼容红色）
  @visibleForTesting
  static String? debugSelectedVersionOverride;

  /// 测试注入：预填模组索引结果，避免用例里发真实网络请求
  ///
  /// [sortOptions] / [defaultSort] 模拟索引顶层的排序项；空表示索引不可用（回落硬编码）
  @visibleForTesting
  static void debugSeedModsForTesting({
    required List<ModOfficialListEntry> mods,
    List<DataIndexSortOption> sortOptions = const [],
    String defaultSort = 'heat',
  }) {
    _ModViewPageState.modMetas
      ..clear()
      ..addAll(mods);
    _ModViewPageState.sortOptionList = sortOptions;
    _ModViewPageState.defaultSort = defaultSort;
    _ModViewPageState.index = 1;
    _ModViewPageState.order = true;
    _ModViewPageState.sort = defaultSort;
    _ModViewPageState.searchString = '';
    _ModViewPageState.version = -1;
    _ModViewPageState.modTypeSet.clear();
  }

  /// 测试注入：预填模组图标字节（key 为 iconHash，缺失时用 repo），避免真实图标请求
  @visibleForTesting
  static void debugSeedIconBytesForTesting(Map<String, Uint8List> iconsByKey) {
    _ModIconBytesCache.seed(iconsByKey);
  }

  @override
  State<StatefulWidget> createState() => _ModViewPageState();
}

/// 单个模组条目在列表 / 卡片里的类型（Java / JavaScript / Json）
enum _ModType {
  java('Java'),
  javaScript('JavaScript'),
  json('Json');

  const _ModType(this.label);

  final String label;
}

class _ModViewPageState extends State<ModViewPage> {
  static List<ModOfficialListEntry> modMetas = [];
  static int index = 1;
  static bool order = true;

  /// 当前排序 key：索引 `sortOptions` 的 key（2026-12 起为
  /// heat/explore/updated/downloads/stars/newest，默认 heat）；
  /// 索引不可用时回落到旧硬编码 key（stars/updateTime/hot）
  static String sort = 'heat';

  /// 索引给的排序项与默认排序（空 / 默认值 = 索引不可用，回落硬编码）
  static List<DataIndexSortOption> sortOptionList = const [];
  static String defaultSort = 'heat';

  /// 索引不可用时的回落排序项（与当前索引口径一致，按 ranks 缺失时走旧的加权评分）
  static const List<DataIndexSortOption> _fallbackSortOptions = [
    DataIndexSortOption(key: 'heat', label: '热度'),
    DataIndexSortOption(key: 'explore', label: '探索'),
    DataIndexSortOption(key: 'updated', label: '最近更新'),
    DataIndexSortOption(key: 'downloads', label: '下载量'),
    DataIndexSortOption(key: 'stars', label: '星标'),
    DataIndexSortOption(key: 'newest', label: '最新发布'),
  ];

  /// 搜索串（翻页 / 切 tab 后仍保留）
  static String searchString = '';

  /// 不限版本 = -1，当前所选版本 = -2
  static int version = -1;

  static Set<String> modTypeSet = {};

  /// 每页条数
  static const int _perPage = 24;

  /// 视图模式（卡片 / 列表）持久化键
  static const String _viewModePageKey = PageViewModeKeys.resourceMods;

  /// 游戏版本筛选项（CuSelect 选项值）
  static const List<int> _versionOptions = [-1, -2, 154, 147];

  late final TextEditingController searchTextController;

  late final ScrollController _controller;

  /// 列表拉取 Future：字段化，只在显式刷新时替换（build 里新建会让 resize 闪骨架）
  late Future<bool> _metasFuture;

  CuCollectionViewMode _viewMode = CuCollectionViewMode.cards;

  StageDirection _stageDirection = StageDirection.none;

  /// 筛选结果缓存：key = 版本|类型|排序|方向|搜索词；切筛选命中就直接复用
  final Map<String, List<ModOfficialListEntry>> _rowCache = {};

  /// 显式刷新在途标记：避免连点刷新并发拉取
  bool _refreshing = false;

  /// 本地已安装模组的内部名（小写精确集 + 去分隔符归一化集）
  Set<String> _installedInternalNames = const {};
  Set<String> _installedNormalizedKeys = const {};

  @override
  void initState() {
    super.initState();
    ModViewPage.debugInitCount++;
    _viewMode = PageViewModeStore.read(
      _viewModePageKey,
      defaultMode: CuCollectionViewMode.cards,
    );
    searchTextController = TextEditingController(text: searchString);
    _controller = ScrollController();

    if (version == -2 && config.versionOptions.selectedVersion == null) {
      version = -1;
    }

    _metasFuture = _fetchModMetas();
    unawaited(_refreshInstalledMods());
  }

  @override
  void dispose() {
    searchTextController.dispose();
    _controller.dispose();
    super.dispose();
  }

  // ===========================
  //        数据处理
  // ===========================

  static String _normalizeModKey(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_\-]+'), '');

  /// 扫描当前选中版本（无选中版本时扫描全部版本）的模组目录，标记已下载模组
  Future<void> _refreshInstalledMods() async {
    final selected = config.versionOptions.selectedVersion;
    final modsDirs = <String>[
      if (selected != null)
        ...selected.modsPaths
      else
        for (final fold in config.versionOptions.versionFolds)
          for (final v in fold.versions) ...v.modsPaths,
    ];
    if (modsDirs.isEmpty) {
      if (!mounted) return;
      if (_installedInternalNames.isNotEmpty ||
          _installedNormalizedKeys.isNotEmpty) {
        setState(() {
          _installedInternalNames = const {};
          _installedNormalizedKeys = const {};
        });
      }
      return;
    }

    try {
      final installed = await scanInstalledMods(modsDirs);
      if (!mounted) return;
      final exact = <String>{};
      final normalized = <String>{};
      for (final file in installed) {
        final name = file.internalName.trim();
        if (name.isEmpty) continue;
        exact.add(name.toLowerCase());
        final norm = _normalizeModKey(name);
        if (norm.isNotEmpty) normalized.add(norm);
      }
      if (!setEquals(exact, _installedInternalNames) ||
          !setEquals(normalized, _installedNormalizedKeys)) {
        setState(() {
          _installedInternalNames = exact;
          _installedNormalizedKeys = normalized;
        });
      }
    } catch (_) {}
  }

  bool _isModInstalled(ModOfficialListEntry mod) {
    if (_installedInternalNames.isEmpty && _installedNormalizedKeys.isEmpty) {
      return false;
    }
    final internal = mod.internalName?.trim().toLowerCase();
    if (internal != null && internal.isNotEmpty) {
      return _installedInternalNames.contains(internal);
    }
    final repoTail = mod.repo.split('/').last;
    if (_installedNormalizedKeys.contains(_normalizeModKey(repoTail))) {
      return true;
    }
    final cleanName = removeColorTags(mod.name);
    if (cleanName.trim().isNotEmpty &&
        _installedNormalizedKeys.contains(_normalizeModKey(cleanName))) {
      return true;
    }
    return false;
  }

  void _move(int to) async {
    _controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.ease,
    );
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() {
      _stageDirection = StageDirection.step(
        forward: to > index,
        horizontal: true,
      );
      index = to;
    });
  }

  /// 当前筛选条件签名：版本 | 类型 | 排序 | 方向 | 搜索词
  String get _filterSignature {
    final types = modTypeSet.toList()..sort();
    return '$version|${types.join(',')}|$sort|$order|$searchString';
  }

  /// 当前筛选 + 排序结果（带结果缓存；切筛选命中缓存直接复用，不再全量重排）
  List<ModOfficialListEntry> _rowsForFilters() {
    if (modMetas.isEmpty) return const [];
    final signature = _filterSignature;
    final cached = _rowCache[signature];
    if (cached != null) return cached;
    final rows = _sortMods(_filterMods());
    // 上限兜底：筛选组合不会无限膨胀，超了整体丢弃重建
    if (_rowCache.length >= 16) _rowCache.clear();
    _rowCache[signature] = rows;
    return rows;
  }

  /// 当前选中版本下的兼容过滤 + 类型多选过滤
  ///
  /// 目标版本同时给出「真实版本字符串」（区间判断用）与「版本数值」（无区间时
  /// 的旧口径上用）；`-2` 的旧口径历史上只取主版本号，这里保持一致
  List<ModOfficialListEntry> _filterMods() {
    final selected = config.versionOptions.selectedVersion;
    final targetVersion = switch (version) {
      -2 => normalizeGameVersion(selected?.release),
      -1 => '',
      _ => '$version',
    };
    final double? legacyVersion = switch (version) {
      -2 => double.tryParse(
        selected?.release.replaceFirst('v', '').split('.').first ?? '',
      ),
      -1 => null,
      _ => version.toDouble(),
    };

    final minGameVersion = ModVersionGate.instance.mod.resultOf(
      legacyVersion ?? 0,
    );
    final minJavaGameVersion = ModVersionGate.instance.java.resultOf(
      legacyVersion ?? 0,
    );

    return [
      for (final mod in modMetas)
        if (_matchesFilters(
          mod,
          targetVersion: targetVersion,
          legacyVersion: legacyVersion,
          minGameVersion: minGameVersion,
          minJavaGameVersion: minJavaGameVersion,
        ))
          mod,
    ];
  }

  bool _matchesFilters(
    ModOfficialListEntry mod, {
    required String targetVersion,
    required double? legacyVersion,
    required int minGameVersion,
    required int minJavaGameVersion,
  }) {
    //不限版本 / 没选到版本，不过滤
    final bool support;
    if (legacyVersion == null && targetVersion.isEmpty) {
      support = true;
    } else {
      //区间优先，无区间回落旧口径；无法判断（版本号读不出）按不支持处理
      final resolved = resolveGameVersionSupport(
        ranges: mod.gameVersionRanges,
        targetVersion: targetVersion,
        targetVersionNumber: legacyVersion,
        legacyThreshold: mod.hasJava ? minJavaGameVersion : minGameVersion,
        minGameVersion: mod.minGameVersion,
      );
      support = resolved ?? false;
    }
    if (!support) return false;

    final type = mod.hasJava
        ? 'java'
        : mod.hasScripts
        ? 'js'
        : 'json';
    return modTypeSet.isEmpty || modTypeSet.contains(type);
  }

  /// 当前排序菜单项：索引给了就用索引的，否则回落硬编码
  List<DataIndexSortOption> get _sortMenuOptions =>
      sortOptionList.isNotEmpty ? sortOptionList : _fallbackSortOptions;

  /// 按当前排序方式排序：索引可用时按 `ranks[key]`（越小越靠前），
  /// 索引不可用时回落旧的加权评分
  List<ModOfficialListEntry> _sortMods(List<ModOfficialListEntry> input) {
    if (sortOptionList.isNotEmpty) return _sortByIndexRanks(input);
    return _sortByLegacyScore(input);
  }

  /// 按索引预计算排名排序
  ///
  /// - 排名缺失的排最后；同排名 / 都缺失时 stars 降序、名字升序兜底
  /// - 有搜索词时先按相关度分组（保留搜索效果），组内仍按索引排名
  /// - [order] 为 true 表示「按排名从好到差」（rank 升序），false 反向
  List<ModOfficialListEntry> _sortByIndexRanks(
    List<ModOfficialListEntry> input,
  ) {
    final key = sort;
    final query = searchString.trim().toLowerCase();
    final matches = <ModOfficialListEntry, double>{};
    if (query.isNotEmpty) {
      for (final mod in input) {
        final name = mod.name.toLowerCase().similarityTo(query) * 0.8;
        final match = name < 0.2
            ? removeColorTags(mod.author.toLowerCase()).similarityTo(query) * 0.8
            : name;
        matches[mod] = match + generalizeText(mod.name.toLowerCase()).similarityTo(query) * 0.2;
      }
    }

    int tieBreak(ModOfficialListEntry a, ModOfficialListEntry b) {
      final stars = b.stars.compareTo(a.stars);
      return stars != 0 ? stars : a.name.compareTo(b.name);
    }

    int compare(ModOfficialListEntry a, ModOfficialListEntry b) {
      if (matches.isNotEmpty) {
        final matchDiff = matches[b]!.compareTo(matches[a]!);
        if (matchDiff != 0) return matchDiff;
      }
      final rankA = a.ranks[key];
      final rankB = b.ranks[key];
      if (rankA == null && rankB == null) return tieBreak(a, b);
      if (rankA == null) return 1;
      if (rankB == null) return -1;
      final rankDiff = rankA.compareTo(rankB);
      return rankDiff != 0 ? rankDiff : tieBreak(a, b);
    }

    final rows = List<ModOfficialListEntry>.of(input)..sort(compare);
    return order ? rows : rows.reversed.toList();
  }

  /// 旧口径：按当前排序方式算权重分并排序（索引不可用时的回落）
  List<ModOfficialListEntry> _sortByLegacyScore(
    List<ModOfficialListEntry> input,
  ) {
    var starsWeight = 0.06;
    var matchWeight = 0.7;
    var updateWeight = 0.10;
    var randomWeight = 0.14;
    var hotWeight = 0.0;
    var downloadsWeight = 0.0;

    switch (sort) {
      case 'stars':
        starsWeight = 0.299;
        updateWeight = 0.001;
        randomWeight = 0.0;
        break;
      case 'updated':
      case 'newest':
      case 'updateTime':
        starsWeight = 0.001;
        updateWeight = 0.299;
        randomWeight = 0.0;
        break;
      case 'heat':
      case 'explore':
      case 'hot':
        starsWeight = 0.005;
        updateWeight = 0.035;
        randomWeight = 0.0;
        hotWeight = 0.26;
        break;
      case 'downloads':
        // 索引不可用时按总下载量给权重（不参与索引口径，仅回落）
        starsWeight = 0.001;
        updateWeight = 0.001;
        randomWeight = 0.0;
        downloadsWeight = 0.3;
        break;
    }

    final now = DateTime.now();
    final query = searchString.toLowerCase();

    double scoreOf(ModOfficialListEntry mod) {
      final stars = mod.stars / (mod.stars + 200);

      final timeD = now.difference(mod.lastUpdated).inHours;
      final updateTime = 1 - (timeD / (timeD + 24 * 7));

      double match = 0;
      if (query.isNotEmpty) {
        final name = mod.name.toLowerCase().similarityTo(query) * 0.8;
        if (name < 0.2) {
          match += removeColorTags(mod.author.toLowerCase()).similarityTo(query) * 0.8;
        } else {
          match += name;
        }
        match += generalizeText(mod.name.toLowerCase()).similarityTo(query) * 0.2;
      }

      final random = randomWeight == 0 ? 0 : mod.hashCode % 10 / 10;

      //热度：数据索引预计算排名（越小越热）；旧上游没有排名时退到星星占比
      final heatRank = mod.heatRank;
      final hot = heatRank == null || heatRank <= 0
          ? mod.stars / (mod.stars + 10)
          : 1 / (1 + (heatRank - 1) / 20);

      //下载量：索引不可用时才用（总下载量归一化）
      final downloads = mod.totalDownloads ?? 0;
      final downloadsScore = downloads / (downloads + 1000);

      return stars * starsWeight +
          updateTime * updateWeight +
          match * matchWeight +
          random * randomWeight +
          hot * hotWeight +
          downloadsScore * downloadsWeight;
    }

    final scored = [for (final mod in input) (mod, scoreOf(mod))];
    scored.sort((a, b) => a.$2.compareTo(b.$2));
    final rows = [for (final entry in scored) entry.$1];
    return order ? rows.reversed.toList() : rows;
  }

  /// 拉模组索引：走公共数据索引（[DataIndexClient] 自带磁盘 TTL 缓存 / 镜像与离线回退）
  ///
  /// 只在首次加载 / 显式刷新时调用（结果 future 字段化保存），resize 不重新拉
  Future<bool> _fetchModMetas({bool forceRefresh = false}) async {
    ModViewPage.debugListFetchCalls++;
    if (!forceRefresh && modMetas.isNotEmpty) return true;

    try {
      ModViewPage.debugNetworkListRequests++;
      // 全量索引（index-full.json）：界面不做 recommendVisible 隐藏
      final index = await DataIndexClient.loadModIndex(
        full: true,
        refresh: forceRefresh,
      );
      final entries = index?.mods ?? const <DataIndexModEntry>[];
      if (entries.isEmpty) throw Exception(AppL10n.current.modIndexEmptyError);
      // 排序菜单跟着索引走；索引没给（旧缓存 / 解析失败）就回落硬编码
      sortOptionList = index?.sortOptions ?? const [];
      if (index case final data? when data.defaultSort.isNotEmpty) {
        defaultSort = data.defaultSort;
      }
      if (!_sortMenuOptions.any((option) => option.key == sort)) {
        sort = defaultSort;
      }
      _applyMods([
        for (final entry in entries) ModOfficialListEntry.fromDataIndex(entry),
      ]);
      if (mounted) setState(() {});
      return true;
    } catch (error) {
      addLog(
        .warning,
        '模组索引获取失败：${removeNewlines('$error')}',
        tag: 'ModDownload',
      );
      rethrow;
    }
  }

  /// 应用一份列表：按 repo 去重后整体替换，并清掉筛选结果缓存
  void _applyMods(List<ModOfficialListEntry> list) {
    final seen = <String>{};
    modMetas
      ..clear()
      ..addAll([
        for (final mod in list)
          if (seen.add(mod.repo)) mod,
      ]);
    _rowCache.clear();
  }

  /// 显式刷新：替换 future 并保留旧列表（不清空、不闪骨架）
  void _refreshList() {
    if (_refreshing) return;
    _refreshing = true;
    _rowCache.clear();
    final next = _fetchModMetas(forceRefresh: true).whenComplete(() {
      _refreshing = false;
    });
    setState(() => _metasFuture = next);
    unawaited(_refreshInstalledMods());
  }

  /// 版本筛选（CuSelect）：不限 / 当前版本 / v154+ / v147+
  ///
  /// 筛选 + 排序在当前帧同步算好并写入结果缓存，build 只做缓存读取；
  /// 切到已算过的组合直接命中缓存
  void _setVersionFilter(int value) {
    if (value == version) return;
    if (value == -2 && config.versionOptions.selectedVersion == null) return;
    version = value;
    _stageDirection = StageDirection.none;
    _rowsForFilters();
    setState(() {});
  }

  /// 探针用：按值切换版本筛选（等价于 UI 下拉选择）
  @visibleForTesting
  void debugSetVersionFilterForTesting(int value) => _setVersionFilter(value);

  void _setSort(String value) {
    if (value == sort) return;
    sort = value;
    _stageDirection = StageDirection.none;
    _rowsForFilters();
    setState(() {});
  }

  /// 探针用：按 key 切换排序（等价于 UI 下拉选择）
  @visibleForTesting
  void debugSetSortForTesting(String value) => _setSort(value);

  void _toggleOrder() {
    order = !order;
    _stageDirection = StageDirection.none;
    _rowsForFilters();
    setState(() {});
  }

  void _setTypes(Set<String> next) {
    final tappedAll = next.contains('') && modTypeSet.isNotEmpty;
    modTypeSet.clear();
    if (!tappedAll) {
      modTypeSet.addAll(next.where((value) => value.isNotEmpty));
    }
    _stageDirection = StageDirection.none;
    _rowsForFilters();
    setState(() {});
  }

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() {
      _stageDirection = StageDirection.none;
      _viewMode = mode;
    });
    unawaited(PageViewModeStore.write(_viewModePageKey, mode));
  }

  void _resetFilters() {
    searchTextController.clear();
    searchString = '';
    sort = defaultSort;
    version = -1;
    modTypeSet.clear();
    _stageDirection = StageDirection.none;
    _rowsForFilters();
    setState(() {});
  }

  bool get _hasActiveFilters =>
      searchString.isNotEmpty ||
      sort != defaultSort ||
      version != -1 ||
      modTypeSet.isNotEmpty;

  // ===========================
  //            UI
  // ===========================

  /// 页内块级入场：身份卡 / 统计行 / 工具栏 / 列表各自的舞台槽位
  Widget _sectionEnter(int slot, Widget child) => StageItem(
    slot: slot,
    transitionBuilder: StageTransitions.fadeSlide(),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = AppBreakpoints.isPortraitLayout(
          MediaQuery.sizeOf(context),
        );
        final compact = narrow || constraints.maxWidth < 640;
        final pagePadding = narrow ? AppSpacing.group : AppSpacing.section;
        final availableWidth = constraints.maxWidth - pagePadding * 2;
        // 筛选结果在 build 前算一次（内部带结果缓存），统计 / 列表共用同一份
        final rows = _rowsForFilters();

        return BackToTopLayer(
          controller: _controller,
          showThreshold: 600,
          hideThreshold: 300,
          child: CuListView(
            key: const PageStorageKey<String>('mod-view-scroll'),
            controller: _controller,
            padding: EdgeInsets.fromLTRB(
              pagePadding,
              pagePadding,
              pagePadding,
              AppSpacing.section,
            ),
            children: [
              _sectionEnter(
                0,
                _buildIdentityCard(
                  compact: compact,
                  visibleCount: rows.length,
                ),
              ),
              const SizedBox(height: AppSpacing.related),
              _sectionEnter(
                1,
                _buildToolbar(
                  compact: compact,
                  availableWidth: availableWidth,
                ),
              ),
              _sectionEnter(2, _buildWarningBar()),
              const SizedBox(height: AppSpacing.group),
              _buildModStage(
                compact: compact,
                availableWidth: availableWidth,
                rows: rows,
              ),
              const ShellBottomNavSpacer(),
            ],
          ),
        );
      },
    );
  }

  /// 顶部聚合身份栏：标题 + 数据源菜单 + 实时统计 + 刷新按钮合并为单张轻卡，避免多层堆叠
  Widget _buildIdentityCard({
    required bool compact,
    required int visibleCount,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.tight),
      child: Row(
        spacing: AppSpacing.tight,
        children: [
          Expanded(
            child: Builder(
              builder: (anchorContext) => CuPressable(
                onTap: () => _openSourceMenu(anchorContext),
                borderRadius: AppRadius.itemShape,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.related,
                  vertical: AppSpacing.tight,
                ),
                child: Row(
                  spacing: AppSpacing.related,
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
                        CuIcons.mod,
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
                            spacing: AppSpacing.tight,
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.modListHeroTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.itemPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const CuBadge(
                                label: 'data-index',
                                tone: CuBadgeTone.accent,
                              ),
                            ],
                          ),
                          Text(
                            l10n.modListStatsBar(
                              modMetas.length,
                              visibleCount,
                              index,
                            ),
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
                      size: AppIconSize.inline,
                      color: colors.itemHint,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.tight),
            child: CuIconButton(
              icon: CuIcons.refresh,
              size: AppControlHeight.compact,
              iconSize: AppIconSize.inline,
              hint: l10n.modListRefreshHint,
              onTap: _refreshList,
            ),
          ),
        ],
      ),
    );
  }

  /// 打开数据来源菜单：窄屏走底部菜单，桌面走正下方上下文菜单
  void _openSourceMenu(BuildContext anchorContext) {
    final entries = <ContextMenuEntry>[
      ContextMenuHeader(AppLocalizations.of(context).modListSourceMenuHeader),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: CuIcons.refresh,
        label: AppLocalizations.of(context).modListRefreshHint,
        onSelected: _refreshList,
      ),
      ContextMenuAction(
        icon: CuIcons.tune,
        label: AppLocalizations.of(context).modListAdjustMirror,
        onSelected: () =>
            Navigator.pushNamed(context, otherSettingPageRouteKey),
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

  /// 搜索 / 排序 / 视图切换 + 版本 / 类型筛选两层响应式工具栏
  ///
  /// - 宽屏（≥ 780）：主行「搜索 + 排序（内嵌升降序）+ 视图切换」，次行「版本筛选 + 类型芯片 + 重置」
  /// - 中屏（520..779）：主行「搜索 + 视图切换」，次行流式排列「版本 + 排序（内嵌升降序）+ 类型芯片 + 重置」
  /// - 窄屏（< 520）：满宽搜索、排序（内嵌升降序）、版本筛选与类型芯片（隐藏视图切换节省空间）
  Widget _buildToolbar({
    required bool compact,
    required double availableWidth,
  }) {
    final l10n = AppLocalizations.of(context);
    final wideToolbar = availableWidth >= 780;
    final narrowToolbar = availableWidth < 520;
    final selectedVersion = config.versionOptions.selectedVersion;
    final effectiveVersion = version == -2 && selectedVersion == null
        ? -1
        : version;

    final versionSelect = CuSelect<int>(
      value: _versionOptions.contains(effectiveVersion) ? effectiveVersion : -1,
      expanded: narrowToolbar,
      width: narrowToolbar ? null : 176,
      hint: l10n.modListVersionHint,
      options: [
        CuSelectOption(
          value: -1,
          label: l10n.modListVersionAny,
          icon: CuIcons.layers,
        ),
        if (selectedVersion != null)
          CuSelectOption(
            value: -2,
            label: l10n.modListVersionCurrent(selectedVersion.release),
            icon: CuIcons.playCircle,
          ),
        CuSelectOption(
          value: 154,
          label: l10n.modListVersionV154,
          icon: CuIcons.memoryChip,
        ),
        CuSelectOption(
          value: 147,
          label: l10n.modListVersionV147,
          icon: CuIcons.memoryChip,
        ),
      ],
      onChanged: _setVersionFilter,
    );

    final searchField = CuSearchField(
      controller: searchTextController,
      hintText: compact ? l10n.modListSearchCompact : l10n.modListSearchFull,
      onChanged: (value) {
        final next = value.trim();
        if (next == searchString) return;
        setState(() {
          searchString = next;
          index = 1;
        });
      },
      onSubmitted: (_) => setState(() => index = 1),
      onClear: () => setState(() {
        searchString = '';
        index = 1;
      }),
    );

    final sortMenu = _sortMenuOptions;
    IconData sortIconOf(String key) => switch (key) {
      'heat' => CuIcons.flame,
      'explore' => CuIcons.explore,
      'updated' => CuIcons.history,
      'downloads' => CuIcons.arrowDown,
      'stars' => CuIcons.star,
      'newest' => CuIcons.sparkles,
      _ => CuIcons.sort,
    };
    String sortLabelOf(DataIndexSortOption option) => switch (option.key) {
      'heat' => l10n.modSortHeat,
      'explore' => l10n.modSortExplore,
      'updated' => l10n.modSortUpdated,
      'downloads' => l10n.modSortDownloads,
      'stars' => l10n.modSortStars,
      'newest' => l10n.modSortNewest,
      _ => option.label,
    };
    final sortSelect = CuSelect<String>(
      value: sortMenu.any((option) => option.key == sort)
          ? sort
          : sortMenu.first.key,
      expanded: narrowToolbar,
      width: narrowToolbar ? null : 156,
      hint: l10n.modListSortHint,
      sortDescending: order,
      sortDescendingLabel: l10n.modListOrderDesc,
      sortAscendingLabel: l10n.modListOrderAsc,
      sortDescendingHint: l10n.modListOrderDescHint,
      sortAscendingHint: l10n.modListOrderAscHint,
      onSortOrderChanged: (desc) {
        if (desc != order) _toggleOrder();
      },
      options: [
        for (final option in sortMenu)
          CuSelectOption(
            value: option.key,
            label: sortLabelOf(option),
            icon: sortIconOf(option.key),
          ),
      ],
      onChanged: _setSort,
    );

    final viewSwitch = CuViewModeSwitch(
      mode: _viewMode,
      onChanged: _setViewMode,
    );

    final typeGroup = MultiCheckGroup<String>(
      size: CuCheckboxSize.compact,
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      selectedValues: modTypeSet.isEmpty ? const {''} : modTypeSet,
      onChanged: _setTypes,
      options: [
        MultiCheckOption(value: '', label: l10n.modListAllTypes),
        //TODO 接入CopperLoader后打开
        if (kDebugMode)
          const MultiCheckOption(
            value: 'copper',
            label: 'Copper',
            icon: CuIcons.copperLoader,
          ),
        const MultiCheckOption(
          value: 'java',
          label: 'Java',
          icon: CuIcons.java,
        ),
        const MultiCheckOption(
          value: 'js',
          label: 'JavaScript',
          icon: CuIcons.javascript,
        ),
        const MultiCheckOption(
          value: 'json',
          label: 'Json',
          icon: CuIcons.json,
        ),
      ],
    );

    final typeChips = Wrap(
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        typeGroup,
        if (_hasActiveFilters)
          CuButton(
            label: l10n.commonReset,
            icon: CuIcons.refresh,
            kind: CuButtonKind.quiet,
            size: CuButtonSize.compact,
            onTap: _resetFilters,
          ),
      ],
    );

    if (wideToolbar) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: searchField),
              sortSelect,
              viewSwitch,
            ],
          ),
          Row(
            spacing: AppSpacing.related,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              versionSelect,
              Expanded(child: typeChips),
            ],
          ),
        ],
      );
    }

    if (narrowToolbar) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          searchField,
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: versionSelect),
              Expanded(child: sortSelect),
            ],
          ),
          typeChips,
        ],
      );
    }

    // 中屏：搜索 + 视图切换占第一行，筛选与排序自然分两行排开，避免搜索框被挤扁
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(child: searchField),
            viewSwitch,
          ],
        ),
        Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            versionSelect,
            sortSelect,
            typeChips,
          ],
        ),
      ],
    );
  }

  static const _kWarningSettingKey =
      'warning bar of mod page of download page enable';

  /// 国内访问 GitHub 受限的提示条（可关闭并持久化）
  Widget _buildWarningBar() {
    final visible =
        config.setting.getCustomSetting(_kWarningSettingKey, true) != false;
    return CuExpand(
      expanded: visible,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.related),
        child: CuNotice(
          tone: CuNoticeTone.note,
          text: AppLocalizations.of(context).modListMirrorNotice,
          action: CuButton(
            label: AppLocalizations.of(context).commonOpenSettings,
            icon: CuIcons.openInNew,
            kind: CuButtonKind.quiet,
            size: CuButtonSize.compact,
            onTap: () => Navigator.pushNamed(context, otherSettingPageRouteKey),
          ),
          onClose: () {
            config.setting.customSetting[_kWarningSettingKey] = false;
            config.save();
            setState(() {});
          },
        ),
      ),
    );
  }

  /// 模组集合：错峰入场 + 卡片 / 列表双视图 + 骨架 / 空态 / 错误态 + 翻页
  ///
  /// [rows] 是 build 前算好的筛选排序结果；这里只做分页与渲染，不再重算
  Widget _buildModStage({
    required bool compact,
    required double availableWidth,
    required List<ModOfficialListEntry> rows,
  }) {
    return FutureBuilder<bool>(
      future: _metasFuture,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        final failed =
            snapshot.hasError ||
            (snapshot.connectionState == ConnectionState.done &&
                snapshot.data != true);

        // 只有「真没数据」时才进入加载 / 错误态；刷新时保留旧列表不闪
        final isLoading = modMetas.isEmpty && waiting;
        final isHardError =
            (!isLoading && modMetas.isEmpty) ||
            (failed && rows.isEmpty && !waiting);

        final endIndex = (isLoading || isHardError)
            ? 0
            : (rows.length ~/ _perPage + (rows.length % _perPage == 0 ? 0 : 1));
        final begin = (index - 1) * _perPage;
        final end = rows.length < index * _perPage
            ? rows.length
            : index * _perPage;
        final pageRows = (isLoading || isHardError || begin >= rows.length)
            ? const <ModOfficialListEntry>[]
            : rows.sublist(begin, end);

        final effectiveMode = _viewMode;
        final typeKey = (modTypeSet.toList()..sort()).join(',');
        final phase = isLoading
            ? 'loading'
            : isHardError
            ? 'error'
            : 'ready';

        final showFallbackNotice = failed && !isHardError && !isLoading;
        final warningVisible =
            config.setting.getCustomSetting(_kWarningSettingKey, true) != false;
        final noticeSlot = warningVisible ? 3 : 2;
        final collectionSlotOffset = noticeSlot + (showFallbackNotice ? 1 : 0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            if (showFallbackNotice)
              _sectionEnter(
                noticeSlot,
                CuNotice(
                  tone: CuNoticeTone.warning,
                  icon: CuIcons.cloudOff,
                  text: AppLocalizations.of(context).modListCachedFallback,
                  action: CuButton(
                    label: AppLocalizations.of(context).commonRetry,
                    icon: CuIcons.refresh,
                    kind: CuButtonKind.quiet,
                    size: CuButtonSize.compact,
                    onTap: _refreshList,
                  ),
                ),
              ),
            CuCollectionView<ModOfficialListEntry>(
              items: pageRows,
              mode: effectiveMode,
              loading: isLoading,
              cardMinWidth: 290,
              maxColumns: 3,
              stageKey: ValueKey(
                'mod-view-${effectiveMode.name}-$phase-$sort-$order-$version-$typeKey-p$index',
              ),
              stageDirection: _stageDirection,
              parentSlotOffset: collectionSlotOffset,
              header: (!isLoading && !isHardError)
                  ? _buildCollectionHeader(
                      compact: compact,
                      availableWidth: availableWidth,
                      filteredCount: rows.length,
                      endIndex: endIndex,
                    )
                  : null,
              skeletonBuilder: (context, mode, _) => mode == CuCollectionViewMode.list
                  ? _buildLoadingContent()
                  : _buildLoadingState(),
              empty: isHardError
                  ? _buildErrorStateContent()
                  : CuEmptyState(
                      icon: CuIcons.searchOff,
                      title: AppLocalizations.of(context).modListEmptyTitle,
                      message: AppLocalizations.of(context).modListEmptyMsg,
                      action: CuButton(
                        kind: CuButtonKind.plain,
                        label: AppLocalizations.of(context).commonClearFilters,
                        icon: CuIcons.filterOff,
                        onTap: _resetFilters,
                      ),
                    ),
              rowBuilder: (context, mod, rowIndex) => KeyedSubtree(
                key: ValueKey('mod-row-${mod.repo}'),
                child: _buildModRow(mod: mod, compact: compact),
              ),
              cardBuilder: (context, mod, cardIndex) => KeyedSubtree(
                key: ValueKey('mod-card-${mod.repo}'),
                child: _buildModCard(mod: mod, compact: compact),
              ),
            ),
            if (!isLoading && !isHardError && endIndex > 1)
              _sectionEnter(
                collectionSlotOffset + 1,
                _buildPager(
                  index: index,
                  endIndex: endIndex,
                  showEdgeButtons: true,
                  mainAxisSize: MainAxisSize.max,
                ),
              ),
          ],
        );
      },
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
      key: const ValueKey('mod-view-loading'),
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

  Widget _buildErrorStateContent() {
    return CuErrorState(
      title: AppLocalizations.of(context).modListFetchFailedTitle,
      message: AppLocalizations.of(context).modListFetchFailedMsg,
      action: CuButton(
        label: AppLocalizations.of(context).commonRetry,
        icon: CuIcons.refresh,
        onTap: _refreshList,
      ),
    );
  }


  /// 集合顶栏：左侧数量统计 + 右上角换页器（列表模式嵌在卡头内，卡片模式平铺在网格上方）
  Widget _buildCollectionHeader({
    required bool compact,
    required double availableWidth,
    required int filteredCount,
    required int endIndex,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard = _viewMode == CuCollectionViewMode.list;
    final showPager = endIndex > 1;
    // 无换页器且宽屏时显示说明行；有换页器时右上角留给换页器避免挤压
    final showHint = !showPager && !compact && availableWidth >= 900;

    return Padding(
      padding: inListCard
          ? EdgeInsets.symmetric(
              horizontal: AppSpacing.section,
              vertical: showPager ? AppSpacing.related : AppSpacing.group,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.inline,
              vertical: AppSpacing.inline,
            ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Text(
            AppLocalizations.of(context).modListSectionTitle,
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context).modListSectionStats(filteredCount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showPager)
            _buildPager(
              index: index,
              endIndex: endIndex,
              showEdgeButtons: false,
              mainAxisSize: MainAxisSize.min,
              layout: CuPagerLayout.leadingIndicator,
            )
          else if (showHint)
            Flexible(
              child: Text(
                (Platform.isAndroid || Platform.isIOS)
                    ? AppLocalizations.of(context).modListClickHintTouch
                    : AppLocalizations.of(context).modListClickHintDesktop,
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

  /// 列表行：图标 + 名称 / 类型标签 + 作者与简介 + 星星 / 更新时间
  Widget _buildModRow({
    required ModOfficialListEntry mod,
    required bool compact,
  }) {
    ModViewPage.debugRowBuilds++;
    final textTheme = Theme.of(context).textTheme;
    final type = _modTypeOf(mod);

    return CuListTile(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.related,
      ),
      leading: _ModIconTile(mod: mod, size: AppControlHeight.standard),
      title: Row(
        spacing: AppSpacing.tight,
        children: [
          Flexible(
            child: Text(
              removeColorTags(mod.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _buildTypeBadge(type),
          if (_isModInstalled(mod))
            CuBadge(
              label: AppLocalizations.of(context).commonDownloaded,
              tone: CuBadgeTone.success,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.inline,
        children: [
          Text(
            '${generalizeText(mod.author)} · ${removeColorTags(removeNewlines(mod.description))}',
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.inline,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildMetaText(CuIcons.star, '${mod.stars}'),
              _buildMetaText(
                CuIcons.history,
                AppLocalizations.of(context).commonUpdatedAgo(timeSince(mod.lastUpdated)),
              ),
              ?_downloadCountMeta(mod),
              if (_versionSupportLabel(mod) case final versionLabel
                  when versionLabel.isNotEmpty)
                _buildMetaText(
                  CuIcons.versionRange,
                  versionLabel,
                  color: _versionMetaColor(mod),
                ),
            ],
          ),
        ],
      ),
      onTap: () => _openDownloadPage(mod),
    );
  }

  /// 卡片视图：图标与名称 / 类型 + 简介 + 元信息与查看按钮
  Widget _buildModCard({
    required ModOfficialListEntry mod,
    required bool compact,
  }) {
    ModViewPage.debugRowBuilds++;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final type = _modTypeOf(mod);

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
        onTap: () => _openDownloadPage(mod),
        borderRadius: AppRadius.panelShape,
        padding: const EdgeInsets.all(AppSpacing.group),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ModIconTile(mod: mod, size: 40),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.inline,
                    children: [
                      Text(
                        removeColorTags(mod.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        generalizeText(mod.author),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.inline,
                  children: [
                    if (_isModInstalled(mod))
                      CuBadge(
                        label: AppLocalizations.of(context).commonDownloaded,
                        tone: CuBadgeTone.success,
                      ),
                    _buildTypeBadge(type),
                  ],
                ),
              ],
            ),
            Text(
              removeColorTags(removeNewlines(mod.description)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
            Row(
              spacing: AppSpacing.related,
              children: [
                _buildMetaText(CuIcons.star, '${mod.stars}'),
                ?_downloadCountMeta(mod),
                Expanded(
                  child: _versionSupportLabel(mod, maxSegments: 1).isEmpty
                      ? const SizedBox.shrink()
                      : _buildMetaText(
                          CuIcons.versionRange,
                          _versionSupportLabel(mod, maxSegments: 1),
                          flexible: true,
                          color: _versionMetaColor(mod),
                        ),
                ),

              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 翻页条：顶部精简版不含首末页按钮，底部完整版含首末页按钮
  Widget _buildPager({
    required int index,
    required int endIndex,
    bool showEdgeButtons = true,
    MainAxisSize mainAxisSize = MainAxisSize.max,
    CuPagerLayout layout = CuPagerLayout.centered,
  }) {
    return CuPager(
      page: index,
      totalPages: endIndex,
      showEdgeButtons: showEdgeButtons,
      mainAxisSize: mainAxisSize,
      layout: layout,
      onPageChanged: _move,
    );
  }

  Widget _buildTypeBadge(_ModType type) {
    final tone = switch (type) {
      _ModType.java => CuBadgeTone.accent,
      _ModType.javaScript => CuBadgeTone.note,
      _ModType.json => CuBadgeTone.neutral,
    };
    return CuBadge(label: type.label, tone: tone);
  }

  /// 行内小字元信息：图标 + 单行文本；[flexible] 时文本可省略（卡片底部窄空间用），
  /// [color] 用于「不兼容」时整条文字标红
  Widget _buildMetaText(
    IconData icon,
    String text, {
    bool flexible = false,
    Color? color,
  }) {
    final colors = AppColors.of(context);
    final effectiveColor = color ?? colors.itemHint;
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: effectiveColor);
    final label = flexible
        ? Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          )
        : Text(text, style: style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: effectiveColor),
        label,
      ],
    );
  }

  /// 版本文案：有适配区间显示大范围适配段（最小支持 - 最大支持，如 `135-160.7`），
  /// 无区间回落 `154+`；两样都没有返回空串（不显示）
  String _versionSupportLabel(
    ModOfficialListEntry mod, {
    int maxSegments = 2,
  }) {
    final ranges = mod.gameVersionRanges;
    if (ranges.isNotEmpty) {
      return formatGameVersionSpan(ranges);
    }
    return formatFallbackMinGameVersion(mod.minGameVersion);
  }

  /// 当前用于判断兼容性的目标游戏版本（真实版本字符串）；null 表示无法判断
  String? get _compatTargetVersion {
    final selected =
        ModViewPage.debugSelectedVersionOverride ??
        config.versionOptions.selectedVersion?.release;
    if (selected != null && selected.trim().isNotEmpty) return selected;
    if (version == -1 || version == -2) return null;
    return '$version';
  }

  /// 该模组在当前目标游戏版本下是否兼容；null = 无法判断
  bool? _versionSupportOf(ModOfficialListEntry mod) {
    final target = _compatTargetVersion;
    if (target == null) return null;
    final targetNumber = parseGameVersionNumber(target);
    final threshold = mod.hasJava
        ? ModVersionGate.instance.java.resultOf(targetNumber ?? 0)
        : ModVersionGate.instance.mod.resultOf(targetNumber ?? 0);
    return resolveGameVersionSupport(
      ranges: mod.gameVersionRanges,
      targetVersion: target,
      targetVersionNumber: targetNumber,
      legacyThreshold: threshold,
      minGameVersion: mod.minGameVersion,
    );
  }

  /// 不兼容时返回错误色（版本文案标红）；兼容 / 无法判断返回 null（保持中性色）
  Color? _versionMetaColor(ModOfficialListEntry mod) {
    return _versionSupportOf(mod) == false ? AppColors.of(context).error : null;
  }

  /// 下载量 meta：没有下载量或下载量为 0 时不显示
  Widget? _downloadCountMeta(ModOfficialListEntry mod) {
    final downloads = mod.totalDownloads;
    if (downloads == null || downloads <= 0) return null;
    return _buildMetaText(
      CuIcons.arrowDown,
      formatDownloadCount(downloads),
    );
  }

  _ModType _modTypeOf(ModOfficialListEntry mod) {
    if (mod.hasJava) return _ModType.java;
    if (mod.hasScripts) return _ModType.javaScript;
    return _ModType.json;
  }

  void _openDownloadPage(ModOfficialListEntry mod) {
    unawaited(
      Navigator.pushNamed(
        context,
        '/mod_view/download',
        arguments: {'mod': mod},
      ).then((_) {
        if (mounted) unawaited(_refreshInstalledMods());
      }),
    );
  }
}

/// 模组官方图标：圆角裁剪 + 描边；图标字节按 repo 缓存，筛选 / 换位不重发请求
class _ModIconTile extends StatelessWidget {
  const _ModIconTile({required this.mod, required this.size});

  final ModOfficialListEntry mod;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: _CachedModIcon(mod: mod, size: size),
    );
  }
}

/// 图标字节缓存：key 优先用数据索引的 iconHash，缺失时退 repo；
/// 命中后不再发网络请求（含筛选切换 / 换位）
class _ModIconBytesCache {
  static final Map<String, Future<Uint8List?>> _futures = {};

  /// 缓存键：数据索引给了内容 hash 就用 hash（换地址但内容不变也能命中），否则用 repo
  static String cacheKeyOf(ModOfficialListEntry mod) {
    final hash = mod.iconHash;
    return hash == null || hash.isEmpty ? mod.repo : hash;
  }

  @visibleForTesting
  static void seed(Map<String, Uint8List> iconsByKey) {
    for (final entry in iconsByKey.entries) {
      _futures[entry.key] = Future<Uint8List?>.value(entry.value);
    }
  }

  @visibleForTesting
  static void reset() => _futures.clear();

  static Future<Uint8List?> load(ModOfficialListEntry mod) {
    // 官方列表明确没有图标 / 已确认缺失：直接给占位，不发请求
    if (mod.iconMissingCache || mod.hasIcon == false) {
      mod.iconMissingCache = true;
      return Future<Uint8List?>.value();
    }
    final key = cacheKeyOf(mod);
    final cached = _futures[key];
    if (cached != null) return cached;
    final future = _fetch(mod);
    _futures[key] = future;
    return future;
  }

  static Future<Uint8List?> _fetch(ModOfficialListEntry mod) async {
    try {
      ModViewPage.debugIconRequests++;
      final res = await cio.get<Uint8List>(
        mod.officialIconUrl,
        headers: modDownloadHeaders,
        responseType: ResponseType.bytes,
      );
      final data = res.data;
      if (res.statusCode == 200 && data != null && data.isNotEmpty) {
        return data;
      }
      if (res.statusCode == 404) mod.iconMissingCache = true;
      return null;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) mod.iconMissingCache = true;
      return null;
    } catch (_) {
      return null;
    }
  }
}

class _CachedModIcon extends StatefulWidget {
  const _CachedModIcon({required this.mod, required this.size});

  final ModOfficialListEntry mod;
  final double size;

  @override
  State<_CachedModIcon> createState() => _CachedModIconState();
}

class _CachedModIconState extends State<_CachedModIcon> {
  late Future<Uint8List?> _future = _ModIconBytesCache.load(widget.mod);

  @override
  void didUpdateWidget(covariant _CachedModIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同一位置换成别的模组时，从缓存取新的（命中缓存不会发请求）
    if (_ModIconBytesCache.cacheKeyOf(oldWidget.mod) !=
        _ModIconBytesCache.cacheKeyOf(widget.mod)) {
      _future = _ModIconBytesCache.load(widget.mod);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fallback = Center(
      child: Icon(
        CuIcons.mod,
        size: widget.size * 0.5,
        color: colors.itemHint,
      ),
    );

    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) return fallback;
        return Image.memory(
          bytes,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }
}
