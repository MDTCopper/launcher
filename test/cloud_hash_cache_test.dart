import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 清单哈希缓存：按 `(大小, 修改时间)` 复用 sha256，且不许把结果算错
void main() {
  late Directory root;
  late String cachePath;

  setUp(() {
    root = Directory.systemTemp.createTempSync('hash_cache');
    cachePath = p.join(root.path, 'cloud-manifest-cache.json');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  File writeFile(String name, String content) => File(p.join(root.path, name))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('同一个文件问两次：第二次命中，哈希一致', () {
    final file = writeFile('a.msav', '存档字节');
    final cache = CloudHashCache.load(cachePath);

    final first = cache.hashOf(file.path);
    final second = cache.hashOf(file.path);

    expect(second, first);
    expect(first, sha256OfFile(file.path), reason: '缓存值必须与真算的一致');
    expect(cache.misses, 1);
    expect(cache.hits, 1);
  });

  test('内容变了（大小不同）：重算并给出新哈希', () {
    final file = writeFile('a.msav', '第一版');
    final cache = CloudHashCache.load(cachePath);
    final before = cache.hashOf(file.path);

    file.writeAsStringSync('第二版更长一些');
    final after = cache.hashOf(file.path);

    expect(after, isNot(before));
    expect(after, sha256OfFile(file.path));
    expect(cache.misses, 2);
  });

  test('大小一样但修改时间变了：照样重算（宁可多算也不给旧哈希）', () {
    final file = writeFile('a.msav', 'AAAA');
    final cache = CloudHashCache.load(cachePath);
    final before = cache.hashOf(file.path);

    file.writeAsStringSync('BBBB');
    file.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 5)));
    final after = cache.hashOf(file.path);

    expect(after, sha256OfFile(file.path));
    expect(after, isNot(before), reason: '同长度换成不同内容必须算出来');
    expect(cache.misses, 2);
  });

  test('存了再读：跨一次载入仍然复用（这就是它省时间的地方）', () {
    final file = writeFile('a.msav', '存档字节');
    final first = CloudHashCache.load(cachePath);
    final sha = first.hashOf(file.path);
    first.save();

    final second = CloudHashCache.load(cachePath);
    expect(second.hashOf(file.path), sha);
    expect(second.hits, 1, reason: '第二次载入应当直接命中');
    expect(second.misses, 0);
    expect(File(cachePath).existsSync(), isTrue);
  });

  test('本次没扫到的条目不会写回去（删掉的文件不占位）', () {
    final keep = writeFile('keep.msav', '留着');
    final gone = writeFile('gone.msav', '一会儿就删');

    final first = CloudHashCache.load(cachePath);
    first.hashOf(keep.path);
    first.hashOf(gone.path);
    first.save();

    gone.deleteSync();
    final second = CloudHashCache.load(cachePath);
    second.hashOf(keep.path);
    second.save();

    final entries =
        (jsonDecode(File(cachePath).readAsStringSync())
                as Map<String, dynamic>)['entries']
            as Map<String, dynamic>;
    expect(entries.keys.any((key) => key.endsWith('keep.msav')), isTrue);
    expect(entries.keys.any((key) => key.endsWith('gone.msav')), isFalse);
  });

  test('缓存文件坏掉 / 不是 JSON：当没有缓存，不抛', () {
    final file = writeFile('a.msav', '存档字节');

    File(cachePath).writeAsStringSync('{ 这不是 JSON');
    expect(
      CloudHashCache.load(cachePath).hashOf(file.path),
      sha256OfFile(file.path),
    );

    File(cachePath).writeAsStringSync(jsonEncode({'entries': '不是对象'}));
    expect(CloudHashCache.load(cachePath).hits, 0);
  });

  test('scan 用缓存与不用缓存给出同一份清单', () async {
    final version = fixtureVersion(root);
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeModFile(
      p.join(version.dataPath, 'mods', 'obelisk.jar'),
      'Obelisk',
      '0.9.3',
    );
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-obelisk-enabled': false,
    });

    final plain = await CloudManifest.scan(
      version: version,
      deviceName: 'probe',
    );

    final cache = CloudHashCache.load(cachePath);
    final cached = await CloudManifest.scan(
      version: version,
      deviceName: 'probe',
      cache: cache,
    );
    cache.save();
    // 再来一次：这次全部命中缓存，结果必须与第一次逐项相同
    final warm = await CloudManifest.scan(
      version: version,
      deviceName: 'probe',
      cache: CloudHashCache.load(cachePath),
    );

    for (final manifest in [cached, warm]) {
      expect(
        manifest.includedFiles.map((file) => '${file.name}:${file.sha256}'),
        plain.includedFiles.map((file) => '${file.name}:${file.sha256}'),
      );
      expect(
        manifest.mods.map((mod) => '${mod.fileName}:${mod.sha256}'),
        plain.mods.map((mod) => '${mod.fileName}:${mod.sha256}'),
      );
    }
  });

  test('sha256OfFile 逐块算与整份读一致（跨多个 64KB 块）', () {
    // 200KB 的伪随机内容（不用随机源，保证用例稳定）
    final bytes = List<int>.generate(
      200 * 1024,
      (index) => (index * 31 + 7) % 256,
    );
    final file = File(p.join(root.path, 'big.bin'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);

    expect(sha256OfFile(file.path), sha256OfBytes(bytes));

    final empty = writeFile('empty.bin', '');
    expect(sha256OfFile(empty.path), sha256OfBytes(const []));
  });
}
