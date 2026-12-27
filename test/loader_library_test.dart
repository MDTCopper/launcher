import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/domain/update/loader_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('LoaderLibrary.versionOf', () {
    test('识别标准数字版、旧版 desktop 前缀、snapshot、预发布与 v 前缀', () {
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-0.2.0.jar')),
        '0.2.0',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/desktop-0.1.1.jar')),
        '0.1.1',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-snapshot.jar')),
        'snapshot',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/desktop-SNAPSHOT.jar')),
        'snapshot',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-v0.2.0.jar')),
        '0.2.0',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-0.2.0-snapshot.jar')),
        '0.2.0-snapshot',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-0.2.0-alpha1.jar')),
        '0.2.0-alpha1',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/standalone-0.2.0-beta.2.jar')),
        '0.2.0-beta.2',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/copper-loader-0.3.0.jar')),
        '0.3.0',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/my-custom-0.2.0-rc1.jar')),
        '0.2.0-rc1',
      );
      expect(
        LoaderLibrary.versionOf(File('/tmp/custom-snapshot.jar')),
        'snapshot',
      );
      expect(LoaderLibrary.versionOf(File('/tmp/random.jar')), isNull);
    });
  });

  group('LoaderLibrary.compareVersion & newestOf & releasesFromTags', () {
    test('snapshot 排在最前，正式版高于同号预发布版，预发布数字段按数值比较', () {
      expect(LoaderLibrary.compareVersion('snapshot', '9.9.9'), greaterThan(0));
      expect(LoaderLibrary.compareVersion('0.2.0', '0.2.0-snapshot'), greaterThan(0));
      expect(LoaderLibrary.compareVersion('0.2.0', '0.2.0-alpha1'), greaterThan(0));
      expect(
        LoaderLibrary.compareVersion('0.2.0-alpha10', '0.2.0-alpha2'),
        greaterThan(0),
      );
      expect(
        LoaderLibrary.compareVersion('0.2.0-beta1', '0.2.0-alpha9'),
        greaterThan(0),
      );
      expect(LoaderLibrary.compareVersion('v0.2.0', '0.2.0'), 0);
      expect(LoaderLibrary.compareVersion(null, '0.1.0'), lessThan(0));

      final newest = LoaderLibrary.newestOf([
        File('/tmp/standalone-0.1.0.jar'),
        File('/tmp/standalone-0.2.0-alpha1.jar'),
        File('/tmp/standalone-0.2.0.jar'),
        File('/tmp/loader-snapshot.jar'),
        File('/tmp/standalone-snapshot.jar'),
      ]);
      expect(p.basename(newest!.path), 'loader-snapshot.jar');

      final releases = LoaderLibrary.releasesFromTags([
        '0.1.0',
        'draft-tag',
        'v0.2.0-alpha1',
        '0.2.0',
        'snapshot',
      ]);
      expect(
        releases.map((e) => e.tag).toList(),
        ['snapshot', '0.2.0', 'v0.2.0-alpha1', '0.1.0'],
      );
    });


    test('desktopAssetUrlOf 使用 loader-<tag>.jar 且 parseDesktopAsset 优先匹配 loader-', () {
      expect(
        LoaderLibrary.desktopAssetUrlOf('snapshot'),
        endsWith('/releases/download/snapshot/loader-snapshot.jar'),
      );
      final parsed = LoaderLibrary.parseDesktopAsset({
        'tag_name': 'snapshot',
        'assets': [
          {
            'name': 'standalone-snapshot.jar',
            'browser_download_url': 'https://example.com/standalone-snapshot.jar',
          },
          {
            'name': 'loader-snapshot.jar',
            'browser_download_url': 'https://example.com/loader-snapshot.jar',
          },
        ],
      });
      expect(parsed?.url, 'https://example.com/loader-snapshot.jar');
    });

    test('LoaderUpdateService.isNewerThanLocal 与新版本号一致', () {
      expect(LoaderUpdateService.isNewerThanLocal('snapshot', 'snapshot'), isFalse);
      expect(LoaderUpdateService.isNewerThanLocal('snapshot', '0.2.0'), isTrue);
      expect(LoaderUpdateService.isNewerThanLocal('0.2.0', 'snapshot'), isFalse);
      expect(LoaderUpdateService.isNewerThanLocal('0.2.0', '0.2.0-snapshot'), isTrue);
      expect(LoaderUpdateService.isNewerThanLocal('0.2.0-alpha2', '0.2.0-alpha1'), isTrue);
    });
  });

  group('LoaderLibrary.importDesktopJar', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('copper_loader_test_');
      AppPaths.overrideForTesting(tempRoot.path);
    });

    tearDown(() async {
      AppPaths.overrideForTesting(null);
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    Future<File> writeFakeJar(String name, String? versionProps) async {
      final archive = Archive();
      if (versionProps != null) {
        final bytes = utf8.encode(versionProps);
        archive.addFile(ArchiveFile('version.properties', bytes.length, bytes));
      } else {
        final bytes = utf8.encode('Manifest-Version: 1.0\n');
        archive.addFile(
          ArchiveFile('META-INF/MANIFEST.MF', bytes.length, bytes),
        );
      }
      final zipBytes = ZipEncoder().encode(archive);
      final file = File(p.join(tempRoot.path, name));
      await file.writeAsBytes(zipBytes);
      return file;
    }

    test('识别 snapshot=true 与常规/预发布版本并正确命名入库', () async {
      final snapJar = await writeFakeJar(
        'download-snap.jar',
        'version=0.2.0\nsnapshot=true\ncommit=1c27bd6\n',
      );
      final snapImported = await LoaderLibrary.importDesktopJar(snapJar);
      expect(p.basename(snapImported), 'loader-0.2.0-snapshot.jar');
      expect(LoaderLibrary.versionOf(File(snapImported)), '0.2.0-snapshot');

      final stableJar = await writeFakeJar(
        'download-stable.jar',
        'version=v0.2.1\nsnapshot=false\n',
      );
      final stableImported = await LoaderLibrary.importDesktopJar(stableJar);
      expect(p.basename(stableImported), 'loader-0.2.1.jar');
      expect(LoaderLibrary.versionOf(File(stableImported)), '0.2.1');

      final rawSnapJar = await writeFakeJar(
        'raw-snap.jar',
        'version=snapshot\n',
      );
      final rawSnapImported = await LoaderLibrary.importDesktopJar(rawSnapJar);
      expect(p.basename(rawSnapImported), 'loader-snapshot.jar');
      expect(LoaderLibrary.versionOf(File(rawSnapImported)), 'snapshot');
    });

    test('缺少有效 version.properties 时抛出 PayloadImportException', () async {
      final invalidJar = await writeFakeJar('bad.jar', null);
      await expectLater(
        () => LoaderLibrary.importDesktopJar(invalidJar),
        throwsA(isA<PayloadImportException>()),
      );
    });
  });

  group('引用归零自动清理所有无引用 loader 版本', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('loader_gc_test_');
      AppPaths.overrideForTesting(tempRoot.path);
    });

    tearDown(() async {
      AppPaths.overrideForTesting(null);
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    File createLoaderJar(String name) {
      final f = File(p.join(AppPaths.copperLoader, name));
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(const [1, 2, 3, 4]);
      return f;
    }

    Mindustry makeInstance(String id, {String? loaderPath, bool viaLoader = true}) {
      return Mindustry(
        id: id,
        tag: id,
        release: '150',
        path: tempRoot.path,
        jarPath: p.join(tempRoot.path, '$id.jar'),
        launcher: viaLoader ? LauncherType.copper : LauncherType.mindustry,
        launcherPath: loaderPath == null ? null : AppPaths.toStoredPath(loaderPath),
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 12, 1),
      );
    }

    test('被释放的 loader 引用归零时，自动清理库内全部无引用版本并保留仍在被引用的版本', () async {
      final orphan = createLoaderJar('loader-0.1.0.jar');
      final released = createLoaderJar('loader-0.2.0.jar');
      final kept = createLoaderJar('loader-0.3.0.jar');

      final instKeep = makeInstance('v1', loaderPath: kept.path);

      final deleted = await LoaderLibrary.cleanupIfDroppedToZero(
        previousLauncherPath: released.path,
        versions: [instKeep],
      );

      expect(deleted.map((f) => p.basename(f.path)).toSet(), {
        'loader-0.1.0.jar',
        'loader-0.2.0.jar',
      });
      expect(orphan.existsSync(), isFalse);
      expect(released.existsSync(), isFalse);
      expect(kept.existsSync(), isTrue);
    });

    test('被释放的 loader 仍有其它实例引用时，不触发清理', () async {
      final orphan = createLoaderJar('loader-0.1.0.jar');
      final shared = createLoaderJar('loader-0.2.0.jar');

      final stillUsing = makeInstance('v1', loaderPath: shared.path);

      final deleted = await LoaderLibrary.cleanupIfDroppedToZero(
        previousLauncherPath: shared.path,
        versions: [stillUsing],
      );

      expect(deleted, isEmpty);
      expect(orphan.existsSync(), isTrue);
      expect(shared.existsSync(), isTrue);
    });

    test('最后一个隐式跟随最新版本的实例移除后，自动清理所有无引用版本', () async {
      final oldJar = createLoaderJar('loader-0.1.0.jar');
      final newestJar = createLoaderJar('loader-0.2.0.jar');

      final deleted = await LoaderLibrary.cleanupIfDroppedToZero(
        previousLauncherPath: null,
        wasImplicitFallback: true,
        versions: const [],
      );

      expect(deleted.map((f) => p.basename(f.path)).toSet(), {
        'loader-0.1.0.jar',
        'loader-0.2.0.jar',
      });
      expect(oldJar.existsSync(), isFalse);
      expect(newestJar.existsSync(), isFalse);
    });
  });
}
