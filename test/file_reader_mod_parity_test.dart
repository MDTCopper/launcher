import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('file_reader_mod_parity_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<FileReader> writeZipAndRead(
    String fileName,
    Map<String, List<int>> entries,
  ) async {
    final archive = Archive();
    for (final entry in entries.entries) {
      archive.add(
        ArchiveFile(entry.key, entry.value.length, entry.value),
      );
    }
    final file = File(p.join(tempDir.path, fileName))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    return FileReader.fromPath(file.path);
  }

  List<int> utf8Bytes(String text) => utf8.encode(text);

  group('FileReader 模组识别与 Mindustry 加载规则一致', () {
    test('顶层同时存在 jar 与 source/mod.hjson 的嵌套包不可被识别为模组', () async {
      final reader = await writeZipAndRead('frosttree-valley-mod-v2.zip', {
        'frosttree-valley-mod.jar': [0x50, 0x4b, 0x03, 0x04],
        'source/mod.hjson': utf8Bytes('''
name: frosttree
displayName: "Frosttree Valley"
main: frosttree.FrosttreeMod
version: "1.0.0"
java: true
'''),
        'source/icon.png': [1, 2, 3, 4],
      });

      expect(reader.type, isNull);
      expect(reader.mod, isNull);
    });

    test('顶层存在多个目录（含 __MACOSX）时不解包，不可识别为模组', () async {
      final reader = await writeZipAndRead('multi-dir.zip', {
        'my-mod/mod.json': utf8Bytes(jsonEncode({'name': 'my-mod'})),
        '__MACOSX/my-mod/._mod.json': [0],
      });

      expect(reader.type, isNull);
      expect(reader.mod, isNull);
    });

    test('单顶层目录的未编译 Java 模组源码包不可识别为模组', () async {
      final reader = await writeZipAndRead('java-source.zip', {
        'frosttree-main/mod.hjson': utf8Bytes('''
name: frosttree
main: frosttree.FrosttreeMod
java: true
'''),
        'frosttree-main/src/frosttree/FrosttreeMod.java': utf8Bytes(
          'class FrosttreeMod {}',
        ),
      });

      expect(reader.type, isNull);
      expect(reader.mod, isNull);
    });

    test('根目录声明 java/main 但缺少 .class 与 classes.dex 的包不可识别为模组', () async {
      final reader = await writeZipAndRead('java-no-bytecode.zip', {
        'mod.hjson': utf8Bytes('''
name: broken-java
main: broken.MainMod
java: true
'''),
      });

      expect(reader.type, isNull);
      expect(reader.mod, isNull);
    });

    test('根目录已编译 Java 模组（含 .class）正常识别', () async {
      final reader = await writeZipAndRead('frosttree-valley-mod.jar', {
        'mod.hjson': utf8Bytes('''
name: frosttree
displayName: "Frosttree Valley"
main: frosttree.FrosttreeMod
version: "1.0.0"
java: true
'''),
        'frosttree/FrosttreeMod.class': [0xCA, 0xFE, 0xBA, 0xBE],
        'icon.png': [9, 8, 7],
      });

      expect(reader.type, ResourceType.mod);
      expect(reader.mod, isNotNull);
      expect(reader.mod!.name, 'frosttree');
      expect(reader.mod!.java, isTrue);
      expect(reader.mod!.icon, [9, 8, 7]);
    });

    test('根目录含 classes.dex 的 Android Java 模组正常识别', () async {
      final reader = await writeZipAndRead('android-mod.jar', {
        'mod.hjson': utf8Bytes('''
name: android-java
main: pkg.MainMod
java: true
'''),
        'classes.dex': [0x64, 0x65, 0x78, 0x0a],
      });

      expect(reader.type, ResourceType.mod);
      expect(reader.mod, isNotNull);
      expect(reader.mod!.java, isTrue);
    });

    test('单顶层目录的纯 JSON/HJSON/JS 模组（如 GitHub 源码包）正常识别', () async {
      final reader = await writeZipAndRead('json-mod-main.zip', {
        'json-mod-main/mod.hjson': utf8Bytes('''
name: pure-json-mod
version: "1.2"
'''),
        'json-mod-main/content/items/copper-plus.hjson': utf8Bytes('cost: 1'),
        'json-mod-main/icon.png': [4, 5, 6],
      });

      expect(reader.type, ResourceType.mod);
      expect(reader.mod, isNotNull);
      expect(reader.mod!.name, 'pure-json-mod');
      expect(reader.mod!.java, isFalse);
      expect(reader.mod!.icon, [4, 5, 6]);
    });

    test('根目录模组不会误读子目录里的 icon.png', () async {
      final reader = await writeZipAndRead('root-mod.zip', {
        'mod.json': utf8Bytes(jsonEncode({'name': 'root-mod'})),
        'extra/icon.png': [1, 2, 3],
      });

      expect(reader.type, ResourceType.mod);
      expect(reader.mod, isNotNull);
      expect(reader.mod!.icon, isNull);
    });
  });
}
