part of 'version_select_page.dart';

extension _VersionSelectActions on _VersionSelectPageState {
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
    final cached = forceRefresh ? null : _VersionSelectPageState._foldCache[cacheKey];
    final deadline = _VersionSelectPageState._cacheAwayDeadline;
    // 缓存冻结语义：页面还在路由栈里（当前页 / 被别的路由压住 / State 重建后
    // 仍挂在原路由上）时永不过期；只有真正离栈后，才按 _VersionSelectPageState._cacheTtl 看 deadline。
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

    final sameFold = safeIndex == _VersionSelectPageState._index;

    if (cacheValid) {
      if (initial) {
        _VersionSelectPageState._index = safeIndex;
        _read = cached.entries;
        return;
      }
      _setState(() {
        _VersionSelectPageState._index = safeIndex;
        _read = cached.entries;
        if (sameFold) {
          _dataDirection = StageDirection.none;
          _dataEpoch++;
        }
      });
      _reportFold();
      return;
    }

    if (initial) {
      _VersionSelectPageState._index = safeIndex;
      _read = null;
    } else {
      _setState(() {
        _VersionSelectPageState._index = safeIndex;
        _read = null;
        if (sameFold) {
          _dataDirection = StageDirection.none;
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
      _VersionSelectPageState._foldCache[cacheKey] = _FoldReadCache(
        entries: entries,
        cachedAt: VersionSelectPage.clock(),
        signature: signature,
      );
      _setState(() {
        _read = entries;
        _dataDirection = StageDirection.none;
        _dataEpoch++;
      });
    }

    final remaining = _VersionSelectPageState._minimumReadDuration - stopwatch.elapsed;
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
    if (index < 0 || index >= _versionFolds.length || index == _VersionSelectPageState._index) return;
    _foldDirection = StageDirection.step(
      forward: index > _VersionSelectPageState._index,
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
    if (VersionConversionLock.instance.isLocked(version.id)) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).vsLockedBannerTitle,
        icon: CuIcons.warning,
        tone: CuNoticeTone.warning,
      );
      return;
    }
    final fold = _versionFolds[_VersionSelectPageState._index];
    final index = fold.versions.indexWhere((v) => v == version);
    if (index == -1) {
      debugPrint('没有找到配置信息');
      return;
    }
    final l10n = AppLocalizations.of(context);
    final tag = version.tag;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: l10n.verSelDeleteVersionTitle(tag),
        message: l10n.verSelDeleteVersionMsg(tag),
        actions: [
          CuDialogAction(label: l10n.commonCancel),
          CuDialogAction(
            label: l10n.commonDelete,
            style: CuDialogActionStyle.danger,
            onTap: () async {
              try {
                final deleted = await config.versionOptions.deleteVersion(
                  version,
                );
                if (!deleted) {
                  addLog(.warning, '删除失败：无法删除游戏文件 $tag', tag: 'Version');
                  if (mounted) {
                    showFeedbackNotice(
                      context: context,
                      title: AppL10n.current.vsModsDeleteFailedTitle,
                      content: AppL10n.current.vsDeleteGameFailedContent,
                      tone: CuNoticeTone.danger,
                    );
                  }
                  return;
                }
                _invalidateCache(fold);
                await config.save();
                if (mounted) _updateView(forceRefresh: true);
              } catch (e) {
                addLog(.warning, '删除版本失败 [$tag]：$e', tag: 'Version');
                if (mounted) {
                  showFeedbackNotice(
                    context: context,
                    title: AppL10n.current.vsModsDeleteFailedTitle,
                    content: AppL10n.current.vsDeleteGameFailedContent,
                    tone: CuNoticeTone.danger,
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _renameFold(int index) async {
    if (index < 0 || index >= _versionFolds.length) return;
    final l10n = AppLocalizations.of(context);
    final fold = _versionFolds[index];
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: isDesktop
            ? l10n.verSelRenameFolderTitle
            : l10n.verSelRenameCategoryTitle,
        label: isDesktop
            ? l10n.verSelFolderNameLabel
            : l10n.verSelCategoryNameLabel,
        defaultText: fold.tag,
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((other) => other != fold && other.tag == tag)) {
            return l10n.verSelNameExists;
          }
          return null;
        },
      ),
    );
    if (tag == null || tag == fold.tag || !mounted) return;
    _invalidateCache(fold);
    _setState(() => fold.tag = tag);
    await config.save();
    if (!mounted) return;
    _reportFold();
  }

  void _deleteFold(int index) {
    if (index < 0 || index >= _versionFolds.length) return;
    final l10n = AppLocalizations.of(context);
    final fold = _versionFolds[index];
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: isDesktop
            ? l10n.verSelDeleteFolderTitle(localizedVersionFoldName(context, fold.tag))
            : l10n.verSelDeleteCategoryTitle(localizedVersionFoldName(context, fold.tag)),
        message: isDesktop
            ? l10n.verSelDeleteFolderMsg
            : l10n.verSelDeleteCategoryMsg,
        actions: [
          CuDialogAction(label: l10n.commonCancel),
          CuDialogAction(
            label: l10n.commonDelete,
            style: CuDialogActionStyle.danger,
            onTap: () async {
              _invalidateCache(fold);
              _versionFolds.removeAt(index);
              if (_versionFolds.isEmpty) {
                defaultVersionFold();
              }
              final nextIndex = _VersionSelectPageState._index >= _versionFolds.length
                  ? _versionFolds.length - 1
                  : _VersionSelectPageState._index;
              await config.save();
              if (!mounted) return;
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
    final index = _versionFolds[_VersionSelectPageState._index].versions.indexWhere(
      (v) => v == version,
    );
    if (index == -1) return;
    _versionFolds[_VersionSelectPageState._index].versions[index].like =
        !_versionFolds[_VersionSelectPageState._index].versions[index].like;
    await config.save();
    if (mounted) _setState(() {});
  }

  void _updateView({bool forceRefresh = false}) {
    if (!mounted) return;
    if (forceRefresh) _invalidateCache(_versionFolds[_VersionSelectPageState._index]);
    _reportFold();
    _loadFold(_VersionSelectPageState._index, forceRefresh: forceRefresh);
  }

  Future<void> _popToSettingOf(Mindustry version) async {
    // 返回后是否要重读：只在版本设置真的改了数据时才失效缓存。
    // 之前是无条件 `forceRefresh: true`，导致「被版本设置页压住 → 返回」一定
    // 重新扫描 isolate，看起来像缓存被压栈压丢了；实际缓存本身没丢。
    final foldBefore = _VersionSelectPageState._index < _versionFolds.length
        ? _versionFolds[_VersionSelectPageState._index]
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
    final foldAfter = _VersionSelectPageState._index < _versionFolds.length
        ? _versionFolds[_VersionSelectPageState._index]
        : null;
    final metaAfter = foldAfter == null ? null : _foldMetaSignature(foldAfter);
    if (metaBefore != metaAfter) {
      // 名称 / 加载器 / 隔离态 / 收藏等真的变了：失效当前目录缓存再读
      _updateView(forceRefresh: true);
    }
  }

  Future<void> _createVariant(Mindustry version) async {
    final created = await showCreateVersionVariantDialog(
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
        final l10n = AppLocalizations.of(context);
        showFeedbackNotice(
          context: context,
          title: l10n.verSelAddFolderFailedTitle,
          content: l10n.verSelAddFolderNotExists,
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }

    final defaultTag = folderPath.split(Platform.pathSeparator).last;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: l10n.verSelAddFolderTitle,
        label: l10n.verSelFolderNameLabel,
        defaultText: defaultTag,
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((fold) => fold.tag == tag)) {
            return l10n.verSelNameExists;
          }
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
          ? l10n.verSelAddFolderFoundToast(scanned.length)
          : l10n.verSelAddFolderEmptyToast,
      icon: CuIcons.check,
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
    if (!mounted) return;
    await _loadFold(_versionFolds.length - 1, forceRefresh: true);
  }

  Future<void> _addNewCategory() async {
    final l10n = AppLocalizations.of(context);
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: l10n.verSelNewCategoryTitle,
        label: l10n.verSelCategoryNameLabel,
        defaultText: l10n.verSelCategoryDefaultName,
        validate: (tag) {
          final error = WindowsFileNameValidator.tagValidate(tag);
          if (error != null) return error;
          if (_versionFolds.any((fold) => fold.tag == tag)) {
            return l10n.verSelNameExists;
          }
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
        final l10n = AppLocalizations.of(context);
        showFeedbackNotice(
          context: context,
          title: l10n.verSelNewCategoryFailedTitle,
          content: l10n.verSelNewCategoryFailedMsg,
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
    if (!mounted) return;
    await _loadFold(_versionFolds.length - 1, forceRefresh: true);
  }

  Future<List<Mindustry>> _scanGameVersions(String folderPath) async {
    final result = <Mindustry>[];
    final rootDir = Directory(folderPath);
    if (!await rootDir.exists()) return result;

    try {
      await for (final entity in rootDir.list(followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.jar')) {
          try {
            final version = await _recognizeJar(folderPath, entity.path);
            if (version != null) result.add(version);
          } catch (e) {
            addLog(.warning, '识别版本文件失败 [${entity.path}]：$e', tag: 'Version');
          }
          continue;
        }
        if (entity is Directory) {
          try {
            await for (final sub in entity.list(followLinks: false)) {
              if (sub is File && sub.path.toLowerCase().endsWith('.jar')) {
                final version = await _recognizeJar(folderPath, sub.path);
                if (version != null) result.add(version);
                break;
              }
            }
          } catch (e) {
            addLog(.warning, '跳过不可读版本子目录 [${entity.path}]：$e', tag: 'Version');
          }
        }
      }
    } catch (e) {
      addLog(.warning, '扫描版本目录失败 [$folderPath]：$e', tag: 'Version');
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
        XTypeGroup(label: 'Mindustry', extensions: ['jar', 'zip', 'apk']),
      ],
    );
    if (filePath == null || !mounted) return;

    final FileReader reader;
    try {
      reader = await FileReader.fromPath(filePath);
    } catch (e) {
      addLog(.warning, '读取外部游戏文件失败 [$filePath]：$e', tag: 'Version');
      if (mounted) {
        showFeedbackNotice(
          context: context,
          title: AppL10n.current.vsImportFailedTitle,
          content: removeNewlines('$e'),
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }
    if (!mounted) return;

    final version = await promptAndImportLocalGame(
      reader: reader,
      targetFold: _versionFolds[_VersionSelectPageState._index],
      context: context,
    );
    if (version == null || !mounted) return;

    _updateView(forceRefresh: true);
  }

  Future<void> _scanSteamVersions() async {
    if (!isDesktop) return;

    addLog(.info, '扫描 Steam 版', tag: 'Steam');
    final List<SteamInstall> installs;
    try {
      installs = await SteamLibrary.detect();
    } catch (e) {
      addLog(.warning, '扫描 Steam 库失败：$e', tag: 'Steam');
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showFeedbackNotice(
          context: context,
          title: l10n.verSelSteamNotFoundTitle,
          content: removeNewlines('$e'),
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }
    if (!mounted) return;

    if (installs.isEmpty) {
      addLog(.warning, '没有检测到 Steam 版 Mindustry', tag: 'Steam');
      final l10n = AppLocalizations.of(context);
      showFeedbackNotice(
        context: context,
        title: l10n.verSelSteamNotFoundTitle,
        content: l10n.verSelSteamNotFoundMsg,
        tone: CuNoticeTone.warning,
      );
      return;
    }

    final added = <String>[];
    final refreshed = <String>[];
    try {
      for (final install in installs) {
        final result = await SteamVersion.addOrRefresh(install: install);
        (result.created ? added : refreshed).add(result.version.tag);
      }
    } catch (e) {
      addLog(.warning, '添加 Steam 版本失败：$e', tag: 'Steam');
      if (mounted) {
        showFeedbackNotice(
          context: context,
          title: AppL10n.current.vsImportFailedTitle,
          content: removeNewlines('$e'),
          tone: CuNoticeTone.danger,
        );
      }
      return;
    }
    if (!mounted) return;

    final steamIndex = _versionFolds.indexWhere(
      (fold) => fold.tag == SteamVersion.foldTag,
    );
    _invalidateCache();
    await _loadFold(steamIndex == -1 ? _VersionSelectPageState._index : steamIndex, forceRefresh: true);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final sep = l10n.localeName.startsWith('zh') ? '、' : ', ';
    showFeedbackNotice(
      context: context,
      icon: CuIcons.gamepad,
      title: l10n.verSelSteamFoundTitle(installs.length),
      content: [
        if (added.isNotEmpty) l10n.verSelSteamAdded(added.join(sep)),
        if (refreshed.isNotEmpty) l10n.verSelSteamRefreshed(refreshed.join(sep)),
      ].join('\n'),
      tone: CuNoticeTone.success,
    );
  }

  /// Android：导入手机本地游戏（支持直接抽取已安装 APK / 选择本地 APK 走 android-wrapper，
  /// 也保留下载桌面版 jar 走内置 JVM 桥 + 迁移存档的路线）
  Future<void> _importAndroidLocalGame() async {
    if (!Platform.isAndroid) return;
    final l10n = AppLocalizations.of(context);
    addLog(.info, '开始导入手机本地 Mindustry 游戏', tag: 'Version');

    final installedApps = await AndroidLocalGameImport.listInstalledApps();
    if (!mounted) return;

    AndroidInstalledMindustry? installed;
    if (installedApps.isEmpty) {
      addLog(.info, '未检测到手机上安装 Mindustry，提供本地 APK 或存档压缩包导入入口', tag: 'Version');
      final choice = await CuDialog.showValue<_AndroidEmptyImportChoice>(
        context,
        kind: CuDialogKind.confirm,
        title: l10n.verSelAndroidNotInstalledTitle,
        message: l10n.verSelAndroidNotInstalledZipMsg,
        actions: [
          CuDialogAction<_AndroidEmptyImportChoice>(label: l10n.commonCancel),
          CuDialogAction<_AndroidEmptyImportChoice>(
            label: l10n.verSelAndroidPickZipBtn,
            value: _AndroidEmptyImportChoice.zip,
          ),
          CuDialogAction<_AndroidEmptyImportChoice>(
            label: l10n.verSelAndroidPickLocalApkBtn,
            style: CuDialogActionStyle.primary,
            value: _AndroidEmptyImportChoice.localApk,
          ),
        ],
      );
      if (choice == null || !mounted) return;
      if (choice == _AndroidEmptyImportChoice.localApk) {
        await _pickAndImportLocalApk(l10n);
        return;
      }
    } else if (installedApps.length == 1) {
      installed = installedApps.first;
    } else {
      final pickResult = await _pickInstalledAndroidApp(l10n, installedApps);
      if (pickResult == null || !mounted) return;
      if (pickResult.pickLocalApk) {
        await _pickAndImportLocalApk(l10n);
        return;
      }
      installed = pickResult.app;
    }

    // 已选中手机上安装的某个游戏：优先提供「直接导入 APK（ART 直跑）」与「下载桌面版并导存档（JVM 桥）」
    if (installed != null) {
      if (installed.canImportApk) {
        final route = await CuDialog.showValue<_AndroidAppImportRoute>(
          context,
          kind: CuDialogKind.confirm,
          title: l10n.verSelAndroidImportApkModeTitle,
          message: l10n.verSelAndroidImportApkModeMsg(
            installed.displayLabel,
            installed.packageName,
          ),
          actions: [
            CuDialogAction<_AndroidAppImportRoute>(label: l10n.commonCancel),
            CuDialogAction<_AndroidAppImportRoute>(
              label: l10n.verSelAndroidImportBridgeBtn,
              value: _AndroidAppImportRoute.bridgeWithSaves,
            ),
            CuDialogAction<_AndroidAppImportRoute>(
              label: l10n.verSelAndroidImportApkBtn,
              style: CuDialogActionStyle.primary,
              value: _AndroidAppImportRoute.directApk,
            ),
          ],
        );
        if (route == null || !mounted) return;
        if (route == _AndroidAppImportRoute.directApk) {
          await _importInstalledApkDirectly(l10n, installed);
          return;
        }
      } else if (installed.isSplitApk) {
        showToast(
          context: context,
          text: l10n.verSelAndroidSplitApkHint,
          icon: CuIcons.info,
          tone: CuNoticeTone.warning,
        );
      }
    }

    await _importAndroidSavesAsBridgeVersion(l10n, installed: installed);
  }

  Future<({AndroidInstalledMindustry? app, bool pickLocalApk})?>
  _pickInstalledAndroidApp(
    AppLocalizations l10n,
    List<AndroidInstalledMindustry> apps,
  ) {
    return CuDialog.showPanel<({AndroidInstalledMindustry? app, bool pickLocalApk})>(
      context,
      title: l10n.verSelAndroidPickAppTitle,
      icon: CuIcons.smartphone,
      maxWidth: 460,
      actions: [
        CuDialogAction<({AndroidInstalledMindustry? app, bool pickLocalApk})>(
          label: l10n.commonCancel,
        ),
        CuDialogAction<({AndroidInstalledMindustry? app, bool pickLocalApk})>(
          label: l10n.verSelAndroidPickLocalApkBtn,
          value: (app: null, pickLocalApk: true),
        ),
      ],
      builder: (dialogContext) {
        final colors = AppColors.of(dialogContext);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            Text(
              l10n.verSelAndroidPickAppSub,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
            for (final app in apps)
              CuEntryTile(
                icon: CuIcons.smartphone,
                title: app.displayLabel,
                subtitle: [
                  app.packageName,
                  if (app.versionName != null &&
                      app.versionName!.trim().isNotEmpty)
                    app.versionName!.trim(),
                  if (app.isSplitApk) 'Split APK',
                ].join(' · '),
                onTap: () => Navigator.of(
                  dialogContext,
                ).pop((app: app, pickLocalApk: false)),
              ),
          ],
        );
      },
    );
  }

  Future<void> _pickAndImportLocalApk(AppLocalizations l10n) async {
    final filePath = await PathSelector.selectFile(
      confirmButtonText: l10n.vsImportBtn,
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'APK',
          extensions: ['apk'],
          mimeTypes: [
            'application/vnd.android.package-archive',
            'application/octet-stream',
          ],
        ),
      ],
    );
    if (filePath == null || filePath.trim().isEmpty || !mounted) return;

    final FileReader reader;
    try {
      reader = await FileReader.fromPath(filePath.trim());
    } catch (e) {
      addLog(.warning, '读取本地 APK 失败 [$filePath]：$e', tag: 'Wrapper');
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: l10n.vsImportFailedTitle,
        content: removeNewlines('$e'),
        tone: CuNoticeTone.danger,
      );
      return;
    }
    if (!mounted) return;

    final version = await promptAndImportLocalGame(
      reader: reader,
      targetFold: _versionFolds[_VersionSelectPageState._index],
      context: context,
    );
    if (version == null || !mounted) return;
    _updateView(forceRefresh: true);
  }

  Future<void> _importInstalledApkDirectly(
    AppLocalizations l10n,
    AndroidInstalledMindustry app,
  ) async {
    showToast(
      context: context,
      text: l10n.verSelAndroidExtractingApk,
      icon: CuIcons.smartphone,
      tone: CuNoticeTone.info,
    );

    final created = await AndroidLocalGameImport.importInstalledApkAsVersion(
      app: app,
      targetFold: _versionFolds.isEmpty
          ? null
          : _versionFolds[_VersionSelectPageState._index],
    );
    if (!mounted) return;

    if (created == null) {
      showFeedbackNotice(
        context: context,
        title: l10n.verSelAndroidImportFailedTitle,
        content: l10n.verSelAndroidExtractFailed,
        tone: CuNoticeTone.danger,
      );
      return;
    }

    _invalidateCache();
    await _loadFold(_VersionSelectPageState._index, forceRefresh: true);
    if (!mounted) return;

    final migrateSaves = await CuDialog.show(
      context,
      kind: CuDialogKind.confirm,
      title: l10n.verSelAndroidMigrateSavePromptTitle(created.tag),
      message: l10n.verSelAndroidMigrateSavePromptMsg,
      actions: [
        CuDialogAction(label: l10n.verSelAndroidSkipBtn),
        CuDialogAction(
          label: l10n.verSelAndroidMigrateSaveBtn,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    if (!migrateSaves || !mounted) return;

    final saveSource = await _acquireAndroidSaveSource(
      l10n,
      installed: app,
    );
    if (saveSource == null || !mounted) return;

    try {
      final report = await LocalSaveImport.run(
        version: created,
        sourceDataPath: saveSource.sourceDir,
      );
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: CuIcons.smartphone,
        title: l10n.verSelAndroidImportDoneTitle(created.tag),
        content: report?.summary ?? l10n.vsNothingToImportTitle,
        tone: CuNoticeTone.success,
      );
    } finally {
      await AndroidLocalGameImport.cleanupStagingDir(saveSource.stagingDir);
    }
  }

  Future<({String sourceDir, String? stagingDir})?> _acquireAndroidSaveSource(
    AppLocalizations l10n, {
    required AndroidInstalledMindustry? installed,
  }) async {
    if (installed == null) {
      final extracted = await _pickAndExtractAndroidSaveZip(l10n);
      if (extracted == null || !mounted) return null;
      return (
        sourceDir: AndroidLocalGameImport.resolveMindustryDataRoot(extracted),
        stagingDir: extracted,
      );
    }

    // 1. 先尝试直接读取本地游戏存档目录
    var sourceDir = AndroidLocalGameImport.probeReadableDataDir(
      preferredPath: installed.dataDir,
    );

    // 2. Android 10 及以下授予传统存储权限即可直读 Android/data
    if (sourceDir == null && !installed.hasScopedAndroidDataRestriction) {
      final authorize = await CuDialog.show(
        context,
        kind: CuDialogKind.confirm,
        title: l10n.verSelAndroidImportAuthTitle,
        message: l10n.verSelAndroidImportAuthMsg,
        actions: [
          CuDialogAction(label: l10n.commonCancel),
          CuDialogAction(
            label: l10n.verSelAndroidImportAuthBtn,
            style: CuDialogActionStyle.primary,
          ),
        ],
      );
      if (!authorize || !mounted) return null;

      await AndroidLocalGameImport.requestStorageAuthorization();
      if (!mounted) return null;

      sourceDir = AndroidLocalGameImport.probeReadableDataDir(
        preferredPath: installed.dataDir,
      );
    }

    if (sourceDir != null) {
      return (sourceDir: sourceDir, stagingDir: null);
    }

    // 3. Android 11+ 分区存储（或授权后仍不可读）：提供「导出压缩包 (.zip)」与「SAF 直达目录授权」
    final mode = await CuDialog.showValue<_AndroidImportMode>(
      context,
      kind: CuDialogKind.confirm,
      title: l10n.verSelAndroidImportSourceTitle,
      message: l10n.verSelAndroidImportSourceMsg(installed.packageName),
      actions: [
        CuDialogAction<_AndroidImportMode>(label: l10n.commonCancel),
        CuDialogAction<_AndroidImportMode>(
          label: l10n.verSelAndroidPickSafBtn,
          value: _AndroidImportMode.saf,
        ),
        CuDialogAction<_AndroidImportMode>(
          label: l10n.verSelAndroidPickZipBtn,
          style: CuDialogActionStyle.primary,
          value: _AndroidImportMode.zip,
        ),
      ],
    );
    if (mode == null || !mounted) return null;

    if (mode == _AndroidImportMode.zip) {
      final extracted = await _pickAndExtractAndroidSaveZip(l10n);
      if (extracted == null || !mounted) return null;
      return (
        sourceDir: AndroidLocalGameImport.resolveMindustryDataRoot(extracted),
        stagingDir: extracted,
      );
    }

    try {
      final staged = await AndroidLocalGameImport.pickDataDirViaSaf(
        packageName: installed.packageName,
      );
      if (!mounted || staged == null) return null;
      return (
        sourceDir: AndroidLocalGameImport.resolveMindustryDataRoot(staged),
        stagingDir: staged,
      );
    } catch (e) {
      addLog(.warning, 'SAF 读取手机存档目录失败：$e', tag: 'Version');
      if (!mounted) return null;
      showFeedbackNotice(
        context: context,
        title: l10n.verSelAndroidImportFailedTitle,
        content: l10n.verSelAndroidSafReadFailed,
        tone: CuNoticeTone.warning,
      );
      return null;
    }
  }

  /// 旧路线保留：获取手机本地存档后下载对应桌面版 .jar 创建内置 JVM 桥隔离版本
  Future<void> _importAndroidSavesAsBridgeVersion(
    AppLocalizations l10n, {
    required AndroidInstalledMindustry? installed,
  }) async {
    final saveSource = await _acquireAndroidSaveSource(
      l10n,
      installed: installed,
    );
    if (saveSource == null || !mounted) return;
    final sourceDir = saveSource.sourceDir;
    final stagingDir = saveSource.stagingDir;

    try {
      // 4. 读取本地游戏版本号；自动识别不到时让玩家输入版本号（如 v146）
      var releaseTag = AndroidLocalGameImport.resolveVersionTag(
        installed: installed,
        sourceDataPath: sourceDir,
      );
      if (releaseTag == null) {
        if (!mounted) return;
        final input = await showAnimatedDialog<String>(
          context: context,
          pageBuilder: (_, _, _) => TagInputDialog(
            title: l10n.verSelAndroidVersionPromptTitle,
            label: l10n.verSelAndroidVersionPromptLabel,
            defaultText: 'v146',
            validate: (value) {
              final parsed = AndroidLocalGameImport.parseMindustryVersionTag(
                value,
              );
              return parsed == null ? l10n.verSelAndroidVersionInvalid : null;
            },
          ),
        );
        if (input == null || !mounted) return;
        releaseTag = AndroidLocalGameImport.parseMindustryVersionTag(input);
        if (releaseTag == null) return;
      }

      showToast(
        context: context,
        text: l10n.verSelAndroidFetchingRelease(releaseTag),
        icon: CuIcons.download,
        tone: CuNoticeTone.info,
      );

      // 5. 查找对应 release，下载 jar 并创建 tag 为对应版本号的隔离版本
      final prep = await prepareGameVersion(
        game: CloudGameInfo(tag: releaseTag, release: releaseTag),
        isolation: true,
      );
      if (!mounted) return;
      final meta = prep.task?.mindustryMeta;
      if (meta == null) {
        showFeedbackNotice(
          context: context,
          title: l10n.verSelAndroidImportFailedTitle,
          content: prep.failure ?? l10n.verSelAndroidReleaseNotFound(releaseTag),
          tone: CuNoticeTone.danger,
        );
        return;
      }

      final targetTag = AndroidLocalGameImport.uniqueTagFor(meta.tag);
      final downloadTask = MindustryDownloadTask(
        mindustryMeta: meta,
        tag: targetTag,
        isolation: true,
      );
      final finished = Completer<void>();
      void onTaskUpdate() {
        if (downloadTask.status != TaskStatus.pending &&
            downloadTask.status != TaskStatus.process) {
          downloadTask.removeListener(onTaskUpdate);
          if (!finished.isCompleted) finished.complete();
        }
      }

      downloadTask.addListener(onTaskUpdate);
      addTask(downloadTask);
      onTaskUpdate();
      await finished.future;
      if (!mounted) return;

      final created = downloadTask.createdVersion;
      if (downloadTask.status != TaskStatus.completed || created == null) {
        showFeedbackNotice(
          context: context,
          title: l10n.verSelAndroidImportFailedTitle,
          content: downloadTask.statusLabel ?? l10n.verSelAndroidDownloadFailed,
          tone: CuNoticeTone.danger,
        );
        return;
      }

      // 6. 自动把手机本地存档导入新创建的版本
      final report = await LocalSaveImport.run(
        version: created,
        sourceDataPath: sourceDir,
      );
      if (!mounted) return;

      _invalidateCache();
      await _loadFold(0, forceRefresh: true);
      if (!mounted) return;

      showFeedbackNotice(
        context: context,
        icon: CuIcons.smartphone,
        title: l10n.verSelAndroidImportDoneTitle(created.tag),
        content: report?.summary ?? l10n.vsNothingToImportTitle,
        tone: CuNoticeTone.success,
      );
    } finally {
      await AndroidLocalGameImport.cleanupStagingDir(stagingDir);
    }
  }

  /// 选择并解压 Mindustry 导出的 `.zip` 存档压缩包到临时目录
  Future<String?> _pickAndExtractAndroidSaveZip(AppLocalizations l10n) async {
    final zipPath = await PathSelector.selectFile(
      confirmButtonText: l10n.vsImportBtn,
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'ZIP',
          extensions: ['zip'],
          mimeTypes: [
            'application/zip',
            'application/x-zip-compressed',
            'application/octet-stream',
          ],
        ),
      ],
    );
    if (zipPath == null || zipPath.trim().isEmpty || !mounted) return null;

    showToast(
      context: context,
      text: l10n.verSelAndroidExtractingZip,
      icon: CuIcons.archive,
      tone: CuNoticeTone.info,
    );

    try {
      return await AndroidLocalGameImport.extractExportedZipToStaging(
        zipPath.trim(),
      );
    } catch (e) {
      addLog(.warning, '解压手机导出存档压缩包失败：$e', tag: 'Version');
      if (!mounted) return null;
      showFeedbackNotice(
        context: context,
        title: l10n.verSelAndroidImportFailedTitle,
        content: l10n.verSelAndroidZipReadFailed,
        tone: CuNoticeTone.danger,
      );
      return null;
    }
  }

  List<(Mindustry, _VersionEntry)> _visibleEntries() {
    final entries = _read;
    if (entries == null || _versionFolds.isEmpty) return const [];
    final byId = {
      for (final version in _versionFolds[_VersionSelectPageState._index].versions) version.id: version,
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
    return _versionFolds[_VersionSelectPageState._index].versions
        .where((version) => _matchesCategory(version, category))
        .length;
  }

  void _setCategory(int category) {
    if (category == _category) return;
    final forward = category > _category;
    _setState(() {
      _category = category;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
    });
  }

  void _toggleLikeOnly() {
    _setState(() {
      _likeOnly = !_likeOnly;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
    });
  }

  void _setSortMode(VersionSortMode mode) {
    if (mode == _sortMode) return;
    final orderBefore = [for (final pair in _visibleEntries()) pair.$1.id];
    _setState(() {
      _sortMode = mode;
      final orderAfter = [for (final pair in _visibleEntries()) pair.$1.id];
      // 只有排序结果真的发生变化时才触发舞台重排动画，避免顺序未变却原地重播入场
      if (!listEquals(orderBefore, orderAfter)) {
        _dataDirection = StageDirection.none;
        _dataEpoch++;
      }
    });
  }

  void _setViewMode(VersionViewMode mode) {
    if (mode == _viewMode) return;
    // 只触发内层视图分项舞台（卡片 ↔ 列表，默认中心缩放），不惊动中层分类/数据舞台
    _setState(() {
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
    _setState(() {
      _category = 0;
      _likeOnly = false;
      _searchQuery = '';
      _dataDirection = StageDirection.none;
      _dataEpoch++;
    });
  }

  String _formatPlayTime(Duration? playTime) {
    final l10n = AppLocalizations.of(context);
    if (playTime == null) return l10n.verSelPlayTimeNever;
    final minutes = playTime.inMinutes;
    if (minutes < 1) return l10n.verSelPlayTimeLessMin;
    if (minutes < 60) return l10n.verSelPlayTimeMinutes(minutes);
    return l10n.verSelPlayTimeHours((minutes / 60).toStringAsFixed(1));
  }

  String _formatLastLaunch(DateTime? time) {
    final l10n = AppLocalizations.of(context);
    if (time == null) return l10n.verSelLastLaunchNever;
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return l10n.verSelLastLaunchJustNow;
    if (diff.inMinutes < 60) return l10n.verSelLastLaunchMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.verSelLastLaunchHoursAgo(diff.inHours);
    return l10n.verSelLastLaunchDaysAgo(diff.inDays);
  }

  String _isolationLabel(Mindustry version) {
    final l10n = AppLocalizations.of(context);
    if (version.steam || version.hasExternalDataDir) {
      return l10n.verSelIsolationExternal;
    }
    return version.isolation
        ? l10n.verSelIsolationIsolated
        : l10n.verSelIsolationShared;
  }

  /// 右键菜单与行尾 `···` 共用的菜单项列表
  List<ContextMenuEntry> _versionContextEntries(Mindustry version) {
    final l10n = AppLocalizations.of(context);
    return [
      ContextMenuAction(
        icon: CuIcons.settings,
        label: l10n.verSelActionSettings,
        onSelected: () => _popToSettingOf(version),
      ),
      ContextMenuAction(
        icon: CuIcons.copy,
        label: l10n.verSelActionCreateVariant,
        onSelected: () => _createVariant(version),
      ),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: CuIcons.trash,
        label: l10n.verSelActionDeleteVersion,
        danger: true,
        onSelected: () => _delete(version),
      ),
    ];
  }

  List<CuMenuItem> _versionMenuItems(Mindustry version) {
    final l10n = AppLocalizations.of(context);
    return [
      CuMenuItem(
        icon: CuIcons.settings,
        label: l10n.verSelActionSettings,
        onSelected: () => _popToSettingOf(version),
      ),
      CuMenuItem(
        icon: CuIcons.copy,
        label: l10n.verSelActionCreateVariant,
        onSelected: () => _createVariant(version),
      ),
      CuMenuItem(
        icon: CuIcons.trash,
        label: l10n.verSelActionDeleteVersion,
        danger: true,
        onSelected: () => _delete(version),
      ),
    ];
  }

}

enum _AndroidImportMode { zip, saf }

enum _AndroidEmptyImportChoice { localApk, zip }

enum _AndroidAppImportRoute { directApk, bridgeWithSaves }
