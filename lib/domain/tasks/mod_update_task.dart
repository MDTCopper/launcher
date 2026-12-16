import 'dart:async';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/domain/update/update_models.dart';
import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/shell/drawer/log_list.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 模组更新任务汇总结果
class ModUpdateSummary {
  const ModUpdateSummary({
    required this.total,
    required this.checkedCount,
    required this.updatedCount,
    required this.upToDateCount,
    required this.failedCount,
    this.failedMods = const [],
    this.cancelled = false,
    this.error,
  });

  /// 提交检查的模组总数
  final int total;

  /// 在官方索引中匹配并完成版本比对的数量
  final int checkedCount;

  /// 成功原子更新的模组数
  final int updatedCount;

  /// 已是最新或无兼容新版而跳过的数量
  final int upToDateCount;

  /// 更新失败的数量
  final int failedCount;

  /// 更新失败的模组名称列表
  final List<String> failedMods;

  /// 是否被用户取消
  final bool cancelled;

  /// 检索阶段整体失败的错误信息
  final String? error;
}

typedef ModUpdateChecker =
    Future<ModUpdateCheck> Function({
      required Mindustry gameVersion,
      required List<InstalledModFile> targets,
      required CancelToken cancelToken,
      void Function(int done, int total)? onProgress,
    });

typedef ModUpdateApplier =
    Future<ModInstallOutcome> Function({
      required Mindustry gameVersion,
      required ModUpdate update,
      required CancelToken cancelToken,
      HttpStatusCallback? onStatus,
    });

typedef ModUpdateWriteWrapper =
    Future<void> Function(Future<void> Function() action);

/// 批量模组更新任务
///
/// 先刷新官方数据索引并重检所选模组（含先前未检查或判定不可更新的模组）在当前游戏版本下
/// 的最新兼容版本，随后逐个原子替换并保持原启用/禁用状态，跳过最新/不匹配条目并隔离单条失败。
class ModUpdateTask extends Task {
  ModUpdateTask({
    required this.gameVersion,
    required this.targets,
    this.displayNames = const {},
    ModUpdateChecker? checker,
    ModUpdateApplier? applier,
    this.wrapFileWrite,
    this.onFinished,
    super.createTime,
    super.id,
  }) : _checker = checker ?? _defaultChecker,
       _applier = applier ?? _defaultApplier;

  final Mindustry gameVersion;

  /// 待复查并更新的已装模组列表
  final List<InstalledModFile> targets;

  /// 可选展示名映射（`internalName -> 显示名`），用于日志与状态文案
  final Map<String, String> displayNames;

  /// 可选写操作包装（用于配合 `ModDirectoryWatcher.runSuppressed` 抑制冗余重扫）
  final ModUpdateWriteWrapper? wrapFileWrite;

  /// 任务结束回调（无论完成、失败还是取消都会触发一次）
  final FutureOr<void> Function(ModUpdateSummary summary)? onFinished;

  final ModUpdateChecker _checker;
  final ModUpdateApplier _applier;

  final CancelToken cancelToken = CancelToken();

  String? statusText;
  ModUpdateSummary? _summary;

  ModUpdateSummary? get summary => _summary;

  @override
  IconData get displayIcon => CuIcons.arrowUp;

  @override
  String get displayTitle => targets.length == 1
      ? '更新模组 [${_nameOf(targets.first)}]'
      : '更新模组 (${targets.length})';

