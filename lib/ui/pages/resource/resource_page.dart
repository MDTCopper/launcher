import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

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

  List<String> get _sectionLabels {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return [
      l10n.resourceTabMods,
      l10n.resourceTabPackages,
      l10n.resourceTabBlueprints,
      l10n.resourceTabMaps,
    ];
  }

  late final List<Widget> pages = const [
    ModViewPage(),
    PackageViewPage(),
    BlueprintViewPage(),
    MapViewPage(),
  ];

  /// 分项切换的舞台方向：窄屏随顶部分段左右推入，标准 / 宽屏随左侧侧栏上下推入
  StageDirection _sectionDirection = StageDirection.vertical;

  /// 当前版本真正可见的分项（整合包 / 蓝图 是预览版 TODO，仅 debug 显示）
  List<int> get _visibleIndices => [
    0,
    if (kDebugMode) 1,
    if (kDebugMode) 2,
    3,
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

  List<CuPageRailItem> _railItems() {
    final labels = _sectionLabels;
    return [
      _railItem(icon: CuIcons.mod, label: labels[0], index: 0),
      if (kDebugMode)
        _railItem(icon: Icons.token_outlined, label: labels[1], index: 1),
      if (kDebugMode)
        _railItem(icon: Icons.paste_outlined, label: labels[2], index: 2),
      _railItem(icon: CuIcons.map, label: labels[3], index: 3),
    ];
  }

  /// 窄屏：侧栏隐藏，分项切换由「内容区内嵌切换」接管（页内导航规范手段 2）
  ///
  /// 4 个分项在 360 宽下放得下，按可用宽等分（每项不小于 88），不靠横滚；
  /// 仅在更窄窗口放不下时才退化为横滚
  Widget _narrowSwitcher({required double availableWidth}) {
    final indices = _visibleIndices;
    final value = indices.indexOf(_index).clamp(0, indices.length - 1);
    final contentWidth = availableWidth - AppSpacing.tight * 2;
    final itemWidth = (contentWidth / indices.length).clamp(88.0, 112.0);
    final totalWidth = itemWidth * indices.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.tight,
        AppSpacing.tight,
        AppSpacing.tight,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: totalWidth,
            child: CuSegment(
              options: [for (final i in indices) _sectionLabels[i]],
              value: value,
              onChanged: (position) => moveTo(indices[position]),
            ),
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
    // 三档外壳自己搭：侧栏 / 顶部分项槽位数量恒定，只有尺寸与内容随档位换；
    // 不依赖 MainPageLayout 的条件槽位，跨档时正文子树（页面 State）不会被重建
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
            // 侧栏与内容之间不再画分隔竖线：侧栏卡自己的描边足够分界
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 顶部分项槽位：窄屏出内嵌分段，其余档零高占位（保持子节点数量恒定）
                  if (isNarrow)
                    _narrowSwitcher(availableWidth: constraints.maxWidth)
                  else
                    const SizedBox.shrink(),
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
