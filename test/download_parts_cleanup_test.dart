import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/tasks/startup_background_task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 启动自检里的下载残留清扫：旧格式无条件删，现行 `.part` 只删「目标没了且过期」
void main() {
  late Directory root;
  late Directory library;

  setUp(() {
    root = Directory.systemTemp.createTempSync('download_parts_cleanup');
    AppPaths.overrideForTesting(root.path);
    library = Directory(p.join(root.path, 'mindustrys'))
      ..createSync(recursive: true);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  File makeFile(String name, {Duration age = Duration.zero}) {
    final file = File(p.join(library.path, name))..writeAsBytesSync([1, 2, 3]);
    if (age > Duration.zero) {
      file.setLastModifiedSync(DateTime.now().subtract(age));
    }
    return file;
  }

  test('旧 .temp 无条件删；孤儿 .part 过期才删；目标还在或没过期的留着', () async {
    final legacy = makeFile('mindustry-v146-314baa30.jar.temp.2');
    final orphanBody = makeFile(
      'mindustry-v146-deadbeef.jar.part',
      age: const Duration(days: 8),
    );
    final orphanMeta = makeFile(
      'mindustry-v146-deadbeef.jar.part.json',
      age: const Duration(days: 8),
    );
    final freshOrphan = makeFile('mindustry-v150-newnew00.jar.part');
    final liveTarget = makeFile('mindustry-v157-cafe0000.jar');
    final livePart = makeFile('mindustry-v157-cafe0000.jar.part');
    final liveMeta = makeFile(
      'mindustry-v157-cafe0000.jar.part.json',
      age: const Duration(days: 30),
    );
    final other = makeFile('notes.txt', age: const Duration(days: 30));

    await StartupBackgroundTask.cleanupStaleDownloadParts();

    expect(legacy.existsSync(), isFalse, reason: '旧格式不再生成，见一个删一个');
    expect(orphanBody.existsSync(), isFalse);
    expect(orphanMeta.existsSync(), isFalse);
    expect(freshOrphan.existsSync(), isTrue, reason: '没过期可能还在下');
    expect(liveTarget.existsSync(), isTrue);
    expect(livePart.existsSync(), isTrue, reason: '目标还在 ⇒ 断点续传现场不能删');
    expect(liveMeta.existsSync(), isTrue, reason: '同上');
    expect(other.existsSync(), isTrue, reason: '不是下载残留就不动');
  });

  test('目录不存在时直接返回，不抛错', () async {
    await library.delete(recursive: true);
    await StartupBackgroundTask.cleanupStaleDownloadParts();
    expect(library.existsSync(), isFalse);
  });
}
