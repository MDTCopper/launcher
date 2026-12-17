import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 本地 jar 的类型过滤：选择页与下载页挑文件都用它
const loaderJarTypeGroup = XTypeGroup(label: 'Copper 加载器', extensions: ['jar']);

/// 弹选择页，**只返回选了什么**（库里已有的 / 远程待下载 / 去挑本地 jar / 不用加载器）
///
/// 取消返回 null；**落地由调用方决定**：远程版本要起 [LoaderDownloadTask]（进任务抽屉、
/// 带进度、失败可见），不需要下载的用 [resolveLoaderChoiceLocally] 就地落
Future<LoaderChoice?> pickLoaderChoice(
  BuildContext? context, {
  String? currentLoaderPath,
  String? gameVersion,
  bool allowNone = false,
}) => CuDialog.showPanel<LoaderChoice>(
  context,
  title: AppL10n.current.loaderPickerTitle,
  icon: CuIcons.mod,
  maxWidth: 520,
  leadingAction: CuDialogAction<LoaderChoice>(
    label: AppL10n.current.loaderPickLocal,
    icon: CuIcons.folder,
    value: LoaderChoice.localFile(),
  ),
  actions: [CuDialogAction<LoaderChoice>(label: AppL10n.current.commonCancel)],
  builder: (_) => _LoaderPickerBody(
    currentLoaderPath: currentLoaderPath,
    gameVersion: gameVersion,
    allowNone: allowNone,
  ),
);

/// 把**不需要下载**的选择落成可用路径：库内已有的直接用，本地 jar 收进加载器库
///
/// 远程版本不归它管（那要起 [LoaderDownloadTask]）；落不了地返回 null
Future<String?> resolveLoaderChoiceLocally(LoaderChoice choice) async {
  if (choice.loaderPath case final path?) return path;

  final localFile = choice.localFile;
  if (localFile == null) return null;
  try {
    return await LoaderLibrary.importIntoLibrary(File(localFile));
  } catch (e) {
    addNotice(icon: CuIcons.close, title: AppL10n.current.launchSettingAddJavaFailTitle, content: AppL10n.current.loaderCopyFailed);
    debugPrint('添加加载器失败：$e');
    return null;
  }
}

class _LoaderPickerBody extends StatefulWidget {
  const _LoaderPickerBody({
    this.currentLoaderPath,
    this.gameVersion,
    this.allowNone = false,
  });

  ///当前版本在用的 loader（在列表里标出来）
  final String? currentLoaderPath;

  ///当前游戏版本的可比形式（见 [Mindustry.gameVersionString]），用来判断兼不兼容
  final String? gameVersion;

  ///是否给「不用加载器（原版启动）」这一项
  final bool allowNone;

  @override
  State<_LoaderPickerBody> createState() => _LoaderPickerBodyState();
}

class _LoaderPickerBodyState extends State<_LoaderPickerBody> {
  List<({String tag, String url})>? _remoteLoaders;
  LoaderSupport? _support;

  @override
  void initState() {
    super.initState();
    _loadRemoteLoaders();
    _loadSupport();
  }

  Future<void> _loadRemoteLoaders() async {
    final releases = await LoaderLibrary.fetchReleases();
    if (!mounted) return;
    setState(() => _remoteLoaders = releases);
  }

  Future<void> _loadSupport() async {
    final support = await LoaderSupport.load();
    if (!mounted) return;
    setState(() => _support = support);
  }

  /// 某个 loader 版本能不能配当前游戏版本：true 支持 / false 不支持 / null 未知
  bool? _supported(String? loaderVersion) => _support?.supports(
    loaderVersion: loaderVersion,
    gameVersion: widget.gameVersion,
  );

