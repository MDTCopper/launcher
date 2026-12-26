import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

/// 本地 jar 的类型过滤：选择页与下载页挑文件都用它
const loaderJarTypeGroup = XTypeGroup(
  label: 'Copper Loader',
  extensions: ['jar'],
);

extension LoaderChoiceL10n on LoaderChoice {
  /// 本地化展示名称（移动端与桌面端均不暴露原始路径）
  String localizedDescribe(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (useNone) return l10n.mindustryDlVanillaJar;
    if (loaderPath case final path?) {
      final version = LoaderLibrary.versionOf(File(path));
      return version != null && version.isNotEmpty
          ? 'Copper $version'
          : p.basename(path);
    }
    if (remote case final item?) {
      return 'Copper ${item.tag} (${l10n.loaderBadgeDownload})';
    }
    if (localFile case final path?) {
      return p.basename(path);
    }
    return l10n.loaderLocalJar;
  }

  /// 比较两个选择是否指向同一目标（用于列表单选高亮）
  bool sameTargetAs(LoaderChoice? other) {
    if (other == null) return false;
    if (useNone && other.useNone) return true;
    if (loaderPath != null && other.loaderPath != null) {
      return p.normalize(loaderPath!) == p.normalize(other.loaderPath!);
    }
    if (remote != null && other.remote != null) {
      return remote!.tag == other.remote!.tag;
    }
    if (localFile != null && other.localFile != null) {
      return p.normalize(localFile!) == p.normalize(other.localFile!);
    }
    return false;
  }
}

/// 弹选择页，**只返回选了什么**（库里已有的 / 远程待下载 / 去挑本地 jar / 不用加载器）
///
/// 取消返回 null；**落地由调用方决定**：远程版本要起 [LoaderDownloadTask]（进任务抽屉、
/// 带进度、失败可见），不需要下载的用 [resolveLoaderChoiceLocally] 就地落
Future<LoaderChoice?> pickLoaderChoice(
  BuildContext? context, {
  String? currentLoaderPath,
  String? gameVersion,
  int? gameMajor,
  bool allowNone = false,
}) async {
  final selection = ValueNotifier<LoaderChoice?>(
    currentLoaderPath != null
        ? LoaderChoice.library(currentLoaderPath)
        : allowNone
        ? const LoaderChoice.none()
        : null,
  );
  try {
    return await CuDialog.showPanel<LoaderChoice>(
      context,
      title: AppL10n.current.loaderPickerTitle,
      icon: CuIcons.mod,
      maxWidth: 500,
      builder: (_) => LoaderSelectorView(
        currentLoaderPath: currentLoaderPath,
        gameVersion: gameVersion,
        gameMajor: gameMajor,
        allowNone: allowNone,
        selected: selection.value,
        autoSelectBest: currentLoaderPath == null && !allowNone,
        showLocalImportAction: false,
        onSelected: (choice) => selection.value = choice,
      ),
      footerBuilder: (dialogContext) => ValueListenableBuilder<LoaderChoice?>(
        valueListenable: selection,
        builder: (context, chosen, _) {
          final l10n = AppLocalizations.of(context);
          final isRemote = chosen?.remote != null;
          return Row(
            spacing: AppSpacing.related,
            children: [
              CuButton(
                label: l10n.loaderPickLocal,
                icon: CuIcons.folder,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(
                  dialogContext,
                ).pop(const LoaderChoice.localFile()),
              ),
              const Spacer(),
              CuButton(
                label: l10n.commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: isRemote
                    ? l10n.loaderDownloadAndUse
                    : l10n.loaderUseSelected,
                icon: isRemote ? CuIcons.download : CuIcons.check,
                kind: CuButtonKind.solid,
                enabled: chosen != null,
                onTap: chosen == null
                    ? null
                    : () => Navigator.of(dialogContext).pop(chosen),
              ),
            ],
          );
        },
      ),
    );
  } finally {
    selection.dispose();
  }
}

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
    addNotice(
      icon: CuIcons.close,
      title: AppL10n.current.launchSettingAddJavaFailTitle,
      content: AppL10n.current.loaderCopyFailed,
    );
    debugPrint('添加加载器失败：$e');
    return null;
  }
}

