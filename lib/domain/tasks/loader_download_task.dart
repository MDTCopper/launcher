import 'dart:async';

import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 只下加载器（不碰游戏本体）的任务
///
/// 用在两处：① 用户只是往加载器库里加一个版本（选好远程版本之后）
/// ② 建 loader 变体时 loader 还没下 —— 变体弹窗**先开**，用户在填名字与继承的时候
/// 它在后台下；点「创建」时若还没下完，`createVersionVariant` 会等 [done]
///
/// 「下载游戏时顺带下 loader」不走它：那条路把 loader 并进本体下载任务
/// （见 `MindustryDownloadTask._resolveLoader`），进度与失败都在同一个任务里
class LoaderDownloadTask extends Task {
  LoaderDownloadTask({
    required this.tag,
    required this.url,
    this.force = false,
    this.afterDownload,
    @visibleForTesting this.downloader,
  }) {
    // 没人 await done 时（比如用户把变体弹窗取消了），别让失败冒成未捕获异常
    _done.future.ignore();
  }

  @override
  TaskIcon get displayIcon => TaskIcon.cloudDownload;

  @override
  String get displayTitle => '下载加载器 $tag';

  @override
  String? get displaySubtitle => statusText ?? super.displaySubtitle;

  final Completer<String> _done = Completer<String>();

  /// 任务**结束**才完成的 future：成功给库内路径，失败 / 取消抛异常
  ///
  /// 「换启动器新建」用它：弹窗先开，点「创建」时若还没下完就 await 它
  Future<String> get done => _done.future;

  /// 要下的 loader 版本号（`loader-<tag>.jar`）
  final String tag;

  final String url;

  /// 是否强制重新下载并覆盖同版本文件
  final bool force;

  /// 下完之后的收尾（把 loader 指给版本 / 建变体）；它抛异常算任务失败
  final Future<void> Function(String loaderPath)? afterDownload;

  /// 用例注入假的下载实现；正常走 [LoaderLibrary.downloadDesktop]
  final Future<String> Function(
    CancelToken cancelToken,
    HttpStatusCallback onStatus,
  )?
  downloader;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  /// 当前状态文案（只有失败时用；下载中的信息看 [lastState]）
  String? statusText;

  /// 最近一次下载状态：总大小 / 已下载 / 速度都从它取（显示具体进度用）
  HttpDownloadState? lastState;

  /// 下完的 loader 路径
  String? loaderPath;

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
        '开始下载加载器 $tag',
        detail: '来源：${logSafeUrl(url)} | 强制重下：$force',
      ),
    );
    addLog(.info, '下载加载器 [$tag]：${logSafeUrl(url)}', tag: 'Loader');

    try {
      final download = downloader;
      final path = download == null
          ? await LoaderLibrary.downloadDesktop(
              tag: tag,
              url: url,
              force: force,
              cancelToken: cancelToken,
              onStatus: _onDownloadStatus,
              onLog: logDownloadEvent,
            )
          : await download(cancelToken, _onDownloadStatus);

      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          statusText = '已暂停';
        } else {
          status = TaskStatus.cancel;
          addFlowLog('已取消下载加载器 $tag', level: TaskFlowLogLevel.warning);
          _finishDoneError(StateError('已取消下载加载器 $tag'));
        }
        updateDisplay();
        return;
      }

      loaderPath = path;
      if (afterDownload != null) {
        addFlowLog('执行加载器后续配置', detail: path);
      }
      // 收尾（建变体之类）失败也算这个任务失败：loader 下好了但没落地，
      // 用户看到的应当是"这事没成"
      await afterDownload?.call(path);

      progress = 1.0;
      status = TaskStatus.completed;
      _finishDone(path);
      recordTaskLog(LogEntry(LogType.success, '加载器 $tag 已就位', detail: path));
      addLog(.info, '加载器已就位：$path', tag: 'Loader');
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          statusText = '已暂停';
        } else {
          status = TaskStatus.cancel;
          _finishDoneError(e);
        }
        return;
      }
      final reason = CopperIO.describeError(e, cancelToken: cancelToken);
      status = TaskStatus.failed;
      statusText = '下载失败：$reason';
      _finishDoneError(e);
      recordTaskLog(LogEntry(LogType.error, '加载器 $tag 下载失败', detail: reason));
      addLog(.error, '加载器下载失败：$e', tag: 'Loader');
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.close,
        title: '加载器下载失败',
        content: 'Copper Loader $tag 下载失败：$reason',
        groupKey: 'loader_download_err',
      );
    } finally {
      updateDisplay();
    }
  }

  /// 下载状态回填：进度条与「已下载/总大小 + 速度」都从它来
  void _onDownloadStatus(HttpDownloadState state) {
    lastState = state;
    progress = state.progress;
    setTransferProgress(
      TaskTransferProgress(
        doneBytes: state.downloaded,
        totalBytes: state.total,
        bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
        phase: '正在下载加载器 $tag',
      ),
    );
    updateDisplay();
  }

  void _finishDone(String path) {
    if (!_done.isCompleted) _done.complete(path);
  }

  void _finishDoneError(Object error) {
    if (!_done.isCompleted) _done.completeError(error);
  }

}
