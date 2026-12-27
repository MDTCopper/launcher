import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_error_text.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_pull_task.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/setting_bar/cu_setting_row.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/dialog/cloud_tag_conflict_dialog.dart';
import 'package:copper_launcher/ui/dialog/missing_mods_dialog.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';

/// 账户抽屉里的「云存档总览」：账号云盘总控台
///
/// 按 360px~620px 窄抽屉设计：
/// - 顶部展示全局总开关与账号云盘配额
/// - 进页自动加载云端槽位列表，首行常驻「默认存档」
/// - 每个槽位用紧凑两行卡片明确展示本机关联关系，不再隐式绑到主页选中版本
class CloudOverviewPage extends StatefulWidget {
  const CloudOverviewPage({
    super.key,
    this.embeddedInDrawer = false,
    @visibleForTesting this.initialQuotaForTest,
    @visibleForTesting this.initialSlotsForTest,
  });

  /// 是否内嵌在左抽屉中：内嵌时不自带滚动容器与大外边距，由抽屉统一滚动
  final bool embeddedInDrawer;
  final CloudSaveQuota? initialQuotaForTest;
  final List<CloudSaveSlot>? initialSlotsForTest;

  @override
  State<CloudOverviewPage> createState() => _CloudOverviewPageState();
}

class _CloudOverviewPageState extends State<CloudOverviewPage> {
  CloudSaveQuota? _quota;
  List<CloudSaveSlot>? _cloudSlots;
  bool _loadingQuota = false;
  bool _loadingSlots = false;
  String? _slotsError;

  AccountManager get _accounts => AccountManager.instance;
  bool get _hasTestFixtures =>
      widget.initialQuotaForTest != null || widget.initialSlotsForTest != null;

