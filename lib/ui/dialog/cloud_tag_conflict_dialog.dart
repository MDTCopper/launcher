import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 本地实例 tag 与云端 boundTag 不一致时的选择
enum CloudTagChoice {
  /// 把本机实例改名成云端 tag；云槽位名 / 云签名不动
  useCloud,

  /// 把云槽位名改成当前实例 tag；本机不动
  useLocal,

  /// 取消，不绑定也不拉取
  cancel,
}

Future<CloudTagChoice> showCloudTagConflictPrompt({
  required String localTag,
  required String cloudTag,
  BuildContext? context,
}) async {
  final resolvedContext = context ?? PageKeyProvider.shellKey.currentContext;
  if (resolvedContext == null) {
    throw StateError('Context没有找到，请提供Context或在AppShell中使用');
  }

  final choice = await CuDialog.showValue<CloudTagChoice>(
    resolvedContext,
    kind: CuDialogKind.confirm,
    icon: Icons.label_important_outline_rounded,
    title: '云端标签与本机不一致',
    maxWidth: 460,
    message: '云签名由槽位决定，两个选项都只改可读名字，不改云存档身份。',
    content: _TagCompareCard(localTag: localTag, cloudTag: cloudTag),
    actions: const [
      CuDialogAction<CloudTagChoice>(
        label: '取消',
        iconOnlyOnNarrow: true,
        hint: '取消',
        icon: CuIcons.close,
        value: CloudTagChoice.cancel,
      ),
      CuDialogAction<CloudTagChoice>(
        label: '使用本地标签',
        shortLabel: '用本地',
        icon: CuIcons.computer,
        value: CloudTagChoice.useLocal,
      ),
      CuDialogAction<CloudTagChoice>(
        label: '使用云端标签',
        shortLabel: '用云端',
        icon: CuIcons.cloud,
        style: CuDialogActionStyle.primary,
        value: CloudTagChoice.useCloud,
      ),
    ],
  );
  return choice ?? CloudTagChoice.cancel;
}

class _TagCompareCard extends StatelessWidget {
  const _TagCompareCard({
    required this.localTag,
    required this.cloudTag,
  });

  final String localTag;
  final String cloudTag;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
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
            _TagRow(icon: CuIcons.computer, label: '本机实例', value: localTag),
            _TagRow(icon: CuIcons.cloud, label: '云端绑定', value: cloudTag),
          ],
        ),
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      spacing: AppSpacing.related,
      children: [
        Icon(icon, size: AppIconSize.item, color: skin.accent),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: skin.textSecondary),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: skin.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
