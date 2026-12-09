import 'dart:async';
import 'dart:convert';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_list_snapshot.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_manifest.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/dialog/loader_picker_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/io/remote_data.dart';
import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_config.dart';
import '../../../core/app_constant.dart';
import '../../../domain/task_manager.dart';
import '../../../domain/tasks/mindustry_download_task.dart';

import '../../vars.dart';

/// 版本列表排序方式
enum _ReleaseSortMode {
  latest('最新发布'),
  buildAsc('版本号'),
  name('名称');

  const _ReleaseSortMode(this.label);

  final String label;
}

/// 一个大版本的筛选项：标签、条数与版本区间（随列表数据重算并缓存）
typedef _MajorFilter = ({
  MindustryMajorVersion major,
  int count,
  String range,
});

/// Mindustry 游戏本体下载页：按「集合浏览 / 管理页」模板排布
///
/// 页面只负责头部块（身份卡 / 最新版快捷下载 / 统计 / 工具栏）与一个
/// **惰性版本列表**：`CuListView.builder` 逐行构建，卡片与列表两种视图都
/// 只构建首屏；筛选结果、分类计数与统计文案缓存在字段里，切分类 / 排序 /
/// 搜索只重算缓存，不重播整页入场，也不重建全部条目
class MindustryDownloadPage extends StatefulWidget {
  const MindustryDownloadPage({super.key});

  /// 仅供测试：让列表停在载入态，用于渲染骨架样张
  @visibleForTesting
  static bool debugForceLoading = false;

  /// 仅供测试：版本列表的真实加载次数（resize / 切分类不应增加）
  @visibleForTesting
  static int debugFetchCount = 0;

  /// 仅供测试：版本条目（卡片 / 行）的构建次数（证明惰性构建生效）
  @visibleForTesting
  static int debugEntryBuildCount = 0;

  /// 仅供测试：载入骨架的键（resize 探针据此断言没有骨架闪现）
  static const Key skeletonKey = ValueKey('mindustry-skeleton');

  /// 仅供测试：塞入版本列表并标记来源，避免用例发起真实网络请求
  @visibleForTesting
  static void debugSeed({
    required List<MindustryRelease> versions,
    MindustryRelease? latestBeta,
  }) {
    _MindustryDownloadPageState._versionList
      ..clear()
      ..addAll(versions);
    _MindustryDownloadPageState._latestBeta = latestBeta;
    _MindustryDownloadPageState._versionListSource =
        config.setting.downloadOptions.bodySource;
  }

  /// 仅供测试：清空静态缓存、计数器与强制载入标记
  @visibleForTesting
  static void debugReset() {
    _MindustryDownloadPageState._versionList.clear();
    _MindustryDownloadPageState._latestBeta = null;
    _MindustryDownloadPageState._versionListSource = null;
    debugForceLoading = false;
    debugFetchCount = 0;
    debugEntryBuildCount = 0;
  }

  @override
  State<StatefulWidget> createState() => _MindustryDownloadPageState();
}

class _MindustryDownloadPageState extends State<MindustryDownloadPage> {
  static final List<MindustryRelease> _versionList = [];

  /// 最新 be；拿不到（网络 / 限流）时为 null，页面不显示该入口
  static MindustryRelease? _latestBeta;

  /// 当前这份列表是按哪个来源策略拉的：设置里改了策略就得重拉
  static BodySourceStrategy? _versionListSource;

  /// 视图模式的持久化键（沿用 `customSetting`，不新增 schema）
  static const String _viewModeKey = 'mindustry_download';

  /// 宽屏分类侧栏宽度
  static const double _wideRailWidth = 204;

  /// 工具栏控件统一高度：与 CuSegment / CuSearchField 默认 40 对齐
  static const double _toolbarControlHeight = 40.0;

  /// 卡片模式单卡高度：与骨架同高，载入完成不跳动
  static const double _cardHeight = 124;

  /// 列表模式单行高度估值（骨架与真实行同高）
  static const double _listRowHeight = 60;

  /// 集合内容区挂接外层路由舞台的起始槽位
  static const int _firstEntrySlot = 4;

  /// 是否还在拉版本列表：统计行据此显示载入文案（与骨架态同一判定）
  bool _loading = true;

  /// 列表是否拉取失败（失败态给重试；空态由筛选结果判定）
  bool _failed = false;

  /// 载入代号：连续刷新时只认最后一次回包
  int _loadGeneration = 0;

  final TextEditingController _searchController = TextEditingController();

  /// 分类：0 全部 / 1..n 对应 [_categories] 的下标
  int _category = 0;

  _ReleaseSortMode _sortMode = _ReleaseSortMode.latest;
  CuCollectionViewMode _viewMode = CuCollectionViewMode.cards;
  String _searchQuery = '';

  /// 分类筛选缓存（条数与区间）：只在数据 / 分类变化时重算
  List<_MajorFilter> _categories = const [];

  /// 当前筛选 + 排序后的可见版本：只在数据 / 分类 / 排序 / 搜索变化时重算
  List<MindustryRelease> _visible = const [];

  /// 统计行文案（含当前分类的区间）：与 [_visible] 同一次重算
  String _statsLine = '';

  /// 数据域切换代号；分类 / 排序 / 清空筛选时自增以驱动中层舞台过渡
  int _dataEpoch = 0;

  /// 中层数据舞台的空间大方向指挥
  StageDirection _dataDirection = StageDirection.none;

