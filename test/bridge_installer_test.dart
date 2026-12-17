import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 桥的版本解析：git ref 广告拿到的 tag 列表、release 接口的兜底解析
void main() {
  group('release 接口兜底：优先版本号发行版，没有就用 snapshot', () {
    test('挑版本号最高的那个（不是列表顺序）', () {
      final body = jsonEncode([
        {
          'tag_name': 'snapshot',
          'assets': [
            {
              'name': 'bridge-snapshot.jar',
              'browser_download_url': 'https://github.com/x/snapshot.jar',
            },
          ],
        },
        {
          'tag_name': '0.1.2',
          'assets': [
            {
              'name': 'bridge-0.1.2.jar',
              'browser_download_url': 'https://github.com/x/0.1.2.jar',
            },
          ],
        },
        {
          'tag_name': '0.1.10',
          'assets': [
            {
              'name': 'bridge-0.1.10.jar',
              'browser_download_url': 'https://github.com/x/0.1.10.jar',
            },
          ],
        },
      ]);

      final latest = BridgeInstaller.parseLatestRelease(body);

      expect(latest?.tag, '0.1.10', reason: '0.1.10 > 0.1.2，按版本比不按字符串比');
      expect(latest?.url, 'https://github.com/x/0.1.10.jar');
    });

    test('只有 snapshot 时用它（桥仓库现在就是这样）', () {
      final body = jsonEncode([
        {
          'tag_name': 'snapshot',
          'assets': [
            {
              'name': 'bridge-snapshot.jar',
              'browser_download_url':
                  'https://github.com/x/releases/download/snapshot/bridge-snapshot.jar',
            },
          ],
        },
      ]);

      final latest = BridgeInstaller.parseLatestRelease(body);

      expect(latest?.tag, 'snapshot');
      expect(
        latest?.url,
        'https://github.com/x/releases/download/snapshot/bridge-snapshot.jar',
      );
    });

    test('有版本号发行版时压过 snapshot', () {
      final body = jsonEncode([
        {
          'tag_name': 'snapshot',
          'assets': [
            {
              'name': 'bridge-snapshot.jar',
              'browser_download_url': 'https://github.com/x/snapshot.jar',
            },
          ],
        },
        {
          'tag_name': '0.1.3',
          'assets': [
            {
              'name': 'bridge-0.1.3.jar',
              'browser_download_url': 'https://github.com/x/0.1.3.jar',
            },
          ],
        },
      ]);

      expect(BridgeInstaller.parseLatestRelease(body)?.tag, '0.1.3');
    });

    test('脏内容 / 结构不对返回 null，不炸', () {
      expect(BridgeInstaller.parseLatestRelease('not json'), isNull);
      expect(
        BridgeInstaller.parseLatestRelease({'message': 'Not Found'}),
        isNull,
      );
      expect(BridgeInstaller.parseLatestRelease(null), isNull);
      expect(
        BridgeInstaller.parseLatestRelease([
          {'tag_name': '0.1.0'},
          'not-a-release',
        ]),
        isNull,
      );
    });
  });

  group('运行环境现状与清理（设置页那块）', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('bridge_runtime'));
    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    /// 造一份「装好了」的载荷：新布局 `java/<大版本>/`（bin/java + lib/modules）、
    /// 桥 jar、适配层，外加一份按版本分的 arc 原生库（清理时不该动它）
    void makeRuntime({String jreVersion = '17'}) {
      File(p.join(root.path, 'java', jreVersion, 'bin', 'java'))
        ..createSync(recursive: true)
        ..writeAsStringSync('stub');
      File(p.join(root.path, 'java', jreVersion, 'lib', 'modules'))
        ..createSync(recursive: true)
        ..writeAsStringSync('x' * 100);
      File(p.join(root.path, 'bridge-snapshot.jar'))
        ..createSync(recursive: true)
        ..writeAsStringSync('y' * 200);
      File(
        p.join(root.path, 'loader-wrapper-0.1.0.jar'),
      ).writeAsStringSync('z' * 50);
      File(p.join(root.path, 'arc', '8eb00ffff0', 'arm64-v8a', 'libarc.so'))
        ..createSync(recursive: true)
        ..writeAsStringSync('so' * 10);
    }

    test('现状：三项版本都在、占用按文件累加、就绪判定与 isRuntimeReady 同口径', () async {
      makeRuntime();

      final status = await BridgeInstaller.readRuntimeStatus(
        bridgeDirPath: root.path,
      );

      expect(status.isReady, isTrue);
      expect(status.jreVersion, '17');
      expect(status.bridgeTag, 'snapshot');
      expect(status.wrapperVersion, '0.1.0');
      // java/17 目录 = 100（modules）+ 4（bin/java 的桩）
      expect(status.jreBytes, 104);
      expect(status.bridgeBytes, 200);
      expect(status.wrapperBytes, 50);
      expect(status.totalBytes, 354);
    });

    test('现状：缺件时如实报（没装过的项给 null、占用为 0）', () async {
      final status = await BridgeInstaller.readRuntimeStatus(
        bridgeDirPath: root.path,
      );

      expect(status.isReady, isFalse);
      expect(status.jreVersion, isNull);
      expect(status.bridgeTag, isNull);
      expect(status.wrapperVersion, isNull);
      expect(status.totalBytes, 0);
    });

    test('清理：只清运行环境，arc 原生库按版本留着', () async {
      makeRuntime();

      await BridgeInstaller.clearRuntime(bridgeDirPath: root.path);

      // 先断言 java/ 已被清掉；后续调用 isRuntimeReady 会经 _migrateLegacyLayout 重建空的 java/ 容器
      expect(Directory(p.join(root.path, 'java')).existsSync(), isFalse);
      expect(Directory(p.join(root.path, 'jre')).existsSync(), isFalse);
      expect(BridgeInstaller.isRuntimeReady(bridgeDirPath: root.path), isFalse);
      expect(Directory(p.join(root.path, 'java', '17')).existsSync(), isFalse);
      expect(
        File(p.join(root.path, 'bridge-snapshot.jar')).existsSync(),
        isFalse,
      );
      expect(
        File(p.join(root.path, 'loader-wrapper-0.1.0.jar')).existsSync(),
        isFalse,
      );
      expect(
        File(
          p.join(root.path, 'arc', '8eb00ffff0', 'arm64-v8a', 'libarc.so'),
        ).existsSync(),
        isTrue,
        reason: 'arc 跟游戏版本走，清了要按版本重下',
      );
    });
  });
}
