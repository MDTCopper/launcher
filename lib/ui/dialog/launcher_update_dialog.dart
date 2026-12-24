import 'dart:async';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/launcher_update_task.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/future/readme_source.dart';
import 'package:copper_launcher/ui/components/future/readme_view.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 弹「检查更新」（手动入口）：进来就查一次，按结果给出下载 / 跳转动作
Future<void> showLauncherUpdateCheck([BuildContext? context]) async {
  final state = _LauncherUpdateState();
  unawaited(state.check());
  try {
    await CuDialog.showPanel<void>(
      context,
      title: AppL10n.current.aboutCheckUpdate,
      icon: CuIcons.systemUpdate,
      maxWidth: 580,
      contentMaxHeight: 460,
      builder: (_) => _LauncherUpdateBody(state: state),
      footerBuilder: (dialogContext) =>
          _LauncherUpdateFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

/// 弹「自动检查更新提醒」：提供「下次一定」「不再提醒（7/30/90 天 / 永不）」与「更新（后台下载）」
Future<void> showLauncherAutoUpdatePrompt({
  BuildContext? context,
  required LauncherRelease release,
  required LauncherChannel channel,
  LauncherUpdateImportance? importance,
  void Function(LauncherRelease release, LauncherAsset asset)?
      onStartBackgroundUpdate,
}) async {
  final effectiveImportance =
      importance ?? LauncherUpdate.classifyRelease(release);
  final l10n = context != null
      ? AppLocalizations.of(context)
      : AppL10n.current;
  await CuDialog.showPanel<void>(
    context,
    title: l10n.updateAutoPromptTitle,
    icon: CuIcons.systemUpdate,
    maxWidth: 580,
    contentMaxHeight: 460,
    builder: (_) => _AutoUpdatePromptBody(
      release: release,
      channel: channel,
      importance: effectiveImportance,
    ),
    footerBuilder: (dialogContext) => _AutoUpdatePromptFooter(
      dialogContext: dialogContext,
      release: release,
      onStartBackgroundUpdate: onStartBackgroundUpdate,
    ),
  );
}

/// 更新说明按 README 渲染：相对链接与相对图片都指向启动器自己的仓库
const _releaseNotesSource = ReadmeSource(repo: LauncherUpdate.repo);

String _channelDisplayLabel(AppLocalizations l10n, LauncherChannel channel) =>
    switch (channel) {
      LauncherChannel.release => l10n.aboutChannelRelease,
      LauncherChannel.beta => l10n.aboutChannelBeta,
      LauncherChannel.alpha => l10n.aboutChannelAlpha,
    };

Widget _buildReleaseHeader(
  BuildContext context,
  CuSkin skin,
  LauncherRelease release,
  LauncherUpdateImportance importance,
) {
  final l10n = AppLocalizations.of(context);
  return Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: CuSpace.sm,
    runSpacing: CuSpace.xs,
    children: [
      Text(
        release.displayName,
        style: CuType.section.copyWith(color: skin.accentText),
      ),
      if (importance == LauncherUpdateImportance.critical)
        CuBadge(label: l10n.updateBadgeCritical, tone: CuBadgeTone.danger)
      else if (importance == LauncherUpdateImportance.major)
        CuBadge(label: l10n.updateBadgeMajor, tone: CuBadgeTone.note),
    ],
  );
}

Widget _buildReleaseNotesBox(CuSkin skin, LauncherRelease release) {
  return DecoratedBox(
    decoration: BoxDecoration(
      color: skin.sunken,
      borderRadius: BorderRadius.circular(CuRadius.control),
      border: Border.all(color: skin.border),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 300),
      child: CuSingleChildScrollView(
        fadeMask: false,
        padding: const EdgeInsets.all(10),
        child: ReadmeView(
          data: release.body.trim(),
          source: _releaseNotesSource,
        ),
      ),
    ),
  );
}

/// 检查结果
enum _CheckResult { checking, upToDate, available, failed }

class _LauncherUpdateState extends ChangeNotifier {
  _CheckResult result = _CheckResult.checking;
  LauncherRelease? release;
  LauncherChannel channel = LauncherUpdate.selectedUpdateChannel;
  bool _disposed = false;

  Future<void> check() async {
    channel = LauncherUpdate.selectedUpdateChannel;
    final releases = await LauncherUpdate.fetchReleases();
    if (_disposed) return;

    if (releases == null) {
      result = _CheckResult.failed;
      notifyListeners();
      return;
    }
    // 按用户所选更新通道筛选候选（默认跟随当前安装构建的通道）
    final candidate = LauncherUpdate.newestFor(
      local: LauncherUpdate.currentVersion,
      releases: releases,
      channel: channel,
    );
    if (candidate != null && LauncherUpdate.isNewer(candidate)) {
      release = candidate;
      result = _CheckResult.available;
    } else {
      result = _CheckResult.upToDate;
    }
    notifyListeners();
  }

  /// 重试：先把面板切回「正在查询」
  void retry() {
    result = _CheckResult.checking;
    notifyListeners();
    unawaited(check());
  }

  /// 当前形态要下的产物：Windows 取 Setup/zip，Linux 取 AppImage/tar.gz，Android 取 APK；
  /// 其它平台不下载，只跳 release 页
  LauncherAsset? get asset {
    final r = release;
    if (r == null) return null;
    return LauncherUpdate.pickAssetForCurrentPlatform(r.assets);
  }

  Future<void> openReleasePage() async {
    final url = release?.htmlUrl;
    if (url == null || url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.inAppWebView);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _LauncherUpdateBody extends StatelessWidget {
  const _LauncherUpdateBody({required this.state});

  final _LauncherUpdateState state;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CuSpace.sm,
          children: [
            Text(
              '${l10n.updateDialogCurrentVersion(appVersion, '$appBuildNumber')} · ${l10n.updateDialogChannelLine(_channelDisplayLabel(l10n, state.channel))}',
              style: CuType.caption.copyWith(color: skin.textSecondary),
            ),
            ..._buildResult(context, skin),
          ],
        );
      },
    );
  }

  List<Widget> _buildResult(BuildContext context, CuSkin skin) {
    switch (state.result) {
      case _CheckResult.checking:
        return [
          const SizedBox(height: CuSpace.xs),
          const CuProgress(value: 0, indeterminate: true),
          Text(
            AppL10n.current.updateDialogChecking,
            style: CuType.caption.copyWith(color: skin.textSecondary),
          ),
        ];

      case _CheckResult.failed:
        return [
          Text(
            AppL10n.current.updateDialogCheckFailed,
            style: CuType.item.copyWith(color: skin.dangerText),
          ),
        ];

      case _CheckResult.upToDate:
        return [
          Text(
            AppL10n.current.updateDialogUpToDate,
            style: CuType.item.copyWith(color: skin.textPrimary),
          ),
        ];

      case _CheckResult.available:
        final release = state.release!;
        final importance = LauncherUpdate.classifyRelease(release);
        return [
          _buildReleaseHeader(context, skin, release, importance),
          if (release.body.trim().isNotEmpty)
            _buildReleaseNotesBox(skin, release),
        ];
    }
  }
}