  @override
  void initState() {
    super.initState();
    _viewMode = PageViewModeStore.read(
      _viewModeKey,
      defaultMode: CuCollectionViewMode.cards,
    );
    _searchController.addListener(_onSearchChanged);
    unawaited(_loadVersionAssets());
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  // ── 数据 ──

  /// 加载一次版本列表并把结果落进缓存；连续刷新用代号丢弃旧回包
  Future<void> _loadVersionAssets() async {
    final generation = ++_loadGeneration;
    bool ok;
    try {
      ok = await _fetchVersionAssets();
    } catch (error) {
      addLogAndPrint(
        .warning,
        '版本列表加载失败：${removeNewlines('$error')}',
        tag: 'MindustryDownload',
      );
      ok = false;
    }
    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _loading = false;
      _failed = !ok;
      _recomputeFilters();
    });
  }

  /// 版本列表：来源策略决定列表从哪来，保证列出来的版本都下得动
  ///
  /// - 只用国内源：只列国内源有的版本 —— 不合快照，快照里的老版本（v125.1 及以下）
  ///   国内源没有，列出来选中也是没有可用下载来源
  /// - 只用官方源：完全不碰国内主机，列表走官方 API，失败退快照
  /// - 优先两档：国内 manifest 优先，失败退官方 API，再与快照合并补老版本
  Future<bool> _fetchVersionAssets() async {
    MindustryDownloadPage.debugFetchCount++;
    if (MindustryDownloadPage.debugForceLoading) {
      return Completer<bool>().future;
    }
    final bodySource = config.setting.downloadOptions.bodySource;

    //列表是按来源策略拉的：策略没变、列表还在，就直接用缓存
    if (_versionList.isNotEmpty && _versionListSource == bodySource) {
      return true;
    }
    _versionList.clear();
    _latestBeta = null;
    _versionListSource = bodySource;

    final snapshot = MindustryReleaseListSnapshot.parse(
      await RemoteData.load(mindustryVersionsFile),
    );
    final isDomesticOnly = bodySource == BodySourceStrategy.domesticOnly;

    List<MindustryRelease> latest;
    if (isDomesticOnly) {
      try {
        latest = await _fetchManifestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        latest = const [];
      }
      _versionList
        ..clear()
        ..addAll(latest);
    } else if (bodySource == BodySourceStrategy.githubOnly) {
      try {
        latest = await _fetchLatestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '获取最新版本列表失败，只列快照里的版本：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        latest = const [];
      }
      _versionList
        ..clear()
        ..addAll(MindustryReleaseListSnapshot.merge(snapshot, latest));
    } else {
      try {
        latest = await _fetchManifestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到，退 GitHub API：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        try {
          latest = await _fetchLatestReleases();
        } catch (e) {
          addLogAndPrint(
            .warning,
            '获取最新版本列表失败，只列快照里的版本：${removeNewlines('$e')}',
            tag: 'MindustryDownload',
          );
          latest = const [];
        }
      }
      _versionList
        ..clear()
        ..addAll(MindustryReleaseListSnapshot.merge(snapshot, latest));
    }

    //be 的 build 太多，只取最新一条，其余走「下载指定 build」；
    //国内 manifest 里没有 BE，只用国内源时这段整个不显示
    if (isDomesticOnly) {
      _latestBeta = null;
    } else {
      try {
        _latestBeta = await _fetchLatestBeta();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '获取最新 be 版本失败：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        _latestBeta = null;
      }
    }
    return _versionList.isNotEmpty;
  }

  /// 取国内源的版本清单（一次拿全量，本体地址也直接指向它）
  Future<List<MindustryRelease>> _fetchManifestReleases() async {
    final response = await cio.get<String>(
      mindustryManifestUrl,
      responseType: ResponseType.plain,
    );
    return parseMindustryManifest(response.data ?? '');
  }

  /// 取官方最新一页 release（一页 100 条，够覆盖新版本）
  Future<List<MindustryRelease>> _fetchLatestReleases() async {
    final releases = await _fetchReleaseArray(
      '$githubMindustryUrl?per_page=$mindustryVersionPageSize',
    );
    return [
      for (final release in releases)
        MindustryRelease.fromGithubJson(release as Map<String, dynamic>),
    ];
  }

  Future<MindustryRelease> _fetchLatestBeta() async {
    final releases = await _fetchReleaseArray('$githubBeUrl?per_page=1');
    return MindustryRelease.fromGithubJson(
      releases.first as Map<String, dynamic>,
    );
  }

  /// 取 release 数组，防御式解析
  ///
  /// 不能直接用 `cio.get<List<dynamic>>`：dio 只在响应 content-type 是 JSON 时
  /// 才 `jsonDecode`，而镜像节点回包有时带非 json 的 content-type（或直接是 HTML
  /// 错误页）——此时 data 是 String，强转就会抛
  /// `type 'String' is not a subtype of type 'List<dynamic>?'`；这里拿原始串自己
  /// 解析，内容不对抛清晰错误（调用方回退快照）
  Future<List<dynamic>> _fetchReleaseArray(String url) async {
    final response = await cio.get<String>(
      url,
      headers: gameDownloadHeaders,
      responseType: ResponseType.plain,
    );
    final raw = response.data ?? '';

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw FormatException('release 响应不是 JSON：${_preview(raw)}');
    }
    if (decoded is! List) {
      throw FormatException('release 响应不是 JSON 数组：${_preview(raw)}');
    }
    return decoded;
  }

  /// 异常信息里的响应预览：压成一行并截断，别把整页 HTML 打进日志
  static String _preview(String raw) {
    final text = removeNewlines(raw);
    return text.length <= 120 ? text : '${text.substring(0, 120)}…';
  }

  /// 重算分类缓存、可见列表与统计文案（数据 / 分类 / 排序 / 搜索变化时调用）
  void _recomputeFilters() {
    final categories = <_MajorFilter>[];
    for (final major in MindustryMajorVersion.values) {
      final versions = <MindustryRelease>[
        for (final release in _versionList)
          if (release.assets.isNotEmpty && release.major == major) release,
      ];
      if (versions.isEmpty) continue;
      categories.add((
        major: major,
        count: versions.length,
        range: _rangeSummaryOf(major, versions),
      ));
    }
    _categories = categories;
    if (_category > categories.length) _category = 0;

    final selected = _selectedMajor();
    final query = _searchQuery.toLowerCase();
    final visible = <MindustryRelease>[
      ..._versionList,
      ?_latestBeta,
    ].where((release) {
      if (release.assets.isEmpty) return false;
      if (selected != null && release.major != selected) return false;
      if (query.isEmpty) return true;
      return release.name.toLowerCase().contains(query) ||
          release.tag.toLowerCase().contains(query);
    }).toList();
    visible.sort(_compareReleases);
    _visible = visible;
    _statsLine = _buildStatsLine();
  }

  /// 当前分类选中的大版本；「全部」为 null
  MindustryMajorVersion? _selectedMajor() {
    if (_category <= 0 || _category > _categories.length) return null;
    return _categories[_category - 1].major;
  }

  /// 最新正式版：列表第一项（列表本身已按新到旧排）
  MindustryRelease? _latestRelease() =>
      _versionList.isEmpty ? null : _versionList.first;

  /// 全部条目数：正式版列表 + 一条最新 BE 预览
  int _totalVersionCount() =>
      _versionList.length + (_latestBeta == null ? 0 : 1);

  int _compareReleases(MindustryRelease a, MindustryRelease b) {
    return switch (_sortMode) {
      _ReleaseSortMode.latest => (b.buildNumber ?? 0).compareTo(
        a.buildNumber ?? 0,
      ),
      _ReleaseSortMode.buildAsc => (a.buildNumber ?? 0).compareTo(
        b.buildNumber ?? 0,
      ),
      _ReleaseSortMode.name => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    };
  }

  /// 分段说明：区间上界取**实际列出来的最后那个版本**
  ///
  /// 不拿下一档的起点当上界——那个版本属于下一档（v4 的上界是 v96，不是 v97）
  String _rangeSummaryOf(
    MindustryMajorVersion major,
    List<MindustryRelease> versions,
  ) {
    final minBuild = major.minBuild;
    if (major.maxBuild == null) return 'v${_trimBuild(minBuild)}+';

    var lastBuild = minBuild;
    for (final version in versions) {
      final build = version.buildNumber;
      if (build != null && build > lastBuild) lastBuild = build;
    }
    return 'v${_trimBuild(minBuild)} ~ v${_trimBuild(lastBuild)}';
  }

  /// build 号去掉多余的小数位（41.0 → 41、104.6 原样）
  String _trimBuild(double build) => build == build.roundToDouble()
      ? build.toInt().toString()
      : build.toString();

  /// 版本发布日期：只取日期部分，空值给占位
  String _releaseDate(MindustryRelease release) {
    final date = release.releaseDate.split('T').first;
    return date.isEmpty ? '日期未知' : date;
  }

  /// 列表行的副标题：大版本 · 日期 · 来源标签
  String _releaseSubtitle(MindustryRelease release) {
    final parts = [
      release.major.label,
      _releaseDate(release),
      if (release.isBe) '测试 BE',
    ];
    return parts.join(' · ');
  }

  /// 当前来源策略的一句话说明
  String _bodySourceLabel() {
    return switch (config.setting.downloadOptions.bodySource) {
      BodySourceStrategy.domesticFirst => '来源：优先国内源',
      BodySourceStrategy.githubFirst => '来源：优先官方源',
      BodySourceStrategy.domesticOnly => '来源：只用国内源',
      BodySourceStrategy.githubOnly => '来源：只用官方源',
    };
  }

  /// 统计行文案：全部时给总数 + 最新，分类时给该版本区间的条数与区间
  String _buildStatsLine() {
    final total = _totalVersionCount();
    if (_category == 0) {
      final latest = _latestRelease();
      return latest == null
          ? '共 $total 个版本'
          : '共 $total 个版本 · 最新 ${latest.name}';
    }
    final filter = _categories[_category - 1];
    return '${filter.major.label} · ${filter.count} 个版本 · ${filter.range}';
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _searchQuery) return;
    setState(() {
      _searchQuery = next;
      _recomputeFilters();
    });
  }

  void _setCategory(int index) {
    if (index == _category) return;
    final forward = index > _category;
    setState(() {
      _category = index;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  void _setSortMode(_ReleaseSortMode mode) {
    if (mode == _sortMode) return;
    setState(() {
      _sortMode = mode;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() => _viewMode = mode);
    unawaited(PageViewModeStore.write(_viewModeKey, mode));
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _category = 0;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  /// 手动刷新：清掉内存里的列表、be 与缓存，重新拉一遍
  void _refreshVersions() {
    setState(() {
      _versionList.clear();
      _latestBeta = null;
      _category = 0;
      _categories = const [];
      _visible = const [];
      _statsLine = '';
      _loading = true;
      _failed = false;
      _loadVersionAssets();
    });
  }

  Future<void> _copyTag(MindustryRelease release) async {
    await Clipboard.setData(ClipboardData(text: release.tag));
    if (!mounted) return;
    showToast(
      context: context,
      text: '已复制 ${release.tag}',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
  }

  Future<void> _buildDownloadPopup(MindustryRelease mindustry) async {
    final state = _DownloadMindustryState(mindustry);
    try {
      await CuDialog.showPanel<void>(
        context,
        title: '下载 ${mindustry.name}',
        icon: Icons.file_download_outlined,
        maxWidth: 460,
        builder: (dialogContext) => _DownloadMindustryBody(
          dialogContext: dialogContext,
          state: state,
        ),
        footerBuilder: (dialogContext) => _DownloadMindustryFooter(
          dialogContext: dialogContext,
          state: state,
        ),
      );
    } finally {
      state.dispose();
    }
  }

  /// 输入 build 号下载 be：先查 release，拿到元数据再走统一的下载弹窗
  Future<void> _openBeBuildDownload() async {
    final state = _BeBuildState();
    final MindustryRelease? mindustryMeta;
    try {
      mindustryMeta = await CuDialog.showPanel<MindustryRelease>(
        context,
        title: '下载指定 BE 版本',
        icon: Icons.manage_search_rounded,
        maxWidth: 420,
        builder: (dialogContext) =>
            _BeBuildBody(dialogContext: dialogContext, state: state),
        footerBuilder: (dialogContext) =>
            _BeBuildFooter(dialogContext: dialogContext, state: state),
      );
    } finally {
      state.dispose();
    }
    if (mindustryMeta == null || !mounted) return;
    await _buildDownloadPopup(mindustryMeta);
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    //设置里改了来源策略就重拉列表：页面可能还留在路由栈里，不会重跑 initState
    if (_versionListSource != config.setting.downloadOptions.bodySource) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshVersions();
      });
    }

    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

  /// 页面正文：宽屏把分类侧栏与主滚动区拼成一行；窄屏 / 标准档只有主滚动区
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideCategoryRail() else const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
    );
  }

  /// 宽屏分类侧栏：整块包在一张卡里，标题行放刷新，底部分类操作沉底
  Widget _buildWideCategoryRail() {
    final colors = AppColors.of(context);
    final railWidth = _wideRailWidth - AppSpacing.related;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        width: railWidth,
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppRadius.panelShape,
          border: Border(
            left: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            top: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            bottom: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VersionSectionHeader(
              title: '版本分类',
              trailing: [
                CuIconButton.compact(
                  icon: Icons.refresh_rounded,
                  hint: '刷新版本列表',
                  onTap: _refreshVersions,
                ),
              ],
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.section,
                AppSpacing.related,
                AppSpacing.related,
                AppSpacing.tight,
              ),
            ),
            Expanded(
              child: PageNavigationRail(
                collapse: false,
                width: railWidth,
                items: _buildCategoryTiles(),
                itemsAtBottom: _buildRailActions(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 侧栏分类条目：全部 + 有版本的大版本（条数取缓存）
  List<Widget> _buildCategoryTiles() {
    return [
      NavigationTile(
        icon: const Icon(Icons.apps, size: AppIconSize.item),
        content: '全部',
        lable: '${_totalVersionCount()} 个版本',
        hint: '全部版本（${_totalVersionCount()}）',
        selected: _category == 0,
        onTap: () => _setCategory(0),
      ),
      for (var i = 0; i < _categories.length; i++)
        NavigationTile(
          icon: const Icon(Icons.layers_outlined, size: AppIconSize.item),
          content: _categories[i].major.label,
          lable: '${_categories[i].count} 个版本',
          hint: '${_categories[i].major.label}（${_categories[i].count}）',
          selected: _category == i + 1,
          onTap: () => _setCategory(i + 1),
        ),
    ];
  }

  /// 侧栏底部操作：下载指定 build（只用国内源时没有 BE）
  List<Widget> _buildRailActions() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      if (config.setting.downloadOptions.bodySource !=
          BodySourceStrategy.domesticOnly)
        VersionActionTile(
          icon: Icons.tag,
          label: '下载指定 build',
          onTap: _openBeBuildDownload,
        ),
    ];
  }

  /// 主滚动区：头部块 + 两层舞台包装的懒加载版本集合 + 底部占位
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 宽屏：侧栏与内容卡的间距由内容区左内衬给（12）
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);
        final columns = _viewMode == CuCollectionViewMode.cards
            ? CuCollectionView.gridColumns(
                contentWidth,
                cardMinWidth: 290,
                maxColumns: 3,
              )
            : 1;
        final latest = _latestRelease();
        final beta = _latestBeta;

        return CuListView(
          key: const PageStorageKey<String>('mindustry-download-main-scroll'),
          padding: EdgeInsets.fromLTRB(
            leftPadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          estimatedMaxScrollExtent: _estimateMaxScrollExtent(
            viewportHeight: constraints.maxHeight,
            columns: columns,
            tier: tier,
          ),
          children: [
            StageItem(
              slot: 0,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildIdentityCard(tier),
              ),
            ),
            if (latest != null || beta != null)
              StageItem(
                slot: 1,
                transitionBuilder: StageTransitions.fadeSlide(),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.group),
                  child: _buildLatestBlock(latest: latest, beta: beta),
                ),
              ),
            StageItem(
              slot: 2,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildStatsRow(availableWidth: contentWidth),
              ),
            ),
            StageItem(
              slot: 3,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildToolbar(tier: tier, availableWidth: contentWidth),
              ),
            ),
            _buildCollectionStage(columns: columns),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 是否处于「有数据可展示」的稳态
  bool get _hasRows => !_loading && !_failed && _visible.isNotEmpty;

  /// 真实行数：卡片模式按列数分组成行，列表模式一行一个
  int _rowCount(int columns) {
    if (_viewMode == CuCollectionViewMode.list) return _visible.length;
    if (columns <= 1) return _visible.length;
    return (_visible.length + columns - 1) ~/ columns;
  }

  /// 版本集合舞台：中层响应分类 / 排序 / 三态切换，内层响应卡片 ↔ 列表切换
  Widget _buildCollectionStage({required int columns}) {
    final items = List<MindustryRelease>.unmodifiable(_visible);
    final dataStageId =
        'mindustry-data-$_dataEpoch-'
        '${_loading
            ? 'loading'
            : _failed
            ? 'failed'
            : items.isEmpty
            ? 'empty'
            : 'ready'}';

    return SectionStage.section(
      stageId: dataStageId,
      direction: _dataDirection,
      parentSlotOffset: _firstEntrySlot,
      child: !_hasRows
          ? _buildStateCard(columns)
          : SectionStage.view(
              stageId: 'mindustry-view-${_viewMode.name}',
              direction: StageDirection.horizontal(
                forward: _viewMode == CuCollectionViewMode.list,
              ),
              child: _viewMode == CuCollectionViewMode.list
                  ? _buildListView(items: items)
                  : _buildCardGrid(items: items, columns: columns),
            ),
    );
  }

  /// 三态内容卡：载入骨架 / 失败重试 / 空态
  Widget _buildStateCard(int columns) {
    final Widget child;
    if (_loading) {
      child = KeyedSubtree(
        key: MindustryDownloadPage.skeletonKey,
        child: _MindustrySkeleton(
          mode: _viewMode,
          columns: _viewMode == CuCollectionViewMode.cards ? columns : 1,
        ),
      );
    } else if (_failed) {
      child = _buildErrorState();
    } else {
      child = _buildEmptyState();
    }

    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }

  /// 卡片网格视图：按行懒加载，恢复卡片级对角波错位入场动画
  Widget _buildCardGrid({
    required List<MindustryRelease> items,
    required int columns,
  }) {
    final rowCount = columns <= 1
        ? items.length
        : (items.length + columns - 1) ~/ columns;
    return CuLazyColumn(
      itemCount: rowCount,
      itemExtent: _cardHeight,
      spacing: AppSpacing.related,
      itemBuilder: (context, rowIndex) {
        final start = rowIndex * columns;
        final end = (start + columns).clamp(0, items.length);
        return SizedBox(
          height: _cardHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              for (var index = start; index < end; index++)
                Expanded(
                  child: StageItem(
                    key: ValueKey('mindustry-card-stage-${items[index].tag}'),
                    slot: CuCollectionView.waveSlot(index, columns: columns),
                    transitionBuilder: StageTransitions.depthSlide(),
                    child: _buildVersionCard(items[index]),
                  ),
                ),
              for (var pad = end - start; pad < columns; pad++)
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }

  /// 单卡列表视图：统一背景卡面外饰 + 圆角裁剪 + 行级懒加载与错位入场
  Widget _buildListView({required List<MindustryRelease> items}) {
    final colors = AppColors.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.decoratedDepthSlide(
              decoration: _cardSurfaceDecoration(),
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        ClipRRect(
          borderRadius: AppRadius.panelShape,
          child: CuLazyColumn(
            itemCount: items.length,
            estimatedItemExtent: _listRowHeight,
            spacing: AppBorderWidth.hairline,
            cacheKey: 'mindustry-list-$_dataEpoch',
            itemKeyBuilder: (index) => ValueKey(items[index].tag),
            dividerBuilder: (context, index) => Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
            itemBuilder: (context, index) => StageItem(
              key: ValueKey('mindustry-row-stage-${items[index].tag}'),
              slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
              transitionBuilder: StageTransitions.fadeSlide(),
              child: _buildVersionRow(items[index]),
            ),
          ),
        ),
      ],
    );
  }

  /// 顶部身份卡：图标 + 名称 + 一句说明 + 刷新 / 下载指定 build
  Widget _buildIdentityCard(MainLayoutTier tier) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isPortrait = tier == MainLayoutTier.narrow;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackActions = isPortrait || constraints.maxWidth < 540;
        final actions = <Widget>[
          CuButton(
            label: '刷新',
            icon: Icons.refresh_rounded,
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            onTap: _refreshVersions,
          ),
          if (config.setting.downloadOptions.bodySource !=
              BodySourceStrategy.domesticOnly)
            CuButton(
              label: '下载指定 build',
              icon: Icons.tag,
              kind: CuButtonKind.plain,
              size: CuButtonSize.compact,
              onTap: _openBeBuildDownload,
            ),
        ];
        return CuFrostedPanel(
          style: CuFrostedStyle.subtle,
          borderRadius: AppRadius.panelShape,
          padding: EdgeInsets.all(
            stackActions ? AppSpacing.group : AppSpacing.section,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Row(
                spacing: AppSpacing.group,
                children: [
                  _buildReleaseIcon(size: stackActions ? 40 : AppIconSize.hero),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.inline,
                      children: [
                        Text(
                          'Mindustry 游戏本体',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '选一个版本下载游戏本体，下载时再设置名称与启动方式',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!stackActions) ...actions,
                ],
              ),
              if (stackActions)
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  children: actions,
                ),
            ],
          ),
        );
      },
    );
  }

  /// 最新版本快捷下载：最新正式版 + 最新预览版，点行或「下载」直接进下载弹窗
  Widget _buildLatestBlock({
    required MindustryRelease? latest,
    required MindustryRelease? beta,
  }) {
    return CuContentPanel(
      title: '最新版本',
      subtitle: '一键下载最新正式版与预览版',
      flush: true,
      divider: true,
      children: [
        if (latest != null)
          _buildLatestTile(
            icon: Icons.rocket_launch_outlined,
            label: '最新正式版',
            release: latest,
          ),
        if (beta != null)
          _buildLatestTile(
            icon: Icons.science_outlined,
            label: '最新预览版',
            release: beta,
          ),
      ],
    );
  }

  /// 最新版快捷行：名称 + 日期 + 下载按钮
  Widget _buildLatestTile({
    required IconData icon,
    required String label,
    required MindustryRelease release,
  }) {
    return CuListTile(
      onTap: () => _buildDownloadPopup(release),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      leading: _buildReleaseIcon(size: 32),
      title: Text(label),
      subtitle: Text(
        '${release.name} · ${_releaseDate(release)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: CuButton(
        label: '下载',
        icon: Icons.file_download_outlined,
        kind: CuButtonKind.plain,
        size: CuButtonSize.compact,
        onTap: () => _buildDownloadPopup(release),
      ),
    );
  }

  /// 分类筛选：版本筛选是「选项」语义，用 CuSelect；宽屏由侧栏承载
  Widget _buildCategorySelect({required bool expanded}) {
    return CuSelect<int>(
      value: _category,
      expanded: expanded,
      width: expanded ? double.infinity : 158,
      onChanged: _setCategory,
      options: [
        CuSelectOption(value: 0, label: '全部 (${_totalVersionCount()})'),
        for (var i = 0; i < _categories.length; i++)
          CuSelectOption(
            value: i + 1,
            label: '${_categories[i].major.label} (${_categories[i].count})',
          ),
      ],
    );
  }

  /// 统计 / 版本描述行：数量与区间在左，来源说明右对齐（窄屏折行）
  Widget _buildStatsRow({required double availableWidth}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final stats = Text(
      _loading ? '正在读取版本列表…' : _statsLine,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
    );
    final source = Text(
      _bodySourceLabel(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
    );
    if (availableWidth < 460) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.inline,
        children: [stats, source],
      );
    }
    return Row(
      spacing: AppSpacing.related,
      children: [Expanded(child: stats), source],
    );
  }

  /// 工具栏：搜索 + 分类 + 排序 + 视图切换；窄屏 / 空间不足时折行
  Widget _buildToolbar({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final showCategory = tier != MainLayoutTier.wide;
    final veryCompact = availableWidth < 460;
    final compact = availableWidth < 620;
    final search = CuSearchField(
      controller: _searchController,
      hintText: '搜索版本名称或发行号…',
      height: _toolbarControlHeight,
    );
    final category = showCategory
        ? _buildCategorySelect(expanded: compact)
        : null;
    final sort = SizedBox(
      height: _toolbarControlHeight,
      child: CuSelect<_ReleaseSortMode>(
        value: _sortMode,
        expanded: veryCompact,
        width: veryCompact ? double.infinity : 128,
        onChanged: _setSortMode,
        options: [
          for (final mode in _ReleaseSortMode.values)
            CuSelectOption(
              value: mode,
              label: mode.label,
              icon: Icons.sort_rounded,
            ),
        ],
      ),
    );
    final view = CuViewModeSwitch(
      height: _toolbarControlHeight,
      mode: _viewMode,
      onChanged: _setViewMode,
    );

    if (!showCategory) {
      return Row(
        spacing: AppSpacing.related,
        children: [Expanded(child: search), sort, view],
      );
    }
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          search,
          if (veryCompact) ...[
            Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: category!),
                Expanded(child: sort),
              ],
            ),
            Align(alignment: Alignment.centerRight, child: view),
          ] else
            Row(
              spacing: AppSpacing.related,
              children: [Expanded(child: category!), sort, view],
            ),
        ],
      );
    }
    return Row(
      spacing: AppSpacing.related,
      children: [
        Expanded(child: search),
        category!,
        sort,
        view,
      ],
    );
  }

  /// 失败态：网络错误 + 重试
  Widget _buildErrorState() {
    return Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: 220,
        child: CuErrorState(
          icon: Icons.wifi_off_rounded,
          title: '没能拿到版本列表',
          message: '网络错误，请检查网络环境后再重试',
          action: CuButton(
            label: '重试',
            icon: Icons.refresh_rounded,
            kind: CuButtonKind.plain,
            onTap: _refreshVersions,
          ),
        ),
      ),
    );
  }

  /// 空态：区分「筛选无结果」与「分类里本来就没有」
  Widget _buildEmptyState() {
    final hasFilters = _searchQuery.isNotEmpty || _category != 0;
    final title = _searchQuery.isNotEmpty
        ? '没有匹配「$_searchQuery」的版本'
        : '这个分类下还没有版本';
    final message = _searchQuery.isNotEmpty
        ? '换个关键词试试，或清空筛选条件'
        : '换个分类看看，或刷新版本列表';
    return Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: 220,
        child: CuEmptyState(
          icon: _searchQuery.isNotEmpty
              ? Icons.search_off_rounded
              : Icons.inbox_outlined,
          title: title,
          message: message,
          action: CuButton(
            label: hasFilters ? '清空筛选' : '刷新版本列表',
            icon: hasFilters
                ? Icons.filter_alt_off_outlined
                : Icons.refresh_rounded,
            kind: CuButtonKind.plain,
            onTap: hasFilters ? _clearFilters : _refreshVersions,
          ),
        ),
      ),
    );
  }

  /// 版本卡片：名称 / tag / 状态徽标 / 发布日期，点击进下载弹窗
  Widget _buildVersionCard(MindustryRelease release) {
    MindustryDownloadPage.debugEntryBuildCount++;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final latest = _latestRelease();
    final isLatest = latest != null && latest.tag == release.tag;

    final card = Container(
      key: ValueKey('mindustry-card-${release.tag}'),
      height: _cardHeight,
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
      clipBehavior: Clip.antiAlias,
      child: CuPressable(
        onTap: () => _buildDownloadPopup(release),
        borderRadius: AppRadius.panelShape,
        padding: const EdgeInsets.all(AppSpacing.group),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildReleaseIcon(size: 36),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.inline,
                    children: [
                      Text(
                        release.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        release.tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLatest)
                  const CuBadge(label: '最新', tone: CuBadgeTone.accent),
              ],
            ),
            Wrap(
              spacing: AppSpacing.inline,
              runSpacing: AppSpacing.inline,
              children: [
                if (release.isBe)
                  const CuBadge(
                    label: '测试 BE',
                    tone: CuBadgeTone.danger,
                  ),
                CuBadge(label: release.major.label, tone: CuBadgeTone.neutral),
              ],
            ),
            Text(
              '发布于 ${_releaseDate(release)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ),
    );
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildVersionMenu(release),
      child: card,
    );
  }

  /// 版本列表行：与卡片同一套信息，行尾只留状态徽标
  Widget _buildVersionRow(MindustryRelease release) {
    MindustryDownloadPage.debugEntryBuildCount++;
    final latest = _latestRelease();
    final isLatest = latest != null && latest.tag == release.tag;
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildVersionMenu(release),
      child: CuListTile(
        key: ValueKey('mindustry-row-${release.tag}'),
        onTap: () => _buildDownloadPopup(release),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        leading: _buildReleaseIcon(size: 32),
        title: Text(release.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          _releaseSubtitle(release),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Wrap(
          spacing: AppSpacing.inline,
          children: [
            if (isLatest)
              const CuBadge(label: '最新', tone: CuBadgeTone.accent),
            if (release.isBe)
              const CuBadge(label: '测试 BE', tone: CuBadgeTone.danger),
          ],
        ),
      ),
    );
  }

  /// 右键 / 长按菜单：下载当前版本、复制版本号
  List<ContextMenuEntry> _buildVersionMenu(MindustryRelease release) {
    return [
      ContextMenuHeader(release.name),
      ContextMenuAction(
        icon: Icons.file_download_outlined,
        label: '下载此版本',
        onSelected: () => _buildDownloadPopup(release),
      ),
      ContextMenuAction(
        icon: Icons.copy_rounded,
        label: '复制版本号',
        onSelected: () => _copyTag(release),
      ),
    ];
  }

  /// 版本图标位：品牌 logo 兜底
  Widget _buildReleaseIcon({required double size}) {
    final colors = AppColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.itemShape,
        child: Image.asset(
          Images.mindustry,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
              .round()
              .clamp(1, 256),
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  /// 轻量卡面：卡面底 + 面板圆角 + 1px 描边 + 轻投影
  BoxDecoration _cardSurfaceDecoration() {
    final colors = AppColors.of(context);
    return BoxDecoration(
      color: colors.cardBackground,
      borderRadius: AppRadius.panelShape,
      border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      boxShadow: [
        BoxShadow(
          color: colors.shadow,
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// 滚动条总长估值：只用于 thumb 长度，误差不影响滚动能力
  double _estimateMaxScrollExtent({
    required double viewportHeight,
    required int columns,
    required MainLayoutTier tier,
  }) {
    final narrow = tier == MainLayoutTier.narrow;
    final latestRows =
        (_latestRelease() == null ? 0 : 1) + (_latestBeta == null ? 0 : 1);
    final headerHeight =
        (narrow ? 152.0 : 130.0) +
        12 +
        (latestRows == 0
            ? 0.0
            : 48.0 + latestRows * (_listRowHeight + AppSpacing.related)) +
        12 +
        20 +
        12 +
        (columns == 1 && _viewMode == CuCollectionViewMode.cards ? 80.0 : 64.0);
    final bodyHeight = _viewMode == CuCollectionViewMode.cards
        ? _rowCount(columns) * (_cardHeight + AppSpacing.related)
        : _rowCount(columns) * _listRowHeight;
    final spacerHeight = narrow ? 96.0 : 0.0;
    final contentHeight =
        AppSpacing.section * 2 + headerHeight + bodyHeight + spacerHeight;
    return (contentHeight - viewportHeight).clamp(0.0, double.infinity);
  }
}

/// 载入骨架：按当前视图给出与真实条目同高的占位块，块宽用比例避免挤爆
class _MindustrySkeleton extends StatefulWidget {
  const _MindustrySkeleton({required this.mode, required this.columns});

  final CuCollectionViewMode mode;
  final int columns;

  @override
  State<_MindustrySkeleton> createState() => _MindustrySkeletonState();
}

class _MindustrySkeletonState extends State<_MindustrySkeleton>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);
  static const int _skeletonCount = 6;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color _blockColor(AppColors colors) =>
      colors.highBackgroundOnCard.withValues(alpha: 0.45 + 0.45 * _pulse.value);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final colors = AppColors.of(context);
        return widget.mode == CuCollectionViewMode.cards
            ? _buildCardGrid(colors)
            : _buildRowList(colors);
      },
    );
  }

  Widget _buildCardGrid(AppColors colors) {
    final columns = widget.columns;
    final rows = <Widget>[];
    for (var start = 0; start < _skeletonCount; start += columns) {
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            for (var i = 0; i < columns; i++)
              Expanded(child: _buildCardSkeleton(colors)),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: rows,
    );
  }

  Widget _buildCardSkeleton(AppColors colors) {
    final block = _blockColor(colors);
    return Container(
      height: _MindustryDownloadPageState._cardHeight,
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              _bar(block, width: 36, height: 36, radius: AppRadius.item),
              Expanded(child: _bar(block, height: 12)),
            ],
          ),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 0.36,
            child: _bar(block, height: 10),
          ),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 0.52,
            child: _bar(block, height: 8),
          ),
        ],
      ),
    );
  }

  Widget _buildRowList(AppColors colors) {
    final block = _blockColor(colors);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _skeletonCount; i++)
          Container(
            height: _MindustryDownloadPageState._listRowHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.group,
              vertical: AppSpacing.related,
            ),
            decoration: i == _skeletonCount - 1
                ? null
                : BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: colors.border,
                        width: AppBorderWidth.hairline,
                      ),
                    ),
                  ),
            child: Row(
              spacing: AppSpacing.related,
              children: [
                _bar(block, width: 32, height: 32, radius: AppRadius.item),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.related,
                    children: [
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: 0.42,
                        child: _bar(block, height: 10),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: 0.26,
                        child: _bar(block, height: 8),
                      ),
                    ],
                  ),
                ),
                _bar(block, width: 40, height: 16),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bar(
    Color color, {
    double? width,
    required double height,
    double radius = AppRadius.control,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _DownloadMindustryState extends ChangeNotifier {
  _DownloadMindustryState(this.mindustryMeta) {
    tag = mindustryMeta.name;
    error = check(tag);
  }

  final MindustryRelease mindustryMeta;
  late String tag;
  LoaderChoice? loaderChoice;
  String? error;
  bool _disposed = false;

  void updateTag(String value) {
    tag = value;
    error = check(value);
    notifyListeners();
  }

  String get bodySourceLabel {
    final asset = mindustryMeta.desktopJarAsset;
    if (asset == null) return '该版本没有本体';

    final candidateUrls = asset.urlsFor(
      config.setting.downloadOptions.bodySource,
    );
    if (candidateUrls.isEmpty) return '没有可用来源';

    return candidateUrls.first.startsWith(mindustryManifestBase)
        ? '国内源'
        : '官方源';
  }

  String? check(String? tag) {
    final err = WindowsFileNameValidator.tagValidate(tag);
    if (err != null) return err;

    final versionFolds = config.versionOptions.versionFolds;
    for (final versionFold in versionFolds) {
      for (final versions in versionFold.versions) {
        if (versions.tag == tag) {
          return '名称已存在';
        }
      }
    }
    return null;
  }

  void startDownload(BuildContext dialogContext) {
    if (error != null) return;
    addTask(
      MindustryDownloadTask(
        mindustryMeta: mindustryMeta,
        tag: tag,
        loader: loaderChoice,
      ),
    );
    Navigator.of(dialogContext).pop();
  }

  Future<void> chooseLauncher(BuildContext dialogContext) async {
    var choice = await pickLoaderChoice(
      dialogContext,
      currentLoaderPath: loaderChoice?.loaderPath,
      allowNone: true,
      gameVersion: gameVersionOf(
        release: mindustryMeta.tag,
        isBe: mindustryMeta.isBe,
      ),
    );
    if (choice == null || _disposed) return;

    if (choice.pickLocalFile) {
      final picked = await PathSelector.selectFile(
        acceptedTypeGroups: const [loaderJarTypeGroup],
      );
      if (picked == null || _disposed) return;
      choice = LoaderChoice.localFile(picked);
    }

    loaderChoice = choice;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _DownloadMindustryBody extends StatefulWidget {
  const _DownloadMindustryBody({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _DownloadMindustryState state;

  @override
  State<_DownloadMindustryBody> createState() => _DownloadMindustryBodyState();
}

class _DownloadMindustryBodyState extends State<_DownloadMindustryBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.tag,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateTag(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.md,
            children: [
              CuTextField(
                label: '游戏名称',
                error: widget.state.error,
                controller: _controller,
                autofocus: true,
              ),
              Wrap(
                spacing: TemplateSpace.sm,
                runSpacing: TemplateSpace.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '启动方式',
                    style: TemplateType.item.copyWith(color: skin.textPrimary),
                  ),
                  CuButton(
                    icon: (widget.state.loaderChoice?.useNone ?? true)
                        ? Icons.rocket_launch_outlined
                        : Icons.extension_outlined,
                    label: widget.state.loaderChoice?.describe ?? '原版 Jar',
                    kind: CuButtonKind.plain,
                    onTap: () => unawaited(
                      widget.state.chooseLauncher(widget.dialogContext),
                    ),
                  ),
                  Text(
                    '下载来源: ${widget.state.bodySourceLabel}',
                    style: TemplateType.caption.copyWith(
                      color: skin.textSecondary,
                    ),
                  ),
                ],
              ),
              if (widget.state.mindustryMeta.era.downloadHint case final hint?)
                CuNotice(text: hint, tone: CuNoticeTone.warning),
            ],
          ),
        );
      },
    );
  }
}

