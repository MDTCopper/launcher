import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_gap_fill.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_state.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/cloud/mod_fill_runner.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/domain/version_body_converter.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';

/// 从云拉取**一个槽位**到本机
///
/// 缺游戏版本时静默装（默认隔离，按云存档标记的本体文件类型或用户转换后的 [targetBodyFormat] 建实例）；
/// 缺的模组也静默补，补不回来的记进 [missingMods]
class CloudPullTask extends CloudSyncTask {
  CloudPullTask({
    required this.accessToken,
    required this.slot,
    this.targetBodyFormat,
    this.localApkPath,
  }) : super(
         direction: CloudSyncDirection.download,
         versionTag: slot.name,
         idOverride: 'cloud_pull_${slot.id}',
         onRun: _run,
       );

  final String accessToken;
  final CloudSaveSlot slot;

  /// 覆盖新建实例使用的本体文件类型；为 null 时按 [resolveCloudBodyFormatPlan] 决定
  final GameBodyFormat? targetBodyFormat;

  /// 目标类型为 APK 且用户提供了本地/已提取 APK 路径时直接导入使用
  final String? localApkPath;

  /// 补不回来的模组：名字 + 原因，调用方在完成后列成一张表
  final List<({String name, String reason})> missingMods = [];

  /// 本次拉取落到本地 `.apk` 版本后，检测到云存档已启用 CopperLoader（需提醒用户转换为 JAR）
  bool apkNeedsCopperBridge = false;

  @override
  String get displayTitle => '从云拉取';

  @override
  TaskIcon get displayIcon => TaskIcon.cloudDownload;

  static Future<String> _run(CloudSyncTask task) =>
      (task as CloudPullTask).run();

