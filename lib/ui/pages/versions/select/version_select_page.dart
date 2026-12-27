import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/local_save_import.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/mindustry_download_task.dart';
import 'package:copper_launcher/domain/local_game_importer.dart' show defaultVersionFold;
import 'package:copper_launcher/ui/dialog/local_game_import_dialog.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/ui/dialog/version_variant_dialog.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/page_framework/page_navigation_rail.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/path_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

part 'actions.dart';
part 'header.dart';
part 'stage.dart';

////version_select
const versionSelectPageRouteKey = '/version_select';

/// 列表排序方式
enum VersionSortMode {
  recentAdded('最近添加'),
  recentPlayed('最近游玩'),
  name('版本名称');

  const VersionSortMode(this.label);

  final String label;

  String localizedLabel(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return switch (this) {
      VersionSortMode.recentAdded => l10n.versionSortRecentAdded,
      VersionSortMode.recentPlayed => l10n.versionSortRecentPlayed,
      VersionSortMode.name => l10n.versionSortName,
    };
  }
}

/// 版本区展示视图
enum VersionViewMode { cards, list }

/// 一条版本的纯值快照：路径已在主线程解析成可读形态，isolate 只处理字符串
class _VersionSeed {
  const _VersionSeed({
    required this.id,
    required this.jarPath,
    required this.addMillis,
  });

  final String id;
  final String jarPath;
  final int addMillis;
}

/// 读完的行：id 用于回主线程关联版本记录，路径标签直接给视图显示
class _VersionEntry {
  const _VersionEntry({required this.id, required this.jarLabel});

  final String id;
  final String jarLabel;
}

/// 目录读取结果缓存：保留 TTL 与版本签名，版本变动时自动失效
class _FoldReadCache {
  const _FoldReadCache({
    required this.entries,
    required this.cachedAt,
    required this.signature,
  });

  final List<_VersionEntry> entries;
  final DateTime cachedAt;
  final String signature;
}

/// 读取一个目录的离线部分：按添加时间倒序 + 每行 jar 路径标签
///
/// 入参只有纯值，`config` / `Mindustry` 都不进 isolate；`AppPaths` 的静态路径表
/// 在子 isolate 里是空的，所以路径解析留在主线程的快照里做
List<_VersionEntry> _readEntries(List<_VersionSeed> seeds) {
  final ordered = List<_VersionSeed>.of(seeds)
    ..sort((a, b) => b.addMillis.compareTo(a.addMillis));
  return [
    for (final seed in ordered)
      _VersionEntry(id: seed.id, jarLabel: versionJarLabel(seed.jarPath)),
  ];
}

/// 主线程拍纯值快照：版本记录 → 原始值，路径在这里解析
List<_VersionSeed> _snapshotVersions(Iterable<Mindustry> versions) {
  return [
    for (final version in versions)
      _VersionSeed(
        id: version.id,
        jarPath: version.resolvedJarPath,
        addMillis: version.addTime.millisecondsSinceEpoch,
      ),
  ];
}

/// 版本选择页：接入 [MainPageLayout] 三态布局（窄屏顶条 / 标准窄右栏 / 宽屏完整右栏）
class VersionSelectPage extends StatefulWidget {
  const VersionSelectPage({super.key});

  // ── 测试钩子：缓存 TTL / 路由生命周期 / 命中计数 ──────────────────────

  /// 注入时钟：缓存 TTL 判定全部走这里，探针可以拨快时间
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// 缓存命中 / 未命中（未命中 = 重新做一次离线扫描）计数
  @visibleForTesting
  static int cacheHits = 0;
  @visibleForTesting
  static int cacheMisses = 0;

  /// 路由回调次数：页面 dispose 后不再增长 = RouteAware 已解注册
  @visibleForTesting
  static int routeEvents = 0;

  /// 目录切换器打开次数：标题 / 整卡 / 键盘共用同一入口，探针验证只触发一次
  @visibleForTesting
  static int foldSwitcherOpens = 0;

  /// 清空缓存与统计（测试隔离用）
  @visibleForTesting
  static void resetCacheForTesting() {
    _VersionSelectPageState._foldCache.clear();
    _VersionSelectPageState._cacheAwayDeadline = null;
    cacheHits = 0;
    cacheMisses = 0;
    routeEvents = 0;
    foldSwitcherOpens = 0;
    clock = DateTime.now;
    _VersionSelectPageState._index = 0;
  }

  @override
  State<StatefulWidget> createState() => _VersionSelectPageState();
}

class _VersionSelectPageState extends State<VersionSelectPage> {
  /// 导航区小号按钮边长：热区 36
  static const double _navActionSize = 28;

  /// 宽屏侧栏标题行里的刷新按钮：只缩按钮热区、不缩图标
  static const double _railHeaderActionSize = 28;
  static const Duration _minimumReadDuration = Duration(milliseconds: 160);
  static const double _cardHeight = 128;
  static const double _wideRailWidth = 204;

