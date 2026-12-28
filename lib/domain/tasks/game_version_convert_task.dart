import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mindustry/settings/adapter.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/mod_directory_cache.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/update/version_convert_plan.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

/// 暂存的模组替换文件（在落盘前完全存于临时目录，不触碰实例目录）
class _StagedModReplacement {
  const _StagedModReplacement({
    required this.item,
    required this.stagedFilePath,
    required this.modMeta,
  });

  final ModConvertItem item;
  final String stagedFilePath;
  final Mod modMeta;
}

/// 实例游戏版本原地更新 / 转换任务
///
/// 严格执行两阶段协议：
/// 1. **只读准备与暂存阶段**：锁定实例（禁止启动与编辑，图标覆盖更新中），
///    将目标游戏本体、目标 Loader 与所有需替换的模组全部下载并校验到库/临时目录；
///    **此阶段不修改实例目录与实例配置中的任何字节**，取消或失败时实例完全不受影响。
/// 2. **最终落盘切换阶段**：所有外部文件就绪后再一次性执行可选备份、v126 目录迁移、
///    模组替换/禁用、更新实例配置与清理无引用 Loader，最后释放实例锁。
class GameVersionConvertTask extends Task {
  GameVersionConvertTask({
    required this.version,
    required this.plan,
    required this.options,
    this.onCompleted,
    @visibleForTesting this.prepareBodyOverride,
    @visibleForTesting this.prepareLoaderOverride,
    @visibleForTesting this.stageModOverride,
    @visibleForTesting this.saveConfigOverride,
    @visibleForTesting this.cleanupLoaderOverride,
    @visibleForTesting this.backupRootOverride,
  });

  final Mindustry version;
  final VersionConvertPlan plan;
  final VersionConvertOptions options;

  /// 全部更换完成并保存后触发的回调
  final void Function()? onCompleted;

  @visibleForTesting
  final Future<String> Function(CancelToken cancelToken)? prepareBodyOverride;

  @visibleForTesting
  final Future<String?> Function(CancelToken cancelToken)?
  prepareLoaderOverride;

  @visibleForTesting
  final Future<String> Function(
    ModConvertItem item,
    String stagingDir,
    CancelToken cancelToken,
  )?
  stageModOverride;

  @visibleForTesting
  final Future<void> Function()? saveConfigOverride;

  @visibleForTesting
  final Future<void> Function(String? prevLoaderPath, bool wasImplicit)?
  cleanupLoaderOverride;

  @visibleForTesting
  final String? backupRootOverride;

  final CancelToken cancelToken = CancelToken();

  String? _phaseText;
  String? _lastError;

  String? get lastError => _lastError;

  @override
  TaskIcon get displayIcon => TaskIcon.arrowUp;

  @override
  String get displayTitle =>
      plan.direction == VersionConvertDirection.upgrade
          ? '更新游戏版本 ${version.tag} → ${plan.target.tag}'
          : '转换游戏版本 ${version.tag} → ${plan.target.tag}';

  @override
  String? get displaySubtitle => _phaseText ?? super.displaySubtitle;

  @override
  bool get keepsAliveInBackground => true;

  @override
  void cancel() {
    super.cancel();
    cancelToken.cancel('cancel');
  }

  void _setPhase(String text, {double? nextProgress}) {
    _phaseText = text;
    if (nextProgress != null) progress = nextProgress;
    updateDisplay();
  }