  /// 兼容标注：兼容的第一个标「推荐」，明确不兼容的标出来（仍可选）
  String _compatibilityLabel(bool? supported, {required bool recommended}) {
    if (supported == true) return recommended ? AppL10n.current.loaderRecommendedTag : '';
    if (supported == false) return AppL10n.current.loaderUnsupportedTag;
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final localVersions = LoaderLibrary.localVersions();
    final current = widget.currentLoaderPath == null
        ? null
        : p.normalize(widget.currentLoaderPath!);

    //版本高的排前面；库内的排在前（不用下载）
    final localJars = [...LoaderLibrary.list()]
      ..sort(
        (a, b) => LoaderLibrary.compareVersion(
          LoaderLibrary.versionOf(b),
          LoaderLibrary.versionOf(a),
        ),
      );
    final remoteOnly = [
      for (final release
          in _remoteLoaders ?? const <({String tag, String url})>[])
        if (!localVersions.contains(release.tag)) release,
    ]..sort((a, b) => LoaderLibrary.compareVersion(b.tag, a.tag));

    /// 下拉里的一项：`value` 直接放 [LoaderChoice]，选中即返回，省一层 key 映射
    final items = <({LoaderChoice choice, String label, IconData icon})>[];
    var recommending = true;
    var anySupported = false;
    LoaderChoice? currentChoice;

    //不用加载器（下载游戏时可以直接选原版启动）
    if (widget.allowNone) {
      items.add((
        choice: const LoaderChoice.none(),
        label: AppLocalizations.of(context).loaderNoneVanilla,
        icon: CuIcons.rocket,
      ));
    }

    //库内已有的
    for (final jar in localJars) {
      final version = LoaderLibrary.versionOf(jar);
      final supported = _supported(version);
      if (supported == true) anySupported = true;
      final isRecommended = supported == true && recommending;
      if (isRecommended) recommending = false;
      final isCurrent = p.normalize(jar.path) == current;
      final choice = LoaderChoice.library(jar.path);
      if (isCurrent) currentChoice = choice;

      items.add((
        choice: choice,
        label:
            '${version ?? p.basename(jar.path)}''${isCurrent ? AppLocalizations.of(context).loaderDownloadedCurrent : AppLocalizations.of(context).loaderDownloaded}''${_compatibilityLabel(supported, recommended: isRecommended)}',
        icon: supported == false
            ? CuIcons.warning
            : CuIcons.checkCircle,
      ));
    }

    //远程有、库里没有的
    for (final release in remoteOnly) {
      final supported = _supported(release.tag);
      if (supported == true) anySupported = true;
      final isRecommended = supported == true && recommending;
      if (isRecommended) recommending = false;
      items.add((
        choice: LoaderChoice.download(tag: release.tag, url: release.url),
        label:
            '${AppLocalizations.of(context).loaderDownloadTag(release.tag)}${_compatibilityLabel(supported, recommended: isRecommended)}',
        icon: supported == false
            ? CuIcons.warning
            : CuIcons.download,
      ));
    }

    final hasCandidate = localJars.isNotEmpty || remoteOnly.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TemplateSpace.md,
      children: [
        Text(
          widget.gameVersion == null
              ? AppLocalizations.of(context).loaderMinCompatDesc('${Mindustry.loaderMinRelease}')
              : AppLocalizations.of(context).loaderGameCompatDesc('${widget.gameVersion}'),
          style: TemplateType.caption.copyWith(
            color: skin.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        //适配表里一个兼容的都没有：仍允许选，但先把话说清楚
        if (widget.gameVersion != null && hasCandidate && !anySupported)
          Text(
            AppLocalizations.of(context).loaderNoCompatWarn('${widget.gameVersion}'),
            style: TemplateType.caption.copyWith(color: skin.dangerText),
          ),
        //选项走 CuSelect：头部显示当前在用的 / 推荐的那个，点开再挑
        if (items.isNotEmpty)
          CuSelect<LoaderChoice>(
            expanded: true,
            value: currentChoice ?? items.first.choice,
            hint: AppLocalizations.of(context).loaderSelectHint,
            onChanged: (choice) => Navigator.of(context).pop(choice),
            options: [
              for (final item in items)
                CuSelectOption(
                  value: item.choice,
                  label: item.label,
                  icon: item.icon,
                ),
            ],
          ),
        if (_remoteLoaders == null)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.xs,
            children: [
              const CuProgress(value: 0, indeterminate: true),
              Text(
                AppLocalizations.of(context).loaderQueryingRemote,
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
              ),
            ],
          ),
      ],
    );
  }
}
