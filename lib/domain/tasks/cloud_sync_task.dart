import 'dart:async';

import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 同步方向（决定卡片标题与图标）
enum CloudSyncDirection { upload, download }

/// 云任务里的一项（恢复本身 / 装游戏本体 / 补一个模组）
///
/// [weight] 决定它在**总体进度**里占多重：游戏本体远大于单个模组
class CloudTaskItem {
  CloudTaskItem({required this.title, this.weight = 1});

  final String title;
  final double weight;

  double progress = 0;
  bool done = false;
  bool failed = false;
}

/// 一次云存档自动同步（退出后上传 / 启动前恢复）的任务卡片
///
/// 退出后上传时启动器可能已在收尾，托盘与任务抽屉里看不到进度，
/// 玩家只能猜传完没有；挂成任务后抽屉与托盘都有进度，还能当场取消
///
/// 图标与标题由本卡自己画（覆写 [displayIcon] / [displayTitle]）
class CloudSyncTask extends Task {
  CloudSyncTask({
    required this.direction,
    required this.versionTag,
    required this.onRun,
    this.idOverride,
  });

  final CloudSyncDirection direction;
  final String versionTag;

  /// 手动触发时给一个不同的 id：自动同步与手动上传可能同时存在，别互相顶掉卡片
  final String? idOverride;

  /// 真正跑那件事；返回一句给人看的结果（如「已上传 2.3 MB」）
  final Future<String> Function(CloudSyncTask task) onRun;

  /// 由任务自己持有：调用方把它传给云存档接口，卡片上的 ✕ 就能中途取消
  final CancelToken cancelToken = CancelToken();

  final Completer<void> _done = Completer<void>();

  String _phase = '准备中…';
  int _doneBytes = 0;
  int _totalBytes = 0;
  String? _result;

  /// 这张卡里的队列（恢复 / 装本体 / 补模组），卡片上最多列 5 条
  final List<CloudTaskItem> items = [];

  /// 换一批队列项；总体进度按 [CloudTaskItem.weight] 加权
  void setQueue(List<CloudTaskItem> queue) {
    items
      ..clear()
      ..addAll(queue);
    _recomputeOverall();
    updateDisplay();
  }

  void addQueueItem(CloudTaskItem item) {
    items.add(item);
    _recomputeOverall();
    updateDisplay();
  }

  /// 拿掉一项（用户放弃补全时把占位项撤掉，总体进度回到已完成的比例）
  void removeQueueItem(CloudTaskItem item) {
    items.remove(item);
    _recomputeOverall();
    updateDisplay();
  }

  /// 更新一项的进度 / 状态；总体进度跟着重算
  void updateQueueItem(
    CloudTaskItem item, {
    double? progress,
    bool? done,
    bool? failed,
  }) {
    if (progress != null) item.progress = progress.clamp(0.0, 1.0);
    if (done != null) {
      item.done = done;
      if (done) item.progress = 1;
    }
    if (failed != null) item.failed = failed;
    _recomputeOverall();
    updateDisplay();
  }

  /// 把下载任务挂成子任务，并把它的进度 / 结果写到队列项上
  ///
  /// 挂上之后：它不进任务抽屉、不发用户通知（`Task.notice` 只落日志）、主卡 ✕ 会级联取消它
  void bindQueueSubTask(CloudTaskItem item, Task subtask) {
    attachSubTask(subtask);
    void sync() {
      if (subtask.status == TaskStatus.completed) {
        updateQueueItem(item, progress: 1, done: true);
      } else if (subtask.status == TaskStatus.failed) {
        updateQueueItem(item, failed: true);
      } else if (subtask.progress != null) {
        updateQueueItem(item, progress: subtask.progress);
      }
    }

    subtask.addListener(sync);
  }

  void _recomputeOverall() {
    if (items.isEmpty) return;
    final totalWeight = items.fold<double>(0, (sum, item) => sum + item.weight);
    if (totalWeight <= 0) return;
    final weighted = items.fold<double>(
      0,
      (sum, item) => sum + item.weight * item.progress,
    );
    progress = (weighted / totalWeight).clamp(0.0, 1.0);
  }

  /// 登录态没了（登出 / 换号）就取消这张卡：同步不该在别人的账号下继续写盘 / 上传
  ///
  /// 任务收尾时自动摘掉监听，调用方不用管
  void cancelWhenLoggedOut() {
    if (_accountListener != null) return;
    void listener() {
      if (!AccountManager.instance.isLoggedIn && !cancelToken.isCancelled) {
        cancel();
      }
    }

    _accountListener = listener;
    AccountManager.instance.snapshot.addListener(listener);
    unawaited(
      done.whenComplete(() {
        final watcher = _accountListener;
        if (watcher == null) return;
        AccountManager.instance.snapshot.removeListener(watcher);
        _accountListener = null;
      }),
    );
  }

  VoidCallback? _accountListener;

  /// 失败时的原始异常：调用方据此**保留原来的分类处理**（比如冲突要单独弹一条）
  Object? error;

