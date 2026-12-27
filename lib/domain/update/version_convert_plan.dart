import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/cloud/cloud_binding_store.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:copper_launcher/util/version_strings.dart' as version_strings;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

/// 转换方向：用于决定推荐度与风险提示级别
enum VersionConvertDirection {
  /// 同分支升级（推荐）
  upgrade,

  /// 同分支降级（高危：可能导致存档损坏）
  downgrade,

  /// 跨分支转换（正式版 ↔ BE 预览版）
  crossFamily,

  /// 与当前版本相同（阻断）
  same,
}

/// 单条检查项的严重级别
enum ConvertCheckSeverity {
  /// 硬性阻断，无法执行转换
  blocker,

  /// 高危风险（需用户显式勾选风险确认）
  danger,

  /// 一般警告（需注意影响）
  warning,

  /// 可自动处理（如自动下载本体/切换 Loader/替换模组/迁移目录）
  autoAction,

  /// 正常通过
  ok,

  /// 补充说明
  info,
}

/// 一条展示在独立界面的条件 / 限制体检项
class ConvertCheckItem {
  const ConvertCheckItem({
    required this.id,
    required this.severity,
    required this.title,
    required this.detail,
  });

  final String id;
  final ConvertCheckSeverity severity;
  final String title;
  final String detail;
}

/// Loader 适配判定状态
enum LoaderConvertStatus {
  /// 实例未启用 Copper Loader（原版启动）
  notUsed,

  /// 当前使用的 Loader 已适配目标游戏版本
  keepCurrent,

  /// 本地已有适配目标版本的 Loader，可自动切换
  switchLocal,

  /// 远端存在适配目标版本的 Loader，可自动下载并切换
  downloadRemote,

  /// 目标游戏版本不支持 Copper Loader（如低于 v146 的正式版）
  unsupportedTarget,

  /// 未找到适配目标版本的 Loader（或适配表缺失）
  noCompatibleLoader,
}

/// Loader 迁移计划
class LoaderConvertPlan {
  const LoaderConvertPlan({
    required this.status,
    this.currentVersion,
    this.targetVersion,
    this.targetLocalPath,
    this.targetDownloadUrl,
    this.supportKnown = true,
  });

  final LoaderConvertStatus status;
  final String? currentVersion;
  final String? targetVersion;
  final String? targetLocalPath;
  final String? targetDownloadUrl;
  final bool supportKnown;

  bool get needsDownload =>
      status == LoaderConvertStatus.downloadRemote &&
      targetVersion != null &&
      targetDownloadUrl != null;

  bool get isIncompatible =>
      status == LoaderConvertStatus.unsupportedTarget ||
      status == LoaderConvertStatus.noCompatibleLoader;
}

/// 单个已装模组在目标游戏版本下的兼容性状态
enum ModConvertStatus {
  /// 当前版本已兼容目标游戏版本
  compatible,

  /// 当前版本不兼容，但在索引中找到了适配目标游戏版本的发行版
  autoReplace,

  /// 索引中找不到适配目标游戏版本的发行版
  noCompatibleRelease,

  /// 本地模组（未命中索引），且最低游戏版本要求不兼容目标版本
  localIncompatible,

  /// 本地模组（未命中索引），无法自动验证兼容性
  localUnknown,

  /// Copper 原生模组，但本次转换将切回原版启动导致不生效
  copperDropped,
}

/// 单个已装模组的迁移分析结果
class ModConvertItem {
  const ModConvertItem({
    required this.installed,
    required this.displayName,
    required this.status,
    this.entry,
    this.replacementVersion,
    this.reason,
  });

  final InstalledModFile installed;
  final String displayName;
  final ModConvertStatus status;
  final DataIndexModEntry? entry;
  final DataIndexModVersion? replacementVersion;
  final String? reason;

  bool get canAutoReplace =>
      status == ModConvertStatus.autoReplace &&
      entry != null &&
      replacementVersion != null;

  bool get isIncompatible =>
      status == ModConvertStatus.noCompatibleRelease ||
      status == ModConvertStatus.localIncompatible ||
      status == ModConvertStatus.copperDropped;
}

/// 用户在独立界面勾选的转换执行选项
class VersionConvertOptions {
  const VersionConvertOptions({
    this.dropLoaderToVanilla = false,
    this.autoReplaceMods = true,
    this.disableIncompatibleMods = true,
    this.backupDataBeforeApply = false,
  });

