import 'dart:async';

import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_state.dart';
import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/domain/task.dart';

/// 联机会话的任务卡片：会话在，卡片就在（抽屉里可见、可取消）
///
/// 长寿命资源（会话 / 心跳 / 中继通道）的 owner 是任务管理器而不是页面，
/// 所以切页不会让它们失控 —— 页面只是它的一个入口
/// 联机会话语义阶段（供 UI 侧按当前语言渲染）
enum MultiplayerSessionPhase { connecting, active, resuming, exited }

class MultiplayerSessionTask extends Task {
  MultiplayerSessionTask({required this.onCancel});

  /// 取消卡片时做什么（退出会话）
  final Future<void> Function() onCancel;

  Completer<void>? _done;
  String summary = '正在建立会话…';
  MultiplayerSessionPhase sessionPhase = MultiplayerSessionPhase.connecting;
  int? currentPlayers;
  int? maxPlayers;
  int heartbeatFailures = 0;
  bool proxyRunning = false;
  String? localAddress;

  /// 全程只有一个任务卡片，重复使用这个 id
  @override
  String get id => 'multiplayer_session';

  @override
  TaskIcon get displayIcon => TaskIcon.lanLink;

  @override
  String get displayTitle => '联机';

  @override
  String? get displaySubtitle => summary;

  @override
  List<TaskAction> get displayActions => status == TaskStatus.process
      ? [
          TaskAction(
            label: '前往联机页',
            kind: TaskActionKind.openOnlinePage,
            onTap: () => AppFeedback.navigate('/online'),
          ),
        ]
      : const [];

  /// 开一轮新的会话：重置完成信号与进度，由 [Task.start] 拉起
  void reset() {
    _done = Completer<void>();
    progress = null;
    status = TaskStatus.pending;
    summary = '正在建立会话…';
    sessionPhase = MultiplayerSessionPhase.connecting;
    currentPlayers = null;
    maxPlayers = null;
    heartbeatFailures = 0;
    proxyRunning = false;
    localAddress = null;
    _lastLoggedSummary = null;
    addFlowLog('重置并建立联机会话');
    updateDisplay();
  }

  /// 会话结束：卡片收尾（已完成）
  void finish() {
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    if (status == TaskStatus.process) status = TaskStatus.completed;
    updateDisplay();
  }

  String? _lastLoggedSummary;

  /// 跟着服务状态刷新卡片文字
  void updateFrom(MultiplayerState state) {
    final session = state.session;
    if (session != null) {
      sessionPhase = MultiplayerSessionPhase.active;
      currentPlayers = session.currentPlayers;
      maxPlayers = session.maxPlayers;
      heartbeatFailures = state.heartbeatFailures;
      proxyRunning = state.proxyRunning;
      localAddress = state.localAddress;
      final heartbeat = state.heartbeatFailures == 0
          ? '心跳正常'
          : '心跳异常 ${state.heartbeatFailures} 次';
      final proxy = state.proxyRunning
          ? '通道 ${state.localAddress ?? ''}'
          : '通道未启动';
      summary =
          '${session.currentPlayers}/${session.maxPlayers} 人 · $heartbeat · $proxy';
      if (_lastLoggedSummary != summary) {
        _lastLoggedSummary = summary;
        addFlowLog(
          '会话状态更新',
          level: state.heartbeatFailures > 0
              ? TaskFlowLogLevel.warning
              : TaskFlowLogLevel.info,
          detail: summary,
        );
      }
    } else if (state.waitingForSession || state.resuming) {
      sessionPhase = MultiplayerSessionPhase.resuming;
      summary = '正在恢复会话…';
      if (_lastLoggedSummary != summary) {
        _lastLoggedSummary = summary;
        addFlowLog('正在恢复联机会话', level: TaskFlowLogLevel.warning);
      }
    } else {
      // 会话没了：卡片收尾，别停在「进行中」
      sessionPhase = MultiplayerSessionPhase.exited;
      summary = '已退出房间';
      if (_lastLoggedSummary != summary) {
        _lastLoggedSummary = summary;
        addFlowLog('联机会话已退出', level: TaskFlowLogLevel.info);
      }
      finish();
      return;
    }
    updateDisplay();
  }

  @override
  Future<void> runTask() async {
    final done = _done;
    if (done == null) return;
    await done.future;
    if (status == TaskStatus.process) status = TaskStatus.completed;
    updateDisplay();
  }

  @override
  void cancel() {
    super.cancel();
    unawaited(onCancel());
    finish();
  }

}
