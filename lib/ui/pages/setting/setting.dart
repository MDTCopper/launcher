import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/help_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'game_setting_page.dart';
import 'launch_setting_page.dart';
import 'download_setting_page.dart';
import 'launcher_setting_page.dart';

//设置分项路由
const launchSettingPageRouteKey = '/setting/launch_setting';
const gameSettingPageRouteKey = '/setting/game_setting';
const personalizedSettingPageRouteKey = '/setting/personalized_setting';
const otherSettingPageRouteKey = '/setting/other_setting';
const helpPageRouteKey = '/setting/help';
const aboutPageRouteKey = '/setting/about';

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  /// 测试探针：把当前分项复位到指定下标（分项下标是静态状态，用例之间需要复位）
  @visibleForTesting
  static void debugResetSection([int index = 0]) =>
      _SettingPageState._index = index;

  @override
  State<StatefulWidget> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  static int _index = 0;

  /// 1280 起算宽屏（宽屏展开），880 落标准档（折叠 56，可拖展开）
  static const _wideBreakpoint = 1000.0;

  static const _sectionLabels = ['启动项', '游戏内设置', '启动器设置', '下载设置', '帮助', '关于'];

  /// 分项切换的舞台方向：窄屏随顶部分段左右推入，标准 / 宽屏随左侧侧栏上下推入
  StageDirection _sectionDirection = StageDirection.vertical;

  late final List<Widget> pages = const [
    LaunchSettingPage(),
    GameSettingPage(),
    LauncherSettingPage(),
    DownloadSettingPage(),
    HelpPage(),
    AboutPage(),
  ];

  void moveTo(int i) {
    if (!mounted || i == _index) return;
    final forward = i > _index;
    final horizontal = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    setState(() {
      _sectionDirection = StageDirection.step(
        forward: forward,
        horizontal: horizontal,
      );
      _index = i;
    });
    _reportSection();
  }

  /// 当前分项作为页内段显示在顶栏「设置」之后
  void _reportSection() {
    if (!mounted) return;
    final index = _index.clamp(0, _sectionLabels.length - 1);
    PageTopBar.of(context).setSections([_sectionLabels[index]]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    //根据进入时的路由决定初始分项
    final name = ModalRoute.of(context)?.settings.name;
    switch (name) {
      case launchSettingPageRouteKey:
        _index = 0;
      case gameSettingPageRouteKey:
        _index = 1;
      case personalizedSettingPageRouteKey:
        _index = 2;
      case otherSettingPageRouteKey:
        _index = 3;
      case helpPageRouteKey:
        _index = 4;
      case aboutPageRouteKey:
        _index = 5;
    }
    _reportSection();
  }

  /// 当前版本真正可见的分项（帮助页是 TODO，仅 debug 显示）
  List<int> get _visibleIndices => [0, 1, 2, 3, if (kDebugMode) 4, 5];

  CuPageRailItem _railItem({
    required IconData icon,
    required String label,
    required int index,
  }) => CuPageRailItem(
    icon: Icon(icon),
    label: label,
    selected: _index == index,
    onTap: () => moveTo(index),
  );

  List<CuPageRailItem> _railItems() => [
    _railItem(icon: Icons.rocket_launch_outlined, label: '启动项', index: 0),
    _railItem(icon: Icons.gamepad_outlined, label: '游戏内设置', index: 1),
    _railItem(icon: Symbols.deployed_code, label: '启动器设置', index: 2),
    _railItem(icon: Icons.download, label: '下载设置', index: 3),
    //TODO 后续版本实现
    if (kDebugMode)
      _railItem(icon: Icons.help_center_outlined, label: '帮助', index: 4),
    _railItem(icon: Icons.info_outline, label: '关于', index: 5),
  ];

  /// 窄屏：侧栏隐藏，分项切换由「内容区内嵌切换」接管（页内导航规范手段 2）
  Widget _narrowSwitcher() {
    final indices = _visibleIndices;
    final value = indices.indexOf(_index).clamp(0, indices.length - 1);
    // 每格至少容纳「游戏内设置」5 个字，放不下时整条横向滚动
    const itemWidth = 104.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.tight,
        AppSpacing.related,
        0,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: indices.length * itemWidth,
          child: CuSegment(
            options: [for (final i in indices) _sectionLabels[i]],
            value: value,
            onChanged: (position) => moveTo(indices[position]),
          ),
        ),
      ),
    );
  }

  /// 分项内容舞台：跨档位结构固定（槽位数量与类型都不变），只换尺寸，
  /// 页面 State、滚动位置与已载入数据都不随窗口档位重建
  Widget _buildSectionStage() {
    return LayoutBuilder(
      builder: (context, constraints) => SectionStage.section(
        stageId: _index,
        direction: _sectionDirection,
        child: SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: pages[_index],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // 三档外壳自己搭：侧栏 / 顶部分项槽位数量恒定，只有尺寸与内容随档位换，
    // 这样 880 ↔ 1280 ↔ 360 跨档时正文子树不会被重建（旧的“调整窗口无端刷新”根因）
    return LayoutBuilder(
      builder: (context, constraints) {
        final tier = mainLayoutTierOf(
          context,
          constraints.maxWidth,
          wideBreakpoint: _wideBreakpoint,
        );
        final isNarrow = tier == MainLayoutTier.narrow;
        return Row(
          children: [
            // 侧栏槽位：窄屏零尺寸，标准折叠 / 宽屏展开，展开态由 CuPageRail 自己持久化
            if (isNarrow)
              const SizedBox.shrink()
            else
              Padding(
                padding: const EdgeInsets.all(AppSpacing.related),
                child: CuPageRail(
                  tier: tier,
                  persistenceKey: 'page-rail.setting',
                  items: _railItems(),
                ),
              ),
            if (isNarrow)
              const SizedBox.shrink()
            else
              VerticalDivider(
                width: AppBorderWidth.hairline,
                thickness: AppBorderWidth.hairline,
                color: colors.border,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 顶部分项槽位：窄屏出内嵌分段，其余档零高占位（保持子节点数量恒定）
                  if (isNarrow) _narrowSwitcher() else const SizedBox.shrink(),
                  Expanded(child: _buildSectionStage()),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
