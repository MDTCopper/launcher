import 'dart:async';

import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/java_download_task.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/util/io/java/java_downloader.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 打开 Java 版本选择对话框，选中后创建 [JavaDownloadTask] 下载
///
/// [recommendedVersion] 为当前选中版本推荐的 Java 主版本，选中默认值并高亮提示
Future<void> showJavaDownloadDialog(
  BuildContext? context, {
  int? recommendedVersion,
}) async {
  final state = _JavaDownloadState(recommendedVersion: recommendedVersion);
  unawaited(state.loadVersions());
  try {
    await CuDialog.showPanel<void>(
      context,
      title: (context?.maybeL10n ?? AppL10n.current).launchSettingJavaDownload,
      icon: CuIcons.download,
      maxWidth: 480,
      builder: (_) => _JavaDownloadBody(state: state),
      footerBuilder: (dialogContext) =>
          _JavaDownloadFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

class _JavaDownloadState extends ChangeNotifier {
  _JavaDownloadState({this.recommendedVersion});

  final int? recommendedVersion;

  /// 可选版本列表（从 Adoptium 拉取，失败回退固定列表）
  List<int>? versions;
  int? selectedVersion;
  bool _disposed = false;

  Future<void> loadVersions() async {
    final loaded = await JavaDownloader.getAvailableVersions();
    if (_disposed) return;
    versions = loaded;
    // 默认选中推荐版本；不在列表时取最大版本
    selectedVersion ??= loaded.contains(recommendedVersion)
        ? recommendedVersion
        : (loaded.isEmpty ? null : loaded.last);
    notifyListeners();
  }

  void selectVersion(int version) {
    if (selectedVersion == version) return;
    selectedVersion = version;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _JavaDownloadBody extends StatelessWidget {
  const _JavaDownloadBody({required this.state});

  final _JavaDownloadState state;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final versions = state.versions;
        if (versions == null) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.sm,
            children: [
              const CuProgress(value: 0, indeterminate: true),
              Text(
                (context.maybeL10n ?? AppL10n.current).javaDownloadFetching,
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TemplateSpace.md,
          children: [
            CuSelect<int>(
              expanded: true,
              value: state.selectedVersion,
              onChanged: state.selectVersion,
              options: [
                for (final version in versions)
                  CuSelectOption(value: version, label: 'Java $version'),
              ],
            ),
            if (state.recommendedVersion != null)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TemplateSpace.sm,
                runSpacing: TemplateSpace.xs,
                children: [
                  CuBadge(
                    label: (context.maybeL10n ?? AppL10n.current).javaDownloadRecommendedBadge(state.recommendedVersion!),
                    tone: CuBadgeTone.accent,
                    icon: Icons.recommend_outlined,
                  ),
                  Text(
                    (context.maybeL10n ?? AppL10n.current).javaDownloadRecommendedHint,
                    style: TemplateType.caption.copyWith(
                      color: skin.textSecondary,
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _JavaDownloadFooter extends StatelessWidget {
  const _JavaDownloadFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _JavaDownloadState state;

  void _startDownload() {
    final version = state.selectedVersion;
    if (version == null) return;
    Navigator.of(dialogContext).pop();
    addTask(JavaDownloadTask(version: version));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: (context.maybeL10n ?? AppL10n.current).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: (context.maybeL10n ?? AppL10n.current).javaDownloadStartBtn,
                icon: CuIcons.download,
                kind: CuButtonKind.solid,
                enabled: state.selectedVersion != null,
                onTap: _startDownload,
              ),
            ],
          ),
        );
      },
    );
  }
}
