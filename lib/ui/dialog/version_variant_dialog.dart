import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/selection/multi_check_group.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';

/// UI 入口：弹出新建变体配置弹窗并调用纯业务层的 [createVersionVariant]
Future<Mindustry?> showCreateVersionVariantDialog({
  required Mindustry source,
  VersionFold? targetFold,
  BuildContext? context,
  LauncherType? launcher,
  String? launcherPath,
  LoaderDownloadTask? pendingLoader,
  String? tagSuffix,
  String? dialogTitle,
}) {
  return createVersionVariant(
    source: source,
    targetFold: targetFold,
    launcher: launcher,
    launcherPath: launcherPath,
    pendingLoader: pendingLoader,
    tagSuffix: tagSuffix ?? AppL10n.current.variantCopySuffix,
    dialogTitle: dialogTitle ?? AppL10n.current.variantDialogTitle,
    promptOptions:
        ({
          required source,
          required usedTags,
          required launcher,
          required tagSuffix,
          required title,
        }) => _showVariantDialog(
          context: context,
          source: source,
          usedTags: usedTags,
          launcher: launcher,
          tagSuffix: tagSuffix,
          title: title,
        ),
  );
}

/// 新建变体的参数弹窗：新 tag + 要继承哪几类数据
Future<({String tag, Set<VersionDataKind> inherit})?> _showVariantDialog({
  BuildContext? context,
  required Mindustry source,
  required Set<String> usedTags,
  required LauncherType launcher,
  String? tagSuffix,
  String? title,
}) async {
  final targetContext = context ?? PageKeyProvider.shellKey.currentContext;
  if (targetContext == null) return null;
  final state = _VariantDialogStateModel(
    source: source,
    usedTags: usedTags,
    launcher: launcher,
    tagSuffix: tagSuffix ?? AppL10n.current.variantCopySuffix,
  );
  try {
    return await CuDialog.showPanel<({String tag, Set<VersionDataKind> inherit})>(
      targetContext,
      title: title ?? AppL10n.current.variantDialogTitle,
      icon: Icons.call_split_rounded,
      message: AppL10n.current.variantSharedJarNotice(source.tag),
      maxWidth: 460,
      builder: (_) => _VariantDialogBody(state: state),
      footerBuilder: (dialogContext) =>
          _VariantDialogFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

///给用例留的构造入口：弹窗类是私有的，测试里没法直接 new
@visibleForTesting
Widget buildVariantDialogForTest({
  required Mindustry source,
  required Set<String> usedTags,
  LauncherType launcher = LauncherType.mindustry,
  String? tagSuffix,
}) => _VariantDialog(
  source: source,
  usedTags: usedTags,
  launcher: launcher,
  tagSuffix: tagSuffix,
);

/// 用例入口：完整走一遍参数弹窗并返回结果，但不落盘
@visibleForTesting
Future<({String tag, Set<VersionDataKind> inherit})?> showVariantDialogForTest({
  required BuildContext context,
  required Mindustry source,
  required Set<String> usedTags,
  LauncherType launcher = LauncherType.mindustry,
}) => _showVariantDialog(
  context: context,
  source: source,
  usedTags: usedTags,
  launcher: launcher,
);

class _VariantDialogStateModel extends ChangeNotifier {
  _VariantDialogStateModel({
    required this.source,
    required this.usedTags,
    required this.launcher,
    String? tagSuffix,
  }) : tagSuffix = tagSuffix ?? AppL10n.current.variantCopySuffix,
       tag = '${source.tag} ${tagSuffix ?? AppL10n.current.variantCopySuffix}' {
    _sourceHasCopperMods = _hasCopperMods(source);
    error = _validate(tag);
  }

  final Mindustry source;
  final Set<String> usedTags;
  final LauncherType launcher;
  final String tagSuffix;

  String tag;
  String? error;
  bool _sourceHasCopperMods = false;

  void updateTag(String value) {
    tag = value;
    error = _validate(value);
    notifyListeners();
  }

  ///默认继承哪几类
  final Set<VersionDataKind> inherit = {
    VersionDataKind.saves,
    VersionDataKind.maps,
    VersionDataKind.schematics,
    VersionDataKind.settings,
  };

  ///源版本的数据目录里有没有 Copper 模组（只看顶层有没有东西，不用读完）
  static bool _hasCopperMods(Mindustry source) {
    final directory = Directory(
      VersionDataKind.copperMods.pathIn(source.dataPath),
    );
    if (!directory.existsSync()) return false;
    return directory.listSync().isNotEmpty;
  }

  ///校验标签：按去空格后的值判断（输入法常会带出首尾空格），
  ///创建时用的也是去空格后的值，两边保持一致
  String? _validate(String tag) {
    final trimmed = tag.trim();
    final err = WindowsFileNameValidator.tagValidate(trimmed);
    if (err != null) return err;
    if (usedTags.contains(trimmed)) return AppL10n.current.mindustryDlNameExists;
    return null;
  }

  ///能继承的种类
  ///
  /// Copper 模组只在**从 Copper 版本建 Copper 版本**、且源版本确实有 Copper 模组时才列：
  /// 别的组合要么用不上它，要么搬过去也是空的
  List<VersionDataKind> get kinds => [
    for (final kind in VersionDataKind.values)
      if (kind != VersionDataKind.copperMods ||
          (launcher == LauncherType.copper &&
              source.isViaLoader &&
              _sourceHasCopperMods))
        kind,
  ];

  void toggleKind(VersionDataKind kind) {
    if (!inherit.remove(kind)) {
      inherit.add(kind);
    }
    notifyListeners();
  }
}

class _VariantDialog extends StatefulWidget {
  const _VariantDialog({
    required this.source,
    required this.usedTags,
    required this.launcher,
    this.tagSuffix,
  });

  final Mindustry source;
  final Set<String> usedTags;
  final LauncherType launcher;
  final String? tagSuffix;

  @override
  State<_VariantDialog> createState() => _VariantDialogState();
}

class _VariantDialogState extends State<_VariantDialog> {
  late final _VariantDialogStateModel _state = _VariantDialogStateModel(
    source: widget.source,
    usedTags: widget.usedTags,
    launcher: widget.launcher,
    tagSuffix: widget.tagSuffix,
  );

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CuDialog<({String tag, Set<VersionDataKind> inherit})>(
      kind: CuDialogKind.content,
      title: AppLocalizations.of(context).variantDialogTitle,
      icon: Icons.call_split_rounded,
      message: AppLocalizations.of(context).variantSharedJarNotice(widget.source.tag),
      maxWidth: 460,
      content: _VariantDialogBody(state: _state),
      footerBuilder: (dialogContext) =>
          _VariantDialogFooter(dialogContext: dialogContext, state: _state),
    );
  }
}

class _VariantDialogBody extends StatefulWidget {
  const _VariantDialogBody({required this.state});

  final _VariantDialogStateModel state;

  @override
  State<_VariantDialogBody> createState() => _VariantDialogBodyState();
}

class _VariantDialogBodyState extends State<_VariantDialogBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.tag,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateTag(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.md,
            children: [
              CuTextField(
                label: AppLocalizations.of(context).variantNewTagLabel,
                controller: _controller,
                error: widget.state.error,
                autofocus: true,
              ),
              Text(
                AppLocalizations.of(context).variantInheritData,
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
              ),
              MultiCheckGroup<VersionDataKind>(
                options: [
                  for (final kind in widget.state.kinds)
                    MultiCheckOption(value: kind, label: kind.label),
                ],
                selectedValues: widget.state.inherit,
                onChanged: (next) {
                  for (final kind in widget.state.kinds) {
                    final wasIn = widget.state.inherit.contains(kind);
                    final nowIn = next.contains(kind);
                    if (wasIn != nowIn) widget.state.toggleKind(kind);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VariantDialogFooter extends StatelessWidget {
  const _VariantDialogFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _VariantDialogStateModel state;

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
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.pop(dialogContext),
              ),
              CuButton(
                label: AppLocalizations.of(context).commonCreate,
                icon: CuIcons.check,
                kind: CuButtonKind.solid,
                enabled: state.error == null,
                onTap: () {
                  Navigator.pop(dialogContext, (
                    tag: state.tag.trim(),
                    inherit: {...state.inherit},
                  ));
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