  /// 当目标版本不支持 Loader 或无适配 Loader 时，切回原版启动
  final bool dropLoaderToVanilla;

  /// 自动下载并替换索引中找到适配版本的模组
  final bool autoReplaceMods;

  /// 自动禁用无适配版本的模组（添加 `.disable` 后缀）
  final bool disableIncompatibleMods;

  /// 落盘替换前自动备份 `saves/` 与 `settings.bin`
  final bool backupDataBeforeApply;

  VersionConvertOptions copyWith({
    bool? dropLoaderToVanilla,
    bool? autoReplaceMods,
    bool? disableIncompatibleMods,
    bool? backupDataBeforeApply,
  }) => VersionConvertOptions(
    dropLoaderToVanilla: dropLoaderToVanilla ?? this.dropLoaderToVanilla,
    autoReplaceMods: autoReplaceMods ?? this.autoReplaceMods,
    disableIncompatibleMods:
        disableIncompatibleMods ?? this.disableIncompatibleMods,
    backupDataBeforeApply:
        backupDataBeforeApply ?? this.backupDataBeforeApply,
  );
}

/// 完整的版本更新 / 转换预检方案
class VersionConvertPlan {
  const VersionConvertPlan({
    required this.source,
    required this.target,
    required this.direction,
    required this.crossesMajorVersion,
    required this.crossesV126Boundary,
    required this.cachedBodyPath,
    required this.loaderPlan,
    required this.modItems,
    required this.modIndexAvailable,
    required this.hasCloudBinding,
    required this.checks,
  });

  final Mindustry source;
  final MindustryRelease target;
  final VersionConvertDirection direction;
  final bool crossesMajorVersion;
  final bool crossesV126Boundary;

  /// 本地本体库中已存在的目标版本本体路径（非空时无需重新下载）
  final String? cachedBodyPath;

  final LoaderConvertPlan loaderPlan;
  final List<ModConvertItem> modItems;
  final bool modIndexAvailable;
  final bool hasCloudBinding;
  final List<ConvertCheckItem> checks;

  /// 目标游戏版本字符串（`159.7` 或 BE build 号）
  String? get targetGameVersion =>
      gameVersionOf(release: target.tag, isBe: target.isBe);

  /// 是否存在硬性阻断项
  bool get hasBlocker =>
      checks.any((c) => c.severity == ConvertCheckSeverity.blocker);

  /// 是否存在高危风险项（需要用户显式确认风险）
  bool get hasDanger =>
      checks.any((c) => c.severity == ConvertCheckSeverity.danger);

  /// 建议默认开启备份（降级 / 跨大版本 / 跨分支）
  bool get recommendsBackup =>
      direction == VersionConvertDirection.downgrade ||
      direction == VersionConvertDirection.crossFamily ||
      crossesMajorVersion;

  int get blockerCount =>
      checks.where((c) => c.severity == ConvertCheckSeverity.blocker).length;

  int get dangerCount =>
      checks.where((c) => c.severity == ConvertCheckSeverity.danger).length;

  int get warningCount =>
      checks.where((c) => c.severity == ConvertCheckSeverity.warning).length;

  int get autoActionCount =>
      checks.where((c) => c.severity == ConvertCheckSeverity.autoAction).length;

  List<ModConvertItem> get replaceableMods =>
      modItems.where((m) => m.canAutoReplace).toList(growable: false);

  List<ModConvertItem> get incompatibleMods =>
      modItems.where((m) => m.isIncompatible).toList(growable: false);

  List<ModConvertItem> get unknownLocalMods => modItems
      .where((m) => m.status == ModConvertStatus.localUnknown)
      .toList(growable: false);
}

/// 版本更新 / 转换预检分析器（全程只读，绝不修改任何实例文件）
class VersionConvertPlanner {
  VersionConvertPlanner._();

