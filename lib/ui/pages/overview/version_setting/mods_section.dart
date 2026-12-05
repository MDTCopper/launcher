part of '../version_setting.dart';

/// 模组段：无框紧凑筛选工具栏、多视图集合（列表 / 卡片）、平滑复选列、拖出分享与右键底栏菜单

/// 模组段控制句柄：让页面批量浮舱安全调用当前活跃模组段，不依赖 GlobalKey
class _ModsController {
  _ModsState? _state;

  void _attach(_ModsState state) => _state = state;

  void _detach(_ModsState state) {
    if (_state == state) _state = null;
  }

  /// 测试入口：模拟将文件拖入模组页导入到当前版本
  @visibleForTesting
  Future<void> handleDroppedPaths(List<String> paths) =>
      _state?._handleDroppedFiles(paths) ?? Future.value();
}

class _Mods extends StatefulWidget {
  const _Mods({
    this.controller,
    this.animate = true,
    this.enterEpoch = 0,
    this.onLoaded,
    this.initialSelectedIds = const [],
    this.onSelectionChanged,
  });

  /// 外部控制句柄（供批量操作浮舱调用）
  final _ModsController? controller;

  /// 卡片是否播入场动画
  final bool animate;

  /// 换段代号
  final int enterEpoch;

  /// 读完模组后回报条数：身份卡的分段标签用
  final ValueChanged<int>? onLoaded;

  /// 进段时预置的选中模组内部名（测试用）
  final List<String> initialSelectedIds;

  /// 选中数量变化：页面据此显示 / 收起批量浮舱
  final ValueChanged<int>? onSelectionChanged;

  @override
  State<StatefulWidget> createState() => _ModsState();
}

/// 单个已安装模组条目
class _ModEntry {
  /// 模组文件实际路径（启用态为 mods/xx.jar，禁用态为 mods/xx.jar.disable）
  String filePath;

  /// 模组元数据（从 jar/zip 内 mod.json / mod.hjson / copper.mod.json 解析，含图标）
  final Mod mod;

  /// 是否启用（settings `mod-<name>-enabled`，缺省 true）
  bool enabled;

  /// 是不是加载器的核心模组（`copper-core.jar`）：不能禁用、不能删、不参与多选
  final bool isCoreMod;

  /// 文件体积（字节）；读取失败时为 0
  final int fileSizeBytes;

  _ModEntry({
    required this.filePath,
    required this.mod,
    required this.enabled,
    this.isCoreMod = false,
    this.fileSizeBytes = 0,
  });
}

/// 读取候选模组（`Isolate.run` 入口）：只吃路径，不碰 `config` / 版本对象
///
/// `Isolate.run` 的闭包里不能调实例方法（会捕获 `this`），所以这里是顶层函数；
/// 读 jar/zip 与解析元数据用 [FileReader]，启用状态取 settings.bin
/// 的 `mod-<internalName>-enabled`（缺省 true，`.disable` 文件名兜底）
Future<List<_ModEntry>> _scanMods(
  List<String> candidatePaths,
  String settingsPath,
) async {
  var settingsStates = <String, bool>{};
  try {
    settingsStates = MindustrySettings.fromFile(settingsPath).modStates;
  } catch (error) {
    debugPrint('读取模组启用状态失败：$error');
  }

  final entries = <_ModEntry>[];
  for (final filePath in candidatePaths) {
    final fileName = p.basename(filePath);
    final disabled = isDisabledModFileName(fileName);
    final baseName = stripDisabledModSuffix(fileName);

    final reader = await FileReader.fromPath(filePath);
    final mod = reader.mod;
    if (mod == null) continue;

    var fileSizeBytes = 0;
    try {
      fileSizeBytes = await File(filePath).length();
    } catch (_) {
      fileSizeBytes = 0;
    }

    entries.add(
      _ModEntry(
        filePath: filePath,
        mod: mod,
        enabled: settingsStates[mod.internalName] ?? !disabled,
        isCoreMod: baseName.toLowerCase().startsWith('copper-core'),
        fileSizeBytes: fileSizeBytes,
      ),
    );
  }
  return _sortModEntries(entries);
}

/// 稳定排序：核心模组置顶，其余按显示名排序；启停状态不改变排列位置
List<_ModEntry> _sortModEntries(List<_ModEntry> entries) {
  final sorted = List<_ModEntry>.of(entries);
  sorted.sort((left, right) {
    if (left.isCoreMod != right.isCoreMod) return left.isCoreMod ? -1 : 1;
    final leftName = removeColorTags(left.mod.name).toLowerCase();
    final rightName = removeColorTags(right.mod.name).toLowerCase();
    final byName = leftName.compareTo(rightName);
    if (byName != 0) return byName;
    return left.mod.internalName.compareTo(right.mod.internalName);
  });
  return sorted;
}

/// 为拖出 / 系统分享准备模组文件路径
///
/// 禁用态模组在磁盘上带有 `.disable` / `.disabled` 后缀，直接发给对方会无法识别；
/// 这里把禁用态文件复制到临时目录并剥掉后缀，启用态文件直接复用原路径（零拷贝）
@visibleForTesting
Future<List<String>> prepareModFilesForSharing(
  List<String> sourcePaths, {
  Directory? tempRoot,
}) async {
  final resultPaths = <String>[];
  Directory? shareDir;
  final usedTempNames = <String>{};

  for (final sourcePath in sourcePaths) {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) continue;

    final fileName = p.basename(sourcePath);
    if (!isDisabledModFileName(fileName)) {
      resultPaths.add(sourcePath);
      continue;
    }

    final cleanName = stripDisabledModSuffix(fileName);
    shareDir ??= Directory(
      p.join(
        (tempRoot ?? Directory.systemTemp).path,
        'copper_mod_share',
        '${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    if (!await shareDir.exists()) {
      await shareDir.create(recursive: true);
    }

    final uniqueName = _uniqueFileName(cleanName, usedTempNames);
    final copiedPath = p.join(shareDir.path, uniqueName);
    await sourceFile.copy(copiedPath);
    resultPaths.add(copiedPath);
  }
  return resultPaths;
}

/// 避免同批次导出 / 分享出现同名覆盖
String _uniqueFileName(String fileName, Set<String> usedNames) {
  final lower = fileName.toLowerCase();
  if (usedNames.add(lower)) return fileName;

  final extension = p.extension(fileName);
  final stem = p.basenameWithoutExtension(fileName);
  var suffixIndex = 2;
  while (true) {
    final candidate = '${stem}_$suffixIndex$extension';
    if (usedNames.add(candidate.toLowerCase())) return candidate;
    suffixIndex++;
  }
}

/// 模组状态分类
enum _ModCategory { all, enabled, disabled, updatable }

class _ModsState extends State<_Mods> with TickerProviderStateMixin {
  /// 左侧复选列平滑滑出 / 收起时长（双向均采用 fast-out 曲线，消失不卡顿）
  static const Duration _selectionSlideInDuration = Duration(milliseconds: 220);
  static const Duration _selectionSlideOutDuration = Duration(
    milliseconds: 170,
  );

  List<_ModEntry> _entries = [];
  bool _loading = true;

  /// 骨架行数：列完目录就按 `min(候选数, 6)` 定下来，读完前后不跳
  int _skeletonCount = 6;

  /// 读取代数：拆树 / 重读时让上一轮结果作废
  int _readGeneration = 0;

  /// 后台静默更新检查代数：切版本 / 重读 / 释放时使上一轮检查作废
  int _updateCheckGeneration = 0;

  /// 当前已安装模组的可更新映射（`internalName -> ModUpdate`）
  Map<String, ModUpdate> _updatableByInternalName = {};

  /// 目录监听控制器：外部文件变更时静默刷新并失效缓存
  ModDirectoryWatcher? _dirWatcher;

  /// 搜索关键字
  String _searchText = '';

  /// 分类过滤
  _ModCategory _category = _ModCategory.all;

  /// 展示视图：列表 / 卡片网格
  CuCollectionViewMode _viewMode = CuCollectionViewMode.list;

  /// Copper 独立筛选（与 [_category] 叠加）
  bool _copperOnly = false;

  /// 只看异常（版本不兼容或存在冲突）
  bool _issueOnly = false;

  /// 筛选数据舞台代号（分类页签 / Copper / 只看异常 / 重置筛选时自增，搜索打字与启停开关不重播）
  int _dataEpoch = 0;

  /// 模组数据分项舞台的空间大方向指挥：切分类页签左右滑动，其余筛选走纵向轻浮
  StageDirection _dataDirection = StageDirection.vertical;

