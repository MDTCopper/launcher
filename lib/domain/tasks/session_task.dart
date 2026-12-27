import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:copper_launcher/util/io/log.dart';

/// UI 后开 / 服务还活着时，把「正在跑的那一局」显示成只读任务卡片
///
/// 这不是启动器自己拉起的任务，所以 [runTask] 是空的；状态跟着
/// `cloud-service/sessions/*.json` 走，✕ 只负责杀游戏进程，上传与收尾仍由服务做
class RemoteSessionTask extends Task {
  RemoteSessionTask(this.session) : super(id: 'remote-session-${session.id}');

  GameSession session;

  bool _stopping = false;

  @override
  TaskIcon get displayIcon => TaskIcon.gameOutlined;

  @override
  String get displayTitle => '游戏运行中';

  @override
  bool get canCancel =>
      status == TaskStatus.process && !_stopping && session.gamePid != null;

  @override
  String? get statusLabel => null;

  @override
  void cancel() {
    if (_stopping) return;
    final gamePid = session.gamePid;
    if (gamePid == null) return;
    _stopping = true;
    final killed = GameProcessWatch.kill(gamePid);
    addFlowLog(
      killed ? '已请求结束游戏进程' : '结束游戏进程失败',
      level: killed ? TaskFlowLogLevel.warning : TaskFlowLogLevel.error,
      detail: 'PID：$gamePid | 会话 ID：${session.id}',
    );
    addLog(
      killed ? .info : .warning,
      '会话卡：结束游戏进程 $gamePid（${killed ? '已发出结束' : '失败'}）',
      tag: 'CloudService',
    );
    updateDisplay();
  }

  @override
  Future<void> runTask() async {
    addFlowLog(
      '已关联后台游戏会话',
      detail: '会话 ID：${session.id} | PID：${session.gamePid ?? '未知'} | 阶段：${session.phase}',
    );
    // 只负责显示；生命周期由 GameSessionMonitor 轮询会话文件驱动
  }

  void finish() {
    status = TaskStatus.completed;
    addFlowLog('后台游戏会话已结束', level: TaskFlowLogLevel.success);
    updateDisplay();
  }

  void refresh() => updateDisplay();
}
