import 'dart:async';

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 远端可下载版本的单条候选项
class RuntimeDownloadOption<T> {
  const RuntimeDownloadOption({
    required this.value,
    required this.label,
    this.installed = false,
  });

  final T value;
  final String label;
  final bool installed;
}

/// 通用运行环境 / 加载器远端版本下载选择弹窗：
/// 打开后才异步拉取远端版本列表，支持加载态、空列表/失败重试与下拉选择
Future<T?> showRuntimeVersionDownloadDialog<T>(
  BuildContext context, {
  required String title,
  required Future<List<RuntimeDownloadOption<T>>> Function() fetchOptions,
  T? initialValue,
  String? hint,
}) async {
  final state = _RuntimeDownloadDialogState<T>(
    fetchOptions: fetchOptions,
    initialValue: initialValue,
  );
  unawaited(state.load());
  try {
    return await CuDialog.showPanel<T>(
      context,
      title: title,
      icon: CuIcons.download,
      maxWidth: 480,
      builder: (_) => _RuntimeDownloadBody<T>(state: state, hint: hint),
      footerBuilder: (dialogContext) =>
          _RuntimeDownloadFooter<T>(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

class _RuntimeDownloadDialogState<T> extends ChangeNotifier {
  _RuntimeDownloadDialogState({
    required this.fetchOptions,
    required this.initialValue,
  });

  final Future<List<RuntimeDownloadOption<T>>> Function() fetchOptions;
  final T? initialValue;

  List<RuntimeDownloadOption<T>>? options;
  T? selected;
  bool loading = true;
  bool failed = false;
  bool _disposed = false;

  Future<void> load() async {
    loading = true;
    failed = false;
    if (!_disposed) notifyListeners();
    try {
      final fetched = await fetchOptions();
      if (_disposed) return;
      options = fetched;
      if (fetched.isEmpty) {
        selected = null;
      } else if (initialValue != null &&
          fetched.any((item) => item.value == initialValue)) {
        selected = initialValue;
      } else {
        selected = fetched.first.value;
      }
    } on Object {
      if (_disposed) return;
      options = const [];
      selected = null;
      failed = true;
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void select(T value) {
    if (selected == value) return;
    selected = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _RuntimeDownloadBody<T> extends StatelessWidget {
  const _RuntimeDownloadBody({required this.state, this.hint});

  final _RuntimeDownloadDialogState<T> state;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (state.loading) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CuSpace.sm,
            children: [
              const CuProgress(value: 0, indeterminate: true),
              Text(
                l10n.mrLoadingVersions,
                style: CuType.caption.copyWith(color: skin.textSecondary),
              ),
            ],
          );
        }

        final options = state.options ?? const [];
        if (state.failed || options.isEmpty) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CuSpace.md,
            children: [
              Text(
                l10n.mrDownloadDialogEmpty,
                style: CuType.caption.copyWith(color: skin.textSecondary),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: CuButton(
                  label: l10n.commonRetry,
                  icon: CuIcons.refresh,
                  kind: CuButtonKind.plain,
                  onTap: state.load,
                ),
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CuSpace.md,
          children: [
            CuSelect<T>(
              expanded: true,
              value: state.selected,
              onChanged: state.select,
              options: [
                for (final item in options)
                  CuSelectOption<T>(
                    value: item.value,
                    label: item.installed
                        ? l10n.mrDownloadDialogInstalledTag(item.label)
                        : item.label,
                  ),
              ],
            ),
            if (hint != null && hint!.isNotEmpty)
              Text(
                hint!,
                style: CuType.caption.copyWith(color: skin.textSecondary),
              ),
          ],
        );
      },
    );
  }
}

class _RuntimeDownloadFooter<T> extends StatelessWidget {
  const _RuntimeDownloadFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _RuntimeDownloadDialogState<T> state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final canDownload = !state.loading && state.selected != null;
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: CuSpace.sm,
            runSpacing: CuSpace.sm,
            children: [
              CuButton(
                label: l10n.commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: l10n.javaDownloadStartBtn,
                icon: CuIcons.download,
                kind: CuButtonKind.solid,
                enabled: canDownload,
                onTap: () => Navigator.of(dialogContext).pop(state.selected),
              ),
            ],
          ),
        );
      },
    );
  }
}