  @override
  Future<void> runTask() async {
    final locked = VersionConversionLock.instance.lock(version.id, id);
    if (!locked) {
      _lastError = '该实例正在执行其他更新或转换任务';
      status = TaskStatus.failed;
      updateDisplay();
      return;
    }

    Directory? stagingDir;
    try {
      final oldRelease = version.displayRelease;
      addFlowLog(
        '已锁定实例 [${version.tag}]（$oldRelease → ${plan.target.tag}），开始只读准备阶段',
      );
      TaskLogManager.addLog(
        LogEntry(
          LogType.info,
          '开始转换实例 [${version.tag}]：$oldRelease → ${plan.target.tag}',
        ),
      );

      // ───────────────────────────────────────────────────────────────
      // Phase 1: 只读准备阶段（绝不修改 version 字段或 version.dataPath）
      // ───────────────────────────────────────────────────────────────
      _throwIfCancelled();

      // 1.1 准备目标游戏本体（复用本地本体库或下载到本体库）
      _setPhase('正在准备目标游戏本体 ${plan.target.tag}…', nextProgress: 0.05);
      addFlowLog('开始准备目标游戏本体：${plan.target.tag}');
      final targetBodyPath = prepareBodyOverride != null
          ? await prepareBodyOverride!(cancelToken)
          : await _prepareTargetBody();
      addFlowLog(
        '目标游戏本体已就绪',
        level: TaskFlowLogLevel.success,
        detail: targetBodyPath,
      );
      _throwIfCancelled();

      int? parsedVersionNumber;
      try {
        final reader = await FileReader.fromPath(targetBodyPath);
        final rawNum = reader.mindustry?.version;
        if (rawNum != null) parsedVersionNumber = int.tryParse(rawNum);
      } catch (_) {}

      // 1.2 准备目标 Copper Loader（如需要）
      final willDropLoader =
          version.isViaLoader &&
          (options.dropLoaderToVanilla ||
              plan.loaderPlan.status == LoaderConvertStatus.unsupportedTarget);
      String? targetLoaderPath;
      if (version.isViaLoader && !willDropLoader) {
        _setPhase('正在准备 Copper Loader…', nextProgress: 0.45);
        addFlowLog(
          '开始准备 Copper Loader',
          detail: '策略：${plan.loaderPlan.status.name}',
        );
        targetLoaderPath = prepareLoaderOverride != null
            ? await prepareLoaderOverride!(cancelToken)
            : await _prepareTargetLoader();
        addFlowLog(
          'Copper Loader 已就绪',
          level: TaskFlowLogLevel.success,
          detail: targetLoaderPath ?? '沿用现有配置',
        );
      } else if (willDropLoader) {
        addFlowLog('将移除 Copper Loader 并转为原版启动', level: TaskFlowLogLevel.warning);
      }
      _throwIfCancelled();

      // 1.3 下载并暂存所有需自动替换的模组（全部落在临时目录，绝不碰实例 mods/）
      final replaceable = options.autoReplaceMods
          ? plan.replaceableMods
          : const <ModConvertItem>[];
      final stagedMods = <_StagedModReplacement>[];
      if (replaceable.isNotEmpty) {
        stagingDir = await Directory.systemTemp.createTemp(
          'copper_version_convert_',
        );
        for (var i = 0; i < replaceable.length; i++) {
          _throwIfCancelled();
          final item = replaceable[i];
          final stepProgress = 0.50 + 0.35 * ((i + 1) / replaceable.length);
          _setPhase(
            '正在下载适配模组 (${i + 1}/${replaceable.length})：${item.displayName}',
            nextProgress: stepProgress,
          );

          addFlowLog(
            '下载适配模组 (${i + 1}/${replaceable.length})：${item.displayName}',
            detail: '${item.installed.version} → ${item.replacementVersion?.modVersion ?? item.replacementVersion?.tag ?? '新版'}',
          );
          final stagedPath = stageModOverride != null
              ? await stageModOverride!(item, stagingDir.path, cancelToken)
              : await _downloadModToStaging(item, stagingDir.path);
          _throwIfCancelled();

          final reader = await FileReader.fromPath(stagedPath);
          final modMeta = reader.mod;
          if (modMeta == null) {
            throw Exception('下载的模组包 ${item.displayName} 无法解析元数据');
          }
          stagedMods.add(
            _StagedModReplacement(
              item: item,
              stagedFilePath: stagedPath,
              modMeta: modMeta,
            ),
          );
        }
      }
      _throwIfCancelled();

      // ───────────────────────────────────────────────────────────────
      // Phase 2: 全部文件就绪，执行最终落盘切换
      // ───────────────────────────────────────────────────────────────
      setTransferProgress(null);
      _setPhase('所有文件就绪，正在应用更改…', nextProgress: 0.88);
      addFlowLog('只读准备完成，开始落盘替换实例内容');

      // 2.1 可选数据备份（存档 + 设置）
      if (options.backupDataBeforeApply) {
        _setPhase('正在备份存档与游戏设置…', nextProgress: 0.90);
        await _backupInstanceData();
      }

      // 2.2 跨越 v126 隔离目录边界时迁移数据目录
      final oldDataPath = version.dataPath;
      final wasIsolated = version.isolation;
      final willBeIsolation =
          wasIsolated ||
          plan.target.isBe ||
          (version.isViaLoader && !willDropLoader);
      // 非隔离版转为强制隔离时，不改写共享默认目录里的模组，免得误伤其它共享实例
      final switchingFromSharedToIsolated = !wasIsolated && willBeIsolation;

      // 2.3 替换暂存模组 & 禁用不兼容模组
      if (!switchingFromSharedToIsolated &&
          (stagedMods.isNotEmpty ||
              (options.disableIncompatibleMods &&
                  plan.incompatibleMods.isNotEmpty))) {
        _setPhase('正在更新模组文件…', nextProgress: 0.93);
        await _applyModChanges(stagedMods: stagedMods);
      }

      // 2.4 如从 APK 转为 JAR，清理旧 wrapper 缓存
      if (version.isApk) {
        try {
          await WrapperLauncher.deleteCacheFor(version);
        } catch (_) {}
      }

      // 2.5 更新 Mindustry 实例记录
      final prevLoaderPath = version.resolvedLauncherPath;
      final wasImplicitLoader = version.isViaLoader && prevLoaderPath == null;
      final prevWasViaLoader = version.isViaLoader;

      version.release = plan.target.tag;
      version.isBe = plan.target.isBe;
      version.jarPath = AppPaths.toStoredPath(targetBodyPath);
      version.bodyIsUserFile = false;
      version.versionNumber = parsedVersionNumber ?? version.versionNumber;
      if (willBeIsolation) {
        version.isolation = true;
      }

      if (prevWasViaLoader) {
        if (willDropLoader) {
          version.launcher = LauncherType.mindustry;
          version.launcherPath = null;
        } else if (targetLoaderPath != null) {
          version.launcherPath = AppPaths.toStoredPath(targetLoaderPath);
        }
      }

      // 2.6 如果 dataPath 因跨越 v126 边界而变化，迁移数据目录内容
      final newDataPath = version.dataPath;
      if (plan.crossesV126Boundary &&
          p.normalize(oldDataPath).toLowerCase() !=
              p.normalize(newDataPath).toLowerCase()) {
        await _migrateDataDirLayout(oldDataPath, newDataPath);
      }

      // 2.7 保存配置
      _setPhase('正在保存配置…', nextProgress: 0.97);
      if (saveConfigOverride != null) {
        await saveConfigOverride!();
      } else {
        await config.save();
        try {
          await CloudSaveService.updateLocalBodyFormat(version);
        } catch (_) {}
      }

      // 2.8 若 Loader 发生切换或撤掉，触发无引用清理
      if (prevWasViaLoader &&
          (willDropLoader ||
              (targetLoaderPath != null &&
                  prevLoaderPath != null &&
                  p.normalize(targetLoaderPath).toLowerCase() !=
                      p.normalize(prevLoaderPath).toLowerCase()))) {
        if (cleanupLoaderOverride != null) {
          await cleanupLoaderOverride!(prevLoaderPath, wasImplicitLoader);
        } else {
          final allVersions = config.versionOptions.versionFolds
              .expand((fold) => fold.versions)
              .toList();
          await LoaderLibrary.cleanupIfDroppedToZero(
            previousLauncherPath: prevLoaderPath,
            wasImplicitFallback: wasImplicitLoader,
            versions: allVersions,
          );
        }
      }

      ModDirectoryCache.clear();
      if (saveConfigOverride == null) {
        unawaited(
          SettingAdapter.warmupForLocalVersions([if (version.releaseInt > 0) version.releaseInt]).catchError((_) {}),
        );
      }

      progress = 1.0;
      _phaseText = null;
      status = TaskStatus.completed;
      addLog(
        .info,
        '实例 [${version.tag}] 已从 $oldRelease 转换为 ${plan.target.tag}',
        tag: 'VersionConvert',
      );
      feedbackNotice(
        title: plan.direction == VersionConvertDirection.upgrade
            ? '游戏版本更新完成'
            : '游戏版本转换完成',
        content: '${version.tag}：$oldRelease → ${plan.target.tag}',
        tone: FeedbackTone.success,
        icon: FeedbackIcon.check,
      );
      onCompleted?.call();
    } catch (e) {
      if (cancelToken.isCancelled || status == TaskStatus.cancel) {
        status = TaskStatus.cancel;
        _phaseText = '已取消，原实例未做任何修改';
        addLog(
          .info,
          '实例 [${version.tag}] 版本转换已取消，未改动实例内容',
          tag: 'VersionConvert',
        );
      } else {
        _lastError = CopperIO.describeError(e, cancelToken: cancelToken);
        status = TaskStatus.failed;
        _phaseText = '失败：$_lastError';
        addFlowLog(
          '版本转换失败',
          level: TaskFlowLogLevel.error,
          detail: _lastError,
        );
        addLog(
          .error,
          '实例 [${version.tag}] 版本转换失败：$_lastError',
          tag: 'VersionConvert',
        );
        feedbackNotice(
          title: '版本更新或转换失败',
          content: '${version.tag}：$_lastError',
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
        );
      }
    } finally {
      setTransferProgress(null);
      if (stagingDir != null) {
        try {
          if (await stagingDir.exists()) {
            await stagingDir.delete(recursive: true);
          }
        } catch (_) {}
      }
      VersionConversionLock.instance.unlock(version.id, taskId: id);
      updateDisplay();
    }
  }

