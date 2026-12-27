import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/cloud/cloud_auto_sync.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// UI 完全接管的一局：**继承 [LaunchMindustryTask]**，保证任务抽屉 / 托盘 / 单实例
/// 判断都把它当普通启动任务；只是 `runTask()` 不再去起游戏，而是监听已存在的游戏进程。
class TakeoverSessionTask extends LaunchMindustryTask {
  TakeoverSessionTask(this.session, super.mindustry);

  GameSession session;

  bool _cancelled = false;
  bool _finishing = false;
  bool _finished = false;
  bool _ownershipTransferred = false;

  @override
  bool get isExiting =>
      _finishing || _finished || _ownershipTransferred || super.isExiting;

  @override
  void transferOwnership() {
    _ownershipTransferred = true;
    super.transferOwnership();
  }

  @override
  void completeHandoff({required bool transferred}) {
    _ownershipTransferred = transferred;
    super.completeHandoff(transferred: transferred);
  }

  @override
  int? get gamePid => session.gamePid;

  @override
  TaskIcon get displayIcon => TaskIcon.game;

  @override
  String get displayTitle => '游戏运行中（已接管）';

  @override
  bool get canCancel => status == TaskStatus.process && !_cancelled;

  @override
  Future<void> runTask() async {
    final pid = session.gamePid;
    addFlowLog(
      '已接管运行中的游戏会话 [${mindustry.tag}]',
      detail: '会话 ID：${session.id} | PID：${pid ?? '无'}',
    );
    if (pid == null) {
      addFlowLog('会话未记录游戏 PID，直接进入收尾', level: TaskFlowLogLevel.warning);
      await _finishRun(0);
      return;
    }
    while (true) {
      if (!GameProcessWatch.isAlive(pid)) break;
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    final playSeconds = DateTime.now().difference(session.startedAt).inSeconds;
    addFlowLog('检测到游戏进程已退出', detail: 'PID：$pid | 本次游玩 ${playSeconds}s');
    await _finishRun(playSeconds);
  }

  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final pid = session.gamePid;
    if (pid != null) {
      final killed = GameProcessWatch.kill(pid);
      addFlowLog(
        killed ? '已请求结束接管的游戏进程' : '结束接管的游戏进程失败',
        level: killed ? TaskFlowLogLevel.warning : TaskFlowLogLevel.error,
        detail: 'PID：$pid',
      );
      addLog(
        killed ? .info : .warning,
        '接管任务：结束游戏进程 $pid（${killed ? '已发出结束' : '失败'}）',
        tag: 'CloudService',
      );
    }
    updateDisplay();
  }

  /// 游戏结束：上传 → 写游玩时长 → 按快捷启动退出设置收尾
  Future<void> _finishRun(int playSeconds) async {
    if (_finishing || _finished) return;
    if (await waitHandoffDecision()) {
      addFlowLog('会话所有权已移交，跳过本地收尾');
      _finished = true;
      return;
    }
    if (_ownershipTransferred) {
      addFlowLog('会话所有权已移交，跳过本地收尾');
      _finished = true;
      return;
    }
    _finishing = true;

    session
      ..phase = 'uploading'
      ..playSeconds = playSeconds;
    await GameSessionStore.save(session);

    addFlowLog('触发游戏退出后云存档上传');
    await CloudAutoSync.afterGameExit(mindustry);
    await CloudAutoSync.waitForPending();
    addFlowLog('云存档上传处理完毕', level: TaskFlowLogLevel.success);

    final now = DateTime.now();
    mindustry.lastLaunchTime = now;
    mindustry.playTime =
        (mindustry.playTime ?? Duration.zero) + Duration(seconds: playSeconds);
    await config.save();
    addFlowLog('已保存游玩时长与启动时间', detail: '本次 ${playSeconds}s');

    session
      ..phase = 'done'
      ..completedAt = now;
    await GameSessionStore.save(session);
    await GameSessionStore.remove(session.id);

    addLog(
      .info,
      '接管任务：游戏退出，已上传并记录 [${mindustry.tag}]',
      tag: 'CloudService',
    );
    AppFeedback.notify(
      icon: FeedbackIcon.check,
      title: '已接管并收尾',
      content: '${mindustry.tag} 已退出，云存档已上传',
    );

    // 快捷方式启动的局（无主 UI 时服务接的）退出后按设置去哪
    final action = config.setting.personalizationOptions.shortcutExitAction;
    if (action == ShortcutExitAction.backToHome) {
      await LauncherTray.instance.quitApp();
    } else {
      await LauncherTray.instance.showMainWindow();
    }

    _finished = true;
    _finishing = false;
    status = TaskStatus.completed;
    progress = 1;
    updateDisplay();
  }

}
