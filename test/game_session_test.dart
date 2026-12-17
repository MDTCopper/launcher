import 'dart:io';

import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/launch_args.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('copper_session_test_');
    AppPaths.overrideForTesting(root.path);
    await GameSessionStore.ensureDirs();
  });

  tearDown(() async {
    AppPaths.overrideForTesting(null);
    try {
      await root.delete(recursive: true);
    } catch (_) {}
  });

  test('会话能原子写入、列出、按活跃过滤与删除', () async {
    final session = GameSession(
      id: 'abc123',
      versionId: 'v1',
      tag: 'new horizon',
      phase: 'running',
      startedAt: DateTime.now(),
      servicePid: 1234,
      gamePid: 5678,
      cloudEnabled: true,
    );
    await GameSessionStore.save(session);

    final loaded = await GameSessionStore.find('abc123');
    expect(loaded, isNotNull);
    expect(loaded!.versionId, 'v1');
    expect(loaded.phase, 'running');
    expect(loaded.gamePid, 5678);
    expect(loaded.cloudEnabled, isTrue);

    expect((await GameSessionStore.list()).length, 1);
    expect((await GameSessionStore.active()).length, 1);

    session.phase = 'done';
    await GameSessionStore.save(session);
    expect((await GameSessionStore.active()), isEmpty);

    await GameSessionStore.remove('abc123');
    expect(await GameSessionStore.find('abc123'), isNull);
  });

  test('会话 owner 能写读，默认 service', () async {
    final session = GameSession(
      id: 'owner01',
      versionId: 'v1',
      tag: 'tag',
      phase: 'running',
      startedAt: DateTime.now(),
      servicePid: 1,
      gamePid: 2,
    );
    expect(session.owner, 'service');
    await GameSessionStore.save(session);
    final loaded = await GameSessionStore.find('owner01');
    expect(loaded?.owner, 'service');
  });

  test('takeover 请求写入后能被服务取走', () async {
    await GameSessionStore.requestTakeover('s1');
    await GameSessionStore.requestTakeover('s2');
    final ids = await GameSessionStore.takeTakeoverRequests();
    expect(ids.toSet(), {'s1', 's2'});
    expect(await GameSessionStore.takeTakeoverRequests(), isEmpty);
  });

  test('saveSync 退出前同步落盘', () async {
    final session = GameSession(
      id: 'sync01',
      versionId: 'v1',
      tag: 'tag',
      phase: 'running',
      startedAt: DateTime.now(),
      servicePid: 0,
      gamePid: 4321,
    );
    GameSessionStore.saveSync(session);
    final loaded = await GameSessionStore.find('sync01');
    expect(loaded?.gamePid, 4321);
    expect(loaded?.phase, 'running');
  });

  test('service / ui pid 文件能写能读能清', () async {
    await GameSessionStore.writeServicePid();
    expect(await GameSessionStore.servicePid(), pid);
    expect(await GameSessionStore.isServiceRunning(), isTrue);

    await GameSessionStore.writeUiPid();
    expect(await GameSessionStore.uiPid(), pid);
    expect(await GameSessionStore.isUiRunning(), isTrue);

    await GameSessionStore.clearServicePid();
    expect(await GameSessionStore.servicePid(), isNull);
    expect(await GameSessionStore.isServiceRunning(), isFalse);
  });

  test('pending / requests 请求写入后能被取走且只取一次', () async {
    await GameSessionStore.writePending(versionId: 'v1', reason: 'ui_online');
    await GameSessionStore.writeRequest(
      versionId: 'v2',
      reason: 'service_launch',
    );

    final pending = await GameSessionStore.takePending();
    expect(pending.length, 1);
    expect(pending.single.versionId, 'v1');
    expect(pending.single.reason, 'ui_online');
    expect(await GameSessionStore.takePending(), isEmpty);

    final requests = await GameSessionStore.takeRequests();
    expect(requests.single.versionId, 'v2');
    expect(await GameSessionStore.takeRequests(), isEmpty);
  });

  group('LaunchArgs', () {
    test('空格 / 等号形式都能解析', () {
      final a = LaunchArgs.parse(['--launch-version', 'v1']);
      expect(a.launchVersionId, 'v1');
      expect(a.isQuickLaunch, isTrue);

      final b = LaunchArgs.parse(['--launch-version=v2']);
      expect(b.launchVersionId, 'v2');

      final c = LaunchArgs.parse([
        '--cloud-service',
        '--launch-version',
        'v3',
        '--adopt-all',
        '--recover',
      ]);
      expect(c.service, isTrue);
      expect(c.launchVersionId, 'v3');
      expect(c.isQuickLaunch, isFalse);
      expect(c.adoptAll, isTrue);
      expect(c.recover, isTrue);
    });

    test('--resume-launch 优先作为 UI 启动请求', () {
      final args = LaunchArgs.parse(['--resume-launch', 'v9']);
      expect(args.resumeVersionId, 'v9');
      expect(args.uiVersionId, 'v9');
      expect(args.isQuickLaunch, isFalse);
    });

    test('没有快捷启动参数时不误判', () {
      final args = LaunchArgs.parse([]);
      expect(args.isQuickLaunch, isFalse);
      expect(args.uiVersionId, isNull);
    });
  });
}
