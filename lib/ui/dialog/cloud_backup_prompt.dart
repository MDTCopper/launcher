import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/date_time_format.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 列本机「覆盖前自备份」，玩家点哪份就把本机覆盖回哪份
///
/// 返回选中的那份备份；关掉弹窗给 null；**覆盖动作由调用方做**（它要联网不成，
/// 但要起备份、写数据目录，不适合塞在弹窗里）
Future<CloudBackupFile?> showCloudBackupPrompt({
  required List<CloudBackupFile> backups,
  int keepCount = CloudSaveService.backupKeep,
  String? versionTag,
  BuildContext? context,
}) {
  final resolvedContext = context ?? PageKeyProvider.shellKey.currentContext;
  if (resolvedContext == null) {
    throw StateError('Context没有找到，请提供Context或在AppShell中使用');
  }

  final target = versionTag == null ? AppL10n.current.cloudBackupTargetFallback : '[$versionTag]';
  return CuDialog.showPanel<CloudBackupFile>(
    resolvedContext,
    kind: CuDialogKind.content,
    icon: CuIcons.history,
    title: AppL10n.current.cloudBackupTitle,
    maxWidth: 480,
    message:
        AppL10n.current.cloudBackupDesc(target, keepCount),
    builder: (dialogContext) => _CloudBackupList(
      backups: backups,
      onSelect: (backup) => Navigator.of(dialogContext).pop(backup),
    ),
    actions: [
      CuDialogAction<CloudBackupFile>(label: AppL10n.current.commonClose, value: null),
    ],
  );
}

class _CloudBackupList extends StatelessWidget {
  const _CloudBackupList({
    required this.backups,
    required this.onSelect,
  });

  final List<CloudBackupFile> backups;
  final ValueChanged<CloudBackupFile> onSelect;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;

    if (backups.isEmpty) {
      return Text(
        AppLocalizations.of(context).cloudBackupEmpty,
        style: textTheme.bodySmall?.copyWith(color: skin.textSecondary),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        for (final backup in backups) _buildRow(context, backup),
      ],
    );
  }

  Widget _buildRow(BuildContext context, CloudBackupFile backup) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;
    final at = backup.createdAt?.toLocal();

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
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    // 时间解不出来时退回文件名，至少能对上是哪一份
                    at == null ? backup.name : at.format('yyyy-MM-dd HH:mm:ss'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: skin.textPrimary,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatBytes(backup.bytes),
                    style: textTheme.labelSmall?.copyWith(color: skin.textSecondary),
                  ),
                ],
              ),
            ),
            CuButton(
              kind: CuButtonKind.plain,
              icon: CuIcons.history,
              label: AppLocalizations.of(context).commonRestore,
              onTap: () => onSelect(backup),
            ),
          ],
        ),
      ),
    );
  }
}
