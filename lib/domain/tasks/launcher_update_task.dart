import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/shell/drawer/log_list.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 下载启动器更新包
///
/// Windows 的安装版直接拉起 Setup 并退出启动器（安装器负责替换文件）；
/// 解压版与其它平台只下载，然后打开下载目录，由用户退出后自己覆盖
class LauncherUpdateTask extends Task {
  LauncherUpdateTask({required this.release, required this.asset});

  final LauncherRelease release;

  final LauncherAsset asset;

  final CancelToken cancelToken = CancelToken();

  /// 当前状态文案（下载中 / 正在安装...）
  String? statusText;

  /// 下载进度明细：与本体下载卡片一样显示字节数与速度
  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;

  /// 下载完的落盘路径
  String? downloadedPath;

  @override
  void cancel() {
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() => cancel();

  @override
  Future<void> runTask() async {
    addTaskLog(LogEntry(LogType.info, '开始下载启动器更新 ${release.tag}'));
    try {
      final path = await LauncherUpdate.downloadAsset(
        asset: asset,
        cancelToken: cancelToken,
        onStatus: (state) {
          totalSize = state.total;
          downloadedSize = state.downloaded;
          speed = state.speed;
          progress = state.progress;
          statusText = '下载 ${asset.name}';
          updateDisplay();
        },
      );

      if (cancelToken.isCancelled) {
        status = TaskStatus.cancel;
        updateDisplay();
        return;
      }

      downloadedPath = path;
      await _finishUpdate(path);
    } catch (e) {
      status = TaskStatus.failed;
      addTaskLog(LogEntry(LogType.error, '启动器更新下载失败：$e'));
      feedbackNotice(
        tone: CuNoticeTone.danger,
        icon: CuIcons.close,
        title: '更新下载失败',
        content: '稍后再试，或到 release 页手动下载',
        groupKey: 'launcher_update',
      );
      updateDisplay();
    }
  }

  /// 收尾：安装版拉起 Setup、解压版写覆盖脚本，两者都要退出启动器
  Future<void> _finishUpdate(String path) async {
    progress = 1.0;

    if (Platform.isWindows) {
      await windowManager.setPreventClose(false);
    }

    if (LauncherUpdate.shouldRunInstaller(asset)) {
      statusText = '正在安装';
      status = TaskStatus.completed;
      addTaskLog(LogEntry(LogType.success, '更新包已下载，拉起安装程序：$path'));
      feedbackNotice(
        tone: CuNoticeTone.info,
        icon: Icons.system_update_alt,
        title: '正在安装更新',
        content: '安装程序启动后启动器会退出，装完重新打开即可',
        sticky: true,
        groupKey: 'launcher_update',
      );
      updateDisplay();

      await LauncherUpdate.runInstaller(path);
      // 留一点时间让日志与通知落地，再退出（安装器随后要替换本进程的文件）
      await Future.delayed(const Duration(seconds: 1));
      await LauncherTray.instance.quitApp();
      // 兜底：窗口销毁没带走进程时也确保退出，安装器才动得了文件
      exit(0);
    }

    if (LauncherUpdate.shouldReplacePortable(asset)) {
      statusText = '正在替换文件';
      status = TaskStatus.completed;
      addTaskLog(LogEntry(LogType.success, '更新包已下载，退出后由脚本覆盖：$path'));
      feedbackNotice(
        tone: CuNoticeTone.info,
        icon: Icons.system_update_alt,
        title: '正在安装更新',
        content: '启动器会退出并重新打开，用户数据不受影响',
        sticky: true,
        groupKey: 'launcher_update',
      );
      updateDisplay();

      await LauncherUpdate.runPortableReplace(
        zipPath: path,
        toVersion: release.tag,
      );
      await Future.delayed(const Duration(seconds: 1));
      await LauncherTray.instance.quitApp();
      // 覆盖脚本在等本进程退出，这里同样兜底确保退出
      exit(0);
    }

    status = TaskStatus.completed;
    addTaskLog(LogEntry(LogType.success, '更新包已下载：$path'));
    feedbackNotice(
      tone: CuNoticeTone.info,
      icon: CuIcons.folder,
      title: '更新包已下载',
      content: '退出启动器后用它覆盖当前版本：${p.basename(path)}',
      sticky: true,
      groupKey: 'launcher_update',
      action: CuNoticeAction(
        label: '打开目录',
        onTap: () =>
            unawaited(PathSelector.openFolder(LauncherUpdate.downloadDir.path)),
      ),
    );
    updateDisplay();
    await PathSelector.openFolder(LauncherUpdate.downloadDir.path);
  }

  /// 已下载 / 总量 · 速度（总量拿不到时只报已下载与速度）
  String _downloadDetailText() {
    final downloaded = formatBytes(downloadedSize);
    final speedText = formatBytes(speed.round());
    if (totalSize <= 0) return '$downloaded · $speedText/s';
    return '$downloaded / ${formatBytes(totalSize)} · $speedText/s';
  }

  @override
  Widget buildDisplayWidget(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(displayIcon, size: 32),
            const SizedBox(width: 4),
            Text(
              '更新启动器',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.secondary,
              ),
            ),
            const Expanded(child: SizedBox()),
            if (statusLabel != null)
              Text(statusLabel!, style: theme.textTheme.bodySmall),
            if (canCancel)
              ReboundButton(onTap: cancel, child: const Icon(CuIcons.close)),
          ],
        ),
        LinearProgressIndicator(value: progress),
        if (statusText != null)
          Text(statusText!, style: theme.textTheme.bodySmall)
        else if (progress != null)
          Text(formatProgress(), style: theme.textTheme.bodySmall),
        if (totalSize > 0 || downloadedSize > 0)
          Text(_downloadDetailText(), style: theme.textTheme.bodySmall),
        Text(
          createTime.toString().split(' ').last.split('.').first,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