  @override
  void initState() {
    super.initState();
    _quota = widget.initialQuotaForTest;
    _cloudSlots = widget.initialSlotsForTest;
    _accounts.snapshot.addListener(_onAccountChanged);
    if (!_hasTestFixtures) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_loadAll()));
    }
  }

  @override
  void dispose() {
    _accounts.snapshot.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    if (_accounts.isLoggedIn) {
      unawaited(_loadAll());
      return;
    }
    setState(() {
      _quota = null;
      _cloudSlots = null;
      _slotsError = null;
    });
  }

  Future<void> _loadAll() async {
    try {
      await _accounts.ensureRestored();
    } on Object {
      return;
    }
    if (!mounted) return;
    if (!_accounts.isLoggedIn) {
      setState(() {
        _quota = null;
        _cloudSlots = null;
        _slotsError = null;
      });
      return;
    }
    await Future.wait([_loadQuota(), _loadSlots()]);
  }

  Future<void> _loadQuota() async {
    setState(() => _loadingQuota = true);
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null || !mounted) return;
      final quota = await CloudSaveService.quota(accessToken: token);
      if (mounted) setState(() => _quota = quota);
    } on Object {
      // 容量读取失败不影响槽位列表与开关操作
    } finally {
      if (mounted) setState(() => _loadingQuota = false);
    }
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        if (mounted) {
          setState(() => _slotsError = AppL10n.current.cloudSignInOrCheckNet);
        }
        return;
      }
      final slots = await CloudSaveService.allSlots(accessToken: token);
      if (!mounted) return;
      setState(() => _cloudSlots = slots);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _slotsError = describeMdtbbsError(error));
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  List<Mindustry> get _allLocalVersions => [
    for (final fold in config.versionOptions.versionFolds) ...fold.versions,
  ];

  Mindustry? _firstNonIsolatedVersion() {
    final selected = config.versionOptions.selectedVersion;
    if (selected != null && CloudSaveService.profileIdOf(selected) == 'default') {
      return selected;
    }
    for (final version in _allLocalVersions) {
      if (CloudSaveService.profileIdOf(version) == 'default') {
        return version;
      }
    }
    return null;
  }

  String? _boundProfileOfSlot(CloudSaveSlot slot) =>
      CloudSaveService.profileIdBoundToSlot(slot.id);

  Mindustry? _boundVersionOfSlot(CloudSaveSlot slot) {
    final profile = _boundProfileOfSlot(slot);
    if (profile == null || profile == 'default') return null;
    return CloudSaveService.versionOfProfile(profile);
  }

  bool _isDefaultSlot(CloudSaveSlot slot) =>
      CloudSaveService.isDefaultSlotName(slot.name) ||
      _boundProfileOfSlot(slot) == 'default';

  String _cloudSlotLabel(CloudSaveSlot slot) {
    if (_isDefaultSlot(slot)) return AppL10n.current.cloudDefaultSave;
    final tag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    return tag.isEmpty ? slot.name : tag;
  }

  void _openVersionCloudSetting(Mindustry version) {
    AppNavigation.push(
      versionSettingPageRouteKey,
      arguments: {'version': version, 'initialSection': 2},
    );
  }

  Future<void> _pullSlot(CloudSaveSlot slot) async {
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      if (mounted) {
        showToast(
          context: context,
          text: AppL10n.current.cloudSignInPrompt,
          icon: CuIcons.info,
          tone: CuNoticeTone.info,
        );
      }
      return;
    }

    GameBodyFormat? selectedFormat;
    String? localApkPath;
    final needsNewVersion =
        !_isDefaultSlot(slot) && _boundVersionOfSlot(slot) == null;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (needsNewVersion && isAndroid) {
      final pick = await _pickAndroidPullFormat(slot);
      if (pick == null || !mounted) return;
      selectedFormat = pick.format;
      localApkPath = pick.localApkPath;
    }

    final task = CloudPullTask(
      accessToken: token,
      slot: slot,
      targetBodyFormat: selectedFormat,
      localApkPath: localApkPath,
    );
    task.cancelWhenLoggedOut();
    addTask(task);
    await task.done;
    if (!mounted) return;
    if (task.error == null) {
      showFeedbackNotice(
        context: context,
        icon: CuIcons.cloudDownload,
        title: AppL10n.current.cloudDownloadDoneTitle,
        content: task.result ?? '',
        tone: CuNoticeTone.success,
      );
      setState(() {});
      if (task.apkNeedsCopperBridge) {
        showFeedbackNotice(
          context: context,
          icon: CuIcons.mod,
          title: AppL10n.current.cloudApkCopperMismatchTitle,
          content: AppL10n.current.cloudApkCopperMismatchText,
          tone: CuNoticeTone.warning,
        );
      }
      if (task.missingMods.isNotEmpty) {
        await showMissingModsDialog(context, task.missingMods);
      }
    } else {
      showFeedbackNotice(
        context: context,
        icon: CuIcons.error,
        title: AppL10n.current.cloudDownloadFailedTitle,
        content: removeNewlines('${task.error}'),
        tone: CuNoticeTone.danger,
      );
    }
  }

  /// Android 拉取未关联云存档时：默认使用云存档标记的文件类型，支持转换并处理暂缺在线 APK 源的退路
  Future<({GameBodyFormat format, String? localApkPath})?>
  _pickAndroidPullFormat(CloudSaveSlot slot) async {
    final l10n = AppLocalizations.of(context);
    final release = CloudSaveService.releaseFromSlotName(slot.name);
    final isBe =
        !release.toLowerCase().startsWith('v') &&
        int.tryParse(release) != null &&
        (int.tryParse(release) ?? 0) > 1000;
    final taggedFormat = CloudSaveService.bodyFormatOfSlot(slot);
    final requiresCopper = CloudSaveService.usesCopperLoaderOfSlot(slot);
    final isDesktopOrigin = CloudSaveService.isDesktopOriginOfSlot(slot);
    final plan = resolveCloudBodyFormatPlan(
      taggedFormat: taggedFormat,
      requiresCopperLoader: requiresCopper,
      isAndroid: true,
      isDesktopOrigin: isDesktopOrigin,
    );
    final libraryApk = MindustryBody.findUsableLibraryBody(
      isBe: isBe,
      release: release,
      bodyFormat: GameBodyFormat.apk,
    );

    final selected = ValueNotifier<GameBodyFormat>(plan.defaultFormat);
    final confirmed = await CuDialog.showPanel<GameBodyFormat>(
      context,
      title: l10n.cloudPullFormatTitle,
      icon: CuIcons.cloudDownload,
      maxWidth: 440,
      actions: [
        CuDialogAction<GameBodyFormat>(label: l10n.commonCancel),
        CuDialogAction<GameBodyFormat>(
          label: l10n.commonConfirm,
          style: CuDialogActionStyle.primary,
          onTap: () {},
        ),
      ],
      footerBuilder: (dialogContext) => ValueListenableBuilder<GameBodyFormat>(
        valueListenable: selected,
        builder: (context, current, _) => Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: AppSpacing.related,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: l10n.commonCancel,
              onTap: () => Navigator.of(dialogContext).pop(),
            ),
            CuButton(
              kind: CuButtonKind.solid,
              label: l10n.commonConfirm,
              icon: CuIcons.cloudDownload,
              onTap: () => Navigator.of(dialogContext).pop(current),
            ),
          ],
        ),
      ),
      builder: (dialogContext) {
        final colors = AppColors.of(dialogContext);
        final textTheme = Theme.of(dialogContext).textTheme;
        return ValueListenableBuilder<GameBodyFormat>(
          valueListenable: selected,
          builder: (context, current, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                Wrap(
                  spacing: AppSpacing.tight,
                  runSpacing: AppSpacing.tight,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      taggedFormat != null
                          ? l10n.cloudBodyFormatTagged(
                              isDesktopOrigin
                                  ? l10n.cloudBodyFormatDesktopJar
                                  : taggedFormat.label,
                            )
                          : l10n.cloudBodyFormatUntagged,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (taggedFormat != null)
                      buildBodyFormatBadge(taggedFormat),
                    if (requiresCopper)
                      const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
                  ],
                ),
                Text(
                  plan.requiresBridgeForLoader
                      ? l10n.cloudPullFormatRequiresBridge
                      : plan.isDesktopOriginTag
                      ? l10n.cloudPullFormatDesktopOrigin
                      : l10n.cloudPullFormatRecommendApk,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
                CuSegment(
                  options: [
                    l10n.cloudPullFormatOptionApk,
                    l10n.cloudPullFormatOptionJar,
                  ],
                  value: current == GameBodyFormat.apk ? 0 : 1,
                  onChanged: (index) {
                    selected.value =
                        index == 0 ? GameBodyFormat.apk : GameBodyFormat.jar;
                  },
                ),
                if (current == GameBodyFormat.apk)
                  CuNotice(
                    tone: libraryApk != null
                        ? CuNoticeTone.success
                        : CuNoticeTone.info,
                    text: libraryApk != null
                        ? l10n.cloudPullFormatApkLibraryReady
                        : l10n.cloudPullFormatApkNoSourceHint,
                  ),
                if (current == GameBodyFormat.apk &&
                    plan.requiresBridgeForLoader)
                  CuNotice(
                    tone: CuNoticeTone.warning,
                    text: l10n.vsConvertToApkCopperWarn,
                  ),
              ],
            );
          },
        );
      },
    );
    selected.dispose();
    if (confirmed == null || !mounted) return null;

    if (confirmed == GameBodyFormat.jar) {
      return (format: GameBodyFormat.jar, localApkPath: null);
    }
    if (libraryApk != null) {
      return (format: GameBodyFormat.apk, localApkPath: libraryApk.resolvedJarPath);
    }

    // 暂无在线 APK 下载源且库内无匹配 APK：引导提取已安装 APK、选本地 APK 或改用 JAR 下载
    final source = await CuDialog.showValue<_CloudPullApkSource>(
      context,
      kind: CuDialogKind.confirm,
      title: l10n.cloudPullApkSourceTitle,
      message: l10n.cloudPullApkSourceMsg(release),
      actions: [
        CuDialogAction<_CloudPullApkSource>(label: l10n.commonCancel),
        CuDialogAction<_CloudPullApkSource>(
          label: l10n.cloudPullSwitchToJarBtn,
          value: _CloudPullApkSource.switchToJar,
        ),
        CuDialogAction<_CloudPullApkSource>(
          label: l10n.vsConvertPickLocalApkBtn,
          value: _CloudPullApkSource.localApk,
        ),
        CuDialogAction<_CloudPullApkSource>(
          label: l10n.vsConvertExtractInstalledApkBtn,
          style: CuDialogActionStyle.primary,
          value: _CloudPullApkSource.installedApp,
        ),
      ],
    );
    if (source == null || !mounted) return null;
    if (source == _CloudPullApkSource.switchToJar) {
      return (format: GameBodyFormat.jar, localApkPath: null);
    }
    if (source == _CloudPullApkSource.localApk) {
      final picked = await PathSelector.selectFile(
        confirmButtonText: l10n.vsImportBtn,
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'APK',
            extensions: ['apk'],
            mimeTypes: [
              'application/vnd.android.package-archive',
              'application/octet-stream',
            ],
          ),
        ],
      );
      if (picked == null || picked.trim().isEmpty) return null;
      return (format: GameBodyFormat.apk, localApkPath: picked.trim());
    }

    final extracted = await _extractInstalledApkForPull(l10n);
    if (extracted == null) return null;
    return (format: GameBodyFormat.apk, localApkPath: extracted);
  }

  Future<String?> _extractInstalledApkForPull(AppLocalizations l10n) async {
    final apps = (await AndroidLocalGameImport.listInstalledApps())
        .where((app) => app.canImportApk)
        .toList();
    if (!mounted) return null;
    if (apps.isEmpty) {
      showToast(
        context: context,
        text: l10n.vsConvertNoInstalledApkToast,
        icon: CuIcons.info,
        tone: CuNoticeTone.warning,
      );
      return null;
    }

    AndroidInstalledMindustry? picked;
    if (apps.length == 1) {
      picked = apps.first;
    } else {
      picked = await CuDialog.showPanel<AndroidInstalledMindustry>(
        context,
        title: l10n.verSelAndroidPickAppTitle,
        icon: CuIcons.smartphone,
        maxWidth: 440,
        actions: [
          CuDialogAction<AndroidInstalledMindustry>(label: l10n.commonCancel),
        ],
        builder: (dialogContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (final app in apps)
              CuEntryTile(
                icon: CuIcons.smartphone,
                title: app.displayLabel,
                subtitle: [
                  app.packageName,
                  if (app.versionName != null &&
                      app.versionName!.trim().isNotEmpty)
                    app.versionName!.trim(),
                ].join(' · '),
                onTap: () => Navigator.of(dialogContext).pop(app),
              ),
          ],
        ),
      );
    }
    if (picked == null || !mounted) return null;

    showToast(
      context: context,
      text: l10n.verSelAndroidExtractingApk,
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
    final extracted = await AndroidLocalGameImport.extractInstalledApkToLibrary(
      picked,
    );
    if (extracted == null && mounted) {
      showFeedbackNotice(
        context: context,
        title: l10n.cloudDownloadFailedTitle,
        content: l10n.verSelAndroidExtractFailed,
        tone: CuNoticeTone.danger,
      );
    }
    return extracted;
  }

  Future<Mindustry?> _pickTargetVersionDialog(CloudSaveSlot slot) async {
    final versions = _allLocalVersions;
    if (versions.isEmpty) {
      showToast(
        context: context,
        text: AppL10n.current.cloudNoLocalVersions,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return null;
    }
    final currentBoundId = _boundVersionOfSlot(slot)?.id;
    return CuDialog.showPanel<Mindustry>(
      context,
      title: AppL10n.current.cloudBindExistingTitle,
      icon: CuIcons.link,
      maxWidth: 400,
      contentMaxHeight: 360,
      actions: [CuDialogAction<Mindustry>(label: AppL10n.current.commonCancel)],
      builder: (dialogContext) {
        final colors = AppColors.of(dialogContext);
        final textTheme = Theme.of(dialogContext).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.tight,
          children: [
            Text(
              AppL10n.current.cloudBindPickPrompt(_cloudSlotLabel(slot)),
              style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
            const SizedBox(height: AppSpacing.inline),
            for (final version in versions)
              _VersionPickRow(
                version: version,
                isCurrent: version.id == currentBoundId,
                onTap: () => Navigator.pop(dialogContext, version),
              ),
          ],
        );
      },
    );
  }

  Future<bool> _prepareTagBinding({
    required Mindustry version,
    required CloudSaveSlot slot,
    required String token,
  }) async {
    final cloudTag = CloudSaveService.boundTagOfSlotName(slot.name);
    if (!version.isolation || cloudTag == null || cloudTag == version.tag) {
      return true;
    }
    final choice = await showCloudTagConflictPrompt(
      localTag: version.tag,
      cloudTag: cloudTag,
    );
    if (!mounted || choice == CloudTagChoice.cancel) return false;
    try {
      if (choice == CloudTagChoice.useCloud) {
        await CloudSaveService.adoptCloudTag(version, cloudTag);
        if (!mounted) return false;
        setState(() {});
      } else {
        await CloudSaveService.renameCloudSlotToLocalTag(
          accessToken: token,
          slotId: slot.id,
          version: version,
        );
      }
      return true;
    } catch (error) {
      if (!mounted) return false;
      showFeedbackNotice(
        context: context,
        icon: CuIcons.error,
        title: AppL10n.current.cloudTagProcessFailed,
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
      return false;
    }
  }

  Future<void> _bindSlotToPickedVersion(CloudSaveSlot slot) async {
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      if (mounted) {
        showToast(
          context: context,
          text: AppL10n.current.cloudSignInPrompt,
          icon: CuIcons.info,
          tone: CuNoticeTone.info,
        );
      }
      return;
    }
    final picked = await _pickTargetVersionDialog(slot);
    if (picked == null || !mounted) return;

    if (!picked.isolation &&
        CloudSaveService.boundTagOfSlotName(slot.name) != null) {
      showFeedbackNotice(
        context: context,
        icon: CuIcons.info,
        title: AppL10n.current.cloudUnisolatedTitle,
        content: AppL10n.current.cloudUnisolatedContent,
        tone: CuNoticeTone.info,
      );
    }

    if (!await _prepareTagBinding(version: picked, slot: slot, token: token)) {
      return;
    }

    final profile = CloudSaveService.profileIdOf(picked);
    final current = CloudSaveService.localState(picked);
    final slotProfile = CloudSaveService.profileIdBoundToSlot(slot.id);
    final conflicts = <String>[
      if (current != null && current.slotId != slot.id)
        AppL10n.current.cloudVersionAlreadyBound(picked.tag, current.slotName ?? current.slotId),
      if (slotProfile != null && slotProfile != profile)
        AppL10n.current.cloudSlotAlreadyBound(slotProfile == 'default' ? AppL10n.current.cloudDefaultSave : slotProfile),
    ];

    if (conflicts.isNotEmpty) {
      if (!mounted) return;
      final confirmed = await CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: AppL10n.current.cloudOverwriteBindTitle,
        message:
            '${conflicts.join('；')}。\n${AppL10n.current.cloudOverwriteBindNote}',
        actions: [
          CuDialogAction(label: AppL10n.current.commonCancel),
          CuDialogAction(label: AppL10n.current.cloudConfirmOverwrite, style: CuDialogActionStyle.danger),
        ],
      );
      if (!confirmed || !mounted) return;
    }

    try {
      if (slotProfile != null && slotProfile != profile) {
        await CloudSaveService.discardProfileBinding(slotProfile);
      }
      await CloudSaveService.bindSlot(picked, slot.id, slotName: slot.name);
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.cloudBoundToast(picked.tag),
        icon: CuIcons.link,
        tone: CuNoticeTone.success,
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: CuIcons.error,
        title: AppL10n.current.cloudBindFailedTitle,
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _unbindSlot(CloudSaveSlot slot) async {
    final profile = _boundProfileOfSlot(slot);
    if (profile == null) return;
    final version = CloudSaveService.versionOfProfile(profile);
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.cloudUnbindTitle,
      message: AppL10n.current.cloudUnbindMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.cloudUnbindBtn, style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed || !mounted) return;
    try {
      if (version != null) {
        await CloudSaveService.unbind(version);
      } else {
        await CloudSaveService.discardProfileBinding(profile);
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.cloudUnboundToast,
        icon: CuIcons.linkOff,
        tone: CuNoticeTone.info,
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: CuIcons.error,
        title: AppL10n.current.cloudUnbindFailedTitle,
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _deleteSlot(CloudSaveSlot slot) async {
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.cloudDeleteSlotTitle,
      message: AppL10n.current.cloudDeleteSlotMsg(_cloudSlotLabel(slot)),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.commonDelete, style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed || !mounted) return;
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        if (mounted) {
          showToast(
            context: context,
            text: AppL10n.current.cloudSignInPrompt,
            icon: CuIcons.info,
            tone: CuNoticeTone.info,
          );
        }
        return;
      }
      await CloudSaveService.deleteSlot(accessToken: token, slotId: slot.id);
      if (!mounted) return;
      setState(() {
        _cloudSlots = [
          for (final item in _cloudSlots ?? const <CloudSaveSlot>[])
            if (item.id != slot.id) item,
        ];
      });
      showToast(
        context: context,
        text: AppL10n.current.cloudDeletedToast,
        icon: CuIcons.trash,
        tone: CuNoticeTone.info,
      );
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: CuIcons.error,
        title: AppL10n.current.cloudDeleteFailedTitle,
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = _accounts.isLoggedIn || _hasTestFixtures;
    final panels = <Widget>[
      _buildSwitchPanel(),
      _buildQuotaPanel(loggedIn: loggedIn),
      _buildSlotsPanel(loggedIn: loggedIn),
    ];
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        for (var i = 0; i < panels.length; i++)
          StageItem(
            slot: i,
            transitionBuilder: StageTransitions.depthSlide(distance: 20),
            child: panels[i],
          ),
        // 独立页（非抽屉内嵌）在竖屏滚到底时给底部浮岛让位
        if (!widget.embeddedInDrawer) const ShellBottomNavSpacer(),
      ],
    );
    return CuSingleChildScrollView(
      padding: widget.embeddedInDrawer
          ? const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.group,
              AppSpacing.group,
              AppSpacing.section,
            )
          : const EdgeInsets.all(AppSpacing.group),
      child: content,
    );
  }

  Widget _buildSwitchPanel() {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final enabled = CloudSaveService.globallyEnabled;
    return CuContentPanel(
      title: AppLocalizations.of(context).cloudMasterControlTitle,
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      children: [
        CuSettingRow(
          title: AppLocalizations.of(context).cloudEnableTitle,
          titleWide: 100,
          controlMinWidth: 48,
          control: Align(
            alignment: Alignment.centerRight,
            child: CuSwitch(
              value: enabled,
              onChanged: (value) {
                unawaited(CloudSaveService.setGlobalEnabled(value));
                setState(() {});
              },
            ),
          ),
        ),
        Text(
          enabled
              ? AppLocalizations.of(context).cloudEnableOnDesc
              : AppLocalizations.of(context).cloudEnableOffDesc,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.itemSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildQuotaPanel({required bool loggedIn}) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final quota = _quota;
    final used = (quota?.usedBytes ?? 0).toDouble();
    final limit = (quota?.limitBytes ?? 1).toDouble();
    final logicalBytes = quota?.logicalBytes;

    return CuContentPanel(
      title: AppLocalizations.of(context).cloudQuotaTitle,
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      child: !loggedIn
          ? Text(
              AppLocalizations.of(context).cloudQuotaSignInHint,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.itemHint),
            )
          : quota == null
          ? Text(
              _loadingQuota ? AppLocalizations.of(context).cloudQuotaLoading : AppLocalizations.of(context).cloudQuotaUnavailable,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.itemHint),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                CuPercentBar(
                  total: limit <= 0 ? 1 : limit,
                  segments: [CuPercentBarSegment(value: used)],
                ),
                Text(
                  '${AppLocalizations.of(context).cloudQuotaUsed(formatBytes(quota.usedBytes ?? 0), formatBytes(quota.limitBytes ?? 0))}'
                  '${logicalBytes == null ? '' : AppLocalizations.of(context).cloudQuotaSnapshots(formatBytes(logicalBytes))}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
                Text(
                  AppLocalizations.of(context).cloudQuotaSlots(quota.slotsUsed ?? 0, quota.slotsLimit ?? 0, formatBytes(quota.maxFileSizeBytes ?? 0)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSlotsPanel({required bool loggedIn}) {
    final slots = _cloudSlots;
    final defaultSlot = slots?.cast<CloudSaveSlot?>().firstWhere(
      (s) => s != null && _isDefaultSlot(s),
      orElse: () => null,
    );
    final otherSlots = [
      for (final slot in slots ?? const <CloudSaveSlot>[])
        if (!_isDefaultSlot(slot)) slot,
    ];

    return CuContentPanel(
      title: AppLocalizations.of(context).cloudSlotsTitle,
      subtitle: AppLocalizations.of(context).cloudSlotsSub,
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      trailing: loggedIn
          ? CuIconButton(
              icon: CuIcons.refresh,
              hint: AppLocalizations.of(context).cloudRefreshSlotsHint,
              enabled: !_loadingSlots,
              onTap: () => unawaited(_loadAll()),
            )
          : null,
      children: [
        _buildDefaultSlotCard(defaultSlot),
        SectionStage.section(
          stageId: !loggedIn
              ? 'co_logged_out'
              : (_loadingSlots && slots == null)
              ? 'co_loading'
              : (_slotsError != null && slots == null)
              ? 'co_error'
              : otherSlots.isEmpty
              ? 'co_empty'
              : 'co_ready',
          animateHeight: true,
          clipContent: false,
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.depthSlide(
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: !loggedIn
                ? CuEmptyState(
                    icon: CuIcons.cloudOff,
                    title: AppLocalizations.of(context).cloudSignInEmptyTitle,
                    message: AppLocalizations.of(context).cloudSignInEmptyMsg,
                  )
                : (_loadingSlots && slots == null)
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.group,
                    ),
                    child: CuLoadingState(
                      message: AppLocalizations.of(context).cloudLoadingSlots,
                    ),
                  )
                : (_slotsError != null && slots == null)
                ? CuErrorState(
                    title: AppLocalizations.of(context).cloudLoadSlotsFailedTitle,
                    message: _slotsError,
                    action: CuButton(
                      label: AppLocalizations.of(context).commonRetry,
                      icon: CuIcons.refresh,
                      kind: CuButtonKind.plain,
                      onTap: () => unawaited(_loadSlots()),
                    ),
                  )
                : otherSlots.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.tight),
                    child: Text(
                      AppLocalizations.of(context).cloudNoOtherSlots,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.of(context).itemHint,
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final slot in otherSlots) _buildSlotCard(slot),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  /// 常驻首行：默认存档（紧凑两行卡）
  Widget _buildDefaultSlotCard(CloudSaveSlot? defaultSlot) {
    final defaultVersion = _firstNonIsolatedVersion();
    final updatedAt =
        defaultSlot?.currentSnapshot?.createdAt ?? defaultSlot?.updatedAt;
    final timeText = updatedAt == null ? null : timeSince(updatedAt.toLocal());

    final badgeLabel = defaultSlot != null
        ? AppLocalizations.of(context).cloudBadgeInCloud
        : (defaultVersion != null &&
                  CloudSaveService.localState(defaultVersion) != null)
              ? AppLocalizations.of(context).cloudBadgeRecorded
              : AppLocalizations.of(context).cloudBadgeNotUploaded;
    final badgeTone = defaultSlot != null
        ? CuBadgeTone.success
        : CuBadgeTone.neutral;

    final relationText = defaultVersion != null
        ? AppLocalizations.of(context).cloudDefaultBoundUnisolated(defaultVersion.tag)
        : AppLocalizations.of(context).cloudDefaultSharedHint;

    final menuItems = <CuMenuItem>[
      if (defaultSlot != null)
        CuMenuItem(
          label: AppLocalizations.of(context).cloudPullToDefault,
          icon: CuIcons.download,
          onSelected: () => unawaited(_pullSlot(defaultSlot)),
        ),
      if (defaultVersion != null)
        CuMenuItem(
          label: AppLocalizations.of(context).cloudOpenCloudSettings,
          icon: CuIcons.tune,
          onSelected: () => _openVersionCloudSetting(defaultVersion),
        ),
      if (defaultSlot != null)
        CuMenuItem(
          label: AppLocalizations.of(context).cloudDeleteSlotBtn,
          icon: CuIcons.trash,
          danger: true,
          onSelected: () => unawaited(_deleteSlot(defaultSlot)),
        ),
    ];

    return _SlotCompactCard(
      title: AppLocalizations.of(context).cloudDefaultSave,
      badgeLabel: badgeLabel,
      badgeTone: badgeTone,
      bodyFormat: defaultSlot == null
          ? null
          : CloudSaveService.bodyFormatOfSlot(defaultSlot),
      usesCopperLoader: defaultSlot != null &&
          CloudSaveService.usesCopperLoaderOfSlot(defaultSlot),
      timeText: timeText,
      relationText: relationText,
      action: defaultVersion != null
          ? CuButton(
              label: AppLocalizations.of(context).cloudOpenSettingsShort,
              icon: CuIcons.tune,
              kind: CuButtonKind.plain,
              onTap: () => _openVersionCloudSetting(defaultVersion),
            )
          : (defaultSlot != null
                ? CuButton(
                    label: AppLocalizations.of(context).cloudPullSaveShort,
                    icon: CuIcons.download,
                    kind: CuButtonKind.solid,
                    onTap: () => unawaited(_pullSlot(defaultSlot)),
                  )
                : null),
      menuItems: menuItems,
    );
  }

  /// 独立云端槽位：紧凑两行卡（适配 360px~620px）
  Widget _buildSlotCard(CloudSaveSlot slot) {
    final boundVersion = _boundVersionOfSlot(slot);
    final boundProfile = _boundProfileOfSlot(slot);
    final updatedAt = slot.currentSnapshot?.createdAt ?? slot.updatedAt;
    final timeText = updatedAt == null ? null : timeSince(updatedAt.toLocal());

    final String badgeLabel;
    final CuBadgeTone badgeTone;
    final String relationText;
    if (boundVersion != null) {
      badgeLabel = AppLocalizations.of(context).cloudBadgeBound;
      badgeTone = CuBadgeTone.success;
      relationText = AppLocalizations.of(context).cloudBoundToTag(boundVersion.tag);
    } else if (boundProfile != null) {
      badgeLabel = AppLocalizations.of(context).cloudBadgeMissingLocal;
      badgeTone = CuBadgeTone.warning;
      relationText = AppLocalizations.of(context).cloudMissingLocalHint;
    } else {
      badgeLabel = AppLocalizations.of(context).cloudBadgeUnbound;
      badgeTone = CuBadgeTone.neutral;
      relationText = AppLocalizations.of(context).cloudUnboundHint;
    }

    final action = boundVersion != null
        ? CuButton(
            label: AppLocalizations.of(context).cloudOpenSettingsShort,
            icon: CuIcons.tune,
            kind: CuButtonKind.plain,
            onTap: () => _openVersionCloudSetting(boundVersion),
          )
        : CuButton(
            label: AppLocalizations.of(context).cloudDownloadAsNew,
            icon: CuIcons.download,
            kind: CuButtonKind.solid,
            onTap: () => unawaited(_pullSlot(slot)),
          );

    final menuItems = <CuMenuItem>[
      if (boundVersion == null)
        CuMenuItem(
          label: AppLocalizations.of(context).cloudBindExistingMenu,
          icon: CuIcons.link,
          onSelected: () => unawaited(_bindSlotToPickedVersion(slot)),
        )
      else ...[
        CuMenuItem(
          label: AppLocalizations.of(context).cloudRebindMenu,
          icon: CuIcons.swapHoriz,
          onSelected: () => unawaited(_bindSlotToPickedVersion(slot)),
        ),
        CuMenuItem(
          label: AppLocalizations.of(context).cloudUnbindBtn,
          icon: CuIcons.linkOff,
          onSelected: () => unawaited(_unbindSlot(slot)),
        ),
      ],
      if (boundVersion != null)
        CuMenuItem(
          label: AppLocalizations.of(context).cloudDownloadOverwriteTag(boundVersion.tag),
          icon: CuIcons.download,
          onSelected: () => unawaited(_pullSlot(slot)),
        ),
      CuMenuItem(
        label: AppLocalizations.of(context).cloudDeleteSlotBtn,
        icon: CuIcons.trash,
        danger: true,
        onSelected: () => unawaited(_deleteSlot(slot)),
      ),
    ];

    return _SlotCompactCard(
      title: _cloudSlotLabel(slot),
      badgeLabel: badgeLabel,
      badgeTone: badgeTone,
      bodyFormat: CloudSaveService.bodyFormatOfSlot(slot),
      usesCopperLoader: CloudSaveService.usesCopperLoaderOfSlot(slot),
      timeText: timeText,
      relationText: relationText,
      action: action,
      menuItems: menuItems,
    );
  }
}

enum _CloudPullApkSource { installedApp, localApk, switchToJar }

/// 紧凑槽位卡：首行标题 + 格式 / 状态徽标；次行关联说明 + 相对时间；末行紧凑操作按钮与更多菜单
class _SlotCompactCard extends StatelessWidget {
  const _SlotCompactCard({
    required this.title,
    required this.badgeLabel,
    required this.badgeTone,
    required this.relationText,
    this.bodyFormat,
    this.usesCopperLoader = false,
    this.timeText,
    this.action,
    this.menuItems = const [],
  });

  final String title;
  final String badgeLabel;
  final CuBadgeTone badgeTone;
  final GameBodyFormat? bodyFormat;
  final bool usesCopperLoader;
  final String? timeText;
  final String relationText;
  final Widget? action;
  final List<CuMenuItem> menuItems;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final hasActions = action != null || menuItems.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(color: colors.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight + 2,
        children: [
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: CuBadge(label: badgeLabel, tone: badgeTone),
              ),
            ],
          ),
          if (bodyFormat != null || usesCopperLoader)
            Wrap(
              spacing: AppSpacing.tight,
              runSpacing: AppSpacing.tight,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (bodyFormat != null) buildBodyFormatBadge(bodyFormat!),
                if (usesCopperLoader)
                  const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
              ],
            ),
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: Text(
                  relationText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ),
              if (timeText != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    timeText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ),
            ],
          ),
          if (hasActions)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AppSpacing.tight,
              children: [
                if (action != null) Flexible(child: action!),
                if (menuItems.isNotEmpty)
                  CuMenuButton(
                    items: menuItems,
                    size: 28,
                    hint: AppLocalizations.of(context).commonMoreActions,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _VersionPickRow extends StatelessWidget {
  const _VersionPickRow({
    required this.version,
    required this.isCurrent,
    required this.onTap,
  });

  final Mindustry version;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.itemShape,
      backgroundColor: colors.lowBackgroundOnCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  version.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
                Text(
                  '${version.release} · ${version.isolation ? AppLocalizations.of(context).cloudDirIsolated : AppLocalizations.of(context).cloudDirDefault}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
              ],
            ),
          ),
          if (isMobileJarBadgeVisible(version))
            buildBodyFormatBadge(GameBodyFormat.jar),
          if (isCurrent)
            CuBadge(label: AppLocalizations.of(context).commonCurrent, tone: CuBadgeTone.accent),
        ],
      ),
    );
  }
}
