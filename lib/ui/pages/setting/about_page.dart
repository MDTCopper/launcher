import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/dialog/launcher_update_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/setting/license_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:url_launcher/url_launcher.dart';

/// 关于页：启动器身份、鸣谢与许可证入口
///
/// 版面按「多分组设置页」模板：每个主题分组一张卡，独立信息行之间用 1px
/// 分割线，聚合入口用响应式标准按钮网格
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  /// 卡内行统一的内衬：横向交给卡片内衬，纵向留一行呼吸
  static const EdgeInsets _tilePadding = EdgeInsets.symmetric(
    vertical: AppSpacing.related,
  );

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;
    final blocks = <Widget>[
      _buildLauncherCard(context),
      _buildThanksCard(context),
      _buildLicenseCard(context),
    ];
    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        // 页内块级入场：卡片按页面顺序占 slot 1..n，与路由 / 分项舞台共用时间轴
        for (var i = 0; i < blocks.length; i++) _stagedBlock(i + 1, blocks[i]),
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
    final borderColor = AppColors.of(context).border;
    return CuContentPanel(
      title: AppLocalizations.of(context).aboutSectionTitle,
      subtitle: AppLocalizations.of(context).aboutSectionSubtitle,
      divider: false,
      spacing: AppSpacing.group,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildIdentityTile(
              image: Images.copper,
              title: 'Copper Launcher',
              subtitle: AppLocalizations.of(context).aboutVersionLine(appVersion, '$appBuildNumber'),
              badge: const CuBadge(label: 'MIT', tone: CuBadgeTone.neutral),
            ),
            Divider(height: 1, thickness: 1, color: borderColor),
            _buildIdentityTile(
              image: Images.rainfall,
              title: 'rainfallllll（落雨）',
              subtitle: AppLocalizations.of(context).aboutAuthorLauncher,
            ),
            Divider(height: 1, thickness: 1, color: borderColor),
            _buildIdentityTile(
              image: Images.wxp,
              title: 'DSFdsfWxp',
              subtitle: AppLocalizations.of(context).aboutAuthorLoader,
            ),
          ],
        ),
        _buildActionGrid(context, [
          (
            icon: CuIcons.history,
            label: AppLocalizations.of(context).aboutCheckUpdate,
            onTap: () => showLauncherUpdateCheck(context),
          ),
          (
            icon: CuIcons.github,
            label: AppLocalizations.of(context).aboutRepository,
            onTap: () async {
              await launchUrl(
                Uri.parse(launcherRepoUrl),
                mode: LaunchMode.platformDefault,
              );
            },
          ),
          (
            icon: CuIcons.article,
            label: AppLocalizations.of(context).aboutViewLicenses,
            onTap: () => Navigator.pushNamed(context, licensePageRouteKey),
          ),
        ]),
      ],
    );
  }

  /// 鸣谢：游戏本体 / 地图站 / 镜像节点 / 论坛节点
  Widget _buildThanksCard(BuildContext context) {
    return CuContentPanel(
      title: AppLocalizations.of(context).aboutCreditsTitle,
      subtitle: AppLocalizations.of(context).aboutCreditsSubtitle,
      divider: true,
      children: [
        _buildThanksTile(
          icon: CuIcons.deployedCode,
          title: 'Mindustry（Anuken）',
          subtitle: AppLocalizations.of(context).aboutCreditGame,
        ),
        _buildThanksTile(
          icon: CuIcons.map,
          title: 'MindustryTop',
          subtitle: AppLocalizations.of(context).aboutCreditMaps,
        ),
        _buildThanksTile(
          icon: CuIcons.bolt,
          title: AppLocalizations.of(context).aboutCreditMirrorsTitle,
          subtitle: AppLocalizations.of(context).aboutCreditMirrorsSub,
        ),
        _buildThanksTile(
          icon: CuIcons.community,
          title: AppLocalizations.of(context).aboutCreditMdtbbsTitle,
          subtitle: AppLocalizations.of(context).aboutCreditMdtbbsSub,
        ),
      ],
    );
  }

  /// 许可证：整行入口进开源许可页，副标题展示协议说明
  Widget _buildLicenseCard(BuildContext context) {
    return CuContentPanel(
      title: AppLocalizations.of(context).aboutLicenseTitle,
      subtitle: AppLocalizations.of(context).aboutLicenseSubtitle,
      children: [
        CuEntryTile(
          icon: CuIcons.article,
          title: AppLocalizations.of(context).aboutViewLicenses,
          subtitle: AppLocalizations.of(context).aboutLicenseMit,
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
    CuBadge? badge,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: _tilePadding,
      leading: ClipOval(
        child: Image.asset(image, width: 40, height: 40, fit: BoxFit.cover),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: badge,
    );
  }

  /// 鸣谢行：图标 + 名称 + 贡献说明
  Widget _buildThanksTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: _tilePadding,
      leading: Icon(icon, size: AppIconSize.item),
      title: Text(title),
      subtitle: Text(subtitle),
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