  /// 多选态开关：单击条目、点图标、点工具栏「多选」、Ctrl/Shift+点击均会进入
  bool _selectionMode = false;

  /// 选中模组的内部名集合（多选）
  final Set<String> _selectedIds = {};

  /// 上一次点选的模组内部名：供桌面端 Shift+点击 连选使用
  String? _anchorId;

  /// 防止原生拖出重入
  bool _isDraggingOut = false;
  bool _dragHovering = false;
  bool _dropImportInProgress = false;

  /// 搜索框 controller 与焦点（用于判断桌面快捷键是否应放行给输入框）
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 多选复选列滑入 / 滑出控制器：curve 与 reverseCurve 同用 easeOutCubic，
  /// 进入与退场均起手即动、收尾柔和，消除反播 easeOut 前段发卡的感觉
  late final AnimationController _selectionSlide;
  late final CurvedAnimation _selectionCurve;
  late final Animation<double> _normalControlsCurve;

  @override
  void initState() {
    super.initState();
    _viewMode = PageViewModeStore.read(PageViewModeKeys.versionMods);
    _selectionSlide = AnimationController(
      vsync: this,
      duration: _selectionSlideInDuration,
      reverseDuration: _selectionSlideOutDuration,
    );
    _selectionCurve = CurvedAnimation(
      parent: _selectionSlide,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeOutCubic,
    );
    _normalControlsCurve = ReverseAnimation(_selectionCurve);

    widget.controller?._attach(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);

    _selectedIds.addAll(widget.initialSelectedIds);
    if (_selectedIds.isNotEmpty) {
      _selectionMode = true;
      _selectionSlide.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifySelection());
    }
    _startWatcher();
    final snapshot = ModDirectoryCache.computeSnapshotSync(
      _modsPaths,
      settingsFilePath: _mindustry.settingPath,
    );
    final cached = ModDirectoryCache.get<List<_ModEntry>>(
      _cacheKey,
      signature: snapshot.signature,
    );
    if (cached != null) {
      // 缓存命中：首帧直接渲染缓存条目，不闪骨架、不重跑 Isolate；首帧后补发计数回调
      _applyLoadedEntries(cached, notifyViaPostFrame: true);
    } else {
      _loadMods(initialSnapshot: snapshot);
    }
  }

  @override
  void dispose() {
    _readGeneration++;
    _updateCheckGeneration++;
    _dirWatcher?.dispose();
    _dirWatcher = null;
    widget.controller?._detach(this);
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _selectionSlide.dispose();
    _selectionCurve.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 桌面端键盘快捷键：Ctrl/Cmd+A 全选、Esc 退出多选、Delete/Backspace 批量删除
  ///
  /// 搜索框聚焦、右键菜单打开、或顶层有弹窗路由时一律放行，不抢焦点输入
  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!mounted || isMobile || ContextMenu.isShowing) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final logicalKey = event.logicalKey;

    if (_searchFocusNode.hasFocus) {
      if (logicalKey == LogicalKeyboardKey.escape) {
        if (_searchText.isNotEmpty) {
          _clearSearch();
        } else {
          _searchFocusNode.unfocus();
        }
        return true;
      }
      return false;
    }

    final modifierPressed =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;

    if (modifierPressed && logicalKey == LogicalKeyboardKey.keyA) {
      if (_visibleEntries().any((entry) => !entry.isCoreMod)) {
        _selectAllVisible();
        return true;
      }
      return false;
    }

    if (logicalKey == LogicalKeyboardKey.escape) {
      if (_selectionMode || _selectedIds.isNotEmpty) {
        _exitSelectionMode();
        return true;
      }
      return false;
    }

    if (logicalKey == LogicalKeyboardKey.delete ||
        logicalKey == LogicalKeyboardKey.backspace) {
      if (_selectedIds.isNotEmpty) {
        _batchDelete();
        return true;
      }
      return false;
    }

    return false;
  }

  /// 选中集合变化后通知页面（批量浮舱显隐）
  void _notifySelection() {
    if (!mounted) return;
    widget.onSelectionChanged?.call(_selectedIds.length);
  }

  /// 同步多选列动画方向
  void _syncSelectionSlide() {
    if (_selectionMode) {
      _selectionSlide.forward();
    } else {
      _selectionSlide.reverse();
    }
  }

  /// 模组目录：走加载器时 Copper 原生模组在 `<数据目录>/copper/mods`，
  /// 原版模组仍在 `<数据目录>/mods`（加载器两个目录都扫）
  List<String> get _modsPaths => _mindustry.modsPaths;

  String get _cacheKey => ModDirectoryCache.buildKey(
    _modsPaths,
    settingsFilePath: _mindustry.settingPath,
  );

  void _startWatcher() {
    _dirWatcher?.dispose();
    _dirWatcher = ModDirectoryWatcher(
      modsDirPaths: _modsPaths,
      settingsFilePath: _mindustry.settingPath,
      onChanged: _handleExternalDirectoryChange,
    )..start();
  }

  void _handleExternalDirectoryChange() {
    if (!mounted) return;
    ModDirectoryCache.invalidate(_cacheKey);
    unawaited(_loadMods(silent: true));
  }

  Future<void> _runSuppressedWrite(Future<void> Function() action) async {
    final watcher = _dirWatcher;
    if (watcher != null) {
      await watcher.runSuppressed(action);
    } else {
      await action();
    }
  }

  void _syncCacheAfterLocalMutation() {
    final snapshot = ModDirectoryCache.computeSnapshotSync(
      _modsPaths,
      settingsFilePath: _mindustry.settingPath,
    );
    ModDirectoryCache.put<List<_ModEntry>>(
      _cacheKey,
      value: List<_ModEntry>.unmodifiable(_entries),
      signature: snapshot.signature,
    );
  }

  void _applyLoadedEntries(
    List<_ModEntry> entries, {
    bool notifyViaPostFrame = false,
  }) {
    final existingIds = {
      for (final entry in entries)
        if (!entry.isCoreMod) entry.mod.internalName,
    };
    _selectedIds.removeWhere((id) => !existingIds.contains(id));
    _updatableByInternalName.removeWhere((id, _) => !existingIds.contains(id));

    if (notifyViaPostFrame) {
      _entries = List<_ModEntry>.of(entries);
      _loading = false;
      if (_countIssues() == 0) _issueOnly = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onLoaded?.call(_entries.length);
        _notifySelection();
        _scheduleBackgroundUpdateCheck(_entries);
      });
      return;
    }

    setState(() {
      _entries = List<_ModEntry>.of(entries);
      _loading = false;
      if (_countIssues() == 0) _issueOnly = false;
    });
    widget.onLoaded?.call(_entries.length);
    _notifySelection();
    _scheduleBackgroundUpdateCheck(_entries);
  }

  /// 静默触发后台更新检查（仅官方全量索引 + 2h 缓存；无任何“检查中”UI）
  void _scheduleBackgroundUpdateCheck(List<_ModEntry> entries) {
    unawaited(_checkUpdatesInBackground(List<_ModEntry>.of(entries)));
  }

  Future<void> _checkUpdatesInBackground(List<_ModEntry> entries) async {
    final generation = ++_updateCheckGeneration;
    final installedTargets = <InstalledModFile>[
      for (final entry in entries)
        if (!entry.isCoreMod)
          InstalledModFile(
            path: entry.filePath,
            internalName: entry.mod.internalName,
            disabled: !entry.enabled,
            version: entry.mod.version,
            copper: entry.mod.copper,
          ),
    ];

    if (installedTargets.isEmpty) {
      if (!mounted || generation != _updateCheckGeneration) return;
      if (_updatableByInternalName.isNotEmpty) {
        setState(() => _updatableByInternalName = {});
      }
      return;
    }

    try {
      final ModUpdateCheck check;
      final debugChecker = VersionSettingPage.debugModUpdateChecker;
      if (debugChecker != null) {
        check = await debugChecker(_mindustry, installedTargets);
      } else {
        final index = await DataIndexClient.loadModIndex(
          community: false,
          full: true,
        );
        if (!mounted || generation != _updateCheckGeneration || index == null) {
          return;
        }
        check = await ModUpdateService.checkInIndex(
          index: index,
          gameVersion: _mindustry.gameVersionString,
          installedMods: installedTargets,
        );
      }

      if (!mounted || generation != _updateCheckGeneration) return;
      if (check.error != null) return;

      final nextUpdatable = <String, ModUpdate>{
        for (final item in check.mods)
          if (item.hasUpdate) item.installed.internalName: item,
      };
      setState(() => _updatableByInternalName = nextUpdatable);
    } catch (_) {
      // 后台静默检查失败时不打扰用户
    }
  }

  /// 扫描模组目录：先计算轻量元数据签名命中缓存；未命中再把读 jar / 解压 /
  /// 解析元数据整段放到 isolate，失败退回主线程
  Future<void> _loadMods({
    bool silent = false,
    ModDirectorySnapshot? initialSnapshot,
  }) async {
    final generation = ++_readGeneration;
    final snapshot =
        initialSnapshot ??
        await ModDirectoryCache.computeSnapshot(
          _modsPaths,
          settingsFilePath: _mindustry.settingPath,
        );
    if (!mounted || generation != _readGeneration) return;

    if (initialSnapshot == null) {
      final cached = ModDirectoryCache.get<List<_ModEntry>>(
        _cacheKey,
        signature: snapshot.signature,
      );
      if (cached != null) {
        _applyLoadedEntries(cached);
        return;
      }
    }

    if (!silent) {
      setState(() => _skeletonCount = min(snapshot.candidatePaths.length, 6));
    }

    VersionSettingPage.modScanCount++;
    final entries = await _scanModsOffThread(snapshot.candidatePaths);
    if (!mounted || generation != _readGeneration) return;

    ModDirectoryCache.put<List<_ModEntry>>(
      _cacheKey,
      value: List<_ModEntry>.unmodifiable(entries),
      signature: snapshot.signature,
    );
    _applyLoadedEntries(entries);
  }

  /// 手动刷新模组列表
  Future<void> _refreshMods() async {
    ModDirectoryCache.invalidate(_cacheKey);
    setState(() {
      _loading = true;
      _skeletonCount = max(1, min(_entries.length, 6));
    });
    await _loadMods();
  }

  /// 读 jar / 解压 / 解析放 UI 线程外：只传路径与 settings 路径两个纯值
  Future<List<_ModEntry>> _scanModsOffThread(List<String> candidates) async {
    final settingsPath = _mindustry.settingPath;
    try {
      return await Isolate.run(() => _scanMods(candidates, settingsPath));
    } catch (error) {
      addLog(
        .warning,
        '模组扫描离线读取失败，改在主线程整理：${removeNewlines('$error')}',
        tag: 'Version',
      );
      return await _scanMods(candidates, settingsPath);
    }
  }

  /// 切换模组启停：写 settings + 重命名文件；原地更新状态，不打乱当前排序
  Future<void> _toggleMod(_ModEntry entry, bool enabled) async {
    if (entry.isCoreMod) {
      showToast(
        context: context,
        text: 'copper-core 由加载器维护，不能禁用',
        icon: Icons.info_outline,
        tone: CuNoticeTone.info,
      );
      return;
    }

    final file = File(entry.filePath);
    final modsDirPath = p.dirname(entry.filePath);
    final rawName = stripDisabledModSuffix(p.basename(entry.filePath));
    final targetName = enabled ? rawName : '$rawName.disable';
    final targetPath = p.join(modsDirPath, targetName);

    var renameFailed = false;
    await _runSuppressedWrite(() async {
      if (entry.filePath != targetPath && await file.exists()) {
        try {
          await file.rename(targetPath);
          entry.filePath = targetPath;
        } catch (error) {
          showFeedbackNotice(
            context: mounted ? context : null,
            title: '切换失败',
            content: '无法重命名模组文件',
            tone: CuNoticeTone.danger,
          );
          debugPrint('重命名模组失败：$error');
          renameFailed = true;
          return;
        }
      }

      try {
        final settings = MindustrySettings.fromFile(_mindustry.settingPath);
        settings.setModEnabled(entry.mod.internalName, enabled);
        await settings.saveAsync();
      } catch (error) {
        addLog(
          .error,
          '写入模组启用状态失败 [${_mindustry.tag}]：${entry.mod.internalName}，${removeNewlines('$error')}',
          tag: 'Version',
        );
        debugPrint('写入模组启用状态失败：$error');
      }
    });
    if (renameFailed) return;

    addLog(
      .info,
      '[${_mindustry.tag}] 模组 ${entry.mod.internalName} 已${enabled ? '启用' : '禁用'}，文件：$targetPath',
      tag: 'Version',
    );
    if (!mounted) return;
    setState(() => entry.enabled = enabled);
    _syncCacheAfterLocalMutation();
  }

  /// 删除单个模组：确认后删文件 + 移除 settings 记录
  Future<void> _deleteMod(_ModEntry entry) async {
    if (entry.isCoreMod) {
      showToast(
        context: context,
        text: 'copper-core 由加载器维护，不能删除',
        icon: Icons.info_outline,
        tone: CuNoticeTone.info,
      );
      return;
    }
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '确定要删除模组 [${removeColorTags(entry.mod.name)}] ？',
      message: '将删除模组文件及其启用状态记录',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '删除', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    final file = File(entry.filePath);
    try {
      await _runSuppressedWrite(() async {
        if (await file.exists()) await file.delete();
        try {
          final settings = MindustrySettings.fromFile(_mindustry.settingPath);
          settings.setModEnabled(entry.mod.internalName, null);
          await settings.saveAsync();
        } catch (error) {
          debugPrint('移除模组启用状态失败：$error');
        }
      });
      if (mounted) {
        setState(() {
          _entries.remove(entry);
          _selectedIds.remove(entry.mod.internalName);
          if (_countIssues() == 0) _issueOnly = false;
        });
        _syncCacheAfterLocalMutation();
        widget.onLoaded?.call(_entries.length);
        _notifySelection();
      }
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '删除失败',
        content: '无法删除模组文件',
        tone: CuNoticeTone.danger,
      );
      debugPrint('删除模组失败：$error');
    }
  }

  /// 进入多选模式（不预先勾选任何项）
  void _enterSelectionMode() {
    if (_selectionMode) return;
    setState(() => _selectionMode = true);
    _syncSelectionSlide();
  }

  /// 退出多选模式并清空已选项
  void _exitSelectionMode() {
    if (!_selectionMode && _selectedIds.isEmpty) return;
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
      _anchorId = null;
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// 点模组图标：立即进入多选并勾选该项
  void _enterSelectionWith(_ModEntry entry) {
    if (entry.isCoreMod) return;
    setState(() {
      _selectionMode = true;
      _selectedIds.add(entry.mod.internalName);
      _anchorId = entry.mod.internalName;
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// 切换单个模组的选中态（若未在多选模式，顺带进入）
  void _toggleSelected(_ModEntry entry) {
    if (entry.isCoreMod) return;
    final id = entry.mod.internalName;
    setState(() {
      _selectionMode = true;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      _anchorId = id;
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// Shift+点击 连选：选中从 [_anchorId] 到 [target] 之间的所有非核心模组
  void _selectRangeTo(_ModEntry target, List<_ModEntry> visible) {
    if (target.isCoreMod) return;
    final targetIndex = visible.indexWhere(
      (item) => item.mod.internalName == target.mod.internalName,
    );
    if (targetIndex < 0) return;

    final anchorIndex = _anchorId == null
        ? targetIndex
        : visible.indexWhere((item) => item.mod.internalName == _anchorId);
    final start = anchorIndex < 0 ? targetIndex : min(anchorIndex, targetIndex);
    final end = anchorIndex < 0 ? targetIndex : max(anchorIndex, targetIndex);

    setState(() {
      _selectionMode = true;
      for (var index = start; index <= end; index++) {
        final item = visible[index];
        if (!item.isCoreMod) {
          _selectedIds.add(item.mod.internalName);
        }
      }
      _anchorId ??= target.mod.internalName;
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// 当前可见的非核心模组是否全部已选
  bool _isAllVisibleSelected() {
    final selectable = _visibleEntries()
        .where((entry) => !entry.isCoreMod)
        .toList();
    if (selectable.isEmpty) return false;
    return selectable.every(
      (entry) => _selectedIds.contains(entry.mod.internalName),
    );
  }

  /// 全选当前可见的非核心模组（Ctrl+A 使用）
  void _selectAllVisible() {
    final selectable = _visibleEntries()
        .where((entry) => !entry.isCoreMod)
        .toList();
    if (selectable.isEmpty) return;
    setState(() {
      _selectionMode = true;
      for (final entry in selectable) {
        _selectedIds.add(entry.mod.internalName);
      }
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// 全选 / 取消全选当前列表（核心模组不参与选择）
  void _toggleSelectAll() {
    final selectable = _visibleEntries()
        .where((entry) => !entry.isCoreMod)
        .toList();
    if (selectable.isEmpty) return;
    setState(() {
      if (selectable.every(
        (entry) => _selectedIds.contains(entry.mod.internalName),
      )) {
        _selectedIds.removeAll(
          selectable.map((entry) => entry.mod.internalName),
        );
      } else {
        _selectionMode = true;
        _selectedIds.addAll(selectable.map((entry) => entry.mod.internalName));
      }
    });
    _syncSelectionSlide();
    _notifySelection();
  }

  /// 当前已选中的模组条目
  List<_ModEntry> _selectedEntries() {
    return _entries
        .where((entry) => _selectedIds.contains(entry.mod.internalName))
        .toList();
  }

  /// 批量启停选中模组（核心模组会被 [_toggleMod] 挡掉）
  Future<void> _batchToggle(bool enabled) async {
    final targets = _selectedEntries();
    for (final entry in targets) {
      await _toggleMod(entry, enabled);
    }
    _exitSelectionMode();
  }

  /// 批量删除选中模组（核心模组不删）
  Future<void> _batchDelete() async {
    final targets = _entries
        .where(
          (entry) =>
              _selectedIds.contains(entry.mod.internalName) && !entry.isCoreMod,
        )
        .toList();
    if (targets.isEmpty) return;
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '确定要删除选中的 ${targets.length} 个模组？',
      message: '将删除这些模组文件及其启用状态记录',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '删除', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    final removedIds = <String>{};
    await _runSuppressedWrite(() async {
      for (final entry in targets) {
        final file = File(entry.filePath);
        try {
          if (await file.exists()) await file.delete();
          removedIds.add(entry.mod.internalName);
          try {
            final settings = MindustrySettings.fromFile(_mindustry.settingPath);
            settings.setModEnabled(entry.mod.internalName, null);
            await settings.saveAsync();
          } catch (error) {
            debugPrint('移除模组启用状态失败：$error');
          }
        } catch (error) {
          debugPrint('删除模组失败：$error');
        }
      }
    });
    if (mounted) {
      setState(() {
        _entries.removeWhere(
          (entry) => removedIds.contains(entry.mod.internalName),
        );
        _selectedIds.removeAll(removedIds);
        if (_selectedIds.isEmpty) {
          _selectionMode = false;
          _anchorId = null;
        }
        if (_countIssues() == 0) _issueOnly = false;
      });
      _syncCacheAfterLocalMutation();
      _syncSelectionSlide();
      widget.onLoaded?.call(_entries.length);
      _notifySelection();
    }
  }

  /// 批量更新已选模组（含先前未检查或判定不可更新的条目，由任务内复查官方最新兼容版）
  void _batchUpdate() {
    final targets = _selectedEntries();
    if (targets.isEmpty) return;
    _startModUpdateTask(targets);
  }

  /// 创建并派发 [ModUpdateTask] 更新指定模组列表
  void _startModUpdateTask(List<_ModEntry> targets) {
    final nonCore = [
      for (final entry in targets)
        if (!entry.isCoreMod) entry,
    ];
    if (nonCore.isEmpty) return;

    final installedTargets = [
      for (final entry in nonCore)
        InstalledModFile(
          path: entry.filePath,
          internalName: entry.mod.internalName,
          disabled: !entry.enabled,
          version: entry.mod.version,
          copper: entry.mod.copper,
        ),
    ];
    final displayNames = {
      for (final entry in nonCore)
        entry.mod.internalName: removeColorTags(entry.mod.name),
    };

    final task = ModUpdateTask(
      gameVersion: _mindustry,
      targets: installedTargets,
      displayNames: displayNames,
      wrapFileWrite: _runSuppressedWrite,
      onFinished: (summary) async {
        ModDirectoryCache.invalidate(_cacheKey);
        if (!mounted) return;
        if (summary.updatedCount > 0) {
          await _loadMods(silent: true);
        } else {
          _scheduleBackgroundUpdateCheck(_entries);
        }
      },
    );

    final debugSubmit = VersionSettingPage.debugOnModUpdateTaskSubmitted;
    if (debugSubmit != null) {
      debugSubmit(task);
    } else {
      addTask(task);
    }
  }

  /// 批量导出已选模组
  Future<void> _batchExport() async {
    final targets = _selectedEntries();
    if (targets.isEmpty) return;
    await _exportMods(targets);
  }

  /// 批量通过系统分享已选模组（Android）
  Future<void> _batchShare() async {
    final targets = _selectedEntries();
    if (targets.isEmpty) return;
    await _shareMods(targets);
  }

  /// 导出一个或多个模组到指定目录：自动剥离 `.disable` 后缀，保证对方收到可用 jar/zip
  Future<void> _exportMods(List<_ModEntry> targets) async {
    if (targets.isEmpty) return;
    final targetDir = await PathSelector.selectDirectory(
      confirmButtonText: '导出',
    );
    if (targetDir == null || !mounted) return;

    var exportedCount = 0;
    final usedNames = <String>{};
    try {
      for (final entry in targets) {
        final sourceFile = File(entry.filePath);
        if (!await sourceFile.exists()) continue;
        final cleanName = stripDisabledModSuffix(p.basename(entry.filePath));
        final fileName = _uniqueFileName(cleanName, usedNames);
        await sourceFile.copy(p.join(targetDir, fileName));
        exportedCount++;
      }
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: '导出成功',
        content: '已导出 $exportedCount 个模组到 $targetDir',
        tone: CuNoticeTone.success,
      );
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '导出失败',
        content: '复制模组文件时出错',
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出模组失败：$error');
    }
  }

  /// 移动端系统分享模组（自动清理 `.disable` 后缀）
  Future<void> _shareMods(List<_ModEntry> targets) async {
    if (targets.isEmpty) return;
    try {
      final sharePaths = await prepareModFilesForSharing(
        targets.map((entry) => entry.filePath).toList(),
      );
      if (sharePaths.isEmpty) {
        if (mounted) {
          showToast(
            context: context,
            text: '模组文件不存在，无法分享',
            icon: Icons.info_outline,
            tone: CuNoticeTone.warning,
          );
        }
        return;
      }
      final title = targets.length == 1
          ? removeColorTags(targets.first.mod.name)
          : '分享 ${targets.length} 个模组';
      await ShareOut.shareFiles(sharePaths, title: title);
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '分享失败',
        content: '准备模组文件时出错',
        tone: CuNoticeTone.danger,
      );
      debugPrint('分享模组失败：$error');
    }
  }

  /// Windows 原生拖出模组文件：若拖动的行在已选集合内且多选 > 1，则整批一起拖出
  Future<void> _startDragOut(_ModEntry entry, Offset globalPosition) async {
    if (!FileDragOut.isSupported || _isDraggingOut) return;
    _isDraggingOut = true;
    try {
      final isBatchDrag =
          _selectedIds.contains(entry.mod.internalName) &&
          _selectedIds.length > 1;
      final targets = isBatchDrag ? _selectedEntries() : [entry];
      final dragPaths = await prepareModFilesForSharing(
        targets.map((item) => item.filePath).toList(),
      );
      if (dragPaths.isEmpty) return;
      await FileDragOut.start(dragPaths, globalPosition: globalPosition);
    } finally {
      _isDraggingOut = false;
    }
  }

  /// 拖入文件导入模组：直接落到当前正在查看的 [_mindustry]，导入完成后刷新模组列表
  Future<void> _handleDroppedFiles(List<String> paths) async {
    if (!mounted || _dropImportInProgress || paths.isEmpty) {
      return;
    }
    _dropImportInProgress = true;
    var imported = false;
    try {
      await _runSuppressedWrite(() async {
        imported = await showResourceImporter(paths, mindustry: _mindustry);
      });
    } finally {
      _dropImportInProgress = false;
    }
    if (imported && mounted) {
      ModDirectoryCache.invalidate(_cacheKey);
      await _loadMods(silent: _entries.isNotEmpty);
    }
  }

  /// 导入模组：选择 `.jar` / `.zip` 走 [showResourceImporter]
  Future<void> _importMods() async {
    final paths = await PathSelector.selectFiles(
      confirmButtonText: '导入模组',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Mindustry 模组', extensions: ['jar', 'zip']),
      ],
    );
    if (paths.isEmpty || !mounted) return;
    var imported = false;
    await _runSuppressedWrite(() async {
      imported = await showResourceImporter(paths, mindustry: _mindustry);
    });
    if (imported && mounted) {
      ModDirectoryCache.invalidate(_cacheKey);
      await _loadMods(silent: _entries.isNotEmpty);
    }
  }

  /// 打开模组目录：优先打开已存在的模组目录，不存在则建出 `<数据目录>/mods` 或退回数据目录
  Future<void> _openModsFolder() async {
    for (final folderPath in _modsPaths) {
      if (await Directory(folderPath).exists()) {
        await PathSelector.openFolder(folderPath);
        return;
      }
    }
    final defaultModsDir = Directory(_mindustry.modsPath);
    try {
      await defaultModsDir.create(recursive: true);
      await PathSelector.openFolder(defaultModsDir.path);
    } catch (_) {
      if (await Directory(_mindustry.dataPath).exists()) {
        await PathSelector.openFolder(_mindustry.dataPath);
      } else {
        await PathSelector.openFolder(_mindustry.foldPath);
      }
    }
  }

  /// 在文件管理器中定位单个模组文件
  Future<void> _locateModFile(_ModEntry entry) async {
    final file = File(entry.filePath);
    if (!await file.exists()) {
      if (mounted) {
        showToast(
          context: context,
          text: '模组文件已被移动或删除',
          icon: Icons.info_outline,
          tone: CuNoticeTone.warning,
        );
      }
      return;
    }
    try {
      if (Platform.isWindows) {
        ExplorerHelper.locateFile(entry.filePath);
      } else {
        await PathSelector.openFolder(p.dirname(entry.filePath));
      }
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '定位失败',
        content: '无法打开模组所在位置',
        tone: CuNoticeTone.danger,
      );
      debugPrint('定位模组文件失败：$error');
    }
  }

  /// 清空搜索框
  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchText = '');
  }

  void _setCategory(_ModCategory next) {
    if (next == _category) return;
    final forward = next.index > _category.index;
    setState(() {
      _category = next;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
    });
  }

  void _toggleCopperOnly() {
    setState(() {
      _copperOnly = !_copperOnly;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  void _toggleIssueOnly() {
    setState(() {
      _issueOnly = !_issueOnly;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  /// 清除全部筛选条件
  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchText = '';
      _category = _ModCategory.all;
      _copperOnly = false;
      _issueOnly = false;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  /// 模组是否存在版本不兼容或冲突
  bool _hasIssue(_ModEntry entry) {
    return !_satisfiesGameVersion(entry.mod) || entry.mod.conflicts.isNotEmpty;
  }

  /// 统计存在异常的模组数
  int _countIssues() {
    var count = 0;
    for (final entry in _entries) {
      if (_hasIssue(entry)) count++;
    }
    return count;
  }

  int _updatableCount() {
    var count = 0;
    for (final entry in _entries) {
      if (!entry.isCoreMod &&
          _updatableByInternalName.containsKey(entry.mod.internalName)) {
        count++;
      }
    }
    return count;
  }

  /// 模组声明的游戏版本要求（Copper 的 `dependencies.mindustry`）是否满足当前版本
  bool _satisfiesGameVersion(Mod mod) {
    final requirement = mod.gameVersionFilter;
    final gameVersion = _mindustry.gameVersionString;
    if (requirement == null || gameVersion == null) return true;
    return VersionFilter.parse(requirement).matches(gameVersion);
  }

  /// 搜索 + 分类 + Copper + 异常过滤后的可见列表
  List<_ModEntry> _visibleEntries() {
    final query = _searchText.toLowerCase();
    return _entries.where((entry) {
      if (query.isNotEmpty) {
        final mod = entry.mod;
        final matchesName = removeColorTags(
          mod.name,
        ).toLowerCase().contains(query);
        final matchesAuthor = removeColorTags(
          mod.author,
        ).toLowerCase().contains(query);
        final matchesDeps = mod.dependencies.any(
          (dep) => dep.toLowerCase().contains(query),
        );
        final matchesConflicts = mod.conflicts.any(
          (conflict) => conflict.toLowerCase().contains(query),
        );
        if (!matchesName &&
            !matchesAuthor &&
            !matchesDeps &&
            !matchesConflicts) {
          return false;
        }
      }
      if (_copperOnly && !entry.mod.copper) return false;
      if (_issueOnly && !_hasIssue(entry)) return false;
      return switch (_category) {
        _ModCategory.all => true,
        _ModCategory.enabled => entry.enabled,
        _ModCategory.disabled => !entry.enabled,
        _ModCategory.updatable =>
          !entry.isCoreMod &&
              _updatableByInternalName.containsKey(entry.mod.internalName),
      };
    }).toList();
  }

  /// 处理模组行 / 卡片主点击：当前统一进入 / 切换多选（后续接入独立详情页）
  void _onItemTap(_ModEntry entry, List<_ModEntry> visible) {
    if (entry.isCoreMod) return;
    if (!isMobile && HardwareKeyboard.instance.isShiftPressed) {
      _selectRangeTo(entry, visible);
      return;
    }
    _toggleSelected(entry);
  }

  /// 拼接单行 `·` 分隔的元信息文本
  String _formatMetaLine(_ModEntry entry) {
    final parts = <String>[];
    final author = removeColorTags(entry.mod.author).trim();
    if (author.isNotEmpty) parts.add(author);
    final version = generalizeText(entry.mod.version).trim();
    if (version.isNotEmpty) parts.add(version);
    if (entry.fileSizeBytes > 0) parts.add(formatBytes(entry.fileSizeBytes));
    if (entry.mod.dependencies.isNotEmpty) {
      parts.add('依赖：${entry.mod.dependencies.join('、')}');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();
    final enabledCount = _entries.where((entry) => entry.enabled).length;
    final disabledCount = _entries.length - enabledCount;
    final updatableCount = _updatableCount();
    final issueCount = _countIssues();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 520;
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.group,
          children: [
            _buildToolbar(
              compact: compact,
              availableWidth: constraints.maxWidth,
              enabledCount: enabledCount,
              disabledCount: disabledCount,
              updatableCount: updatableCount,
            ),
            if (_dragHovering)
              CuNotice(
                tone: CuNoticeTone.info,
                icon: Icons.file_download_outlined,
                text: '松开鼠标即可将模组导入到「${_mindustry.tag}」',
              ),
            if (!_loading && issueCount > 0) _buildIssueStrip(issueCount),
            _buildCollectionStage(
              compact: compact,
              visible: visible,
              enabledCount: enabledCount,
              hasIssueStrip: !_loading && issueCount > 0,
            ),
          ],
        );

        return DropTarget(
          enable: true,
          onDragEntered: (_) {
            if (mounted) setState(() => _dragHovering = true);
          },
          onDragExited: (_) {
            if (mounted && _dragHovering) setState(() => _dragHovering = false);
          },
          onDragDone: (details) {
            if (mounted && _dragHovering) setState(() => _dragHovering = false);
            unawaited(
              _handleDroppedFiles(
                details.files.map((file) => file.path).toList(),
              ),
            );
          },
          child: content,
        );
      },
    );
  }

  /// 顶部无框筛选工具栏：对齐版本选择页（页签 + Copper 过滤 + 搜索框 + 视图切换 + 操作）
  Widget _buildToolbar({
    required bool compact,
    required double availableWidth,
    required int enabledCount,
    required int disabledCount,
    required int updatableCount,
  }) {
    final updatableTab = updatableCount > 0 ? '可更新 ($updatableCount)' : '可更新';
    final compactUpdatableTab = updatableCount > 0
        ? '更新($updatableCount)'
        : '更新';
    final tabs = compact
        ? ['全部', '启用', '禁用', compactUpdatableTab]
        : [
            '全部 (${_entries.length})',
            '已启用 ($enabledCount)',
            '已禁用 ($disabledCount)',
            updatableTab,
          ];

    final copperChip = CuChip(
      label: 'Copper',
      icon: Icons.bolt_rounded,
      selected: _copperOnly,
      onTap: _toggleCopperOnly,
    );

    final trailingControls = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        copperChip,
        if (!compact)
          HintLayer(
            hint: '刷新模组列表',
            child: CuIconButton(
              icon: Icons.refresh_rounded,
              size: 32,
              iconSize: 16,
              onTap: _loading ? null : _refreshMods,
            ),
          ),
      ],
    );

    final searchField = CuSearchField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      hintText: compact ? '搜索模组…' : '搜索模组名称、作者、依赖或冲突…',
      onChanged: (value) => setState(() => _searchText = value.trim()),
      onSubmitted: (value) => setState(() => _searchText = value.trim()),
    );

    final viewSwitch = CuViewModeSwitch(
      mode: _viewMode,
      onChanged: (mode) {
        if (mode == _viewMode) return;
        setState(() => _viewMode = mode);
        unawaited(PageViewModeStore.write(PageViewModeKeys.versionMods, mode));
      },
    );

    final stackSearchRow = compact || availableWidth < 560;
    final actionControls = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              CuIconButton(
                icon: _selectionMode
                    ? Icons.close_rounded
                    : Icons.checklist_rounded,
                selected: _selectionMode,
                size: AppControlHeight.standard,
                iconSize: AppIconSize.item,
                onTap: _selectionMode
                    ? _exitSelectionMode
                    : _enterSelectionMode,
              ),
              CuMenuButton(
                icon: Icons.more_horiz_rounded,
                size: AppControlHeight.standard,
                items: [
                  CuMenuItem(
                    icon: Icons.add_rounded,
                    label: '导入模组',
                    onSelected: _importMods,
                  ),
                  CuMenuItem(
                    icon: Icons.folder_open_outlined,
                    label: '打开模组目录',
                    onSelected: _openModsFolder,
                  ),
                  CuMenuItem(
                    icon: Icons.refresh_rounded,
                    label: '刷新列表',
                    onSelected: _refreshMods,
                  ),
                ],
              ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              CuButton(
                kind: _selectionMode ? CuButtonKind.solid : CuButtonKind.plain,
                label: _selectionMode ? '退出多选' : '多选',
                icon: _selectionMode
                    ? Icons.close_rounded
                    : Icons.checklist_rounded,
                onTap: _selectionMode
                    ? _exitSelectionMode
                    : _enterSelectionMode,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: '导入模组',
                icon: Icons.add_rounded,
                onTap: _importMods,
              ),
              HintLayer(
                hint: '打开模组目录',
                child: CuIconButton(
                  icon: Icons.folder_open_outlined,
                  size: AppControlHeight.compact,
                  iconSize: 18,
                  onTap: _openModsFolder,
                ),
              ),
            ],
          );

    final toolbar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        CuTabBar(
          tabs: tabs,
          value: _category.index,
          onTap: (index) => _setCategory(_ModCategory.values[index]),
          trailing: compact ? null : trailingControls,
        ),
        if (stackSearchRow)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              searchField,
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.tight,
                      runSpacing: AppSpacing.tight,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        viewSwitch,
                        if (compact) copperChip,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.tight),
                  actionControls,
                ],
              ),
            ],
          )
        else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: searchField),
              viewSwitch,
              actionControls,
            ],
          ),
      ],
    );

    return StageItem(
      key: ValueKey('mods-toolbar-${widget.enterEpoch}'),
      slot: 0,
      animate: widget.animate,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: toolbar,
    );
  }

  /// 异常提示条：仅在存在版本不兼容或冲突模组时自动浮现，可一键切换「只看异常」
  Widget _buildIssueStrip(int issueCount) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return StageItem(
      slot: 1,
      animate: widget.animate,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        decoration: BoxDecoration(
          color: colors.warning.withValues(alpha: 0.10),
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.warning.withValues(alpha: 0.35),
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: colors.warning),
            Expanded(
              child: Text(
                '发现 $issueCount 个模组存在版本不兼容或冲突',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            CuChip(
              label: '只看异常',
              selected: _issueOnly,
              onTap: _toggleIssueOnly,
            ),
          ],
        ),
      ),
    );
  }

  /// 多视图集合展示区：外层数据舞台响应分类 / Copper / 异常筛选，内层 [CuCollectionView] 舞台独立响应卡片 / 列表视图切换
  Widget _buildCollectionStage({
    required bool compact,
    required List<_ModEntry> visible,
    required int enabledCount,
    required bool hasIssueStrip,
  }) {
    final stage = CuCollectionView<_ModEntry>(
      items: visible,
      mode: _viewMode,
      loading: _loading,
      cardMinWidth: 300,
      maxColumns: 3,
      stageKey: ValueKey('mods-view-${_viewMode.name}-$_loading'),
      stageDirection: StageDirection.vertical,
      header: _buildCollectionHeader(
        compact: compact,
        enabledCount: enabledCount,
      ),
      empty: _buildEmptyState(hasAnyMods: _entries.isNotEmpty),
      skeletonBuilder: (context, mode, columns) =>
          mode == CuCollectionViewMode.cards
          ? _ModCardSkeletonGrid(count: _skeletonCount, columns: columns)
          : _ModSkeletonList(count: _skeletonCount),
      rowBuilder: (context, entry, index) => KeyedSubtree(
        key: ObjectKey(entry),
        child: _buildModRow(entry: entry, visible: visible, compact: compact),
      ),
      cardBuilder: (context, entry, index) => KeyedSubtree(
        key: ObjectKey(entry),
        child: _buildModCard(entry: entry, visible: visible, compact: compact),
      ),
    );

    return SectionStage.section(
      stageId: 'mods-data-$_dataEpoch-${visible.isEmpty}',
      direction: _dataDirection,
      parentSlotOffset: hasIssueStrip ? 2 : 1,
      child: stage,
    );
  }

  /// 集合顶栏：数量统计 + 交互提示（列表模式嵌在卡头内，卡片模式平铺在网格上方）
  Widget _buildCollectionHeader({
    required bool compact,
    required int enabledCount,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard = _viewMode == CuCollectionViewMode.list || _entries.isEmpty;
    final hintText = _selectionMode
        ? (FileDragOut.isSupported
              ? '按住已选项可一起拖出分享 · 拖入文件可导入 · Esc 退出'
              : 'Shift+点击可连选 · 拖入文件可导入 · Esc 退出')
        : (FileDragOut.isSupported
              ? '单击多选 · 右键菜单 · 拖入导入 / 拖动拖出'
              : '单击多选 · 右键更多操作 · 拖入导入');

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
            '已安装模组',
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            _loading ? '正在读取…' : '$enabledCount / ${_entries.length} 已启用',
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          const Spacer(),
          if (!compact && !isMobile)
            Flexible(
              child: Text(
                hintText,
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

  /// 空态视图：区分「未安装任何模组」与「筛选无结果」
  Widget _buildEmptyState({required bool hasAnyMods}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.block * 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          Icon(
            hasAnyMods
                ? Icons.filter_list_off_rounded
                : Icons.extension_outlined,
            size: 36,
            color: colors.itemHint,
          ),
          Text(
            hasAnyMods ? '没有匹配的模组' : '还没有安装模组',
            style: textTheme.titleSmall?.copyWith(color: colors.itemSecondary),
          ),
          Text(
            hasAnyMods ? '调整搜索关键字或筛选条件试试' : '支持导入 .jar 与 .zip 格式的 Mindustry 模组',
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          const SizedBox(height: AppSpacing.inline),
          if (hasAnyMods)
            CuButton(
              kind: CuButtonKind.quiet,
              label: '清除筛选',
              icon: Icons.refresh_rounded,
              onTap: _resetFilters,
            )
          else
            CuButton(
              kind: CuButtonKind.plain,
              label: '导入模组',
              icon: Icons.add_rounded,
              onTap: _importMods,
            ),
        ],
      ),
    );
  }

  /// 左侧复选框滑入 / 滑出槽位（列表行与卡片共用）
  Widget _buildSelectionCheckboxSlot(_ModEntry entry, {required bool selected}) {
    return SizeTransition(
      axis: Axis.horizontal,
      alignment: Alignment.centerLeft,
      sizeFactor: _selectionCurve,
      child: FadeTransition(
        opacity: _selectionCurve,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.group),
          child: CuCheckbox(
            value: selected,
            enabled: !entry.isCoreMod,
            onChanged: entry.isCoreMod ? null : (_) => _toggleSelected(entry),
          ),
        ),
      ),
    );
  }

  /// 右侧开关与菜单滑出槽位（进入多选时与复选列同步平滑收起）
  Widget _buildTrailingControlsSlot(
    _ModEntry entry, {
    required bool compact,
    bool showMenu = true,
  }) {
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return SizeTransition(
      axis: Axis.horizontal,
      alignment: Alignment.centerRight,
      sizeFactor: _normalControlsCurve,
      child: FadeTransition(
        opacity: _normalControlsCurve,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.group),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              if (!compact &&
                  !isMobile &&
                  _category == _ModCategory.updatable &&
                  update != null &&
                  update.hasUpdate)
                HintLayer(
                  hint: '更新到 ${update.latestVersion}',
                  child: CuIconButton(
                    icon: Icons.upgrade_rounded,
                    size: 32,
                    iconSize: 16,
                    onTap: () => _startModUpdateTask([entry]),
                  ),
                ),
              CuSwitch(
                value: entry.enabled,
                enabled: !entry.isCoreMod,
                onChanged: entry.isCoreMod
                    ? null
                    : (next) => _toggleMod(entry, next),
              ),
              if (showMenu && !compact && !isMobile)
                CuMenuButton(
                  icon: Icons.more_horiz_rounded,
                  size: 32,
                  items: _buildRowMenuItems(entry),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 给列表行 / 卡片统一套上 Windows 原生拖出与右键 / 窄屏底部菜单（对齐版本选择页）
  Widget _wrapItemInteractions(_ModEntry entry, Widget child) {
    var result = child;
    if (FileDragOut.isSupported) {
      result = _ModDragOutDetector(
        onDragStart: (globalPosition) => _startDragOut(entry, globalPosition),
        child: result,
      );
    }
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildRowContextMenu(entry),
      child: result,
    );
  }

  /// 单个模组列表行
  Widget _buildModRow({
    required _ModEntry entry,
    required List<_ModEntry> visible,
    required bool compact,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selected = _selectedIds.contains(entry.mod.internalName);
    final badges = _buildModBadges(entry, compact: compact);
    final metaLine = _formatMetaLine(entry);

    final rowContent = Row(
      children: [
        _buildSelectionCheckboxSlot(entry, selected: selected),
        _ModIconAvatar(
          iconBytes: entry.mod.icon,
          enabled: entry.enabled,
          selectable: !entry.isCoreMod,
          selectionMode: _selectionMode,
          onTap: entry.isCoreMod
              ? null
              : () {
                  if (_selectionMode) {
                    _toggleSelected(entry);
                  } else {
                    _enterSelectionWith(entry);
                  }
                },
        ),
        const SizedBox(width: AppSpacing.group),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.inline,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.tight,
                runSpacing: AppSpacing.inline,
                children: [
                  Text(
                    removeColorTags(entry.mod.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: entry.enabled
                          ? colors.itemPrimary
                          : colors.itemHint,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  ...badges,
                ],
              ),
              if (metaLine.isNotEmpty)
                Text(
                  metaLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
                ),
            ],
          ),
        ),
        _buildTrailingControlsSlot(entry, compact: compact),
      ],
    );

    final tile = CuPressable(
      selected: selected,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.group,
      ),
      onTap: () => _onItemTap(entry, visible),
      child: rowContent,
    );

    return _wrapItemInteractions(entry, tile);
  }

  /// 单个模组卡片（卡片网格视图）
  Widget _buildModCard({
    required _ModEntry entry,
    required List<_ModEntry> visible,
    required bool compact,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selected = _selectedIds.contains(entry.mod.internalName);
    final badges = _buildModBadges(entry, compact: compact);
    final description = removeColorTags(entry.mod.description).trim();
    final authorVersion = [
      removeColorTags(entry.mod.author).trim(),
      generalizeText(entry.mod.version).trim(),
    ].where((text) => text.isNotEmpty).join(' · ');
    final footerParts = <String>[
      if (entry.fileSizeBytes > 0) formatBytes(entry.fileSizeBytes),
      if (entry.mod.dependencies.isNotEmpty)
        '依赖：${entry.mod.dependencies.join('、')}',
    ];

    final cardBody = CuPressable(
      selected: selected,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.group),
      onTap: () => _onItemTap(entry, visible),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: AppSpacing.related,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 11),
                child: _buildSelectionCheckboxSlot(entry, selected: selected),
              ),
              _ModIconAvatar(
                iconBytes: entry.mod.icon,
                enabled: entry.enabled,
                selectable: !entry.isCoreMod,
                selectionMode: _selectionMode,
                onTap: entry.isCoreMod
                    ? null
                    : () {
                        if (_selectionMode) {
                          _toggleSelected(entry);
                        } else {
                          _enterSelectionWith(entry);
                        }
                      },
              ),
              const SizedBox(width: AppSpacing.related),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Text(
                      removeColorTags(entry.mod.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: entry.enabled
                            ? colors.itemPrimary
                            : colors.itemHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (authorVersion.isNotEmpty)
                      Text(
                        authorVersion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                  ],
                ),
              ),
              _buildTrailingControlsSlot(
                entry,
                compact: compact,
                showMenu: false,
              ),
            ],
          ),
          if (badges.isNotEmpty)
            Wrap(
              spacing: AppSpacing.inline,
              runSpacing: AppSpacing.inline,
              children: badges,
            ),
          if (description.isNotEmpty)
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: entry.enabled ? colors.itemSecondary : colors.itemHint,
              ),
            ),
          if (footerParts.isNotEmpty)
            Text(
              footerParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
        ],
      ),
    );

    // 卡片外框描边随选中态平滑过渡（颜色端点每帧从 AppColors 取，换主题仍瞬切）
    final card = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        final accentBorder = colors.interactive.withAlpha(
          colors.isDark ? 170 : 190,
        );
        final borderColor =
            Color.lerp(colors.border, accentBorder, progress) ?? colors.border;
        return Container(
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            border: Border.all(
              color: borderColor,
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
          child: child,
        );
      },
      child: cardBody,
    );

    return _wrapItemInteractions(entry, card);
  }

  /// 模组语义徽标：核心 / Copper / 插件 / 不兼容 / 冲突
  List<Widget> _buildModBadges(_ModEntry entry, {bool compact = false}) {
    final badges = <Widget>[];
    if (entry.isCoreMod) {
      badges.add(
        const CuBadge(
          label: '核心',
          icon: Icons.lock_outline_rounded,
          tone: CuBadgeTone.neutral,
        ),
      );
    }
    if (entry.mod.copper) {
      badges.add(const CuBadge(label: 'Copper', tone: CuBadgeTone.accent));
    }
    if (entry.mod.hidden ?? false) {
      badges.add(const CuBadge(label: '插件', tone: CuBadgeTone.note));
    }
    if (!_satisfiesGameVersion(entry.mod)) {
      badges.add(const CuBadge(label: '不兼容', tone: CuBadgeTone.danger));
    }
    if (entry.mod.conflicts.isNotEmpty) {
      badges.add(
        CuBadge(
          label: '冲突：${entry.mod.conflicts.join('、')}',
          tone: CuBadgeTone.warning,
        ),
      );
    }
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    if (update != null && update.hasUpdate) {
      badges.add(
        CuBadge(
          label: compact ? '可更新' : '可更新 ${update.latestVersion}',
          icon: Icons.upgrade_rounded,
          tone: CuBadgeTone.success,
        ),
      );
    }
    return badges;
  }

  /// 行尾「···」菜单项（桌面端）
  List<CuMenuItem> _buildRowMenuItems(_ModEntry entry) {
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return [
      if (update != null && update.hasUpdate)
        CuMenuItem(
          icon: Icons.upgrade_rounded,
          label: '更新到 ${update.latestVersion}',
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: entry.enabled ? Icons.block_rounded : Icons.check_rounded,
          label: entry.enabled ? '禁用模组' : '启用模组',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      CuMenuItem(
        icon: Icons.folder_open_outlined,
        label: '定位文件',
        onSelected: () => _locateModFile(entry),
      ),
      CuMenuItem(
        icon: Icons.drive_file_move_outlined,
        label: '导出模组',
        onSelected: () => _exportMods([entry]),
      ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: Icons.delete_outline_rounded,
          label: '删除模组',
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
    ];
  }

  /// 右键 / 窄屏底部菜单条目：右键在多选组内时自动切为批量菜单，否则针对当前单个模组
  List<ContextMenuEntry> _buildRowContextMenu(_ModEntry entry) {
    final useShare = Platform.isAndroid;
    final isBatchMenu =
        _selectedIds.contains(entry.mod.internalName) &&
        _selectedIds.length > 1;
    if (isBatchMenu) {
      return [
        ContextMenuHeader('已选 ${_selectedIds.length} 个模组'),
        ContextMenuAction(
          icon: Icons.upgrade_rounded,
          label: '更新已选',
          onSelected: _batchUpdate,
        ),
        ContextMenuAction(
          icon: Icons.check_rounded,
          label: '启用已选',
          onSelected: () => _batchToggle(true),
        ),
        ContextMenuAction(
          icon: Icons.block_rounded,
          label: '禁用已选',
          onSelected: () => _batchToggle(false),
        ),
        ContextMenuAction(
          icon: useShare
              ? Icons.ios_share_rounded
              : Icons.drive_file_move_outlined,
          label: useShare ? '分享已选' : '导出已选',
          onSelected: useShare ? _batchShare : _batchExport,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: Icons.delete_outline_rounded,
          label: '删除已选',
          danger: true,
          onSelected: _batchDelete,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: Icons.close_rounded,
          label: '取消选择',
          onSelected: _exitSelectionMode,
        ),
      ];
    }

    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return [
      ContextMenuHeader(removeColorTags(entry.mod.name)),
      if (update != null && update.hasUpdate)
        ContextMenuAction(
          icon: Icons.upgrade_rounded,
          label: '更新到 ${update.latestVersion}',
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        ContextMenuAction(
          icon: entry.enabled ? Icons.block_rounded : Icons.check_rounded,
          label: entry.enabled ? '禁用模组' : '启用模组',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      if (!isMobile)
        ContextMenuAction(
          icon: Icons.folder_open_outlined,
          label: '定位文件',
          onSelected: () => _locateModFile(entry),
        ),
      ContextMenuAction(
        icon: useShare
            ? Icons.ios_share_rounded
            : Icons.drive_file_move_outlined,
        label: useShare ? '分享模组' : '导出模组',
        onSelected: () => useShare ? _shareMods([entry]) : _exportMods([entry]),
      ),
      if (!entry.isCoreMod) ...[
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: Icons.delete_outline_rounded,
          label: '删除模组',
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
      ],
    ];
  }
}

/// 40×40 模组图标：内层圆角裁剪 + 前景描边，桌面悬停时高亮边框提示可点击直入多选
class _ModIconAvatar extends StatefulWidget {
  const _ModIconAvatar({
    required this.iconBytes,
    required this.enabled,
    required this.selectable,
    required this.selectionMode,
    this.onTap,
  });

  final Uint8List? iconBytes;
  final bool enabled;
  final bool selectable;
  final bool selectionMode;
  final VoidCallback? onTap;

  @override
  State<_ModIconAvatar> createState() => _ModIconAvatarState();
}

class _ModIconAvatarState extends State<_ModIconAvatar> {
  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final canInteract = widget.selectable && widget.onTap != null;
    final showHoverAccent = _hovered && canInteract && !widget.selectionMode;
    final iconBytes = widget.iconBytes;

    Widget graphic;
    if (iconBytes != null) {
      final image = Image.memory(
        iconBytes,
        width: _modIconSize,
        height: _modIconSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          Icons.extension_outlined,
          size: 22,
          color: widget.enabled ? colors.itemSecondary : colors.itemHint,
        ),
      );
      graphic = widget.enabled
          ? image
          : ColorFiltered(colorFilter: _grayscaleFilter, child: image);
    } else {
      graphic = Icon(
        Icons.extension_outlined,
        size: 22,
        color: widget.enabled ? colors.itemSecondary : colors.itemHint,
      );
    }

    final borderWidth = showHoverAccent
        ? AppBorderWidth.emphasis
        : AppBorderWidth.hairline;
    final innerRadius = BorderRadius.circular(AppRadius.item - borderWidth);

    Widget box = Container(
      width: _modIconSize,
      height: _modIconSize,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: showHoverAccent ? colors.interactive : colors.border,
          width: borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: ClipRRect(borderRadius: innerRadius, child: graphic),
    );

    if (!canInteract) return box;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: box,
      ),
    );
  }
}

