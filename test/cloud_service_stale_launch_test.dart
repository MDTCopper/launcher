import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/domain/cloud_service_process.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('copper_stale_launch_');
    AppPaths.overrideForTesting(root.path);
    config = AppConfig(version: 'test', versionOptions: VersionOptions.fromJson({}));
    await GameSessionStore.ensureDirs();
  });

  tearDown(() async {
    AppPaths.overrideForTesting(null);
    try {
      await root.delete(recursive: true);
    } catch (_) {}
  });

  GameSession session({
    String id = 's1',
    String versionId = 'v1',
    String phase = 'launching',
    int? gamePid,
    required DateTime startedAt,
  }) => GameSession(
    id: id,
    versionId: versionId,
    tag: 'tag',
    phase: phase,
    startedAt: startedAt,
    servicePid: 1,
    gamePid: gamePid,
  );

  LaunchMindustryTask launchTask(String id, TaskStatus status) {
    final version = Mindustry(
      id: id,
      tag: 'tag',
      release: 'v160.7',
      path: 'versions/tag',
      jarPath: 'versions/tag/body.jar',
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: false,
      addTime: DateTime.now(),
    );
    return LaunchMindustryTask(version)..status = status;
  }

  group('会话推进', () {
    test('进程创建后写回 gamePid 并把 launching 推进到 running', () {
      final target = session(startedAt: DateTime.now());

      final changed = CloudServiceProcess.advanceSession(
        target,
        gamePid: 38032,
        taskStatus: TaskStatus.process,
      );

      expect(changed, isTrue);
      expect(target.phase, 'running');
      expect(target.gamePid, 38032);

      // 状态没变就不该重复落盘
      expect(
        CloudServiceProcess.advanceSession(
          target,
          gamePid: 38032,
          taskStatus: TaskStatus.process,
        ),
        isFalse,
      );
    });

    test('任务还没起进程时只等 gamePid，phase 不动', () {
      final target = session(startedAt: DateTime.now());

      expect(
        CloudServiceProcess.advanceSession(
          target,
          gamePid: null,
          taskStatus: TaskStatus.pending,
        ),
        isFalse,
      );
      expect(target.phase, 'launching');
      expect(target.gamePid, isNull);
    });
  });

  group('任务表选任务', () {
    test('上一局已结束的任务不能被当成这一局', () {
      final previous = launchTask('v1', TaskStatus.completed);
      final current = launchTask('v1', TaskStatus.process);

      // 任务表按插入顺序保留旧任务，取第一个就是上一局
      final picked = CloudServiceProcess.findRunningTask([
        previous,
        current,
      ], 'v1');

      expect(picked, same(current));
    });

    test('只有已结束的任务时返回 null，交给上层按启动失败处理', () {
      final previous = launchTask('v1', TaskStatus.completed);

      expect(CloudServiceProcess.findRunningTask([previous], 'v1'), isNull);
    });

    test('别的版本的任务不算', () {
      final other = launchTask('v2', TaskStatus.process);

      expect(CloudServiceProcess.findRunningTask([other], 'v1'), isNull);
    });
  });

  group('卡死会话自愈', () {
    test('launching 且没有 gamePid、超过阈值才算卡死', () {
      final now = DateTime.now();

      expect(
        CloudServiceProcess.isStaleLaunch(
          session(startedAt: now.subtract(const Duration(minutes: 5))),
          now: now,
        ),
        isTrue,
      );
      // 还在正常启动窗口里
      expect(
        CloudServiceProcess.isStaleLaunch(
          session(startedAt: now.subtract(const Duration(seconds: 10))),
          now: now,
        ),
        isFalse,
      );
      // 已经写回 gamePid：按活跃会话处理
      expect(
        CloudServiceProcess.isStaleLaunch(
          session(
            startedAt: now.subtract(const Duration(minutes: 5)),
            gamePid: 46572,
          ),
          now: now,
        ),
        isFalse,
      );
      expect(
        CloudServiceProcess.isStaleLaunch(
          session(
            phase: 'running',
            startedAt: now.subtract(const Duration(minutes: 5)),
            gamePid: 46572,
          ),
          now: now,
        ),
        isFalse,
      );
    });

    test('卡死的会话会被收尾，不再挂在活跃列表里', () async {
      final stale = session(
        id: 'dead01',
        startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      await GameSessionStore.save(stale);
      expect((await GameSessionStore.active()).single.id, 'dead01');

      final recovered = await CloudServiceProcess.debugCreate()
          .sweepStaleLaunchesForTest();

      expect(recovered, 1);
      expect(await GameSessionStore.active(), isEmpty);
      final after = await GameSessionStore.find('dead01');
      expect(after!.phase, isNot('launching'));
    });

    test('正常的启动中会话不会被误收尾', () async {
      final launching = session(id: 'live01', startedAt: DateTime.now());
      await GameSessionStore.save(launching);

      final recovered = await CloudServiceProcess.debugCreate()
          .sweepStaleLaunchesForTest();

      expect(recovered, 0);
      final after = await GameSessionStore.find('live01');
      expect(after!.phase, 'launching');
    });
  });
}