/// 可嵌入 / 可独立弹窗复用的 Copper 加载器单选列表视图
///
/// - 按「原版[可选] / 本机已下载 / 在线可下载 / 已选本地文件」清晰分组展示；
/// - 兼容状态用 [CuBadge] 标注，不再拼成长括号文本；
/// - 远程版本异步加载与列表切换通过 [AnimatedSize] + [AnimatedSwitcher] 平滑过渡。
class LoaderSelectorView extends StatefulWidget {
  const LoaderSelectorView({
    super.key,
    this.currentLoaderPath,
    this.gameVersion,
    this.gameMajor,
    this.allowNone = false,
    this.selected,
    required this.onSelected,
    this.autoSelectBest = true,
    this.showLocalImportAction = true,
    this.maxListHeight = 230,
  });

  /// 仅供测试：跳过网络请求，直接注入远程 loader 列表
  @visibleForTesting
  static List<({String tag, String url})>? debugRemoteLoaders;

  /// 仅供测试：跳过网络请求，直接注入适配表
  @visibleForTesting
  static LoaderSupport? debugSupport;

  final String? currentLoaderPath;
  final String? gameVersion;
  final int? gameMajor;
  final bool allowNone;
  final LoaderChoice? selected;
  final ValueChanged<LoaderChoice> onSelected;
  final bool autoSelectBest;
  final bool showLocalImportAction;
  final double maxListHeight;

  @override
  State<LoaderSelectorView> createState() => _LoaderSelectorViewState();
}

class _LoaderEntry {
  const _LoaderEntry({
    required this.choice,
    required this.title,
    required this.icon,
    required this.isLocalGroup,
    this.isCurrent = false,
    this.isRecommended = false,
    this.isDownloaded = false,
    this.isRemote = false,
    this.isLocalFile = false,
    this.supported,
  });

  final LoaderChoice choice;
  final String title;
  final IconData icon;
  final bool isLocalGroup;
  final bool isCurrent;
  final bool isRecommended;
  final bool isDownloaded;
  final bool isRemote;
  final bool isLocalFile;
  final bool? supported;
}

