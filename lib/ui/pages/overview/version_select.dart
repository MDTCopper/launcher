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
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/desktop_scroll_view.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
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

  @override
  State<StatefulWidget> createState() => _VersionSelectPageState();
}

class _VersionSelectPageState extends State<VersionSelectPage> {
  static const Duration _itemEnterDuration = Duration(milliseconds: 260);
  static const int _itemEnterBaseDelayMs = 24;
  static const int _itemEnterStepDelayMs = 42;
  static const Duration _minimumReadDuration = Duration(milliseconds: 160);
  static const Duration _cacheTtl = Duration(seconds: 60);
  static const double _cardHeight = 128;
  static const double _wideRailWidth = 204;

  static int _index = 0;

  /// 目录读取缓存：按目录路径存 60 秒，切回已读目录时秒出不闪骨架
  static final Map<String, _FoldReadCache> _foldCache = {};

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
    _loadFold(_index, initial: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportFold();
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _readTimer = null;
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _foldCacheKey(VersionFold fold) => '${fold.path}::${fold.tag}';

  String _foldSignature(VersionFold fold) => [
    for (final version in fold.versions)
      '${version.id}:${version.jarPath}:${version.addTime.millisecondsSinceEpoch}',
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
    setState(() {
      _searchQuery = next;
      _contentEpoch++;
    });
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
    final cached = forceRefresh ? null : _foldCache[cacheKey];
    final cacheValid =
        cached != null &&
        cached.signature == signature &&
        DateTime.now().difference(cached.cachedAt) < _cacheTtl;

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
        cachedAt: DateTime.now(),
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
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定删除 [$tag]？',
      content: '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除',
      action: () async {
        final deleted = await config.versionOptions.deleteVersion(version);
        if (!deleted) {
          debugPrint('删除失败：无法删除游戏文件 $tag');
          return;
        }
        _invalidateCache(fold);
        await config.save();
        _updateView(forceRefresh: true);
      },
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
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除目录 [${fold.tag}] ？',
      content: '将移除该目录下的所有版本记录',
      action: () async {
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
    await Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': version},
    );
    if (!mounted) return;
    // 版本设置可能修改了名称、图标、加载器或隔离态，返回后刷新当前目录缓存
    _updateView(forceRefresh: true);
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
      narrowTopBar: _buildDirectoryTopBar(compact: true),
      standardTopBar: _buildDirectoryTopBar(compact: false),
      wideNavigationRail: _buildWideDirectoryRail(),
      rightEdgeOverlay: CuDesktopScrollbar(controller: _scrollController),
      pageBuilder: (context, tier) => _buildMainScrollPane(tier),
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
  Widget _buildWideDirectoryRail() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.related),
      child: Container(
        decoration: _cardSurfaceDecoration(shadow: true),
        clipBehavior: Clip.antiAlias,
        child: PageNavigationRail(
          collapse: false,
          width: _wideRailWidth - AppSpacing.related * 2,
          items: _buildDirectoryTiles(),
          itemsAtBottom: _buildDirectoryBottomTiles(),
        ),
      ),
    );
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

  List<Widget> _buildDirectoryBottomTiles() {
    return [
      NavigationTile(
        icon: const Icon(
          Icons.create_new_folder_outlined,
          size: AppIconSize.item,
        ),
        content: isDesktop ? '添加新目录' : '新建分类',
        onTap: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        NavigationTile(
          icon: const Icon(Icons.file_upload_outlined, size: AppIconSize.item),
          content: '导入本地游戏',
          onTap: _importLocalGame,
        ),
        NavigationTile(
          icon: const Icon(Icons.sports_esports, size: AppIconSize.item),
          content: '扫描 Steam 版',
          onTap: _scanSteamVersions,
        ),
      ],
    ];
  }