  Future<String> run() async {
    final item = CloudTaskItem(title: slot.name);
    addQueueItem(item);
    setPhase('同步 ${slot.name}');
    // 拉取可能装版本 + 下几百 MB，中途玩家可能登出 / 换号：
    // 记下发起时的账号，落绑定与恢复前都要还是同一个人
    final accountAtStart = CloudSaveService.currentAccountId;

    final release = CloudSaveService.releaseFromSlotName(slot.name);
    final isDefaultSlot =
        CloudSaveService.isDefaultSlotName(slot.name) ||
        CloudSaveService.profileIdBoundToSlot(slot.id) == 'default';
    final boundProfile = CloudSaveService.profileIdBoundToSlot(slot.id);
    addFlowLog(
      '解析云端槽位 ${slot.name}',
      detail: '槽位ID：${slot.id} · 绑定：${boundProfile ?? '无'} · 发布号：$release',
    );
    addLog(
      .info,
      '从云拉取 [$slot.name]：槽位 ${slot.id}，绑定 ${boundProfile ?? '无'}，'
      '发布号 $release',
      tag: 'Cloud',
    );
    final targetProfile = boundProfile ?? (isDefaultSlot ? 'default' : null);
    var version = targetProfile == null
        ? null
        : CloudSaveService.versionOfProfile(targetProfile);
    var needBind = targetProfile == null;
    var installedNow = false;
    String? staleProfile;
    if (version == null) {
      if (isDefaultSlot) {
        // 默认存档的槽位名里没有发布号，装不出游戏版本
        updateQueueItem(item, failed: true);
        return '默认存档没有对应的本机版本：先在主页选好一个游戏版本再拉取';
      }
      // 实例已不在：先记下旧 profile，装好新实例再作废，装失败不弄丢原绑定
      final stale = (boundProfile != null && boundProfile != 'default')
          ? boundProfile
          : null;
      staleProfile = stale;
      if (stale != null) {
        addLog(
          .warning,
          '拉取 [$slot.name]：绑定 $stale 对应的实例已不在，按新实例处理',
          tag: 'Cloud',
        );
      }
      final formatPlan = resolveCloudBodyFormatPlan(
        taggedFormat: CloudSaveService.bodyFormatOfSlot(slot),
        requiresCopperLoader: CloudSaveService.usesCopperLoaderOfSlot(slot),
        isAndroid: Platform.isAndroid,
        isDesktopOrigin: CloudSaveService.isDesktopOriginOfSlot(slot),
      );
      final effectiveFormat = targetBodyFormat ?? formatPlan.defaultFormat;

      if (effectiveFormat == GameBodyFormat.apk) {
        final isBe =
            !release.toLowerCase().startsWith('v') &&
            int.tryParse(release) != null &&
            (int.tryParse(release) ?? 0) > 1000;
        final apkSourcePath =
            (localApkPath != null && File(localApkPath!).existsSync())
            ? localApkPath
            : MindustryBody.findUsableLibraryBody(
                isBe: isBe,
                release: release,
                bodyFormat: GameBodyFormat.apk,
              )?.resolvedJarPath;
        if (apkSourcePath == null) {
          final prep = await _prepareVersion(
            release,
            isolation: !isDefaultSlot,
            targetFormat: GameBodyFormat.apk,
          );
          updateQueueItem(item, failed: true);
          final reason = prep.failure ?? '暂未接入在线 APK 获取源';
          addLog(
            .warning,
            '拉取 [$slot.name]：目标类型为 APK 但本机无可用 APK（$reason）',
            tag: 'Cloud',
          );
          return '版本装不上：$release（$reason）';
        }
        setPhase('创建 APK 版本 $release');
        final cloudTag = CloudSaveService.boundTagOfSlotName(slot.name);
        version = await VersionBodyConverter.createIsolatedApkVersion(
          apkPath: apkSourcePath,
          release: release,
          isBe: isBe,
          versionNumber: slot.currentSnapshot?.game?.build,
          preferredTag: cloudTag ?? release,
        );
        if (version == null) {
          updateQueueItem(item, failed: true);
          addLog(
            .warning,
            '拉取 [$slot.name]：基于 APK 创建隔离版本失败，中止',
            tag: 'Cloud',
          );
          return '基于 APK 创建版本失败：$release';
        }
      } else {
        final prep = await _prepareVersion(
          release,
          isolation: !isDefaultSlot,
          targetFormat: GameBodyFormat.jar,
        );
        if (prep.task == null) {
          updateQueueItem(item, failed: true);
          final reason = prep.failure ?? '未知原因';
          addLog(
            .warning,
            '拉取 [$slot.name]：游戏版本 $release 装不上（$reason）',
            tag: 'Cloud',
          );
          return '版本装不上：$release（$reason）';
        }
        final installTask = prep.task!;
        bindQueueSubTask(item, installTask);
        await installTask.startAsync();
        if (installTask.status != TaskStatus.completed) {
          updateQueueItem(item, failed: true);
          addLog(
            .warning,
            '拉取 [$slot.name]：游戏版本没装成'
            '（${installTask.statusLabel ?? installTask.status.name}），中止',
            tag: 'Cloud',
          );
          return '游戏版本没装成，拉取中止';
        }
        // 用刚建好的那条版本记录，不按 release 回查：本机可能有同 release 的旧版本，
        // 回查到旧版本会把存档写进别人的数据目录
        version = installTask.createdVersion;
        if (version == null) {
          updateQueueItem(item, failed: true);
          addLog(
            .warning,
            '拉取 [$slot.name]：游戏版本装完但没建出版本记录，中止',
            tag: 'Cloud',
          );
          return '版本装完没建出记录：$release';
        }
      }
      // 非默认云存档只能进隔离实例：未隔离会落到默认存档的 profile 与数据目录
      if (!isDefaultSlot && !version.isolation) {
        updateQueueItem(item, failed: true);
        addLog(
          .warning,
          '拉取 [$slot.name]：新版本不是隔离实例（${version.dataPath}），中止',
          tag: 'Cloud',
        );
        return '这个版本没有开隔离数据目录，不能作为云存档的实例';
      }
      installedNow = true;
      needBind = !isDefaultSlot;
      addLog(.info, '拉取 [$slot.name]：新装版本 ${version.tag}', tag: 'Cloud');
      // 新实例优先采用云端 boundTag，保证本地绑定与云端槽位名一致
      final cloudTag = CloudSaveService.boundTagOfSlotName(slot.name);
      if (!isDefaultSlot &&
          cloudTag != null &&
          cloudTag.isNotEmpty &&
          cloudTag != version.tag) {
        try {
          await CloudSaveService.adoptCloudTag(version, cloudTag);
        } catch (error) {
          addLog(
            .warning,
            '新实例采用云端标签失败，保留 ${version.tag}：${removeNewlines('$error')}',
            tag: 'Cloud',
          );
        }
      }
    }

    // 中途换号就别落地：否则会把这份云存档绑到 / 写进另一个账号名下
    if (accountAtStart == null ||
        CloudSaveService.currentAccountId != accountAtStart) {
      updateQueueItem(item, failed: true);
      addLog(
        .warning,
        '拉取 [$slot.name]：账号已切换，中止（已装好的版本保留）',
        tag: 'Cloud',
      );
      return '账号已切换，这次拉取中止';
    }
    if (needBind) {
      await CloudSaveService.bindSlot(version, slot.id, slotName: slot.name);
      addFlowLog('已将实例 [${version.tag}] 绑定至云槽位 ${slot.name}');
    }
    // 新实例绑好才作废旧 profile，中途失败原绑定还在
    if (needBind && staleProfile != null) {
      await CloudSaveService.discardProfileBinding(staleProfile);
      addFlowLog('已清理旧实例绑定：$staleProfile');
    }
    final head = slot.currentSnapshotId;
    if (head == null) {
      addFlowLog('云端槽位 ${slot.name} 尚无快照，跳过恢复', level: TaskFlowLogLevel.warning);
      updateQueueItem(item, done: true);
      return '${slot.name} 还没有快照';
    }
    addFlowLog(
      '开始下载并恢复云端快照',
      detail: '目标实例：${version.tag} | 数据目录：${version.dataPath}',
    );
    final restored = await CloudSaveService.restore(
      accessToken: accessToken,
      version: version,
      slotId: slot.id,
      snapshotId: head,
      onStatus: setPhase,
      onProgress: (state) => updateQueueItem(item, progress: state.progress),
      cancelToken: cancelToken,
    );
    final report = restored.report;
    addFlowLog(
      '快照解压与写入完成，应用模组启用状态',
      level: TaskFlowLogLevel.success,
      detail: '清单模组数：${report.manifest.mods.length}',
    );
    await applyModEnabledStates(
      dataPath: version.dataPath,
      manifest: report.manifest,
    );
    // 默认数据目录同样自动补齐缺失模组（游戏版本本身不在这里重装）
    await _fillMods(version: version, report: report);
    if (missingMods.isNotEmpty) {
      addFlowLog(
        '仍有 ${missingMods.length} 个模组未能自动补齐',
        level: TaskFlowLogLevel.warning,
        detail: missingMods.map((m) => '${m.name}：${m.reason}').join('\n'),
      );
    }
    final requiresCopper =
        CloudSaveService.usesCopperLoaderOfSlot(slot) ||
        report.manifest.game.requiresCopperLoader ||
        report.manifest.mods.any((mod) => mod.isCopper);
    apkNeedsCopperBridge = version.isApk && requiresCopper;
    updateQueueItem(item, done: true);

    final parts = ['已拉取 ${slot.name}', '写入 ${version.dataPath}'];
    if (installedNow) parts.add('新装版本 ${version.tag}');
    if (missingMods.isNotEmpty) parts.add('${missingMods.length} 个模组没补回来');
    return parts.join('，');
  }

