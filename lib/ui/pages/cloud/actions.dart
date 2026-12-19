part of 'version_cloud_save_page.dart';

extension _VersionCloudSaveActions on _VersionCloudSaveContentState {
  // ── 数据与动作 ──

  /// 拉取当前版本的三方同步状态、槽位、快照历史、上传预算与账号配额
  Future<void> _reload() async {
    if (_seed != null) return;
    VersionCloudSaveContent.reloadCount++;
    final epoch = ++_reloadEpoch;
    final version = _version;
    final expectedProfileKey = _profileKeyFor(version);
    _activeProfileKey = expectedProfileKey;

    bool isStaleRequest() =>
        !mounted ||
        epoch != _reloadEpoch ||
        _profileKeyFor(_version) != expectedProfileKey;

    final fetchOverride = VersionCloudSaveContent.debugFetchOverride;
    if (fetchOverride == null && !_accounts.isConfigured) {
      if (mounted) {
        _setState(() {
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    // 缓存按「账号 + 同步单元 + 数据目录」隔离，避免串用旧存档视图
    final cacheKey = expectedProfileKey;
    final cached = _cloudPageCache[cacheKey];
    if (cached != null) {
      _setState(() {
        _slot = cached.slot;
        _snapshots = cached.snapshots;
        _estimate = cached.estimate;
        _quota = cached.quota;
        _syncOutcome = cached.outcome;
        _loading = false;
        _error = null;
      });
    } else {
      _setState(() {
        _loading = true;
        _error = null;
        _slot = null;
        _snapshots = const [];
        _estimate = null;
        _quota = null;
        _syncOutcome = null;
      });
    }

    try {
      if (fetchOverride != null) {
        final fetched = await fetchOverride(version);
        if (isStaleRequest()) return;
        _cloudPageCache[cacheKey] = _CloudPageCacheEntry(
          slot: fetched.slot,
          snapshots: fetched.snapshots,
          estimate: null,
          quota: null,
          outcome: fetched.outcome,
        );
        _setState(() {
          _loading = false;
          _slot = fetched.slot;
          _snapshots = fetched.snapshots;
          _estimate = null;
          _quota = null;
          _syncOutcome = fetched.outcome;
        });
        return;
      }

      await _accounts.ensureRestored();
      if (isStaleRequest()) return;
      if (!_accounts.isLoggedIn) {
        _setState(() {
          _loading = false;
          _slot = null;
          _snapshots = const [];
          _estimate = null;
          _quota = null;
          _syncOutcome = null;
        });
        return;
      }

      final token = await _accounts.ensureAccessToken();
      if (isStaleRequest()) return;
      if (token == null) {
        throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
      }

      // 走热扫同步状态（约 0.67s），同时拿到槽位与本机/云端两侧摘要
      final outcome = await CloudSaveService.syncStatus(
        accessToken: token,
        version: version,
      );
      if (isStaleRequest()) return;
      final slot = outcome.slot;
      final snapshots = slot == null
          ? const <CloudSaveSnapshot>[]
          : (await CloudSaveService.snapshots(
              accessToken: token,
              slotId: slot.id,
            )).snapshots;
      if (isStaleRequest()) return;

      // 预算与配额拉取失败不影响主流程，仅记录日志
      CloudUploadEstimate? estimate;
      Set<String> officialKeys = const {};
      try {
        officialKeys = await officialModKeys();
      } on Object catch (error) {
        addLog(
          .warning,
          '读官方列表失败，预算按不带模组字节算：${removeNewlines('$error')}',
          tag: 'Cloud',
        );
      }
      if (isStaleRequest()) return;
      try {
        estimate = await CloudSaveService.estimateUpload(
          version,
          includeBytesWhen: officialKeys.isEmpty
              ? null
              : (mod) => !_isOfficialMod(mod, officialKeys),
        );
      } catch (error) {
        addLog(.warning, '算本机清单体积失败：${removeNewlines('$error')}', tag: 'Cloud');
      }
      if (isStaleRequest()) return;

      CloudSaveQuota? quota;
      try {
        quota = await CloudSaveService.quota(accessToken: token);
      } catch (error) {
        addLog(.warning, '读云端配额失败：${removeNewlines('$error')}', tag: 'Cloud');
      }

      if (isStaleRequest()) return;
      _cloudPageCache[cacheKey] = _CloudPageCacheEntry(
        slot: slot,
        snapshots: snapshots,
        estimate: estimate,
        quota: quota,
        outcome: outcome,
      );
      _setState(() {
        _loading = false;
        _slot = slot;
        _snapshots = snapshots;
        _estimate = estimate;
        _quota = quota;
        _syncOutcome = outcome;
      });
    } on MdtbbsException catch (error) {
      if (isStaleRequest()) return;
      if (cached != null) {
        addLog(.warning, '刷新云存档状态失败：$error', tag: 'Cloud');
        _setState(() => _loading = false);
        return;
      }
      _setState(() {
        _loading = false;
        _error = error.toString();
      });
    } catch (error) {
      if (isStaleRequest()) return;
      if (cached != null) {
        addLog(.warning, '刷新云存档状态失败：$error', tag: 'Cloud');
        _setState(() => _loading = false);
        return;
      }
      _setState(() {
        _loading = false;
        _error = removeNewlines('$error');
      });
    }
  }

  /// 切换当前版本的云存档自动同步开关；全局总开关关闭时自动连带打开
  Future<void> _toggleVersionEnabled(bool value) async {
    final version = _version;
    var openedGlobal = false;
    if (value && !CloudSaveService.globallyEnabled) {
      await CloudSaveService.setGlobalEnabled(true);
      openedGlobal = true;
    }
    final ok = await CloudSaveService.setEnabled(version, value);
    if (!ok || !mounted) return;
    _setState(() {});
    showToast(
      context: context,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
      text: openedGlobal
          ? AppL10n.current.cloudEnabledWithGlobalToast(version.tag)
          : (value
                ? AppL10n.current.cloudEnabledToast(version.tag)
                : AppL10n.current.cloudDisabledToast(version.tag)),
    );
    addLog(
      .info,
      '[${version.tag}] 云存档${value ? '开启' : '关闭'}，数据目录：${version.dataPath}',
      tag: 'Cloud',
    );
  }

  /// 在默认存档视图下快速开启本版本的存档隔离，并立即刷新云存档状态
  Future<void> _enableIsolation() async {
    final version = _version;
    if (version.steam || version.isolation) return;
    version.isolation = true;
    await config.save();
    addLog(
      .info,
      '[${version.tag}] 存档隔离开启，数据目录：${version.dataPath}',
      tag: 'Version',
    );
    if (!mounted) return;
    showToast(
      context: context,
      icon: CuIcons.folderCopy,
      tone: CuNoticeTone.success,
      text: AppL10n.current.cloudIsolationEnabledToast(version.tag),
    );
    _reloadEpoch++;
    _setState(() {
      _syncOutcome = null;
      _slot = null;
      _snapshots = const [];
      _estimate = null;
      _quota = null;
      _cloudSlots = null;
      _error = null;
      _loading =
          _seed == null &&
          (VersionCloudSaveContent.debugFetchOverride != null ||
              (_accounts.isConfigured && _isLoggedIn));
      _activeProfileKey = _profileKeyFor(version);
    });
    await _reload();
  }

  /// 失效关联后重新新建并上传：先清掉失效绑定再走上传流程
  Future<void> _recreateFromStale() async {
    final version = _version;
    final profile = CloudSaveService.profileIdOf(version);
    if (profile == 'default') {
      await CloudSaveService.discardProfileBinding('default');
    } else {
      await CloudSaveService.unbind(version);
    }
    if (!mounted) return;
    await _runUpload(version: version);
  }

  /// 覆盖数据目录归属到当前登录账号
  Future<void> _takeover() async {
    try {
      await CloudSaveService.takeover(_version);
      addNotice(icon: CuIcons.swapHoriz, title: AppL10n.current.cloudOwnershipTakenToast);
      unawaited(_reload());
    } catch (error) {
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudOwnershipFailedTitle,
        content: describeMdtbbsError(error),
      );
    }
  }

  /// 上传当前版本的数据目录；冲突后强制覆盖需传服务端确认的 head id
  void _upload({String? confirmCurrentSnapshotId}) {
    final version = _version;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.confirm,
        title: AppL10n.current.cloudUploadConfirmTitle,
        message:
            AppL10n.current.cloudUploadConfirmMsg(version.tag),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.cloudUploadBtn,
            style: CuDialogActionStyle.primary,
            onTap: () => _runUpload(
              version: version,
              confirmCurrentSnapshotId: confirmCurrentSnapshotId,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runUpload({
    required Mindustry version,
    String? confirmCurrentSnapshotId,
  }) async {
    _setState(() => _busy = AppL10n.current.cloudBusyPrepareUpload);

    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
      }

      CloudSaveUploadResult? uploaded;
      final task = CloudSyncTask(
        direction: CloudSyncDirection.upload,
        versionTag: version.tag,
        idOverride: 'cloud_sync_manual_upload_${version.tag}',
        onRun: (task) async {
          // 官方列表里没有的模组恢复时装不回来，上传时把字节一起带上
          var officialKeys = const <String>{};
          try {
            task.setPhase(AppL10n.current.cloudPhaseCheckOfficialMods);
            officialKeys = await officialModKeys();
          } on Object catch (error) {
            addLog(
              .warning,
              '读官方列表失败，私有模组这次不带字节：${removeNewlines('$error')}',
              tag: 'Cloud',
            );
          }
          uploaded = await CloudSaveService.upload(
            accessToken: token,
            version: version,
            conflictPolicy: confirmCurrentSnapshotId == null
                ? CloudSaveConflictPolicy.normal
                : CloudSaveConflictPolicy.forceReplaceHead,
            confirmCurrentSnapshotId: confirmCurrentSnapshotId,
            includeBytesWhen: officialKeys.isEmpty
                ? null
                : (mod) => !_isOfficialMod(mod, officialKeys),
            onStatus: task.setPhase,
            onSendProgress: task.acceptBytes,
            cancelToken: task.cancelToken,
          );
          return AppL10n.current.cloudArchiveSizeLabel(formatBytes(uploaded!.archiveBytes));
        },
      );
      task.cancelWhenLoggedOut();
      addTask(task);
      if (mounted) _setState(() => _busy = AppL10n.current.cloudBusyUploading);
      await task.done;

      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: CuIcons.close, title: AppL10n.current.cloudUploadCancelled);
        return;
      }
      if (task.error != null) {
        final error = task.error;
        if (error is MdtbbsException && error.isConflict) {
          final headId =
              error.conflictCurrentSnapshotId ??
              (error is CloudSaveConflictException
                  ? error.outcome.remote?.snapshotId
                  : null);
          if (headId == null) {
            addNotice(
              icon: CuIcons.error,
              title: AppL10n.current.cloudConflictNewerTitle,
              content: AppL10n.current.cloudConflictNoRevMsg,
            );
            return;
          }
          _askForceReplace(headId);
        } else {
          addNotice(
            icon: CuIcons.error,
            title: AppL10n.current.cloudUploadFailedTitle,
            content: describeMdtbbsError(error ?? ''),
          );
        }
        return;
      }

      final result = uploaded!;
      final dropped = result.dropped;
      final guard = result.quotaGuard;
      final parts = <String>[
        AppL10n.current.cloudArchiveSizeLabel(formatBytes(result.archiveBytes)),
        if (dropped.isNotEmpty) AppL10n.current.cloudDroppedChangedFiles(dropped.length),
        if (guard.cleaned)
          AppL10n.current.cloudPrunedOldSnapshots(guard.deletedSnapshots, formatBytes(guard.freedBytes)),
        if (guard.remainingBytes != null)
          AppL10n.current.cloudQuotaRemaining(formatBytes(guard.remainingBytes!)),
      ];
      addNotice(
        icon: CuIcons.cloudUpload,
        title: AppL10n.current.cloudUploadedTitle,
        content: parts.join('；'),
      );
      await _reload();
    } on MdtbbsException catch (error) {
      if (!mounted) return;
      if (error.isConflict) {
        _askForceReplace(error.conflictCurrentSnapshotId);
      } else {
        addNotice(
          icon: CuIcons.error,
          title: AppL10n.current.cloudUploadFailedTitle,
          content: describeMdtbbsError(error),
        );
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudUploadFailedTitle,
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) _setState(() => _busy = null);
    }
  }

  /// 云端 head 比本机新时询问是否强制覆盖
  void _askForceReplace(String? currentSnapshotId) {
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudConflictNewerTitle,
        message:
            AppL10n.current.cloudOverwriteRemoteMsg,
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.cloudOverwriteBtn,
            style: CuDialogActionStyle.danger,
            onTap: () => _runUpload(
              version: _version,
              confirmCurrentSnapshotId: currentSnapshotId,
            ),
          ),
        ],
      ),
    );
  }

  /// 检查是否有运行中的游戏正在使用这份数据目录
  bool _gameRunningWith(Mindustry version) {
    for (final task in taskManager.currentTasks) {
      if (task is! LaunchMindustryTask) continue;
      if (task.status != TaskStatus.process) continue;
      final pid = task.gamePid;
      if (pid == null || !GameProcessWatch.isAlive(pid)) continue;
      if (p.equals(task.mindustry.dataPath, version.dataPath)) return true;
    }
    return false;
  }

  /// 确认并用指定快照覆盖本机数据目录
  void _restore(CloudSaveSnapshot snapshot) {
    final version = _version;
    if (_gameRunningWith(version)) {
      addNotice(
        icon: CuIcons.block,
        title: AppL10n.current.cloudGameRunningTitle,
        content: CloudNotes.gameRunningHint,
      );
      return;
    }

    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudRestoreConfirmTitle,
        message: snapshot.isManifest
            ? AppL10n.current.cloudRestoreManifestMsg('${snapshot.revision ?? '?'}', CloudNotes.gameRunningHint)
            : AppL10n.current.cloudRestoreFullMsg('${snapshot.revision ?? '?'}', CloudNotes.gameRunningHint),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.cloudOverwriteBtn,
            style: CuDialogActionStyle.danger,
            onTap: () => _runRestore(version: version, snapshot: snapshot),
          ),
        ],
      ),
    );
  }

  Future<void> _runRestore({
    required Mindustry version,
    required CloudSaveSnapshot snapshot,
    String? slotIdOverride,
  }) async {
    final targetSlotId = slotIdOverride ?? snapshot.slotId ?? _slot?.id;
    if (targetSlotId == null) return;
    _setState(() => _busy = AppL10n.current.cloudBusyPrepareRestore);
    _restoreMissingMods = [];
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
      }

      CloudImportReport? restored;
      final task = CloudSyncTask(
        direction: CloudSyncDirection.download,
        versionTag: version.tag,
        idOverride: 'cloud_sync_manual_download_${version.tag}',
        onRun: (task) async {
          final restoreItem = CloudTaskItem(title: AppL10n.current.cloudTaskRestoreTitle);
          task.setQueue([restoreItem]);
          task.setPhase(AppL10n.current.cloudPhaseDownloadSnapshot);
          final result = await CloudSaveService.restore(
            accessToken: token,
            version: version,
            slotId: targetSlotId,
            snapshotId: snapshot.id,
            onStatus: task.setPhase,
            onProgress: (state) =>
                task.updateQueueItem(restoreItem, progress: state.progress),
            cancelToken: task.cancelToken,
          );
          restored = result.report;
          task.updateQueueItem(restoreItem, done: true);
          final report = restored!;
          final extra = await _handleRestoreGapInsideTask(
            report: report,
            version: version,
            task: task,
          );
          await applyModEnabledStates(
            dataPath: version.dataPath,
            manifest: report.manifest,
          );
          final summary = _restoreSummary(report);
          return extra.isEmpty ? summary : '$summary；$extra';
        },
      );
      addTask(task);
      if (mounted) _setState(() => _busy = AppL10n.current.cloudBusyRestoring);
      await task.done;

      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: CuIcons.close, title: AppL10n.current.cloudRestoreCancelled);
        return;
      }
      if (task.error != null) {
        addNotice(
          icon: CuIcons.error,
          title: AppL10n.current.cloudRestoreFailedTitle,
          content: describeMdtbbsError(task.error!),
        );
        return;
      }
      addNotice(
        icon: CuIcons.cloudDownload,
        title: AppL10n.current.cloudRestoredTitle,
        content: task.result ?? '',
      );
      await _reload();
      if (!mounted) return;
      final restoredReport = restored;
      final needsBridgeForCopper =
          version.isApk &&
          ((restoredReport?.manifest.game.requiresCopperLoader ?? false) ||
              (restoredReport?.manifest.mods.any((mod) => mod.isCopper) ??
                  false) ||
              (_slot != null &&
                  CloudSaveService.usesCopperLoaderOfSlot(_slot!)));
      if (needsBridgeForCopper) {
        addNotice(
          icon: CuIcons.mod,
          title: AppL10n.current.cloudApkCopperMismatchTitle,
          content: AppL10n.current.cloudApkCopperMismatchText,
        );
      }
      if (_restoreMissingMods.isNotEmpty) {
        await showMissingModsDialog(context, _restoreMissingMods);
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudRestoreFailedTitle,
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) _setState(() => _busy = null);
    }
  }

  /// 一键补全：按云端当前版清单计算本机缺口并下载缺失模组
  Future<void> _fillLocalGap() async {
    final version = _version;
    final slot = _slot;
    final head = slot?.currentSnapshot;
    if (slot == null || head == null) return;

    _setState(() => _busy = AppL10n.current.cloudBusyReadManifest);
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
      }
      final manifest = await CloudSaveService.manifestOfSnapshot(
        accessToken: token,
        slotId: slot.id,
        snapshotId: head.id,
      );
      if (!mounted) return;
      if (manifest == null) {
        addNotice(
          icon: CuIcons.info,
          title: head.isManifest ? AppL10n.current.cloudManifestUnavailableTitle : AppL10n.current.cloudFullArchiveNoticeTitle,
          content: head.isManifest
              ? AppL10n.current.cloudManifestUnavailableMsg
              : AppL10n.current.cloudFullArchiveNoticeMsg,
        );
        return;
      }

      final gap = computeRestoreGap(
        dataPath: version.dataPath,
        manifest: manifest,
        installedGameTags: installedGameIdentifiers(),
        installedModInternalNames: await installedModInternalNamesAt(
          version.dataPath,
        ),
      );
      if (gap.isEmpty) {
        addNotice(icon: CuIcons.check, title: AppL10n.current.cloudNothingMissingToast);
        return;
      }

      final task = CloudGapFillTask(
        version: version,
        gap: gap,
        idSuffix: 'version_page_${version.tag}',
      );
      addTask(task);
      if (mounted) _setState(() => _busy = AppL10n.current.cloudBusyFillMods);
      await task.done;
      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: CuIcons.close, title: AppL10n.current.cloudFillCancelled);
        return;
      }
      if (task.error != null) {
        addNotice(
          icon: CuIcons.error,
          title: AppL10n.current.cloudFillFailedTitle,
          content: describeMdtbbsError(task.error!),
        );
        return;
      }
      addNotice(
        icon: CuIcons.mod,
        title: AppL10n.current.cloudFillDoneTitle,
        content: task.result ?? '',
      );
      if (task.missingMods.isNotEmpty) {
        await showMissingModsDialog(context, task.missingMods);
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudFillFailedTitle,
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) _setState(() => _busy = null);
    }
  }

  /// 判断模组是否在官方列表里
  bool _isOfficialMod(CloudModEntry mod, Set<String> keys) {
    final internal = (mod.internalName ?? '').trim().toLowerCase();
    final source = (mod.source ?? '').trim().toLowerCase();
    return (internal.isNotEmpty && keys.contains(internal)) ||
        (source.isNotEmpty && keys.contains(source));
  }

  /// 恢复完在同一张任务卡内静默补模组，仅询问是否安装缺失游戏版本
  Future<String> _handleRestoreGapInsideTask({
    required CloudImportReport report,
    required Mindustry version,
    required CloudSyncTask task,
  }) async {
    final gap = computeRestoreGap(
      dataPath: version.dataPath,
      manifest: report.manifest,
      installedGameTags: installedGameIdentifiers(),
      installedModInternalNames: await installedModInternalNamesAt(
        version.dataPath,
      ),
    );
    if (gap.isEmpty) return '';

    final notes = <String>[];
    await _fillModsSilently(gap: gap, version: version, task: task);

    final missingGame = gap.missingGame;
    if (missingGame != null && mounted) {
      final placeholder = CloudTaskItem(
        title: AppL10n.current.cloudTaskGameBaseTitle(missingGame.release),
        weight: 5,
      );
      task.addQueueItem(placeholder);
      task.setPhase(AppL10n.current.cloudPhaseWaitGameChoice);
      final choice = await showRestoreGapPrompt(
        gap: gap,
        version: version,
        versionTag: version.tag,
        offerModFill: false,
        offerGameInstall: true,
      );
      if (choice == CloudRestoreGapChoice.installGame) {
        task.setPhase(AppL10n.current.cloudPhaseFindGame);
        final prep = await prepareGameVersion(game: missingGame);
        final installTask = prep.task;
        if (installTask == null) {
          task.removeQueueItem(placeholder);
          notes.add(prep.failure ?? AppL10n.current.cloudInstallGameFailed);
        } else {
          task.setPhase(AppL10n.current.cloudPhaseDownloadGame(missingGame.release));
          task.bindQueueSubTask(placeholder, installTask);
          await installTask.startAsync();
          if (installTask.status != TaskStatus.completed) {
            notes.add(
              '${AppL10n.current.cloudGameNotInstalledPrefix}${installTask.statusLabel ?? installTask.status.name}',
            );
          } else {
            task.updateQueueItem(placeholder, done: true);
            notes.add(AppL10n.current.cloudGameInstalledNote(missingGame.release));
          }
        }
      } else {
        task.removeQueueItem(placeholder);
      }
    }
    return notes.join('；');
  }

  /// 静默补全存档缺失模组，补不回来的记入缺失表
  Future<void> _fillModsSilently({
    required CloudRestoreGap gap,
    required Mindustry version,
    required CloudSyncTask task,
  }) async {
    if (gap.missingMods.isEmpty) return;

    final placeholder = CloudTaskItem(
      title: AppL10n.current.cloudTaskFillModsTitle,
      weight: gap.downloadableMods.isEmpty
          ? 1
          : gap.downloadableMods.length.toDouble(),
    );
    task.addQueueItem(placeholder);
    task.setPhase(AppL10n.current.cloudPhaseFillMods);
    var placeholderRemoved = false;
    final missing = await fillGapMods(
      gap: gap,
      version: version,
      onStatus: task.setPhase,
      isCancelled: () => task.cancelToken.isCancelled,
      enqueue: (outcome) async {
        if (!placeholderRemoved) {
          placeholderRemoved = true;
          task.removeQueueItem(placeholder);
        }
        final item = CloudTaskItem(title: outcome.displayName);
        task.addQueueItem(item);
        final subtask = buildFillTask(outcome.plan!, version);
        task.bindQueueSubTask(item, subtask);
        await subtask.startAsync();
        return subtask.status == TaskStatus.completed;
      },
    );
    if (!placeholderRemoved) task.removeQueueItem(placeholder);
    _restoreMissingMods.addAll(missing);
  }

  String _restoreSummary(CloudImportReport report) {
    final parts = <String>[AppL10n.current.cloudRestoreWrittenCount(report.written.length)];
    if (report.unchanged.isNotEmpty) {
      parts.add(AppL10n.current.cloudRestoreUnchangedCount(report.unchanged.length));
    }
    if (report.rejected.isNotEmpty) {
      parts.add(AppL10n.current.cloudRestoreRejectedCount(report.rejected.length));
    }
    return parts.join('，');
  }

  /// 用指定本机自备份回档（覆盖前先确认并再留一份自备份）
  void _restoreBackupFile(CloudBackupFile backup) {
    final version = _version;
    if (_gameRunningWith(version)) {
      addNotice(
        icon: CuIcons.block,
        title: AppL10n.current.cloudGameRunningTitle,
        content: CloudNotes.gameRunningHint,
      );
      return;
    }

    final when = backup.createdAt != null
        ? timeSince(backup.createdAt!.toLocal())
        : backup.name;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudRollbackConfirmTitle,
        message:
            AppL10n.current.cloudRollbackConfirmMsg(when, CloudNotes.gameRunningHint),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.cloudRollbackBtn,
            style: CuDialogActionStyle.danger,
            onTap: () => _runRestoreBackup(version: version, backup: backup),
          ),
        ],
      ),
    );
  }

  Future<void> _runRestoreBackup({
    required Mindustry version,
    required CloudBackupFile backup,
  }) async {
    _setState(() => _busy = AppL10n.current.cloudBusyRollback);
    try {
      final result = await CloudSaveService.restoreBackup(
        version: version,
        backupPath: backup.path,
      );
      if (!mounted) return;
      addNotice(
        icon: CuIcons.history,
        title: AppL10n.current.cloudRollbackDoneTitle,
        content:
            AppL10n.current.cloudRollbackDoneDetail(_restoreSummary(result.report), result.backupPath.split(RegExp(r'[\\/]')).last),
      );
      await _reload();
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudRollbackFailedTitle,
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) _setState(() => _busy = null);
    }
  }

  Future<void> _deleteSnapshot(CloudSaveSnapshot snapshot) async {
    final targetSlotId = snapshot.slotId ?? _slot?.id;
    if (targetSlotId == null) return;
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) return;
      await MdtbbsCloudSaveApi.deleteSnapshot(
        accessToken: token,
        slotId: targetSlotId,
        snapshotId: snapshot.id,
      );
      if (!mounted) return;
      addNotice(icon: CuIcons.trash, title: AppL10n.current.cloudSnapshotDeletedToast);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudDeleteFailedTitle,
        content: describeMdtbbsError(error),
      );
    }
  }

  /// 窄屏菜单里删除单条快照的确认框
  void _confirmDeleteSnapshotNarrow(CloudSaveSnapshot snapshot) {
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudDeleteSnapshotTitle,
        message: AppL10n.current.cloudDeleteSnapshotMsg('${snapshot.revision ?? '?'}'),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.commonDelete,
            style: CuDialogActionStyle.danger,
            onTap: () => unawaited(_deleteSnapshot(snapshot)),
          ),
        ],
      ),
    );
  }

  /// 固定或取消固定快照：固定的快照不会被配额清理删除
  Future<void> _togglePin(CloudSaveSnapshot snapshot) async {
    final slot = _slot;
    if (slot == null) return;
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      addNotice(
        icon: CuIcons.info,
        title: AppL10n.current.cloudLoginBbsFirstTitle,
        content: AppL10n.current.cloudPinNeedsLoginMsg,
      );
      return;
    }
    try {
      await CloudSaveService.setSnapshotPinned(
        accessToken: token,
        slotId: slot.id,
        snapshotId: snapshot.id,
        pinned: !snapshot.pinned,
      );
      await _reload();
    } on Object catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudPinFailedTitle,
        content: describeMdtbbsError(error),
      );
    }
  }

  void _deleteSlot() {
    final slot = _slot;
    if (slot == null) return;

    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudDeleteEntireSlotTitle,
        message: AppL10n.current.cloudDeleteEntireSlotMsg(slot.name),
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(
            label: AppL10n.current.commonDelete,
            style: CuDialogActionStyle.danger,
            onTap: () async {
              try {
                final token = await _accounts.ensureAccessToken();
                if (token == null) return;
                await CloudSaveService.deleteSlot(
                  accessToken: token,
                  slotId: slot.id,
                );
                if (!mounted) return;
                addNotice(icon: CuIcons.trash, title: AppL10n.current.cloudDeletedToast);
                await _reload();
              } catch (error) {
                if (!mounted) return;
                addNotice(
                  icon: CuIcons.error,
                  title: AppL10n.current.cloudDeleteFailedTitle,
                  content: describeMdtbbsError(error),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _unbind() async {
    try {
      await CloudSaveService.unbind(_version);
      addNotice(icon: CuIcons.linkOff, title: AppL10n.current.cloudUnboundCloudToast);
      unawaited(_reload());
    } catch (error) {
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudUnlinkFailedTitle,
        content: describeMdtbbsError(error),
      );
    }
  }

  String _shortSlotLabel(CloudSaveSlot slot) {
    if (CloudSaveService.isDefaultSlotName(slot.name)) return AppL10n.current.cloudDefaultSave;
    final tag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    return tag.length <= 28 ? tag : '${tag.substring(0, 27)}…';
  }

  /// 一站式「关联已有云端存档 / 更换关联」三步向导弹窗
  Future<void> _showBindWizardDialog() async {
    final version = _version;
    if (CloudSaveService.profileIdOf(version) == 'default') return;
    if (!_isLoggedIn) {
      addNotice(
        icon: CuIcons.info,
        title: AppL10n.current.cloudLoginBbsFirstTitle,
        content: AppL10n.current.cloudBindNeedsLoginMsg,
      );
      return;
    }

    final controller = _BindWizardController(
      initialSlots: _seed?.cloudSlots ?? _cloudSlots,
      version: version,
      loadSlots: () async {
        final token = await _accounts.ensureAccessToken();
        if (token == null) {
          throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
        }
        final slots = await CloudSaveService.allSlots(accessToken: token);
        if (mounted) _cloudSlots = slots;
        return slots;
      },
    );

    final result = await CuDialog.showPanel<_BindWizardResult>(
      context,
      title: AppL10n.current.cloudBindDialogTitle(version.tag),
      icon: CuIcons.link,
      message: AppL10n.current.cloudBindDialogMsg,
      maxWidth: 620,
      builder: (dialogContext) => _BindWizardBody(
        controller: controller,
        version: version,
      ),
      footerBuilder: (dialogContext) => _BindWizardFooter(
        controller: controller,
        onPick: (direction) {
          final slot = controller.selectedSlot;
          if (slot == null) return;
          Navigator.of(dialogContext).pop(
            _BindWizardResult(
              slot: slot,
              adoptCloudTag: controller.tagChoice == 0,
              direction: direction,
            ),
          );
        },
      ),
    );
    controller.dispose();

    if (result == null || !mounted) return;
    await _applyBindWizardResult(version: version, result: result);
  }

  Future<void> _applyBindWizardResult({
    required Mindustry version,
    required _BindWizardResult result,
  }) async {
    final slot = result.slot;
    final cloudTag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    final tagDiffers =
        cloudTag.isNotEmpty && cloudTag.trim() != version.tag.trim();

    _setState(() => _busy = AppL10n.current.cloudBusyBinding);
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw MdtbbsException(message: AppL10n.current.cloudAuthExpiredOrNetErr);
      }

      if (tagDiffers) {
        if (result.adoptCloudTag) {
          await CloudSaveService.adoptCloudTag(version, cloudTag);
        } else {
          await CloudSaveService.renameCloudSlotToLocalTag(
            accessToken: token,
            slotId: slot.id,
            version: version,
          );
        }
      }

      await CloudSaveService.bindSlot(version, slot.id, slotName: slot.name);
      if (!mounted) return;

      switch (result.direction) {
        case _BindSyncDirection.download:
          final head = slot.currentSnapshot;
          if (head != null) {
            await _runRestore(
              version: version,
              snapshot: head,
              slotIdOverride: slot.id,
            );
          } else {
            addNotice(
              icon: CuIcons.link,
              title: AppL10n.current.cloudBoundDoneTitle,
              content: AppL10n.current.cloudBoundEmptySlotMsg,
            );
            await _reload();
          }
        case _BindSyncDirection.upload:
          await _runUpload(version: version);
        case _BindSyncDirection.later:
          addNotice(
            icon: CuIcons.link,
            title: AppL10n.current.cloudBoundNamedTitle(_shortSlotLabel(slot)),
            content: AppL10n.current.cloudBoundLaterHint,
          );
          await _reload();
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: CuIcons.error,
        title: AppL10n.current.cloudBindFailedTitle,
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) _setState(() => _busy = null);
    }
  }

  /// 当前数据目录的归属、绑定、休眠隔离与自备份快照
  _LocalCloudContext _resolveLocalContext() {
    final version = _version;
    final seed = _seed;
    final isDefaultProfile = CloudSaveService.profileIdOf(version) == 'default';
    if (seed != null) {
      final backups = seed.backups ?? const <CloudBackupFile>[];
      return _LocalCloudContext(
        isDefaultProfile: isDefaultProfile,
        lockedOwner: seed.lockedOwner,
        locked: seed.lockedOwner != null,
        staleBound: seed.staleBound,
        boundWithoutBaseline: seed.boundWithoutBaseline,
        sharedOthers: seed.sharedDefaultCount,
        dormantIsolatedSlot: seed.dormantIsolatedSlot,
        backups: backups,
        backupCount: backups.isNotEmpty ? backups.length : seed.backupCount,
      );
    }
    final boundState = CloudSaveService.localState(version);
    final shared =
        CloudSaveService.versionsSharingDataPath(
          version,
          config.versionOptions.versionFolds.expand((fold) => fold.versions),
        ) -
        1;
    final backups = CloudSaveService.backups(version);
    return _LocalCloudContext(
      isDefaultProfile: isDefaultProfile,
      lockedOwner: CloudSaveService.ownerOf(version),
      locked: CloudSaveService.isLocked(version),
      staleBound: !_loading && _error == null && _slot == null && boundState != null,
      boundWithoutBaseline: boundState != null && !boundState.hasBaseline,
      sharedOthers: shared > 0 ? shared : 0,
      dormantIsolatedSlot: isDefaultProfile
          ? CloudSaveService.isolatedStateOf(version)
          : null,
      backups: backups,
      backupCount: backups.length,
    );
  }

  _WorkbenchStatus _resolveWorkbenchStatus(_LocalCloudContext local) {
    if (local.locked) return _WorkbenchStatus.locked;
    if (local.staleBound) return _WorkbenchStatus.stale;
    final outcome = _syncOutcome;
    if (outcome != null) {
      return switch (outcome.status) {
        CloudSyncStatus.upToDate => _WorkbenchStatus.upToDate,
        CloudSyncStatus.pendingUpload => _WorkbenchStatus.pendingUpload,
        CloudSyncStatus.pendingDownload => _WorkbenchStatus.pendingDownload,
        CloudSyncStatus.conflicted => _WorkbenchStatus.conflicted,
        CloudSyncStatus.boundUnsynced => _WorkbenchStatus.boundUnsynced,
        CloudSyncStatus.noSlot => _WorkbenchStatus.noSlot,
      };
    }
    if (local.boundWithoutBaseline) return _WorkbenchStatus.boundUnsynced;
    if (_slot == null) return _WorkbenchStatus.noSlot;
    return _WorkbenchStatus.upToDate;
  }

}
