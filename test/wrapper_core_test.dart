import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/domain/crash/crash_diagnoser.dart';
import 'package:copper_launcher/domain/crash/crash_evidence.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Mindustry _apkVersion({
  required String id,
  required String tag,
  required String jarPath,
  required String foldRoot,
  String release = 'v154',
  LauncherType launcher = LauncherType.mindustry,
}) => Mindustry(
  id: id,
  launcher: launcher,
  tag: tag,
  jarPath: jarPath,
  isBe: false,
  path: foldRoot,
  release: release,
  addTime: DateTime(2026, 12, 19),
  isolation: true,
);

File _writeZip(Directory dir, String name, Map<String, List<int>> entries) {
  final archive = Archive();
  entries.forEach((entryName, data) {
    archive.addFile(ArchiveFile(entryName, data.length, data));
  });
  final bytes = ZipEncoder().encode(archive);
  final file = File(p.join(dir.path, name));
  file.writeAsBytesSync(bytes);
  return file;
}

void main() {
  late Directory tempRoot;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('copper_wrapper_core_test');
    AppPaths.overrideForTesting(tempRoot.path);
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  group('WrapperPayload & WrapperLibrary', () {
    test('tag 解析区分 android-wrapper 与 loader-wrapper / bridge，并兼容裸 wrapper.jar', () {
      expect(WrapperPayload.wrapperTagOf('/x/wrapper-0.1.0.jar'), '0.1.0');
      expect(
        WrapperPayload.wrapperTagOf('/x/wrapper-snapshot.jar'),
        WrapperPayload.wrapperSnapshot,
      );
      expect(
        WrapperPayload.wrapperTagOf('/x/wrapper.jar'),
        WrapperPayload.wrapperLocalTag,
      );
      expect(WrapperPayload.wrapperTagOf('/x/loader-wrapper-0.1.0.jar'), isNull);
      expect(WrapperPayload.wrapperTagOf('/x/bridge-snapshot.jar'), isNull);
      expect(
        WrapperPayload.wrapperJarUrl(tag: '0.2.0'),
        'https://github.com/MDTCopper/android-wrapper/releases/download/0.2.0/wrapper-0.2.0.jar',
      );
    });

    test('本地选版优先正式版本 > snapshot > local，支持 runtime.json 钉版与手工导入', () async {
      final bridgeDir = Directory(AppPaths.bridge)..createSync(recursive: true);
      File(p.join(bridgeDir.path, 'wrapper.jar')).writeAsBytesSync([1, 2, 3]);
      File(p.join(bridgeDir.path, 'wrapper-snapshot.jar'))
          .writeAsBytesSync([1, 2, 3]);
      File(p.join(bridgeDir.path, 'wrapper-0.1.0.jar'))
          .writeAsBytesSync([1, 2, 3]);
      File(p.join(bridgeDir.path, 'loader-wrapper-0.1.0.jar'))
          .writeAsBytesSync([1, 2, 3]);

      expect(WrapperLibrary.localWrapperTags(), ['0.1.0', 'snapshot', 'local']);
      expect(WrapperLibrary.selectedWrapperTag(), '0.1.0');
      expect(WrapperLibrary.isWrapperReady(), isTrue);

      await WrapperLibrary.selectWrapperTag('snapshot');
      expect(WrapperLibrary.selectedWrapperTag(), 'snapshot');
      expect(
        p.basename(WrapperLibrary.selectedWrapperJar()!.path),
        'wrapper-snapshot.jar',
      );

      final customSrc = File(p.join(tempRoot.path, 'wrapper-0.2.0.jar'))
        ..writeAsBytesSync([9, 8, 7]);
      final imported = await WrapperLibrary.importWrapperJar(customSrc);
      expect(p.dirname(imported.path), AppPaths.bridge);
      await WrapperLibrary.selectWrapperTag(null);
      expect(WrapperLibrary.selectedWrapperTag(), '0.2.0');
    });

    test('parseLatestRelease 优先最高正式版，缺失时回退 snapshot', () {
      final versioned = WrapperLibrary.parseLatestRelease([
        {
          'assets': [
            {
              'name': 'wrapper-snapshot.jar',
              'browser_download_url': 'https://example.com/wrapper-snapshot.jar',
            },
            {
              'name': 'wrapper-0.1.0.jar',
              'browser_download_url': 'https://example.com/wrapper-0.1.0.jar',
            },
            {
              'name': 'wrapper-0.2.1.jar',
              'browser_download_url': 'https://example.com/wrapper-0.2.1.jar',
            },
          ],
        },
      ]);
      expect(versioned?.tag, '0.2.1');

      final snapshotOnly = WrapperLibrary.parseLatestRelease([
        {
          'assets': [
            {
              'name': 'wrapper-snapshot.jar',
              'browser_download_url': 'https://example.com/wrapper-snapshot.jar',
            },
          ],
        },
      ]);
      expect(snapshotOnly?.tag, 'snapshot');
    });
  });

  group('WrapperLauncher 参数与按实例隔离缓存', () {
    test('同 APK 不同实例分配独立 -C 缓存目录，参数仅包含约定 4 项', () {
      final sharedApk = p.join(AppPaths.wrapperApks, 'mindustry-v154-deadbeef.apk');
      final a = _apkVersion(
        id: 'inst-a',
        tag: 'A',
        jarPath: sharedApk,
        foldRoot: AppPaths.versions,
      );
      final b = _apkVersion(
        id: 'inst-b',
        tag: 'B',
        jarPath: sharedApk,
        foldRoot: AppPaths.versions,
      );

      final cacheA = WrapperLauncher.cacheDirPathFor(a);
      final cacheB = WrapperLauncher.cacheDirPathFor(b);
      expect(cacheA, isNot(cacheB));
      expect(p.isWithin(AppPaths.bridgeRoot, cacheA), isTrue);
      expect(cacheA, endsWith(p.join('wrapper-cache', 'inst-a')));

      expect(
        WrapperLauncher.buildArguments(
          apkPath: sharedApk,
          cacheDirPath: cacheA,
          debug: true,
        ),
        ['-G', sharedApk, '-C', cacheA, '-d'],
      );
      expect(
        WrapperLauncher.launchArguments(
          apkPath: sharedApk,
          dataPath: a.dataPath,
          cacheDirPath: cacheA,
        ),
        ['-G', sharedApk, '-D', a.dataPath, '-C', cacheA],
      );
    });

    test('删除共享 APK 的单个实例时同步清理该实例 wrapper-cache 但保留共享 APK', () async {
      final apkDir = Directory(AppPaths.wrapperApks)..createSync(recursive: true);
      final sharedApk = File(p.join(apkDir.path, 'mindustry-v154-11223344.apk'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final a = _apkVersion(
        id: 'inst-a',
        tag: 'A',
        jarPath: sharedApk.path,
        foldRoot: AppPaths.versions,
      );
      final b = _apkVersion(
        id: 'inst-b',
        tag: 'B',
        jarPath: sharedApk.path,
        foldRoot: AppPaths.versions,
      );

      final cacheA = Directory(WrapperLauncher.cacheDirPathFor(a))
        ..createSync(recursive: true);
      final cacheB = Directory(WrapperLauncher.cacheDirPathFor(b))
        ..createSync(recursive: true);
      File(p.join(cacheA.path, 'overlay.dex')).writeAsBytesSync([0]);
      File(p.join(cacheB.path, 'overlay.dex')).writeAsBytesSync([0]);

      final opts = VersionOptions(
        selectedVersionId: null,
        versionFolds: [
          VersionFold(tag: '默认', path: AppPaths.versions, versions: [a, b]),
        ],
      );

      expect(await opts.deleteVersion(a), isTrue);
      expect(cacheA.existsSync(), isFalse);
      expect(cacheB.existsSync(), isTrue);
      expect(sharedApk.existsSync(), isTrue);

      expect(await opts.deleteVersion(b), isTrue);
      expect(cacheB.existsSync(), isFalse);
      expect(sharedApk.existsSync(), isFalse);
    });
  });

  group('Mindustry APK 模型、本体库与 FileReader', () {
    test('APK 实例禁用 Copper 加载器但允许资源导入，本体库保留 .apk 扩展名', () async {
      final srcApk = File(p.join(tempRoot.path, 'MindustryX.apk'))
        ..writeAsBytesSync([0x50, 0x4B, 0x03, 0x04, 1, 2, 3]);
      final imported = await MindustryBody.importIntoLibrary(
        srcApk,
        identity: 'MindustryX',
      );
      expect(imported, isNotNull);
      expect(imported!.endsWith('.apk'), isTrue);
      expect(MindustryBody.isLibraryBodyName(p.basename(imported)), isTrue);

      final version = _apkVersion(
        id: 'x-1',
        tag: 'MindustryX',
        jarPath: imported,
        foldRoot: AppPaths.versions,
        release: 'apk',
      );
      expect(version.isApk, isTrue);
      expect(version.usesAndroidWrapper, isTrue);
      expect(version.supportsLoader, isFalse);
      expect(version.supportsResourceImport, isTrue);
      expect(version.isBodyInLibrary, isTrue);
    });

    test('FileReader 识别官方 APK（assets/version.properties）与第三方 X 端 APK（无 version.properties）', () async {
      final officialApk = _writeZip(tempRoot, 'Mindustry-v154.apk', {
        'AndroidManifest.xml': [1, 2, 3],
        'classes.dex': [4, 5, 6],
        'assets/version.properties': utf8.encode(
          'number=8\nmodifier=release\nbuild=154\n',
        ),
      });
      final officialReader = await FileReader.fromPath(officialApk.path);
      expect(officialReader.type, ResourceType.mindustry);
      expect(officialReader.mindustry?.version, '8');
      expect(officialReader.mindustry?.build, '154');

      final thirdPartyApk = _writeZip(tempRoot, 'MindustryX-custom.apk', {
        'AndroidManifest.xml': [1, 2, 3],
        'classes.dex': [4, 5, 6],
      });
      final thirdPartyReader = await FileReader.fromPath(thirdPartyApk.path);
      expect(thirdPartyReader.type, ResourceType.mindustry);
      expect(thirdPartyReader.mindustry?.type, 'apk');
    });
  });

  group('wrapper_log.txt 诊断采集与规则', () {
    test('readEvidenceFiles 采集 wrapper_log.txt 并命中 WRAPPER_ABI_INCOMPATIBLE', () {
      final dataDir = Directory(p.join(tempRoot.path, 'data'))
        ..createSync(recursive: true);
      File(WrapperLauncher.wrapperLogPathIn(dataDir.path)).writeAsStringSync(
        'android-wrapper v0.1.0\n'
        'java.lang.UnsatisfiedLinkError: dlopen failed: library "libarc.so" not found\n',
      );

      final evidence = readEvidenceFiles(
        evidence: const CrashEvidence(launchSentinelLeft: true),
        dataDirPath: dataDir.path,
        defaultCrashesPath: p.join(dataDir.path, 'crashes'),
      );
      expect(evidence.wrapperLog, contains('UnsatisfiedLinkError'));

      final diagnosis = diagnose(evidence)!;
      expect(diagnosis.code, 'WRAPPER_ABI_INCOMPATIBLE');
      expect(diagnosis.severity, CrashSeverity.fatal);
      expect(diagnosis.action, CrashAction.openGameLog);
    });

    test('buildWrapper 缓存构建失败命中 WRAPPER_RUNTIME_FAILED', () {
      final diagnosis = diagnose(
        const CrashEvidence(
          exitCode: 1,
          logTail:
              'android-wrapper 启动失败：PlatformException(call_failed, '
              'failed to build wrapper: Runtime cache does not exist; call Wrapper.build first)',
        ),
      )!;

      expect(diagnosis.code, 'WRAPPER_RUNTIME_FAILED');
      expect(diagnosis.fatal, isTrue);
    });

    test('Wrapper.launch 与 WrapperActivity 注入失败命中 WRAPPER_RUNTIME_FAILED', () {
      for (final log in [
        'android-wrapper snapshot+253f863 launch\n'
            'Wrapper launch failed\n'
            'java.lang.IllegalStateException: foo.Main does not extend copper.wrapper.WrapperActivity',
        'java.lang.RuntimeException: Failed to inject assets from /data/game.apk',
      ]) {
        final diagnosis = diagnose(
          CrashEvidence(launchSentinelLeft: true, wrapperLog: log),
        )!;
        expect(diagnosis.code, 'WRAPPER_RUNTIME_FAILED');
        expect(diagnosis.fatal, isTrue);
      }
    });
  });

  group('已安装 Android APK 直接导入', () {
    test('AndroidInstalledMindustry 区分单体 APK 与 Split APK 并生成默认 tag', () {
      const official = AndroidInstalledMindustry(
        packageName: 'io.anuke.mindustry',
        dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
        appName: 'Mindustry',
        versionName: 'v154',
        apkPath: '/data/app/io.anuke.mindustry/base.apk',
        isSplitApk: false,
      );
      expect(official.canImportApk, isTrue);
      expect(official.defaultImportTag, 'v154');

      const split = AndroidInstalledMindustry(
        packageName: 'io.anuke.mindustry',
        dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
        appName: 'Mindustry',
        versionName: 'v154',
        apkPath: '/data/app/io.anuke.mindustry/base.apk',
        isSplitApk: true,
      );
      expect(split.canImportApk, isFalse);

      const xClient = AndroidInstalledMindustry(
        packageName: 'mindustryX.app',
        dataDir: '/storage/emulated/0/Android/data/mindustryX.app/files',
        appName: 'MindustryX',
        versionName: '2026.12',
        apkPath: '/data/app/mindustryX.app/base.apk',
      );
      expect(xClient.canImportApk, isTrue);
      expect(xClient.defaultImportTag, 'MindustryX 2026.12');
    });

    test('importInstalledApkAsVersion 直接抽取第三方 X 端 APK 创建隔离 wrapper 实例', () async {
      final fold = VersionFold(
        tag: '默认分类',
        path: AppPaths.versions,
        versions: [],
      );
      await initAppConfig();
      config.versionOptions.versionFolds
        ..clear()
        ..add(fold);

      final xApk = _writeZip(tempRoot, 'x_installed.apk', {
        'AndroidManifest.xml': [1, 2, 3],
        'classes.dex': [4, 5, 6],
      });
      const app = AndroidInstalledMindustry(
        packageName: 'mindustryX.app',
        dataDir: '/storage/emulated/0/Android/data/mindustryX.app/files',
        appName: 'MindustryX',
        versionName: '154.1',
        apkPath: '/data/app/mindustryX.app/base.apk',
      );

      final created = await AndroidLocalGameImport.importInstalledApkAsVersion(
        app: app,
        targetFold: fold,
        extractor: (pkg, destPath) async {
          await xApk.copy(destPath);
          return destPath;
        },
      );

      expect(created, isNotNull);
      expect(created!.isApk, isTrue);
      expect(created.usesAndroidWrapper, isTrue);
      expect(created.isolation, isTrue);
      expect(created.supportsLoader, isFalse);
      expect(created.release, 'v154.1');
      expect(File(created.resolvedJarPath).existsSync(), isTrue);
      expect(fold.versions, contains(created));
    });
  });
}