  @override
  void cancel() {
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() => cancel();

  String _nameOf(InstalledModFile mod, {String? fallback}) {
    final mapped = displayNames[mod.internalName]?.trim();
    if (mapped != null && mapped.isNotEmpty) return mapped;
    if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();
    return mod.internalName;
  }

  static Future<ModUpdateCheck> _defaultChecker({
    required Mindustry gameVersion,
    required List<InstalledModFile> targets,
    required CancelToken cancelToken,
    void Function(int done, int total)? onProgress,
  }) async {
    final index = await DataIndexClient.loadModIndex(
      community: false,
      refresh: true,
      full: true,
    );
    if (cancelToken.isCancelled) return const ModUpdateCheck();
    if (index == null) {
      return const ModUpdateCheck(error: '官方模组索引拉取失败');
    }
    return ModUpdateService.checkInIndex(
      index: index,
      gameVersion: gameVersion.gameVersionString,
      installedMods: targets,
      refresh: true,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
  }

  static Future<ModInstallOutcome> _defaultApplier({
    required Mindustry gameVersion,
    required ModUpdate update,
    required CancelToken cancelToken,
    HttpStatusCallback? onStatus,
  }) => ModUpdateService.apply(
    gameVersion: gameVersion,
    update: update,
    cancelToken: cancelToken,
    onStatus: onStatus,
  );

  bool get _isCancelled =>
      cancelToken.isCancelled || status == TaskStatus.cancel;

  Future<void> _finishWith(ModUpdateSummary result) async {
    _summary = result;
    await onFinished?.call(result);
    updateDisplay();
  }

  @override
  Future<void> runTask() async {
    if (targets.isEmpty) {
      progress = 1;
      status = TaskStatus.completed;
      statusText = '没有可检查的模组';
      await _finishWith(
        const ModUpdateSummary(
          total: 0,
          checkedCount: 0,
          updatedCount: 0,
          upToDateCount: 0,
          failedCount: 0,
        ),
      );
      return;
    }

    progress = 0;
    statusText = '正在检索最新兼容版本…';
    addTaskLog(
      LogEntry(LogType.info, '开始检查 ${targets.length} 个模组的最新版本'),
    );
    updateDisplay();

    late final ModUpdateCheck check;
    try {
      check = await _checker(
        gameVersion: gameVersion,
        targets: targets,
        cancelToken: cancelToken,
        onProgress: (done, total) {
          if (_isCancelled) return;
          progress = total > 0 ? (done / total).clamp(0.0, 1.0) * 0.2 : 0.2;
          updateDisplay();
        },
      );
    } catch (error) {
      if (_isCancelled) {
        status = TaskStatus.cancel;
        statusText = '已取消';
        addTaskLog(LogEntry(LogType.info, '已取消模组更新'));
        await _finishWith(
          ModUpdateSummary(
            total: targets.length,
            checkedCount: 0,
            updatedCount: 0,
            upToDateCount: 0,
            failedCount: 0,
            cancelled: true,
          ),
        );
        return;
      }
      status = TaskStatus.failed;
      statusText = '版本检索失败';
      addTaskLog(LogEntry(LogType.error, '模组更新检索失败：$error'));
      addLog(.error, '模组更新检索失败：$error', tag: 'ModUpdate');
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '模组更新失败',
        content: '检索模组版本时出错',
        groupKey: 'mod_update_err',
      );
      await _finishWith(
        ModUpdateSummary(
          total: targets.length,
          checkedCount: 0,
          updatedCount: 0,
          upToDateCount: 0,
          failedCount: targets.length,
          error: '$error',
        ),
      );
      return;
    }

    if (_isCancelled) {
      status = TaskStatus.cancel;
      statusText = '已取消';
      addTaskLog(LogEntry(LogType.info, '已取消模组更新'));
      await _finishWith(
        ModUpdateSummary(
          total: targets.length,
          checkedCount: check.checkedCount,
          updatedCount: 0,
          upToDateCount: 0,
          failedCount: 0,
          cancelled: true,
        ),
      );
      return;
    }

    if (check.error != null) {
      status = TaskStatus.failed;
      statusText = check.error;
      addTaskLog(LogEntry(LogType.error, check.error!));
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '模组更新失败',
        content: check.error,
        groupKey: 'mod_update_err',
      );
      await _finishWith(
        ModUpdateSummary(
          total: targets.length,
          checkedCount: check.checkedCount,
          updatedCount: 0,
          upToDateCount: 0,
          failedCount: targets.length,
          error: check.error,
        ),
      );
      return;
    }

    final updatable = [
      for (final item in check.mods)
        if (item.hasUpdate) item,
    ];
    final upToDateCount = (targets.length - updatable.length).clamp(
      0,
      targets.length,
    );

    if (updatable.isEmpty) {
      progress = 1;
      status = TaskStatus.completed;
      statusText = '所选模组均已为最新';
      addTaskLog(
        LogEntry(
          LogType.info,
          '模组更新完成：共检查 ${targets.length} 个，均已为最新或暂无兼容新版',
        ),
      );
      await _finishWith(
        ModUpdateSummary(
          total: targets.length,
          checkedCount: check.checkedCount,
          updatedCount: 0,
          upToDateCount: upToDateCount,
          failedCount: 0,
        ),
      );
      return;
    }

    var updatedCount = 0;
    var failedCount = 0;
    final failedMods = <String>[];

    for (var i = 0; i < updatable.length; i++) {
      if (_isCancelled) break;

      final item = updatable[i];
      final modName = _nameOf(item.installed, fallback: item.name);
      statusText = '正在更新 $modName (${i + 1}/${updatable.length})';
      progress = 0.2 + 0.8 * (i / updatable.length);
      updateDisplay();

      try {
        Future<void> runApply() async {
          await _applier(
            gameVersion: gameVersion,
            update: item,
            cancelToken: cancelToken,
            onStatus: (dlState) {
              if (_isCancelled) return;
              final itemFrac = dlState.total > 0
                  ? dlState.progress.clamp(0.0, 1.0)
                  : 0.0;
              progress = 0.2 + 0.8 * ((i + itemFrac) / updatable.length);
              updateDisplay();
            },
          );
        }

        if (wrapFileWrite != null) {
          await wrapFileWrite!(runApply);
        } else {
          await runApply();
        }

        if (_isCancelled) break;
        updatedCount++;
        addTaskLog(
          LogEntry(LogType.success, '已更新 [$modName] → ${item.latestVersion}'),
        );
      } catch (error) {
        if (_isCancelled) break;
        failedCount++;
        failedMods.add(modName);
        addTaskLog(LogEntry(LogType.error, '更新 [$modName] 失败：$error'));
        addLog(.error, '更新模组 [$modName] 失败：$error', tag: 'ModUpdate');
      }

      progress = 0.2 + 0.8 * ((i + 1) / updatable.length);
      updateDisplay();
    }

    if (_isCancelled) {
      status = TaskStatus.cancel;
      statusText = updatedCount > 0 ? '已取消（已更新 $updatedCount 个）' : '已取消';
      addTaskLog(LogEntry(LogType.info, '已取消模组更新'));
      await _finishWith(
        ModUpdateSummary(
          total: targets.length,
          checkedCount: check.checkedCount,
          updatedCount: updatedCount,
          upToDateCount: upToDateCount,
          failedCount: failedCount,
          failedMods: List.unmodifiable(failedMods),
          cancelled: true,
        ),
      );
      return;
    }

    progress = 1;
    status = (failedCount > 0 && updatedCount == 0)
        ? TaskStatus.failed
        : TaskStatus.completed;
    final parts = <String>[
      if (updatedCount > 0) '已更新 $updatedCount 个',
      if (upToDateCount > 0) '跳过 $upToDateCount 个最新/不匹配',
      if (failedCount > 0) '失败 $failedCount 个',
    ];
    statusText = parts.join('，');
    addTaskLog(
      LogEntry(
        failedCount > 0 ? LogType.warning : LogType.success,
        '模组更新结束：$statusText',
      ),
    );
    if (failedCount > 0) {
      feedbackNotice(
        tone: updatedCount == 0
            ? FeedbackTone.danger
            : FeedbackTone.warning,
        icon: updatedCount == 0
            ? FeedbackIcon.error
            : FeedbackIcon.warning,
        title: updatedCount == 0 ? '模组更新失败' : '部分模组更新失败',
        content: statusText,
        groupKey: 'mod_update_err',
      );
    }
    await _finishWith(
      ModUpdateSummary(
        total: targets.length,
        checkedCount: check.checkedCount,
        updatedCount: updatedCount,
        upToDateCount: upToDateCount,
        failedCount: failedCount,
        failedMods: List.unmodifiable(failedMods),
      ),
    );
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
            Expanded(
              child: Text(
                displayTitle,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ),
            if (statusLabel != null)
              Text(statusLabel!, style: theme.textTheme.bodySmall),
            if (canCancel)
              ReboundButton(onTap: cancel, child: const Icon(CuIcons.close)),
          ],
        ),
        LinearProgressIndicator(value: progress),
        if (statusText != null || progress != null)
          Text(
            statusText ?? formatProgress(),
            style: theme.textTheme.bodySmall,
          ),
        Text(
          createTime.toString().split(' ').last.split('.').first,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
