import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/dialog/launcher_update_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/setting/license_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 关于页：启动器身份、更新通道选择、鸣谢与许可证入口
///
/// 版面按「多分组设置页」模板：每个主题分组一张卡，独立信息行之间用 1px
/// 分割线，聚合入口用响应式标准按钮网格
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  /// 卡内行统一的内衬：横向交给卡片内衬，纵向留一行呼吸
  static const EdgeInsets _tilePadding = EdgeInsets.symmetric(
    vertical: AppSpacing.related,
  );

  static const List<LauncherChannel> _channelOrder = [
    LauncherChannel.release,
    LauncherChannel.beta,
    LauncherChannel.alpha,
  ];

  static const List<LauncherAutoUpdateMode> _autoUpdateOrder = [
    LauncherAutoUpdateMode.every,
    LauncherAutoUpdateMode.major,
    LauncherAutoUpdateMode.critical,
    LauncherAutoUpdateMode.off,
  ];

  late LauncherChannel _selectedChannel = LauncherUpdate.selectedUpdateChannel;
  late LauncherAutoUpdateMode _autoUpdateMode = LauncherUpdate.autoUpdateMode;
  late DateTime? _snoozeUntil = LauncherUpdate.snoozeUntil;

  void _selectChannel(LauncherChannel channel) {
    if (_selectedChannel == channel) return;
    LauncherUpdate.setSelectedUpdateChannel(channel);
    setState(() => _selectedChannel = channel);
  }

  void _selectAutoUpdateMode(LauncherAutoUpdateMode mode) {
    final wasSnoozed = LauncherUpdate.isSnoozed;
    if (_autoUpdateMode == mode && !wasSnoozed) return;
    if (mode != LauncherAutoUpdateMode.off && wasSnoozed) {
      LauncherUpdate.clearSnooze();
    }
    LauncherUpdate.setAutoUpdateMode(mode);
    setState(() {
      _autoUpdateMode = mode;
      _snoozeUntil = LauncherUpdate.snoozeUntil;
    });
  }

  void _resumeAutoUpdate() {
    LauncherUpdate.clearSnooze();
    setState(() => _snoozeUntil = null);
  }

  static String _formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _autoUpdateLabel(
    AppLocalizations l10n,
    LauncherAutoUpdateMode mode,
  ) => switch (mode) {
    LauncherAutoUpdateMode.every => l10n.aboutAutoUpdateModeEvery,
    LauncherAutoUpdateMode.major => l10n.aboutAutoUpdateModeMajor,
    LauncherAutoUpdateMode.critical => l10n.aboutAutoUpdateModeCritical,
    LauncherAutoUpdateMode.off => l10n.aboutAutoUpdateModeOff,
  };

  static String _autoUpdateDesc(
    AppLocalizations l10n,
    LauncherAutoUpdateMode mode,
  ) => switch (mode) {
    LauncherAutoUpdateMode.every => l10n.aboutAutoUpdateModeEveryDesc,
    LauncherAutoUpdateMode.major => l10n.aboutAutoUpdateModeMajorDesc,
    LauncherAutoUpdateMode.critical => l10n.aboutAutoUpdateModeCriticalDesc,
    LauncherAutoUpdateMode.off => l10n.aboutAutoUpdateModeOffDesc,
  };

  static IconData _autoUpdateIcon(LauncherAutoUpdateMode mode) =>
      switch (mode) {
        LauncherAutoUpdateMode.every => CuIcons.systemUpdate,
        LauncherAutoUpdateMode.major => CuIcons.star,
        LauncherAutoUpdateMode.critical => CuIcons.warning,
        LauncherAutoUpdateMode.off => CuIcons.close,
      };

  static String _channelLabel(AppLocalizations l10n, LauncherChannel channel) =>
      switch (channel) {
        LauncherChannel.release => l10n.aboutChannelRelease,
        LauncherChannel.beta => l10n.aboutChannelBeta,
        LauncherChannel.alpha => l10n.aboutChannelAlpha,
      };

  static String _channelDescription(
    AppLocalizations l10n,
    LauncherChannel channel,
  ) => switch (channel) {
    LauncherChannel.release => l10n.aboutUpdateChannelReleaseDesc,
    LauncherChannel.beta => l10n.aboutUpdateChannelBetaDesc,
    LauncherChannel.alpha => l10n.aboutUpdateChannelAlphaDesc,
  };

  static CuBadgeTone _channelTone(LauncherChannel channel) => switch (channel) {
    LauncherChannel.release => CuBadgeTone.success,
    LauncherChannel.beta => CuBadgeTone.note,
    LauncherChannel.alpha => CuBadgeTone.warning,
  };

  static IconData _channelIcon(LauncherChannel channel) => switch (channel) {
    LauncherChannel.release => CuIcons.shield,
    LauncherChannel.beta => CuIcons.rocket,
    LauncherChannel.alpha => CuIcons.science,
  };

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;
    final blocks = <Widget>[
      _buildLauncherCard(context),
      _buildUpdateChannelCard(context),
      _buildAutoUpdateCard(context),
      _buildThanksCard(context),
      _buildLicenseCard(context),
    ];
    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        // 页内块级入场：卡片按页面顺序占 slot 0..n-1，由外层 SectionStage 的 parentSlotOffset 顺延路由槽位
        for (var i = 0; i < blocks.length; i++) _stagedBlock(i, blocks[i]),
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 页内块级入场：与卡片共用同一条舞台时间轴，slot 按页面顺序排
  Widget _stagedBlock(int slot, Widget child) {
    return StageItem(
      slot: slot,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }

  /// 启动器本体与两位作者：仅在身份行之间放分割线，底部操作区不额外加线
  Widget _buildLauncherCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final borderColor = AppColors.of(context).border;
    final buildChannel = LauncherUpdate.currentBuildChannel;
    return CuContentPanel(
      title: l10n.aboutSectionTitle,
      subtitle: l10n.aboutSectionSubtitle,
      divider: false,
      spacing: AppSpacing.group,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildIdentityTile(
              image: Images.copper,
              title: 'Copper Launcher',
              subtitle: l10n.aboutVersionLine(appVersion, '$appBuildNumber'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.tight,
                children: [
                  CuBadge(
                    label: _channelLabel(l10n, buildChannel),
                    tone: _channelTone(buildChannel),
                  ),
                  const CuBadge(label: 'MIT', tone: CuBadgeTone.neutral),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: borderColor),
            _buildIdentityTile(
              image: Images.rainfall,
              title: 'rainfallllll（落雨）',
              subtitle: l10n.aboutAuthorLauncher,
            ),
            Divider(height: 1, thickness: 1, color: borderColor),
            _buildIdentityTile(
              image: Images.wxp,
              title: 'DSFdsfWxp',
              subtitle: l10n.aboutAuthorLoader,
            ),
          ],
        ),
        _buildActionGrid(context, [
          (
            icon: CuIcons.history,
            label: l10n.aboutCheckUpdate,
            onTap: () => showLauncherUpdateCheck(context),
          ),
          (
            icon: CuIcons.github,
            label: l10n.aboutRepository,
            onTap: () async {
              await launchUrl(
                Uri.parse(launcherRepoUrl),
                mode: LaunchMode.platformDefault,
              );
            },
          ),
          (
            icon: CuIcons.article,
            label: l10n.aboutViewLicenses,
            onTap: () => Navigator.pushNamed(context, licensePageRouteKey),
          ),
        ]),
      ],
    );
  }

  /// 更新通道选择：明示正式 / 公测 / 内测三个通道的特征，点选即时生效
  Widget _buildUpdateChannelCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final buildChannel = LauncherUpdate.currentBuildChannel;
    return CuContentPanel(
      title: l10n.aboutUpdateChannelTitle,
      subtitle: l10n.aboutUpdateChannelSubtitle,
      divider: true,
      children: [
        for (final channel in _channelOrder)
          _buildChannelTile(
            context,
            l10n: l10n,
            channel: channel,
            selected: _selectedChannel == channel,
            isCurrentBuild: buildChannel == channel,
          ),
      ],
    );
  }

  Widget _buildChannelTile(
    BuildContext context, {
    required AppLocalizations l10n,
    required LauncherChannel channel,
    required bool selected,
    required bool isCurrentBuild,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: _tilePadding,
      selected: selected,
      onTap: () => _selectChannel(channel),
      leading: Icon(
        selected ? CuIcons.radioChecked : CuIcons.radioEmpty,
        size: AppIconSize.item,
      ),
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.tight,
        runSpacing: 4,
        children: [
          Text(_channelLabel(l10n, channel)),
          CuBadge(
            label: channel.name.toUpperCase(),
            tone: _channelTone(channel),
          ),
          if (isCurrentBuild)
            CuBadge(
              label: l10n.aboutUpdateChannelCurrentInstalled,
              tone: CuBadgeTone.neutral,
            ),
        ],
      ),
      subtitle: Text(_channelDescription(l10n, channel)),
      trailing: Icon(_channelIcon(channel), size: AppIconSize.inline),
    );
  }

  /// 自动检查更新策略：4 档提醒频率 + 暂停期提示与恢复入口
  Widget _buildAutoUpdateCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final snoozeUntil = _snoozeUntil;
    final snoozed =
        snoozeUntil != null &&
        _autoUpdateMode != LauncherAutoUpdateMode.off &&
        LauncherUpdate.isSnoozed;
    return CuContentPanel(
      title: l10n.aboutAutoUpdateTitle,
      subtitle: l10n.aboutAutoUpdateSubtitle,
      divider: true,
      children: [
        if (snoozed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.related),
            child: CuNotice(
              tone: CuNoticeTone.info,
              icon: CuIcons.clock,
              text: l10n.aboutAutoUpdateSnoozedNotice(
                _formatDate(snoozeUntil),
              ),
              action: CuButton(
                label: l10n.aboutAutoUpdateResumeNow,
                kind: CuButtonKind.plain,
                size: CuButtonSize.compact,
                onTap: _resumeAutoUpdate,
              ),
            ),
          ),
        for (final mode in _autoUpdateOrder)
          CuListTile(
            borderRadius: BorderRadius.zero,
            padding: _tilePadding,
            selected: _autoUpdateMode == mode,
            onTap: () => _selectAutoUpdateMode(mode),
            leading: Icon(
              _autoUpdateMode == mode
                  ? CuIcons.radioChecked
                  : CuIcons.radioEmpty,
              size: AppIconSize.item,
            ),
            title: Text(_autoUpdateLabel(l10n, mode)),
            subtitle: Text(_autoUpdateDesc(l10n, mode)),
            trailing: Icon(_autoUpdateIcon(mode), size: AppIconSize.inline),
          ),
      ],
    );
  }

  static const String _androidBridgeReferenceUrl =
      'https://github.com/EmmmM9O/mindustry-oxygen-core';

  /// 鸣谢：游戏本体 / 地图站 / 镜像节点 / 论坛社区 / 安卓桥参考仓库
  Widget _buildThanksCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CuContentPanel(
      title: l10n.aboutCreditsTitle,
      subtitle: l10n.aboutCreditsSubtitle,
      divider: true,
      children: [
        _buildThanksTile(
          icon: CuIcons.deployedCode,
          title: 'Mindustry（Anuken）',
          subtitle: l10n.aboutCreditGame,
        ),
        _buildThanksTile(
          icon: CuIcons.map,
          title: 'MindustryTop',
          subtitle: l10n.aboutCreditMaps,
        ),
        _buildThanksTile(
          icon: CuIcons.bolt,
          title: l10n.aboutCreditMirrorsTitle,
          subtitle: l10n.aboutCreditMirrorsSub,
        ),
        _buildThanksTile(
          icon: CuIcons.community,
          title: l10n.aboutCreditMdtbbsTitle,
          subtitle: l10n.aboutCreditMdtbbsSub,
        ),
        _buildThanksTile(
          icon: CuIcons.smartphone,
          title: l10n.aboutCreditAndroidBridgeTitle,
          subtitle: l10n.aboutCreditAndroidBridgeSub,
          onTap: () async {
            await launchUrl(
              Uri.parse(_androidBridgeReferenceUrl),
              mode: LaunchMode.platformDefault,
            );
          },
        ),
      ],
    );
  }

  /// 许可证：整行入口进开源许可页，副标题展示协议说明
  Widget _buildLicenseCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CuContentPanel(
      title: l10n.aboutLicenseTitle,
      subtitle: l10n.aboutLicenseSubtitle,
      children: [
        CuEntryTile(
          icon: CuIcons.article,
          title: l10n.aboutViewLicenses,
          subtitle: l10n.aboutLicenseMit,
          onTap: () => Navigator.pushNamed(context, licensePageRouteKey),
        ),
      ],
    );
  }

  /// 身份行：圆形头像 + 名称 + 说明
  Widget _buildIdentityTile({
    required String image,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: _tilePadding,
      leading: ClipOval(
        child: Image.asset(image, width: 40, height: 40, fit: BoxFit.cover),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing,
    );
  }

  /// 鸣谢行：图标 + 名称 + 贡献说明（可选外链点击）
  Widget _buildThanksTile({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: _tilePadding,
      leading: Icon(icon, size: AppIconSize.item),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: onTap == null
          ? null
          : const Icon(CuIcons.openInNew, size: AppIconSize.inline),
      onTap: onTap,
    );
  }

  /// 聚合入口网格：可用宽 < 460 切 2 列，宽敞排 3 列
  Widget _buildActionGrid(
    BuildContext context,
    List<({IconData icon, String label, VoidCallback onTap})> actions,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.related;
        final maxCols = constraints.maxWidth < 460 ? 2 : 3;
        final fitCols = ((constraints.maxWidth + gap) / (156 + gap))
            .floor()
            .clamp(1, maxCols);
        final columns = fitCols.clamp(1, actions.length);
        final itemWidth =
            ((constraints.maxWidth - gap * (columns - 1)) / columns)
                .floorToDouble();
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final action in actions)
              SizedBox(
                width: itemWidth,
                child: CuButton(
                  label: action.label,
                  icon: action.icon,
                  kind: CuButtonKind.plain,
                  expanded: true,
                  onTap: action.onTap,
                ),
              ),
          ],
        );
      },
    );
  }
}
