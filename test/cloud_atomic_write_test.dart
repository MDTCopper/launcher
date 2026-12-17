import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 覆盖写盘：先写临时文件再改名替换，中途失败不能把旧文件写没
void main() {
  late Directory rootDir;

  setUp(() {
    rootDir = Directory.systemTemp.createTempSync('copper_atomic_write');
  });

  tearDown(() {
    if (rootDir.existsSync()) rootDir.deleteSync(recursive: true);
  });

  test('源文件不在：旧文件保持原样，临时文件不留', () async {
    final targetPath = p.join(rootDir.path, 'settings.bin');
    File(targetPath).writeAsBytesSync([1, 2, 3]);

    await expectLater(
      copyFileReplacing(File(p.join(rootDir.path, 'missing.bin')), targetPath),
      throwsA(isA<FileSystemException>()),
    );

    expect(File(targetPath).readAsBytesSync(), [1, 2, 3]);
    expect(
      rootDir.listSync().map((entity) => p.basename(entity.path)).toList(),
      ['settings.bin'],
    );
  });

  test('临时文件写不进去：旧文件保持原样', () async {
    final targetPath = p.join(rootDir.path, 'settings.bin');
    File(targetPath).writeAsBytesSync([1, 2, 3]);
    final sourceFile = File(p.join(rootDir.path, 'new.bin'))
      ..writeAsBytesSync([4]);
    // 拿一个普通文件当目录，造出「临时文件写不进去」
    final blockedPath = p.join(rootDir.path, 'blocked');
    File(blockedPath).writeAsBytesSync([0]);

    await expectLater(
      copyFileReplacing(
        sourceFile,
        targetPath,
        tempDirPath: p.join(blockedPath, 'tmp'),
      ),
      throwsA(isA<FileSystemException>()),
    );

    expect(File(targetPath).readAsBytesSync(), [1, 2, 3]);
    expect(File(blockedPath).readAsBytesSync(), [0]);
  });

  test('覆盖成功：内容换新，目标目录只留那一个文件', () async {
    final targetPath = p.join(rootDir.path, 'saves', 'demo.msav');
    File(targetPath)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    final sourceFile = File(p.join(rootDir.path, 'downloaded.msav'))
      ..writeAsBytesSync([9, 9, 9]);

    await copyFileReplacing(sourceFile, targetPath);

    expect(File(targetPath).readAsBytesSync(), [9, 9, 9]);
    expect(File(targetPath).parent.listSync().map((e) => p.basename(e.path)), [
      'demo.msav',
    ]);
  });

  test('临时文件放 tmp/：不进目标目录，写完不残留', () async {
    final targetPath = p.join(rootDir.path, 'saves', 'demo.msav');
    File(targetPath)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    final sourceFile = File(p.join(rootDir.path, 'downloaded.msav'))
      ..writeAsBytesSync([7]);
    final tempDirPath = p.join(rootDir.path, 'tmp');

    await copyFileReplacing(sourceFile, targetPath, tempDirPath: tempDirPath);

    expect(File(targetPath).readAsBytesSync(), [7]);
    expect(Directory(tempDirPath).listSync(), isEmpty);
  });
}
