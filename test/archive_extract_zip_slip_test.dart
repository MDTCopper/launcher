import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 解压的路径校验（zip-slip）：绝对路径 / 盘符 / `..` 越界的条目跳过不写盘，
/// 正常情况下该解出的条目照常解出
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('archive_extract');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  File writeZip(List<ArchiveFile> entries) {
    final archive = Archive();
    for (final entry in entries) {
      archive.add(entry);
    }
    return File(p.join(root.path, 'payload.zip'))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
  }

  test('越界条目跳过、正常条目照常解出，整包不失败', () async {
    final archivePath = writeZip([
      ArchiveFile.string('../evil.txt', '相对上级'),
      ArchiveFile.string('ok.txt', '正常条目'),
      ArchiveFile.string('/abs.txt', '绝对路径'),
      ArchiveFile.string('C:/drive.txt', '盘符路径'),
      ArchiveFile.string(r'..\evil-backslash.txt', '反斜杠越界'),
      ArchiveFile.string('sub/nested.txt', '嵌套条目'),
    ]);
    final extractDir = p.join(root.path, 'out');

    await extractArchive(archivePath.path, extractDir);

    expect(File(p.join(extractDir, 'ok.txt')).readAsStringSync(), '正常条目');
    expect(
      File(p.join(extractDir, 'sub', 'nested.txt')).readAsStringSync(),
      '嵌套条目',
    );

    expect(File(p.join(root.path, 'evil.txt')).existsSync(), isFalse);
    expect(File(p.join(root.path, 'evil-backslash.txt')).existsSync(), isFalse);
    expect(File(p.join(extractDir, 'evil.txt')).existsSync(), isFalse);
    expect(File(p.join(extractDir, 'abs.txt')).existsSync(), isFalse);
    expect(File(p.join(extractDir, 'drive.txt')).existsSync(), isFalse);
  });
}