  /// 顶部目录切换条：窄屏与标准屏共用，目录名直接铺成一排，一次点击即可切换
  Widget _buildDirectoryTopBar({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final fold = _versionFolds[_index];
    final horizontalPadding = compact ? AppSpacing.group : AppSpacing.section;

    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        compact ? AppSpacing.related : AppSpacing.tight,
        horizontalPadding,
        compact ? AppSpacing.related : AppSpacing.tight,
      ),
      decoration: BoxDecoration(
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
                    CuChip(
                      label: _versionFolds[i].tag,
                      icon: i == _index
                          ? Icons.folder_rounded
                          : Icons.folder_outlined,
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
          _buildFoldMenu(fold),
        ],
      ),
    );
  }

  /// 主滚动区：内部关闭自带滚动条，由外层 [CuDesktopScrollbar] 贴在整页最右缘绘制
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - pagePadding * 2).clamp(
          200.0,
          double.infinity,
        );

        return CuListView(
          controller: _scrollController,
          showScrollbar: false,
          padding: EdgeInsets.fromLTRB(
            pagePadding,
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

  /// 当前目录介绍卡：沿用上一版磨砂身份卡样式，切目录时带轻滑动过渡
  Widget _buildDirectoryCard(MainLayoutTier tier) {
    final fold = _versionFolds[_index];
    final isPortrait = tier == MainLayoutTier.narrow;
    final liked = fold.versions.where((version) => version.like).length;

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.group),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        reverseDuration: const Duration(milliseconds: 120),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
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
            if (!isPortrait) _buildRefreshButton(),
            _buildFoldMenu(fold),
          ],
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

  /// 与 [CuMenuButton] 同尺寸、同圆角、同按压风格的刷新按钮
  Widget _buildRefreshButton() {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: '刷新目录',
      child: CuPressable(
        onTap: () => _updateView(forceRefresh: true),
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: AppControlHeight.iconButton,
          height: AppControlHeight.iconButton,
          child: Icon(
            Icons.refresh_rounded,
            size: AppIconSize.inline,
            color: colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFoldMenu(VersionFold fold) {
    return CuMenuButton(
      hint: '目录操作',
      items: [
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
  Widget _buildFilterToolbar(
    MainLayoutTier tier, {
    required double availableWidth,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    // 主内容区不足 520（标准窗带左侧目录栏时常见 430~500）改用紧凑标签，避免 CuTabBar 溢出
    final compactTabs = isPortrait || availableWidth < 520;
    final stackControls = isPortrait || availableWidth < 460;
    final names = const ['全部', '原版', 'Copper', '测试'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        CuTabBar(
          tabs: [
            for (var i = 0; i < names.length; i++)
              compactTabs ? names[i] : '${names[i]} (${_countCategory(i)})',
          ],
          value: _category,
          onTap: _setCategory,
          trailing: _buildLikeToggle(compactTabs),
        ),
        if (stackControls)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              _buildSearchField(),
              Row(
                spacing: AppSpacing.related,
                children: [
                  Expanded(child: _buildSortSelector(expanded: true)),
                  _buildViewSwitch(),
                ],
              ),
            ],
          )
        else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: _buildSearchField()),
              _buildSortSelector(expanded: false),
              _buildViewSwitch(),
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
  Widget _buildVersionStage({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final isLoading = _read == null;
    final stageKey = ValueKey(
      'version-stage-$_index-$_contentEpoch-${isLoading ? 'loading' : 'ready'}',
    );

    return AnimatedSwitcher(
      // 入场交给卡片自己的错峰动画，整层不再叠一道淡入；旧内容只做原地淡出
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
        child: _buildVersionContent(tier: tier, availableWidth: availableWidth),
      ),
    );
  }

  Widget _buildVersionContent({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    if (_read == null) {
      return _buildSkeleton(
        isPortrait: isPortrait,
        availableWidth: availableWidth,
      );
    }

    final rows = _visibleEntries();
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
    final columns = isPortrait
        ? 1
        : availableWidth >= 780
        ? 3
        : availableWidth >= 480
        ? 2
        : 1;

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

    if (_viewMode == VersionViewMode.list) {
      return Container(
        decoration: _cardSurfaceDecoration(),
        clipBehavior: Clip.antiAlias,
        child: VersionSkeletonList(count: count, showPath: !isPortrait),
      );
    }

    final columns = isPortrait
        ? 1
        : availableWidth >= 780
        ? 3
        : availableWidth >= 480
        ? 2
        : 1;
    return _VersionCardSkeletonGrid(
      count: count,
      columns: columns,
      cardHeight: _cardHeight,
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

    return Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: isPortrait ? 190 : 210,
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