  Future<GameVersionPrep> _prepareVersion(
    String release, {
    required bool isolation,
    GameBodyFormat? targetFormat,
  }) async {
    setPhase('查找游戏版本 $release');
    return prepareGameVersion(
      // 新实例 tag 用游戏版本号，避免被设备名 / 云端名污染
      game: CloudGameInfo(
        tag: release,
        release: release,
        bodyFormat: targetFormat,
      ),
      targetFormat: targetFormat,
      // 非默认云存档新建隔离实例；默认存档用默认数据目录
      isolation: isolation,
    );
  }

  /// 静默补这一份存档缺的模组；补不回来的记进 [missingMods]
  Future<void> _fillMods({
    required Mindustry version,
    required CloudImportReport report,
  }) async {
    final gap = computeRestoreGap(
      dataPath: version.dataPath,
      manifest: report.manifest,
      installedGameTags: installedGameIdentifiers(),
      installedModInternalNames: await installedModInternalNamesAt(
        version.dataPath,
      ),
    );
    if (gap.missingMods.isEmpty) return;
    addFlowLog(
      '检测到 ${gap.missingMods.length} 个缺失模组，开始自动补齐',
      detail: gap.missingMods.map((m) => m.displayName ?? m.internalName ?? m.fileName).join('、'),
    );

    missingMods.addAll(
      await fillGapMods(
        gap: gap,
        version: version,
        onStatus: setPhase,
        isCancelled: () => cancelToken.isCancelled,
        enqueue: (outcome) async {
          final item = CloudTaskItem(title: outcome.displayName);
          addQueueItem(item);
          final subtask = buildFillTask(outcome.plan!, version);
          bindQueueSubTask(item, subtask);
          await subtask.startAsync();
          return subtask.status == TaskStatus.completed;
        },
      ),
    );
  }

}
