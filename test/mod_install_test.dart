import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 同一个 mod 的去重：新文件覆盖旧文件，不比版本号；旧禁用态要沿用
void main() {
  late Directory root;
  late String dataPath;
  late String modsDir;
  late String copperModsDir;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mod_install');
    dataPath = p.join(root.path, 'data');
    modsDir = modsDirPathIn(dataPath, copper: false);
    copperModsDir = modsDirPathIn(dataPath, copper: true);
    Directory(modsDir).createSync(recursive: true);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<Mod> readMod(String path) async {
    final mod = (await FileReader.fromPath(path)).mod;
    expect(mod, isNotNull, reason: '测试用的 jar 必须能被认成 mod');
    return mod!;
  }

  Future<ModInstallOutcome> install(
    String sourcePath, {
    String? targetDirPath,
    Map<String, bool>? modStates,
    List<InstalledModFile>? known,
  }) async {
    return installModFile(
      sourcePath: sourcePath,
      mod: await readMod(sourcePath),
      targetDirPath: targetDirPath ?? modsDir,
      modsDirs: allModsDirPathsIn(dataPath),
      tempDirPath: p.join(dataPath, 'tmp'),
      modStates: modStates,
      known: known,
    );
  }

  test('新文件覆盖旧版本：即使新文件的 mod 版本更低', () async {
    final old = p.join(modsDir, 'NewHorizon-2.3.0.jar');
    writeModFile(old, 'New Horizon', '2.3.0');
    final incoming = p.join(root.path, 'NewHorizon-2.2.0.jar');
    writeModFile(incoming, 'New Horizon', '2.2.0');

    final outcome = await install(incoming);

    expect(File(old).existsSync(), isFalse, reason: '旧版本文件要删掉');
    final installed = p.join(modsDir, 'NewHorizon-2.2.0.jar');
    expect(File(installed).existsSync(), isTrue);
    expect(outcome.removed, [old]);
    expect(outcome.path, installed);
  });

  test('同名文件直接盖掉，不再加序号留两份', () async {
    final old = p.join(modsDir, 'same.jar');
    writeModFile(old, 'Same Mod', '1.0');
    final incoming = p.join(root.path, 'same.jar');
    writeModFile(incoming, 'Same Mod', '2.0');

    await install(incoming);

    expect(
      File(old).readAsBytesSync(),
      File(incoming).readAsBytesSync(),
      reason: '内容换成新文件',
    );
    final modJars = Directory(modsDir)
        .listSync()
        .whereType<File>()
        .where((file) => p.basename(file.path) != 'same.jar')
        .toList();
    expect(modJars, isEmpty, reason: '目录里只该剩这一份');
  });

  test('旧版本是禁用态：新文件也落成禁用名，旧文件删掉', () async {
    final old = p.join(modsDir, 'disabled-1.0.jar.disable');
    writeModFile(old, 'Disabled Mod', '1.0');
    final incoming = p.join(root.path, 'disabled-2.0.jar');
    writeModFile(incoming, 'Disabled Mod', '2.0');

    final outcome = await install(incoming);

    expect(outcome.disabled, isTrue);
    expect(File(old).existsSync(), isFalse);
    expect(File(p.join(modsDir, 'disabled-2.0.jar')).existsSync(), isFalse);
    expect(
      File(p.join(modsDir, 'disabled-2.0.jar.disable')).existsSync(),
      isTrue,
      reason: '沿用旧版本的禁用态',
    );
  });

  test('只动同一个 mod：其他模组与无关文件都不碰', () async {
    final old = p.join(modsDir, 'target-1.0.jar');
    writeModFile(old, 'Target Mod', '1.0');
    final other = p.join(modsDir, 'other.jar');
    writeModFile(other, 'Other Mod', '1.0');
    final unrelated = File(p.join(modsDir, 'readme.txt'))
      ..writeAsStringSync('别删我');
    final incoming = p.join(root.path, 'target-2.0.jar');
    writeModFile(incoming, 'Target Mod', '2.0');

    await install(incoming);

    expect(File(old).existsSync(), isFalse);
    expect(File(other).existsSync(), isTrue);
    expect(unrelated.existsSync(), isTrue);
  });

  test('跨原版 / Copper 目录去重：装进 copper/mods 也清掉 mods 里的旧版', () async {
    final old = p.join(modsDir, 'copper-mod-1.0.jar');
    writeModFile(old, 'Copper Mod', '1.0');
    final incoming = p.join(root.path, 'copper-mod-2.0.jar');
    writeModFile(incoming, 'Copper Mod', '2.0');

    await install(incoming, targetDirPath: copperModsDir);

    expect(File(old).existsSync(), isFalse);
    expect(
      File(p.join(copperModsDir, 'copper-mod-2.0.jar')).existsSync(),
      isTrue,
    );
  });

  test('扫描：跳过非 mod 的 jar / 坏文件，认得出禁用后缀', () async {
    writeModFile(p.join(modsDir, 'a.jar'), 'A Mod', '1.0');
    writeModFile(p.join(modsDir, 'b.jar.disable'), 'B Mod', '1.0');
    File(p.join(modsDir, 'broken.jar')).writeAsStringSync('不是 zip');
    writeModFile(p.join(modsDir, 'c.zip'), 'C Mod', '1.0');
    File(p.join(modsDir, 'notes.txt')).writeAsStringSync('x');

    final found = await scanInstalledMods(allModsDirPathsIn(dataPath));

    expect(found.map((file) => file.internalName).toSet(), {
      'a-mod',
      'b-mod',
      'c-mod',
    });
    expect(
      found.firstWhere((file) => file.internalName == 'b-mod').disabled,
      isTrue,
    );
  });

  test('下载落盘后的收尾：旧版本删掉，旧禁用态沿用', () async {
    final downloaded = p.join(modsDir, 'NH-2.0.jar');
    writeModFile(downloaded, 'NH', '2.0');
    final old = p.join(modsDir, 'NH-1.0.jar.disable');
    writeModFile(old, 'NH', '1.0');

    final outcome = await dedupeInstalledMod(
      installedPath: downloaded,
      mod: await readMod(downloaded),
      modsDirs: allModsDirPathsIn(dataPath),
    );

    expect(outcome.disabled, isTrue);
    expect(File(old).existsSync(), isFalse);
    expect(File(downloaded).existsSync(), isFalse, reason: '改成禁用名');
    expect(File('$downloaded.disable').existsSync(), isTrue);
    expect(outcome.path, '$downloaded.disable');
  });

  test('removeOtherModFiles 只留指定文件', () async {
    final keep = p.join(modsDir, 'keep.jar');
    writeModFile(keep, 'Keep Mod', '2.0');
    final old = p.join(modsDir, 'keep-old.jar');
    writeModFile(old, 'Keep Mod', '1.0');
    final other = p.join(modsDir, 'other.jar');
    writeModFile(other, 'Other Mod', '1.0');

    final removed = await removeOtherModFiles(
      internalName: 'keep-mod',
      modsDirs: allModsDirPathsIn(dataPath),
      keepPath: keep,
    );

    expect(removed, [old]);
    expect(File(keep).existsSync(), isTrue);
    expect(File(other).existsSync(), isTrue);
  });


  test('给了救援目录：旧版本移过去而不是删掉', () async {
    final keep = p.join(modsDir, 'keep.jar');
    writeModFile(keep, 'Keep Mod', '2.0');
    final old = p.join(modsDir, 'keep-old.jar');
    writeModFile(old, 'Keep Mod', '1.0');
    final rescueDir = p.join(root.path, 'backup', 'mods-old');

    final removed = await removeOtherModFiles(
      internalName: 'keep-mod',
      modsDirs: allModsDirPathsIn(dataPath),
      keepPath: keep,
      rescueDir: rescueDir,
    );

    expect(removed, [old]);
    expect(File(old).existsSync(), isFalse, reason: '旧文件要从 mods 里挪走');
    expect(
      File(p.join(rescueDir, 'keep-old.jar')).existsSync(),
      isTrue,
      reason: '旧版本要能找回来',
    );
    expect(File(keep).existsSync(), isTrue);
  });

  test('旧版本只在 settings.bin 里被禁用：新文件也落成禁用名', () async {
    final old = p.join(modsDir, 'disabled-1.0.jar');
    writeModFile(old, 'Disabled Mod', '1.0');
    writeSettingsBin(p.join(dataPath, 'settings.bin'), {
      'mod-disabled-mod-enabled': false,
    });
    final incoming = p.join(root.path, 'disabled-2.0.jar');
    writeModFile(incoming, 'Disabled Mod', '2.0');

    final outcome = await install(
      incoming,
      modStates: await readInstalledModStates(
        p.join(dataPath, 'settings.bin'),
      ),
    );

    expect(outcome.disabled, isTrue);
    expect(File(old).existsSync(), isFalse);
    expect(File(p.join(modsDir, 'disabled-2.0.jar.disable')).existsSync(), isTrue);
  });

  test('目标文件名被另一个 mod 占着：不删别人的，改用带序号的名字', () async {
    final otherMod = p.join(modsDir, 'release.jar');
    writeModFile(otherMod, 'Mod A', '1.0');
    final incoming = p.join(root.path, 'release.jar');
    writeModFile(incoming, 'Mod B', '2.0');

    final outcome = await install(incoming);

    expect(File(otherMod).existsSync(), isTrue, reason: '另一个 mod 不能删');
    expect((await readMod(otherMod)).internalName, 'mod-a');
    expect(p.basename(outcome.path), 'release (1).jar');
    expect((await readMod(outcome.path)).internalName, 'mod-b');
  });

  test('批量导入共用一次扫描：同批两个版本只留后装的', () async {
    final first = p.join(root.path, 'batch-1.0.jar');
    writeModFile(first, 'Batch Mod', '1.0');
    final second = p.join(root.path, 'batch-2.0.jar');
    writeModFile(second, 'Batch Mod', '2.0');
    final known = await scanInstalledMods(allModsDirPathsIn(dataPath));

    await install(first, known: known);
    await install(second, known: known);

    expect(File(p.join(modsDir, 'batch-1.0.jar')).existsSync(), isFalse);
    expect(File(p.join(modsDir, 'batch-2.0.jar')).existsSync(), isTrue);
    expect(
      known
          .where((file) => file.internalName == 'batch-mod')
          .map((file) => p.basename(file.path))
          .toList(),
      ['batch-2.0.jar'],
    );
  });
}