  /// 对指定源实例与目标远端版本执行完整预检
  static Future<VersionConvertPlan> analyze({
    required Mindustry source,
    required MindustryRelease target,
    bool dropLoaderToVanilla = false,
    bool refreshRemote = false,
    List<InstalledModFile>? installedModsOverride,
    DataIndexModIndex? modIndexOverride,
    LoaderSupport? loaderSupportOverride,
    List<File>? localLoadersOverride,
    List<({String tag, String url})>? remoteLoadersOverride,
    bool? hasCloudBindingOverride,
    bool? isRunningOverride,
    bool? isLockedOverride,
    String? cachedBodyPathOverride,
  }) async {
    final direction = classifyDirection(source: source, target: target);
    final sourceMajor = _majorOfSource(source);
    final targetMajor = target.major;
    final crossesMajor =
        !source.isBe &&
        !target.isBe &&
        sourceMajor != null &&
        sourceMajor != targetMajor;

    final targetBuild = target.buildNumber ?? 0;
    final sourceIsPreV126 =
        !source.isBe && source.releaseDouble > 0 && source.releaseDouble < 126;
    final targetIsPreV126 =
        !target.isBe && targetBuild > 0 && targetBuild < 126;
    final crossesV126 =
        source.isolation && (sourceIsPreV126 != targetIsPreV126);

    final cachedBody =
        cachedBodyPathOverride ??
        _findCachedBodyPath(isBe: target.isBe, release: target.tag);

    final isRunning =
        isRunningOverride ??
        GameInstance.managedVersions.any((v) => v.id == source.id);
    final isLocked =
        isLockedOverride ?? VersionConversionLock.instance.isLocked(source.id);

    final hasCloudBinding = hasCloudBindingOverride ?? _hasCloudBinding(source);

    // 并行拉取 Loader 适配表、远端 Loader 列表、已装模组与模组索引
    final loaderPlanFuture = _analyzeLoader(
      source: source,
      target: target,
      supportOverride: loaderSupportOverride,
      localLoadersOverride: localLoadersOverride,
      remoteLoadersOverride: remoteLoadersOverride,
      refresh: refreshRemote,
    );
    final installedModsFuture = installedModsOverride != null
        ? Future.value(installedModsOverride)
        : scanInstalledMods(source.modsPaths);
    final modIndexFuture = modIndexOverride != null
        ? Future<DataIndexModIndex?>.value(modIndexOverride)
        : DataIndexClient.loadModIndex(full: true, refresh: refreshRemote);

    final loaderPlan = await loaderPlanFuture;
    final installedMods = await installedModsFuture;
    final modIndex = await modIndexFuture;

    final willDropLoader = source.isViaLoader && dropLoaderToVanilla;

    final modItems = await _analyzeMods(
      installedMods: installedMods,
      modIndex: modIndex,
      target: target,
      willDropLoader: willDropLoader,
      refresh: refreshRemote,
    );

    final checks = buildChecks(
      source: source,
      target: target,
      direction: direction,
      crossesMajor: crossesMajor,
      crossesV126: crossesV126,
      isRunning: isRunning,
      isLocked: isLocked,
      cachedBodyPath: cachedBody,
      loaderPlan: loaderPlan,
      willDropLoader: willDropLoader,
      modItems: modItems,
      modIndexAvailable: modIndex != null,
      hasCloudBinding: hasCloudBinding,
    );

    return VersionConvertPlan(
      source: source,
      target: target,
      direction: direction,
      crossesMajorVersion: crossesMajor,
      crossesV126Boundary: crossesV126,
      cachedBodyPath: cachedBody,
      loaderPlan: loaderPlan,
      modItems: modItems,
      modIndexAvailable: modIndex != null,
      hasCloudBinding: hasCloudBinding,
      checks: checks,
    );
  }

  /// 判定转换方向（升级 / 降级 / 跨分支 / 同版本）
  static VersionConvertDirection classifyDirection({
    required Mindustry source,
    required MindustryRelease target,
  }) {
    if (source.isBe != target.isBe) {
      return VersionConvertDirection.crossFamily;
    }
    final srcBuild = source.releaseDouble;
    final dstBuild = target.buildNumber ?? 0;
    if (srcBuild > 0 && dstBuild > 0) {
      if ((dstBuild - srcBuild).abs() < 1e-9) {
        return VersionConvertDirection.same;
      }
      return dstBuild > srcBuild
          ? VersionConvertDirection.upgrade
          : VersionConvertDirection.downgrade;
    }
    final srcNorm = source.release
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^v'), '');
    final dstNorm = target.tag
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^v'), '');
    if (srcNorm == dstNorm) return VersionConvertDirection.same;
    return VersionConvertDirection.upgrade;
  }

  static MindustryMajorVersion? _majorOfSource(Mindustry source) {
    if (source.isBe) return null;
    if (source.releaseDouble > 0) {
      return MindustryMajorVersion.ofBuild(source.releaseDouble);
    }
    return MindustryMajorVersion.ofTag(source.release);
  }

