import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';

/// 云存档冲突时玩家的选择
enum CloudConflictChoice {
  /// 用云端那份覆盖本机（覆盖前会自备份）
  useCloud,

  /// 用本机这份覆盖云端当前版本
  useLocal,

  /// 跳过同步直接启动；本次不再自动同步，下次启动仍会提醒
  skipAndLaunch,

  /// 没选 / 关掉弹窗 —— 调用方据此**停止启动**
  cancel,
}

BuildContext _resolveDialogContext(BuildContext? context) {
  final resolved = context ?? PageKeyProvider.shellKey.currentContext;
  if (resolved == null) {
    throw StateError('Context没有找到，请提供Context或在AppShell中使用');
  }
  return resolved;
}

/// 启动前发现「本机与云端都改过」时弹这个：**让玩家自己选**
///
/// 没选（点取消或关掉弹窗）返回 [CloudConflictChoice.cancel]：调用方据此停止启动，
/// **绝不替玩家挑一边**；启动任务没有自己的 context，所以这里不要求传
Future<CloudConflictChoice> showCloudConflictPrompt({
  required CloudSyncOutcome outcome,
  String? versionTag,
  BuildContext? context,
}) async {
  final resolvedContext = _resolveDialogContext(context);
  final target = versionTag == null ? '这个版本' : '「$versionTag」';
  final choice = await CuDialog.showValue<CloudConflictChoice>(
    resolvedContext,
    kind: CuDialogKind.warning,
    icon: Icons.warning_amber_rounded,
    title: '云存档冲突',
    maxWidth: 640,
    message:
        '$target的存档本机与云端均有改动，请选择保留哪一方（覆盖前会自动留一份本机自备份），'
        '或跳过同步直接启动；关闭弹窗则取消启动。',
    content: _CloudConflictCompareView(outcome: outcome),
    leadingAction: const CuDialogAction<CloudConflictChoice>(
      label: '跳过同步并启动',
      shortLabel: '跳过启动',
      icon: Icons.skip_next_rounded,
      value: CloudConflictChoice.skipAndLaunch,
    ),
    actions: const [
      CuDialogAction<CloudConflictChoice>(
        label: '取消（不启动）',
        shortLabel: '取消',
        iconOnlyOnNarrow: true,
        hint: '取消（不启动）',
        icon: Icons.close_rounded,
        value: CloudConflictChoice.cancel,
      ),
      CuDialogAction<CloudConflictChoice>(
        label: '用本机覆盖云端',
        shortLabel: '用本机',
        icon: Icons.cloud_upload_outlined,
        value: CloudConflictChoice.useLocal,
      ),
      CuDialogAction<CloudConflictChoice>(
        label: '用云端覆盖本机',
        shortLabel: '用云端',
        icon: Icons.cloud_download_outlined,
        style: CuDialogActionStyle.primary,
        value: CloudConflictChoice.useCloud,
      ),
    ],
  );
  return choice ?? CloudConflictChoice.cancel;
}

/// 同步**超时**时问玩家：要不要直接启动（与 Steam 云那套一致）
///
/// 返回 true = 直接启动；false = 不启动（取消 / 关掉弹窗都算不启动）
Future<bool> showCloudSyncTimeoutPrompt({
  String? versionTag,
  BuildContext? context,
}) {
  final resolvedContext = _resolveDialogContext(context);
  final target = versionTag == null ? '这个版本' : '「$versionTag」';
  return CuDialog.show(
    resolvedContext,
    kind: CuDialogKind.confirm,
    icon: Icons.sync_problem_rounded,
    title: '云存档同步超时',
    message: '$target的云存档还没同步完。直接启动就用本机现在的存档，退出游戏后还会再传一次。',
    actions: const [
      CuDialogAction<dynamic>(label: '取消', icon: Icons.close_rounded),
      CuDialogAction<dynamic>(
        label: '直接启动',
        icon: Icons.play_arrow_rounded,
        style: CuDialogActionStyle.primary,
      ),
    ],
  );
}

class _CloudConflictCompareView extends StatelessWidget {
  const _CloudConflictCompareView({required this.outcome});

  final CloudSyncOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;
    final local = outcome.local;
    final remote = outcome.remote;
    final changedCount = outcome.changedFiles.length;

    final localCard = _CompareSideCard(
      icon: Icons.computer_rounded,
      title: '本机存档',
      badge: changedCount > 0 ? '$changedCount 个文件变动' : '本机有改动',
      badgeTone: CuBadgeTone.accent,
      rows: [
        ('最近地图', _formatMapAndWave(local)),
        (
          '保存时间',
          local.savedAt != null ? timeSince(local.savedAt!.toLocal()) : '未知',
        ),
        (
          '来源设备',
          (local.deviceName?.isNotEmpty ?? false) ? local.deviceName! : '本机设备',
        ),
        ('数据大小', '${formatBytes(local.totalBytes)} · ${local.fileCount} 份文件'),
      ],
    );

    final remoteCard = _CompareSideCard(
      icon: Icons.cloud_outlined,
      title: '云端存档',
      badge: remote?.revision != null ? '第 ${remote!.revision} 版' : '云端快照',
      badgeTone: CuBadgeTone.note,
      rows: [
        ('最近地图', _formatMapAndWave(remote)),
        (
          '上传时间',
          remote?.createdAt != null
              ? timeSince(remote!.createdAt!.toLocal())
              : '未知',
        ),
        (
          '来源设备',
          (remote?.deviceName?.isNotEmpty ?? false)
              ? remote!.deviceName!
              : '未知设备',
        ),
        (
          '数据大小',
          remote != null && remote.totalBytes > 0
              ? formatBytes(remote.totalBytes)
              : '未知',
        ),
      ],
    );

    final hintText = !outcome.hasBaseline
        ? '没有上次同步的逐文件记录，判断不了具体改了哪些文件'
        : outcome.changedFiles.isNotEmpty
        ? '本机改了 ${outcome.changedFiles.length} 个文件'
              '（${outcome.changedFiles.take(3).join('、')}'
              '${outcome.changedFiles.length > 3 ? ' 等' : ''}）'
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 460) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [localCard, remoteCard],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.group,
              children: [
                Expanded(child: localCard),
                Expanded(child: remoteCard),
              ],
            );
          },
        ),
        if (hintText != null)
          Text(
            hintText,
            style: textTheme.labelSmall?.copyWith(color: skin.textSecondary),
          ),
      ],
    );
  }

  String _formatMapAndWave(CloudSyncSide? side) {
    final mapName = side?.mapName;
    if (mapName == null || mapName.isEmpty) return '暂无地图记录';
    final wave = side?.wave;
    return wave != null ? '$mapName · 波次 $wave' : mapName;
  }
}

class _CompareSideCard extends StatelessWidget {
  const _CompareSideCard({
    required this.icon,
    required this.title,
    required this.badge,
    required this.badgeTone,
    required this.rows,
  });

  final IconData icon;
  final String title;
  final String badge;
  final CuBadgeTone badgeTone;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: skin.sunken,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: skin.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.group),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              children: [
                Icon(icon, size: AppIconSize.item, color: skin.accent),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: skin.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                CuBadge(label: badge, tone: badgeTone),
              ],
            ),
            for (final (label, value) in rows)
              Row(
                spacing: AppSpacing.related,
                children: [
                  Text(
                    label,
                    style: textTheme.labelSmall?.copyWith(color: skin.textSecondary),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: skin.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
