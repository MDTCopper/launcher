import 'dart:io';

import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 识别入口要能吞下「读不出内容」的文件：
/// 空文件（中断的下载残留）曾让头两字节的判断越界抛 RangeError
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('file_reader_empty');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<FileReader> readBytes(String name, List<int> bytes) {
    final file = File(p.join(dir.path, name))..writeAsBytesSync(bytes);
    return FileReader.fromPath(file.path);
  }

  test('0 字节文件：认不出类型，不抛', () async {
    final reader = await readBytes('empty.jar', const []);
    expect(reader.type, isNull);
    expect(reader.meta, isNull);
  });

  test('1 字节文件：不管那一个字节是什么都不抛', () async {
    expect((await readBytes('one-zero.bin', const [0])).type, isNull);
    expect((await readBytes('one-zlib.bin', const [0x78])).type, isNull);
    expect((await readBytes('one-pk.bin', const [0x50])).type, isNull);
  });

  test('文件不存在：还是空实例', () async {
    final reader = await FileReader.fromPath(p.join(dir.path, 'nope.jar'));
    expect(reader.type, isNull);
  });
}