class _LauncherUpdateFooter extends StatelessWidget {
  const _LauncherUpdateFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _LauncherUpdateState state;

  /// 下载前先问一句「现在更新」：更新过程里启动器会退出并重开，
  /// 得先让用户知道、也能挑个手头没在干活的时机
  Future<void> _download(LauncherAsset asset) async {
    final release = state.release;
    if (release == null) return;

    final lowerName = asset.name.toLowerCase();
    final isSetup =
        lowerName.endsWith('-setup.exe') || lowerName.endsWith('.apk');
    final confirmed = await CuDialog.show(
      dialogContext,
      kind: CuDialogKind.confirm,
      title: AppL10n.current.updateDialogConfirmTitle,
      icon: CuIcons.systemUpdate,
      maxWidth: 440,
      message: isSetup
          ? AppL10n.current.updateDialogConfirmInstaller(release.displayName)
          : AppL10n.current.updateDialogConfirmPackage(release.displayName),
      actions: [
        CuDialogAction(label: AppL10n.current.commonLater, icon: CuIcons.clock),
        CuDialogAction(
          label: AppL10n.current.updateDialogNow,
          icon: CuIcons.systemUpdate,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    if (!confirmed || !dialogContext.mounted) return;

    Navigator.of(dialogContext).pop();
    addTask(LauncherUpdateTask(release: release, asset: asset));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final closeButton = CuButton(
          label: AppLocalizations.of(context).commonClose,
          icon: CuIcons.close,
          kind: CuButtonKind.plain,
          onTap: () => Navigator.of(dialogContext).pop(),
        );

        final buttons = switch (state.result) {
          _CheckResult.checking || _CheckResult.upToDate => [closeButton],
          _CheckResult.failed => [
            closeButton,
            CuButton(
              label: AppLocalizations.of(context).commonRetry,
              icon: CuIcons.refresh,
              kind: CuButtonKind.solid,
              onTap: state.retry,
            ),
          ],
          _CheckResult.available => [
            closeButton,
            CuButton(
              label: AppLocalizations.of(context).updateDialogOpenPage,
              icon: CuIcons.openInNew,
              kind: CuButtonKind.plain,
              onTap: state.openReleasePage,
            ),
            if (state.asset case final asset?)
              CuButton(
                label: (asset.name.toLowerCase().endsWith('-setup.exe') ||
                        asset.name.toLowerCase().endsWith('.apk'))
                    ? AppLocalizations.of(context).updateDialogDownloadInstall
                    : AppLocalizations.of(context).updateDialogDownloadPkg,
                icon: CuIcons.download,
                kind: CuButtonKind.solid,
                onTap: () => _download(asset),
              ),
          ],
        };

        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: CuSpace.sm,
            runSpacing: CuSpace.sm,
            children: buttons,
          ),
        );
      },
    );
  }
}