  static String? _findCachedBodyPath({
    required bool isBe,
    required String release,
  }) {
    try {
      return MindustryBody.findUsableLibraryBody(
        isBe: isBe,
        release: release,
        bodyFormat: GameBodyFormat.jar,
      )?.resolvedJarPath;
    } catch (_) {
      return null;
    }
  }

  static bool _hasCloudBinding(Mindustry source) {
    try {
      final storePath = p.join(AppPaths.cloudService, 'bindings.json');
      final store = CloudBindingStore.load(storePath);
      return store.ownerOf(source.id) != null;
    } catch (_) {
      return false;
    }
  }

  static Future<LoaderConvertPlan> _analyzeLoader({
    required Mindustry source,
    required MindustryRelease target,
    LoaderSupport? supportOverride,
    List<File>? localLoadersOverride,
    List<({String tag, String url})>? remoteLoadersOverride,
    bool refresh = false,
  }) async {
    if (!source.isViaLoader) {
      return const LoaderConvertPlan(status: LoaderConvertStatus.notUsed);
    }

    final targetBuild = target.buildNumber ?? 0;
    final targetSupportsLoader =
        target.isBe || targetBuild >= Mindustry.loaderMinRelease;
    final currentPath = LoaderLibrary.usablePath(source.resolvedLauncherPath);
    final currentVer = currentPath == null
        ? null
        : LoaderLibrary.versionOf(File(currentPath));

    if (!targetSupportsLoader) {
      return LoaderConvertPlan(
        status: LoaderConvertStatus.unsupportedTarget,
        currentVersion: currentVer,
      );
    }

    final support = supportOverride ?? await LoaderSupport.load(refresh: refresh);
    final targetGameVer = gameVersionOf(release: target.tag, isBe: target.isBe);
    final targetGameMajor = target.isBe ? null : _majorNumberOf(target.major);

    if (support == null || support.entries.isEmpty) {
      return LoaderConvertPlan(
        status: LoaderConvertStatus.noCompatibleLoader,
        currentVersion: currentVer,
        supportKnown: false,
      );
    }

    // 1. 当前使用的 Loader 已适配目标版本
    if (currentVer != null &&
        support.supports(
              loaderVersion: currentVer,
              gameVersion: targetGameVer,
              gameMajor: targetGameMajor,
            ) ==
            true) {
      return LoaderConvertPlan(
        status: LoaderConvertStatus.keepCurrent,
        currentVersion: currentVer,
        targetVersion: currentVer,
        targetLocalPath: currentPath,
      );
    }

    // 2. 检查本地加载器库中是否有适配目标版本的 Loader（优先最新）
    final localFiles = List<File>.from(
      localLoadersOverride ?? LoaderLibrary.list(),
    );
    localFiles.sort((a, b) {
      final va = LoaderLibrary.versionOf(a) ?? '';
      final vb = LoaderLibrary.versionOf(b) ?? '';
      return LoaderLibrary.compareVersion(vb, va);
    });
    for (final file in localFiles) {
      final ver = LoaderLibrary.versionOf(file);
      if (ver == null) continue;
      if (support.supports(
            loaderVersion: ver,
            gameVersion: targetGameVer,
            gameMajor: targetGameMajor,
          ) ==
          true) {
        return LoaderConvertPlan(
          status: LoaderConvertStatus.switchLocal,
          currentVersion: currentVer,
          targetVersion: ver,
          targetLocalPath: file.path,
        );
      }
    }

    // 3. 检查远端发行列表中是否有适配目标版本的 Loader（优先最新）
    final remoteReleases =
        remoteLoadersOverride ?? await LoaderLibrary.fetchReleases();
    final sortedRemote = List<({String tag, String url})>.from(remoteReleases)
      ..sort((a, b) => LoaderLibrary.compareVersion(b.tag, a.tag));
    for (final rel in sortedRemote) {
      if (support.supports(
            loaderVersion: rel.tag,
            gameVersion: targetGameVer,
            gameMajor: targetGameMajor,
          ) ==
          true) {
        return LoaderConvertPlan(
          status: LoaderConvertStatus.downloadRemote,
          currentVersion: currentVer,
          targetVersion: rel.tag,
          targetDownloadUrl: rel.url,
        );
      }
    }

    return LoaderConvertPlan(
      status: LoaderConvertStatus.noCompatibleLoader,
      currentVersion: currentVer,
      supportKnown: true,
    );
  }

