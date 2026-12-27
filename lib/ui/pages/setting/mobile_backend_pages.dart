import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/angle_library.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/material.dart';

import 'mobile_runtime_page.dart';

/// APK 运行环境二级页（ART 后端：组件管理 + 调试日志）
class MobileArtRuntimePage extends StatefulWidget {
  const MobileArtRuntimePage({super.key});

  @override
  State<MobileArtRuntimePage> createState() => _MobileArtRuntimePageState();
}

class _MobileArtRuntimePageState extends State<MobileArtRuntimePage> {
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _options = BridgeRuntimeOptions.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        VersionSettingCard(
          enterKey: 'mobile-art-options',
          order: 0,
          enterEpoch: 0,
          title: l10n.launchSettingArtBackendTitle,
          subtitle: isZh ? '仅影响 APK 版本' : 'Applies to APK builds only',
          showDividers: false,
          children: [
            VersionSettingRow(
              title: l10n.launchSettingArtDebugTitle,
              description: isZh
                  ? '启动出错时输出更详细的排查日志'
                  : 'Emit extra diagnostics when launching APK builds',
              controlMinWidth: 52,
              narrow: VersionSettingRow.isNarrowLayout(context),
              control: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.tight,
                children: [
                  HelpLinkButton(
                    anchor: HelpAnchor.artBackend,
                    tooltip: isZh ? '查看 ART 运行方式说明' : 'Learn about ART runtime',
                  ),
                  CuSwitch(
                    value: _options.androidWrapperDebug,
                    onChanged: (value) {
                      setState(() => _options.androidWrapperDebug = value);
                      unawaited(_options.save());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const MobileRuntimeSection(
          startOrder: 1,
          enterEpoch: 0,
          filter: MobileRuntimeBackendFilter.art,
          showPlatformWarning: true,
        ),
        const ShellBottomNavSpacer(),
      ],
    );
  }
}

/// JAR 运行环境二级页（JVM 后端：渲染/ANGLE + 组件管理 + 折叠的高级与调试）
class MobileJvmRuntimePage extends StatefulWidget {
  const MobileJvmRuntimePage({super.key});

  @override
  State<MobileJvmRuntimePage> createState() => _MobileJvmRuntimePageState();
}

class _MobileJvmRuntimePageState extends State<MobileJvmRuntimePage> {
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  List<AngleEntry> _angleEntries = const [];
  bool _advancedExpanded = false;

  late final TextEditingController _jvmArgsController = TextEditingController(
    text: config.setting.launchOptions.javaOptions.jvmParameter,
  );
  late final TextEditingController _extraArgsController;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _options = BridgeRuntimeOptions.load();
      _angleEntries = AngleLibrary.listEntries();
    }
    _extraArgsController = TextEditingController(
      text: _options.bridgeExtraArgs,
    );
  }

  @override
  void dispose() {
    _persistJvmArgs();
    _persistExtraArgs();
    _jvmArgsController.dispose();
    _extraArgsController.dispose();
    super.dispose();
  }

  void _persistJvmArgs() {
    final text = _jvmArgsController.text;
    final javaOptions = config.setting.launchOptions.javaOptions;
    if (javaOptions.jvmParameter == text) return;
    javaOptions.jvmParameter = text;
    config.save();
  }

  void _persistExtraArgs() {
    if (!Platform.isAndroid) return;
    final text = _extraArgsController.text.trim();
    if (_options.bridgeExtraArgs == text) return;
    _options.bridgeExtraArgs = text;
    unawaited(_options.save());
  }

  void _reloadOptions() {
    if (!mounted || !Platform.isAndroid) return;
    setState(() {
      _options = BridgeRuntimeOptions.load();
      _angleEntries = AngleLibrary.listEntries();
    });
  }

  Future<String?> _promptAngleName({
    required String title,
    required String message,
    required String hint,
    required String initialValue,
  }) async {
    var draft = initialValue;
    final l10n = AppLocalizations.of(context);
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.content,
      title: title,
      message: message,
      content: _RuntimeAngleNameField(
        initialValue: initialValue,
        hint: hint,
        onChanged: (value) => draft = value,
      ),
      actions: [
        CuDialogAction(label: l10n.commonCancel),
        CuDialogAction(
          label: l10n.commonConfirm,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    if (!confirmed) return null;
    final trimmed = draft.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _importAngle({bool fromDirectory = false}) async {
    try {
      final path = fromDirectory
          ? await PathSelector.selectDirectory()
          : await PathSelector.selectFile(
              acceptedTypeGroups: const [
                XTypeGroup(
                  label: 'ANGLE Archive',
                  extensions: ['zip', 'apk', 'tar', 'gz', 'xz', 'tgz'],
                ),
              ],
            );
      if (path == null || path.isEmpty || !mounted) return;
      final suggested = AngleLibrary.suggestImportName(path);
      final chosenName = await _promptAngleName(
        title: AppL10n.current.mrAngleNameDialogTitle,
        message: AppL10n.current.mrAngleNameDialogMsg,
        hint: AppL10n.current.mrAngleNameDialogHint,
        initialValue: suggested,
      );
      if (chosenName == null || !mounted) return;
      final importedName = await AngleLibrary.importAngle(
        path,
        name: chosenName,
      );
      _options.bridgeAngle = false;
      _options.bridgeAnglePath = AngleLibrary.managedKey(importedName);
      await _options.save();
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAngleSuccess(importedName),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      _reloadOptions();
    } on PayloadImportException catch (error) {
      if (!mounted) return;
      showToast(
        context: context,
        text: error.message,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAngleFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _renameAngle(AngleEntry entry) async {
    final chosenName = await _promptAngleName(
      title: AppL10n.current.mrRenameAngleTitle,
      message: AppL10n.current.mrAngleNameDialogMsg,
      hint: AppL10n.current.mrAngleNameDialogHint,
      initialValue: entry.name,
    );
    if (chosenName == null || chosenName == entry.name || !mounted) return;
    try {
      final renamed = await AngleLibrary.renameEntry(entry.name, chosenName);
      if (!renamed) return;
      final newName = AngleLibrary.sanitizeName(chosenName);
      final oldKey = AngleLibrary.managedKey(entry.name);
      final newKey = AngleLibrary.managedKey(newName);
      for (final fold in config.versionOptions.versionFolds) {
        for (final version in fold.versions) {
          final params = BridgeLaunchParams.loadFor(version);
          if (params.anglePath == oldKey) {
            await BridgeLaunchParams.saveFor(
              version,
              glMode: params.glModeOverride,
              angle: params.angleOverride,
              anglePath: newKey,
              noJvmArgs: params.noJvmArgsOverride,
              logLevel: params.logLevelOverride,
              logcat: params.logcatOverride,
              extraArgs: params.extraArgs,
              bridgeTag: params.bridgeTagOverride,
            );
          }
        }
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameAngleSuccess(newName),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      _reloadOptions();
    } on PayloadImportException catch (error) {
      if (!mounted) return;
      showToast(
        context: context,
        text: error.message,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameAngleFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  void _confirmDeleteAngle(AngleEntry entry) {
    final l10n = AppLocalizations.of(context);
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: l10n.mrDeleteVersionConfirmTitle(entry.name),
      message: l10n.mrDeleteVersionConfirmMsg,
      actions: [
        CuDialogAction(label: l10n.commonCancel),
        CuDialogAction(
          label: l10n.commonDelete,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            final ok = await AngleLibrary.deleteEntry(entry.name);
            if (!mounted) return;
            if (ok) {
              showToast(
                context: context,
                text: AppL10n.current.mrDeletedVersionToast(entry.name),
                icon: CuIcons.check,
                tone: CuNoticeTone.success,
              );
            }
            _reloadOptions();
          },
        ),
      ],
    );
  }

  Widget _buildAngleBlock(AppLocalizations l10n, bool isZh) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final activeManagedName = AngleLibrary.nameFromKey(
      _options.bridgeAnglePath,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        if (_angleEntries.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              Text(
                l10n.mrInstalledVersionsTitle,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
              for (final entry in _angleEntries)
                Row(
                  spacing: AppSpacing.related,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                            ),
                          ),
                          Text(
                            l10n.mrAngleEntrySub(
                              '${entry.soCount}',
                              formatBytes(entry.bytes),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (entry.name == activeManagedName)
                      CuBadge(
                        label: l10n.commonCurrent,
                        tone: CuBadgeTone.success,
                      ),
                    CuIconButton.compact(
                      icon: CuIcons.edit,
                      hint: l10n.commonRename,
                      onTap: () => _renameAngle(entry),
                    ),
                    CuIconButton.compact(
                      icon: CuIcons.trash,
                      hint: l10n.commonDelete,
                      onTap: () => _confirmDeleteAngle(entry),
                    ),
                  ],
                ),
            ],
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final archiveBtn = CuButton(
              label: l10n.mrImportAngleArchiveBtn,
              icon: CuIcons.fileOpen,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importAngle(fromDirectory: false),
            );
            final dirBtn = CuButton(
              label: l10n.mrImportAngleDirBtn,
              icon: CuIcons.folder,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importAngle(fromDirectory: true),
            );
            if (constraints.maxWidth < 420) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [archiveBtn, dirBtn],
              );
            }
            return Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: archiveBtn),
                Expanded(child: dirBtn),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildGraphicsCard(AppLocalizations l10n, bool isZh) {
    final managedName = AngleLibrary.nameFromKey(_options.bridgeAnglePath);
    final hasLegacyCustom =
        _options.bridgeAnglePath.isNotEmpty && managedName == null;
    final angleValue = hasLegacyCustom
        ? 'legacy_custom'
        : managedName != null
        ? AngleLibrary.managedKey(managedName)
        : _options.bridgeAngle
        ? 'system'
        : 'off';
    final managedNames = <String>[
      for (final entry in _angleEntries) entry.name,
      if (managedName != null &&
          !_angleEntries.any((entry) => entry.name == managedName))
        managedName,
    ];

    return VersionSettingCard(
      enterKey: 'mobile-jvm-graphics',
      order: 0,
      enterEpoch: 0,
      title: isZh ? '画面与渲染' : 'Graphics & Rendering',
      subtitle: isZh ? '仅影响 JAR 版本' : 'Applies to JAR builds only',
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.tight,
          children: [
            Row(
              spacing: AppSpacing.inline,
              children: [
                Text(
                  l10n.launchSettingBridgeRendererTitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.of(context).itemPrimary,
                  ),
                ),
                HelpLinkButton(
                  anchor: HelpAnchor.glRenderer,
                  tooltip: isZh ? '查看渲染模式说明' : 'Learn about renderer modes',
                ),
              ],
            ),
            Text(
              isZh ? '默认自动即可，画面异常时再切换' : 'Keep Auto unless rendering looks broken',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.of(context).itemHint,
              ),
            ),
            AdaptiveSelect<BridgeGlMode>(
              options: [
                CuSelectOption(
                  value: BridgeGlMode.auto,
                  label: l10n.bridgeGlModeAuto,
                ),
                const CuSelectOption(value: BridgeGlMode.gl3, label: 'GL3'),
                const CuSelectOption(value: BridgeGlMode.gl2, label: 'GL2'),
              ],
              value: _options.bridgeGlMode,
              onChanged: (mode) {
                setState(() => _options.bridgeGlMode = mode);
                unawaited(_options.save());
              },
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.tight,
          children: [
            Row(
              spacing: AppSpacing.inline,
              children: [
                Text(
                  l10n.launchSettingBridgeAngleSourceTitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.of(context).itemPrimary,
                  ),
                ),
                HelpLinkButton(
                  anchor: HelpAnchor.angle,
                  tooltip: isZh ? '查看 ANGLE 说明' : 'Learn about ANGLE',
                ),
              ],
            ),
            Text(
              isZh
                  ? '花屏、黑屏或闪退时可尝试开启'
                  : 'Try enabling for glitches, black screens, or crashes',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.of(context).itemHint,
              ),
            ),
            CuSelect<String>(
              value: angleValue,
              expanded: true,
              options: [
                CuSelectOption<String>(
                  value: 'off',
                  label: l10n.angleModeOff,
                ),
                CuSelectOption<String>(
                  value: 'system',
                  label: l10n.angleModeSystem,
                ),
                for (final name in managedNames)
                  CuSelectOption<String>(
                    value: AngleLibrary.managedKey(name),
                    label: l10n.angleModeManaged(name),
                  ),
                if (hasLegacyCustom)
                  CuSelectOption<String>(
                    value: 'legacy_custom',
                    label: l10n.angleModeCustomPath,
                  ),
              ],
              onChanged: (value) {
                if (value == 'legacy_custom') return;
                setState(() {
                  if (value == 'off') {
                    _options.bridgeAngle = false;
                    _options.bridgeAnglePath = '';
                  } else if (value == 'system') {
                    _options.bridgeAngle = true;
                    _options.bridgeAnglePath = '';
                  } else {
                    _options.bridgeAngle = false;
                    _options.bridgeAnglePath = value;
                  }
                });
                unawaited(_options.save());
              },
            ),
          ],
        ),
        _buildAngleBlock(l10n, isZh),
      ],
    );
  }

  Widget _buildAdvancedCard(AppLocalizations l10n, bool isZh) {
    final narrow = VersionSettingRow.isNarrowLayout(context);
    return VersionSettingCard(
      enterKey: 'mobile-jvm-advanced',
      order: 1,
      enterEpoch: 0,
      title: isZh ? '高级与调试' : 'Advanced & Debugging',
      subtitle: isZh ? '日常无需改动，排查问题时使用' : 'Only needed for troubleshooting',
      showDividers: false,
      children: [
        CuButton(
          kind: CuButtonKind.plain,
          icon: _advancedExpanded ? CuIcons.chevronUp : CuIcons.chevronDown,
          label: _advancedExpanded
              ? (isZh ? '收起高级选项' : 'Hide advanced options')
              : (isZh ? '展开高级选项' : 'Show advanced options'),
          expanded: true,
          onTap: () => setState(() => _advancedExpanded = !_advancedExpanded),
        ),
        CuExpand(
          expanded: _advancedExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                VersionSettingRow(
                  title: l10n.launchSettingBridgeNoJvmArgsTitle,
                  description: isZh
                      ? '仅保留下方自定义参数（排查时用）'
                      : 'Keep only custom flags below',
                  controlMinWidth: 52,
                  narrow: narrow,
                  control: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.tight,
                    children: [
                      HelpLinkButton(anchor: HelpAnchor.jvmArgs),
                      CuSwitch(
                        value: _options.bridgeNoJvmArgs,
                        onChanged: (value) {
                          setState(() => _options.bridgeNoJvmArgs = value);
                          unawaited(_options.save());
                        },
                      ),
                    ],
                  ),
                ),
                VersionSettingRow(
                  title: l10n.launchSettingBridgeLogLevelTitle,
                  description: isZh
                      ? '平时保持标准，报错时再调高'
                      : 'Keep Standard unless reporting a bug',
                  controlWidth: VersionSettingRow.controlWidthWide,
                  narrow: narrow,
                  control: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.tight,
                    children: [
                      HelpLinkButton(anchor: HelpAnchor.logging),
                      Flexible(
                        child: AdaptiveSelect<BridgeLogLevel>(
                          options: [
                            CuSelectOption(
                              value: BridgeLogLevel.normal,
                              label: l10n.bridgeLogLevelNormal,
                            ),
                            CuSelectOption(
                              value: BridgeLogLevel.debug,
                              label: l10n.bridgeLogLevelDebug,
                            ),
                            CuSelectOption(
                              value: BridgeLogLevel.verbose,
                              label: l10n.bridgeLogLevelVerbose,
                            ),
                          ],
                          value: _options.bridgeLogLevel,
                          onChanged: (level) {
                            setState(() => _options.bridgeLogLevel = level);
                            unawaited(_options.save());
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                VersionSettingRow(
                  title: l10n.launchSettingBridgeLogcatTitle,
                  description: isZh
                      ? '同步写入系统日志，方便抓崩溃信息'
                      : 'Mirror logs to Android logcat',
                  controlMinWidth: 52,
                  narrow: narrow,
                  control: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.tight,
                    children: [
                      HelpLinkButton(anchor: HelpAnchor.logging),
                      CuSwitch(
                        value: _options.bridgeLogcat,
                        onChanged: (value) {
                          setState(() => _options.bridgeLogcat = value);
                          unawaited(_options.save());
                        },
                      ),
                    ],
                  ),
                ),
                VersionSettingRow(
                  title: l10n.launchSettingJvmArgsTitle,
                  description: isZh
                      ? '日常留空，按需填写自定义参数'
                      : 'Leave empty for default flags',
                  stacked: true,
                  narrow: narrow,
                  control: CuTextField(
                    controller: _jvmArgsController,
                    hint: l10n.launchSettingJvmArgsHint,
                    maxLines: 3,
                    minLines: 3,
                    onSubmitted: (_) => _persistJvmArgs(),
                  ),
                ),
                VersionSettingRow(
                  title: l10n.launchSettingBridgeExtraArgsTitle,
                  description: isZh
                      ? '排查问题时填写，平时留空'
                      : 'Leave empty unless troubleshooting',
                  stacked: true,
                  narrow: narrow,
                  control: CuTextField(
                    controller: _extraArgsController,
                    hint: l10n.vsBridgeExtraArgsHint,
                    maxLines: 2,
                    minLines: 2,
                    onSubmitted: (_) => _persistExtraArgs(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        _buildGraphicsCard(l10n, isZh),
        _buildAdvancedCard(l10n, isZh),
        MobileRuntimeSection(
          startOrder: 2,
          enterEpoch: 0,
          filter: MobileRuntimeBackendFilter.jvm,
          showPlatformWarning: true,
          onRuntimeChanged: _reloadOptions,
        ),
        const ShellBottomNavSpacer(),
      ],
    );
  }
}

class _RuntimeAngleNameField extends StatefulWidget {
  const _RuntimeAngleNameField({
    required this.initialValue,
    required this.hint,
    required this.onChanged,
  });

  final String initialValue;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_RuntimeAngleNameField> createState() => _RuntimeAngleNameFieldState();
}

class _RuntimeAngleNameFieldState extends State<_RuntimeAngleNameField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CuTextField(
      controller: _controller,
      hint: widget.hint,
      maxLines: 1,
      onChanged: widget.onChanged,
    );
  }
}
