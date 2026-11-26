import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/path_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/material.dart';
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

  /// 清空缓存与统计（测试隔离用）
  @visibleForTesting
  static void resetCacheForTesting() {
    _VersionSelectPageState._foldCache.clear();
    _VersionSelectPageState._cacheAwayDeadline = null;
    cacheHits = 0;
    cacheMisses = 0;
    routeEvents = 0;
    clock = DateTime.now;
    _VersionSelectPageState._index = 0;
  }

  @override
  State<StatefulWidget> createState() => _VersionSelectPageState();
}

class _VersionSelectPageState extends State<VersionSelectPage> {
  static const Duration _itemEnterDuration = Duration(milliseconds: 260);
  static const int _itemEnterBaseDelayMs = 24;
  static const int _itemEnterStepDelayMs = 42;

  /// 页头 / 工具条 / 导航区这类整块组件的入场时长（与错峰基准同一档）
  static const Duration _sectionEnterDuration = Duration(milliseconds: 300);
  static const Offset _sectionEnterOffset = Offset(0, 0.06);

  /// 导航区小号按钮边长：热区 36（用户要求“变小一点”、热区不小于 36）
  static const double _navActionSize = 36;

  /// 宽屏侧栏标题行里的刷新按钮：只缩按钮热区、不缩图标
  static const double _railHeaderActionSize = 28;
  static const Duration _minimumReadDuration = Duration(milliseconds: 160);
  static const double _cardHeight = 128;
  static const double _wideRailWidth = 204;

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

  /// 内容切换代号：仅在目录切换、筛选变化或读取完成时自增，窗口换布局不变（硬切不重播）
  int _contentEpoch = 0;

  /// 进入空态的代数：只在「非空 → 空」那一刻自增。
  /// 输入过滤连续为空时不自增，空态入场不会逐字符重播
  int _emptyGeneration = 0;
  bool _wasEmpty = false;

  /// 首轮页面入场是否已经走完：走完之后新出现的整块组件（如宽屏侧栏）
  /// 在档位切换时直接硬切，不再补播入场
  bool _firstEnterDone = false;
  Timer? _firstEnterTimer;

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
    if (_versionFolds.isEmpty) {
      defaultVersionFold();
    }
    if (_versionFolds.isNotEmpty && _index >= _versionFolds.length) {
      _index = _versionFolds.length - 1;
    }
    _searchController.addListener(_onSearchChanged);
    // 首轮入场总时长：末位延迟（24 + 5×42）+ 300 ≈ 534ms，留余量后置位
    _firstEnterTimer = Timer(const Duration(milliseconds: 620), () {
      _firstEnterTimer = null;
      _firstEnterDone = true;
    });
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
    _firstEnterTimer?.cancel();
    _firstEnterTimer = null;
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

