import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/launch_exit.dart';
import 'package:copper_launcher/domain/launch_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 退出行解析与分类：退出码要按整数判，不能按子串判
void main() {
  group('退出行解析', () {
    test('锚定 exit <码> 才认，普通日志不认', () {
      expect(parseExitCodeLine('exit 0'), 0);
      expect(parseExitCodeLine(' exit 0 '), 0);
      expect(parseExitCodeLine('exit -1'), -1);
      expect(parseExitCodeLine('exit -1073741819'), -1073741819);

      expect(parseExitCodeLine('exiting game'), isNull);
      expect(parseExitCodeLine('exit'), isNull);
      expect(parseExitCodeLine('exit code 0'), isNull);
      expect(parseExitCodeLine('game exit 0'), isNull);
      expect(parseExitCodeLine(' exit -1073741819 trailing'), isNull);
    });

    test('0 正常、-1 停止、其余异常', () {
      expect(classifyExitCode(0), LaunchExitKind.normal);
      expect(classifyExitCode(-1), LaunchExitKind.stopped);

      // Windows 崩溃码含 0，不能按 contains('0') 判成正常
      expect(classifyExitCode(-1073741819), LaunchExitKind.crashed);
      expect(classifyExitCode(1), LaunchExitKind.crashed);
      expect(classifyExitCode(10), LaunchExitKind.crashed);
      expect(classifyExitCode(null), LaunchExitKind.crashed);
    });
  });

  group('last-launch.json', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('copper_launch_record');
      AppPaths.overrideForTesting(root.path);
    });

    tearDown(() {
      AppPaths.overrideForTesting(null);
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    test('开始与结束各写一次，退出码与时长都在', () async {
      final startedAt = DateTime(2026, 11, 15, 10);
      await LaunchRecordStore.recordLaunchStart(
        versionId: 'version-1',
        tag: 'v160.7',
        startedAt: startedAt,
        gamePid: 4321,
        fromShortcut: true,
        viaLoader: true,
      );

      final lastFile = LaunchRecordStore.lastFile;
      expect(lastFile.existsSync(), isTrue);
      expect(p.normalize(lastFile.parent.path), p.normalize(root.path));

      final started = await LaunchRecordStore.readLast();
      expect(started, isNotNull);
      expect(started!.versionId, 'version-1');
      expect(started.tag, 'v160.7');
      expect(started.startedAt, startedAt);
      expect(started.gamePid, 4321);
      expect(started.exitCode, isNull);
      expect(started.completedAt, isNull);
      expect(started.duration, isNull);
      expect(started.fromShortcut, isTrue);
      expect(started.viaLoader, isTrue);
      expect(started.diagnosis, isNull);

      await LaunchRecordStore.recordLaunchEnd(
        exitCode: -1073741819,
        completedAt: startedAt.add(const Duration(minutes: 3)),
      );

      final ended = await LaunchRecordStore.readLast();
      expect(ended, isNotNull);
      expect(ended!.exitCode, -1073741819);
      expect(ended.duration, const Duration(minutes: 3));
      expect(ended.gamePid, 4321);
      expect(ended.fromShortcut, isTrue);

      // 落下的是完整 JSON，没有留半截临时文件
      final decoded = jsonDecode(lastFile.readAsStringSync());
      expect(decoded, isA<Map<String, dynamic>>());
      expect((decoded as Map<String, dynamic>)['exitCode'], -1073741819);
      final leftovers = root
          .listSync(recursive: true)
          .where((entity) => entity.path.endsWith('.tmp'));
      expect(leftovers, isEmpty);
    });

    test('没有开始记录时不写退出，历史只留最近 5 份', () async {
      await LaunchRecordStore.recordLaunchEnd(exitCode: 0);
      expect(LaunchRecordStore.lastFile.existsSync(), isFalse);

      final base = DateTime(2026, 11, 15, 9);
      for (var index = 0; index < 7; index++) {
        final startedAt = base.add(Duration(minutes: index));
        await LaunchRecordStore.recordLaunchStart(
          versionId: 'version-$index',
          tag: 'v$index',
          startedAt: startedAt,
        );
        await LaunchRecordStore.recordLaunchEnd(
          exitCode: index == 0 ? 0 : -1,
          completedAt: startedAt.add(const Duration(minutes: 1)),
        );
      }

      final historyFiles = LaunchRecordStore.historyDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      expect(historyFiles, hasLength(LaunchRecordStore.historyLimit));

      // 留的是最新的那几份
      final stamps =
          historyFiles
              .map((file) => int.parse(p.basenameWithoutExtension(file.path)))
              .toList()
            ..sort();
      expect(
        stamps.first,
        base.add(const Duration(minutes: 2)).millisecondsSinceEpoch,
      );
      expect(
        stamps.last,
        base.add(const Duration(minutes: 6)).millisecondsSinceEpoch,
      );
    });

    test('读坏文件按没有记录处理', () async {
      LaunchRecordStore.lastFile.writeAsStringSync('{"versionId": 1');
      expect(await LaunchRecordStore.readLast(), isNull);

      LaunchRecordStore.lastFile.writeAsStringSync('{"tag": "没版本"}');
      expect(await LaunchRecordStore.readLast(), isNull);
    });
  });
}
