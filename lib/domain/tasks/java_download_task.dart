import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/java/java_downloader.dart';

import 'package:copper_launcher/domain/app_feedback.dart';

///Java 下载安装任务：从 Adoptium 拉 JDK，解压到 [AppPaths.java]，
///装完自动写入配置的 javas 列表。
class JavaDownloadTask extends Task {
  final int version;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  ///当前状态文案（下载中 / 解压中 / 已完成...）
  String? statusText;

  JavaDownloadTask({required this.version});

  @override
  TaskIcon get displayIcon => TaskIcon.cloudDownload;

  @override
  String get displayTitle => '下载 Java $version';

  @override
  String? get displaySubtitle => statusText ?? super.displaySubtitle;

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
        '开始下载 Java $version',
        detail: '安装目录：${AppPaths.java}',
      ),
    );

    final javaExe = await JavaDownloader.downloadAndInstall(
      version: version,
      installDirPath: AppPaths.java,
      cancelToken: cancelToken,
      onLog: logDownloadEvent,
      onDownloadState: (state) {
        setTransferProgress(
          TaskTransferProgress(
            doneBytes: state.downloaded,
            totalBytes: state.total,
            bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
            phase: state.status == HttpDownloadStatus.merging
                ? '正在合并分块…'
                : '正在下载 Java $version',
          ),
        );
      },
      onProgress: (p) {
        progress = p;
        updateDisplay();
      },
      onStatus: (s) {
        statusText = s;
        if (s.startsWith('正在解压')) {
          setTransferProgress(null);
        }
        updateDisplay();
      },
    );

    setTransferProgress(null);

    if (cancelToken.isCancelled) {
      status = _pausedByUser ? TaskStatus.paused : TaskStatus.cancel;
      updateDisplay();
      return;
    }

    if (javaExe == null) {
      status = TaskStatus.failed;
      final failureDetail = statusText ?? 'Java $version 安装失败，请检查网络后重试';
      recordTaskLog(
        LogEntry(LogType.error, 'Java $version 安装失败', detail: failureDetail),
      );
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: 'Java 下载失败',
        content: failureDetail,
        groupKey: 'java_download_err',
      );
      updateDisplay();
      return;
    }

    //写入配置的 javas 列表（路径重复则替换）：启动器自己下的 JDK 在数据根里，
    //按记录形态存相对路径；比较用解析后的路径，免得相对与老的绝对并存时重复登记
    final storedJavaPath = AppPaths.toStoredPath(javaExe);
    final javas = config.setting.launchOptions.javaOptions.javas;
    javas.removeWhere(
      (it) =>
          AppPaths.resolveStoredPath(it.path) ==
          AppPaths.resolveStoredPath(storedJavaPath),
    );
    javas.add(JavaInfo(path: storedJavaPath, version: version));
    await config.save();
    addFlowLog(
      '已将 Java $version 注册到启动器配置',
      level: TaskFlowLogLevel.info,
      detail: '配置路径：$storedJavaPath',
    );

    progress = 1.0;
    status = TaskStatus.completed;
    recordTaskLog(
      LogEntry(LogType.success, 'Java $version 安装完成', detail: javaExe),
    );
    updateDisplay();
  }

}
