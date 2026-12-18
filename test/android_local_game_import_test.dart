import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('parseMindustryVersionTag 解析常见 Android APK 与日志版本格式', () {
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('8-official-154.3'),
      'v154.3',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('7-official-146'),
      'v146',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('release build 146.1'),
      'v146.1',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('v146'),
      'v146',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('146.1'),
      'v146.1',
    );
    expect(AndroidLocalGameImport.parseMindustryVersionTag('unknown'), isNull);
    expect(AndroidLocalGameImport.parseMindustryVersionTag(''), isNull);
  });

  test('resolveVersionTag 优先使用 APK versionName，缺失时回落崩溃日志 Version 行', () async {
    final temp = await Directory.systemTemp.createTemp('android_local_import_');
    addTearDown(() => temp.delete(recursive: true));

    final crashes = Directory(p.join(temp.path, 'crashes'));
    await crashes.create(recursive: true);
    await File(
      p.join(crashes.path, 'crash_1.txt'),
    ).writeAsString('Mindustry has crashed.\nVersion: release build 146.1\n');

    expect(
      AndroidLocalGameImport.resolveVersionTag(
        installed: const AndroidInstalledMindustry(
          packageName: 'io.anuke.mindustry',
          dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
          versionName: '8-official-154.3',
        ),
        sourceDataPath: temp.path,
      ),
      'v154.3',
    );

    expect(
      AndroidLocalGameImport.resolveVersionTag(
        installed: null,
        sourceDataPath: temp.path,
      ),
      'v146.1',
    );
  });

  test('hasScopedAndroidDataRestriction 按 API 30 (Android 11) 分界', () {
    const api29 = AndroidInstalledMindustry(
      packageName: 'io.anuke.mindustry',
      dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
      sdkInt: 29,
    );
    const api30 = AndroidInstalledMindustry(
      packageName: 'io.anuke.mindustry',
      dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
      sdkInt: 30,
    );
    const api34 = AndroidInstalledMindustry(
      packageName: 'io.anuke.mindustry',
      dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
      sdkInt: 34,
    );
    expect(api29.hasScopedAndroidDataRestriction, isFalse);
    expect(api30.hasScopedAndroidDataRestriction, isTrue);
    expect(api34.hasScopedAndroidDataRestriction, isTrue);
  });

  test('resolveMindustryDataRoot 支持根目录、files 子目录和单层包裹目录', () async {
    final temp = await Directory.systemTemp.createTemp('android_root_resolve_');
    addTearDown(() => temp.delete(recursive: true));

    // 1. 直接在根目录
    final direct = Directory(p.join(temp.path, 'direct'));
    await Directory(p.join(direct.path, 'saves')).create(recursive: true);
    expect(
      AndroidLocalGameImport.resolveMindustryDataRoot(direct.path),
      direct.path,
    );

    // 2. 在 files/ 子目录（例如 SAF 授权到了 Android/data/<pkg>）
    final pkgDir = Directory(p.join(temp.path, 'pkg'));
    final pkgFiles = Directory(p.join(pkgDir.path, 'files'));
    await Directory(p.join(pkgFiles.path, 'maps')).create(recursive: true);
    expect(
      AndroidLocalGameImport.resolveMindustryDataRoot(pkgDir.path),
      pkgFiles.path,
    );

    // 3. 压缩包外多包一层目录
    final wrapped = Directory(p.join(temp.path, 'wrapped'));
    final inner = Directory(p.join(wrapped.path, 'mindustry-backup'));
    await Directory(p.join(inner.path, 'schematics')).create(recursive: true);
    expect(
      AndroidLocalGameImport.resolveMindustryDataRoot(wrapped.path),
      inner.path,
    );
  });

  test('extractExportedZipToStaging 解压并可由 cleanupStagingDir 清理', () async {
    final temp = await Directory.systemTemp.createTemp('android_zip_import_');
    addTearDown(() => temp.delete(recursive: true));

    final archive = Archive()
      ..addFile(ArchiveFile.string('saves/sector-1.msav', 'dummy-save'))
      ..addFile(ArchiveFile.string('crashes/crash_1.txt', 'Version: v154.3'));
    final zipBytes = ZipEncoder().encode(archive);
    final zipFile = File(p.join(temp.path, 'export.zip'));
    await zipFile.writeAsBytes(zipBytes);

    final staging = await AndroidLocalGameImport.extractExportedZipToStaging(
      zipFile.path,
    );
    expect(Directory(staging).existsSync(), isTrue);

    final dataRoot = AndroidLocalGameImport.resolveMindustryDataRoot(staging);
    expect(File(p.join(dataRoot, 'saves', 'sector-1.msav')).existsSync(), isTrue);
    expect(
      AndroidLocalGameImport.resolveVersionTag(sourceDataPath: dataRoot),
      'v154.3',
    );

    await AndroidLocalGameImport.cleanupStagingDir(staging);
    expect(Directory(staging).existsSync(), isFalse);
  });
}
