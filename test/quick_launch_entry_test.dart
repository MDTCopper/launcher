import 'package:copper_launcher/domain/launch_request.dart';
import 'package:copper_launcher/domain/quick_launch_entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// 桌面来源：两种入口在分流上必须完全同构
const _desktopSources = [
  LaunchSource.desktopShortcut,
  LaunchSource.cli,
];

/// 落盘票据的记录形态（只记字段，不碰真实文件）
typedef _Ticket = ({String versionId, String reason});

LaunchRoute _routeFor(
  LaunchSource source, {
  required bool ui,
  required bool service,
}) => QuickLaunchEntry.routeFor(
  source: source,
  uiRunning: ui,
  serviceRunning: service,
);

/// 假的票据写入器：把写进来的内容收进列表
LaunchTicketWriter _collector(List<_Ticket> sink) =>
    ({required String versionId, required String reason}) async {
      sink.add((versionId: versionId, reason: reason));
    };

void main() {
  group('routeFor 纯分流', () {
    test('UI 在线 → 交给 UI（服务在不在都不影响）', () {
      for (final source in _desktopSources) {
        expect(
          _routeFor(source, ui: true, service: false),
          LaunchRoute.uiOnline,
          reason: '$source',
        );
        expect(
          _routeFor(source, ui: true, service: true),
          LaunchRoute.uiOnline,
          reason: '$source',
        );
      }
    });

    test('UI 不在、服务在线 → 交给服务', () {
      for (final source in _desktopSources) {
        expect(
          _routeFor(source, ui: false, service: true),
          LaunchRoute.serviceOnline,
          reason: '$source',
        );
      }
    });

    test('两个都不在 → 本进程进服务模式', () {
      for (final source in _desktopSources) {
        expect(
          _routeFor(source, ui: false, service: false),
          LaunchRoute.startService,
          reason: '$source',
        );
      }
    });

    test('Android 来源 → 走宿主，不受两个探针影响', () {
      for (final ui in [false, true]) {
        for (final service in [false, true]) {
          expect(
            _routeFor(LaunchSource.androidShortcut, ui: ui, service: service),
            LaunchRoute.android,
            reason: 'ui=$ui service=$service',
          );
        }
      }
    });

    test('来源不影响桌面路由：桌面来源结果完全一致', () {
      const states = [
        (ui: false, service: false),
        (ui: false, service: true),
        (ui: true, service: false),
        (ui: true, service: true),
      ];
      for (final state in states) {
        final routes = {
          for (final source in _desktopSources)
            _routeFor(source, ui: state.ui, service: state.service),
        };
        expect(routes, hasLength(1), reason: '$state → $routes');
      }
    });
  });

  group('dispatch 落票据', () {
    test('桌面 UI 在线：写 pending（ui_online），不写 requests', () async {
      final pending = <_Ticket>[];
      final requests = <_Ticket>[];

      final route = await QuickLaunchEntry.dispatch(
        const LaunchRequest('version-1'),
        source: LaunchSource.desktopShortcut,
        uiProbe: () async => true,
        serviceProbe: () async => true,
        pendingWriter: _collector(pending),
        requestWriter: _collector(requests),
      );

      expect(route, LaunchRoute.uiOnline);
      expect(pending, hasLength(1));
      expect(pending.single.versionId, 'version-1');
      expect(pending.single.reason, QuickLaunchEntry.reasonUiOnline);
      expect(requests, isEmpty);
    });

    test('桌面服务在线：写 requests（ui_offline），不写 pending', () async {
      final pending = <_Ticket>[];
      final requests = <_Ticket>[];

      final route = await QuickLaunchEntry.dispatch(
        const LaunchRequest('version-2'),
        source: LaunchSource.desktopShortcut,
        uiProbe: () async => false,
        serviceProbe: () async => true,
        pendingWriter: _collector(pending),
        requestWriter: _collector(requests),
      );

      expect(route, LaunchRoute.serviceOnline);
      expect(requests, hasLength(1));
      expect(requests.single.versionId, 'version-2');
      expect(requests.single.reason, QuickLaunchEntry.reasonUiOffline);
      expect(pending, isEmpty);
    });

    test('两个都不在：返回 startService，且不写任何票据', () async {
      final pending = <_Ticket>[];
      final requests = <_Ticket>[];

      final route = await QuickLaunchEntry.dispatch(
        const LaunchRequest('version-3'),
        source: LaunchSource.cli,
        uiProbe: () async => false,
        serviceProbe: () async => false,
        pendingWriter: _collector(pending),
        requestWriter: _collector(requests),
      );

      expect(route, LaunchRoute.startService);
      expect(pending, isEmpty);
      expect(requests, isEmpty);
    });

    test('Android：返回 android，调用 androidLauncher，探针与写入器都不碰', () async {
      var probeCalls = 0;
      String? launched;
      final pending = <_Ticket>[];
      final requests = <_Ticket>[];

      final route = await QuickLaunchEntry.dispatch(
        const LaunchRequest('version-4'),
        source: LaunchSource.androidShortcut,
        uiProbe: () async {
          probeCalls++;
          return true;
        },
        serviceProbe: () async {
          probeCalls++;
          return true;
        },
        pendingWriter: _collector(pending),
        requestWriter: _collector(requests),
        androidLauncher: (versionId) async => launched = versionId,
      );

      expect(route, LaunchRoute.android);
      expect(launched, 'version-4');
      expect(probeCalls, 0);
      expect(pending, isEmpty);
      expect(requests, isEmpty);
    });

    test('cli 来源与桌面快捷方式走同一条路（默认来源就是 cli）', () async {
      final pending = <_Ticket>[];

      final route = await QuickLaunchEntry.dispatch(
        const LaunchRequest('version-5'),
        uiProbe: () async => true,
        serviceProbe: () async => false,
        pendingWriter: _collector(pending),
      );

      expect(route, LaunchRoute.uiOnline);
      expect(pending.single.reason, QuickLaunchEntry.reasonUiOnline);
    });
  });

  group('路由语义', () {
    test('只有 startService 需要本进程进服务；其余都已交给别人', () {
      expect(LaunchRoute.startService.runsServiceHere, isTrue);
      expect(LaunchRoute.startService.isHandedOff, isFalse);
      for (final route in [
        LaunchRoute.uiOnline,
        LaunchRoute.serviceOnline,
        LaunchRoute.android,
      ]) {
        expect(route.runsServiceHere, isFalse, reason: '$route');
        expect(route.isHandedOff, isTrue, reason: '$route');
      }
    });

    test('只有 android 不是桌面路由', () {
      expect(LaunchRoute.android.isDesktop, isFalse);
      expect(LaunchRoute.uiOnline.isDesktop, isTrue);
      expect(LaunchRoute.serviceOnline.isDesktop, isTrue);
      expect(LaunchRoute.startService.isDesktop, isTrue);
    });

    test('来源的桌面 / Android 判定', () {
      for (final source in _desktopSources) {
        expect(source.isDesktop, isTrue, reason: '$source');
        expect(source.isAndroid, isFalse, reason: '$source');
      }
      expect(LaunchSource.androidShortcut.isDesktop, isFalse);
      expect(LaunchSource.androidShortcut.isAndroid, isTrue);
    });
  });
}
