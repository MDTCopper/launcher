import 'dart:io';

import 'package:copper_launcher/domain/bridge_library.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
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

  group('适配层版本的选择', () {
    test('列出来的版本按倒序', () {
      makeJar('loader-wrapper-0.1.0.jar');
      makeJar('loader-wrapper-0.2.0.jar');
      makeJar('loader-wrapper-broken.jar');

      expect(BridgeLibrary.localWrapperVersions(bridgeDirPath: root.path), [
        '0.2.0',
        '0.1.0',
      ]);
    });

    test('钉住的版本在库里就用它', () async {
      makeJar('loader-wrapper-0.1.0.jar');
      makeJar('loader-wrapper-0.2.0.jar');

      await BridgeLibrary.selectLoaderWrapperVersion(
        '0.1.0',
        bridgeDirPath: root.path,
      );
      final selected = BridgeLibrary.selectedLoaderWrapper(
        bridgeDirPath: root.path,
      );

      expect(p.basename(selected!.path), 'loader-wrapper-0.1.0.jar');
    });

    test('自动：挑与当前 loader 兼容的最新一份（不是版本最高的）', () {
      final newest = File(p.join(root.path, 'loader-wrapper-0.2.0.jar'));
      final older = File(p.join(root.path, 'loader-wrapper-0.1.0.jar'));

      final selected = BridgeLibrary.pickWrapperForLoader(
        wrappers: [newest, older],
        wrapperLoaderVersions: {newest.path: '0.3.0', older.path: '0.2.0'},
        desktopLoaderVersion: '0.2.0',
      );

      expect(selected?.path, older.path);
    });

    test('一份都兼容不了返回 null，由调用方退回最新并记警告', () {
      final newest = File(p.join(root.path, 'loader-wrapper-0.2.0.jar'));
      final older = File(p.join(root.path, 'loader-wrapper-0.1.0.jar'));

      final selected = BridgeLibrary.pickWrapperForLoader(
        wrappers: [newest, older],
        wrapperLoaderVersions: {newest.path: '0.3.0', older.path: '0.2.0'},
        desktopLoaderVersion: '0.4.0',
      );

      expect(selected, isNull);
    });

    test('没有桌面 loader 时挑库里最新的，不比兼容', () async {
      makeJar('loader-wrapper-0.1.0.jar');
      makeJar('loader-wrapper-0.2.0.jar');

      final selected = BridgeLibrary.selectedLoaderWrapper(
        bridgeDirPath: root.path,
      );

      expect(p.basename(selected!.path), 'loader-wrapper-0.2.0.jar');
    });

    test('钉成 null 等于自动', () async {
      makeJar('loader-wrapper-0.1.0.jar');
      makeJar('loader-wrapper-0.2.0.jar');

      await BridgeLibrary.selectLoaderWrapperVersion(
        '0.1.0',
        bridgeDirPath: root.path,
      );
      await BridgeLibrary.selectLoaderWrapperVersion(
        null,
        bridgeDirPath: root.path,
      );

      final options = BridgeRuntimeOptions.load(bridgeDirPath: root.path);
      expect(options.wrapperVersion, isNull);

      final selected = BridgeLibrary.selectedLoaderWrapper(
        bridgeDirPath: root.path,
      );
      expect(p.basename(selected!.path), 'loader-wrapper-0.2.0.jar');
    });

    test('库里一份适配层都没有就返回 null', () async {
      expect(
        BridgeLibrary.localWrapperVersions(bridgeDirPath: root.path),
        isEmpty,
      );
      expect(
        BridgeLibrary.selectedLoaderWrapper(bridgeDirPath: root.path),
        isNull,
      );
    });
  });
}
