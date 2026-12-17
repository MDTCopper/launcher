import 'dart:io';

import 'package:copper_launcher/domain/steam_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'steam_fixtures.dart';

/// Steam 版安装的探测：库列表解析、目录识别、按 appmanifest 找安装目录
void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('steam_library'));
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('libraryfolders.vdf：新老两种写法都认，转义还原，杂乱键值不当路径', () {
    const vdf = r'''
"libraryfolders"
{
	"0"
	{
		"path"		"C:\\Program Files (x86)\\Steam"
		"label"		""
		"apps"
		{
			"1127400"		"115412543"
		}
	}
	"1"
	{
		"path"		"E:\\SteamLibrary"
	}
	"2"		"F:\\Games\\Steam"
	"junk"		"not a path"
}
''';

    expect(SteamLibrary.parseLibraryFolders(vdf), [
      r'C:\Program Files (x86)\Steam',
      r'E:\SteamLibrary',
      r'F:\Games\Steam',
    ]);
    expect(SteamLibrary.unescapeVdf(r'E:\\SteamLibrary'), r'E:\SteamLibrary');
    expect(SteamLibrary.parseLibraryFolders(''), isEmpty);
  });

  test('inspect：认得出 Steam 版，数据目录是安装目录下的 saves、自带 JRE 也认', () async {
    final install = makeSteamInstall(root);

    final found = await SteamLibrary.inspect(install.path);

    expect(found, isNotNull);
    expect(p.normalize(found!.installPath), p.normalize(install.path));
    expect(found.build, '157.4');
    expect(found.versionNumber, 8);
    expect(found.release, 'v157.4');
    expect(
      p.normalize(found.jarPath),
      p.normalize(p.join(install.path, 'jre', 'desktop.jar')),
    );
    expect(
      p.normalize(found.dataPath),
      p.normalize(p.join(install.path, 'saves')),
      reason: 'Steam 版的数据目录不是 %APPDATA%\\Mindustry',
    );
    expect(found.javaPath, isNotNull);
  });

  test('inspect：原版 jar 不会被误认成 Steam 版', () async {
    final official = makeSteamInstall(
      root,
      folder: 'plain',
      modifier: 'official',
    );
    expect(await SteamLibrary.inspect(official.path), isNull);
  });

  test('inspect：目录里没有本体就返回 null', () async {
    final empty = Directory(p.join(root.path, 'empty'))..createSync();
    expect(await SteamLibrary.inspect(empty.path), isNull);
  });

  test('detect：扫 Steam 库，按 appmanifest 的 installdir 认安装目录（允许改名）', () async {
    final steamRoot = Directory(p.join(root.path, 'Steam'))..createSync();
    final library = Directory(p.join(root.path, 'SteamLibrary'))..createSync();
    Directory(p.join(steamRoot.path, 'steamapps')).createSync(recursive: true);

    // 库列表里只有第二个库（Steam 自己那份没有本体）
    File(
      p.join(steamRoot.path, 'steamapps', 'libraryfolders.vdf'),
    ).writeAsStringSync(
      '"libraryfolders"\n{\n\t"0"\n\t{\n'
      '\t\t"path"\t\t"${vdfPath(library.path)}"\n'
      '\t}\n}\n',
    );

    final install = makeSteamInstall(
      Directory(p.join(library.path, 'steamapps', 'common'))
        ..createSync(recursive: true),
      folder: 'MindustrySteamRenamed',
    );
    File(
      p.join(library.path, 'steamapps', 'appmanifest_1127400.acf'),
    ).writeAsStringSync(
      '"AppState"\n{\n\t"appid"\t\t"1127400"\n'
      '\t"installdir"\t\t"MindustrySteamRenamed"\n}\n',
    );

    final installs = await SteamLibrary.detect(rootPath: steamRoot.path);

    expect(installs, hasLength(1));
    expect(p.normalize(installs.single.installPath), p.normalize(install.path));
    expect(installs.single.libraryPath, p.normalize(library.path));
  });

  test('detect：库里没装 Mindustry 就返回空表', () async {
    final steamRoot = Directory(p.join(root.path, 'Steam'))..createSync();
    Directory(p.join(steamRoot.path, 'steamapps')).createSync(recursive: true);
    expect(await SteamLibrary.detect(rootPath: steamRoot.path), isEmpty);
  });

  test('libraryRoots：Steam 自己那份总在里面，重复路径不重复列', () {
    final steamRoot = Directory(p.join(root.path, 'Steam'))..createSync();
    Directory(p.join(steamRoot.path, 'steamapps')).createSync(recursive: true);
    File(
      p.join(steamRoot.path, 'steamapps', 'libraryfolders.vdf'),
    ).writeAsStringSync(
      '"libraryfolders"\n{\n\t"0"\n\t{\n'
      '\t\t"path"\t\t"${vdfPath(steamRoot.path)}"\n'
      '\t}\n}\n',
    );

    expect(SteamLibrary.libraryRoots(rootPath: steamRoot.path), [
      p.normalize(steamRoot.path),
    ]);
  });
}
