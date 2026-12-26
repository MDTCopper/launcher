import 'dart:io';

import 'package:copper_launcher/domain/bridge_library.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 桥与适配层「库里有多份，用哪一份」的选择
void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('bridge_library'));
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  void makeJar(String fileName) {
    File(p.join(root.path, fileName))
      ..createSync(recursive: true)
      ..writeAsStringSync('stub');
  }

  group('桥的选择', () {
    test('列出来的版本按倒序，snapshot 排在版本号后面', () {
      makeJar('bridge-0.1.2.jar');
      makeJar('bridge-0.1.10.jar');
      makeJar('bridge-snapshot.jar');
      makeJar('not-a-bridge.jar');

      expect(BridgeLibrary.localBridgeTags(bridgeDirPath: root.path), [
        '0.1.10',
        '0.1.2',
        'snapshot',
      ]);
    });

    test('没钉版本时挑最新已装', () {
      makeJar('bridge-0.1.2.jar');
      makeJar('bridge-0.1.10.jar');

      expect(
        BridgeLibrary.selectedBridgeTag(bridgeDirPath: root.path),
        '0.1.10',
      );
      expect(
        p.basename(
          BridgeLibrary.selectedBridgeJar(bridgeDirPath: root.path)!.path,
        ),
        'bridge-0.1.10.jar',
      );
    });

    test('钉住的版本在库里就用它（不是最新那份）', () async {
      makeJar('bridge-0.1.2.jar');
      makeJar('bridge-0.1.10.jar');

      await BridgeLibrary.selectBridgeTag('0.1.2', bridgeDirPath: root.path);

      expect(
        BridgeLibrary.selectedBridgeTag(bridgeDirPath: root.path),
        '0.1.2',
      );
      expect(
        p.basename(
          BridgeLibrary.selectedBridgeJar(bridgeDirPath: root.path)!.path,
        ),
        'bridge-0.1.2.jar',
      );
    });

    test('钉住的版本不在库里就回落到最新', () async {
      makeJar('bridge-0.1.2.jar');
      makeJar('bridge-0.1.10.jar');

      await BridgeLibrary.selectBridgeTag('0.1.9', bridgeDirPath: root.path);

      expect(
        BridgeLibrary.selectedBridgeTag(bridgeDirPath: root.path),
        '0.1.10',
      );
    });

    test('钉成 null 等于跟随最新', () async {
      makeJar('bridge-0.1.2.jar');
      makeJar('bridge-0.1.10.jar');

      await BridgeLibrary.selectBridgeTag('0.1.2', bridgeDirPath: root.path);
      await BridgeLibrary.selectBridgeTag(null, bridgeDirPath: root.path);

      final options = BridgeRuntimeOptions.load(bridgeDirPath: root.path);
      expect(options.bridgeTag, isNull);
      expect(
        BridgeLibrary.selectedBridgeTag(bridgeDirPath: root.path),
        '0.1.10',
      );
    });

    test('库里一份都没有就返回 null', () {
      expect(BridgeLibrary.localBridgeTags(bridgeDirPath: root.path), isEmpty);
      expect(BridgeLibrary.selectedBridgeTag(bridgeDirPath: root.path), isNull);
      expect(BridgeLibrary.selectedBridgeJar(bridgeDirPath: root.path), isNull);
    });
  });

  group('实例覆盖与一键装齐策略', () {
    void makeJre(String dirName, {String javaVersion = '25.0.1'}) {
      File(p.join(root.path, 'java', dirName, 'bin', 'java'))
        ..createSync(recursive: true)
        ..writeAsStringSync('stub');
      File(p.join(root.path, 'java', dirName, 'lib', 'modules'))
        ..createSync(recursive: true)
        ..writeAsStringSync('stub');
      File(p.join(root.path, 'java', dirName, 'release'))
        ..createSync(recursive: true)
        ..writeAsStringSync('JAVA_VERSION="$javaVersion"\nIMPLEMENTOR="JetBrains"\n');
    }

    test('selectedBridgeJar 优先使用实例覆盖版本，不存在时回落全局', () async {
      makeJar('bridge-0.1.0.jar');
      makeJar('bridge-0.2.0.jar');
      await BridgeLibrary.selectBridgeTag('0.2.0', bridgeDirPath: root.path);

      final overridden = BridgeLibrary.selectedBridgeJar(
        preferredTag: '0.1.0',
        bridgeDirPath: root.path,
      );
      expect(p.basename(overridden!.path), 'bridge-0.1.0.jar');

      final fallback = BridgeLibrary.selectedBridgeJar(
        preferredTag: '9.9.9',
        bridgeDirPath: root.path,
      );
      expect(p.basename(fallback!.path), 'bridge-0.2.0.jar');
    });

    test('重命名 Java 后一键装齐识别同大版本，不会误判缺失重下', () async {
      makeJre('jbr-25', javaVersion: '25.0.1');
      makeJar('bridge-snapshot.jar');
      makeJar('wrapper-snapshot.jar');

      expect(
        JreLibrary.hasEntryOrMajorVersion('25', bridgeDirPath: root.path),
        isTrue,
      );

      final plan = await BridgeLibrary.planOneClickUpdate(
        bridgeDirPath: root.path,
        fetchLatestJre: () async => '25',
        fetchLatestBridgeTag: () async => 'snapshot',
        fetchLatestAndroidWrapperTag: () async => 'snapshot',
      );
      expect(plan.jreUpToDate, isTrue);
      expect(plan.bridgeUpToDate, isTrue);
      expect(plan.androidWrapperUpToDate, isTrue);
      expect(plan.allUpToDate, isTrue);
    });

    test('远端存在更新版本时 planOneClickUpdate 标记需要更新', () async {
      makeJre('21', javaVersion: '21.0.4');
      makeJar('bridge-0.1.0.jar');
      makeJar('wrapper-0.1.0.jar');

      final plan = await BridgeLibrary.planOneClickUpdate(
        bridgeDirPath: root.path,
        fetchLatestJre: () async => '25',
        fetchLatestBridgeTag: () async => '0.2.0',
        fetchLatestAndroidWrapperTag: () async => '0.2.0',
      );
      expect(plan.jreUpToDate, isFalse);
      expect(plan.bridgeUpToDate, isFalse);
      expect(plan.androidWrapperUpToDate, isFalse);
      expect(plan.allUpToDate, isFalse);
    });
  });
}