  /// 身份卡上部「版本介绍」热区的键盘焦点：按目录下标分节点
  ///
  /// 目录切换的 AnimatedSwitcher 会让新旧上部内容同时存在一小段时间，
  /// 共用一个 FocusNode 会重复挂载，所以旧/新目录各用自己的节点
  final Map<int, FocusNode> _directoryCardFocusNodes = {};
  FocusNode _directoryCardFocusFor(int index) =>
      _directoryCardFocusNodes.putIfAbsent(
        index,
        () => FocusNode(debugLabel: 'versionSelectDirectoryCard$index'),
      );

  /// 版本列表缓存 TTL：**只有在页面离开路由栈后才开始计时**；
  /// 页面在栈内（当前或被别的路由压住）时缓存永不过期
  static const Duration _cacheTtl = Duration(minutes: 5);

  static int _index = 0;

  /// 目录读取缓存：按目录路径分开存；命中时直接复用离线扫描结果、不再开 isolate
  static final Map<String, _FoldReadCache> _foldCache = {};

  /// 页面离开路由栈后缓存的失效时刻；页面在栈内（或被压住）时为 null。
  /// 与 [_foldCache] 同一套语义：所有目录条目共享这条“离开后才计时”的时钟
  static DateTime? _cacheAwayDeadline;

  final List<VersionFold> _versionFolds = config.versionOptions.versionFolds;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// 分类：0 全部 / 1 原版 / 2 Copper / 3 测试
  int _category = 0;

  /// 只看收藏
  bool _likeOnly = false;

  /// 排序与视图模式
  VersionSortMode _sortMode = VersionSortMode.recentAdded;
  VersionViewMode _viewMode = VersionViewMode.cards;
  String _searchQuery = '';

  /// 当前目录已读到的行；null 表示加载中（显示骨架屏）
  List<_VersionEntry>? _read;

  /// 异步读取代数：快速切目录时丢弃过期的读取回包
  int _readGeneration = 0;
  Timer? _readTimer;

  /// 页面级目录舞台的空间大方向指挥：切目录随侧栏 / 菜单上下顺序推进
  StageDirection _foldDirection = StageDirection.vertical;

  /// 数据域切换代号（分类 / 收藏 / 排序 / 刷新 / 读取完成时自增）；切视图或换窗口布局不变
  int _dataEpoch = 0;

  /// 中层数据分项舞台的空间大方向指挥：切分类按页签左右推进，其余走纵向轻浮
  StageDirection _dataDirection = StageDirection.none;

  /// 进入空态的代数：只在「非空 → 空」那一刻自增。
  /// 输入过滤连续为空时不自增，空态入场不会逐字符重播
  int _emptyGeneration = 0;
  bool _wasEmpty = false;

  /// 页面是否仍在路由栈内（含被别的页面压住）；离开那一刻开始缓存倒计时
  bool _inRouteStack = false;

  /// 本页路由对象：`isActive` 直接代表“还在路由栈里”（含被压住），
  /// 作为 `_inRouteStack` 之外的兜底判定；State 重建也不会误判过期
  PageRoute<dynamic>? _pageRoute;

  /// 本页路由动画：dismissed = 已从路由栈移除（pop 完成）→ 开始算缓存 TTL。
  /// 被别的页面压住时主路由动画不会 dismissed（走的是 secondaryAnimation），
  /// 所以“仍在栈内就冻结”的语义天然成立；dispose 时解注册，不留悬挂回调
  Animation<double>? _routeAnimation;