class _DownloadMindustryFooter extends StatelessWidget {
  const _DownloadMindustryFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _DownloadMindustryState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: '取消',
                icon: Icons.close_rounded,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: '开始下载',
                icon: Icons.file_download_outlined,
                kind: CuButtonKind.solid,
                enabled: state.error == null,
                onTap: () => state.startDownload(dialogContext),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 按 build 号查 be release：MindustryBuilds 的 tag 就是 build 号
///
/// release 列表接口最多只翻得动 1000 条，更老的 build 从列表里拿不到，
/// 所以指定 build 一律走 tag 直查；build 不存在时 GitHub 返回 404，
/// dio 会抛出 [DioException]
Future<MindustryRelease> _fetchBeByBuild(String build) async {
  final response = await cio.get<Map<String, dynamic>>(
    '$githubBeUrl/tags/$build',
    headers: gameDownloadHeaders,
  );
  return MindustryRelease.fromGithubJson(response.data!);
}

class _BeBuildState extends ChangeNotifier {
  String input = '';
  String? error;
  bool isLoading = false;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> confirm(BuildContext dialogContext) async {
    if (isLoading) return;
    final build = input.trim();
    if (build.isEmpty) {
      error = '请输入 build 号';
      notifyListeners();
      return;
    }
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final mindustryMeta = await _fetchBeByBuild(build);
      if (_disposed || !dialogContext.mounted) return;
      Navigator.of(dialogContext).pop(mindustryMeta);
    } on DioException catch (err) {
      if (_disposed) return;
      final statusCode = err.response?.statusCode;
      isLoading = false;
      error = statusCode == 404
          ? '没有 build $build 这个版本'
          : '获取失败：${statusCode ?? err.message}';
      notifyListeners();
    } catch (err) {
      if (_disposed) return;
      isLoading = false;
      error = '获取失败：$err';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _BeBuildBody extends StatefulWidget {
  const _BeBuildBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _BeBuildState state;

  @override
  State<_BeBuildBody> createState() => _BeBuildBodyState();
}

class _BeBuildBodyState extends State<_BeBuildBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.sm,
            children: [
              CuTextField(
                label: 'build 号',
                error: widget.state.error,
                controller: _controller,
                enabled: !widget.state.isLoading,
                autofocus: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onSubmitted: (_) =>
                    unawaited(widget.state.confirm(widget.dialogContext)),
              ),
              Text(
                'MindustryBuilds 的 tag 即 build 号，例如 27793',
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BeBuildFooter extends StatelessWidget {
  const _BeBuildFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _BeBuildState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: '取消',
                icon: Icons.close_rounded,
                kind: CuButtonKind.plain,
                enabled: !state.isLoading,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.isLoading ? '查询中' : '查询版本',
                icon: Icons.manage_search_rounded,
                kind: CuButtonKind.solid,
                enabled: !state.isLoading,
                onTap: () => unawaited(state.confirm(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}