  void _throwIfCancelled() {
    if (cancelToken.isCancelled || status == TaskStatus.cancel) {
      throw _ConvertCancelledException();
    }
  }

  Future<String> _prepareTargetBody() async {
    final cached = plan.cachedBodyPath;
    if (cached != null && await File(cached).exists()) {
      addFlowLog('复用本地本体库缓存：${p.basename(cached)}');
      return cached;
    }

    final asset = plan.target.desktopJarAsset;
    if (asset == null) {
      throw Exception('目标版本 ${plan.target.tag} 缺少可下载的桌面本体');
    }

    final candidateUrls = asset.urlsFor(
      config.setting.downloadOptions.bodySource,
    );
    if (candidateUrls.isEmpty) {
      throw Exception('目标版本 ${plan.target.tag} 没有可用的下载来源');
    }

    Object? lastError;
    for (var i = 0; i < candidateUrls.length; i++) {
      final url = candidateUrls[i];
      var promoted = false;
      File? file;
      try {
        final targetPath = await MindustryBody.downloadPath(
          identity: plan.target.tag,
          sourceUrl: url,
        );
        file = File(targetPath);
        await file.parent.create(recursive: true);

        int totalSize = 0;
        await cio.download(
          url: url,
          savePath: file.path,
          cancelToken: cancelToken,
          deleteOnError: false,
          onLog: logDownloadEvent,
          onStatus: (s) {
            totalSize = s.total;
            final ratio = s.total > 0 ? (s.downloaded / s.total).clamp(0.0, 1.0) : 0.0;
            progress = 0.05 + ratio * 0.38;
            setTransferProgress(
              TaskTransferProgress(
                doneBytes: s.downloaded,
                totalBytes: s.total,
                bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
                phase: s.status == HttpDownloadStatus.merging
                    ? '正在合并游戏本体…'
                    : '正在下载游戏本体 ${plan.target.tag}',
              ),
            );
            updateDisplay();
          },
        );
        promoted = true;
        if (totalSize > 0 && await file.length() != totalSize) {
          throw Exception('游戏本体下载不完整');
        }
        final expectedSha256 = asset.sha256;
        if (expectedSha256 != null && expectedSha256.isNotEmpty) {
          final actual = await MindustryBody.hashFileSha256(file);
          if (actual.toLowerCase() != expectedSha256.toLowerCase()) {
            throw Exception('游戏本体 sha256 校验不通过');
          }
        }
        setTransferProgress(null);
        return file.path;
      } catch (e) {
        if (promoted && file != null) {
          try {
            if (await file.exists()) await file.delete();
          } catch (_) {}
        }
        if (cancelToken.isCancelled) rethrow;
        lastError = e;
      }
    }
    throw lastError ?? Exception('目标游戏本体下载失败');
  }

