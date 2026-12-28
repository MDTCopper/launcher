import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/domain/apk_signature_verifier.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 下载启动器更新包
///
/// Windows 的安装版直接拉起 Setup 并退出启动器（安装器负责替换文件）；
/// 解压版与其它平台只下载，然后打开下载目录，由用户退出后自己覆盖
class LauncherUpdateTask extends Task {
  LauncherUpdateTask({required this.release, required this.asset});

  @override
  TaskIcon get displayIcon => TaskIcon.arrowUp;

  @override
  String get displayTitle => '更新启动器 ${release.tag}';

  @override
  String? get displaySubtitle => statusText ?? super.displaySubtitle;

  final LauncherRelease release;

  final LauncherAsset asset;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  /// 当前状态文案（下载中 / 正在安装...）
  String? statusText;

  /// 下载进度明细：与本体下载卡片一样显示字节数与速度
  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;

  /// 下载完的落盘路径
  String? downloadedPath;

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
        '开始下载启动器更新 ${release.tag}',
        detail: '安装包：${asset.name} | 来源：${logSafeUrl(asset.url)}',
      ),
    );
    try {
      final path = await LauncherUpdate.downloadAsset(
        asset: asset,
        cancelToken: cancelToken,
        onLog: logDownloadEvent,
        onStatus: (state) {
          totalSize = state.total;
          downloadedSize = state.downloaded;
          speed = state.speed;
          progress = state.progress;
          statusText = '正在下载 ${asset.name}';
          setTransferProgress(
            TaskTransferProgress(
              doneBytes: state.downloaded,
              totalBytes: state.total,
              bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
              phase: statusText,
            ),
          );
          updateDisplay();
        },
      );

      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          statusText = '已暂停';
        } else {
          status = TaskStatus.cancel;
          addFlowLog('已取消下载启动器更新', level: TaskFlowLogLevel.warning);
        }
        updateDisplay();
        return;
      }

      downloadedPath = path;
      addFlowLog('更新包下载并校验完成', level: TaskFlowLogLevel.success, detail: path);
      await _finishUpdate(path);
    } catch (e) {
      if (cancelToken.isCancelled) {
        status = _pausedByUser ? TaskStatus.paused : TaskStatus.cancel;
        if (_pausedByUser) statusText = '已暂停';
        updateDisplay();
        return;
      }
      final reason = CopperIO.describeError(e, cancelToken: cancelToken);
      status = TaskStatus.failed;
      statusText = '更新下载失败：$reason';
      recordTaskLog(LogEntry(LogType.error, '启动器更新下载失败', detail: reason));
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.close,
        title: '更新下载失败',
        content: reason,
        groupKey: 'launcher_update',
      );
      updateDisplay();
    }
  }

  /// 收尾：安装版拉起 Setup、解压版写覆盖脚本，两者都要退出启动器
  Future<void> _finishUpdate(String path) async {
    progress = 1.0;

    if (LauncherUpdate.shouldRunInstaller(asset)) {
      if (Platform.isWindows) {
        await windowManager.setPreventClose(false);
      }
      try {
        await LauncherUpdate.runInstaller(path);
      } catch (_) {
        if (Platform.isWindows) {
          await windowManager.setPreventClose(true);
        }
        rethrow;
      }
      statusText = '正在安装';
      status = TaskStatus.completed;
      recordTaskLog(LogEntry(LogType.success, '更新包已下载，拉起安装程序：$path'));
      feedbackNotice(
        tone: FeedbackTone.info,
        icon: FeedbackIcon.systemUpdate,
        title: '正在安装更新',
        content: '安装程序启动后启动器会退出，装完重新打开即可',
        sticky: true,
        groupKey: 'launcher_update',
      );
      updateDisplay();

      // 留一点时间让日志与通知落地，再退出（安装器随后要替换本进程的文件）
      await Future.delayed(const Duration(seconds: 1));
      await LauncherTray.instance.quitApp();
      // 兜底：窗口销毁没带走进程时也确保退出，安装器才动得了文件
      exit(0);
    }

    if (LauncherUpdate.shouldReplacePortable(asset)) {
      if (Platform.isWindows) {
        await windowManager.setPreventClose(false);
      }
      try {
        await LauncherUpdate.runPortableReplace(
          zipPath: path,
          toVersion: release.tag,
        );
      } catch (_) {
        if (Platform.isWindows) {
          await windowManager.setPreventClose(true);
        }
        rethrow;
      }
      statusText = '正在替换文件';
      status = TaskStatus.completed;
      recordTaskLog(LogEntry(LogType.success, '更新包已下载，退出后由脚本覆盖：$path'));
      feedbackNotice(
        tone: FeedbackTone.info,
        icon: FeedbackIcon.systemUpdate,
        title: '正在安装更新',
        content: '启动器会退出并重新打开，用户数据不受影响',
        sticky: true,
        groupKey: 'launcher_update',
      );
      updateDisplay();

      await Future.delayed(const Duration(seconds: 1));
      await LauncherTray.instance.quitApp();
      // 覆盖脚本在等本进程退出，这里同样兜底确保退出
      exit(0);
    }

    if (LauncherUpdate.shouldReplaceLinuxAppImage(asset) ||
        LauncherUpdate.shouldReplaceLinuxTarball(asset)) {
      statusText = '正在替换文件';
      status = TaskStatus.completed;
      recordTaskLog(LogEntry(LogType.success, '更新包已下载，退出后由脚本覆盖：$path'));
      feedbackNotice(
        tone: FeedbackTone.info,
        icon: FeedbackIcon.systemUpdate,
        title: '正在安装更新',
        content: '启动器会退出并重新打开，用户数据不受影响',
        sticky: true,
        groupKey: 'launcher_update',
      );
      updateDisplay();

      await LauncherUpdate.runLinuxReplace(asset, path);
      await Future.delayed(const Duration(seconds: 1));
      await LauncherTray.instance.quitApp();
      exit(0);
    }

    if (LauncherUpdate.shouldInstallAndroidApk(asset)) {
      statusText = '正在校验安装包签名';
      updateDisplay();
      final sigResult = await ApkSignatureVerifier.verify(path);
      if (!sigResult.isValid) {
        statusText = '签名校验未通过';
        status = TaskStatus.completed;
        recordTaskLog(
          LogEntry(
            LogType.warning,
            '更新包 APK 签名校验未通过（${sigResult.status.name}）：${sigResult.detail}',
          ),
        );
        feedbackNotice(
          tone: FeedbackTone.warning,
          icon: FeedbackIcon.warning,
          title: 'APK 签名校验未通过',
          content:
              '「${p.basename(path)}」${sigResult.userSummary}，建议重新从官方发布页下载。如确认来源可信，可手动继续安装。',
          sticky: true,
          groupKey: 'launcher_update',
          action: FeedbackAction(
            label: '仍然安装',
            onTap: () => unawaited(_retryAndroidApkInstall(path)),
          ),
        );
        updateDisplay();
        return;
      }

      statusText = '正在拉起安装器';
      status = TaskStatus.completed;
      recordTaskLog(LogEntry(LogType.success, '更新包已下载并通过签名校验，准备拉起系统安装器：$path'));
      final canInstall = await LauncherUpdate.canRequestAndroidPackageInstalls();
      if (!canInstall) {
        recordTaskLog(
          LogEntry(LogType.warning, '缺少「安装未知应用」权限，先引导前往系统设置授权'),
        );
        await LauncherUpdate.openAndroidUnknownAppSourcesSettings();
        feedbackNotice(
          tone: FeedbackTone.warning,
          icon: FeedbackIcon.systemUpdate,
          title: '需要授权安装未知应用',
          content: '请在系统设置允许安装未知应用后返回点击下方按钮继续安装：${p.basename(path)}',
          sticky: true,
          groupKey: 'launcher_update',
          action: FeedbackAction(
            label: '重新安装',
            onTap: () => unawaited(_retryAndroidApkInstall(path)),
          ),
        );
        updateDisplay();
        return;
      }

      final result = await LauncherUpdate.installAndroidApk(path);
      final launched = result.type == ResultType.done;
      if (!launched) {
        recordTaskLog(
          LogEntry(
            LogType.warning,
            '拉起系统安装器未完成（${result.type.name}）：${result.message}',
          ),
        );
      }
      final (title, content, actionLabel) = switch (result.type) {
        ResultType.done => (
          '更新包已就绪',
          '已打开系统安装界面，按提示完成覆盖安装即可',
          '重新安装',
        ),
        ResultType.permissionDenied => (
          '需要授权安装未知应用',
          '请允许安装未知应用后点击下方按钮重新安装：${p.basename(path)}',
          '前往授权',
        ),
        ResultType.fileNotFound => (
          '更新包文件缺失',
          '未能找到已下载的安装包：${p.basename(path)}，请重新下载更新',
          '重新安装',
        ),
        ResultType.noAppToOpen => (
          '未找到系统安装器',
          '当前设备没有可用的 APK 安装程序：${p.basename(path)}',
          '重新安装',
        ),
        ResultType.error => (
          '无法拉起系统安装器',
          '打开安装包失败（${result.message}）：${p.basename(path)}',
          '重新安装',
        ),
      };
      feedbackNotice(
        tone: launched ? FeedbackTone.info : FeedbackTone.warning,
        icon: FeedbackIcon.systemUpdate,
        title: title,
        content: content,
        sticky: true,
        groupKey: 'launcher_update',
        action: FeedbackAction(
          label: actionLabel,
          onTap: () => unawaited(_retryAndroidApkInstall(path)),
        ),
      );
      updateDisplay();
      return;
    }

    status = TaskStatus.completed;
    recordTaskLog(LogEntry(LogType.success, '更新包已下载：$path'));
    feedbackNotice(
      tone: FeedbackTone.info,
      icon: FeedbackIcon.folder,
      title: '更新包已下载',
      content: '退出启动器后用它覆盖当前版本：${p.basename(path)}',
      sticky: true,
      groupKey: 'launcher_update',
      action: FeedbackAction(
        label: '打开目录',
        onTap: () =>
            unawaited(PathSelector.openFolder(LauncherUpdate.downloadDir.path)),
      ),
    );
    updateDisplay();
    await PathSelector.openFolder(LauncherUpdate.downloadDir.path);
  }

  Future<void> _retryAndroidApkInstall(String path) async {
    final canInstall = await LauncherUpdate.canRequestAndroidPackageInstalls();
    if (!canInstall) {
      await LauncherUpdate.openAndroidUnknownAppSourcesSettings();
      return;
    }
    await LauncherUpdate.installAndroidApk(path);
  }
}