/// 桌面鼠标左键拖拽检测：移动超过阈值即触发 Windows 原生文件拖出，不干扰点击与触控滚动
class _ModDragOutDetector extends StatefulWidget {
  const _ModDragOutDetector({required this.onDragStart, required this.child});

  final ValueChanged<Offset> onDragStart;
  final Widget child;

  @override
  State<_ModDragOutDetector> createState() => _ModDragOutDetectorState();
}

class _ModDragOutDetectorState extends State<_ModDragOutDetector> {
  static const double _dragThreshold = 10;

  Offset? _downPosition;
  bool _triggered = false;

  void _onPointerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    _downPosition = event.position;
    _triggered = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (start == null || _triggered) return;
    if ((event.buttons & kPrimaryButton) == 0) {
      _reset();
      return;
    }
    if ((event.position - start).distance >= _dragThreshold) {
      _triggered = true;
      widget.onDragStart(event.position);
    }
  }

  void _reset() {
    _downPosition = null;
    _triggered = false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: widget.child,
    );
  }
}

/// 模组行图标与高度基准：40×40 图标 + 上下各 12 内衬 = 64 行高，骨架与真实行对齐不跳动
const double _modIconSize = 40;
const double _modRowHeight = _modIconSize + AppSpacing.group * 2;

/// 骨架行：与 `_buildModRow` 同高同内衬，块色随 [pulse] 呼吸
class _ModRowSkeleton extends StatelessWidget {
  const _ModRowSkeleton({required this.pulse, this.showDivider = true});

