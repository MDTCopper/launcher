import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PageRoute<dynamic> _page(String name) => PageRouteBuilder<dynamic>(
  settings: RouteSettings(name: name),
  pageBuilder: (_, _, _) => const SizedBox.shrink(),
);

List<String> _labels(List<BreadcrumbSegment> segments) =>
    segments.map((segment) => segment.label).toList();

void main() {
  test('同一个页面从不同入口进入，展开的段不同', () {
    final versionSetting = _page('/version_setting');

    final fromHome = buildBreadcrumb([
      RouteTrailEntry(route: _page('/'), label: '主页'),
      RouteTrailEntry(route: _page('/version_select'), label: '版本选择'),
      RouteTrailEntry(route: versionSetting, label: '版本设置', suffix: '146'),
    ]);
    final fromSetting = buildBreadcrumb([
      RouteTrailEntry(
        route: _page('/setting'),
        label: '设置',
        sections: const ['启动项'],
      ),
      RouteTrailEntry(route: versionSetting, label: '版本设置', suffix: '146'),
    ]);

    expect(_labels(fromHome), ['主页', '版本选择', '版本设置 - 146']);
    expect(_labels(fromSetting), ['设置', '启动项', '版本设置 - 146']);
  });

  test('页内段跟在所属路由段之后，祖先页的页内段也保留', () {
    final segments = buildBreadcrumb([
      RouteTrailEntry(
        route: _page('/community_resources'),
        label: '社区资源',
        sections: const ['模组'],
      ),
      RouteTrailEntry(
        route: _page('/mod_view/download'),
        label: '模组下载',
        suffix: 'New Horizon',
      ),
    ]);

    expect(_labels(segments), ['社区资源', '模组', '模组下载 - New Horizon']);
    expect(
      segments.whereType<InPageBreadcrumb>().map((segment) => segment.label),
      ['模组'],
    );
  });

  test('可点段带着所属路由，只有最后一条路由段是当前段', () {
    final setting = _page('/setting');
    final versionSetting = _page('/version_setting');
    final segments = buildBreadcrumb([
      RouteTrailEntry(route: setting, label: '设置', sections: const ['启动项']),
      RouteTrailEntry(route: versionSetting, label: '版本设置'),
    ]);

    final routeSegments = segments.whereType<RouteBreadcrumb>().toList();
    expect(routeSegments.map((segment) => segment.isCurrent), [false, true]);
    expect(routeSegments.first.route, same(setting));
    expect(routeSegments.last.route, same(versionSetting));
  });

  test('没有动态后缀时只显示段名', () {
    final segments = buildBreadcrumb([
      RouteTrailEntry(route: _page('/'), label: '主页'),
      RouteTrailEntry(
        route: _page('/mod_view/download'),
        label: '模组下载',
        suffix: '',
      ),
    ]);

    expect(_labels(segments), ['主页', '模组下载']);
  });

  testWidgets('页面回写后缀与页内分项互不覆盖', (tester) async {
    final controller = PageTopBarController();
    late PageTopBar bar;
    await tester.pumpWidget(
      MaterialApp(
        home: PageTopBarScope(
          controller: controller,
          child: Builder(
            builder: (context) {
              bar = PageTopBar.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    bar.setSuffix('build 146');
    bar.setSections(const ['设置']);
    expect(controller.value.suffix, 'build 146');
    expect(controller.value.sections, ['设置']);

    bar.setSuffix(null);
    expect(controller.value.sections, ['设置']);
  });

  test('重复写同样的内容不再通知重建', () {
    final controller = PageTopBarController();
    var notified = 0;
    controller.addListener(() => notified++);

    controller.setSections(const ['模组']);
    controller.setSections(const ['模组']);
    controller.setSuffix('New Horizon');
    controller.setSuffix('New Horizon');

    expect(notified, 2);
  });

  test('CuPageRoute 默认转场时长对齐「柔和推入」（610ms 入 / 610ms 退）', () {
    final trail = PageTopBarController();
    addTearDown(trail.dispose);
    final route = CuPageRoute(
      settings: const RouteSettings(name: '/test'),
      trailController: trail,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionsBuilder: (_, _, _, child) => child,
    );

    expect(route.transitionDuration, const Duration(milliseconds: 610));
    expect(
      route.reverseTransitionDuration,
      const Duration(milliseconds: 610),
    );
  });
}
