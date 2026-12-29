import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_api.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 从 mindustry.top 下载地图本体（`.msav`）到目标版本的数据目录
///
/// 落盘位置由 [savePath] 决定（调用方按目标版本的 `mapsPath` 拼好）；
/// [version] 只用于文案与日志——出问题时能看出"导到哪个版本去了"
class MapDownloadTask extends Task {
  MapDownloadTask({
    required this.map,
    required this.version,
    required this.savePath,
  });

  final MindustryTopMapMeta map;

  ///目标游戏版本
  final Mindustry version;

  ///地图落盘完整路径
  final String savePath;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  ///当前状态文案（下载中 / 合并分块 / 已完成…）
  String? statusText;

  @override
  TaskIcon get displayIcon => TaskIcon.image;

  @override
  String get displayTitle => '下载地图 ${map.name}';

  @override
  String? get displaySubtitle =>
      statusText ?? super.displaySubtitle ?? '目标版本 ${version.tag}';

  @override
  bool get keepsAliveInBackground => true;

  @override
  bool get canPause => status == TaskStatus.process;

  @override
  bool get canResume => status == TaskStatus.paused;

  @override
  void cancel() {
    _pausedByUser = false;
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() {
    if (status != TaskStatus.process) return;
    _pausedByUser = true;
    super.pause();
    cancelToken.cancel('paused');
  }

  @override
  void resume() {
    if (status != TaskStatus.paused) return;
    _pausedByUser = false;
    cancelToken = CancelToken();
    super.resume();
  }

  @override
  Future<void> runTask() async {
    recordTaskLog(
      LogEntry(
        LogType.info,
        '开始下载地图 [${map.name}]',
        detail: '地图 ID：${map.id} | 目标版本：${version.tag}\n保存路径：$savePath',
      ),
    );
    addLog(
      .info,
      '下载地图 [${map.name}] → [${version.tag}]：$savePath',
      tag: 'MapDownload',
    );

    try {
      await MindustryTopMapApi.download(
        id: map.id,
        savePath: savePath,
        cancelToken: cancelToken,
        onLog: logDownloadEvent,
        onStatus: (state) {
          progress = state.progress;
          statusText = _statusText(state);
          updateDisplay();
        },
      );
    } catch (error) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          statusText = '已暂停';
        } else {
          status = TaskStatus.cancel;
          recordTaskLog(LogEntry(LogType.info, '已取消下载地图 [${map.name}]'));
        }
        updateDisplay();
        return;
      }
      final reason = CopperIO.describeError(error, cancelToken: cancelToken);
      MindustryTopMapApi.logFailure(error, context: '下载');
      status = TaskStatus.failed;
      statusText = '下载失败：$reason';
      recordTaskLog(
        LogEntry(LogType.error, '地图 [${map.name}] 下载失败', detail: reason),
      );
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '地图下载失败',
        content: reason,
        groupKey: 'map_download_err',
      );
      updateDisplay();
      return;
    }

    if (cancelToken.isCancelled) {
      status = _pausedByUser ? TaskStatus.paused : TaskStatus.cancel;
      if (_pausedByUser) statusText = '已暂停';
      updateDisplay();
      return;
    }

    progress = 1;
    status = TaskStatus.completed;
    recordTaskLog(
      LogEntry(
        LogType.success,
        '地图 [${map.name}] 已下载到 [${version.tag}]',
        detail: savePath,
      ),
    );
    updateDisplay();
  }

  /// 状态行文案：分块合并 / 连接 / 进度与速率各说一句
  String _statusText(HttpDownloadState state) {
    switch (state.status) {
      case HttpDownloadStatus.connecting:
        return '正在连接…';
      case HttpDownloadStatus.merging:
        return '正在合并分块…';
      case HttpDownloadStatus.completed:
        return '已完成';
      case HttpDownloadStatus.failed:
        return '下载失败';
      case HttpDownloadStatus.cancelled:
        return '已取消';
      case HttpDownloadStatus.idle:
      case HttpDownloadStatus.downloading:
        setTransferProgress(
          TaskTransferProgress(
            doneBytes: state.downloaded,
            totalBytes: state.total,
            bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
            phase: '正在下载地图',
          ),
        );
        return formatTransferProgress(
          doneBytes: state.downloaded,
          totalBytes: state.total,
          bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
        );
    }
  }

}
