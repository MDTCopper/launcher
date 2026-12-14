import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/dialog/launcher_update_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/setting/license_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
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
    final blocks = <Widget>[
      _buildLauncherCard(context),
      _buildThanksCard(context),
      if (kDebugMode) ...[_buildSponsorCard(context), _buildJoinCard(context)],
      _buildLicenseCard(context),
    ];
    return CuListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.section,
        AppSpacing.section,
        AppSpacing.section,
        0,
      ),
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

  /// 启动器本体与两位作者：三行独立信息，行间分割线
  Widget _buildLauncherCard(BuildContext context) {
    return CuContentPanel(
      title: '关于启动器',
      subtitle: '版本与作者',
      divider: true,
      children: [
        _buildIdentityTile(
          image: Images.copper,
          title: 'Copper Launcher',
          subtitle: '版本：$appVersion (Build $appBuildNumber)',
          badge: const CuBadge(label: 'MIT', tone: CuBadgeTone.neutral),
        ),
        _buildIdentityTile(
          image: Images.rainfall,
          title: 'rainfallllll（落雨）',
          subtitle: 'Copper Launcher 开发者',
        ),
        _buildIdentityTile(
          image: Images.wxp,
          title: 'DSFdsfWxp',
          subtitle: 'Copper Loader 开发者',
        ),
        _buildActionGrid(context, [
          (
            icon: Icons.update,
            label: '检查更新',
            onTap: () => showLauncherUpdateCheck(context),
          ),
          (
            icon: CuIcons.github,
            label: '项目仓库',
            onTap: () async {
              await launchUrl(
                Uri.parse(launcherRepoUrl),
                mode: LaunchMode.inAppWebView,
              );
            },
          ),
          (
            icon: Icons.description_outlined,
            label: '查看开源许可',
            onTap: () => Navigator.pushNamed(context, licensePageRouteKey),
          ),
        ]),
      ],
    );
  }

  /// 鸣谢：游戏本体 / 地图站 / 镜像节点 / 论坛节点
  Widget _buildThanksCard(BuildContext context) {
    return CuContentPanel(
      title: '鸣谢',
      subtitle: '本项目依赖的第三方资源',
      divider: true,
      children: [
        _buildThanksTile(
          icon: Icons.view_in_ar,
          title: 'Mindustry（Anuken）',
          subtitle: '游戏本体',
        ),
        _buildThanksTile(
          icon: Icons.map_outlined,
          title: 'MindustryTop',
          subtitle: '地图站资源',
        ),
        _buildThanksTile(
          icon: Icons.speed,
          title: 'GitHub 镜像节点提供者',
          subtitle: '加速下载',
        ),
        _buildThanksTile(
          icon: Icons.forum_outlined,
          title: '国内论坛 MDTBBS',
          subtitle: '国内下载节点',
        ),
      ],
    );
  }

  /// 赞助名单：功能未做，仅调试构建展示占位
  Widget _buildSponsorCard(BuildContext context) {
    return CuContentPanel(
      title: '赞助名单',
      subtitle: '功能待实现',
      children: [Text('暂无赞助名单', style: _hintStyle(context))],
    );
  }

  /// 加入我们：功能未做，仅调试构建展示占位
  Widget _buildJoinCard(BuildContext context) {
    return CuContentPanel(
      title: '加入我们',
      subtitle: '功能待实现',
      children: [Text('todo 加入我们', style: _hintStyle(context))],
    );
  }

  /// 许可证：协议说明 + 打开许可页的入口
  Widget _buildLicenseCard(BuildContext context) {
    return CuContentPanel(
      title: '许可证',
      subtitle: '开源协议',
      children: [
        Text('本项目基于 MIT 许可证开源', style: _hintStyle(context)),
        _buildActionGrid(context, [
          (
            icon: Icons.description_outlined,
            label: '查看开源许可',
            onTap: () => Navigator.pushNamed(context, licensePageRouteKey),
          ),
        ]),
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
        final columns = constraints.maxWidth < 460 ? 2 : 3;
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

  TextStyle? _hintStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: colors.itemHint);
  }
}
