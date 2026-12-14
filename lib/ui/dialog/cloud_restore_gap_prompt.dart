import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';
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
  final target = versionTag == null ? '这个版本' : '「$versionTag」';

  final choice = await CuDialog.showValue<CloudRestoreGapChoice>(
    resolvedContext,
    kind: CuDialogKind.content,
    icon: CuIcons.mod,
    title: '恢复完成，本机还缺东西',
    maxWidth: 480,
    message: '$target的存档已经解到 ${gap.dataPath}，但这份云包里还有本机没有的东西。',
    content: _CloudRestoreGapBody(gap: gap),
    actions: [
      CuDialogAction<CloudRestoreGapChoice>(
        label: canFill || canInstallGame ? '以后再说' : '知道了',
        shortLabel: canFill || canInstallGame ? '稍后' : '知道了',
        iconOnlyOnNarrow: canFill || canInstallGame,
        hint: canFill || canInstallGame ? '以后再说' : '知道了',
        icon: CuIcons.close,
        value: CloudRestoreGapChoice.later,
      ),
      if (canFill)
        CuDialogAction<CloudRestoreGapChoice>(
          label: '补全模组（${gap.downloadableMods.length}）',
          shortLabel: '补模组(${gap.downloadableMods.length})',
          icon: CuIcons.download,
          style: CuDialogActionStyle.primary,
          value: CloudRestoreGapChoice.fillMods,
        ),
      if (canInstallGame)
        CuDialogAction<CloudRestoreGapChoice>(
          label: '装游戏版本',
          shortLabel: '装游戏',
          icon: Icons.download_for_offline_outlined,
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
      title: '缺 ${gap.missingMods.length} 个模组',
      children: [
        if (downloadable.isNotEmpty)
          _GapLine(
            title: '能补：${_names(downloadable)}',
            hint: '（按云包里记的来源，或按模组内部名从官方仓库下回来）',
          ),
        if (noSource.isNotEmpty)
          _GapLine(
            title: '要你自己装：${_names(noSource)}',
            hint: '（云包没记来源，官方列表里也按内部名对不上 —— 不按显示名猜，同名不同仓库的有好几对）',
          ),
        if (missingButCarried.isNotEmpty)
          _GapLine(
            title: '得重新下载云端快照：${_names(missingButCarried)}',
            hint: '（这些是随包带了字节却没落地的）',
          ),
      ],
    );
  }

  Widget _buildMissingGame(BuildContext context) {
    final game = gap.missingGame!;
    return _GapSectionCard(
      title: '本机没有这个游戏版本',
      children: [
        _GapLine(
          title:
              '${game.tag}（${game.release}${game.build == null ? '' : ' · build ${game.build}'}）',
          hint: '点「装游戏版本」直接下回来，或去「下载游戏本体」页自己挑；装完这份存档就能开',
        ),
      ],
    );
  }

  String _names(List<CloudModEntry> mods) {
    final names = mods.take(3).map(CloudRestoreGap.displayNameOf).join('、');
    return mods.length > 3 ? '$names 等' : names;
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
