import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/shared_data_dir_guard.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:copper_launcher/domain/app_feedback.dart';

/// 这次启动被什么挡住了
enum GameLaunchBlock { none, anotherGameRunning, sameDataPath, converting }

/// 游戏单实例
///
/// 只管启动器自己拉起、还在管的游戏；启动器管不到的进程不判定，玩家自己负责。
/// 设置里打开「多游戏运行」后可以同时开多个，但只能开**数据目录不同**的版本
class GameInstance {
  GameInstance._();

  /// 本会话里启动器正在管的游戏
  static List<Mindustry> get managedVersions =>
      (debugManagedOverride ?? _managedVersions)();

  static List<Mindustry> _managedVersions() => taskManager.currentTasks
      .whereType<LaunchMindustryTask>()
      .where((task) => task.status == TaskStatus.process)
      .map((task) => task.mindustry)
      .toList();

  /// 「多游戏运行」实际生效没有：安卓的游戏跑在桥的同一个进程里，
  /// 开第二个会把前一个顶掉，所以安卓一律不放行
  static bool get _multiGameEnabled =>
      config.setting.launchOptions.multiGame && !Platform.isAndroid;

  /// 两个游戏能不能同时跑：开了多游戏，且不吃同一份数据目录（会互相写存档）
  static bool canRunTogether(Mindustry running, Mindustry next) =>
      _multiGameEnabled && !sameDataPath(running, next);

  static bool sameDataPath(Mindustry a, Mindustry b) =>
      _normalizedDataPath(a) == _normalizedDataPath(b);

  static String _normalizedDataPath(Mindustry version) =>
      p.normalize(version.dataPath).toLowerCase();

  /// 启动前判定：没有冲突返回 [GameLaunchBlock.none]
  static GameLaunchBlock blockReason(Mindustry version) {
    if (VersionConversionLock.instance.isLocked(version.id)) {
      return GameLaunchBlock.converting;
    }
    final running = managedVersions;
    if (running.isEmpty) return GameLaunchBlock.none;
    if (!_multiGameEnabled) return GameLaunchBlock.anotherGameRunning;

    for (final other in running) {
      if (sameDataPath(other, version)) return GameLaunchBlock.sameDataPath;
    }
    return GameLaunchBlock.none;
  }

  /// 启动游戏：与启动器正在管的游戏冲突时只提示，不会起第二个
  ///
  /// [serviceOwned] 只给云服务自己用：服务先写 session 再启动，不能把自己拦下来
  /// Android 跳过首次安装后，点击启动时若运行环境仍未就绪，交由 UI 层切回安装页补充；
  /// 返回 true 表示已补齐可继续启动，false 表示用户暂不启动
  static Future<bool> Function(Mindustry version)? onMobileRuntimeRequired;

  /// 未隔离版本触碰共享默认存档升级 / 降级 / 无法隔离风险时，由 UI 层弹出确认框
  static Future<SharedDataDirPromptResult> Function(
    Mindustry version,
    SharedDataDirDecision decision,
  )?
  onSharedDataDirPrompt;

  static Future<void> launch(
    Mindustry version, {
    bool serviceOwned = false,
  }) async {
    if (Platform.isAndroid &&
        !version.usesAndroidWrapper &&
        !BridgeInstaller.isRuntimeReady()) {
      addLog(
        .warning,
        '启动被拦：Android 运行环境未就绪，需先补充安装',
        tag: 'Launch',
      );
      final handler = onMobileRuntimeRequired;
      if (handler != null) {
        final readyNow = await handler(version);
        if (!readyNow || !BridgeInstaller.isRuntimeReady()) return;
      } else {
        AppFeedback.notify(
          tone: FeedbackTone.warning,
          icon: FeedbackIcon.warning,
          title: AppL10n.current.bridgeInstTitle,
          content: AppL10n.current.bridgeInstRequiredForLaunch,
          duration: const Duration(seconds: 6),
        );
        return;
      }
    }
    final reason = blockReason(version);
    if (reason != GameLaunchBlock.none) {
      _notifyBlocked(reason);
      return;
    }
    // 跨进程：服务可能正在同步/启动同一个版本，UI 看到 session 就不能再拉一局
    if (!serviceOwned && !Platform.isAndroid) {
      final active = await GameSessionStore.active();
      if (active.any(
        (session) => session.versionId == version.id && session.isActive,
      )) {
        addLog(
          .info,
          '启动被拦：服务正在处理这个版本 [${version.tag}]',
          tag: 'Launch',
        );
        _notifyBlocked(GameLaunchBlock.anotherGameRunning);
        return;
      }
    }
    final sharedDecision = serviceOwned
        ? null
        : SharedDataDirGuard.evaluate(version);
    if (sharedDecision != null) {
      final handler = onSharedDataDirPrompt;
      if (handler == null) {
        addLog(
          .warning,
          '无界面模式下拦截 [${version.tag}] 共享目录风险启动（${sharedDecision.kind}）',
          tag: 'Launch',
        );
        AppFeedback.notify(
          tone: FeedbackTone.warning,
          icon: FeedbackIcon.warning,
          title: '需要确认共享存档版本',
          content: '请回到启动器主界面启动「${version.tag}」，确认共享存档兼容性后再继续',
          duration: const Duration(seconds: 8),
        );
        return;
      }
      final choice = await handler(version, sharedDecision);
      switch (choice) {
        case SharedDataDirPromptResult.cancel:
          addLog(
            .info,
            '用户取消了 [${version.tag}] 启动（${sharedDecision.kind}）',
            tag: 'Launch',
          );
          return;
        case SharedDataDirPromptResult.isolateAndLaunch:
          version.isolation = true;
          config.save();
          addLog(
            .info,
            '已为 [${version.tag}] 开启版本隔离并启动，数据目录：${version.dataPath}',
            tag: 'Launch',
          );
        case SharedDataDirPromptResult.launchAsIs:
          break;
      }
    }
    (debugLaunchOverride ?? _addLaunchTask)(version);
  }

  static void _addLaunchTask(Mindustry version) =>
      addTask(LaunchMindustryTask(version));

  static void _notifyBlocked(GameLaunchBlock reason) {
    switch (reason) {
      case GameLaunchBlock.none:
        return;
      case GameLaunchBlock.anotherGameRunning:
        addLog(.info, '已有游戏在运行，不再启动新实例', tag: 'Launch');
        AppFeedback.notify(
          icon: FeedbackIcon.info,
          title: '游戏已在运行',
          content: '同一时间只能开一个游戏；想同时开多个，可在设置的高级选项里打开「多游戏运行」',
          duration: const Duration(seconds: 8),
        );
      case GameLaunchBlock.converting:
        addLog(.info, '实例正在更新或转换游戏版本，暂不可启动', tag: 'Launch');
        AppFeedback.notify(
          icon: FeedbackIcon.info,
          title: '实例正在更新中',
          content: '该实例正在更新或转换游戏版本，请等待任务完成后再启动',
          duration: const Duration(seconds: 6),
        );
      case GameLaunchBlock.sameDataPath:
        addLog(.info, '这个版本与正在跑的游戏共用数据目录，不再启动', tag: 'Launch');
        AppFeedback.notify(
          icon: FeedbackIcon.info,
          title: '两个游戏不能共用一份存档',
          content: '这个版本与正在运行的版本用的是同一个数据目录；先退出那个游戏，或给这个版本打开隔离数据目录',
          duration: const Duration(seconds: 8),
        );
    }
  }

  @visibleForTesting
  static List<Mindustry> Function()? debugManagedOverride;

  @visibleForTesting
  static void Function(Mindustry version)? debugLaunchOverride;
}
