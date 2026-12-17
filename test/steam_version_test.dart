import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'steam_fixtures.dart';

/// Steam 版**记录形态**：建记录、归一已有记录、tag 查重、版本变动探测、
/// 数据目录绑定（这些都不碰全局 config，用例直接调纯逻辑那组）
void main() {
  late Directory root;
  late SteamInstall install;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('steam_version');
    install = (await SteamLibrary.inspect(makeSteamInstall(root).path))!;
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  VersionFold emptyFold() =>
      VersionFold(tag: SteamVersion.foldTag, path: root.path, versions: []);

  /// 造一条**没标记 Steam** 的记录（模拟早先「添加目录」扫进来的那条）
  Mindustry plainRecord({
    String tag = 'v8 Build 157.4',
    String release = 'v157.4',
    int? versionNumber = 8,
    String? externalDataPath,
    bool isolation = true,
  }) => Mindustry(
    id: 'plain',
    tag: tag,
    release: release,
    path: root.path,
    jarPath: install.jarPath,
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: isolation,
    addTime: DateTime(2026, 10, 2),
    versionNumber: versionNumber,
    bodyIsUserFile: true,
    externalDataPath: externalDataPath,
  );

  test('buildRecord：本体原地引用、数据目录绑 Steam 的 saves、不隔离、版本号照旧可解析', () {
    final version = SteamVersion.buildRecord(
      install: install,
      fold: emptyFold(),
      tag: SteamVersion.defaultTag,
    );

    expect(version.tag, 'Mindustry Steam Build');
    expect(version.steam, isTrue);
    expect(version.bodyIsUserFile, isTrue, reason: '删版本不能碰 Steam 的文件');
    expect(version.isolation, isFalse, reason: '外置数据目录，隔离对它没意义');
    expect(
      p.normalize(version.externalDataPath!),
      p.normalize(p.join(install.installPath, 'saves')),
    );
    expect(
      p.normalize(version.jarPath),
      p.normalize(p.join(install.installPath, 'jre', 'desktop.jar')),
    );

    // release 保持纯数字形态（loader 门禁、arc 查询都靠它），Steam 标记只走显示层
    expect(version.release, 'v157.4');
    expect(version.displayRelease, 'steam v157.4');
    expect(version.releaseDouble, 157.4);
    expect(version.releaseInt, 157);
  });

  test('dataPath：Steam 版即使记录里开着隔离，也用外置那份数据目录', () {
    final version = plainRecord(isolation: true, externalDataPath: null);
    expect(
      version.dataPath,
      p.join(version.foldPath, 'data'),
      reason: '没绑定外置目录时还是老口径',
    );

    version.externalDataPath = p.join(install.installPath, 'saves');
    expect(
      p.normalize(version.dataPath),
      p.normalize(p.join(install.installPath, 'saves')),
      reason: '绑了外置目录就以它为准（Steam 那份存档）',
    );
  });

  test('foldFor：建「Steam」专用分类（路径=安装目录），第二次复用不重复建', () {
    final folds = <VersionFold>[];

    final created = SteamVersion.foldFor(
      folds: folds,
      installPath: install.installPath,
    );
    expect(folds, hasLength(1));
    expect(created.tag, SteamVersion.foldTag);
    expect(p.normalize(created.resolvedPath), p.normalize(install.installPath));

    final again = SteamVersion.foldFor(
      folds: folds,
      installPath: install.installPath,
    );
    expect(identical(again, created), isTrue);
    expect(folds, hasLength(1), reason: '装着同一个 Steam 安装目录，不再建第二个分类');
  });

  test('pickTag：默认 tag 空着就用它，被占了（用户自己建过同名版本）就加序号', () {
    expect(SteamVersion.pickTag(usedTags: const []), 'Mindustry Steam Build');
    expect(
      SteamVersion.pickTag(
        usedTags: const ['Mindustry Steam Build', 'Mindustry Steam Build(2)'],
      ),
      'Mindustry Steam Build(3)',
    );
  });

  test('applySteamShape：把「添加目录」扫来的记录归一成 Steam 形态，保留 tag 与所在分类', () {
    final version = plainRecord(tag: '我的 Steam 版');
    final change = SteamVersion.applySteamShape(
      version: version,
      install: install,
    );

    expect(change.oldRelease, 'v157.4');
    expect(change.newRelease, 'v157.4');
    expect(change.isEmpty, isTrue, reason: '同一份本体，版本号没变');
    expect(version.tag, '我的 Steam 版', reason: '用户改过的名字要留着');
    expect(version.steam, isTrue);
    expect(version.bodyIsUserFile, isTrue);
    expect(version.isolation, isFalse);
    expect(
      p.normalize(version.externalDataPath!),
      p.normalize(p.join(install.installPath, 'saves')),
    );
  });

  test('findByJar：按本体路径认已有记录（未标记 Steam 的那条也认）', () {
    final version = plainRecord();
    final folds = [
      VersionFold(tag: '别的目录', path: root.path, versions: [version]),
    ];

    expect(
      identical(
        SteamVersion.findByJar(folds: folds, jarPath: install.jarPath),
        version,
      ),
      isTrue,
    );
    expect(
      SteamVersion.findByJar(
        folds: folds,
        jarPath: p.join(root.path, 'nope', 'mindustry.jar'),
      ),
      isNull,
    );
  });

  test('probe：Steam 更新过本体就写回版本号，没变则返回 null', () async {
    // 记录里还写着老版本（Steam 刚把它更新到 157.4）
    final version = plainRecord(release: 'v146', versionNumber: 7)
      ..steam = true;

    final change = await SteamVersion.probe(version);

    expect(change, isNotNull);
    expect(change!.oldRelease, 'v146');
    expect(change.newRelease, 'v157.4');
    expect(change.isModifierChanged, isFalse);
    expect(change.description, contains('v146 → v157.4'));
    expect(version.release, 'v157.4');
    expect(version.versionNumber, 8);

    expect(await SteamVersion.probe(version), isNull, reason: '第二次核就没变化了');
  });

  test('probe：本体被换成非 Steam 构建要报出来（记录不动）', () async {
    final official = makeSteamInstall(
      root,
      folder: 'plain',
      modifier: 'official',
    );
    final version = plainRecord()..steam = true;
    version.jarPath = p.join(official.path, 'jre', 'desktop.jar');

    final change = await SteamVersion.probe(version);

    expect(change, isNotNull);
    expect(change!.isModifierChanged, isTrue);
    expect(change.newModifier, 'official');
    expect(change.description, contains('已不是 Steam 版'));
    expect(version.steam, isTrue, reason: '标记不自动翻掉，只提醒');
  });

  test('probe：非 Steam 版、本体不在、本体读不出来都返回 null', () async {
    expect(await SteamVersion.probe(plainRecord()), isNull);

    final missing = plainRecord()..steam = true;
    missing.jarPath = p.join(root.path, 'gone', 'desktop.jar');
    expect(await SteamVersion.probe(missing), isNull);

    final junk = File(p.join(root.path, 'junk', 'desktop.jar'))
      ..createSync(recursive: true)
      ..writeAsStringSync('这不是 jar');
    final broken = plainRecord()..steam = true;
    broken.jarPath = junk.path;
    expect(await SteamVersion.probe(broken), isNull);
  });

  test('ensureDataBinding：绑定丢了就按安装目录重新绑回 Steam 的 saves', () {
    final version = plainRecord()
      ..steam = true
      ..externalDataPath = p.join(root.path, '早就没了的目录', 'saves');

    SteamVersion.ensureDataBinding(version, installPath: install.installPath);

    expect(
      p.normalize(version.externalDataPath!),
      p.normalize(p.join(install.installPath, 'saves')),
    );
  });

  test('ensureDataBinding：绑定还在就不动它', () {
    final bound = p.join(install.installPath, 'saves');
    final version = plainRecord()
      ..steam = true
      ..externalDataPath = bound;

    SteamVersion.ensureDataBinding(version, installPath: install.installPath);

    expect(version.externalDataPath, bound);
  });

  test('启动：Steam 版靠工作目录定数据目录，不传 -Dmindustry.data.dir', () {
    final version = SteamVersion.buildRecord(
      install: install,
      fold: emptyFold(),
      tag: SteamVersion.defaultTag,
    );

    // 游戏对 steam 版写死了 `Core.files.local("saves/")`（相对工作目录），
    // 而 `setDataDirectory` 会盖掉 -D，所以这条参数对 Steam 版无效
    expect(version.needsDataDirArg, isFalse);
    expect(
      p.normalize(version.launchWorkingDirectory),
      p.normalize(install.installPath),
      reason: '工作目录必须是安装目录，这样 saves/ 才落在 <安装目录>/saves',
    );
    expect(
      p.normalize(version.dataPath),
      p.normalize(p.join(install.installPath, 'saves')),
    );

    final args = MindustryLauncher.buildLaunchArguments(
      mindustry: version,
      loaderPath: null,
    );
    expect(
      args.any((arg) => arg.startsWith('-Dmindustry.data.dir')),
      isFalse,
      reason: '传了也会被盖掉，别留误导',
    );

    // 子进程必须带 SteamAppId / SteamGameId，否则 Steam 客户端在跑时游戏会秒退并交给 Steam
    final environment = SteamLibrary.launchEnvironment();
    expect(environment['SteamAppId'], SteamLibrary.appId);
    expect(environment['SteamGameId'], SteamLibrary.appId);
  });

  test('启动参数：非 Steam 的版本照旧用 -Dmindustry.data.dir 与本体所在目录', () {
    final version = plainRecord(isolation: true);
    expect(version.needsDataDirArg, isTrue);
    expect(
      p.normalize(version.launchWorkingDirectory),
      p.normalize(p.dirname(version.resolvedJarPath)),
    );
    expect(
      MindustryLauncher.buildLaunchArguments(
        mindustry: version,
        loaderPath: null,
      ),
      contains('-Dmindustry.data.dir=${p.normalize(version.dataPath)}'),
    );
  });

  test('删版本：只删记录，Steam 的本体与存档目录一个都不碰', () async {
    final fold = emptyFold();
    final version = SteamVersion.buildRecord(
      install: install,
      fold: fold,
      tag: SteamVersion.defaultTag,
    );
    fold.versions.add(version);
    final options = VersionOptions(
      selectedVersionId: version.id,
      versionFolds: [fold],
    );

    expect(await options.deleteVersion(version), isTrue);

    expect(fold.versions, isEmpty);
    expect(options.selectedVersionId, isNull);
    expect(File(install.jarPath).existsSync(), isTrue, reason: '本体是 Steam 的');
    expect(Directory(install.dataPath).existsSync(), isTrue, reason: '存档是玩家的');
  });

  test('javaFor：原版启动固定指 Steam 自带的 JRE（路径按安装目录推）', () {
    final version = SteamVersion.buildRecord(
      install: install,
      fold: emptyFold(),
      tag: SteamVersion.defaultTag,
    );

    final expected = p.join(
      install.installPath,
      'jre',
      'bin',
      Platform.isWindows ? 'java.exe' : 'java',
    );
    expect(p.normalize(SteamVersion.javaFor(version)!), p.normalize(expected));
    expect(File(expected).existsSync(), isTrue, reason: 'fixture 里有这份 JRE');

    // 没装 JRE 的安装目录：路径照样推得出来（存不存在由调用方按常规回退）
    final noJava = makeSteamInstall(root, folder: 'plain', withJava: false);
    expect(
      SteamVersion.javaFor(
        plainRecord()..jarPath = p.join(noJava.path, 'jre', 'desktop.jar'),
      ),
      isNotNull,
    );
  });

  test('变体继承：源与目标共用同一份数据目录时一份都不拷（Steam 版的变体）', () async {
    final steamVersion = SteamVersion.buildRecord(
      install: install,
      fold: emptyFold(),
      tag: SteamVersion.defaultTag,
    );
    writeMsavFile(p.join(steamVersion.dataPath, 'saves', '0.msav'), msavMeta());

    // 变体会原样继承外置数据目录（见 createVersionVariant），于是两边指同一份
    final variant = plainRecord()
      ..externalDataPath = steamVersion.externalDataPath;

    expect(
      await inheritVersionData(steamVersion, variant, VersionDataKind.saves),
      0,
      reason: '自己拷自己会把文件写坏，直接跳过',
    );
  });
  test('云存档：清单扫的是 Steam 安装目录下的 saves（BBS 要的 Steam ↔ 手机同步）', () async {
    final version = SteamVersion.buildRecord(
      install: install,
      fold: emptyFold(),
      tag: SteamVersion.defaultTag,
    );
    // 往 Steam 那份数据目录里放一份真存档（Steam 版的数据在 <安装目录>/saves/saves/）
    writeMsavFile(
      p.join(install.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: 'Steam 存档'),
    );

    final manifest = await CloudManifest.scan(
      version: version,
      deviceName: 'PC（Steam）',
    );

    expect(manifest.files, hasLength(1));
    expect(manifest.files.single.name, '0.msav');
    expect(manifest.files.single.mapSave?.name, 'Steam 存档');
    expect(manifest.isIsolated, isFalse);
    expect(manifest.game.release, version.release);
    expect(manifest.game.build, version.versionNumber);
  });
}
