import 'dart:io';

import 'package:copper_launcher/util/io/process_lock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 进程间文件锁：同一把锁内的临界区串行执行，锁文件用完要删
void main() {
  late Directory root;
  late String lockPath;

  setUp(() {
    root = Directory.systemTemp.createTempSync('process_lock');
    lockPath = p.join(root.path, 'demo.json.lock');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('临界区串行：后一个要等前一个跑完', () async {
    final order = <String>[];
    Future<void> critical(String name, int ms) => ProcessFileLock.run(
      lockPath,
      () async {
        order.add('$name:in');
        await Future<void>.delayed(Duration(milliseconds: ms));
        order.add('$name:out');
      },
    );

    await Future.wait([critical('a', 60), critical('b', 10)]);
    expect(order, ['a:in', 'a:out', 'b:in', 'b:out']);
    expect(File(lockPath).existsSync(), isFalse, reason: '锁用完要删掉');
  });

  test('临界区抛异常也会释放锁', () async {
    await expectLater(
      ProcessFileLock.run(lockPath, () => throw StateError('boom')),
      throwsStateError,
    );
    expect(File(lockPath).existsSync(), isFalse);
    // 还能再拿到
    expect(await ProcessFileLock.run(lockPath, () => 1), 1);
  });

  test('锁文件是很旧的残留：直接接管，不干等', () async {
    File(lockPath)
      ..createSync(recursive: true)
      ..setLastModifiedSync(
        DateTime.now().subtract(const Duration(minutes: 5)),
      );

    final result = await ProcessFileLock.run(
      lockPath,
      () => 'ok',
      timeout: const Duration(milliseconds: 300),
      staleAfter: const Duration(seconds: 1),
    );
    expect(result, 'ok');
    expect(File(lockPath).existsSync(), isFalse);
  });
}
