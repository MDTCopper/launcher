import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:line_icons/line_icons.dart';

import 'blueprint_view_page.dart';
import 'map_view_page.dart';
import 'mod_view_page.dart';
import 'package_view_page.dart';

///资源分项路由
const modViewPageRouteKey = '/community_resources/mod_view';
const packageViewPageRouteKey = '/community_resources/package_view';
const blueprintViewPageRouteKey = '/community_resources/blueprint_view';
const mapViewPageRouteKey = '/community_resources/map_view';

class ResourcePage extends StatefulWidget {
  const ResourcePage({super.key});

  @override
  State<StatefulWidget> createState() => _ResourcePageState();
}

class _ResourcePageState extends State<ResourcePage> {
  static int _index = 0;

  /// 1280 起算宽屏（宽屏展开），880 落标准档（折叠 56，可拖展开）
  static const _wideBreakpoint = 1000.0;

  static const _sectionLabels = ['模组', '整合包', '蓝图', '地图'];

  late final List<Widget> pages = const [
    ModViewPage(),
    PackageViewPage(),
    BlueprintViewPage(),
    MapViewPage(),
  ];

  /// 当前版本真正可见的分项（整合包 / 蓝图 是预览版 TODO，仅 debug 显示）
  List<int> get _visibleIndices => [
    0,
    if (kDebugMode) 1,
    if (kDebugMode) 2,
    3,
  ];

  void moveTo(int i) {
    if (!mounted) return;
    setState(() => _index = i);
    _reportSection();
  }

  /// 当前分项作为页内段显示在顶栏「社区资源」之后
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
      case modViewPageRouteKey:
        _index = 0;
      case packageViewPageRouteKey:
        _index = 1;
      case blueprintViewPageRouteKey:
        _index = 2;
      case mapViewPageRouteKey:
        _index = 3;
    }
    _reportSection();
  }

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
    _railItem(icon: LineIcons.puzzlePiece, label: '模组', index: 0),
    //TODO 标准待定
    if (kDebugMode)
      _railItem(icon: Icons.token_outlined, label: '整合包', index: 1),
    //TODO 蓝图站还没接，预览版先隐藏
    if (kDebugMode)
      _railItem(icon: Icons.paste_outlined, label: '蓝图', index: 2),
    _railItem(icon: Icons.map_outlined, label: '地图', index: 3),
  ];

  /// 窄屏：侧栏隐藏，分项切换由「内容区内嵌切换」接管（页内导航规范手段 2）
  Widget _narrowSwitcher() {
    final indices = _visibleIndices;
    final value = indices.indexOf(_index).clamp(0, indices.length - 1);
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
          width: indices.length * 96,
          child: CuSegment(
            options: [for (final i in indices) _sectionLabels[i]],
            value: value,
            onChanged: (position) => moveTo(indices[position]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 单一控制源：侧栏展开态 / 宽度只由 CuPageRail 自己的持久化决定；
    // 旧的 subNavigationCollapse 顶栏开关在本页已撤掉（app_shell 只删了那条死监听）
    return LayoutBuilder(
      builder: (context, constraints) {
        final tier = mainLayoutTierOf(
          context,
          constraints.maxWidth,
          wideBreakpoint: _wideBreakpoint,
        );
        final isNarrow = tier == MainLayoutTier.narrow;
        return MainPageLayout(
          wideBreakpoint: _wideBreakpoint,
          railSide: MainRailSide.left,
          pageBuilder: (context, tier) => pages[_index],
          navigationRail: isNarrow
              ? null
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.related),
                  child: CuPageRail(
                    tier: tier,
                    persistenceKey: 'page-rail.resource',
                    items: _railItems(),
                  ),
                ),
          narrowTopBar: isNarrow ? _narrowSwitcher() : null,
        );
      },
    );
  }
}
