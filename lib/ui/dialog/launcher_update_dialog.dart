import 'dart:async';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/launcher_update_task.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/future/readme_source.dart';
import 'package:copper_launcher/ui/components/future/readme_view.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 弹「检查更新」：进来就查一次，按结果给出下载 / 跳转动作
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

/// 更新说明按 README 渲染：相对链接与相对图片都指向启动器自己的仓库
const _releaseNotesSource = ReadmeSource(repo: LauncherUpdate.repo);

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
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CuSpace.sm,
          children: [
            Text(
              '${AppLocalizations.of(context).updateDialogCurrentVersion(appVersion, '$appBuildNumber')} · ${AppLocalizations.of(context).updateDialogChannelLine(_channelDisplayLabel(AppLocalizations.of(context), state.channel))}',
              style: CuType.caption.copyWith(color: skin.textSecondary),
            ),
            ..._buildResult(skin),
          ],
        );
      },
    );
  }

  static String _channelDisplayLabel(
    AppLocalizations l10n,
    LauncherChannel channel,
  ) => switch (channel) {
    LauncherChannel.release => l10n.aboutChannelRelease,
    LauncherChannel.beta => l10n.aboutChannelBeta,
    LauncherChannel.alpha => l10n.aboutChannelAlpha,
  };

  List<Widget> _buildResult(CuSkin skin) {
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
        return [
          Text(
            release.displayName,
            style: CuType.section.copyWith(color: skin.accentText),
          ),
          if (release.body.trim().isNotEmpty)
            DecoratedBox(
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
            ),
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
                label: (asset.name.toLowerCase().endsWith('-setup.exe') || asset.name.toLowerCase().endsWith('.apk')) ? AppLocalizations.of(context).updateDialogDownloadInstall : AppLocalizations.of(context).updateDialogDownloadPkg,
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
