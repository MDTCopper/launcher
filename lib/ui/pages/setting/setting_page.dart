import 'dart:io';

import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/panel/cu_list_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/help_page.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';

import 'download_setting_page.dart';
import 'game/game_setting_page.dart';
import 'launch_setting_page.dart';
import 'launcher_setting_page.dart';

//设置分项路由
const launchSettingPageRouteKey = '/setting/launch_setting';
const gameSettingPageRouteKey = '/setting/game_setting';
const personalizedSettingPageRouteKey = '/setting/personalized_setting';
const otherSettingPageRouteKey = '/setting/other_setting';
const helpPageRouteKey = '/setting/help';
const aboutPageRouteKey = '/setting/about';

class _SettingSectionMeta {
  const _SettingSectionMeta({
    required this.index,
    required this.label,
    required this.subtitle,
    required this.icon,
  });

  final int index;
  final String label;
  final String subtitle;
  final IconData icon;
}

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

  List<_SettingSectionMeta> get _sectionMeta {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return <_SettingSectionMeta>[
      _SettingSectionMeta(
        index: 0,
        label: l10n.settingSectionLaunch,
        subtitle: Platform.isAndroid
            ? l10n.settingSectionLaunchSubAndroid
            : l10n.settingSectionLaunchSubDesktop,
        icon: CuIcons.rocket,
      ),
      _SettingSectionMeta(
        index: 1,
        label: l10n.settingSectionGame,
        subtitle: l10n.settingSectionGameSub,
        icon: CuIcons.gamepad,
      ),
      _SettingSectionMeta(
        index: 2,
        label: l10n.settingSectionLauncher,
        subtitle: Platform.isAndroid
            ? l10n.settingSectionLauncherSubAndroid
            : l10n.settingSectionLauncherSubDesktop,
        icon: CuIcons.deployedCode,
      ),
      _SettingSectionMeta(
        index: 3,
        label: l10n.settingSectionDownload,
        subtitle: l10n.settingSectionDownloadSub,
        icon: CuIcons.download,
      ),
      _SettingSectionMeta(
        index: 4,
        label: l10n.settingSectionHelp,
        subtitle: l10n.settingSectionHelpSub,
        icon: CuIcons.helpCircle,
      ),
      _SettingSectionMeta(
        index: 5,
        label: l10n.settingSectionAbout,
        subtitle: l10n.settingSectionAboutSub,
        icon: CuIcons.info,
      ),
    ];
  }

  /// 窄屏页内目录态：首次以窄屏进入设置页时展示分组目录，点击分项后钻入正文
  bool _narrowDirectory = false;
  bool? _lastIsNarrow;
  bool _hasExplicitSubRoute = false;
  bool _topBarSyncScheduled = false;
  PageTopBar? _topBar;

  /// 分项切换的舞台方向：窄屏横向钻入/退回，标准 / 宽屏随左侧侧栏上下推入
  StageDirection _sectionDirection = StageDirection.vertical;

  late final List<Widget> pages = const [
    LaunchSettingPage(),
    GameSettingPage(),
    LauncherSettingPage(),
    DownloadSettingPage(),
    HelpPage(),
    AboutPage(),
  ];

  List<_SettingSectionMeta> get _visibleMeta => _sectionMeta;

  void moveTo(int i) {
    if (!mounted || i == _index) return;
    final forward = i > _index;
    final horizontal = _lastIsNarrow ??
        AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    setState(() {
      _sectionDirection = StageDirection.step(
        forward: forward,
        horizontal: horizontal,
      );
      _index = i;
      _narrowDirectory = false;
    });
    _syncTopBar(isNarrow: _lastIsNarrow ?? false);
  }

  void _openFromDirectory(int i) {
    if (!mounted) return;
    setState(() {
      _index = i;
      _narrowDirectory = false;
      _sectionDirection = StageDirection.horizontal(forward: true);
    });
    _syncTopBar(isNarrow: true);
  }

  void _exitNarrowSection() {
    if (!mounted || _narrowDirectory) return;
    setState(() {
      _narrowDirectory = true;
      _sectionDirection = StageDirection.horizontal(forward: false);
    });
    _syncTopBar(isNarrow: true);
  }

  void _syncTopBar({required bool isNarrow}) {
    if (!mounted) return;
    final topBar = _topBar ?? PageTopBar.maybeOf(context);
    if (topBar == null) return;
    if (isNarrow && _narrowDirectory) {
      topBar.setSections(const []);
      topBar.setBackHandler(null);
      topBar.setSectionOptions(const []);
      return;
    }
    final index = _index.clamp(0, _sectionMeta.length - 1);
    topBar.setSections([_sectionMeta[index].label]);
    topBar.setBackHandler(isNarrow ? _exitNarrowSection : null);
    topBar.setSectionOptions([
      for (final meta in _visibleMeta)
        PageTopBarSectionOption(
          label: meta.label,
          icon: meta.icon,
          selected: meta.index == index,
          onSelected: () => moveTo(meta.index),
        ),
    ]);
  }

  void _scheduleTopBarSync() {
    if (_topBarSyncScheduled) return;
    _topBarSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _topBarSyncScheduled = false;
      if (!mounted) return;
      _syncTopBar(isNarrow: _lastIsNarrow ?? false);
    });
  }

  void _handleHelpAnchor() {
    if (HelpNavigation.pendingAnchor.value != null) {
      moveTo(4);
    }
  }

  @override
  void initState() {
    super.initState();
    HelpNavigation.pendingAnchor.addListener(_handleHelpAnchor);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _topBar = PageTopBar.maybeOf(context);
    final name = ModalRoute.of(context)?.settings.name;
    switch (name) {
      case launchSettingPageRouteKey:
        _index = 0;
        _hasExplicitSubRoute = true;
      case gameSettingPageRouteKey:
        _index = 1;
        _hasExplicitSubRoute = true;
      case personalizedSettingPageRouteKey:
        _index = 2;
        _hasExplicitSubRoute = true;
      case otherSettingPageRouteKey:
        _index = 3;
        _hasExplicitSubRoute = true;
      case helpPageRouteKey:
        _index = 4;
        _hasExplicitSubRoute = true;
      case aboutPageRouteKey:
        _index = 5;
        _hasExplicitSubRoute = true;
    }
    if (_lastIsNarrow != null) {
      _syncTopBar(isNarrow: _lastIsNarrow!);
    }
  }

  @override
  void dispose() {
    HelpNavigation.pendingAnchor.removeListener(_handleHelpAnchor);
    _topBar?.setBackHandler(null);
    _topBar?.setSectionOptions(const []);
    super.dispose();
  }

  List<CuPageRailItem> _railItems() => [
    for (final meta in _visibleMeta)
      CuPageRailItem(
        icon: Icon(meta.icon),
        label: meta.label,
        selected: _index == meta.index,
        onTap: () => moveTo(meta.index),
      ),
  ];

  /// 窄屏一级分项目录：点选后页内横向推入对应分段，顶栏面包屑随之追加并拦截返回键
  Widget _buildNarrowDirectory(BuildContext context) {
    return ListView(
      key: const ValueKey('setting_narrow_directory'),
      padding: const EdgeInsets.all(AppSpacing.related),
      children: [
        StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(
            enterBegin: 0.98,
            exitEnd: 0.985,
          ),
          child: CuListPanel(
            margin: EdgeInsets.zero,
            children: [
              for (final meta in _visibleMeta)
                CuEntryTile(
                  key: ValueKey('setting_directory_item_${meta.index}'),
                  icon: meta.icon,
                  title: meta.label,
                  subtitle: meta.subtitle,
                  onTap: () => _openFromDirectory(meta.index),
                ),
            ],
          ),
        ),
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 分项内容舞台：跨档位结构固定（槽位数量与类型都不变），只换尺寸，
  /// 页面 State、滚动位置与已载入数据都不随窗口档位重建
  Widget _buildSectionStage(bool isNarrow) {
    final showDirectory = isNarrow && _narrowDirectory;
    return LayoutBuilder(
      builder: (context, constraints) => SectionStage.section(
        stageId: showDirectory ? -1 : _index,
        direction: _sectionDirection,
        parentSlotOffset: isNarrow ? 0 : 1,
        child: SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: showDirectory ? _buildNarrowDirectory(context) : pages[_index],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 三档外壳自己搭：侧栏 / 正文槽位数量恒定，跨档时正文子树不会被重建
    return LayoutBuilder(
      builder: (context, constraints) {
        final tier = mainLayoutTierOf(
          context,
          constraints.maxWidth,
          wideBreakpoint: _wideBreakpoint,
        );
        final isNarrow = tier == MainLayoutTier.narrow;

        if (_lastIsNarrow == null) {
          _lastIsNarrow = isNarrow;
          if (isNarrow && !_hasExplicitSubRoute) {
            _narrowDirectory = true;
          }
          _scheduleTopBarSync();
        } else if (_lastIsNarrow != isNarrow) {
          _lastIsNarrow = isNarrow;
          // 从窄屏目录态拉宽回标准/宽屏时回落到「启动项」；再缩回窄屏即固定在「启动项」
          if (!isNarrow && _narrowDirectory) {
            _index = 0;
            _narrowDirectory = false;
          }
          _scheduleTopBarSync();
        }

        return Row(
          children: [
            // 侧栏槽位：窄屏零尺寸，标准折叠 / 宽屏展开，展开态由 CuPageRail 自己持久化
            if (isNarrow)
              const SizedBox.shrink()
            else
              StageItem(
                slot: 0,
                transitionBuilder: StageTransitions.depthSlide(
                  enterBegin: 0.98,
                  exitEnd: 0.985,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.related,
                    AppSpacing.related,
                    0,
                    AppSpacing.related,
                  ),
                  child: CuPageRail(
                    tier: tier,
                    persistenceKey: 'page-rail.setting',
                    items: _railItems(),
                  ),
                ),
              ),
            Expanded(child: _buildSectionStage(isNarrow)),
          ],
        );
      },
    );
  }
}