  static int? _majorNumberOf(MindustryMajorVersion major) => switch (major) {
    MindustryMajorVersion.v8Plus => 8,
    MindustryMajorVersion.v7 => 7,
    MindustryMajorVersion.v6 => 6,
    MindustryMajorVersion.v5 => 5,
    MindustryMajorVersion.v4 => 4,
    MindustryMajorVersion.v3OrOlder => 3,
  };

  static Future<List<ModConvertItem>> _analyzeMods({
    required List<InstalledModFile> installedMods,
    required DataIndexModIndex? modIndex,
    required MindustryRelease target,
    required bool willDropLoader,
    bool refresh = false,
  }) async {
    if (installedMods.isEmpty) return const [];

    final targetGameVer = gameVersionOf(release: target.tag, isBe: target.isBe);
    final targetBuild = target.buildNumber ?? 0;
    final items = <ModConvertItem>[];
    final seenNames = <String>{};

    for (final installed in installedMods) {
      if (!seenNames.add(installed.internalName)) continue;

      Mod? localMeta;
      try {
        final reader = await FileReader.fromPath(installed.path);
        localMeta = reader.mod;
      } catch (_) {}

      final displayName = (localMeta?.name ?? '').trim().isNotEmpty
          ? localMeta!.name.trim()
          : installed.internalName;

      // Copper 原生模组在切回原版启动时无法生效
      if (installed.copper && willDropLoader) {
        items.add(
          ModConvertItem(
            installed: installed,
            displayName: displayName,
            status: ModConvertStatus.copperDropped,
            reason: '目标版本将切回原版启动，Copper 模组不会加载',
          ),
        );
        continue;
      }

      // 先尝试在模组索引中匹配
      DataIndexModEntry? entry;
      if (modIndex != null) {
        final candidates = modIndex.findAllByInternalName(
          installed.internalName,
        );
        if (candidates.length == 1) {
          entry = candidates.single;
        } else if (candidates.length > 1) {
          final fileName = p.basename(installed.path).toLowerCase();
          entry = candidates.firstWhere(
            (c) => fileName.contains(c.repo.toLowerCase().split('/').last),
            orElse: () => candidates.first,
          );
        }
      }

      if (entry != null) {
        final candidates = await ModUpdateService.availableVersions(
          entry: entry,
          gameVersion: targetGameVer,
          installedVersion: installed.version,
          refresh: refresh,
        );

        final currentMatchesCompatible = candidates.any(
          (c) => c.installed && c.supportsGameVersion,
        );
        final localGateOk = _passesLocalGate(
          localMeta: localMeta,
          targetBuild: targetBuild,
          targetIsBe: target.isBe,
        );

        if (currentMatchesCompatible && localGateOk) {
          items.add(
            ModConvertItem(
              installed: installed,
              displayName: displayName,
              status: ModConvertStatus.compatible,
              entry: entry,
            ),
          );
          continue;
        }

        // 找最新兼容版本
        ModVersionCandidate? bestCompat;
        for (final c in candidates) {
          if (c.supportsGameVersion) {
            bestCompat = c;
            break;
          }
        }
        if (bestCompat != null && !bestCompat.installed) {
          items.add(
            ModConvertItem(
              installed: installed,
              displayName: displayName,
              status: ModConvertStatus.autoReplace,
              entry: entry,
              replacementVersion: bestCompat.version,
              reason:
                  '${installed.version.isEmpty ? '?' : installed.version} → ${bestCompat.modVersion}',
            ),
          );
          continue;
        }
        if (bestCompat != null && bestCompat.installed) {
          items.add(
            ModConvertItem(
              installed: installed,
              displayName: displayName,
              status: ModConvertStatus.compatible,
              entry: entry,
            ),
          );
          continue;
        }

        items.add(
          ModConvertItem(
            installed: installed,
            displayName: displayName,
            status: ModConvertStatus.noCompatibleRelease,
            entry: entry,
            reason: '模组索引中未找到适配 ${target.tag} 的版本',
          ),
        );
        continue;
      }

      // 未命中索引：本地私装 / 自编译模组，按本地元数据与门禁规则评估
      if (localMeta != null && targetBuild > 0) {
        final minVer = localMeta.minGameVersion.trim();
        if (minVer.isNotEmpty) {
          final ok = _passesLocalGate(
            localMeta: localMeta,
            targetBuild: targetBuild,
            targetIsBe: target.isBe,
          );
          if (!ok) {
            items.add(
              ModConvertItem(
                installed: installed,
                displayName: displayName,
                status: ModConvertStatus.localIncompatible,
                reason: '最低支持版本 $minVer 与目标版本 ${target.tag} 不匹配',
              ),
            );
            continue;
          }
        }
      }

      items.add(
        ModConvertItem(
          installed: installed,
          displayName: displayName,
          status: ModConvertStatus.localUnknown,
          reason: modIndex == null
              ? '模组索引不可用，无法联网核对适配版本'
              : '未在模组索引中收录（本地/自编译模组）',
        ),
      );
    }

    return items;
  }

