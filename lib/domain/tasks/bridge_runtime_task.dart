import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 这次要装运行环境的哪一块
enum BridgeRuntimeTarget {
  /// 一键准备好：三件套缺什么装什么（给不懂的人用）
  all,

  /// Java 运行环境
  jre,

  /// Copper 桥
  bridge,

  /// Android 包装器（ART 直跑 .apk）
  androidWrapper,
}

extension BridgeRuntimeTargetLabel on BridgeRuntimeTarget {
  String get label => switch (this) {
    .all => '运行环境',
    .jre => 'Java 运行环境',
    .bridge => 'Copper 桥',
    .androidWrapper => 'Android 包装器',
  };
}

/// 装 / 重装 Android 桥的运行环境，走任务抽屉（进度、阶段文案、可取消）
///
/// [force] 为 true 时无条件重下（设置页各行的「重装」）；
/// 一键那档用 false —— 已经齐的就不再下，避免白白吃流量
class BridgeRuntimeTask extends Task {
  final BridgeRuntimeTarget target;
  final String? version;
  final bool force;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  /// 当前阶段文案（下载中 / 解压中 / 已就绪…）
  String? statusText;

  BridgeRuntimeTask({required this.target, this.version, this.force = false});

  @override
  TaskIcon get displayIcon => TaskIcon.cloudDownload;

  @override
  String get displayTitle {
    if (version != null && version!.isNotEmpty) {
      return '下载${target.label} ($version)';
    }
    return '${force ? '重装' : '准备'}${target.label}';
  }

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
        '开始安装${target.label}${force ? '（重装）' : ''}',
        detail: version != null && version!.isNotEmpty
            ? '目标版本：$version | 强制重装：$force'
            : '强制重装：$force',
      ),
    );

    try {
      if (target == .androidWrapper) {
        final tag = await WrapperLibrary.installWrapperJar(
          tag: version,
          force: force,
          cancelToken: cancelToken,
          onStatus: _setStatus,
          onProgress: _setProgress,
          onLog: logDownloadEvent,
        );
        recordTaskLog(LogEntry(LogType.info, 'Android 包装器版本：$tag'));
      } else {
        final abi = await BridgeInstaller.detectDeviceAbi();
        if (abi == null) {
          throw StateError('认不出这台设备的 ABI，选不了对应的 Java 运行环境');
        }
        addFlowLog('已识别设备架构：$abi');

        switch (target) {
          case .all:
            await BridgeInstaller.installRuntime(
              abi: abi,
              force: force,
              cancelToken: cancelToken,
              onStatus: _setStatus,
              onProgress: _setProgress,
              onLog: logDownloadEvent,
            );
            await WrapperLibrary.installWrapperJar(
              force: force,
              cancelToken: cancelToken,
              onStatus: _setStatus,
              onProgress: _setProgress,
              onLog: logDownloadEvent,
            );
          case .jre:
            await BridgeInstaller.installJre(
              abi: abi,
              version: version,
              force: force,
              cancelToken: cancelToken,
              onStatus: _setStatus,
              onProgress: _setProgress,
              onLog: logDownloadEvent,
            );
          case .bridge:
            final tag = await BridgeInstaller.installBridgeJar(
              tag: version,
              force: force,
              cancelToken: cancelToken,
              onStatus: _setStatus,
              onProgress: _setProgress,
              onLog: logDownloadEvent,
            );
            recordTaskLog(LogEntry(LogType.info, '桥版本：$tag'));
          case .androidWrapper:
            break;
        }
      }
    } catch (error) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          statusText = '已暂停';
        } else {
          status = TaskStatus.cancel;
          addFlowLog('已取消安装${target.label}', level: TaskFlowLogLevel.warning);
        }
        updateDisplay();
        return;
      }
      final reason = CopperIO.describeError(error, cancelToken: cancelToken);
      status = TaskStatus.failed;
      statusText = '安装失败：$reason';
      recordTaskLog(
        LogEntry(LogType.error, '${target.label}安装失败', detail: reason),
      );
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '${target.label}安装失败',
        content: reason,
        groupKey: 'bridge_runtime_err',
      );
      updateDisplay();
      return;
    }

    if (cancelToken.isCancelled) {
      status = TaskStatus.cancel;
      updateDisplay();
      return;
    }

    progress = 1;
    status = TaskStatus.completed;
    recordTaskLog(LogEntry(LogType.success, '${target.label}已就绪'));
    updateDisplay();
  }

  void _setStatus(String status) {
    if (statusText != status) {
      statusText = status;
      addFlowLog(status);
    }
    updateDisplay();
  }

  void _setProgress(HttpDownloadState state) {
    progress = state.progress;
    setTransferProgress(
      TaskTransferProgress(
        doneBytes: state.downloaded,
        totalBytes: state.total,
        bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
        phase: statusText,
      ),
    );
    updateDisplay();
  }

}
