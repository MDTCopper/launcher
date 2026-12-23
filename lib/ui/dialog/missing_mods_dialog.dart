import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 从云拉取完成后，把没补回来的模组列成一张表
Future<void> showMissingModsDialog(
  BuildContext? context,
  List<({String name, String reason})> missing,
) {
  return CuDialog.showPanel<void>(
    context,
    kind: CuDialogKind.content,
    title: AppL10n.current.missingModsTitle,
    icon: CuIcons.mod,
    maxWidth: 480,
    contentMaxHeight: 360,
    actions: [
      CuDialogAction<void>(
        label: AppL10n.current.commonGotIt,
        style: CuDialogActionStyle.primary,
      ),
    ],
    builder: (dialogContext) {
      final skin = cuSkinOf(dialogContext);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CuSpace.sm,
        children: [
          for (final item in missing)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CuSpace.md,
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CuType.item.copyWith(color: skin.textPrimary),
                  ),
                ),
                Flexible(
                  child: Text(
                    item.reason,
                    textAlign: TextAlign.end,
                    style: CuType.caption.copyWith(
                      color: skin.dangerText,
                    ),
                  ),
                ),
              ],
            ),
        ],
      );
    },
  );
}
