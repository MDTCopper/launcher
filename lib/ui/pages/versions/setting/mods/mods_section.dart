part of '../version_setting_page.dart';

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

  /// 全局默认原版模式缓存（进页与刷新时读取，避免每帧读盘）
  bool _globalVanillaMode = false;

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
    _globalVanillaMode = BridgeRuntimeOptions.load().copperLoaderVanillaMode;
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


  void _setState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();
    final enabledCount = _entries.where((entry) => entry.enabled).length;
    final disabledCount = _entries.length - enabledCount;
    final updatableCount = _updatableCount();
    final issueCount = _countIssues();
    final vanillaActive = _vanillaModeActive;
    final vanillaSkippedEnabledCount = _countVanillaSkippedEnabled();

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
                icon: CuIcons.download,
                text: (context.maybeL10n ?? AppL10n.current).vsModsDropHint(_mindustry.tag),
              ),
            if (vanillaActive)
              _buildVanillaModeBanner(
                compact: compact,
                skippedEnabledCount: _loading ? 0 : vanillaSkippedEnabledCount,
              ),
            if (!_loading && issueCount > 0) _buildIssueStrip(issueCount),
            _buildCollectionStage(
              compact: compact,
              visible: visible,
              enabledCount: enabledCount,
              hasVanillaBanner: vanillaActive,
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

}