  Future<String?> _prepareTargetLoader() async {
    switch (plan.loaderPlan.status) {
      case LoaderConvertStatus.keepCurrent:
      case LoaderConvertStatus.switchLocal:
        return plan.loaderPlan.targetLocalPath;
      case LoaderConvertStatus.downloadRemote:
        final tag = plan.loaderPlan.targetVersion!;
        final url = plan.loaderPlan.targetDownloadUrl!;
        return LoaderLibrary.downloadDesktop(
          tag: tag,
          url: url,
          cancelToken: cancelToken,
          onLog: logDownloadEvent,
          onStatus: (s) {
            setTransferProgress(
              TaskTransferProgress(
                doneBytes: s.downloaded,
                totalBytes: s.total,
                bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
                phase: '正在下载 Copper Loader $tag',
              ),
            );
            updateDisplay();
          },
        );
      case LoaderConvertStatus.notUsed:
      case LoaderConvertStatus.unsupportedTarget:
      case LoaderConvertStatus.noCompatibleLoader:
        return null;
    }
  }

  Future<String> _downloadModToStaging(
    ModConvertItem item,
    String stagingDirPath,
  ) async {
    final targetVer = item.replacementVersion!;
    final url = targetVer.downloadUrl;
    if (url == null || url.isEmpty) {
      throw Exception('模组 ${item.displayName} 缺少下载地址');
    }
    final uriPath = Uri.tryParse(url)?.path ?? '';
    final rawName = uriPath.isEmpty ? '' : p.basename(uriPath);
    final fileName = WindowsFileNameValidator.sanitizeFileName(
      rawName.isNotEmpty
          ? rawName
          : '${item.installed.internalName}-${targetVer.tag}.zip',
    );
    final outPath = p.join(
      stagingDirPath,
      '${DateTime.now().microsecondsSinceEpoch}-$fileName',
    );

    await cio.download(
      url: url,
      savePath: outPath,
      cancelToken: cancelToken,
      deleteOnError: true,
      onLog: logDownloadEvent,
      onStatus: (s) {
        setTransferProgress(
          TaskTransferProgress(
            doneBytes: s.downloaded,
            totalBytes: s.total,
            bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
            phase: '正在下载模组 ${item.displayName}',
          ),
        );
        updateDisplay();
      },
    );
    return outPath;
  }

