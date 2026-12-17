import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory pathsRoot;

  setUp(() {
    pathsRoot = Directory.systemTemp.createTempSync('version_delete_paths');
    AppPaths.overrideForTesting(pathsRoot.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (pathsRoot.existsSync()) pathsRoot.deleteSync(recursive: true);
  });

  ///[foldPath] 是版本所在目录，版本自己的目录是 `<foldPath>/<tag>`
  ///
  ///[bodyIsUserFile] 对应「添加目录」扫来的版本：本体是用户自己的文件
  Mindustry makeVersion({
    required String id,
    required String jarPath,
    String? foldPath,
    bool isolation = false,
    bool bodyIsUserFile = false,
  }) => Mindustry(
    id: id,
    tag: id,
    release: 'v1',
    path: foldPath ?? Directory.systemTemp.path,
    jarPath: jarPath,
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: isolation,
    addTime: DateTime.now(),
    bodyIsUserFile: bodyIsUserFile,
  );

  test('共享 jarPath（本体在版本自己目录）：删其中一个版本，jar 本体保留', () async {
    final dir = await Directory.systemTemp.createTemp('share_jar_test');
    addTearDown(() => dir.delete(recursive: true));
    final sharedJar = File(p.join(dir.path, 'a', 'mindustry.jar'));
    await sharedJar.create(recursive: true);

    final a = makeVersion(id: 'a', jarPath: sharedJar.path, foldPath: dir.path);
    final b = makeVersion(id: 'b', jarPath: sharedJar.path, foldPath: dir.path);
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a, b]);
    final options = VersionOptions(
      selectedVersionId: 'a',
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue, reason: '共享 jar 只删记录应成功');
    expect(await sharedJar.exists(), isTrue, reason: '共享 jar 本体应保留');
    expect(fold.versions, [b], reason: 'a 的记录应被移除');
    expect(options.selectedVersionId, isNull, reason: '选中版本被删应清空');
  });

  test('启动器建的版本、本体躺在版本目录里：连本体与目录一起删', () async {
    final dir = await Directory.systemTemp.createTemp('solo_jar_test');
    addTearDown(() => dir.delete(recursive: true));
    final soloJar = File(p.join(dir.path, 'a', 'mindustry.jar'));
    await soloJar.create(recursive: true);

    final a = makeVersion(id: 'a', jarPath: soloJar.path, foldPath: dir.path);
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await soloJar.exists(), isFalse, reason: '启动器放的本体应删除');
    expect(
      await Directory(p.join(dir.path, 'a')).exists(),
      isFalse,
      reason: '装过本体的版本目录一起收掉',
    );
    expect(fold.versions, isEmpty);
  });

  test('扫来的隔离版本：本体恰好躺在版本目录里时，本体与目录都不动', () async {
    //「添加目录」扫到的形态：versions/<tag>/xxx.jar（目录名与自动 tag 同名）
    //而且数据也在里面，是最容易被误删的一种
    final dir = await Directory.systemTemp.createTemp('scanned_folder_test');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final versionFolder = p.join(dir.path, 'a');
    final scannedJar = File(p.join(versionFolder, 'mindustry.jar'));
    await scannedJar.create(recursive: true);
    await Directory(
      p.join(versionFolder, 'data', 'mods'),
    ).create(recursive: true);

    final a = makeVersion(
      id: 'a',
      jarPath: scannedJar.path,
      foldPath: dir.path,
      isolation: true,
      bodyIsUserFile: true,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await scannedJar.exists(), isTrue, reason: '扫来的本体不能删');
    expect(
      await Directory(versionFolder).exists(),
      isTrue,
      reason: '本体是用户文件，整个目录都不动',
    );
    expect(fold.versions, isEmpty);
  });

  test('与变体共享库内本体：只删记录，本体留着、自己的版本目录照删', () async {
    final libraryJar = File(
      p.join(
        AppPaths.mindustrys,
        'test-delete-shared-${DateTime.now().microsecondsSinceEpoch}.jar',
      ),
    );
    await libraryJar.create(recursive: true);
    addTearDown(() {
      if (libraryJar.existsSync()) libraryJar.deleteSync();
    });

    final dir = await Directory.systemTemp.createTemp('shared_body_test');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final variantFolder = p.join(dir.path, 'a');
    await Directory(
      p.join(variantFolder, 'data', 'mods'),
    ).create(recursive: true);

    final source = makeVersion(
      id: 'source',
      jarPath: libraryJar.path,
      foldPath: dir.path,
      isolation: true,
    );
    final variant = makeVersion(
      id: 'a',
      jarPath: libraryJar.path,
      foldPath: dir.path,
      isolation: true,
    );
    final fold = VersionFold(
      tag: 'fold',
      path: dir.path,
      versions: [source, variant],
    );
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(variant);

    expect(result, isTrue);
    expect(await libraryJar.exists(), isTrue, reason: '源版本还要用这份本体');
    expect(
      await Directory(variantFolder).exists(),
      isFalse,
      reason: '变体自己的隔离数据目录应一起删',
    );
    expect(fold.versions, [source], reason: '只掉变体那条记录');
  });

  test('隔离开着的版本（本体在本体库）：删版本时连隔离数据目录一起删', () async {
    final libraryJar = File(
      p.join(
        AppPaths.mindustrys,
        'test-delete-iso-${DateTime.now().microsecondsSinceEpoch}.jar',
      ),
    );
    await libraryJar.create(recursive: true);
    addTearDown(() {
      if (libraryJar.existsSync()) libraryJar.deleteSync();
    });

    final dir = await Directory.systemTemp.createTemp('iso_folder_test');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final versionFolder = Directory(p.join(dir.path, 'a'));
    await Directory(
      p.join(versionFolder.path, 'data', 'mods'),
    ).create(recursive: true);

    final a = makeVersion(
      id: 'a',
      jarPath: libraryJar.path,
      foldPath: dir.path,
      isolation: true,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await libraryJar.exists(), isFalse, reason: '本体库里的本体应被删除');
    expect(await versionFolder.exists(), isFalse, reason: '隔离数据所在版本目录应一起删除');
    expect(fold.versions, isEmpty);
  });

  test('库外版本：目录里没有我们的数据目录时，不删这个同名文件夹', () async {
    final dir = await Directory.systemTemp.createTemp('outer_folder_test');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final userJar = File(p.join(dir.path, 'user-games', 'mindustry.jar'));
    await userJar.create(recursive: true);

    // 用户目录里恰好有个与版本 tag 同名的文件夹，里面放的是他自己的东西
    final userFolder = Directory(p.join(dir.path, 'a'));
    await userFolder.create(recursive: true);
    final userFile = File(p.join(userFolder.path, 'user-note.txt'));
    await userFile.create();

    final a = makeVersion(
      id: 'a',
      jarPath: userJar.path,
      foldPath: dir.path,
      isolation: true,
      bodyIsUserFile: true,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await userJar.exists(), isTrue, reason: '用户的本体不该删');
    expect(await userFile.exists(), isTrue, reason: '用户自己的同名文件夹不该删');
    expect(fold.versions, isEmpty);
  });

  test('唯一引用 + 本体在本体库：删版本时删除 jar 本体', () async {
    final libraryJar = File(
      p.join(
        AppPaths.mindustrys,
        'test-delete-${DateTime.now().microsecondsSinceEpoch}.jar',
      ),
    );
    await libraryJar.create(recursive: true);
    addTearDown(() {
      if (libraryJar.existsSync()) libraryJar.deleteSync();
    });

    final dir = await Directory.systemTemp.createTemp('library_jar_test');
    addTearDown(() => dir.delete(recursive: true));
    final a = makeVersion(
      id: 'a',
      jarPath: libraryJar.path,
      foldPath: dir.path,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await libraryJar.exists(), isFalse, reason: '本体库里的本体应被删除');
    expect(fold.versions, isEmpty);
  });

  test('库外本体（「添加目录」扫描到的用户文件）：只删记录，不碰文件', () async {
    final dir = await Directory.systemTemp.createTemp('outer_jar_test');
    addTearDown(() => dir.delete(recursive: true));
    final userJar = File(p.join(dir.path, 'user-games', 'mindustry.jar'));
    await userJar.create(recursive: true);

    final a = makeVersion(
      id: 'a',
      jarPath: userJar.path,
      foldPath: dir.path,
      bodyIsUserFile: true,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await userJar.exists(), isTrue, reason: '库外本体是用户的文件，删版本不该删它');
    expect(fold.versions, isEmpty);
  });

  test('记录存相对路径（数据根内）：库内判定与删除都照常', () async {
    final libraryJar = File(
      p.join(
        AppPaths.mindustrys,
        'test-relative-${DateTime.now().microsecondsSinceEpoch}.jar',
      ),
    );
    await libraryJar.create(recursive: true);
    addTearDown(() {
      if (libraryJar.existsSync()) libraryJar.deleteSync();
    });

    final dir = await Directory.systemTemp.createTemp('relative_path_test');
    addTearDown(() => dir.delete(recursive: true));

    final a = makeVersion(
      id: 'a',
      // 记录形态：相对数据根（数据根搬家后仍可用）
      jarPath: p.join('mindustrys', p.basename(libraryJar.path)),
      foldPath: dir.path,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(a.isBodyInLibrary, isTrue, reason: '相对路径也要能认出「在本体库里」');
    expect(a.resolvedJarPath, p.normalize(libraryJar.path));

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await libraryJar.exists(), isFalse, reason: '相对路径的记录也要能删掉库内本体');
    expect(fold.versions, isEmpty);
  });

  test('分类目录与本体都是记录形态（相对）：删版本照常删掉本体与版本目录', () async {
    //新装机的真实形态：fold、版本、本体三层都记相对数据根的路径
    final foldTag =
        'test-relative-fold-${DateTime.now().microsecondsSinceEpoch}';
    final foldDir = Directory(p.join(AppPaths.copperLauncher, foldTag));
    addTearDown(() async {
      if (await foldDir.exists()) await foldDir.delete(recursive: true);
    });
    final versionFolder = Directory(p.join(foldDir.path, 'a'));
    final bodyJar = File(p.join(versionFolder.path, 'mindustry.jar'));
    await bodyJar.create(recursive: true);

    final a = makeVersion(
      id: 'a',
      jarPath: p.join(foldTag, 'a', 'mindustry.jar'),
      foldPath: foldTag,
      isolation: true,
    );
    final fold = VersionFold(tag: 'fold', path: foldTag, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(fold.resolvedPath, p.normalize(foldDir.path));
    expect(a.foldPath, p.normalize(versionFolder.path));
    expect(a.isBodyInOwnFolder, isTrue, reason: '相对路径也要能认出「本体在版本目录里」');

    final result = await options.deleteVersion(a);

    expect(result, isTrue);
    expect(await bodyJar.exists(), isFalse);
    expect(await versionFolder.exists(), isFalse);
  });

  test('唯一引用但文件不存在：视为删除成功', () async {
    final dir = await Directory.systemTemp.createTemp('missing_jar_test');
    addTearDown(() => dir.delete(recursive: true));
    final missingJar = File(p.join(dir.path, 'a', 'not_exist.jar')); // 不创建

    final a = makeVersion(
      id: 'a',
      jarPath: missingJar.path,
      foldPath: dir.path,
    );
    final fold = VersionFold(tag: 'fold', path: dir.path, versions: [a]);
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    final result = await options.deleteVersion(a);

    expect(result, isTrue, reason: '文件本就不存在视为成功');
    expect(fold.versions, isEmpty);
  });
}