  @override
  void initState() {
    super.initState();
    _viewMode =
        PageViewModeStore.read(
              PageViewModeKeys.versionSelect,
              defaultMode: CuCollectionViewMode.cards,
            ) ==
            CuCollectionViewMode.list
        ? VersionViewMode.list
        : VersionViewMode.cards;
    if (_versionFolds.isEmpty) {
      defaultVersionFold();
    }
    if (_versionFolds.isNotEmpty && _index >= _versionFolds.length) {
      _index = _versionFolds.length - 1;
    }
    _searchController.addListener(_onSearchChanged);
    // 新页面实例 = 重新进栈：离开期间超时的话先清缓存，再决定首屏是否命中
    _onRouteEnter();
    _loadFold(_index, initial: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportFold();
    // 路由感知说明：项目唯一的 RouteObserver 在 shell 的 `_RouteWatcher` 里被
    // 覆写且没有调用 super，RouteAware 订阅收不到任何事件（也不能改 shell）。
    // 这里改为监听本页路由动画：dismissed 就代表已从路由栈移除，被压住时不会
    // dismissed —— 与“在栈内永不过期、离开后才计时”完全等价
    if (_routeAnimation == null) {
      final route = ModalRoute.of(context);
      if (route is PageRoute<dynamic>) _pageRoute = route;
      final animation = route?.animation;
      if (animation != null) {
        _routeAnimation = animation..addStatusListener(_onRouteAnimation);
      }
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimation);
    _routeAnimation = null;
    // 兜底：removeUntil / 整树拆掉等不走 pop 动画的移除路径也要开始计时
    if (_inRouteStack) _onRouteLeave();
    _readTimer?.cancel();
    _readTimer = null;
    for (final node in _directoryCardFocusNodes.values) {
      node.dispose();
    }
    _directoryCardFocusNodes.clear();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 路由动画状态：dismissed 表示本页已离开路由栈
  void _onRouteAnimation(AnimationStatus status) {
    VersionSelectPage.routeEvents++;
    if (status == AnimationStatus.dismissed) {
      _onRouteLeave();
    }
  }

  /// 路由进栈：离开期间若已超过 TTL，先清缓存；在栈内缓存冻结（deadline=null）
  void _onRouteEnter() {
    final deadline = _cacheAwayDeadline;
    if (deadline != null && !VersionSelectPage.clock().isBefore(deadline)) {
      _foldCache.clear();
    }
    _cacheAwayDeadline = null;
    _inRouteStack = true;
  }

  /// 路由离栈：从这一刻起开始 5 分钟倒计时（重复调用只认第一次）
  void _onRouteLeave() {
    if (!_inRouteStack) return;
    _inRouteStack = false;
    _cacheAwayDeadline = VersionSelectPage.clock().add(_cacheTtl);
  }

  String _foldCacheKey(VersionFold fold) => '${fold.path}::${fold.tag}';

  String _foldSignature(VersionFold fold) => [
    for (final version in fold.versions)
      '${version.id}:${version.jarPath}:${version.addTime.millisecondsSinceEpoch}',
  ].join('|');

  /// 目录里版本元数据的完整快照（比对「版本设置页回来有没有改东西」用）。
  /// 比对通过就不碰缓存；有变化才失效重读，避免压栈返回必掉缓存。
  ///
  /// 注意：凡是版本卡片 / 目录列表会渲染出来的字段都要进来 —— 尤其
  /// [Mindustry.iconPath]（[VersionIcon]）、[Mindustry.playTime] 与
  /// [Mindustry.lastLaunchTime]（卡片时间行）；漏掉会导致从版本设置页改完
  /// 返回后列表停在旧值（P2-1）
  String _foldMetaSignature(VersionFold fold) => [
    for (final version in fold.versions)
      [
        version.id,
        version.tag,
        version.release,
        version.launcher.name,
        version.isBe,
        version.steam,
        version.bodyIsUserFile,
        version.isolation,
        version.like,
        version.jarPath,
        version.addTime.millisecondsSinceEpoch,
        version.iconPath ?? '',
        version.playTime?.inMilliseconds ?? '',
        version.lastLaunchTime?.millisecondsSinceEpoch ?? '',
        version.java ?? '',
        version.launcherPath ?? '',
        version.loaderArgs ?? '',
        version.loaderVanillaMode ?? '',
        version.versionNumber ?? '',
      ].join(':'),
  ].join('|');

  void _invalidateCache([VersionFold? fold]) {
    if (fold == null) {
      _foldCache.clear();
      return;
    }
    _foldCache.remove(_foldCacheKey(fold));
  }

  /// 当前目录写入顶栏面包屑页内分项
  void _reportFold() {
    if (!mounted) return;
    if (_versionFolds.isEmpty) {
      PageTopBar.of(context).setSections(const []);
      return;
    }
    final safeIndex = _index.clamp(0, _versionFolds.length - 1);
    PageTopBar.of(context).setSections([localizedVersionFoldName(context, _versionFolds[safeIndex].tag)]);
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _searchQuery) return;
    // 搜索是逐字符即时过滤：只更新结果、方向保持中心缩放
    setState(() {
      _searchQuery = next;
      _dataDirection = StageDirection.none;
    });
  }


  /// 搜索框 / 排序 / 视图切换三者统一高度：与 CuSegment / CuViewModeSwitch 默认高 40.0 对齐
  static const double _toolbarControlHeight = 40.0;


  void _setState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    // 规范「页内导航 · 手段 3：标题即切换器」：版本选择页换目录是低频、
    // 目录由用户动态创建、图标区分度低的场景，不设页内贯穿顶栏（避免与
    // ShellTopBar 双顶栏），目录切换收进目录身份卡标题的下拉；宽屏按需
    // 保留左侧目录栏
    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      // 宽屏侧栏由页面自己铺在正文里：MainPageLayout 的侧栏槽位会在侧栏右侧补一条
      // 1px 全高分割线，用户口径是「侧栏右侧不要分割线」，所以不走槽位
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

  /// 页面正文：宽屏把目录侧栏和主滚动区拼成一行（侧栏右侧不再有分隔线），
  /// 窄屏 / 标准档只有主滚动区。
  ///
  /// P2-6：外层结构固定为「两槽 Row」——宽屏第 0 槽是侧栏、其它档用零宽占位，
  /// 第 1 槽始终是同一个 Expanded(正文)。这样标准 ↔ 宽屏切换时正文所在的
  /// Element 槽位 / 类型都不变，正文子树（搜索框焦点、滚动、入场状态）不会被
  /// 重建；之前非宽屏直接返回 mainPane、宽屏才包 Row，切档会换掉整棵正文
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideDirectoryRail() else const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
    );
  }

}
