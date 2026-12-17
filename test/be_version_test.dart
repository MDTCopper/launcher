import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/be_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// BE 自更新后的记录同步：读本体版本、比构建号、认 `be_builds` 里的下载物
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('be_version');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// 造一个能被 `FileReader` 认成游戏本体的 BE jar
  File makeJar(
    String name, {
    String build = '28063',
    String number = '8',
    String type = 'bleeding-edge',
  }) {
    final archive = Archive()
      ..add(
        ArchiveFile.string(
          'version.properties',
          'number=$number\n'
              'build=$build\n'
              'modifier=release\n'
              'type=$type\n'
              'commitHash=abc123\n',
        ),
      )
      ..add(
        ArchiveFile.string(
          'META-INF/MANIFEST.MF',
          'Manifest-Version: 1.0\n'
              'Main-Class: mindustry.desktop.DesktopLauncher\n',
        ),
      );

    return File(p.join(root.path, name))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
  }

  Mindustry record(String jarPath, {String release = '27898'}) => Mindustry(
    id: 'be',
    tag: 'Build $release',
    release: release,
    path: root.path,
    jarPath: jarPath,
    launcher: LauncherType.mindustry,
    isBe: true,
    isolation: true,
    addTime: DateTime(2026, 10, 1),
  );

  test('probe：本体 build 变了就给出变化，写回后不再算变化', () async {
    final version = record(makeJar('be-28063.jar').path);

    final change = await BeVersion.probe(version);
    expect(change, isNotNull);
    expect(change!.oldRelease, '27898');
    expect(change.newRelease, '28063');
    expect(change.newVersionNumber, 8);

    BeVersion.apply(version, change);
    expect(version.release, '28063');
    expect(version.versionNumber, 8);
    expect(await BeVersion.probe(version), isNull);
  });

  test('probe：本体不在或不是游戏 jar 时不动记录', () async {
    expect(
      await BeVersion.probe(record(p.join(root.path, 'nope.jar'))),
      isNull,
    );

    final notGame = File(p.join(root.path, 'mod.jar'))
      ..writeAsBytesSync(
        ZipEncoder().encodeBytes(
          Archive()..add(ArchiveFile.string('mod.json', '{}')),
        ),
      );
    expect(await BeVersion.probe(record(notGame.path)), isNull);
  });

  test('latestDownloadedBuild：取 be_builds 里最大的 client-be-<build>.jar', () {
    expect(BeVersion.latestDownloadedBuild(root.path), isNull);

    final dir = Directory(p.join(root.path, 'be_builds'))..createSync();
    File(p.join(dir.path, 'client-be-27898.jar')).writeAsBytesSync([0]);
    File(p.join(dir.path, 'client-be-28063.jar')).writeAsBytesSync([0]);
    File(p.join(dir.path, 'mindustry-27898-abc.jar')).writeAsBytesSync([0]);

    expect(BeVersion.latestDownloadedBuild(root.path), '28063');
  });

  test('pendingBuild：be_builds 里有本局下载的新包才算自更新迹象', () {
    final version = record(p.join(root.path, 'nope.jar'));
    final dir = Directory(p.join(version.dataPath, 'be_builds'))
      ..createSync(recursive: true);
    final jar = File(p.join(dir.path, 'client-be-28063.jar'))
      ..writeAsBytesSync([0]);

    expect(BeVersion.pendingBuild(version), '28063');

    // 下载早于这一局启动：不是这次更新下载的
    jar.setLastModifiedSync(DateTime(2026, 1, 1));
    expect(
      BeVersion.pendingBuild(version, since: DateTime(2026, 6, 1)),
      isNull,
    );

    // 记录已经是这个 build：不算新
    final upToDate = record(p.join(root.path, 'nope.jar'), release: '28063');
    expect(BeVersion.pendingBuild(upToDate), isNull);
  });

  test('isNewerBuild：只有更大的构建号才算新', () {
    expect(BeVersion.isNewerBuild('28063', '27898'), isTrue);
    expect(BeVersion.isNewerBuild('27898', '28063'), isFalse);
    expect(BeVersion.isNewerBuild('27898', '27898'), isFalse);
    expect(BeVersion.isNewerBuild('v27898', '27899'), isFalse);
    expect(BeVersion.isNewerBuild('abc', '27898'), isFalse);
  });
}
