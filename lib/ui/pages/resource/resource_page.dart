import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/components/panel/cu_list_panel.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'blueprint_view_page.dart';
import 'map_view_page.dart';
import 'mod_view_page.dart';
import 'package_view_page.dart';

/// 资源分项路由
const modViewPageRouteKey = '/community_resources/mod_view';
const packageViewPageRouteKey = '/community_resources/package_view';
const blueprintViewPageRouteKey = '/community_resources/blueprint_view';
const mapViewPageRouteKey = '/community_resources/map_view';

class _ResourceSectionMeta {
  const _ResourceSectionMeta({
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

class ResourcePage extends StatefulWidget {
  const ResourcePage({super.key});

  /// 测试探针：把当前分项复位到指定下标（分项下标是静态状态，用例之间需要复位）
  @visibleForTesting
  static void debugResetSection([int index = 0]) =>
      _ResourcePageState._index = index;

  @override
  State<StatefulWidget> createState() => _ResourcePageState();
}

class _ResourcePageState extends State<ResourcePage> {
  static int _index = 0;

  /// 1280 起算宽屏（宽屏展开），880 落标准档（折叠 56，可拖展开）
  static const _wideBreakpoint = 1000.0;

  List<_ResourceSectionMeta> get _sectionMeta {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return <_ResourceSectionMeta>[
      _ResourceSectionMeta(
        index: 0,
        label: l10n.resourceTabMods,
        subtitle: l10n.resourceTabModsSub,
        icon: CuIcons.mod,
      ),
      _ResourceSectionMeta(
        index: 1,
        label: l10n.resourceTabPackages,
        subtitle: l10n.resourceTabPackagesSub,
        icon: CuIcons.key,
      ),
      _ResourceSectionMeta(
        index: 2,
        label: l10n.resourceTabBlueprints,
        subtitle: l10n.resourceTabBlueprintsSub,
        icon: CuIcons.paste,
      ),
      _ResourceSectionMeta(
        index: 3,
        label: l10n.resourceTabMaps,
        subtitle: l10n.resourceTabMapsSub,
        icon: CuIcons.map,
      ),
    ];
  }

  /// 窄屏页内目录态：首次以窄屏进入资源页时展示分项目录，点击分项后钻入正文
  bool _narrowDirectory = false;
  bool? _lastIsNarrow;
  bool _hasExplicitSubRoute = false;
  bool _topBarSyncScheduled = false;
  PageTopBar? _topBar;

  /// 分项切换的舞台方向：窄屏横向钻入/退回，标准 / 宽屏随左侧侧栏上下推入
  StageDirection _sectionDirection = StageDirection.vertical;

  late final List<Widget> pages = const [
    ModViewPage(),
    PackageViewPage(),
    BlueprintViewPage(),
    MapViewPage(),
  ];

  /// 当前版本真正可见的分项（整合包 / 蓝图 是预览版 TODO，仅 debug 显示）
  List<_ResourceSectionMeta> get _visibleMeta => [
    for (final meta in _sectionMeta)
      if ((meta.index != 1 && meta.index != 2) || kDebugMode) meta,
  ];

  void moveTo(int i) {
    if (!mounted || i == _index) return;
    final forward = i > _index;
    final horizontal =
        _lastIsNarrow ??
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _topBar = PageTopBar.maybeOf(context);
    final name = ModalRoute.of(context)?.settings.name;
    switch (name) {
      case modViewPageRouteKey:
        _index = 0;
        _hasExplicitSubRoute = true;
      case packageViewPageRouteKey:
        _index = 1;
        _hasExplicitSubRoute = true;
      case blueprintViewPageRouteKey:
        _index = 2;
        _hasExplicitSubRoute = true;
      case mapViewPageRouteKey:
        _index = 3;
        _hasExplicitSubRoute = true;
    }
    if (_lastIsNarrow != null) {
      _syncTopBar(isNarrow: _lastIsNarrow!);
    }
  }

  @override
  void dispose() {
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
    final colors = AppColors.of(context);
    return ListView(
      key: const ValueKey('resource_narrow_directory'),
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
                CuListTile(
                  key: ValueKey('resource_directory_item_${meta.index}'),
                  leading: Icon(
                    meta.icon,
                    size: AppIconSize.item,
                    color: colors.itemSecondary,
                  ),
                  title: Text(meta.label),
                  subtitle: Text(meta.subtitle),
                  trailing: Icon(
                    CuIcons.chevronRight,
                    size: AppIconSize.inline,
                    color: colors.itemHint,
                  ),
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
          // 从窄屏目录态拉宽回标准/宽屏时回落到「模组」；再缩回窄屏即固定在「模组」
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
                    persistenceKey: 'page-rail.resource',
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
