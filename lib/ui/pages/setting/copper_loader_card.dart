import 'dart:io';

import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/runtime_version_download_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

const _followLatest = '';

/// 独立的「Copper 模组加载器」全局管理卡片：
/// 全局默认版本选择即当前版本，点击下载按钮弹窗拉取并选择远端版本，支持本地导入与删除
class CopperLoaderSettingCard extends StatefulWidget {
  const CopperLoaderSettingCard({
    super.key,
    required this.order,
    this.enterEpoch = 0,
  });

  final int order;
  final int enterEpoch;

  @override
  State<CopperLoaderSettingCard> createState() =>
      _CopperLoaderSettingCardState();
}

class _CopperLoaderSettingCardState extends State<CopperLoaderSettingCard> {
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  List<File> _localLoaders = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final options = BridgeRuntimeOptions.load();
    final local = LoaderLibrary.list();
    if (!mounted) return;
    setState(() {
      _options = options;
      _localLoaders = local;
    });
  }

  Future<void> _saveOptions() async {
    await _options.save();
    if (!mounted) return;
    setState(() {
      _localLoaders = LoaderLibrary.list();
    });
  }

  Future<void> _openDownloadDialog() async {
    final l10n = AppLocalizations.of(context);
    final installedVersions = {
      for (final jar in _localLoaders)
        if (LoaderLibrary.versionOf(jar) != null) LoaderLibrary.versionOf(jar)!,
    };
    final picked =
        await showRuntimeVersionDownloadDialog<({String tag, String url})>(
          context,
          title: l10n.mrDownloadDialogTitle(l10n.mrLoaderTitle),
          hint: l10n.mrLoaderRemoteDesc,
          fetchOptions: () async {
            final releases = await LoaderLibrary.fetchReleases(limit: 15);
            return [
              for (final release in releases)
                RuntimeDownloadOption(
                  value: release,
                  label: release.tag,
                  installed: installedVersions.contains(release.tag),
                ),
            ];
          },
        );
    if (picked == null || !mounted) return;

    final task = LoaderDownloadTask(
      tag: picked.tag,
      url: picked.url,
      force: true,
    );
    void onTaskChanged() {
      if (task.status == TaskStatus.process) return;
      task.removeListener(onTaskChanged);
      if (mounted) _reload();
    }

    task.addListener(onTaskChanged);
    addTask(task);
    showToast(
      context: context,
      text: AppL10n.current.mrTaskQueued(picked.tag),
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
  }

  Future<void> _importLoader() async {
    try {
      final path = await PathSelector.selectFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Copper Mod Loader', extensions: ['jar']),
        ],
      );
      if (path == null || path.isEmpty) return;
      final importedPath = await LoaderLibrary.importDesktopJar(File(path));
      final ver =
          LoaderLibrary.versionOf(File(importedPath)) ??
          p.basename(importedPath);
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrLoaderImportSuccess(ver),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      _reload();
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrLoaderImportFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  void _confirmDelete(File jar, String label, String? ver) {
    final l10n = AppLocalizations.of(context);
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: l10n.mrDeleteVersionConfirmTitle(label),
      message: l10n.mrDeleteVersionConfirmMsg,
      actions: [
        CuDialogAction(label: l10n.commonCancel),
        CuDialogAction(
          label: l10n.commonDelete,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            final ok = await LoaderLibrary.deleteJar(jar);
            if (ok && ver != null && _options.copperLoaderVersion == ver) {
              _options.copperLoaderVersion = null;
              await _options.save();
            }
            if (!mounted) return;
            if (ok) {
              showToast(
                context: context,
                text: AppL10n.current.mrDeletedVersionToast(label),
                icon: CuIcons.check,
                tone: CuNoticeTone.success,
              );
            }
            _reload();
          },
        ),
      ],
    );
  }

  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460 ||
            constraints.maxWidth < controlMinWidth + 220;
        return VersionSettingRow(
          title: title,
          description: description,
          control: control,
          controlWidth: controlWidth,
          controlMinWidth: controlMinWidth,
          narrow: narrow,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final activeVersion = LoaderLibrary.selectedVersion();
    final localLoaderVersions = <String>{
      for (final jar in _localLoaders)
        if (LoaderLibrary.versionOf(jar) != null) LoaderLibrary.versionOf(jar)!,
      if (_options.copperLoaderVersion != null &&
          _options.copperLoaderVersion!.isNotEmpty)
        _options.copperLoaderVersion!,
    }.toList()..sort((a, b) => LoaderLibrary.compareVersion(b, a));

    final followLatestLabel = activeVersion != null
        ? l10n.mrFollowLatestWithVer(activeVersion)
        : l10n.mrFollowLatestWithVer(l10n.mrNotInstalled);

    return VersionSettingCard(
      enterKey: 'launch-setting-copper-loader',
      order: widget.order,
      enterEpoch: widget.enterEpoch,
      title: l10n.mrLoaderTitle,
      subtitle: l10n.mrLoaderSub,
      dividerAfter: {0, 1, if (_localLoaders.isNotEmpty) 2},
      children: [
        _buildRow(
          title: l10n.mrLoaderDefaultTitle,
          description: l10n.mrLoaderDefaultDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.copperLoaderVersion ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.copperLoaderVersion = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(
                value: _followLatest,
                label: followLatestLabel,
              ),
              for (final ver in localLoaderVersions)
                CuSelectOption(value: ver, label: ver),
            ],
          ),
        ),
        KeyedSubtree(
          key: const ValueKey('mr_loader_vanilla_mode_row'),
          child: _buildRow(
            title: l10n.mrLoaderVanillaModeTitle,
            description: l10n.mrLoaderVanillaModeDesc,
            controlMinWidth: 52,
            control: CuSwitch(
              value: _options.copperLoaderVanillaMode,
              onChanged: (value) {
                _options.copperLoaderVanillaMode = value;
                _saveOptions();
              },
            ),
          ),
        ),
        if (_localLoaders.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              Text(
                l10n.mrInstalledVersionsTitle,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
              for (final jar in _localLoaders)
                Builder(
                  builder: (context) {
                    final ver = LoaderLibrary.versionOf(jar);
                    final label = ver ?? p.basename(jar.path);
                    final isActive =
                        activeVersion != null && ver == activeVersion;
                    final subtitle = jar.existsSync()
                        ? formatBytes(jar.lengthSync())
                        : null;
                    return Row(
                      spacing: AppSpacing.related,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.itemPrimary,
                                ),
                              ),
                              if (subtitle != null)
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.itemHint,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (isActive)
                          CuBadge(
                            label: l10n.commonCurrent,
                            tone: CuBadgeTone.success,
                          ),
                        CuIconButton.compact(
                          icon: CuIcons.trash,
                          hint: l10n.commonDelete,
                          onTap: () => _confirmDelete(jar, label, ver),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        CuButton(
          label: l10n.mrDownloadVersionBtn,
          icon: CuIcons.download,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _openDownloadDialog,
        ),
        CuButton(
          label: l10n.mrLoaderImportBtn,
          icon: CuIcons.fileOpen,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _importLoader,
        ),
      ],
    );
  }
}