  static bool _passesLocalGate({
    required Mod? localMeta,
    required double targetBuild,
    required bool targetIsBe,
  }) {
    if (localMeta == null || targetBuild <= 0 || targetIsBe) return true;
    final minStr = localMeta.minGameVersion.trim();
    if (minStr.isEmpty) return true;
    final minNum = double.tryParse(minStr.replaceFirst(RegExp(r'^[vV]'), ''));
    if (minNum == null) {
      return version_strings.compareVersion('$targetBuild', minStr) >= 0;
    }
    // 目标版本低于模组声明的最低游戏版本
    if (targetBuild < minNum) return false;
    // 模组声明的最低版本低于目标游戏要求的门槛（mmgvm）
    final threshold = localMeta.java
        ? ModVersionGate.instance.javaThresholdOf(targetBuild)
        : ModVersionGate.instance.modThresholdOf(targetBuild);
    if (threshold > 0 && minNum < threshold) return false;
    return true;
  }

  @visibleForTesting
  static List<ConvertCheckItem> buildChecks({
    required Mindustry source,
    required MindustryRelease target,
    required VersionConvertDirection direction,
    required bool crossesMajor,
    required bool crossesV126,
    required bool isRunning,
    required bool isLocked,
    required String? cachedBodyPath,
    required LoaderConvertPlan loaderPlan,
    required bool willDropLoader,
    required List<ModConvertItem> modItems,
    required bool modIndexAvailable,
    required bool hasCloudBinding,
  }) {
    final checks = <ConvertCheckItem>[];

    // 1. 前置硬性阻断
    if (source.steam) {
      checks.add(
        const ConvertCheckItem(
          id: 'steam_blocked',
          severity: ConvertCheckSeverity.blocker,
          title: 'Steam 实例不支持转换',
          detail: '该实例由 Steam 客户端管理本体文件，不能由启动器原地更换版本。',
        ),
      );
    }
    if (isRunning) {
      checks.add(
        const ConvertCheckItem(
          id: 'running_blocked',
          severity: ConvertCheckSeverity.blocker,
          title: '实例正在运行中',
          detail: '请先关闭正在运行的游戏进程，再执行版本更新或转换。',
        ),
      );
    }
    if (isLocked) {
      checks.add(
        const ConvertCheckItem(
          id: 'locked_blocked',
          severity: ConvertCheckSeverity.blocker,
          title: '实例已在更新或转换中',
          detail: '当前已有正在进行的转换任务，请等待任务完成后再操作。',
        ),
      );
    }
    if (direction == VersionConvertDirection.same) {
      checks.add(
        ConvertCheckItem(
          id: 'same_version',
          severity: ConvertCheckSeverity.blocker,
          title: '目标版本与当前版本一致',
          detail: '当前实例已经是 ${target.tag}，请选择其他目标版本。',
        ),
      );
    }

    // 目标本体可用性
    if (source.isApk) {
      checks.add(
        const ConvertCheckItem(
          id: 'apk_to_jar',
          severity: ConvertCheckSeverity.warning,
          title: '将从 APK 形态切换为 JAR 本体',
          detail: '在线版本仓库仅提供桌面 .jar 本体；转换后该实例将在 Android 上改为桥模式运行并清理旧 wrapper 缓存。',
        ),
      );
    }
    if (cachedBodyPath != null) {
      checks.add(
        ConvertCheckItem(
          id: 'body_cached',
          severity: ConvertCheckSeverity.ok,
          title: '目标游戏本体已缓存',
          detail: '本地本体库已存在 ${target.tag}，可直接复用，无需重复下载。',
        ),
      );
    } else if (target.desktopJarAsset == null) {
      checks.add(
        ConvertCheckItem(
          id: 'body_missing',
          severity: ConvertCheckSeverity.blocker,
          title: '目标版本缺少可下载本体',
          detail: '${target.tag} 没有可用的桌面端 .jar 资产，且本地本体库未缓存该版本。',
        ),
      );
    } else {
      checks.add(
        ConvertCheckItem(
          id: 'body_download',
          severity: ConvertCheckSeverity.autoAction,
          title: '将下载目标游戏本体',
          detail: '任务会先下载 ${target.tag} 至本地本体库并校验，下载完成前不会修改当前实例。',
        ),
      );
    }

    // 2. 升降级与跨分支风险
    switch (direction) {
      case VersionConvertDirection.upgrade:
        checks.add(
          ConvertCheckItem(
            id: 'direction_upgrade',
            severity: ConvertCheckSeverity.ok,
            title: '推荐操作：向上更新版本',
            detail: '从 ${source.displayRelease} 更新至 ${target.tag}，高版本通常会向前兼容既有存档与设置。',
          ),
        );
      case VersionConvertDirection.downgrade:
        checks.add(
          ConvertCheckItem(
            id: 'direction_downgrade',
            severity: ConvertCheckSeverity.danger,
            title: '高危警告：往低版本降级可能导致存档损坏',
            detail:
                'Mindustry 存档、战役进度、地图、蓝图与 settings.bin 通常不向后兼容；从 ${source.displayRelease} 降级至 ${target.tag} 后，旧存档可能无法加载甚至损坏。强烈建议开启转换前备份，或改用「新建变体」。',
          ),
        );
      case VersionConvertDirection.crossFamily:
        checks.add(
          ConvertCheckItem(
            id: 'direction_cross_family',
            severity: ConvertCheckSeverity.danger,
            title: '高危警告：跨分支转换（正式版 ↔ BE 预览版）',
            detail:
                '正式版与 BE 预览版的存档格式、内容编号与网络协议可能存在差异，转换后存档与模组可能不兼容或损坏。建议开启转换前备份。',
          ),
        );
      case VersionConvertDirection.same:
        break;
    }

    if (crossesMajor) {
      checks.add(
        ConvertCheckItem(
          id: 'cross_major',
          severity: ConvertCheckSeverity.warning,
          title: '跨大版本转换',
          detail: '跨越了大版本边界（目标为 ${target.major.label}），部分模组、蓝图或游戏内设置可能失效。',
        ),
      );
    }

    if (crossesV126) {
      checks.add(
        const ConvertCheckItem(
          id: 'cross_v126',
          severity: ConvertCheckSeverity.autoAction,
          title: '将自动调整 v126 隔离数据目录结构',
          detail: 'v126 之前的隔离目录包含一层 Mindustry/ 子目录，落盘切换时会自动同步迁移数据目录层级。',
        ),
      );
    }

    // 3. Copper Loader 适配
    if (source.isViaLoader) {
      switch (loaderPlan.status) {
        case LoaderConvertStatus.keepCurrent:
          checks.add(
            ConvertCheckItem(
              id: 'loader_ok',
              severity: ConvertCheckSeverity.ok,
              title: 'Copper Loader 已兼容',
              detail:
                  '当前使用的 Loader（${loaderPlan.currentVersion ?? '未知'}）支持 ${target.tag}。',
            ),
          );
        case LoaderConvertStatus.switchLocal:
          checks.add(
            ConvertCheckItem(
              id: 'loader_switch_local',
              severity: ConvertCheckSeverity.autoAction,
              title: '将自动切换至本地适配 Loader',
              detail:
                  '将自动从本地库切换至 Copper Loader ${loaderPlan.targetVersion} 以适配 ${target.tag}。',
            ),
          );
        case LoaderConvertStatus.downloadRemote:
          checks.add(
            ConvertCheckItem(
              id: 'loader_download',
              severity: ConvertCheckSeverity.autoAction,
              title: '将自动下载适配的 Copper Loader',
              detail:
                  '将下载 Copper Loader ${loaderPlan.targetVersion} 以适配 ${target.tag}；旧 Loader 若无其他实例引用会自动清理。',
            ),
          );
        case LoaderConvertStatus.unsupportedTarget:
          checks.add(
            ConvertCheckItem(
              id: 'loader_unsupported',
              severity: willDropLoader
                  ? ConvertCheckSeverity.warning
                  : ConvertCheckSeverity.blocker,
              title: '目标版本不支持 Copper Loader',
              detail:
                  '${target.tag} 低于 Copper Loader 最低支持版本（v${Mindustry.loaderMinRelease}），仅能切回原版启动后转换。',
            ),
          );
        case LoaderConvertStatus.noCompatibleLoader:
          checks.add(
            ConvertCheckItem(
              id: 'loader_missing_compat',
              severity: willDropLoader
                  ? ConvertCheckSeverity.warning
                  : ConvertCheckSeverity.danger,
              title: loaderPlan.supportKnown
                  ? '未找到适配目标版本的 Copper Loader'
                  : '无法核对 Copper Loader 适配表',
              detail: willDropLoader
                  ? '已选择切回原版启动，转换后 Copper 模组将不再生效。'
                  : (loaderPlan.supportKnown
                        ? '本地与远端均未找到支持 ${target.tag} 的 Loader 版本；建议切回原版启动，否则强行启动可能崩溃。'
                        : '加载器适配表拉取失败，无法确认当前 Loader 是否支持 ${target.tag}。'),
            ),
          );
        case LoaderConvertStatus.notUsed:
          break;
      }
    }

    // 4. 模组兼容性汇总
    if (modItems.isNotEmpty) {
      final replaceCount = modItems.where((m) => m.canAutoReplace).length;
      final incompatCount = modItems.where((m) => m.isIncompatible).length;
      final unknownCount = modItems
          .where((m) => m.status == ModConvertStatus.localUnknown)
          .length;

      if (replaceCount > 0) {
        checks.add(
          ConvertCheckItem(
            id: 'mods_auto_replace',
            severity: ConvertCheckSeverity.autoAction,
            title: '$replaceCount 个模组可自动替换为适配版本',
            detail: '已在模组索引中找到适配 ${target.tag} 的发行版，开启自动替换后会在任务内统一下载并切换。',
          ),
        );
      }
      if (incompatCount > 0) {
        checks.add(
          ConvertCheckItem(
            id: 'mods_incompatible',
            severity: ConvertCheckSeverity.warning,
            title: '$incompatCount 个模组未找到适配版本或将失效',
            detail: '建议勾选「自动禁用不兼容模组」，避免转换后启动游戏崩溃。',
          ),
        );
      }
      if (unknownCount > 0) {
        checks.add(
          ConvertCheckItem(
            id: 'mods_unknown',
            severity: ConvertCheckSeverity.info,
            title: '$unknownCount 个本地模组无法自动核对版本',
            detail: modIndexAvailable
                ? '这些模组未收录在模组索引中（私装或自编译），转换时默认保留原样。'
                : '模组索引拉取失败，暂时无法核对远端适配版本。',
          ),
        );
      }
      if (replaceCount == 0 && incompatCount == 0 && unknownCount == 0) {
        checks.add(
          ConvertCheckItem(
            id: 'mods_all_ok',
            severity: ConvertCheckSeverity.ok,
            title: '全部 ${modItems.length} 个已装模组均兼容',
            detail: '无需替换或禁用现有模组。',
          ),
        );
      }
    }

    // 5. 隔离目录、云存档与外部本体提示
    final willUseLoader = source.isViaLoader && !willDropLoader;
    if (!source.isolation && (target.isBe || willUseLoader)) {
      checks.add(
        const ConvertCheckItem(
          id: 'forced_isolation',
          severity: ConvertCheckSeverity.warning,
          title: '将自动启用版本隔离',
          detail: '目标版本为 BE 或使用 Copper Loader，将强制切换至独立数据目录；原官方共享目录中的存档不会被自动删除。',
        ),
      );
    }

    if (hasCloudBinding) {
      checks.add(
        const ConvertCheckItem(
          id: 'cloud_binding',
          severity: ConvertCheckSeverity.warning,
          title: '该实例已绑定云存档',
          detail: '转换版本后本地版本号会随之更新；若进行降级或跨分支转换，请留意云端同步覆盖风险。',
        ),
      );
    }

    if (source.bodyIsUserFile) {
      checks.add(
        const ConvertCheckItem(
          id: 'user_body_preserved',
          severity: ConvertCheckSeverity.info,
          title: '外部导入本体将被保留',
          detail: '原实例引用的外部 jar 不会被删除；转换后将改用启动器本体库中的目标版本文件。',
        ),
      );
    }

    return checks;
  }
}