  Future<void> _backupInstanceData() async {
    final dataDir = Directory(version.dataPath);
    if (!await dataDir.exists()) return;
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final safeRel = version.release.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final backupParent = backupRootOverride ?? version.foldPath;
    final backupDir = Directory(
      p.join(backupParent, 'backup_${safeRel}_$stamp'),
    );
    await backupDir.create(recursive: true);

    final settingsFile = File(version.settingPath);
    if (await settingsFile.exists()) {
      await settingsFile.copy(p.join(backupDir.path, 'settings.bin'));
    }
    final savesDir = Directory(version.savesPath);
    if (await savesDir.exists()) {
      await _copyDirectory(savesDir, Directory(p.join(backupDir.path, 'saves')));
    }
    addFlowLog('已创建转换前备份：${p.basename(backupDir.path)}');
  }

  Future<void> _copyDirectory(Directory source, Directory dest) async {
    await dest.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is File) {
        await entity.copy(p.join(dest.path, name));
      } else if (entity is Directory) {
        await _copyDirectory(entity, Directory(p.join(dest.path, name)));
      }
    }
  }

  Future<void> _applyModChanges({
    required List<_StagedModReplacement> stagedMods,
  }) async {
    final modStates = await readInstalledModStates(version.settingPath);
    final known = await scanInstalledMods(version.modsPaths);
    final tempDir = p.join(Directory.systemTemp.path, 'copper_mod_apply');
    await Directory(tempDir).create(recursive: true);

    for (final staged in stagedMods) {
      final targetDir = p.dirname(staged.item.installed.path);
      await installModFile(
        sourcePath: staged.stagedFilePath,
        mod: staged.modMeta,
        targetDirPath: targetDir,
        modsDirs: version.modsPaths,
        tempDirPath: tempDir,
        known: known,
        modStates: modStates,
      );
    }

    if (options.disableIncompatibleMods) {
      for (final item in plan.incompatibleMods) {
        if (item.status == ModConvertStatus.copperDropped) continue;
        if (item.installed.disabled) continue;
        final file = File(item.installed.path);
        if (!await file.exists()) continue;
        final disabledPath = '${item.installed.path}.disable';
        if (!await File(disabledPath).exists()) {
          await file.rename(disabledPath);
        }
      }
    }
  }

  Future<void> _migrateDataDirLayout(String oldDirPath, String newDirPath) async {
    final oldDir = Directory(oldDirPath);
    if (!await oldDir.exists()) return;
    final newDir = Directory(newDirPath);
    await newDir.create(recursive: true);

    await for (final entity in oldDir.list(followLinks: false)) {
      final name = p.basename(entity.path);
      // 避免把自己搬进自己（例如 old = data, new = data/Mindustry）
      if (p.normalize(entity.path).toLowerCase() ==
          p.normalize(newDirPath).toLowerCase()) {
        continue;
      }
      final targetPath = p.join(newDirPath, name);
      if (entity is File) {
        if (!await File(targetPath).exists()) {
          await entity.rename(targetPath);
        }
      } else if (entity is Directory) {
        if (!await Directory(targetPath).exists()) {
          await entity.rename(targetPath);
        }
      }
    }
    addFlowLog('已迁移 v126 隔离数据目录结构');
  }
}

class _ConvertCancelledException implements Exception {}