  /// 跑完（成功 / 失败 / 取消都会完成）——`await` 它就能拿到「同步到底结束了」
  Future<void> get done => _done.future;

  String? get result => _result;

  bool get succeeded => status == TaskStatus.completed;

  /// 同一个版本同一个方向只留一张卡（重复触发时复用，不叠一堆）
  @override
  String get id => idOverride ?? 'cloud_sync_${direction.name}_$versionTag';

  /// 阶段文字：服务端那份 `onStatus` 直接接到这里
  void setPhase(String text) {
    _phase = text;
    updateDisplay();
  }

  /// 传输进度：下载那条路把 `onProgress` 直接接到这里
  void acceptProgress(HttpDownloadState state) {
    // 队列模式下进度由每一项加权算，别让整体进度被单条覆盖
    if (items.isNotEmpty) return;
    if (state.progress > 0) {
      _doneBytes = state.downloaded;
      _totalBytes = state.total;
      progress = state.progress.clamp(0.0, 1.0);
      updateDisplay();
      return;
    }
    acceptBytes(state.downloaded, state.total);
  }

  /// 传输字节：上传那条路用的是 dio 的 `onSendProgress`
  void acceptBytes(int done, int total) {
    if (items.isNotEmpty) return;
    _doneBytes = done;
    _totalBytes = total;
    if (total > 0) progress = (done / total).clamp(0.0, 1.0);
    updateDisplay();
  }

  @override
  Future<void> runTask() async {
    try {
      _result = await onRun(this);
      progress = 1.0;
      // 用户取消后 onRun 仍可能正常收尾（例如已进入写存档），终态保持「已取消」
      if (status != TaskStatus.cancel) status = TaskStatus.completed;
    } catch (captured) {
      error = captured;
      // 用户自己按的取消：状态保持「已取消」，别改写成失败
      if (status != TaskStatus.cancel) {
        status = TaskStatus.failed;
        _result = removeNewlines('$captured');
      }
    } finally {
      if (!_done.isCompleted) _done.complete();
      updateDisplay();
    }
  }

  @override
  void cancel() {
    super.cancel();
    if (!cancelToken.isCancelled) cancelToken.cancel('用户在任务抽屉里取消了云存档同步');
    // 不在这里结束 [done]：取消只是「不再继续」，收尾（含已经开始的写盘）结束才算完，
    // 否则等 done 的一方会以为同步停了，带着半套数据去启动游戏
    updateDisplay();
  }

  @override
  String get displayTitle =>
      direction == CloudSyncDirection.upload ? '云端上传' : '云端恢复';

  @override
  IconData get displayIcon => direction == CloudSyncDirection.upload
      ? CuIcons.cloudUpload
      : CuIcons.cloudDownload;

  /// 卡片上列哪些行：未完成 / 失败的全列，已完成的不占位置；不足两条时用最近完成的补位
  List<CloudTaskItem> visibleQueueItems() {
    final unfinished = [
      for (final item in items)
        if (!item.done) item,
    ];
    if (unfinished.length >= 2) return unfinished;
    final finished = [
      for (final item in items)
        if (item.done) item,
    ];
    return [
      ...unfinished,
      ...finished.reversed.take(2 - unfinished.length),
    ];
  }

  /// 队列明细：每条各自的进度
  List<Widget> _buildQueue(BuildContext context, ThemeData theme) {
    final shown = visibleQueueItems();
    return [
      for (final item in shown)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              children: [
                Icon(
                  item.failed
                      ? CuIcons.close
                      : item.done
                      ? CuIcons.check
                      : Icons.downloading,
                  size: 14,
                  color: item.failed ? theme.colorScheme.error : null,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  '${(item.progress * 100).round()}%',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            LinearProgressIndicator(
              value: item.progress,
              minHeight: 3,
              color: item.failed ? theme.colorScheme.error : null,
            ),
          ],
        ),
    ];
  }

  @override
  Widget buildDisplayWidget(BuildContext context) {
    final theme = Theme.of(context);
    final hasBytes = _doneBytes > 0 || _totalBytes > 0;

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
              displayTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              versionTag,
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            if (statusLabel != null)
              Text(statusLabel!, style: theme.textTheme.bodySmall),
            if (canCancel)
              ReboundButton(onTap: cancel, child: const Icon(CuIcons.close)),
          ],
        ),
        LinearProgressIndicator(value: progress),
        Text(_phase, style: theme.textTheme.bodyMedium),
        if (items.isNotEmpty) ..._buildQueue(context, theme),
        if (hasBytes)
          Text(
            _totalBytes > 0
                ? '${formatBytes(_doneBytes)} / ${formatBytes(_totalBytes)}'
                : formatBytes(_doneBytes),
            style: theme.textTheme.bodySmall,
          ),
        if (_result != null) Text(_result!, style: theme.textTheme.bodySmall),
        Text(
          createTime.toString().split(' ').last.split('.').first,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
