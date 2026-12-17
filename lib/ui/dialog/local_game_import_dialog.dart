import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// UI 入口：弹出标签输入框并调用纯业务层的 [importLocalGame]
Future<Mindustry?> promptAndImportLocalGame({
  required FileReader reader,
  VersionFold? targetFold,
  BuildContext? context,
}) {
  return importLocalGame(
    reader: reader,
    targetFold: targetFold,
    promptTag: (defaultTag, validate) async {
      if (context != null && !context.mounted) return null;
      return showAnimatedDialog<String>(
        context: context,
        pageBuilder: (_, _, _) => TagInputDialog(
          title: (context?.maybeL10n ?? AppL10n.current).impImportGameTitle,
          label: (context?.maybeL10n ?? AppL10n.current).localGameImportTagLabel,
          defaultText: defaultTag,
          validate: validate,
        ),
      );
    },
  );
}