class _AutoUpdatePromptBody extends StatelessWidget {
  const _AutoUpdatePromptBody({
    required this.release,
    required this.channel,
    required this.importance,
  });

  final LauncherRelease release;
  final LauncherChannel channel;
  final LauncherUpdateImportance importance;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CuSpace.sm,
      children: [
        Text(
          '${l10n.updateDialogCurrentVersion(appVersion, '$appBuildNumber')} · ${l10n.updateDialogChannelLine(_channelDisplayLabel(l10n, channel))}',
          style: CuType.caption.copyWith(color: skin.textSecondary),
        ),
        _buildReleaseHeader(context, skin, release, importance),
        if (release.body.trim().isNotEmpty)
          _buildReleaseNotesBox(skin, release),
      ],
    );
  }
}

class _AutoUpdatePromptFooter extends StatelessWidget {
  const _AutoUpdatePromptFooter({
    required this.dialogContext,
    required this.release,
    this.onStartBackgroundUpdate,
  });

  final BuildContext dialogContext;
  final LauncherRelease release;
  final void Function(LauncherRelease release, LauncherAsset asset)?
      onStartBackgroundUpdate;

  static const List<int> _snoozeDaysOptions = [7, 30, 90];

  void _closeDialog() {
    if (dialogContext.mounted) {
      Navigator.of(dialogContext).pop();
    }
  }

  void _showToastSafe(BuildContext context, String text) {
    try {
      showToast(
        context: context,
        text: text,
        icon: CuIcons.systemUpdate,
        tone: CuNoticeTone.info,
      );
    } catch (_) {}
  }

  void _ignoreThisVersion() {
    LauncherUpdate.ignoreReleaseTag(release.tag);
    _closeDialog();
  }

  void _snooze(BuildContext context, int days) {
    final l10n = AppLocalizations.of(context);
    LauncherUpdate.snoozeForDays(days);
    _showToastSafe(context, l10n.updateAutoSnoozedToast(days));
    _closeDialog();
  }

  void _disableAutoCheck(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    LauncherUpdate.setAutoUpdateMode(LauncherAutoUpdateMode.off);
    _showToastSafe(context, l10n.updateAutoDisabledToast);
    _closeDialog();
  }

  void _startUpdate(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final asset = LauncherUpdate.pickAssetForCurrentPlatform(release.assets);
    if (asset != null) {
      _closeDialog();
      if (onStartBackgroundUpdate != null) {
        onStartBackgroundUpdate!(release, asset);
      } else {
        addTask(LauncherUpdateTask(release: release, asset: asset));
      }
      _showToastSafe(context, l10n.updateAutoBackgroundStarted);
      return;
    }
    _closeDialog();
    if (release.htmlUrl.isNotEmpty) {
      unawaited(
        launchUrl(Uri.parse(release.htmlUrl), mode: LaunchMode.inAppWebView),
      );
    }
  }

  void _openSnoozeMenu(BuildContext anchorContext) {
    final l10n = AppLocalizations.of(anchorContext);
    unawaited(
      ContextMenu.showBelow(
        context: anchorContext,
        entries: [
          for (final days in _snoozeDaysOptions)
            ContextMenuAction(
              label: l10n.updateAutoSnoozeDays(days),
              icon: CuIcons.clock,
              onSelected: () => _snooze(anchorContext, days),
            ),
          const ContextMenuDivider(),
          ContextMenuAction(
            label: l10n.updateAutoSnoozeNever,
            icon: CuIcons.close,
            danger: true,
            onSelected: () => _disableAutoCheck(anchorContext),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: CuSpace.sm,
        runSpacing: CuSpace.sm,
        children: [
          Builder(
            builder: (anchorContext) => CuButton(
              label: l10n.updateAutoSnoozeMenu,
              icon: CuIcons.clock,
              kind: CuButtonKind.plain,
              onTap: () => _openSnoozeMenu(anchorContext),
            ),
          ),
          CuButton(
            label: l10n.updateAutoNextTime,
            icon: CuIcons.close,
            kind: CuButtonKind.plain,
            onTap: _ignoreThisVersion,
          ),
          CuButton(
            label: l10n.updateAutoUpdateNow,
            icon: CuIcons.download,
            kind: CuButtonKind.solid,
            onTap: () => _startUpdate(context),
          ),
        ],
      ),
    );
  }
}
