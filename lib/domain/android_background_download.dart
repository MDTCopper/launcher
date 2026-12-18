import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/host_annotations.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

typedef DownloadNotificationUpdater = Future<void> Function(
  String title,
  String subtitle,
  int progressPermille,
);

typedef DownloadNotificationStopper = Future<void> Function(
  String? summaryTitle,
  String? summaryText,
);

/// Android 后台下载保活与通知同步器
///
/// 只要有 [Task.keepsAliveInBackground] 且处于 [TaskStatus.process] 的任务，
/// 就维持 Android `dataSync` 前台服务与进度通知；全部结束时自动撤掉常驻通知。
class AndroidBackgroundDownload {
  static final AndroidBackgroundDownload instance =
      AndroidBackgroundDownload._();

  static const Duration _kUpdateThrottle = Duration(milliseconds: 450);

  AndroidBackgroundDownload._({
    DownloadNotificationUpdater? onUpdate,
    DownloadNotificationStopper? onStop,
    Future<void> Function()? onRequestPermission,
    DateTime Function()? now,
    bool? enabledOverride,
  }) : _onUpdate = onUpdate ?? AndroidCall.updateDownloadNotification,
       _onStop = onStop ?? AndroidCall.stopDownloadNotification,
       _onRequestPermission = onRequestPermission ?? _defaultRequestPermission,
       _now = now ?? DateTime.now,
       _enabledOverride = enabledOverride;

  @visibleForTesting
  factory AndroidBackgroundDownload.forTest({
    required DownloadNotificationUpdater onUpdate,
    required DownloadNotificationStopper onStop,
    Future<void> Function()? onRequestPermission,
    DateTime Function()? now,
  }) => AndroidBackgroundDownload._(
    onUpdate: onUpdate,
    onStop: onStop,
    onRequestPermission: onRequestPermission,
    now: now,
    enabledOverride: true,
  );

  final DownloadNotificationUpdater _onUpdate;
  final DownloadNotificationStopper _onStop;
  final Future<void> Function() _onRequestPermission;
  final DateTime Function() _now;
  final bool? _enabledOverride;

  bool _serviceActive = false;
  bool _permissionAsked = false;
  bool _canceledFromNotification = false;
  DateTime? _lastUpdateAt;
  final Map<String, String> _trackedTaskTitles = <String, String>{};

  bool get _enabled =>
      _enabledOverride ?? (!AppRuntime.headless && Platform.isAndroid);

  /// 通知栏点击「取消」时由宿主回调，中止全部进行中的后台下载任务
  @KotlinEvent()
  static void onDownloadNotificationCancel() {
    instance._handleNotificationCancel(taskManager.currentTasks);
  }

  @visibleForTesting
  void handleNotificationCancel(Iterable<Task> tasks) {
    _handleNotificationCancel(tasks);
  }

  void _handleNotificationCancel(Iterable<Task> tasks) {
    _canceledFromNotification = true;
    for (final task in tasks) {
      if (task.keepsAliveInBackground && task.canCancel) {
        task.cancel();
      }
    }
  }

  /// 同步当前任务快照到 Android 前台下载通知
  void sync(Iterable<Task> tasks) {
    if (!_enabled) return;

    final active = <Task>[
      for (final task in tasks)
        if (task.keepsAliveInBackground && task.status == TaskStatus.process)
          task,
    ];

    if (active.isEmpty) {
      if (!_serviceActive) return;
      _serviceActive = false;
      _lastUpdateAt = null;
      final summary = _buildFinishSummary(tasks);
      _trackedTaskTitles.clear();
      _canceledFromNotification = false;
      unawaited(_onStop(summary.$1, summary.$2));
      return;
    }

    for (final task in active) {
      _trackedTaskTitles[task.id] = task.displayTitle;
    }

    final isStart = !_serviceActive;
    final now = _now();
    if (!isStart &&
        _lastUpdateAt != null &&
        now.difference(_lastUpdateAt!) < _kUpdateThrottle) {
      return;
    }

    _serviceActive = true;
    _lastUpdateAt = now;
    if (isStart) {
      _canceledFromNotification = false;
      if (!_permissionAsked) {
        _permissionAsked = true;
        unawaited(_onRequestPermission());
      }
    }

    final snapshot = buildNotificationSnapshot(active);
    unawaited(
      _onUpdate(snapshot.title, snapshot.subtitle, snapshot.progressPermille),
    );
  }

