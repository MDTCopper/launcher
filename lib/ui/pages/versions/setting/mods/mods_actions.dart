part of '../version_setting_page.dart';

extension _ModsActions on _ModsState {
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

    _setState(() {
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
        _setState(() => _updatableByInternalName = {});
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
      _setState(() => _updatableByInternalName = nextUpdatable);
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
    _globalVanillaMode = BridgeRuntimeOptions.load().copperLoaderVanillaMode;
    _setState(() => _loading = true);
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
        text: AppL10n.current.vsModsCoreCannotDisable,
        icon: CuIcons.info,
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
            title: AppL10n.current.vsModsToggleFailedTitle,
            content: AppL10n.current.vsModsRenameFailedContent,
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
    _setState(() => entry.enabled = enabled);
    _syncCacheAfterLocalMutation();
  }

  /// 删除单个模组：确认后删文件 + 移除 settings 记录
  Future<void> _deleteMod(_ModEntry entry) async {
    if (entry.isCoreMod) {
      showToast(
        context: context,
        text: AppL10n.current.vsModsCoreCannotDelete,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.vsModsDeleteConfirmTitle(removeColorTags(entry.mod.name)),
      message: AppL10n.current.vsModsDeleteConfirmMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.commonDelete, style: CuDialogActionStyle.danger),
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
        _setState(() {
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
        title: AppL10n.current.vsModsDeleteFailedTitle,
        content: AppL10n.current.vsModsDeleteFailedContent,
        tone: CuNoticeTone.danger,
      );
      debugPrint('删除模组失败：$error');
    }
  }

  /// 进入多选模式（不预先勾选任何项）
  void _enterSelectionMode() {
    if (_selectionMode) return;
    _setState(() => _selectionMode = true);
    _syncSelectionSlide();
  }

  /// 退出多选模式并清空已选项
  void _exitSelectionMode() {
    if (!_selectionMode && _selectedIds.isEmpty) return;
    _setState(() {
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
    _setState(() {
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
    _setState(() {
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

    _setState(() {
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
    _setState(() {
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
    _setState(() {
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
      if (!mounted) return;
      await _toggleMod(entry, enabled);
    }
    if (!mounted) return;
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
      title: AppL10n.current.vsModsBatchDeleteTitle(targets.length),
      message: AppL10n.current.vsModsBatchDeleteMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.commonDelete, style: CuDialogActionStyle.danger),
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
      _setState(() {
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
      confirmButtonText: AppL10n.current.vsExportBtn,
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
        title: AppL10n.current.vsExportSuccessTitle,
        content: AppL10n.current.vsModsExportCountContent(exportedCount, targetDir),
        tone: CuNoticeTone.success,
      );
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsExportFailedTitle,
        content: AppL10n.current.vsModsExportCopyError,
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
            text: AppL10n.current.vsModsShareMissingToast,
            icon: CuIcons.info,
            tone: CuNoticeTone.warning,
          );
        }
        return;
      }
      final title = targets.length == 1
          ? removeColorTags(targets.first.mod.name)
          : AppL10n.current.vsModsShareText(targets.length);
      await ShareOut.shareFiles(sharePaths, title: title);
    } catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsModsShareFailedTitle,
        content: AppL10n.current.vsModsShareFailedContent,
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
      confirmButtonText: AppL10n.current.vsModsImportBtn,
      acceptedTypeGroups: [
        XTypeGroup(label: AppL10n.current.vsModsFileTypeLabel, extensions: const ['jar', 'zip']),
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
          text: AppL10n.current.vsModsFileMovedToast,
          icon: CuIcons.info,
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
        title: AppL10n.current.vsModsRevealFailedTitle,
        content: AppL10n.current.vsModsRevealFailedContent,
        tone: CuNoticeTone.danger,
      );
      debugPrint('定位模组文件失败：$error');
    }
  }

  /// 清空搜索框
  void _clearSearch() {
    _searchController.clear();
    _setState(() => _searchText = '');
  }

  void _setCategory(_ModCategory next) {
    if (next == _category) return;
    final forward = next.index > _category.index;
    _setState(() {
      _category = next;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
    });
  }

  void _toggleCopperOnly() {
    _setState(() {
      _copperOnly = !_copperOnly;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  void _toggleIssueOnly() {
    _setState(() {
      _issueOnly = !_issueOnly;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  /// 清除全部筛选条件
  void _resetFilters() {
    _searchController.clear();
    _setState(() {
      _searchText = '';
      _category = _ModCategory.all;
      _copperOnly = false;
      _issueOnly = false;
      _dataDirection = StageDirection.vertical;
      _dataEpoch++;
    });
  }

  /// 当前实例是否实际处于 Copper 模组加载器的原版模式（`--vanilla`）
  bool get _vanillaModeActive => MindustryLauncher.isVanillaModeActive(
    _mindustry,
    globalVanillaMode: _globalVanillaMode,
  );

  /// 原版模式下该模组是否会在启动时被跳过（非隐藏的非核心 Copper 模组）
  bool _isSkippedByVanillaMode(_ModEntry entry) =>
      _vanillaModeActive &&
      entry.mod.copper &&
      !(entry.mod.hidden ?? false) &&
      !entry.isCoreMod;

  /// 统计当前已启用但在原版模式下将被跳过的 Copper 模组数
  int _countVanillaSkippedEnabled() {
    if (!_vanillaModeActive) return 0;
    var count = 0;
    for (final entry in _entries) {
      if (entry.enabled && _isSkippedByVanillaMode(entry)) count++;
    }
    return count;
  }

  /// 在模组配置界面一键关闭当前版本的原版模式（同步写回启动设置并清理手写 `--vanilla`）
  void _disableVanillaModeFromMods() {
    _setState(() {
      _mindustry.loaderVanillaMode = false;
      if (_mindustry.loaderArgs != null) {
        _mindustry.loaderArgs = MindustryLauncher.stripVanillaFlagFromLoaderArgs(
          _mindustry.loaderArgs,
        );
      }
    });
    unawaited(config.save());
    showToast(
      context: context,
      text: AppL10n.current.vsModsVanillaDisabledToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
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
    return VersionFilter.parseGame(
      requirement,
    ).matches(gameVersion, major: _mindustry.versionNumber);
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
      parts.add(AppL10n.current.vsModsDepsPrefix(entry.mod.dependencies.join(', ')));
    }
    return parts.join(' · ');
  }

}
