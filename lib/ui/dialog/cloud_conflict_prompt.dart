import 'package:copper_launcher/domain/cloud/cloud_auto_sync.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

export 'package:copper_launcher/domain/cloud/cloud_auto_sync.dart'
    show CloudConflictChoice;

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
  final l10n = AppLocalizations.of(resolvedContext);
  final target = versionTag == null ? l10n.cloudBackupTargetFallback : '「$versionTag」';
  final choice = await CuDialog.showValue<CloudConflictChoice>(
    resolvedContext,
    kind: CuDialogKind.warning,
    icon: CuIcons.warning,
    title: l10n.cloudConflictTitle,
    maxWidth: 640,
    message:
        l10n.cloudConflictMsg(target),
    content: _CloudConflictCompareView(outcome: outcome),
    leadingAction: CuDialogAction<CloudConflictChoice>(
      label: l10n.cloudConflictSkipLaunch,
      shortLabel: l10n.cloudConflictSkipShort,
      icon: Icons.skip_next_rounded,
      value: CloudConflictChoice.skipAndLaunch,
    ),
    actions: [
      CuDialogAction<CloudConflictChoice>(
        label: l10n.cloudConflictCancelNoLaunch,
        shortLabel: l10n.commonCancel,
        iconOnlyOnNarrow: true,
        hint: l10n.cloudConflictCancelNoLaunch,
        icon: CuIcons.close,
        value: CloudConflictChoice.cancel,
      ),
      CuDialogAction<CloudConflictChoice>(
        label: l10n.cloudConflictUseLocal,
        shortLabel: l10n.cloudConflictUseLocalShort,
        icon: CuIcons.cloudUpload,
        value: CloudConflictChoice.useLocal,
      ),
      CuDialogAction<CloudConflictChoice>(
        label: l10n.cloudConflictUseCloud,
        shortLabel: l10n.cloudConflictUseCloudShort,
        icon: CuIcons.cloudDownload,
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
  final l10n = AppLocalizations.of(resolvedContext);
  final target = versionTag == null ? l10n.cloudBackupTargetFallback : '「$versionTag」';
  return CuDialog.show(
    resolvedContext,
    kind: CuDialogKind.confirm,
    icon: Icons.sync_problem_rounded,
    title: l10n.cloudTimeoutTitle,
    message: l10n.cloudTimeoutMsg(target),
    actions: [
      CuDialogAction<dynamic>(label: l10n.commonCancel, icon: CuIcons.close),
      CuDialogAction<dynamic>(
        label: l10n.cloudLaunchAnyway,
        icon: CuIcons.play,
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
      icon: CuIcons.computer,
      title: AppLocalizations.of(context).cloudCardLocalTitle,
      badge: changedCount > 0 ? AppLocalizations.of(context).cloudCardChangedCount(changedCount) : AppLocalizations.of(context).cloudCardLocalChanged,
      badgeTone: CuBadgeTone.accent,
      rows: [
        (AppLocalizations.of(context).cloudCardLatestMap, _formatMapAndWave(local)),
        (
          AppLocalizations.of(context).cloudCardSavedAt,
          local.savedAt != null ? timeSince(local.savedAt!.toLocal()) : AppLocalizations.of(context).commonUnknown,
        ),
        (
          AppLocalizations.of(context).cloudCardDevice,
          (local.deviceName?.isNotEmpty ?? false) ? local.deviceName! : AppLocalizations.of(context).cloudCardThisDevice,
        ),
        (AppLocalizations.of(context).cloudCardSize, AppLocalizations.of(context).cloudCardSizeDetail(formatBytes(local.totalBytes), local.fileCount)),
      ],
    );

    final remoteCard = _CompareSideCard(
      icon: CuIcons.cloud,
      title: AppLocalizations.of(context).cloudCardCloudTitle,
      badge: remote?.revision != null ? AppLocalizations.of(context).cloudRevisionLabel(remote!.revision.toString()) : AppLocalizations.of(context).cloudCardCloudSnapshot,
      badgeTone: CuBadgeTone.note,
      rows: [
        (AppLocalizations.of(context).cloudCardLatestMap, _formatMapAndWave(remote)),
        (
          AppLocalizations.of(context).cloudCardUploadedAt,
          remote?.createdAt != null
              ? timeSince(remote!.createdAt!.toLocal())
              : AppLocalizations.of(context).commonUnknown,
        ),
        (
          AppLocalizations.of(context).cloudCardDevice,
          (remote?.deviceName?.isNotEmpty ?? false)
              ? remote!.deviceName!
              : AppLocalizations.of(context).cloudCardUnknownDevice,
        ),
        (
          AppLocalizations.of(context).cloudCardSize,
          remote != null && remote.totalBytes > 0
              ? formatBytes(remote.totalBytes)
              : AppLocalizations.of(context).commonUnknown,
        ),
      ],
    );

    final hintText = !outcome.hasBaseline
        ? AppLocalizations.of(context).cloudCardNoBaseline
        : outcome.changedFiles.isNotEmpty
        ? '${AppLocalizations.of(context).cloudCardChangedPrefix(outcome.changedFiles.length)}'
              '（${outcome.changedFiles.take(3).join('、')}'
              '${outcome.changedFiles.length > 3 ? AppLocalizations.of(context).cloudCardEtcSuffix : ''}）'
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
    if (mapName == null || mapName.isEmpty) return AppL10n.current.cloudCardNoMap;
    final wave = side?.wave;
    return wave != null ? AppL10n.current.cloudCardMapWave(mapName, wave) : mapName;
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