class _LoaderSelectorViewState extends State<LoaderSelectorView> {
  List<({String tag, String url})>? _remoteLoaders;
  LoaderSupport? _support;
  LoaderChoice? _selected;
  bool _loadingRemote = true;
  bool _hasAutoSelected = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
    unawaited(_loadRemoteData(isInit: true));
  }

  @override
  void didUpdateWidget(covariant LoaderSelectorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected &&
        !(widget.selected?.sameTargetAs(_selected) ?? _selected == null)) {
      _selected = widget.selected;
    }
  }

  Future<void> _loadRemoteData({bool isInit = false}) async {
    if (!isInit && mounted) {
      setState(() => _loadingRemote = true);
    }
    final List<({String tag, String url})> releases;
    final LoaderSupport? support;
    if (LoaderSelectorView.debugRemoteLoaders != null) {
      await Future<void>.delayed(Duration.zero);
      releases = LoaderSelectorView.debugRemoteLoaders!;
      support = LoaderSelectorView.debugSupport;
    } else {
      final results = await Future.wait<Object?>([
        LoaderLibrary.fetchReleases(),
        LoaderSupport.load(refresh: !isInit),
      ]);
      releases = results[0] as List<({String tag, String url})>;
      support = results[1] as LoaderSupport?;
    }
    if (!mounted) return;
    setState(() {
      _remoteLoaders = releases;
      _support = support;
      _loadingRemote = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeAutoSelect();
    });
  }

  bool? _supported(String? loaderVersion) => _support?.supports(
    loaderVersion: loaderVersion,
    gameVersion: widget.gameVersion,
    gameMajor: widget.gameMajor,
  );

  List<_LoaderEntry> _buildEntries(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localVersions = LoaderLibrary.localVersions();
    final current = widget.currentLoaderPath == null
        ? null
        : p.normalize(widget.currentLoaderPath!);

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

    final entries = <_LoaderEntry>[];
    var recommending = true;

    if (widget.allowNone) {
      entries.add(
        _LoaderEntry(
          choice: const LoaderChoice.none(),
          title: l10n.loaderNoneVanilla,
          icon: CuIcons.rocket,
          isLocalGroup: true,
        ),
      );
    }

    if (_selected?.localFile case final pickedPath?) {
      entries.add(
        _LoaderEntry(
          choice: LoaderChoice.localFile(pickedPath),
          title: p.basename(pickedPath),
          icon: CuIcons.folder,
          isLocalGroup: true,
          isLocalFile: true,
        ),
      );
    }

    for (final jar in localJars) {
      final version = LoaderLibrary.versionOf(jar);
      final supported = _supported(version);
      final isRecommended = supported == true && recommending;
      if (isRecommended) recommending = false;
      final isCurrent = p.normalize(jar.path) == current;
      entries.add(
        _LoaderEntry(
          choice: LoaderChoice.library(jar.path),
          title: version != null && version.isNotEmpty
              ? 'Copper $version'
              : p.basename(jar.path),
          icon: supported == false ? CuIcons.warning : CuIcons.checkCircle,
          isLocalGroup: true,
          isCurrent: isCurrent,
          isRecommended: isRecommended,
          isDownloaded: true,
          supported: supported,
        ),
      );
    }

    for (final release in remoteOnly) {
      final supported = _supported(release.tag);
      final isRecommended = supported == true && recommending;
      if (isRecommended) recommending = false;
      entries.add(
        _LoaderEntry(
          choice: LoaderChoice.download(tag: release.tag, url: release.url),
          title: 'Copper ${release.tag}',
          icon: supported == false ? CuIcons.warning : CuIcons.download,
          isLocalGroup: false,
          isRecommended: isRecommended,
          isRemote: true,
          supported: supported,
        ),
      );
    }

    return entries;
  }

  void _maybeAutoSelect() {
    if (!widget.autoSelectBest || _hasAutoSelected || _selected != null) {
      return;
    }
    if (!mounted) return;
    final entries = _buildEntries(context);
    if (entries.isEmpty) return;

    final recommended = entries.where((e) => e.isRecommended).firstOrNull;
    final firstValid = entries
        .where((e) => !e.choice.useNone && e.supported != false)
        .firstOrNull;
    final target = recommended ?? firstValid ?? entries.first;
    _hasAutoSelected = true;
    _select(target.choice);
  }

  void _select(LoaderChoice choice) {
    if (choice.sameTargetAs(_selected)) return;
    setState(() => _selected = choice);
    widget.onSelected(choice);
  }

  Future<void> _pickLocalFile() async {
    final picked = await PathSelector.selectFile(
      acceptedTypeGroups: const [loaderJarTypeGroup],
    );
    if (picked == null || !mounted) return;
    _hasAutoSelected = true;
    _select(LoaderChoice.localFile(picked));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final skin = cuSkinOf(context);
    final l10n = AppLocalizations.of(context);
    final entries = _buildEntries(context);

    final hasCandidate = entries.any((e) => !e.choice.useNone);
    final anySupported = entries.any((e) => e.supported == true);
    final anyUnsupported = entries.any((e) => e.supported == false);
    final showNoCompatWarn =
        widget.gameVersion != null &&
        !_loadingRemote &&
        hasCandidate &&
        !anySupported &&
        anyUnsupported;

    final localEntries = entries.where((e) => e.isLocalGroup).toList();
    final remoteEntries = entries.where((e) => !e.isLocalGroup).toList();
    final showSectionHeaders =
        localEntries.isNotEmpty && remoteEntries.isNotEmpty;

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Text(
            widget.gameVersion == null
                ? l10n.loaderMinCompatDesc('${Mindustry.loaderMinRelease}')
                : l10n.loaderGameCompatDesc('${widget.gameVersion}'),
            style: CuType.caption.copyWith(
              color: skin.textSecondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          if (showNoCompatWarn)
            CuNotice(
              text: l10n.loaderNoCompatWarn('${widget.gameVersion}'),
              tone: CuNoticeTone.warning,
            ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: entries.isEmpty
                ? _buildEmptyOrLoading(context, colors, skin, l10n)
                : _buildListBox(
                    context,
                    colors,
                    skin,
                    l10n,
                    localEntries: localEntries,
                    remoteEntries: remoteEntries,
                    showSectionHeaders: showSectionHeaders,
                  ),
          ),
          if (widget.showLocalImportAction)
            Row(
              children: [
                CuButton(
                  label: l10n.loaderPickLocal,
                  icon: CuIcons.folder,
                  kind: CuButtonKind.plain,
                  size: CuButtonSize.compact,
                  onTap: () => unawaited(_pickLocalFile()),
                ),
                const Spacer(),
                if (!_loadingRemote)
                  CuButton(
                    label: l10n.commonRefresh,
                    icon: CuIcons.refresh,
                    kind: CuButtonKind.plain,
                    size: CuButtonSize.compact,
                    onTap: () => unawaited(_loadRemoteData()),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyOrLoading(
    BuildContext context,
    AppColors colors,
    CuSkin skin,
    AppLocalizations l10n,
  ) {
    if (_loadingRemote) {
      return Container(
        key: const ValueKey('loader-loading'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.section,
        ),
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSpacing.related,
          children: [
            const DotMatrixLoading(size: 32),
            Text(
              l10n.loaderQueryingRemote,
              style: CuType.caption.copyWith(color: skin.textSecondary),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('loader-empty'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.group,
      ),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(CuIcons.wifiOff, size: AppIconSize.item, color: colors.itemHint),
          Expanded(
            child: Text(
              l10n.loaderRemoteEmpty,
              style: CuType.caption.copyWith(color: skin.textSecondary),
            ),
          ),
          CuButton(
            label: l10n.commonRetry,
            icon: CuIcons.refresh,
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            onTap: () => unawaited(_loadRemoteData()),
          ),
        ],
      ),
    );
  }

  Widget _buildListBox(
    BuildContext context,
    AppColors colors,
    CuSkin skin,
    AppLocalizations l10n, {
    required List<_LoaderEntry> localEntries,
    required List<_LoaderEntry> remoteEntries,
    required bool showSectionHeaders,
  }) {
    final rows = <Widget>[];

    void addGroup(String? header, List<_LoaderEntry> group) {
      if (group.isEmpty) return;
      if (header != null) {
        if (rows.isNotEmpty) {
          rows.add(
            Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
          );
        }
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.tight,
              AppSpacing.group,
              AppSpacing.inline,
            ),
            child: Text(
              header,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.itemHint,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
      for (var i = 0; i < group.length; i++) {
        if (i > 0 || (header == null && rows.isNotEmpty)) {
          rows.add(
            Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
          );
        }
        rows.add(_buildEntryTile(context, colors, l10n, group[i]));
      }
    }

    addGroup(showSectionHeaders ? l10n.loaderSectionInstalled : null, localEntries);
    addGroup(showSectionHeaders ? l10n.loaderSectionRemote : null, remoteEntries);

    if (_loadingRemote) {
      rows.add(
        Divider(
          height: AppBorderWidth.hairline,
          thickness: AppBorderWidth.hairline,
          color: colors.border,
        ),
      );
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: AppSpacing.related,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacing.tight,
            children: [
              const DotMatrixLoading(size: 28),
              Text(
                l10n.loaderQueryingRemote,
                style: CuType.caption.copyWith(color: skin.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      key: ValueKey('loader-list-${localEntries.length}-${remoteEntries.length}-$_loadingRemote'),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.itemShape,
        child: CuListTileStyle(
          borderRadius: BorderRadius.zero,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxListHeight),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryTile(
    BuildContext context,
    AppColors colors,
    AppLocalizations l10n,
    _LoaderEntry entry,
  ) {
    final isSelected = entry.choice.sameTargetAs(_selected);
    final badges = <Widget>[
      if (entry.isCurrent)
        CuBadge(label: l10n.loaderBadgeCurrent, tone: CuBadgeTone.accent),
      if (entry.isRecommended)
        CuBadge(label: l10n.loaderBadgeRecommended, tone: CuBadgeTone.accent),
      if (entry.isDownloaded && !entry.isCurrent)
        CuBadge(label: l10n.loaderBadgeInstalled, tone: CuBadgeTone.success),
      if (entry.isRemote)
        CuBadge(label: l10n.loaderBadgeDownload, tone: CuBadgeTone.neutral),
      if (entry.isLocalFile)
        CuBadge(label: l10n.loaderBadgeLocal, tone: CuBadgeTone.neutral),
      if (entry.supported == false)
        CuBadge(label: l10n.loaderBadgeIncompatible, tone: CuBadgeTone.danger),
    ];

    return CuListTile(
      selected: isSelected,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.tight + 2,
      ),
      leading: Icon(
        entry.icon,
        size: AppIconSize.item,
        color: entry.supported == false
            ? cuSkinOf(context).dangerText
            : isSelected
            ? colors.interactive
            : colors.itemSecondary,
      ),
      title: Text(
        entry.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          ...badges,
          AnimatedOpacity(
            opacity: isSelected ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 160),
            child: Icon(
              CuIcons.check,
              size: AppIconSize.inline + 2,
              color: colors.interactive,
            ),
          ),
        ],
      ),
      onTap: () => _select(entry.choice),
    );
  }
}
