import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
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
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

////version_select
const versionSelectPageRouteKey = '/version_select';

/// 列表排序方式
enum VersionSortMode {
  recentAdded('最近添加'),
  recentPlayed('最近游玩'),
  name('版本名称');

  const VersionSortMode(this.label);

  final String label;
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
  StageDirection _dataDirection = StageDirection.vertical;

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
    PageTopBar.of(context).setSections([_versionFolds[safeIndex].tag]);
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _searchQuery) return;
    // 搜索是逐字符即时过滤：只更新结果、不换内容代号 —— 每次输入都重播错峰入场
    // 会让搜索框和列表不停闪；结果区按「结构变化」（目录 / 分类 / 排序 / 视图）
    // 才走整段过渡
    setState(() => _searchQuery = next);
  }

  /// 直接切到目标目录：命中有效缓存秒出；否则立刻显示骨架并后台读取
  Future<void> _loadFold(
    int foldIndex, {
    bool initial = false,
    bool forceRefresh = false,
  }) async {
    if (_versionFolds.isEmpty) return;
    final safeIndex = foldIndex.clamp(0, _versionFolds.length - 1);
    final fold = _versionFolds[safeIndex];
    final cacheKey = _foldCacheKey(fold);
    final signature = _foldSignature(fold);
    final now = VersionSelectPage.clock();
    final cached = forceRefresh ? null : _foldCache[cacheKey];
    final deadline = _cacheAwayDeadline;
    // 缓存冻结语义：页面还在路由栈里（当前页 / 被别的路由压住 / State 重建后
    // 仍挂在原路由上）时永不过期；只有真正离栈后，才按 _cacheTtl 看 deadline。
    // 这里同时看 `_inRouteStack`（生命周期维护）和 `_pageRoute.isActive`
    // （路由真实栈内状态）双保险，避免压栈期间被误判成过期
    final inStack = _inRouteStack || (_pageRoute?.isActive ?? false);
    final cacheValid =
        cached != null &&
        cached.signature == signature &&
        (inStack || deadline == null || now.isBefore(deadline));
    if (cacheValid) {
      VersionSelectPage.cacheHits++;
    } else {
      VersionSelectPage.cacheMisses++;
    }

    final generation = ++_readGeneration;
    _readTimer?.cancel();
    _readTimer = null;

    final sameFold = safeIndex == _index;

    if (cacheValid) {
      if (initial) {
        _index = safeIndex;
        _read = cached.entries;
        return;
      }
      setState(() {
        _index = safeIndex;
        _read = cached.entries;
        if (sameFold) {
          _dataDirection = StageDirection.vertical;
          _dataEpoch++;
        }
      });
      _reportFold();
      return;
    }

    if (initial) {
      _index = safeIndex;
      _read = null;
    } else {
      setState(() {
        _index = safeIndex;
        _read = null;
        if (sameFold) {
          _dataDirection = StageDirection.vertical;
          _dataEpoch++;
        }
      });
      _reportFold();
    }

    final seeds = _snapshotVersions(fold.versions);
    final stopwatch = Stopwatch()..start();
    final entries = await _readEntriesOffThread(seeds);
    if (!mounted || generation != _readGeneration) return;

    void applyResult() {
      if (!mounted || generation != _readGeneration) return;
      _foldCache[cacheKey] = _FoldReadCache(
        entries: entries,
        cachedAt: VersionSelectPage.clock(),
        signature: signature,
      );
      setState(() {
        _read = entries;
        _dataDirection = StageDirection.vertical;
        _dataEpoch++;
      });
    }

    final remaining = _minimumReadDuration - stopwatch.elapsed;
    if (remaining > Duration.zero) {
      _readTimer = Timer(remaining, () {
        _readTimer = null;
        applyResult();
      });
      return;
    }
    applyResult();
  }

  Future<List<_VersionEntry>> _readEntriesOffThread(
    List<_VersionSeed> seeds,
  ) async {
    try {
      return await Isolate.run(() => _readEntries(seeds));
    } catch (error) {
      addLog(
        .warning,
        '版本列表离线读取失败，改在主线程整理：${removeNewlines('$error')}',
        tag: 'Version',
      );
      return _readEntries(seeds);
    }
  }

  void _switchFold(int index) {
    if (index < 0 || index >= _versionFolds.length || index == _index) return;
    _foldDirection = StageDirection.step(
      forward: index > _index,
      horizontal: false,
    );
    _loadFold(index);
    // 切换目录属于页面级切换，回到新目录顶部
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_scrollController.offset > 0) _scrollController.jumpTo(0);
    });
  }

  void _delete(Mindustry version) {
    final fold = _versionFolds[_index];
    final index = fold.versions.indexWhere((v) => v == version);
    if (index == -1) {
      debugPrint('没有找到配置信息');
      return;
    }
    final tag = version.tag;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '确定删除 [$tag]？',
        message: '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '删除',
            style: CuDialogActionStyle.danger,
            onTap: () async {
              final deleted = await config.versionOptions.deleteVersion(
                version,
              );
              if (!deleted) {
                debugPrint('删除失败：无法删除游戏文件 $tag');
                return;
              }
              _invalidateCache(fold);
              await config.save();
              _updateView(forceRefresh: true);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _renameFold(int index) async {
    if (index < 0 || index >= _versionFolds.length) return;
    final fold = _versionFolds[index];
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '重命名目录',
        label: '目录名称',
        defaultText: fold.tag,
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((other) => other != fold && other.tag == tag)) {
            return '名称已存在';
          }
          return null;
        },
      ),
    );
    if (tag == null || tag == fold.tag || !mounted) return;
    _invalidateCache(fold);
    setState(() => fold.tag = tag);
    await config.save();
    _reportFold();
  }

  void _deleteFold(int index) {
    if (index < 0 || index >= _versionFolds.length) return;
    final fold = _versionFolds[index];
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '确定要删除目录 [${fold.tag}] ？',
        message: '将移除该目录下的所有版本记录',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '删除',
            style: CuDialogActionStyle.danger,
            onTap: () async {
              _invalidateCache(fold);
              _versionFolds.removeAt(index);
              if (_versionFolds.isEmpty) {
                defaultVersionFold();
              }
              final nextIndex = _index >= _versionFolds.length
                  ? _versionFolds.length - 1
                  : _index;
              await config.save();
              await _loadFold(nextIndex, forceRefresh: true);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _select(Mindustry version) async {
    config.versionOptions.selectedVersion = version;
    addLog(.info, '切换版本 [${version.tag}]：${version.release}', tag: 'Version');
    Navigator.pop(context);
    await config.save();
  }

  Future<void> _collect(Mindustry version) async {
    final index = _versionFolds[_index].versions.indexWhere(
      (v) => v == version,
    );
    if (index == -1) return;
    _versionFolds[_index].versions[index].like =
        !_versionFolds[_index].versions[index].like;
    await config.save();
    if (mounted) setState(() {});
  }

  void _updateView({bool forceRefresh = false}) {
    if (!mounted) return;
    if (forceRefresh) _invalidateCache(_versionFolds[_index]);
    _reportFold();
    _loadFold(_index, forceRefresh: forceRefresh);
  }

  Future<void> _popToSettingOf(Mindustry version) async {
    // 返回后是否要重读：只在版本设置真的改了数据时才失效缓存。
    // 之前是无条件 `forceRefresh: true`，导致「被版本设置页压住 → 返回」一定
    // 重新扫描 isolate，看起来像缓存被压栈压丢了；实际缓存本身没丢。
    final foldBefore = _index < _versionFolds.length
        ? _versionFolds[_index]
        : null;
    final metaBefore = foldBefore == null
        ? null
        : _foldMetaSignature(foldBefore);
    await Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': version},
    );
    if (!mounted) return;
    final foldAfter = _index < _versionFolds.length
        ? _versionFolds[_index]
        : null;
    final metaAfter = foldAfter == null ? null : _foldMetaSignature(foldAfter);
    if (metaBefore != metaAfter) {
      // 名称 / 加载器 / 隔离态 / 收藏等真的变了：失效当前目录缓存再读
      _updateView(forceRefresh: true);
    }
  }

  Future<void> _createVariant(Mindustry version) async {
    final created = await createVersionVariant(
      source: version,
      context: context,
    );
    if (created == null || !mounted) return;
    _updateView(forceRefresh: true);
  }

  Future<void> _addNewFold() async {
    final folderPath = await PathSelector.selectDirectory();
    if (folderPath == null || !mounted) return;

    if (!await Directory(folderPath).exists()) {
      if (mounted) {
        showFeedbackNotice(
          context: context,
          title: '添加失败',
          content: '所选路径不是存在的文件夹',
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }

    final defaultTag = folderPath.split(Platform.pathSeparator).last;
    if (!mounted) return;
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '添加新目录',
        label: '目录名称',
        defaultText: defaultTag,
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((fold) => fold.tag == tag)) return '名称已存在';
          return null;
        },
      ),
    );
    if (tag == null || !mounted) return;

    final scanned = await _scanGameVersions(folderPath);
    if (!mounted) return;
    addLog(.info, '已添加目录：$folderPath', tag: 'Version');
    if (scanned.isNotEmpty) {
      addLog(
        .info,
        '扫描目录 [$folderPath]：${scanned.length} 个游戏版本',
        tag: 'Version',
      );
    }
    showToast(
      context: context,
      text: scanned.isNotEmpty
          ? '已添加目录，找到 ${scanned.length} 个游戏版本'
          : '已添加目录',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
    _versionFolds.add(
      VersionFold(
        tag: tag,
        path: AppPaths.toStoredPath(folderPath),
        versions: scanned,
      ),
    );
    await config.save();
    await _loadFold(_versionFolds.length - 1, forceRefresh: true);
  }

  Future<void> _addNewCategory() async {
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '新建分类',
        label: '分类名称',
        defaultText: '新的分类',
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((fold) => fold.tag == tag)) return '名称已存在';
          return null;
        },
      ),
    );
    if (tag == null || !mounted) return;

    final folderPath = p.join(AppPaths.versionsFolds, tag);
    try {
      await Directory(folderPath).create(recursive: true);
    } catch (error) {
      addLog(
        .error,
        '创建分类文件夹失败：$folderPath，${removeNewlines('$error')}',
        tag: 'Version',
      );
      if (mounted) {
        showFeedbackNotice(
          context: context,
          title: '新建失败',
          content: '无法在应用目录下创建分类文件夹',
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }

    addLog(.info, '已新建分类 [$tag]：路径 $folderPath', tag: 'Version');
    _versionFolds.add(
      VersionFold(
        tag: tag,
        path: AppPaths.toStoredPath(folderPath),
        versions: [],
      ),
    );
    await config.save();
    await _loadFold(_versionFolds.length - 1, forceRefresh: true);
  }

  Future<List<Mindustry>> _scanGameVersions(String folderPath) async {
    final result = <Mindustry>[];
    final rootDir = Directory(folderPath);
    if (!await rootDir.exists()) return result;

    await for (final entity in rootDir.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.jar')) {
        final version = await _recognizeJar(folderPath, entity.path);
        if (version != null) result.add(version);
        continue;
      }
      if (entity is Directory) {
        await for (final sub in entity.list()) {
          if (sub is File && sub.path.toLowerCase().endsWith('.jar')) {
            final version = await _recognizeJar(folderPath, sub.path);
            if (version != null) result.add(version);
            break;
          }
        }
      }
    }
    return result;
  }

  Future<Mindustry?> _recognizeJar(String folderPath, String jarPath) async {
    final reader = await FileReader.fromPath(jarPath);
    final meta = reader.mindustry;
    if (reader.type != ResourceType.mindustry || meta == null) {
      return null;
    }

    final isBe = meta.type == 'bleeding-edge';
    final tag = !isBe
        ? 'v${meta.version} Build ${meta.build}'
        : 'Build ${meta.build}';

    final isolation = config.setting.launchOptions.isIsolatedByDefault(
      isBe: isBe,
      launcher: LauncherType.mindustry,
    );

    return Mindustry(
      id: const Uuid().v4(),
      launcher: LauncherType.mindustry,
      tag: _uniqueTag(tag),
      jarPath: AppPaths.toStoredPath(jarPath),
      path: AppPaths.toStoredPath(folderPath),
      isBe: isBe,
      release: isBe ? meta.build : 'v${meta.build}',
      addTime: DateTime.now(),
      isolation: isolation,
      bodyIsUserFile: true,
    );
  }

  String _uniqueTag(String tag) {
    final used =
        _versionFolds
            .expand((fold) => fold.versions)
            .map((version) => version.tag)
            .toSet()
          ..addAll(_versionFolds.map((fold) => fold.tag));
    var candidate = tag;
    var i = 1;
    while (used.contains(candidate)) {
      candidate = '$tag(${i++})';
    }
    return candidate;
  }

  Future<void> _importLocalGame() async {
    if (!isDesktop || _versionFolds.isEmpty) return;

    addLog(.info, '导入外部游戏文件', tag: 'Version');
    final filePath = await PathSelector.selectFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Mindustry', extensions: ['jar', 'zip']),
      ],
    );
    if (filePath == null || !mounted) return;

    final reader = await FileReader.fromPath(filePath);
    if (!mounted) return;

    final version = await importLocalGame(
      reader: reader,
      targetFold: _versionFolds[_index],
      context: context,
    );
    if (version == null || !mounted) return;

    _updateView(forceRefresh: true);
  }

  Future<void> _scanSteamVersions() async {
    if (!isDesktop) return;

    addLog(.info, '扫描 Steam 版', tag: 'Steam');
    final installs = await SteamLibrary.detect();
    if (!mounted) return;

    if (installs.isEmpty) {
      addLog(.warning, '没有检测到 Steam 版 Mindustry', tag: 'Steam');
      showFeedbackNotice(
        context: context,
        title: '没找到 Steam 版',
        content: '确认 Steam 里装过 Mindustry；装在别处可以改用「添加新目录」指到它的安装目录',
        tone: CuNoticeTone.warning,
      );
      return;
    }

    final added = <String>[];
    final refreshed = <String>[];
    for (final install in installs) {
      final result = await SteamVersion.addOrRefresh(install: install);
      (result.created ? added : refreshed).add(result.version.tag);
    }
    if (!mounted) return;

    final steamIndex = _versionFolds.indexWhere(
      (fold) => fold.tag == SteamVersion.foldTag,
    );
    _invalidateCache();
    await _loadFold(steamIndex == -1 ? _index : steamIndex, forceRefresh: true);
    if (!mounted) return;
    showFeedbackNotice(
      context: context,
      icon: Icons.sports_esports,
      title: '找到 ${installs.length} 个 Steam 版',
      content: [
        if (added.isNotEmpty) '已加入：${added.join('、')}',
        if (refreshed.isNotEmpty) '已刷新：${refreshed.join('、')}',
      ].join('\n'),
      tone: CuNoticeTone.success,
    );
  }

  List<(Mindustry, _VersionEntry)> _visibleEntries() {
    final entries = _read;
    if (entries == null || _versionFolds.isEmpty) return const [];
    final byId = {
      for (final version in _versionFolds[_index].versions) version.id: version,
    };
    final query = _searchQuery.toLowerCase();
    final result = <(Mindustry, _VersionEntry)>[];
    for (final entry in entries) {
      final version = byId[entry.id];
      if (version == null) continue;
      if (_likeOnly && !version.like) continue;
      if (!_matchesCategory(version, _category)) continue;
      if (query.isNotEmpty && !_matchesQuery(version, entry, query)) continue;
      result.add((version, entry));
    }

    switch (_sortMode) {
      case VersionSortMode.recentAdded:
        break;
      case VersionSortMode.recentPlayed:
        result.sort((a, b) {
          final aTime = a.$1.lastLaunchTime;
          final bTime = b.$1.lastLaunchTime;
          if (aTime == null && bTime == null) {
            return b.$1.addTime.compareTo(a.$1.addTime);
          }
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });
      case VersionSortMode.name:
        result.sort(
          (a, b) => a.$1.tag.toLowerCase().compareTo(b.$1.tag.toLowerCase()),
        );
    }
    return result;
  }

  bool _matchesQuery(Mindustry version, _VersionEntry entry, String query) {
    return version.tag.toLowerCase().contains(query) ||
        version.displayRelease.toLowerCase().contains(query) ||
        entry.jarLabel.toLowerCase().contains(query);
  }

  bool _matchesCategory(Mindustry version, int category) {
    return switch (category) {
      1 => !version.isBe && version.launcher != LauncherType.copper,
      2 => version.launcher == LauncherType.copper,
      3 => version.isBe,
      _ => true,
    };
  }

  int _countCategory(int category) {
    if (_versionFolds.isEmpty) return 0;
    return _versionFolds[_index].versions
        .where((version) => _matchesCategory(version, category))
        .length;
  }

  void _setCategory(int category) {
    if (category == _category) return;
    final forward = category > _category;
    setState(() {
      _category = category;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
    });
  }

  void _toggleLikeOnly() {
    setState(() {
      _likeOnly = !_likeOnly;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  void _setSortMode(VersionSortMode mode) {
    if (mode == _sortMode) return;
    final orderBefore = [for (final pair in _visibleEntries()) pair.$1.id];
    setState(() {
      _sortMode = mode;
      final orderAfter = [for (final pair in _visibleEntries()) pair.$1.id];
      // 只有排序结果真的发生变化时才触发舞台重排动画，避免顺序未变却原地重播入场
      if (!listEquals(orderBefore, orderAfter)) {
        _dataDirection = StageDirection.vertical;
        _dataEpoch++;
      }
    });
  }

  void _setViewMode(VersionViewMode mode) {
    if (mode == _viewMode) return;
    // 只触发内层视图分项舞台（卡片 ↔ 列表），不惊动中层分类/数据舞台
    setState(() {
      _viewMode = mode;
    });
    PageViewModeStore.write(
      PageViewModeKeys.versionSelect,
      mode == VersionViewMode.cards
          ? CuCollectionViewMode.cards
          : CuCollectionViewMode.list,
    );
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _category = 0;
      _likeOnly = false;
      _searchQuery = '';
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  String _formatPlayTime(Duration? playTime) {
    if (playTime == null) return '未游玩';
    final minutes = playTime.inMinutes;
    if (minutes < 1) return '<1 分钟';
    if (minutes < 60) return '$minutes 分钟';
    return '${(minutes / 60).toStringAsFixed(1)} 小时';
  }

  String _formatLastLaunch(DateTime? time) {
    if (time == null) return '未启动过';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${diff.inDays} 天前';
  }

  String _isolationLabel(Mindustry version) {
    if (version.steam || version.hasExternalDataDir) return '外置数据';
    return version.isolation ? '隔离存档' : '共享数据';
  }

  /// 右键菜单与行尾 `···` 共用的菜单项列表
  List<ContextMenuEntry> _versionContextEntries(Mindustry version) {
    return [
      ContextMenuAction(
        icon: Icons.settings_outlined,
        label: '版本设置',
        onSelected: () => _popToSettingOf(version),
      ),
      ContextMenuAction(
        icon: Icons.copy_all,
        label: '新建变体',
        onSelected: () => _createVariant(version),
      ),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: Icons.delete_outline,
        label: '删除版本',
        danger: true,
        onSelected: () => _delete(version),
      ),
    ];
  }

  List<CuMenuItem> _versionMenuItems(Mindustry version) {
    return [
      CuMenuItem(
        icon: Icons.settings_outlined,
        label: '版本设置',
        onSelected: () => _popToSettingOf(version),
      ),
      CuMenuItem(
        icon: Icons.copy_all,
        label: '新建变体',
        onSelected: () => _createVariant(version),
      ),
      CuMenuItem(
        icon: Icons.delete_outline,
        label: '删除版本',
        danger: true,
        onSelected: () => _delete(version),
      ),
    ];
  }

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

  /// 页内骨架区块的统一入场 / 退场包装：挂接外层路由舞台时间轴（四态全联动）
  ///
  /// 窗口换档重建子树时路由动画已完成，绑定它的元素天然停在静止态，不会重播
  Widget _sectionEnter(
    int order,
    Widget child, {
    StageTransitionBuilder? transitionBuilder,
  }) {
    return StageItem(
      slot: order,
      transitionBuilder: transitionBuilder ?? StageTransitions.fadeSlide(),
      child: child,
    );
  }

  /// 轻量卡面：与目录身份卡同一套卡面底 / 圆角 / 1px 描边，不做背景模糊
  BoxDecoration _cardSurfaceDecoration({bool shadow = false}) {
    final colors = AppColors.of(context);
    return BoxDecoration(
      color: colors.cardBackground,
      borderRadius: AppRadius.panelShape,
      border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: colors.shadow,
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ]
          : null,
    );
  }

  /// 宽屏目录侧栏：整套侧栏包在一张卡里，内外衬与圆角取页面同一套令牌
  ///
  /// 用户口径「侧栏右侧不要分割线」：卡片只保留左 / 上 / 下三边描边，右侧留空，
  /// 靠卡面与页面底色差自然收边（圆角 / 投影 / 卡面语言照旧，不整块裸奔）；
  /// 因为不走 MainPageLayout 的侧栏槽位，也不会再有那条 1px 全高分割线。
  ///
  /// 第四批：
  /// - 顶部固定标题行「目录列表 / 分类列表」，刷新按钮移到标题行右对齐；
  /// - 目录条目在中间滚动区；添加 / 导入 / 扫描沉到侧栏底部固定，矮窗口也能滚；
  /// - 重命名 / 删除不属于侧栏操作区，移进内容区的目录身份卡；
  /// - 与内容区的间距收紧：去掉右侧外边距，间隙只由主滚动区左内衬
  ///   [AppSpacing.group] 提供；第五批把上边距从 [AppSpacing.section] 收到
  ///   [AppSpacing.related]，与左 / 下外边距成一套
  Widget _buildWideDirectoryRail() {
    final colors = AppColors.of(context);
    final rail = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        // Row 给非 flex 子项的是松约束：卡片必须显式定宽，Column 里的
        // Expanded 标题行才有确定宽度可用
        width: _wideRailWidth - AppSpacing.related,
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
              title: isDesktop ? '目录列表' : '分类列表',
              // 刷新按钮从侧栏底部移到标题行，右对齐；按钮本身比顶栏那档小一号
              trailing: [_buildRefreshButton(size: _railHeaderActionSize)],
              // 追加验收 A：标题左缘对齐目录条目的图标列（条目 icon 左缘），
              // 不再贴卡片内衬；右侧内衬保持不变，刷新按钮仍右对齐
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
                // 卡片外侧只剩左 8 外边距（右侧间距交给内容区内衬）
                width: _wideRailWidth - AppSpacing.related,
                items: _buildDirectoryTiles(),
                itemsAtBottom: _buildRailActionTiles(),
              ),
            ),
          ],
        ),
      ),
    );
    return _sectionEnter(
      0,
      rail,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.985,
        exitEnd: 0.985,
      ),
    );
  }

  /// 宽屏侧栏底部操作：添加 / 导入 / 扫描沉底；刷新在标题行，
  /// 重命名 / 删除移进目录身份卡。操作组上方补一条 1px 分割线，
  /// 与卡片内其它分割线同口径（[AppColors.border] + [AppBorderWidth.hairline]）
  List<Widget> _buildRailActionTiles() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      VersionActionTile(
        icon: Icons.create_new_folder_outlined,
        label: isDesktop ? '添加新目录' : '新建分类',
        onTap: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        VersionActionTile(
          icon: Icons.file_upload_outlined,
          label: '导入本地游戏',
          onTap: _importLocalGame,
        ),
        VersionActionTile(
          icon: Icons.sports_esports,
          label: '扫描 Steam 版',
          onTap: _scanSteamVersions,
        ),
      ],
    ];
  }

  List<Widget> _buildDirectoryTiles() {
    return [
      for (var i = 0; i < _versionFolds.length; i++)
        NavigationTile(
          icon: Icon(
            i == _index ? Icons.folder_rounded : Icons.folder_outlined,
            size: AppIconSize.item,
          ),
          content: _versionFolds[i].tag,
          lable: '${_versionFolds[i].versions.length} 个版本',
          hint: '${_versionFolds[i].tag}（${_versionFolds[i].versions.length}）',
          selected: i == _index,
          onTap: () => _switchFold(i),
        ),
    ];
  }

  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 宽屏侧栏与内容卡之间的间距只由这里提供（AppSpacing.group，用户口径
    // 「与内容间隔小了」）；窄屏 / 标准档的内衬保持原值，不跟着变
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);
        final estimatedMax = _estimateMaxScrollExtent(
          tier: tier,
          contentWidth: contentWidth,
          viewportHeight: constraints.maxHeight,
        );

        final activeFold = _versionFolds[_index];
        return CuListView(
          // 档位切换会重建 / 重挂滚动区，用 PageStorage 找回原滚动位置
          key: const PageStorageKey<String>('version-select-main-scroll'),
          controller: _scrollController,
          showScrollbar: true,
          estimatedMaxScrollExtent: estimatedMax,
          padding: EdgeInsets.fromLTRB(
            leftPadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            // 文件夹切换为页面级舞台：整块目录身份卡 + 筛选工具栏 + 版本集合统一进退场
            SectionStage.section(
              stageId: 'version-fold-$_index-${activeFold.path}',
              direction: _foldDirection,
              parentSlotOffset: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDirectoryCard(tier),
                  const SizedBox(height: AppSpacing.group),
                  _buildFilterToolbar(tier, availableWidth: contentWidth),
                  const SizedBox(height: AppSpacing.group),
                  _buildVersionStage(tier: tier, availableWidth: contentWidth),
                ],
              ),
            ),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 卡片 / 骨架网格的列数：窄屏 1 列，横屏按可用宽 2 / 3 列
  int _gridColumns({required bool isPortrait, required double availableWidth}) {
    if (isPortrait) return 1;
    if (availableWidth >= 780) return 3;
    if (availableWidth >= 480) return 2;
    return 1;
  }

  /// 网格内容高：每行一张 128 高卡片 + 行距（估算用，实际由布局决定）
  double _estimatedGridHeight(int count, {required int columns}) {
    if (count <= 0) return 0;
    final rows = (count / columns).ceil();
    return rows * _cardHeight + (rows - 1) * AppSpacing.related;
  }

  /// 列表模式单行高（含行内上下内衬的估值，估算用）
  static const double _listRowHeight = 56;

  /// 估计整页内容总高 → 估计最大滚动偏移，仅用于滚动条 thumb 长度
  ///
  /// 这里全部用页面已知的固定高度预算（卡高 / 行高 / 行数 / 工具条高），
  /// 不读真实布局，所以首帧就能给出稳定值；和真实 maxScrollExtent 的差
  /// 由探针记录，误差只影响 thumb 长度、不影响滚动能力
  double _estimateMaxScrollExtent({
    required MainLayoutTier tier,
    required double contentWidth,
    required double viewportHeight,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    final columns = _gridColumns(
      isPortrait: isPortrait,
      availableWidth: contentWidth,
    );

    // 目录身份卡：竖向「身份行 + 右下操作行」；窄屏身份列 3 行更高
    final cardHeight = isPortrait ? 132.0 : 113.0;
    // 分类页签 + 搜索 / 排序 / 视图：窄屏两行、横屏一行
    final toolbarHeight = isPortrait ? 134.0 : 90.0;

    final double stageHeight;
    final entries = _read == null ? null : _visibleEntries();
    if (entries == null) {
      final count = _versionFolds.isEmpty
          ? 3
          : _versionFolds[_index].versions.length.clamp(1, 6);
      stageHeight = _viewMode == VersionViewMode.list
          ? count * _listRowHeight
          : _estimatedGridHeight(count, columns: columns);
    } else if (entries.isEmpty) {
      stageHeight = isPortrait ? 196 : 210;
    } else if (_viewMode == VersionViewMode.list) {
      stageHeight = entries.length * _listRowHeight;
    } else {
      stageHeight = _estimatedGridHeight(entries.length, columns: columns);
    }

    final contentHeight =
        pagePadding + // 顶部页内衬
        cardHeight +
        AppSpacing.group + // 卡到工具条
        toolbarHeight +
        AppSpacing.group + // 工具条到内容
        stageHeight +
        AppSpacing.section; // 内容到页底
    // 竖屏底部浮岛占位（ShellBottomNavSpacer 展开态）
    final bottomReserve = isPortrait ? 96.0 : 0.0;
    return (contentHeight + bottomReserve - viewportHeight).clamp(
      0.0,
      double.infinity,
    );
  }

  /// 当前目录介绍卡：磨砂身份卡 + 「标题即切换器」+ 右下操作区。
  ///
  /// 规范「页内导航 · 手段 3」：目录切换收进卡标题下拉；低频目录操作
  /// （刷新 / 重命名 / 删除）收进卡右下操作区，不再占用页内顶栏。
  /// 切目录时长 / 曲线保持原来的 300ms 淡入上移 + 内容整段过渡
  ///
  /// 交互：**只有上部「版本介绍」是目录切换热区**（文件夹图标 + 标题 + 路径，
  /// 等同点标题）；底部「计数 + 刷新 / 更多」那行不参与整卡点击。上部热区里的
  /// 标题 / 刷新 / 更多各自是更深的 InkWell，会接走自己的点击；
  /// Enter / Space 由 [FocusableActionDetector] 走同一个 [_openFoldSwitcher]。
  Widget _buildDirectoryCard(MainLayoutTier tier) {
    final fold = _versionFolds[_index];
    final isPortrait = tier == MainLayoutTier.narrow;
    final liked = fold.versions.where((version) => version.like).length;

    // 上部：只有这一块是点击 / 悬停 / 键盘焦点区域
    final header = Builder(
      builder: (cardAnchorContext) {
        return Semantics(
          button: true,
          label:
              '当前目录 ${fold.tag}，${fold.versions.length} 个版本，$liked 个收藏；点击切换目录',
          child: FocusableActionDetector(
            focusNode: _directoryCardFocusFor(_index),
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  _openFoldSwitcher(cardAnchorContext);
                  return null;
                },
              ),
            },
            child: CuPressable(
              onTap: () => _openFoldSwitcher(cardAnchorContext),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.panel),
              ),
              // 只覆盖上部版本介绍区（含卡片上/左/右内衬）；底部行不在热区
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.group,
                AppSpacing.group,
                AppSpacing.group,
                0,
              ),
              child: Row(
                spacing: AppSpacing.group,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFoldIcon(),
                  Expanded(child: _buildFoldIdentity(fold, isPortrait, liked)),
                ],
              ),
            ),
          ),
        );
      },
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        // 底部行：计数 + 刷新 / 更多；**不属于**上部切换热区
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.group,
            AppSpacing.related,
            AppSpacing.group,
            AppSpacing.group,
          ),
          child: Row(
            children: [
              Expanded(
                child: !isPortrait
                    ? _buildFoldCounts(fold, liked)
                    : SizedBox.shrink(),
              ),
              _buildCardActions(),
            ],
          ),
        ),
      ],
    );

    final card = CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      // 内衬已拆到上部热区 / 底部行各自 padding：卡片尺寸保持不变
      padding: EdgeInsets.zero,
      child: content,
    );
    return _sectionEnter(
      0,
      card,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
    );
  }

  /// 卡面小操作按钮：与顶栏按钮同档热区（[_navActionSize]），危险色可选
  Widget _buildCardAction({
    required IconData icon,
    required String hint,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: hint,
      child: CuPressable(
        onTap: onTap,
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: _navActionSize,
          height: _navActionSize,
          child: Icon(
            icon,
            size: AppIconSize.inline,
            color: danger ? colors.error : colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFoldIcon() {
    final colors = AppColors.of(context);
    return Container(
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
        Icons.folder_outlined,
        size: AppIconSize.item,
        color: colors.itemSecondary,
      ),
    );
  }

  Widget _buildFoldIdentity(VersionFold fold, bool isPortrait, int liked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDefault = _index == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Flexible(child: _buildFoldSwitcher(fold)),
            CuBadge(
              label: isDefault ? '默认' : '自定义',
              tone: isDefault ? CuBadgeTone.accent : CuBadgeTone.neutral,
            ),
          ],
        ),
        Text(
          formatPathForWrap(fold.resolvedPath),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            color: colors.itemHint,
            fontFamily: 'Consolas',
            fontFamilyFallback: const ['Courier New', 'monospace'],
          ),
        ),
        if (isPortrait)
          Text(
            '${fold.versions.length} 个版本 · $liked 个收藏',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
      ],
    );
  }

  Widget _buildFoldCounts(VersionFold fold, int liked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: .center,
      spacing: AppSpacing.group,
      children: [
        Text(
          '${fold.versions.length} 个版本',
          maxLines: 1,
          style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
        ),
        Text(
          '$liked 个收藏',
          maxLines: 1,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  /// 刷新按钮：图标 16、热区默认 [_navActionSize]（标准档顶栏 36）；
  /// 宽屏侧栏标题行传 [_railHeaderActionSize]（28）缩按钮不缩图标；
  /// 窄屏的刷新入口并进「更多」菜单里
  Widget _buildRefreshButton({double size = _navActionSize}) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: '刷新目录',
      child: CuPressable(
        onTap: () => _updateView(forceRefresh: true),
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            Icons.refresh_rounded,
            size: AppIconSize.inline,
            color: colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  /// 打开目录切换菜单：标题点击与身份卡整卡点击共用同一入口
  void _openFoldSwitcher(BuildContext anchorContext) {
    VersionSelectPage.foldSwitcherOpens++;
    ContextMenu.showBelow(
      context: anchorContext,
      entries: _buildFoldSwitcherEntries(),
      relocateOnReopen: true,
    );
  }

  /// 身份卡标题：标题即切换器（规范手段 3）。点标题在正下方弹 [ContextMenu]，
  /// 列表项 = 各目录（图标 + 名称 + 版本数），底部保留添加 / 导入 / 扫描入口
  Widget _buildFoldSwitcher(VersionFold fold) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Builder(
      builder: (anchorContext) {
        return HintLayer(
          hint: '切换目录',
          child: CuPressable(
            onTap: () => _openFoldSwitcher(anchorContext),
            borderRadius: AppRadius.controlShape,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.tight,
              vertical: AppSpacing.inline,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.tight,
              children: [
                Flexible(
                  child: Text(
                    fold.tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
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
        );
      },
    );
  }

  /// 标题下拉的条目：各目录（图标 + 名称 + 版本数）+ 底部创建 / 导入 / 扫描
  List<ContextMenuEntry> _buildFoldSwitcherEntries() {
    final colors = AppColors.of(context);
    return [
      for (var i = 0; i < _versionFolds.length; i++)
        ContextMenuAction(
          // 与普通条目同一套图标渲染：图标槽边长 = ContextMenuStyle.iconSize
          // （AppIconSize.inline），选中行保留强调色 + 行尾打勾
          leading: Icon(
            i == _index ? Icons.folder_rounded : Icons.folder_outlined,
            size: AppIconSize.inline,
            color: i == _index ? colors.interactive : colors.itemSecondary,
          ),
          label:
              '${_versionFolds[i].tag} · ${_versionFolds[i].versions.length} 个版本',
          checked: i == _index,
          onSelected: () => _switchFold(i),
        ),
      if (isDesktop) const ContextMenuDivider(),
      ContextMenuAction(
        icon: Icons.create_new_folder_outlined,
        label: isDesktop ? '添加新目录' : '新建分类',
        onSelected: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        ContextMenuAction(
          icon: Icons.file_upload_outlined,
          label: '导入本地游戏',
          onSelected: _importLocalGame,
        ),
        ContextMenuAction(
          icon: Icons.sports_esports,
          label: '扫描 Steam 版',
          onSelected: _scanSteamVersions,
        ),
      ],
    ];
  }

  /// 身份卡右下操作区：刷新 + 更多（目录级操作）
  Widget _buildCardActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        _buildCardAction(
          icon: Icons.refresh_rounded,
          hint: '刷新目录',
          onTap: () => _updateView(forceRefresh: true),
        ),
        _buildCardMoreMenu(),
      ],
    );
  }

  /// 身份卡「更多」：重命名 / 删除目录（删除仅非默认目录出现，危险色）
  Widget _buildCardMoreMenu() {
    return CuMenuButton(
      size: _navActionSize,
      hint: '目录操作',
      items: [
        CuMenuItem(
          icon: Icons.drive_file_rename_outline,
          label: '重命名目录',
          onSelected: () => _renameFold(_index),
        ),
        if (_index != 0)
          CuMenuItem(
            icon: Icons.delete_outline,
            label: '删除目录',
            danger: true,
            onSelected: () => _deleteFold(_index),
          ),
      ],
    );
  }

  /// 分类页签 + 严格同高的项目原生搜索 / 排序 / 视图切换控制栏
  ///
  /// 页签行、搜索、排序、视图按路由槽位 2 / 3 / 4 依次入场（与整页转场同一根时钟），
  /// 顺序上先页签、再搜索、最后两个右侧控件，避免整条工具条同时动
  Widget _buildFilterToolbar(
    MainLayoutTier tier, {
    required double availableWidth,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    // 主内容区不足 520（标准窗带左侧目录栏时常见 430~500）改用紧凑标签，避免 CuTabBar 溢出
    final compactTabs = isPortrait || availableWidth < 520;
    final stackControls = isPortrait || availableWidth < 460;
    final names = const ['全部', '原版', 'Copper', '测试'];

    final search = _sectionEnter(2, _buildSearchField());
    final sort = _sectionEnter(3, _buildSortSelector(expanded: stackControls));
    final view = _sectionEnter(4, _buildViewSwitch());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        _sectionEnter(
          1,
          CuTabBar(
            tabs: [
              for (var i = 0; i < names.length; i++)
                compactTabs ? names[i] : '${names[i]} (${_countCategory(i)})',
            ],
            value: _category,
            onTap: _setCategory,
            trailing: _buildLikeToggle(compactTabs),
          ),
        ),
        if (stackControls)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              search,
              Row(
                spacing: AppSpacing.related,
                children: [
                  Expanded(child: sort),
                  view,
                ],
              ),
            ],
          )
        else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: search),
              sort,
              view,
            ],
          ),
      ],
    );
  }

  /// 搜索框 / 排序 / 视图切换三者统一高度：对齐版本设置分项（[AppControlHeight.standard]）
  static const double _toolbarControlHeight = AppControlHeight.standard;

  /// 复用公共 [CuSearchField]：与排序下拉、视图分段严格同高
  Widget _buildSearchField() {
    return CuSearchField(
      controller: _searchController,
      hintText: '搜索版本名称、发行号或路径…',
      height: _toolbarControlHeight,
    );
  }

  /// 使用项目原生 [CuSelect]（基于 [DropdownLayer]）
  Widget _buildSortSelector({required bool expanded}) {
    return SizedBox(
      height: _toolbarControlHeight,
      child: CuSelect<VersionSortMode>(
        value: _sortMode,
        expanded: expanded,
        width: expanded ? double.infinity : 122,
        onChanged: _setSortMode,
        options: [
          for (final mode in VersionSortMode.values)
            CuSelectOption(
              value: mode,
              label: mode.label,
              icon: Icons.sort_rounded,
            ),
        ],
      ),
    );
  }

  Widget _buildViewSwitch() {
    return CuViewModeSwitch(
      height: _toolbarControlHeight,
      mode: _viewMode == VersionViewMode.cards
          ? CuCollectionViewMode.cards
          : CuCollectionViewMode.list,
      onChanged: (mode) => _setViewMode(
        mode == CuCollectionViewMode.cards
            ? VersionViewMode.cards
            : VersionViewMode.list,
      ),
    );
  }

  Widget _buildLikeToggle(bool isPortrait) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final liked = _versionFolds.isEmpty
        ? 0
        : _versionFolds[_index].versions.where((v) => v.like).length;

    final toggle = CuPressable(
      selected: _likeOnly,
      selectedColor: colors.selectedBackground,
      onTap: _toggleLikeOnly,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(
            _likeOnly ? Icons.star_rounded : Icons.star_outline_rounded,
            size: AppIconSize.inline,
            color: _likeOnly ? colors.interactive : colors.itemSecondary,
          ),
          if (!isPortrait)
            Text(
              '收藏 $liked',
              style: textTheme.labelMedium?.copyWith(
                color: _likeOnly ? colors.itemPrimary : colors.itemSecondary,
              ),
            ),
        ],
      ),
    );

    if (!isPortrait) return toggle;
    return HintLayer(hint: '只看收藏（$liked 个）', child: toggle);
  }

  /// 版本内容区（三层舞台嵌套：外层路由 → 中层数据/分类分项 → 内层视图形态分项）
  ///
  /// - 中层 `SectionStage` 响应目录 / 分类（按 Tab 左右方向滑）/ 收藏 / 排序 / 骨架与空态切换；
  ///   挂 `parentSlotOffset: 3` 顺延排在路由页头之后
  /// - 内层 `SectionStage` 独立响应「卡片 ↔ 列表」视图切换（纵向轻浮），不惊动中层分类舞台；
  ///   快切分类紧接切视图或进出路由时，三层舞台通过 `StageMotion` 实时叠加、处处连续
  Widget _buildVersionStage({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final isLoading = _read == null;
    final rows = isLoading ? null : _visibleEntries();
    final isEmpty = rows != null && rows.isEmpty;
    if (isEmpty && !_wasEmpty) _emptyGeneration++;
    _wasEmpty = isEmpty;

    final dataStageId =
        'version-data-$_index-$_dataEpoch-'
        '${isLoading
            ? 'loading'
            : isEmpty
            ? 'empty-$_emptyGeneration'
            : 'ready'}';

    return SectionStage.section(
      stageId: dataStageId,
      direction: _dataDirection,
      parentSlotOffset: 2,
      child: isEmpty
          ? _buildEmptyState(tier == MainLayoutTier.narrow)
          : SectionStage.view(
              stageId: 'version-view-${_viewMode.name}',
              child: _buildVersionContent(
                tier: tier,
                availableWidth: availableWidth,
                rows: rows,
              ),
            ),
    );
  }

  Widget _buildVersionContent({
    required MainLayoutTier tier,
    required double availableWidth,
    required List<(Mindustry, _VersionEntry)>? rows,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    if (rows == null) {
      return _buildSkeleton(
        isPortrait: isPortrait,
        availableWidth: availableWidth,
      );
    }

    if (rows.isEmpty) return _buildEmptyState(isPortrait);

    if (_viewMode == VersionViewMode.list) {
      return _buildListView(rows: rows, isPortrait: isPortrait);
    }
    return _buildCardGrid(
      rows: rows,
      isPortrait: isPortrait,
      availableWidth: availableWidth,
    );
  }

  Widget _buildCardGrid({
    required List<(Mindustry, _VersionEntry)> rows,
    required bool isPortrait,
    required double availableWidth,
  }) {
    final columns = _gridColumns(
      isPortrait: isPortrait,
      availableWidth: availableWidth,
    );

    final groups = <List<(int, Mindustry, _VersionEntry)>>[];
    for (var i = 0; i < rows.length; i += columns) {
      groups.add([
        for (var j = i; j < i + columns && j < rows.length; j++)
          (j, rows[j].$1, rows[j].$2),
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        for (final group in groups)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.related,
            children: [
              for (final item in group)
                Expanded(
                  child: _buildVersionCard(
                    waveSlot: CuCollectionView.waveSlot(
                      item.$1,
                      columns: columns,
                    ),
                    version: item.$2,
                    entry: item.$3,
                  ),
                ),
              for (var empty = group.length; empty < columns; empty++)
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
      ],
    );
  }

  /// 版本卡片：外层包 [CuContextMenuOrSheet]，支持右键 / 长按与 `···` 相同的快捷菜单
  Widget _buildVersionCard({
    required int waveSlot,
    required Mindustry version,
    required _VersionEntry entry,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final source = versionSourceOf(version);
    final timeInfo = version.playTime != null
        ? '${_formatPlayTime(version.playTime)} · ${_formatLastLaunch(version.lastLaunchTime)}'
        : '尚未启动过';

    final card = CuContextMenuOrSheet(
      menuBuilder: (_) => _versionContextEntries(version),
      child: SizedBox(
        height: _cardHeight,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            border: Border.all(
              color: isCurrent
                  ? colors.interactive.withAlpha(colors.isDark ? 160 : 180)
                  : colors.border,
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
          child: Container(
            decoration: BoxDecoration(
              color: isCurrent
                  ? colors.selectedBackground.withAlpha(colors.isDark ? 92 : 98)
                  : null,
              borderRadius: AppRadius.panelShape,
            ),
            child: CuPressable(
              selected: isCurrent,
              selectedColor: Colors.transparent,
              onTap: () => _select(version),
              borderRadius: AppRadius.panelShape,
              padding: const EdgeInsets.all(AppSpacing.group),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: AppSpacing.related,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colors.lowBackgroundOnCard,
                          borderRadius: AppRadius.itemShape,
                          border: Border.all(color: colors.border),
                        ),
                        child: VersionIcon(
                          version: version,
                          height: 36,
                          fallbackScale: 0.82,
                          fit: BoxFit.contain,
                          borderRadius: AppRadius.itemShape,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.inline,
                          children: [
                            Text(
                              version.tag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: colors.itemPrimary,
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            Row(
                              spacing: AppSpacing.tight,
                              children: [
                                Flexible(
                                  child: Text(
                                    version.displayRelease,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.itemSecondary,
                                    ),
                                  ),
                                ),
                                CuBadge(label: source.label, tone: source.tone),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CuPressable(
                            onTap: () => _collect(version),
                            borderRadius: AppRadius.controlShape,
                            child: SizedBox(
                              width: 28,
                              height: 28,
                              child: Icon(
                                version.like
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 18,
                                color: version.like
                                    ? colors.interactive
                                    : colors.itemHint,
                              ),
                            ),
                          ),
                          CuMenuButton(
                            size: 28,
                            items: _versionMenuItems(version),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      if (isCurrent)
                        const CuBadge(label: '当前', tone: CuBadgeTone.accent),
                      if (_hasCloudSave(version))
                        const CuBadge(label: '云存档', tone: CuBadgeTone.note),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.tight + AppSpacing.inline,
                          vertical: AppSpacing.inline,
                        ),
                        decoration: BoxDecoration(
                          color: colors.lowBackgroundOnCard,
                          borderRadius: AppRadius.controlShape,
                        ),
                        child: Text(
                          _isolationLabel(version),
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          timeInfo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        size: 12,
                        color: colors.itemHint,
                      ),
                      Expanded(
                        child: Text(
                          entry.jarLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemHint,
                            fontFamily: 'Consolas',
                            fontFamilyFallback: const [
                              'Courier New',
                              'monospace',
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return StageItem(
      key: ValueKey('version-card-$_index-$_dataEpoch-${version.id}'),
      slot: waveSlot,
      duration: const Duration(milliseconds: 400),
      transitionBuilder: StageTransitions.depthSlide(),
      child: card,
    );
  }

  /// 紧凑列表模式：背景卡面挂 slot 0 独立景深浮现，行条目从 slot 1 依次错位入场，
  /// 两者同级铺在 Stack 中，既保留统一卡面边框与圆角，又不产生嵌套双倍压暗或双倍位移
  Widget _buildListView({
    required List<(Mindustry, _VersionEntry)> rows,
    required bool isPortrait,
  }) {
    return Stack(
      children: [
        Positioned.fill(
          child: StageItem(
            key: ValueKey('version-list-surface-$_index-$_dataEpoch'),
            slot: 0,
            transitionBuilder: StageTransitions.depthSlide(
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: DecoratedBox(decoration: _cardSurfaceDecoration()),
          ),
        ),
        ClipRRect(
          borderRadius: AppRadius.panelShape,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rows.length; i++)
                _buildListRow(
                  index: i,
                  last: i == rows.length - 1,
                  isPortrait: isPortrait,
                  row: rows[i],
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 本地判断版本是否开启云存档或存在云存档绑定（只读本地状态，零网络阻塞）
  bool _hasCloudSave(Mindustry version) =>
      CloudSaveService.isEnabled(version) ||
      CloudSaveService.localState(version) != null;

  Widget _buildListRow({
    required int index,
    required bool last,
    required bool isPortrait,
    required (Mindustry, _VersionEntry) row,
  }) {
    final (version, entry) = row;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final rowWidget = CuContextMenuOrSheet(
      menuBuilder: (_) => _versionContextEntries(version),
      child: VersionRow(
        version: version,
        current: isCurrent,
        selected: isCurrent,
        showPath: !isPortrait,
        pathLabel: entry.jarLabel,
        cloudSave: _hasCloudSave(version),
        showDivider: !last,
        onTap: () => _select(version),
        onToggleLike: () => _collect(version),
        menuItems: _versionMenuItems(version),
      ),
    );

    return StageItem(
      key: ValueKey('version-row-$_index-$_dataEpoch-${version.id}'),
      slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
      transitionBuilder: StageTransitions.fadeSlide(),
      child: rowWidget,
    );
  }

  Widget _buildSkeleton({
    required bool isPortrait,
    required double availableWidth,
  }) {
    final count = _versionFolds.isEmpty
        ? 3
        : _versionFolds[_index].versions.length.clamp(1, 6);

    final Widget skeleton;
    if (_viewMode == VersionViewMode.list) {
      skeleton = Container(
        decoration: _cardSurfaceDecoration(),
        clipBehavior: Clip.antiAlias,
        child: VersionSkeletonList(count: count, showPath: !isPortrait),
      );
    } else {
      final columns = _gridColumns(
        isPortrait: isPortrait,
        availableWidth: availableWidth,
      );
      skeleton = _VersionCardSkeletonGrid(
        count: count,
        columns: columns,
        cardHeight: _cardHeight,
      );
    }

    // 读取骨架：纯淡入（骨架自身已带呼吸脉冲），换目录 / 刷新通过内层舞台平滑交接
    return StageItem(
      key: ValueKey('version-select-skeleton-$_index-$_dataEpoch'),
      slot: 0,
      transitionBuilder: StageTransitions.fade(),
      child: skeleton,
    );
  }

  Widget _buildEmptyState(bool isPortrait) {
    final hasFilters = _likeOnly || _category != 0 || _searchQuery.isNotEmpty;
    final title = _searchQuery.isNotEmpty
        ? '没有匹配「$_searchQuery」的版本'
        : _likeOnly
        ? '还没有收藏的版本'
        : '这个分类下还没有版本';
    final message = _searchQuery.isNotEmpty
        ? '换个关键词试试，或清空筛选条件'
        : _likeOnly
        ? '点版本卡片右上角的星标即可收进收藏'
        : '导入本地游戏，或添加一个已有游戏目录';

    final empty = Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        // 窄屏原 190 在 Microsoft YaHei UI 字重下会比内容矮 2px（骨架行溢出），
        // 补到 196 留出余量；横屏 210 不变
        height: isPortrait ? 196 : 210,
        child: CuEmptyState(
          icon: _searchQuery.isNotEmpty
              ? Icons.search_off_rounded
              : Icons.inbox_outlined,
          title: title,
          message: message,
          action: Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            alignment: WrapAlignment.center,
            children: [
              if (hasFilters)
                CuButton(
                  label: '清空筛选',
                  icon: Icons.filter_alt_off_outlined,
                  onTap: _clearFilters,
                ),
              if (!hasFilters && isDesktop)
                CuButton(
                  label: '导入本地游戏',
                  icon: Icons.file_upload_outlined,
                  onTap: _importLocalGame,
                ),
              if (!hasFilters)
                CuButton(
                  kind: CuButtonKind.plain,
                  label: isDesktop ? '添加新目录' : '新建分类',
                  icon: Icons.create_new_folder_outlined,
                  onTap: isDesktop ? _addNewFold : _addNewCategory,
                ),
            ],
          ),
        ),
      ),
    );

    // 空态入场：旧内容由 SectionStage 淡出退清，空态带轻微景深浮现；
    // Key 用「进入空态代数」，输入过滤持续为空时不重播
    return StageItem(
      key: ValueKey('version-select-empty-$_index-$_emptyGeneration'),
      slot: 0,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.97,
        exitEnd: 0.98,
      ),
      child: empty,
    );
  }
}

/// 卡片网格骨架屏：随单条呼吸动画控制器脉冲，读完后随组件卸载自动释放 ticker
class _VersionCardSkeletonGrid extends StatefulWidget {
  const _VersionCardSkeletonGrid({
    required this.count,
    required this.columns,
    required this.cardHeight,
  });

  final int count;
  final int columns;
  final double cardHeight;

  @override
  State<_VersionCardSkeletonGrid> createState() =>
      _VersionCardSkeletonGridState();
}

class _VersionCardSkeletonGridState extends State<_VersionCardSkeletonGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_pulse.value);
        final blockColor = colors.highBackgroundOnCard.withValues(
          alpha: 0.42 + 0.42 * t,
        );
        final rows = <Widget>[];
        for (var i = 0; i < widget.count; i += widget.columns) {
          rows.add(
            Row(
              spacing: AppSpacing.related,
              children: [
                for (var j = i; j < i + widget.columns && j < widget.count; j++)
                  Expanded(child: _buildSkeletonCard(blockColor)),
                for (
                  var empty = (widget.count - i).clamp(0, widget.columns);
                  empty < widget.columns;
                  empty++
                )
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: rows,
        );
      },
    );
  }

  Widget _buildSkeletonCard(Color blockColor) {
    final colors = AppColors.of(context);
    return SizedBox(
      height: widget.cardHeight,
      child: Container(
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
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              spacing: AppSpacing.related,
              children: [
                _bar(blockColor, width: 36, height: 36, radius: AppRadius.item),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.tight,
                    children: [
                      FractionallySizedBox(
                        widthFactor: 0.65,
                        child: _bar(blockColor, height: 12),
                      ),
                      FractionallySizedBox(
                        widthFactor: 0.42,
                        child: _bar(blockColor, height: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            FractionallySizedBox(
              widthFactor: 0.52,
              child: _bar(blockColor, height: 12),
            ),
            FractionallySizedBox(
              widthFactor: 0.78,
              child: _bar(blockColor, height: 10),
            ),
          ],
        ),
      ),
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