    if (cacheValid) {
      if (initial) {
        _index = safeIndex;
        _read = cached.entries;
        return;
      }
      setState(() {
        _index = safeIndex;
        _read = cached.entries;
        _contentEpoch++;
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
        _contentEpoch++;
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
        _contentEpoch++;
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
    _loadFold(index);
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
    final metaBefore = foldBefore == null ? null : _foldMetaSignature(foldBefore);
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
        addNotice(icon: Icons.close, title: '添加失败', content: '所选路径不是存在的文件夹');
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
      addLog(.info, '扫描目录 [$folderPath]：${scanned.length} 个游戏版本', tag: 'Version');
    }
    addNotice(
      icon: Icons.search,
      title: '成功添加目录',
      content: scanned.isNotEmpty ? '在目录中找到${scanned.length} 个游戏版本' : null,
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
        addNotice(icon: Icons.close, title: '新建失败', content: '无法在应用目录下创建分类文件夹');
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
      addNotice(
        icon: Icons.search_off,
        title: '没找到 Steam 版',
        content: '确认 Steam 里装过 Mindustry；装在别处可以改用「添加新目录」指到它的安装目录',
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
    await _loadFold(
      steamIndex == -1 ? _index : steamIndex,
      forceRefresh: true,
    );
    addNotice(
      icon: Icons.sports_esports,
      title: '找到 ${installs.length} 个 Steam 版',
      content: [
        if (added.isNotEmpty) '已加入：${added.join('、')}',
        if (refreshed.isNotEmpty) '已刷新：${refreshed.join('、')}',
      ].join('\n'),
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
    setState(() {
      _category = category;
      _contentEpoch++;
    });
  }

  void _toggleLikeOnly() {
    setState(() {
      _likeOnly = !_likeOnly;
      _contentEpoch++;
    });
  }

  void _setSortMode(VersionSortMode mode) {
    if (mode == _sortMode) return;
    setState(() {
      _sortMode = mode;
      _contentEpoch++;
    });
  }

  void _setViewMode(VersionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() {
      _viewMode = mode;
      _contentEpoch++;
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _category = 0;
      _likeOnly = false;
      _searchQuery = '';
      _contentEpoch++;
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
    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      narrowTopBar: _buildDirectoryTopBar(compact: true, entranceId: 'topbar'),
      standardTopBar: _buildDirectoryTopBar(
        compact: false,
        entranceId: 'topbar',
      ),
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

  /// 页内整块组件的错峰入场：淡入 + 轻微上移，延迟沿 24 / 42 的基准递增。
  ///
  /// [onceKey] 记在路由的 PageStorage 里：窄 / 标准 / 宽档位切换重建子树时
  /// 直接硬切显示（op 恒 1），不会重播入场；首轮入场走完之后才第一次出现的
  /// 组件（如宽屏侧栏）也直接硬切，不把窗口换档当成一次入场
  Widget _sectionEnter(String id, int order, Widget child) {
    return AppearItem(
      key: ValueKey('version-select-enter-$id'),
      onceKey: 'version-select-enter-$id',
      animate: !_firstEnterDone,
      duration: _sectionEnterDuration,
      delayMs: _itemEnterBaseDelayMs + order * _itemEnterStepDelayMs,
      offset: _sectionEnterOffset,
      curve: Curves.easeOutCubic,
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
        key: const ValueKey('version-select-rail-card'),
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
              key: const ValueKey('version-select-rail-header'),
              title: isDesktop ? '目录列表' : '分类列表',
              // 刷新按钮从侧栏底部移到标题行，右对齐；按钮本身比顶栏那档小一号
              trailing: [
                _buildRefreshButton(size: _railHeaderActionSize),
              ],
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.related,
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
    return _sectionEnter('rail', 0, rail);
  }

  /// 宽屏侧栏底部操作：添加 / 导入 / 扫描沉底；刷新在标题行，
  /// 重命名 / 删除移进目录身份卡。操作组上方补一条 1px 分割线，
  /// 与卡片内其它分割线同口径（[AppColors.border] + [AppBorderWidth.hairline]）
  List<Widget> _buildRailActionTiles() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        key: const ValueKey('version-select-rail-actions-divider'),
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      VersionActionTile(
        key: const ValueKey('rail-action-add'),
        icon: Icons.create_new_folder_outlined,
        label: isDesktop ? '添加新目录' : '新建分类',
        onTap: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        VersionActionTile(
          key: const ValueKey('rail-action-import'),
          icon: Icons.file_upload_outlined,
          label: '导入本地游戏',
          onTap: _importLocalGame,
        ),
        VersionActionTile(
          key: const ValueKey('rail-action-scan'),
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

  /// 顶部目录切换条：窄屏与标准屏共用，目录名直接铺成一排，一次点击即可切换
  ///
  /// 标准 / 窄屏没有页内侧栏，身份卡上的「刷新 / ⋯ 更多」移到这里、固定在胶囊行右侧
  Widget _buildDirectoryTopBar({
    required bool compact,
    required String entranceId,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final fold = _versionFolds[_index];
    final horizontalPadding = compact ? AppSpacing.group : AppSpacing.section;

    final row = Row(
      spacing: AppSpacing.related,
      children: [
        if (!compact) ...[
          Icon(
            Icons.folder_copy_outlined,
            size: AppIconSize.inline,
            color: colors.itemHint,
          ),
          Text(
            '目录',
            style: textTheme.labelMedium?.copyWith(color: colors.itemHint),
          ),
        ],
        Expanded(
          child: CuSingleChildScrollView(
            scrollDirection: Axis.horizontal,
            // 顶栏矮，滚动条会压在胶囊上；放不下时由两端渐隐提示可横向滚动
            showScrollbar: false,
            child: Row(
              spacing: AppSpacing.tight,
              children: [
                for (var i = 0; i < _versionFolds.length; i++)
                  _AnimatedDirectoryChip(
                    label: _versionFolds[i].tag,
                    selected: i == _index,
                    onTap: () => _switchFold(i),
                  ),
                CuChip(
                  label: isDesktop ? '新目录' : '新分类',
                  icon: Icons.add_rounded,
                  onTap: isDesktop ? _addNewFold : _addNewCategory,
                ),
              ],
            ),
          ),
        ),
        if (compact)
          // 窄屏只留一个「更多」：刷新并进菜单，给胶囊行腾出宽度
          _buildFoldMenu(fold, includeRefresh: true)
        else
          // 标准档两个按钮整体缩小、间距收紧，减少横向占用
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              _buildRefreshButton(),
              _buildFoldMenu(fold),
            ],
          ),
      ],
    );

    final bar = Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        AppSpacing.tight,
        horizontalPadding,
        AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
      ),
      // 第五批：窄屏去掉上一轮加的「分类列表」标题行，胶囊行直接贴顶；
      // 标准档保持原位「目录」前缀，不受影响
      child: row,
    );
    return _sectionEnter(entranceId, 0, bar);
  }

  /// 主滚动区：滚动条由 [CuListView] 内建绘制。
  ///
  /// 传入 [estimatedMaxScrollExtent]（估计式）：thumb 长度按页面已知的固定高度
  /// 预算算，不等惰性列表精确量完，列表刚打开时缩略长度不会先长后短地跳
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
            _buildDirectoryCard(tier),
            const SizedBox(height: AppSpacing.group),
            _buildFilterToolbar(tier, availableWidth: contentWidth),
            const SizedBox(height: AppSpacing.group),
            _buildVersionStage(tier: tier, availableWidth: contentWidth),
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

    // 目录身份卡：窄屏身份列 3 行、横屏 2 行 + 右侧计数列
    final cardHeight = isPortrait ? 124.0 : 96.0;
    // 分类页签 + 搜索 / 排序 / 视图：窄屏两行、横屏一行
    final toolbarHeight = isPortrait ? 150.0 : 98.0;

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

  /// 当前目录介绍卡：沿用上一版磨砂身份卡样式，切目录时带轻滑动过渡。
  ///
  /// 第四批：重命名 / 删除是对「这个目录」的操作，从侧栏操作区移进卡面右侧
  /// （删除仅非默认目录出现，危险色 + 二次确认）；刷新与更多仍在导航区
  Widget _buildDirectoryCard(MainLayoutTier tier) {
    final fold = _versionFolds[_index];
    final isPortrait = tier == MainLayoutTier.narrow;
    final liked = fold.versions.where((version) => version.like).length;
    final isDefaultFold = _index == 0;

    final card = CuFrostedPanel(
      key: const ValueKey('version-select-directory-card'),
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.group),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        reverseDuration: const Duration(milliseconds: 160),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) {
          // 目录切换：新卡内容轻微上移淡入，旧内容反向淡出，不做整卡重播
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previousChildren, ?currentChild],
        ),
        child: Row(
          key: ValueKey('fold-card-$_index-${fold.tag}'),
          spacing: AppSpacing.group,
          children: [
            _buildFoldIcon(),
            Expanded(child: _buildFoldIdentity(fold, isPortrait, liked)),
            if (!isPortrait) _buildFoldCounts(fold, liked),
            _buildFoldActions(isDefaultFold),
          ],
        ),
      ),
    );
    return _sectionEnter('header', 1, card);
  }

  /// 目录身份卡上的操作位：重命名 / 删除（默认目录不显示删除）
  Widget _buildFoldActions(bool isDefaultFold) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        _buildCardAction(
          key: const ValueKey('version-select-card-rename'),
          icon: Icons.drive_file_rename_outline,
          hint: '重命名目录',
          onTap: () => _renameFold(_index),
        ),
        if (!isDefaultFold)
          _buildCardAction(
            key: const ValueKey('version-select-card-delete'),
            icon: Icons.delete_outline,
            hint: '删除目录',
            danger: true,
            onTap: () => _deleteFold(_index),
          ),
      ],
    );
  }

  /// 卡面小操作按钮：与顶栏按钮同档热区（[_navActionSize]），危险色可选
  Widget _buildCardAction({
    required Key key,
    required IconData icon,
    required String hint,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: hint,
      child: CuPressable(
        key: key,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: AppSpacing.inline,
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
        key: const ValueKey('version-select-refresh'),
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

  /// `⋯` 目录操作菜单；窄屏把刷新也并进来（[includeRefresh]），
  /// 尺寸与刷新按钮同档（[_navActionSize]）
  Widget _buildFoldMenu(VersionFold fold, {bool includeRefresh = false}) {
    return CuMenuButton(
      key: const ValueKey('version-select-fold-menu'),
      size: _navActionSize,
      hint: '目录操作',
      items: [
        if (includeRefresh)
          CuMenuItem(
            icon: Icons.refresh_rounded,
            label: '刷新目录',
            onSelected: () => _updateView(forceRefresh: true),
          ),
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
        CuMenuItem(
          icon: Icons.create_new_folder_outlined,
          label: isDesktop ? '添加新目录' : '新建分类',
          onSelected: isDesktop ? _addNewFold : _addNewCategory,
        ),
        if (isDesktop) ...[
          CuMenuItem(
            icon: Icons.file_upload_outlined,
            label: '导入本地游戏',
            onSelected: _importLocalGame,
          ),
          CuMenuItem(
            icon: Icons.sports_esports,
            label: '扫描 Steam 版',
            onSelected: _scanSteamVersions,
          ),
        ],
      ],
    );
  }

  /// 分类页签 + 严格同高的项目原生搜索 / 排序 / 视图切换控制栏
  ///
  /// 页签行、搜索、排序、视图按 24 / 42 的错峰基准依次入场（仅首次进入），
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

    final search = _sectionEnter('search', 3, _buildSearchField());
    final sort = _sectionEnter(
      'sort',
      4,
      _buildSortSelector(expanded: stackControls),
    );
    final view = _sectionEnter('view', 5, _buildViewSwitch());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        _sectionEnter(
          'tabs',
          2,
          CuTabBar(
            tabs: [
              for (var i = 0; i < names.length; i++)
                compactTabs ? names[i] : '${names[i]} (${_countCategory(i)})',
            ],
            value: _category,
            onTap: _setCategory,
            trailing: _sectionEnter('like', 3, _buildLikeToggle(compactTabs)),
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

  /// 搜索框 / 排序 / 视图切换三者统一高度，横屏下严格齐平
  static const double _toolbarControlHeight = AppControlHeight.item;

  /// 使用项目原生 [OutlinedTextField]：自带铜风格边框过渡与自定义文本右键菜单
  Widget _buildSearchField() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: _toolbarControlHeight,
      child: OutlinedTextField(
        controller: _searchController,
        decoration: OutlinedInputDecoration(
          hintText: '搜索版本名称、发行号或路径…',
          hintStyle: textTheme.bodyMedium?.copyWith(color: colors.itemHint),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: 11.5,
          ),
          suffixIcon: _searchQuery.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.group),
                  child: Icon(
                    Icons.search_rounded,
                    size: AppIconSize.inline,
                    color: colors.itemHint,
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.tight),
                  child: CuPressable(
                    onTap: () => _searchController.clear(),
                    borderRadius: AppRadius.controlShape,
                    child: SizedBox(
                      width: AppControlHeight.iconButton,
                      height: AppControlHeight.iconButton,
                      child: Icon(
                        Icons.close_rounded,
                        size: AppIconSize.inline,
                        color: colors.itemSecondary,
                      ),
                    ),
                  ),
                ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 0,
            minHeight: 0,
          ),
        ),
      ),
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
    return SizedBox(
      width: 148,
      height: _toolbarControlHeight,
      child: CuSegment(
        options: const ['卡片', '列表'],
        icons: const [Icons.grid_view_rounded, Icons.view_agenda_outlined],
        value: _viewMode == VersionViewMode.cards ? 0 : 1,
        onChanged: (index) => _setViewMode(
          index == 0 ? VersionViewMode.cards : VersionViewMode.list,
        ),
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

  /// 版本内容区：目录切换 / 骨架到内容的平滑过渡，换窗口布局时不改 Key（硬切不重播）
  ///
  /// 空态用「进入空态代数」做 Key：只在非空 → 空的那一刻换一代，空态入场播一次；
  /// 输入过滤连续为空时 Key 不变，不会逐字符重播
  Widget _buildVersionStage({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final isLoading = _read == null;
    final rows = isLoading ? null : _visibleEntries();
    final isEmpty = rows != null && rows.isEmpty;
    if (isEmpty && !_wasEmpty) _emptyGeneration++;
    _wasEmpty = isEmpty;

    final stageKey = ValueKey(
      'version-stage-$_index-$_contentEpoch-'
      '${isLoading ? 'loading' : isEmpty ? 'empty-$_emptyGeneration' : 'ready'}',
    );

    return AnimatedSwitcher(
      // 入场交给卡片 / 空态自己的错峰动画，整层不再叠一道淡入；旧内容只做原地淡出
      duration: const Duration(milliseconds: 1),
      reverseDuration: const Duration(milliseconds: 120),
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final child in previousChildren)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: child),
              ),
            ?currentChild,
          ],
        );
      },
      child: KeyedSubtree(
        key: stageKey,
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
                    index: item.$1,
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

  /// 版本卡片：外层包 [ContextMenuField]，支持右键 / 长按与 `···` 相同的快捷菜单
  Widget _buildVersionCard({
    required int index,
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

    final card = ContextMenuField(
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

    return AppearItem(
      key: ValueKey('version-card-$_index-$_contentEpoch-${version.id}'),
      onceKey: 'version-card-$_index-$_contentEpoch-${version.id}',
      duration: _itemEnterDuration,
      delayMs: _itemEnterBaseDelayMs + index * _itemEnterStepDelayMs,
      offset: const Offset(0, 0.14),
      curve: Curves.easeOutCubic,
      child: card,
    );
  }

  /// 紧凑列表模式：复用 [VersionRow] 并补上 [ContextMenuField] 右键 / 长按菜单
  Widget _buildListView({
    required List<(Mindustry, _VersionEntry)> rows,
    required bool isPortrait,
  }) {
    return Container(
      decoration: _cardSurfaceDecoration(),
      clipBehavior: Clip.antiAlias,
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
    );
  }

  Widget _buildListRow({
    required int index,
    required bool last,
    required bool isPortrait,
    required (Mindustry, _VersionEntry) row,
  }) {
    final (version, entry) = row;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final rowWidget = ContextMenuField(
      menuBuilder: (_) => _versionContextEntries(version),
      child: VersionRow(
        version: version,
        current: isCurrent,
        selected: isCurrent,
        showPath: !isPortrait,
        pathLabel: entry.jarLabel,
        showDivider: !last,
        onTap: () => _select(version),
        onToggleLike: () => _collect(version),
        menuItems: _versionMenuItems(version),
      ),
    );

    return AppearItem(
      key: ValueKey('version-row-$_index-$_contentEpoch-${version.id}'),
      onceKey: 'version-row-$_index-$_contentEpoch-${version.id}',
      duration: _itemEnterDuration,
      delayMs: _itemEnterBaseDelayMs + index * _itemEnterStepDelayMs,
      offset: const Offset(0, 0.14),
      curve: Curves.easeOutCubic,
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

    // 读取骨架：淡入 + 轻微上移（骨架自身的呼吸脉冲照旧），换目录 / 刷新不硬切
    return AppearItem(
      key: ValueKey('version-select-skeleton-$_index-$_contentEpoch'),
      onceKey: 'version-select-skeleton-$_index-$_contentEpoch',
      duration: const Duration(milliseconds: 200),
      offset: const Offset(0, 0.03),
      curve: Curves.easeOutCubic,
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

    // 空态入场：内容淡出（stage 的 120ms 退场）→ 空态淡入 + 上移，不做硬切。
    // Key 用「进入空态代数」，输入过滤持续为空时不重播
    return AppearItem(
      key: ValueKey('version-select-empty-$_index-$_emptyGeneration'),
      onceKey: 'version-select-empty-$_index-$_emptyGeneration',
      duration: const Duration(milliseconds: 300),
      offset: const Offset(0, 0.10),
      curve: Curves.easeOutCubic,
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
                for (
                  var j = i;
                  j < i + widget.columns && j < widget.count;
                  j++
                )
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

/// 顶栏目录胶囊：在 [CuChip] 的「未选中 / 选中」两态之间做补间///
/// 胶囊住在横向滚动容器里，所以补间**只动颜色与图标交叉淡入淡出**，
/// 不碰尺寸 / 内衬 / 字宽（两态几何本来就一样），切换时滚动范围不会抖；
/// 时长与曲线对齐分项高亮的 300ms / easeInOutCubic
class _AnimatedDirectoryChip extends StatelessWidget {
  const _AnimatedDirectoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// 与 `CuSegment` 的选中高亮同一套时长 / 曲线
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Curves.easeInOutCubic;

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: selected ? 1 : 0),
      duration: _duration,
      curve: _curve,
      builder: (context, t, _) {
        // 中间帧前景色 = 两端选中色的插值；图标在两种形态之间交叉淡入淡出
        final foreground = Color.lerp(
          skin.textSecondary,
          skin.onAccentTint,
          t,
        )!;
        return CuPressable(
          key: ValueKey('directory-chip-$label'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(TemplateRadius.pill),
          backgroundColor: Color.lerp(Colors.transparent, skin.accentTint, t),
          padding: const EdgeInsets.symmetric(
            horizontal: TemplateSpace.sm,
            vertical: TemplateSpace.xs,
          ),
          child: Container(
            // 几何照抄 [TemplateChip]：外 8/4 内衬 + 内 8/3 内衬 + 1px 描边
            padding: const EdgeInsets.symmetric(
              horizontal: TemplateSpace.sm,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TemplateRadius.pill),
              border: Border.all(
                color: Color.lerp(skin.border, Colors.transparent, t)!,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TemplateSpace.xs,
              children: [
                SizedBox(
                  width: 13,
                  height: 13,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity: 1 - t,
                        child: Icon(
                          Icons.folder_outlined,
                          size: 13,
                          color: foreground,
                        ),
                      ),
                      Opacity(
                        opacity: t,
                        child: Icon(
                          Icons.folder_rounded,
                          size: 13,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  label,
                  style: TemplateType.caption.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
