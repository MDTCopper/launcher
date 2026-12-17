import 'dart:io';

import 'package:copper_launcher/domain/mod_directory_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempRootDir;
  late String modsDirPath;
  late String copperModsDirPath;
  late String settingsFilePath;

  setUp(() {
    ModDirectoryCache.resetForTesting();
    tempRootDir = Directory.systemTemp.createTempSync('mod_directory_cache_test');
    modsDirPath = p.join(tempRootDir.path, 'mods');
    copperModsDirPath = p.join(tempRootDir.path, 'copper', 'mods');
    settingsFilePath = p.join(tempRootDir.path, 'settings.bin');
    Directory(modsDirPath).createSync(recursive: true);
    Directory(copperModsDirPath).createSync(recursive: true);
  });

  tearDown(() {
    ModDirectoryCache.resetForTesting();
    if (tempRootDir.existsSync()) {
      tempRootDir.deleteSync(recursive: true);
    }
  });

  test('签名命中、文件变更失效与 settings.bin 变更失效', () async {
    final modFile = File(p.join(modsDirPath, 'alpha.jar'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    File(p.join(copperModsDirPath, 'beta.zip.disable'))
        .writeAsBytesSync([5, 6]);
    File(p.join(modsDirPath, 'ignored.txt')).writeAsStringSync('ignore me');
    final settingsFile = File(settingsFilePath)..writeAsBytesSync([10, 20]);

    final dirPaths = [copperModsDirPath, modsDirPath];
    final cacheKey = ModDirectoryCache.buildKey(
      dirPaths,
      settingsFilePath: settingsFilePath,
    );

    final snapshot1 = await ModDirectoryCache.computeSnapshot(
      dirPaths,
      settingsFilePath: settingsFilePath,
    );
    final syncSnapshot = ModDirectoryCache.computeSnapshotSync(
      dirPaths,
      settingsFilePath: settingsFilePath,
    );
    expect(syncSnapshot.signature, snapshot1.signature);
    expect(snapshot1.candidatePaths.length, 2);

    ModDirectoryCache.put<List<String>>(
      cacheKey,
      value: const ['alpha', 'beta'],
      signature: snapshot1.signature,
    );
    expect(
      ModDirectoryCache.get<List<String>>(
        cacheKey,
        signature: snapshot1.signature,
      ),
      ['alpha', 'beta'],
    );

    // 1. 修改 mod 文件大小 -> 签名变化，缓存失效
    modFile.writeAsBytesSync([1, 2, 3, 4, 5, 6]);
    final snapshot2 = await ModDirectoryCache.computeSnapshot(
      dirPaths,
      settingsFilePath: settingsFilePath,
    );
    expect(snapshot2.signature, isNot(snapshot1.signature));
    expect(
      ModDirectoryCache.get<List<String>>(
        cacheKey,
        signature: snapshot2.signature,
      ),
      isNull,
    );

    // 重新写入缓存，测试 settings.bin 变更失效
    ModDirectoryCache.put<List<String>>(
      cacheKey,
      value: const ['alpha-v2', 'beta'],
      signature: snapshot2.signature,
    );
    settingsFile.writeAsBytesSync([10, 20, 30]);
    final snapshot3 = await ModDirectoryCache.computeSnapshot(
      dirPaths,
      settingsFilePath: settingsFilePath,
    );
    expect(snapshot3.signature, isNot(snapshot2.signature));
    expect(
      ModDirectoryCache.get<List<String>>(
        cacheKey,
        signature: snapshot3.signature,
      ),
      isNull,
    );

    // 手动失效接口
    ModDirectoryCache.put<List<String>>(
      cacheKey,
      value: const ['alpha-v3'],
      signature: snapshot3.signature,
    );
    ModDirectoryCache.invalidate(cacheKey);
    expect(
      ModDirectoryCache.get<List<String>>(
        cacheKey,
        signature: snapshot3.signature,
      ),
      isNull,
    );
  });

  test('TTL 过期自动失效', () async {
    var fakeNow = DateTime(2026, 12, 3, 12, 0, 0);
    ModDirectoryCache.clock = () => fakeNow;

    final dirPaths = [modsDirPath];
    final cacheKey = ModDirectoryCache.buildKey(dirPaths);
    final snapshot = ModDirectoryCache.computeSnapshotSync(dirPaths);

    ModDirectoryCache.put<String>(
      cacheKey,
      value: 'cached-mods',
      signature: snapshot.signature,
    );
    expect(
      ModDirectoryCache.get<String>(
        cacheKey,
        signature: snapshot.signature,
        ttl: const Duration(minutes: 2),
      ),
      'cached-mods',
    );

    // 推进时间超过 TTL
    fakeNow = fakeNow.add(const Duration(minutes: 2, seconds: 1));
    expect(
      ModDirectoryCache.get<String>(
        cacheKey,
        signature: snapshot.signature,
        ttl: const Duration(minutes: 2),
      ),
      isNull,
    );
  });

  test('Directory.watch 真实增删文件触发防抖回调，忽略非模组文件', () async {
    var triggerCount = 0;
    final watcher = ModDirectoryWatcher(
      modsDirPaths: [copperModsDirPath, modsDirPath],
      settingsFilePath: settingsFilePath,
      debounceDuration: const Duration(milliseconds: 120),
      onChanged: () => triggerCount++,
    )..start();
    addTearDown(watcher.dispose);

    expect(watcher.watchedDirectoryCount, 3);

    // 写入无关文件不应触发
    File(p.join(modsDirPath, 'notes.txt')).writeAsStringSync('hello');
    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(triggerCount, 0);

    // 短时间连续增删改 mod 文件，应防抖合并为 1 次回调
    final jarFile = File(p.join(modsDirPath, 'gamma.jar'))
      ..writeAsBytesSync([1, 2, 3]);
    File(p.join(copperModsDirPath, 'delta.zip')).writeAsBytesSync([4, 5]);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(triggerCount, 1);

    // 删除文件再触发一次
    jarFile.deleteSync();
    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(triggerCount, 2);
  });

  test('suppressFor 与 runSuppressed 拦截内部写操作', () async {
    var triggerCount = 0;
    final watcher = ModDirectoryWatcher(
      modsDirPaths: [modsDirPath],
      settingsFilePath: settingsFilePath,
      debounceDuration: const Duration(milliseconds: 80),
      onChanged: () => triggerCount++,
    )..start();
    addTearDown(watcher.dispose);

    watcher.suppressFor(const Duration(milliseconds: 350));
    File(p.join(modsDirPath, 'internal.jar')).writeAsBytesSync([1, 2, 3]);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(triggerCount, 0);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    await watcher.runSuppressed(() async {
      File(p.join(modsDirPath, 'internal.jar'))
          .renameSync(p.join(modsDirPath, 'internal.jar.disable'));
    }, tailWindow: const Duration(milliseconds: 250));
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(triggerCount, 0);
  });

  test('目录尚不存在时不崩溃，且 dispose 彻底取消监听与定时器无泄漏', () async {
    final missingDirPath = p.join(tempRootDir.path, 'missing_mods');
    var triggerCount = 0;
    final watcher = ModDirectoryWatcher(
      modsDirPaths: [missingDirPath, modsDirPath],
      debounceDuration: const Duration(milliseconds: 120),
      onChanged: () => triggerCount++,
    )..start();

    expect(watcher.watchedDirectoryCount, 1);

    // 写入文件后立刻 dispose，防抖定时器应被取消且不再触发回调
    File(p.join(modsDirPath, 'epsilon.jar')).writeAsBytesSync([7, 8, 9]);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    watcher.dispose();
    expect(watcher.isDisposed, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(triggerCount, 0);
  });
}
