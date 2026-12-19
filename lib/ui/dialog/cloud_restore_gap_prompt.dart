import 'dart:io';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 恢复完发现本机缺东西时，玩家的选择
enum CloudRestoreGapChoice {
  /// 现在把能补的模组补上（排进下载队列）
  fillMods,

  /// 把云包里那个游戏版本装回来（排进下载队列）
  installGame,

  /// 先不管
  later,
}

/// 恢复完弹一次：**本机还缺什么**，能补的一键补
///
/// 只负责说清与收选择 —— 拉列表 / 排队下载由调用方去做（那条链要联网、会起任务，
/// 不适合塞在弹窗里）；没得补时调用方**别弹**这个（用 [CloudRestoreGap.isEmpty] 判）
/// [offerModFill] / [offerGameInstall] 控制这一次露哪几个按钮：
/// 两件都缺时调用方**逐件问**，办完一件再把另一个藏掉
Future<CloudRestoreGapChoice> showRestoreGapPrompt({
  required CloudRestoreGap gap,
  required Mindustry version,
  String? versionTag,
  bool offerModFill = true,
  bool offerGameInstall = true,
  BuildContext? context,
}) async {
  final resolvedContext = context ?? PageKeyProvider.shellKey.currentContext;
  if (resolvedContext == null) {
    throw StateError('Context没有找到，请提供Context或在AppShell中使用');
  }

  final canFill = offerModFill && gap.downloadableMods.isNotEmpty;
  final canInstallGame = offerGameInstall && gap.missingGame != null;
  final l10n = AppLocalizations.of(resolvedContext);
  final target = versionTag == null ? l10n.cloudBackupTargetFallback : '「$versionTag」';

  final choice = await CuDialog.showValue<CloudRestoreGapChoice>(
    resolvedContext,
    kind: CuDialogKind.content,
    icon: CuIcons.mod,
    title: l10n.cloudGapTitle,
    maxWidth: 480,
    message: (Platform.isAndroid || Platform.isIOS)
        ? l10n.cloudGapMsgMobile(target)
        : l10n.cloudGapMsgDesktop(target, gap.dataPath),
    content: _CloudRestoreGapBody(gap: gap),
    actions: [
      CuDialogAction<CloudRestoreGapChoice>(
        label: canFill || canInstallGame ? l10n.cloudGapLater : l10n.commonGotIt,
        shortLabel: canFill || canInstallGame ? l10n.commonLater : l10n.commonGotIt,
        iconOnlyOnNarrow: canFill || canInstallGame,
        hint: canFill || canInstallGame ? l10n.cloudGapLater : l10n.commonGotIt,
        icon: CuIcons.close,
        value: CloudRestoreGapChoice.later,
      ),
      if (canFill)
        CuDialogAction<CloudRestoreGapChoice>(
          label: l10n.cloudGapFillMods(gap.downloadableMods.length),
          shortLabel: l10n.cloudGapFillModsShort(gap.downloadableMods.length),
          icon: CuIcons.download,
          style: CuDialogActionStyle.primary,
          value: CloudRestoreGapChoice.fillMods,
        ),
      if (canInstallGame)
        CuDialogAction<CloudRestoreGapChoice>(
          label: l10n.cloudGapInstallGame,
          shortLabel: l10n.cloudGapInstallGameShort,
          icon: CuIcons.downloadCircle,
          style: canFill
              ? CuDialogActionStyle.secondary
              : CuDialogActionStyle.primary,
          value: CloudRestoreGapChoice.installGame,
        ),
    ],
  );
  return choice ?? CloudRestoreGapChoice.later;
}

class _CloudRestoreGapBody extends StatelessWidget {
  const _CloudRestoreGapBody({required this.gap});

  final CloudRestoreGap gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        if (gap.missingMods.isNotEmpty) _buildMissingMods(context),
        if (gap.missingGame != null) _buildMissingGame(context),
      ],
    );
  }

  /// 缺的模组分两拨列：**能自动补的**与**只能自己装的**（后者要说清为什么）
  Widget _buildMissingMods(BuildContext context) {
    final downloadable = gap.downloadableMods;
    final manual = gap.undownloadableMods;
    final missingButCarried = [
      for (final mod in manual)
        if (mod.includeBytes) mod,
    ];
    final noSource = [
      for (final mod in manual)
        if (!mod.includeBytes) mod,
    ];

    return _GapSectionCard(
      title: AppLocalizations.of(context).cloudGapMissingModsTitle(gap.missingMods.length),
      children: [
        if (downloadable.isNotEmpty)
          _GapLine(
            title: AppLocalizations.of(context).cloudGapCanFillTitle(_names(downloadable)),
            hint: AppLocalizations.of(context).cloudGapCanFillHint,
          ),
        if (noSource.isNotEmpty)
          _GapLine(
            title: AppLocalizations.of(context).cloudGapManualTitle(_names(noSource)),
            hint: AppLocalizations.of(context).cloudGapManualHint,
          ),
        if (missingButCarried.isNotEmpty)
          _GapLine(
            title: AppLocalizations.of(context).cloudGapRedownloadTitle(_names(missingButCarried)),
            hint: AppLocalizations.of(context).cloudGapRedownloadHint,
          ),
      ],
    );
  }

  Widget _buildMissingGame(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final game = gap.missingGame!;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final requiresCopper =
        game.requiresCopperLoader || gap.missingMods.any((mod) => mod.isCopper);
    final hint = isAndroid
        ? (requiresCopper
              ? l10n.cloudGapMobileCopperHint
              : l10n.cloudGapMobileApkHint)
        : l10n.cloudGapMissingGameHint;
    final badges = <Widget>[
      if (game.bodyFormat case final format?) buildBodyFormatBadge(format),
      if (requiresCopper)
        const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
    ];

    return _GapSectionCard(
      title: l10n.cloudGapMissingGameTitle,
      children: [
        if (badges.isNotEmpty)
          Wrap(
            spacing: AppSpacing.tight,
            runSpacing: AppSpacing.tight,
            children: badges,
          ),
        _GapLine(
          title:
              '${game.tag}（${game.release}${game.build == null ? '' : ' · build ${game.build}'}）',
          hint: hint,
        ),
      ],
    );
  }

  String _names(List<CloudModEntry> mods) {
    final names = mods.take(3).map(CloudRestoreGap.displayNameOf).join('、');
    return mods.length > 3 ? '$names${AppL10n.current.cloudCardEtcSuffix}' : names;
  }
}

class _GapSectionCard extends StatelessWidget {
  const _GapSectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: skin.sunken,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: skin.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.group),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                color: skin.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _GapLine extends StatelessWidget {
  const _GapLine({
    required this.title,
    required this.hint,
  });

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          title,
          style: textTheme.bodySmall?.copyWith(
            color: skin.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          hint,
          style: textTheme.labelSmall?.copyWith(color: skin.textSecondary),
        ),
      ],
    );
  }
}