  (String?, String?) _buildFinishSummary(Iterable<Task> tasks) {
    if (_canceledFromNotification) return (null, null);

    var completed = 0;
    var failed = 0;
    String? lastTitle;
    for (final task in tasks) {
      if (!_trackedTaskTitles.containsKey(task.id)) continue;
      lastTitle = task.displayTitle;
      if (task.status == TaskStatus.completed) {
        completed++;
      } else if (task.status == TaskStatus.failed) {
        failed++;
      }
    }

    final total = completed + failed;
    if (total == 0) return (null, null);
    if (failed == 0) {
      return (
        completed == 1 ? '下载完成：${lastTitle ?? '任务'}' : '已完成 $completed 项下载任务',
        '点击回到 Copper Launcher 查看详情',
      );
    }
    if (completed == 0) {
      return (
        failed == 1 ? '下载失败：${lastTitle ?? '任务'}' : '有 $failed 项下载任务失败',
        '点击回到 Copper Launcher 重试或查看日志',
      );
    }
    return ('下载已结束（$completed 完成，$failed 失败）', '点击回到 Copper Launcher 查看详情');
  }

  /// 生成通知标题、副标题与千分比进度（`-1` 表示不确定进度）
  @visibleForTesting
  static ({String title, String subtitle, int progressPermille})
  buildNotificationSnapshot(List<Task> active) {
    if (active.length == 1) {
      final task = active.first;
      return (
        title: task.displayTitle,
        subtitle: _singleSubtitle(task),
        progressPermille: _progressPermilleOf(task.progress),
      );
    }

    var sumProgress = 0.0;
    var measurable = 0;
    var totalSpeed = 0;
    for (final task in active) {
      final p = task.progress;
      if (p != null) {
        sumProgress += p.clamp(0.0, 1.0);
        measurable++;
      }
      final speed = task.transferProgress?.bytesPerSecond;
      if (speed != null && speed > 0) totalSpeed += speed;
    }

    final avgProgress = measurable == 0 ? null : sumProgress / measurable;
    final firstTitle = active.first.displayTitle;
    final subtitle = totalSpeed > 0
        ? '$firstTitle 等 · ${formatTransferSpeed(totalSpeed)}'
        : '$firstTitle 等 ${active.length} 项任务正在下载';

    return (
      title: '正在后台下载 · ${active.length} 项任务',
      subtitle: subtitle,
      progressPermille: _progressPermilleOf(avgProgress),
    );
  }

  static String _singleSubtitle(Task task) {
    final transfer = task.transferProgress;
    if (transfer != null) {
      final summary = formatTransferProgress(
        doneBytes: transfer.doneBytes,
        totalBytes: transfer.totalBytes,
        bytesPerSecond: transfer.bytesPerSecond,
      );
      final phase = transfer.phase;
      return (phase != null && phase.isNotEmpty) ? '$phase · $summary' : summary;
    }
    final subtitle = task.displaySubtitle;
    if (subtitle != null && subtitle.isNotEmpty) return subtitle;
    final p = task.progress;
    if (p != null) return '已完成 ${(p.clamp(0.0, 1.0) * 100).round()}%';
    return '正在下载…';
  }

  static int _progressPermilleOf(double? progress) {
    if (progress == null) return -1;
    return (progress.clamp(0.0, 1.0) * 1000).round();
  }

  static Future<void> _defaultRequestPermission() async {
    try {
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        await Permission.notification.request();
      }
    } catch (_) {}
  }

  @visibleForTesting
  void reset() {
    _serviceActive = false;
    _permissionAsked = false;
    _canceledFromNotification = false;
    _lastUpdateAt = null;
    _trackedTaskTitles.clear();
  }
}
