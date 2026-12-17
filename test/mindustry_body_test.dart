import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory pathsRoot;

  setUp(() {
    pathsRoot = Directory.systemTemp.createTempSync('mindustry_body_paths');
    AppPaths.overrideForTesting(pathsRoot.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (pathsRoot.existsSync()) pathsRoot.deleteSync(recursive: true);
  });

  group('本体库文件名', () {
    test('身份里的非法字符被替换，hash 取前 8 位', () {
      final name = MindustryBody.fileName(
        'v160.4:Build?160',
        'abcdef1234567890',
      );

      expect(name, 'mindustry-v160.4_Build_160-abcdef12.jar');
    });

    test('同一份内容得到同一个名字（重复导入幂等）', () {
      final first = MindustryBody.fileName(
        'v160.4',
        MindustryBody.hashText('same'),
      );
      final second = MindustryBody.fileName(
        'v160.4',
        MindustryBody.hashText('same'),
      );

      expect(first, second);
    });

    test('sha256 与已知值一致（下载后核对来源给的校验和用）', () async {
      final file = File(p.join(Directory.systemTemp.path, 'sha256-probe.bin'));
      await file.writeAsString('copper');
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });

      expect(
        await MindustryBody.hashFileSha256(file),
        'd16f06fe255d801e0639b8d749b815ea9e788af7b9ceba2b773c1dbc8f080442',
      );
    });

    test('库内本体命名：只认启动器自己的形态（下载的临时 / 分块文件不算）', () {
      expect(
        MindustryBody.isLibraryBodyName('mindustry-v160.4-abcdef12.jar'),
        isTrue,
      );
      expect(
        MindustryBody.isLibraryBodyName('mindustry-x-ABCDEF12.JAR'),
        isTrue,
        reason: '大小写不敏感',
      );

      // 分块下载把缓存写在目标旁边（`<目标>.temp.<i>`），它们不是本体：
      // 当成孤儿会弹「无引用游戏本体」并删掉，等于白丢续传缓存
      expect(
        MindustryBody.isLibraryBodyName('mindustry-v160.4-abcdef12.jar.temp.0'),
        isFalse,
      );
      expect(
        MindustryBody.isLibraryBodyName('mindustry-v160.4-abcdef12.jar.temp.'),
        isFalse,
      );
      expect(
        MindustryBody.isLibraryBodyName('mindustry-v160.4-abcdef12.jar.part'),
        isFalse,
      );
      expect(MindustryBody.isLibraryBodyName('mindustry-v160.4.jar'), isFalse);
      expect(MindustryBody.isLibraryBodyName('desktop-0.1.2.jar'), isFalse);
    });

    test('来源不同则文件名不同（防撞）', () {
      final fromGithub = MindustryBody.fileName(
        'v160.4',
        MindustryBody.hashText('https://github.com/Anuken/Mindustry/x.jar'),
      );
      final fromMirror = MindustryBody.fileName(
        'v160.4',
        MindustryBody.hashText('https://mirror.example.com/x.jar'),
      );

      expect(fromGithub, isNot(fromMirror));
    });
  });

  group('本体归属判定', () {
    Mindustry version(String jarPath) => Mindustry(
      id: 'id',
      tag: 'v1',
      release: 'v1',
      path: 'C:/games',
      jarPath: jarPath,
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: false,
      addTime: DateTime.now(),
    );

    test('本体库内：算库内，不算版本自己目录', () {
      final inLibrary = File(
        p.join(AppPaths.mindustrys, 'mindustry-v1-abcdef12.jar'),
      );
      final versionInLibrary = version(inLibrary.path);

      expect(versionInLibrary.isBodyInLibrary, isTrue);
      expect(versionInLibrary.isBodyInOwnFolder, isFalse);
    });

    test('版本自己目录内（老布局）：算自己目录，不算库内', () {
      final inOwnFolder = File(p.join('C:/games', 'v1', 'mindustry.jar'));
      final versionInOwnFolder = version(inOwnFolder.path);

      expect(versionInOwnFolder.isBodyInOwnFolder, isTrue);
      expect(versionInOwnFolder.isBodyInLibrary, isFalse);
    });

    test('别的版本目录里（变体共享源版本本体）：两边都不算', () {
      final inSiblingFolder = File(p.join('C:/games', 'v2', 'mindustry.jar'));
      final versionSharingSibling = version(inSiblingFolder.path);

      expect(versionSharingSibling.isBodyInOwnFolder, isFalse);
      expect(versionSharingSibling.isBodyInLibrary, isFalse);
    });

    test('库外用户目录（扫描添加）：两边都不算', () {
      final inUserFolder = File(p.join('C:/somewhere-else', 'Mindustry.jar'));
      final versionFromScan = version(inUserFolder.path);

      expect(versionFromScan.isBodyInLibrary, isFalse);
      expect(versionFromScan.isBodyInOwnFolder, isFalse);
    });
  });
}