  /// 0~1 呼吸相位
  final double pulse;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = colors.highBackgroundOnCard.withValues(
      alpha: 0.45 + 0.45 * pulse,
    );

    return SizedBox(
      height: _modRowHeight,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section,
          vertical: AppSpacing.group,
        ),
        decoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
              )
            : null,
        child: Row(
          spacing: AppSpacing.group,
          children: [
            _buildBar(
              block,
              width: _modIconSize,
              height: _modIconSize,
              radius: AppRadius.item,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.tight,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.36,
                    child: _buildBar(block, height: 12),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.24,
                    child: _buildBar(block, height: 9),
                  ),
                ],
              ),
            ),
            _buildBar(block, width: 40, height: 22, radius: 11),
          ],
        ),
      ),
    );
  }

  Widget _buildBar(
    Color color, {
    double? width,
    required double height,
    double radius = AppRadius.item,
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

/// 列表骨架：读取阶段的占位，1100ms 呼吸由独立控制器驱动，换下即 dispose 停掉 ticker
class _ModSkeletonList extends StatefulWidget {
  const _ModSkeletonList({required this.count});

  final int count;

  @override
  State<_ModSkeletonList> createState() => _ModSkeletonListState();
}

class _ModSkeletonListState extends State<_ModSkeletonList>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < widget.count; index++)
              _ModRowSkeleton(
                pulse: pulse,
                showDivider: index < widget.count - 1,
              ),
          ],
        );
      },
    );
  }
}

