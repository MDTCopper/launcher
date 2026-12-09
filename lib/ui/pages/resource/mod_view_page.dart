import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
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
import 'package:flutter/material.dart';
import 'package:line_icons/line_icons.dart';
import 'package:path/path.dart' as p;
import 'package:string_similarity/string_similarity.dart';

import '../../../core/app_config.dart';
import '../../vars.dart';
import '../setting/setting.dart';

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

  /// 测试注入：预填官方列表与热度基线，避免用例里发真实网络请求
  @visibleForTesting
  static void debugSeedModsForTesting({
    required List<ModOfficialListEntry> mods,
    Map<String, ModOfficialListEntry> previous = const {},
  }) {
    _ModViewPageState.modMetas
      ..clear()
      ..addAll(mods);
    _ModViewPageState.previousModMetaMap
      ..clear()
      ..addAll(previous);
    _ModViewPageState.index = 1;
    _ModViewPageState.order = true;
    _ModViewPageState.sort = 'default';
    _ModViewPageState.searchString = '';
    _ModViewPageState.version = -1;
    _ModViewPageState.modTypeSet.clear();
  }

  /// 测试注入：预填模组图标字节，避免用例里发真实图标请求
  @visibleForTesting
  static void debugSeedIconBytesForTesting(Map<String, Uint8List> iconsByRepo) {
    _ModIconBytesCache.seed(iconsByRepo);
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
  static Map<String, ModOfficialListEntry> previousModMetaMap = {};
  static List<ModOfficialListEntry> modMetas = [];
  static int index = 1;
  static bool order = true;
  static String sort = 'default';

  /// 搜索串（翻页 / 切 tab 后仍保留）
  static String searchString = '';

  /// 不限版本 = -1，当前所选版本 = -2
  static int version = -1;

  static Set<String> modTypeSet = {};

  /// 每页条数
  static const int _perPage = 25;

  /// 视图模式（卡片 / 列表）持久化键
  static const String _viewModePageKey = PageViewModeKeys.resourceMods;

  /// 官方列表磁盘快照：复用数据索引缓存目录，TTL 内直接用快照
  static const Duration _snapshotMaxAge = Duration(hours: 6);
  static const String _snapshotFileName = 'mods_official_list.json';

  /// 游戏版本筛选项（CuSelect 选项值）
  static const List<int> _versionOptions = [-1, -2, 154, 147];

  late final TextEditingController searchTextController;

  late final ScrollController _controller;

  /// 列表拉取 Future：字段化，只在显式刷新时替换（build 里新建会让 resize 闪骨架）
  late Future<bool> _metasFuture;

  CuCollectionViewMode _viewMode = CuCollectionViewMode.list;

  /// 筛选结果缓存：key = 版本|类型|排序|方向|搜索词；切筛选命中就直接复用
  final Map<String, List<ModOfficialListEntry>> _rowCache = {};

  /// 显式刷新在途标记：避免连点刷新并发拉取
  bool _refreshing = false;

  bool _baselineLoading = false;

  @override
  void initState() {
    super.initState();
    ModViewPage.debugInitCount++;
    _viewMode = PageViewModeStore.read(
      _viewModePageKey,
      defaultMode: CuCollectionViewMode.list,
    );
    searchTextController = TextEditingController(text: searchString);
    _controller = ScrollController();

    if (version == -2 && config.versionOptions.selectedVersion == null) {
      version = -1;
    }

    _metasFuture = _fetchModMetas();
    //热度（上升榜）得有基线才算得出来，先把这条拉起来，别挡列表
    unawaited(_loadPreviousModMetaMap());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ===========================
  //        数据处理
  // ===========================

  void _move(int to) async {
    _controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.ease,
    );
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() {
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
  List<ModOfficialListEntry> _filterMods() {
    //version -2 = 跟随所选版本；一个版本都没选到时没有比较基准，按「不限版本」处理
    final double? v = switch (version) {
      -2 => double.tryParse(
        config.versionOptions.selectedVersion?.release
                .replaceFirst('v', '')
                .split('.')
                .first ??
            '',
      ),
      -1 => null,
      _ => version.toDouble(),
    };

    final minGameVersion = ModVersionGate.instance.mod.resultOf(v ?? 0);
    final minJavaGameVersion = ModVersionGate.instance.java.resultOf(v ?? 0);

    return [
      for (final mod in modMetas)
        if (_matchesFilters(
          mod,
          v: v,
          minGameVersion: minGameVersion,
          minJavaGameVersion: minJavaGameVersion,
        ))
          mod,
    ];
  }

  bool _matchesFilters(
    ModOfficialListEntry mod, {
    required double? v,
    required int minGameVersion,
    required int minJavaGameVersion,
  }) {
    final modMin = double.tryParse(mod.minGameVersion);
    final bool support;
    //不限版本 / 没选到版本，不过滤
    if (v == null) {
      support = true;
    } else if (modMin == null) {
      //官方列表里出现过读不成数字的 minGameVersion（例如 "157.1，"），按版本未知排除
      support = false;
    } else if (mod.hasJava) {
      support = modMin >= minJavaGameVersion && modMin <= v;
    } else {
      support = modMin >= minGameVersion && modMin <= v;
    }
    if (!support) return false;

    final type = mod.hasJava
        ? 'java'
        : mod.hasScripts
        ? 'js'
        : 'json';
    return modTypeSet.isEmpty || modTypeSet.contains(type);
  }

  /// 按当前排序方式算分并排序；分数先统一算一遍，避免比较器里反复算分
  List<ModOfficialListEntry> _sortMods(List<ModOfficialListEntry> input) {
    var starsWeight = 0.06;
    var matchWeight = 0.7;
    var updateWeight = 0.10;
    var randomWeight = 0.14;
    var hotWeight = 0.0;

    switch (sort) {
      case 'stars':
        starsWeight = 0.299;
        updateWeight = 0.001;
        randomWeight = 0.0;
        break;
      case 'updateTime':
        starsWeight = 0.001;
        updateWeight = 0.299;
        randomWeight = 0.0;
        break;
      case 'hot':
        starsWeight = 0.005;
        updateWeight = 0.035;
        randomWeight = 0.0;
        hotWeight = 0.26;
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

      double hot = mod.starsDifferenceCache == null
          ? 0.0
          : mod.starsDifferenceCache! / (mod.starsDifferenceCache! + 10);
      if (hotWeight != 0.0 && hot == 0.0) {
        final previousMeta = previousModMetaMap[mod.repo];
        if (previousMeta != null) {
          final starsD = mod.stars - previousMeta.stars;
          hot = starsD / (starsD + 20);
          mod.starsDifferenceCache = starsD;
        } else {
          //新模组奖励算法(?)
          if (timeD < 24 * 94) {
            hot = mod.stars / (mod.stars + 10);
            mod.starsDifferenceCache = mod.stars;
          } else {
            //长期(不更新+star不涨)惩罚
            hot = 0;
            mod.starsDifferenceCache = 0;
          }
        }
      }

      return stars * starsWeight +
          updateTime * updateWeight +
          match * matchWeight +
          random * randomWeight +
          hot * hotWeight;
    }

    final scored = [for (final mod in input) (mod, scoreOf(mod))];
    scored.sort((a, b) => a.$2.compareTo(b.$2));
    final rows = [for (final entry in scored) entry.$1];
    return order ? rows.reversed.toList() : rows;
  }

  /// 拉官方列表：TTL 内的磁盘快照直接命中；网络失败回退旧快照
  ///
  /// 只在首次加载 / 显式刷新时调用（结果 future 字段化保存），resize 不重新拉
  Future<bool> _fetchModMetas({bool forceRefresh = false}) async {
    ModViewPage.debugListFetchCalls++;
    if (!forceRefresh && modMetas.isNotEmpty) return true;

    if (!forceRefresh) {
      final snapshot = await _readSnapshot();
      if (snapshot != null && snapshot.isNotEmpty) {
        _applyMods(snapshot);
        return true;
      }
    }

    try {
      final content = await _fetchModListText();
      final list = _parseMods(content);
      if (list == null || list.isEmpty) throw Exception('官方列表内容为空或无法解析');
      _applyMods(list);
      await _writeSnapshot(content);
      return true;
    } catch (error) {
      //网络失败回退旧快照，至少让页面有缓存可看
      final stale = await _readSnapshot(ignoreAge: true);
      if (stale != null && stale.isNotEmpty) {
        _applyMods(stale);
        return true;
      }
      addLog(
        .warning,
        '模组列表获取失败：${removeNewlines('$error')}',
        tag: 'ModDownload',
      );
      rethrow;
    }
  }

  /// 真实网络拉取：最多重试 5 次；已有旧快照时首败即返回，不空等重试
  Future<String> _fetchModListText() async {
    Object? lastError;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        ModViewPage.debugNetworkListRequests++;
        final res = await cio.get(githubModMetaUrl);
        if (res.statusCode != 200) throw Exception('链接失败');
        return res.data;
      } catch (error) {
        lastError = error;
        if (attempt == 0 && await _hasStaleSnapshot()) rethrow;
        if (attempt < 4) await Future.delayed(const Duration(seconds: 1));
      }
    }
    throw lastError!;
  }

  /// 官方列表快照文件：复用数据索引缓存目录（与其它远端缓存同一处，带 TTL 判断）
  File _snapshotFile() =>
      File(p.join(AppPaths.dataIndexCache, _snapshotFileName));

  Future<bool> _hasStaleSnapshot() async {
    try {
      return await _snapshotFile().exists();
    } catch (_) {
      return false;
    }
  }

  Future<List<ModOfficialListEntry>?> _readSnapshot({
    bool ignoreAge = false,
  }) async {
    try {
      final file = _snapshotFile();
      if (!await file.exists()) return null;
      if (!ignoreAge) {
        final modified = (await file.stat()).modified;
        if (DateTime.now().difference(modified) > _snapshotMaxAge) return null;
      }
      return _parseMods(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSnapshot(String content) async {
    try {
      final file = _snapshotFile();
      await file.parent.create(recursive: true);
      final tempFile = File('${file.path}.$pid.tmp');
      await tempFile.writeAsString(content, flush: true);
      await tempFile.rename(file.path);
    } catch (error) {
      addLog(
        .warning,
        '写模组列表快照失败：${removeNewlines('$error')}',
        tag: 'ModDownload',
      );
    }
  }

  /// 解析官方列表 JSON；单条坏掉跳过，不拖垮整份列表
  List<ModOfficialListEntry>? _parseMods(String? content) {
    if (content == null || content.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(content);
      if (decoded is! List) return null;
      final list = <ModOfficialListEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          list.add(
            ModOfficialListEntry.fromJson(Map<String, dynamic>.from(item)),
          );
        } catch (_) {
          // 单条坏了跳过
        }
      }
      return list;
    } catch (_) {
      return null;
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

  /// 热度（上升榜）的基线：约 3 个月前的 mods.json
  ///
  /// 官方仓库没有 tag，走 GitHub 的相对时间 ref（见 `github3MonthsModMetaUrl` 的编码说明）；
  /// 失败只当没有基线，记一条日志就算了，绝不牵连列表本身
  Future<void> _loadPreviousModMetaMap() async {
    if (_baselineLoading || previousModMetaMap.isNotEmpty) return;
    _baselineLoading = true;
    try {
      final res = await cio.get(github3MonthsModMetaUrl);
      if (res.statusCode != 200) throw Exception('链接失败');
      final jsons = jsonDecode(res.data) as List<dynamic>;
      final list = jsons
          .map<ModOfficialListEntry>((it) => ModOfficialListEntry.fromJson(it))
          .toList();
      previousModMetaMap = {for (final it in list) it.repo: it};

      if (!mounted) return;
      //基线到手，热度的 star 差要重算
      setState(_rowCache.clear);
    } catch (e) {
      addLog(.warning, '模组热度基线取不到：${removeNewlines('$e')}', tag: 'ModDownload');
    } finally {
      _baselineLoading = false;
    }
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
  }

  /// 版本筛选（CuSelect）：不限 / 当前版本 / v154+ / v147+
  ///
  /// 筛选 + 排序在当前帧同步算好并写入结果缓存，build 只做缓存读取；
  /// 切到已算过的组合直接命中缓存
  void _setVersionFilter(int value) {
    if (value == version) return;
    if (value == -2 && config.versionOptions.selectedVersion == null) return;
    version = value;
    _rowsForFilters();
    setState(() {});
  }

  /// 探针用：按值切换版本筛选（等价于 UI 下拉选择）
  @visibleForTesting
  void debugSetVersionFilterForTesting(int value) => _setVersionFilter(value);

  void _setSort(String value) {
    if (value == sort) return;
    sort = value;
    _rowsForFilters();
    setState(() {});
  }

  void _toggleOrder() {
    order = !order;
    _rowsForFilters();
    setState(() {});
  }

  void _toggleType(String value) {
    if (value.isEmpty) {
      modTypeSet.clear();
    } else if (!modTypeSet.remove(value)) {
      modTypeSet.add(value);
    }
    _rowsForFilters();
    setState(() {});
  }

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() => _viewMode = mode);
    unawaited(PageViewModeStore.write(_viewModePageKey, mode));
  }

  void _resetFilters() {
    searchTextController.clear();
    searchString = '';
    sort = 'default';
    version = -1;
    modTypeSet.clear();
    _rowsForFilters();
    setState(() {});
  }

  bool get _hasActiveFilters =>
      searchString.isNotEmpty ||
      sort != 'default' ||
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
        final stackToolbar = narrow || constraints.maxWidth < 560;
        final pagePadding = narrow ? AppSpacing.group : AppSpacing.section;
        final availableWidth = constraints.maxWidth - pagePadding * 2;
        // 筛选结果在 build 前算一次（内部带结果缓存），统计 / 列表共用同一份
        final rows = _rowsForFilters();

        return CuListView(
          key: const PageStorageKey<String>('mod-view-scroll'),
          controller: _controller,
          padding: EdgeInsets.fromLTRB(
            pagePadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            _sectionEnter(0, _buildIdentityCard(compact: compact)),
            const SizedBox(height: AppSpacing.related),
            _sectionEnter(
              1,
              _buildStatsRow(
                compact: compact,
                availableWidth: availableWidth,
                visibleCount: rows.length,
              ),
            ),
            const SizedBox(height: AppSpacing.group),
            _sectionEnter(
              2,
              _buildToolbar(compact: compact, stackToolbar: stackToolbar),
            ),
            _buildWarningBar(),
            const SizedBox(height: AppSpacing.group),
            _buildModStage(
              compact: compact,
              availableWidth: availableWidth,
              rows: rows,
            ),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 顶部身份 / 数据来源卡：可点瓦片开菜单，底部统计行 + 刷新
  Widget _buildIdentityCard({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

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
                  LineIcons.puzzlePiece,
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
                            'Mindustry 模组列表',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const CuBadge(
                          label: 'GitHub 源',
                          tone: CuBadgeTone.accent,
                        ),
                      ],
                    ),
                    Text(
                      compact
                          ? 'Anuken/MindustryMods · 官方列表'
                          : 'Anuken/MindustryMods · GitHub 官方列表 · 点标题切换数据来源',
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
                Icons.keyboard_arrow_down_rounded,
                size: AppIconSize.item,
                color: colors.itemSecondary,
              ),
            ],
          ),
        ),
      ),
    );

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.zero,
      child: header,
    );
  }

  /// 统计行：模组总数 / 当前显示数 / 页码 + 刷新
  Widget _buildStatsRow({
    required bool compact,
    required double availableWidth,
    required int visibleCount,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showHint = !compact && availableWidth >= 900;

    return Row(
      spacing: AppSpacing.related,
      children: [
        Expanded(
          child: Text(
            '共 ${modMetas.length} 个模组 · 当前显示 $visibleCount 个'
            ' · 第 $index 页',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
          ),
        ),
        if (showHint)
          Flexible(
            child: Text(
              '单击查看版本与下载',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
          ),
        CuIconButton(
          icon: Icons.refresh_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '刷新模组列表',
          onTap: _refreshList,
        ),
      ],
    );
  }

  /// 打开数据来源菜单：窄屏走底部菜单，桌面走正下方上下文菜单
  void _openSourceMenu(BuildContext anchorContext) {
    final entries = <ContextMenuEntry>[
      const ContextMenuHeader('数据来源 · GitHub 官方模组列表'),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: Icons.refresh_rounded,
        label: '刷新模组列表',
        onSelected: _refreshList,
      ),
      ContextMenuAction(
        icon: Icons.tune_rounded,
        label: '前往设置调整 GitHub 镜像',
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

  /// 版本筛选（CuSelect）+ 类型多选 + 搜索 / 排序 / 视图切换工具栏
  Widget _buildToolbar({
    required bool compact,
    required bool stackToolbar,
  }) {
    final selectedVersion = config.versionOptions.selectedVersion;
    final effectiveVersion = version == -2 && selectedVersion == null
        ? -1
        : version;

    final versionSelect = CuSelect<int>(
      value: _versionOptions.contains(effectiveVersion) ? effectiveVersion : -1,
      expanded: stackToolbar,
      width: stackToolbar ? null : 184,
      hint: '游戏版本',
      options: [
        const CuSelectOption(
          value: -1,
          label: '不限版本',
          icon: Icons.layers_outlined,
        ),
        if (selectedVersion != null)
          CuSelectOption(
            value: -2,
            label: '当前版本 ${selectedVersion.release}',
            icon: Icons.play_circle_outline_rounded,
          ),
        const CuSelectOption(
          value: 154,
          label: 'v154 及以上',
          icon: Icons.memory_outlined,
        ),
        const CuSelectOption(
          value: 147,
          label: 'v147 及以上',
          icon: Icons.memory_outlined,
        ),
      ],
      onChanged: _setVersionFilter,
    );

    final searchField = CuSearchField(
      controller: searchTextController,
      hintText: compact ? '搜索模组…' : '搜索模组名称、作者或简介…',
      onChanged: (value) => searchString = value.trim(),
      onSubmitted: (_) => setState(() {}),
      onClear: () => setState(() {}),
    );

    final sortSelect = CuSelect<String>(
      value: sort,
      expanded: stackToolbar,
      width: stackToolbar ? null : 148,
      hint: '排序',
      options: const [
        CuSelectOption(value: 'default', label: '默认排序', icon: Icons.sort_rounded),
        CuSelectOption(value: 'stars', label: '星星', icon: Icons.star_outline_rounded),
        CuSelectOption(
          value: 'updateTime',
          label: '更新时间',
          icon: Icons.update_rounded,
        ),
        CuSelectOption(value: 'hot', label: '热度', icon: Icons.local_fire_department_outlined),
      ],
      onChanged: _setSort,
    );

    final orderButton = CuIconButton(
      icon: Icons.arrow_downward_rounded,
      hint: order ? '当前降序，点击升序' : '当前升序，点击降序',
      rotationTurns: order ? 0.0 : 0.5,
      onTap: _toggleOrder,
    );

    final viewSwitch = CuViewModeSwitch(
      mode: _viewMode,
      onChanged: _setViewMode,
    );

    final searchAction = CuIconButton(
      icon: Icons.search_rounded,
      size: AppControlHeight.standard,
      hint: '按关键词搜索模组',
      onTap: () => setState(() {}),
    );

    final resetAction = CuButton(
      label: '重置',
      icon: Icons.refresh_rounded,
      kind: CuButtonKind.quiet,
      size: CuButtonSize.compact,
      onTap: _hasActiveFilters ? _resetFilters : null,
      enabled: _hasActiveFilters,
    );

    final typeChips = Wrap(
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CuChip(
          label: '全部类型',
          selected: modTypeSet.isEmpty,
          onTap: modTypeSet.isEmpty ? null : () => _toggleType(''),
        ),
        //TODO 接入CopperLoader后打开
        if (kDebugMode)
          CuChip(
            label: 'Copper',
            icon: Icons.bolt_rounded,
            selected: modTypeSet.contains('copper'),
            onTap: () => _toggleType('copper'),
          ),
        for (final (value, label, icon) in [
          ('java', 'Java', Icons.coffee_outlined),
          ('js', 'JavaScript', LineIcons.javascriptJsSquare),
          ('json', 'Json', Icons.data_object),
        ])
          CuChip(
            label: label,
            icon: icon,
            selected: modTypeSet.contains(value),
            onTap: () => _toggleType(value),
          ),
      ],
    );

    final controlsRow = Row(
      spacing: AppSpacing.related,
      children: [
        Expanded(child: searchField),
        if (!stackToolbar) ...[sortSelect, orderButton, viewSwitch],
        searchAction,
        resetAction,
      ],
    );

    final filterRow = stackToolbar
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [versionSelect, typeChips],
          )
        : Row(
            spacing: AppSpacing.related,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 184, child: versionSelect),
              Expanded(child: typeChips),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        filterRow,
        if (stackToolbar) ...[
          searchField,
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: sortSelect),
              orderButton,
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.tight,
            children: [viewSwitch, searchAction, resetAction],
          ),
        ] else
          controlsRow,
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
          text: '国内访问github受限，可去设置调整github镜像策略',
          action: CuButton(
            label: '前往设置',
            icon: Icons.arrow_outward_outlined,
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

        // 只有「真没数据」时才给骨架 / 错误态；刷新时保留旧列表不闪
        if (modMetas.isEmpty && waiting) {
          return _buildLoadingState();
        }
        if (modMetas.isEmpty) {
          return _buildErrorState();
        }
        // 刷新失败但仍有旧数据：展示旧列表 + 轻提示
        if (failed && rows.isEmpty && waiting == false) {
          return _buildErrorState();
        }

        final endIndex =
            rows.length ~/ _perPage + (rows.length % _perPage == 0 ? 0 : 1);
        final begin = (index - 1) * _perPage;
        final end = rows.length < index * _perPage
            ? rows.length
            : index * _perPage;
        final pageRows = begin >= rows.length
            ? const <ModOfficialListEntry>[]
            : rows.sublist(begin, end);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            if (failed)
              CuNotice(
                tone: CuNoticeTone.warning,
                icon: Icons.cloud_off_outlined,
                text: '刷新失败，正在显示缓存的模组列表',
                action: CuButton(
                  label: '重试',
                  icon: Icons.refresh_rounded,
                  kind: CuButtonKind.quiet,
                  size: CuButtonSize.compact,
                  onTap: _refreshList,
                ),
              ),
            CuCollectionView<ModOfficialListEntry>(
              items: pageRows,
              mode: _viewMode,
              cardMinWidth: 290,
              maxColumns: 3,
              stageKey: ValueKey('mod-view-${_viewMode.name}'),
              stageDirection: StageDirection.vertical,
              parentSlotOffset: 3,
              header: _buildCollectionHeader(
                compact: compact,
                availableWidth: availableWidth,
              ),
              empty: CuEmptyState(
                icon: Icons.search_off_rounded,
                title: '没有找到任何模组',
                message: '换个关键词或调整版本 / 类型筛选试试',
                action: CuButton(
                  kind: CuButtonKind.plain,
                  label: '清空筛选',
                  icon: Icons.filter_alt_off_outlined,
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
            if (endIndex > 1)
              _buildPager(index: index, endIndex: endIndex),
          ],
        );
      },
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
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.page),
      child: const Center(child: DotMatrixLoading(size: 36)),
    );
  }

  Widget _buildErrorState() {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.page,
      ),
      child: CuErrorState(
        title: '模组列表获取失败',
        message: '检查网络或代理后重试；国内网络可到设置调整 GitHub 镜像策略',
        action: CuButton(
          label: '重试',
          icon: Icons.refresh_rounded,
          onTap: _refreshList,
        ),
      ),
    );
  }

  /// 集合顶栏：数量统计 + 交互提示（列表模式嵌在卡头内，卡片模式平铺在网格上方）
  Widget _buildCollectionHeader({
    required bool compact,
    required double availableWidth,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard =
        _viewMode == CuCollectionViewMode.list;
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
            '模组列表',
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              '共 ${modMetas.length} 个 · 第 $index 页',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showHint)
            Flexible(
              child: Text(
                '单击查看版本与下载',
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
              _buildMetaText(Icons.star_border_rounded, '${mod.stars}'),
              _buildMetaText(
                Icons.update_rounded,
                '更新于 ${timeSince(mod.lastUpdated)}',
              ),
              _buildMetaText(
                Icons.source_outlined,
                '最低 v${mod.minGameVersion}',
              ),
            ],
          ),
        ],
      ),
      trailing: CuButton(
        label: '查看',
        icon: Icons.arrow_forward_rounded,
        kind: CuButtonKind.plain,
        size: compact ? CuButtonSize.compact : CuButtonSize.standard,
        onTap: () => _openDownloadPage(mod),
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
                _buildTypeBadge(type),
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
                _buildMetaText(Icons.star_border_rounded, '${mod.stars}'),
                _buildMetaText(Icons.source_outlined, 'v${mod.minGameVersion}+'),
                const Spacer(),
                CuButton(
                  label: '查看',
                  icon: Icons.arrow_forward_rounded,
                  kind: CuButtonKind.plain,
                  size: CuButtonSize.compact,
                  onTap: () => _openDownloadPage(mod),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 翻页条：首页 / 上一页 / 页码 / 下一页 / 末页，样式统一走 CuIconButton
  Widget _buildPager({required int index, required int endIndex}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.tight,
      children: [
        CuIconButton(
          icon: Icons.keyboard_double_arrow_left_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '第一页',
          enabled: index > 1,
          onTap: index > 1 ? () => _move(1) : null,
        ),
        CuIconButton(
          icon: Icons.keyboard_arrow_left_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '上一页',
          enabled: index > 1,
          onTap: index > 1 ? () => _move(index - 1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
          child: Text(
            '第 $index / $endIndex 页',
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ),
        CuIconButton(
          icon: Icons.keyboard_arrow_right_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '下一页',
          enabled: index < endIndex,
          onTap: index < endIndex ? () => _move(index + 1) : null,
        ),
        CuIconButton(
          icon: Icons.keyboard_double_arrow_right_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '最后一页',
          enabled: index < endIndex,
          onTap: index < endIndex ? () => _move(endIndex) : null,
        ),
      ],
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

  Widget _buildMetaText(IconData icon, String text) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: colors.itemHint),
        Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  _ModType _modTypeOf(ModOfficialListEntry mod) {
    if (mod.hasJava) return _ModType.java;
    if (mod.hasScripts) return _ModType.javaScript;
    return _ModType.json;
  }

  void _openDownloadPage(ModOfficialListEntry mod) {
    Navigator.pushNamed(
      context,
      '/mod_view/download',
      arguments: {'mod': mod},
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

/// 图标字节缓存：key 用 repo；命中后不再发网络请求（含筛选切换 / 换位）
class _ModIconBytesCache {
  static final Map<String, Future<Uint8List?>> _futures = {};

  @visibleForTesting
  static void seed(Map<String, Uint8List> iconsByRepo) {
    for (final entry in iconsByRepo.entries) {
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
    final cached = _futures[mod.repo];
    if (cached != null) return cached;
    final future = _fetch(mod);
    _futures[mod.repo] = future;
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
    if (oldWidget.mod.repo != widget.mod.repo) {
      _future = _ModIconBytesCache.load(widget.mod);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fallback = Center(
      child: Icon(
        Icons.extension_outlined,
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
