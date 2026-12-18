import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/date_time_format.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 弹一个只读的日志文件：顶上一行路径，正文用等宽字体铺满可滚动区
///
/// 内容由调用方先读好传进来 —— 文件可能不小，别在 build 里读盘
Future<void> showLogFileDialog(
  BuildContext? context, {
  required String path,
  required String text,
}) {
  final resolved = PageKeyProvider.shellKey.currentContext ?? context;
  final maxHeight = resolved != null
      ? MediaQuery.sizeOf(resolved).height * 0.65
      : null;
  return CuDialog.showPanel<void>(
    context,
    title: AppL10n.current.gameLogDialogTitle,
    icon: CuIcons.article,
    maxWidth: 620,
    contentMaxHeight: maxHeight,
  actions: [CuDialogAction<void>(label: AppL10n.current.commonClose)],
  builder: (dialogContext) {
    final skin = cuSkinOf(dialogContext);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TemplateSpace.sm,
      children: [
        Text(
          path,
          style: TemplateType.caption.copyWith(color: skin.textSecondary),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: skin.sunken,
            borderRadius: BorderRadius.circular(TemplateRadius.control),
            border: Border.all(color: skin.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              text,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
        ),
      ],
    );
  },
  );
}

/// 崩溃日志查看器：支持单文件 / 多文件切换、复制全文与打开目录
Future<void> showCrashLogsDialog(
  BuildContext? context, {
  required String directoryPath,
  required List<File> files,
}) {
  final resolved = PageKeyProvider.shellKey.currentContext ?? context;
  final maxHeight = resolved != null
      ? MediaQuery.sizeOf(resolved).height * 0.7
      : null;
  return CuDialog.showPanel<void>(
    context,
    title: AppL10n.current.gameLogCrashTitle,
    icon: Icons.bug_report_outlined,
    maxWidth: 680,
    contentMaxHeight: maxHeight,
    actions: [CuDialogAction<void>(label: AppL10n.current.commonClose)],
    builder: (dialogContext) => _CrashLogsViewer(
      directoryPath: directoryPath,
      files: files,
    ),
  );
}

class _CrashLogsViewer extends StatefulWidget {
  const _CrashLogsViewer({
    required this.directoryPath,
    required this.files,
  });

  final String directoryPath;
  final List<File> files;

  @override
  State<_CrashLogsViewer> createState() => _CrashLogsViewerState();
}

class _CrashLogsViewerState extends State<_CrashLogsViewer> {
  File? _selectedFile;
  String? _content;
  String? _error;
  bool _loading = false;
  int _loadEpoch = 0;

  @override
  void initState() {
    super.initState();
    if (widget.files.isNotEmpty) {
      _selectedFile = widget.files.first;
      _loadFile(_selectedFile!, fromInit: true);
    }
  }

  static const int _syncReadMaxBytes = 512 * 1024;

  void _loadFile(File file, {bool fromInit = false}) {
    final epoch = ++_loadEpoch;
    try {
      if (!file.existsSync()) {
        final msg = AppL10n.current.gameLogReadNotFound(p.basename(file.path));
        if (fromInit) {
          _error = msg;
          _loading = false;
        } else {
          setState(() {
            _error = msg;
            _content = null;
            _loading = false;
          });
        }
        return;
      }
      if (file.lengthSync() <= _syncReadMaxBytes) {
        final text = file.readAsStringSync();
        if (fromInit) {
          _content = text;
          _error = null;
          _loading = false;
        } else {
          setState(() {
            _content = text;
            _error = null;
            _loading = false;
          });
        }
        return;
      }
    } catch (e) {
      final msg = AppL10n.current.gameLogReadFailed('$e');
      if (fromInit) {
        _error = msg;
        _loading = false;
      } else {
        setState(() {
          _error = msg;
          _content = null;
          _loading = false;
        });
      }
      return;
    }

    if (fromInit) {
      _loading = true;
      _error = null;
      _content = null;
    } else {
      setState(() {
        _loading = true;
        _error = null;
        _content = null;
      });
    }
    unawaited(_readLargeFileAsync(file, epoch));
  }

  Future<void> _readLargeFileAsync(File file, int epoch) async {
    try {
      final text = await file.readAsString();
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _content = text;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _error = AppL10n.current.gameLogReadFailed('$e');
        _loading = false;
      });
    }
  }

  String _formatFileMeta(File file) {
    try {
      final stat = file.statSync();
      final time = stat.modified.toLocal().format('yyyy-MM-dd HH:mm:ss');
      final size = formatBytes(stat.size);
      return '$time · $size';
    } catch (_) {
      return file.path;
    }
  }

  Future<void> _copyContent() async {
    final text = _content;
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showToast(text: AppL10n.current.gameLogCopied, icon: CuIcons.check);
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final selected = _selectedFile;

    final Widget selector = widget.files.length > 1
        ? CuSelect<String>(
            expanded: true,
            value: selected?.path,
            options: [
              for (final file in widget.files)
                CuSelectOption<String>(
                  value: file.path,
                  label: p.basename(file.path),
                  subtitle: _formatFileMeta(file),
                ),
            ],
            onChanged: (path) {
              final next = widget.files.firstWhere(
                (f) => f.path == path,
                orElse: () => widget.files.first,
              );
              setState(() => _selectedFile = next);
              _loadFile(next);
            },
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                selected != null ? p.basename(selected.path) : AppLocalizations.of(context).gameLogNoCrashLogs,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TemplateType.item.copyWith(
                  color: skin.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!Platform.isAndroid && !Platform.isIOS)
                Text(
                  widget.directoryPath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TemplateType.caption.copyWith(
                    color: skin.textSecondary,
                  ),
                ),
            ],
          );

    final buttons = Wrap(
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      children: [
        CuButton(
          size: CuButtonSize.compact,
          kind: CuButtonKind.plain,
          icon: CuIcons.copy,
          label: AppLocalizations.of(context).commonCopy,
          enabled: !_loading && (_content?.isNotEmpty ?? false),
          onTap: _copyContent,
        ),
        if (!Platform.isAndroid && !Platform.isIOS)
          CuButton(
            size: CuButtonSize.compact,
            kind: CuButtonKind.plain,
            icon: CuIcons.folder,
            label: AppLocalizations.of(context).commonOpenFolder,
            onTap: () => PathSelector.openFolder(widget.directoryPath),
          ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TemplateSpace.md,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 460) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TemplateSpace.sm,
                children: [
                  selector,
                  Align(alignment: Alignment.centerRight, child: buttons),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TemplateSpace.md,
              children: [
                Expanded(child: selector),
                buttons,
              ],
            );
          },
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: skin.sunken,
            borderRadius: BorderRadius.circular(TemplateRadius.control),
            border: Border.all(color: skin.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: DotMatrixLoading(size: 28)),
                  )
                : _error != null
                ? Text(
                    _error!,
                    style: TemplateType.caption.copyWith(
                      color: skin.dangerText,
                    ),
                  )
                : SelectableText(
                    (_content == null || _content!.isEmpty)
                        ? AppLocalizations.of(context).gameLogEmptyFile
                        : _content!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      fontFamilyFallback: const ['Consolas', 'Courier New'],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