/// 卡片模式骨架网格：与 [CuCollectionView] 同列数同间距
class _ModCardSkeletonGrid extends StatefulWidget {
  const _ModCardSkeletonGrid({required this.count, required this.columns});

  final int count;
  final int columns;

  @override
  State<_ModCardSkeletonGrid> createState() => _ModCardSkeletonGridState();
}

class _ModCardSkeletonGridState extends State<_ModCardSkeletonGrid>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final rows = <List<int>>[];
    for (var start = 0; start < widget.count; start += widget.columns) {
      rows.add([
        for (
          var idx = start;
          idx < start + widget.columns && idx < widget.count;
          idx++
        )
          idx,
      ]);
    }

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        final block = colors.highBackgroundOnCard.withValues(
          alpha: 0.45 + 0.45 * pulse,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (final rowIndices in rows)
              Row(
                spacing: AppSpacing.related,
                children: [
                  for (final _ in rowIndices)
                    Expanded(
                      child: Container(
                        height: 116,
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
                                Container(
                                  width: _modIconSize,
                                  height: _modIconSize,
                                  decoration: BoxDecoration(
                                    color: block,
                                    borderRadius: AppRadius.itemShape,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: AppSpacing.tight,
                                    children: [
                                      FractionallySizedBox(
                                        widthFactor: 0.65,
                                        child: Container(
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: block,
                                            borderRadius: AppRadius.controlShape,
                                          ),
                                        ),
                                      ),
                                      FractionallySizedBox(
                                        widthFactor: 0.42,
                                        child: Container(
                                          height: 9,
                                          decoration: BoxDecoration(
                                            color: block,
                                            borderRadius: AppRadius.controlShape,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            FractionallySizedBox(
                              widthFactor: 0.85,
                              child: Container(
                                height: 9,
                                decoration: BoxDecoration(
                                  color: block,
                                  borderRadius: AppRadius.controlShape,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (var pad = rowIndices.length; pad < widget.columns; pad++)
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
          ],
        );
      },
    );
  }
}
