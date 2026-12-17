import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_sources.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 文件级差量：upload 只建 manifest 快照、restore 按 blob 落地
void main() {
  late FakeMdtbbsServer server;
  late Directory root;
  late Mindustry version;
  const account = 'test-account';

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    root = Directory.systemTemp.createTempSync('cloud_delta_service');
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = account;
    version = fixtureVersion(root);
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    CloudSaveService.directoryOverride = null;
    CloudSaveService.accountOverride = null;
    await server.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String profile() => CloudSaveService.profileIdOf(version);

  void writeBinding(String slotId) {
    final store = CloudBindingStore()
      ..putState(
        account,
        profile(),
        CloudSyncState(
          slotId: slotId,
          cloudSignature: cloudSignatureForSlot(slotId),
          profileKind: 'instance',
          boundTag: version.tag,
          baseline: true,
        ),
      )
      ..setOwner(profile(), account);
    store.save(p.join(root.path, CloudSaveService.bindingFileName));
  }

  void serveSlot(String slotId) {
    server.reply(
      'GET',
      '/game-saves/$slotId',
      FakeResponse.ok({'id': slotId, 'name': 'DESKTOP-1 · v160.5'}),
    );
  }

  void serveManifestQuota() {
    server.reply(
      'GET',
      '/game-saves/quota',
      FakeResponse.ok({
        'used_bytes': 0,
        'limit_bytes': 200 * 1024 * 1024,
        'max_file_size_bytes': 50 * 1024 * 1024,
        'logical_bytes': 0,
        'formats': ['zip', 'manifest'],
        'manifest_limits': {'max_files': 5000, 'max_manifest_bytes': 1048576},
      }),
    );
  }

  test('manifest 上传：已有 blob 不重传，只建快照', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-obelisk-enabled': true,
    });
    writeBinding('slot-1');
    serveSlot('slot-1');
    serveManifestQuota();
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = request.json['sha256'] as List;
      return FakeResponse.ok({'exists': hashes, 'missing': <Object>[]});
    });
    Map<String, dynamic>? snapshotBody;
    server.on('POST', '/game-saves/slot-1/snapshots', (request) {
      snapshotBody = request.json;
      return FakeResponse.ok({
        'id': 'snap-manifest',
        'format': 'manifest',
        'file_count': 2,
      });
    });

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.snapshot?.format, 'manifest');
    expect(result.archiveBytes, 0, reason: '所有 blob 都已有，不需要传字节');
    expect(server.requestsTo('/game-saves/blobs'), isEmpty);
    expect(snapshotBody?['manifest']['files'], hasLength(2));
    expect(
      CloudSaveService.localState(version)?.snapshotId,
      'snap-manifest',
    );
  });

  test('manifest 上传后的基线要与本机清单逐项一致', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-obelisk-enabled': true,
    });
    // 官方模组：默认不随包带字节，基线里也必须占一条，否则状态永远「本机变了」
    writeModFile(p.join(version.dataPath, 'mods', 'obelisk.jar'), 'Obelisk', '1.0');
    writeBinding('slot-1');
    serveSlot('slot-1');
    serveManifestQuota();
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = request.json['sha256'] as List;
      return FakeResponse.ok({'exists': hashes, 'missing': <Object>[]});
    });
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots',
      FakeResponse.ok({'id': 'snap-baseline', 'format': 'manifest'}),
    );

    await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    final scan = await CloudManifest.scan(
      version: version,
      deviceName: 'DESKTOP-1',
    );
    final baseline = CloudSaveService.localState(version)?.files;
    expect(baseline, isNotNull);
    expect(baseline, scan.fileHashes);
    expect(
      baseline!.keys.any((key) => key.startsWith('mods/')),
      isTrue,
      reason: '不随包带字节的模组也要进基线',
    );
  });

  test('恢复前先对账：绑定指向别的槽位就中止', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeBinding('slot-other');
    serveSlot('slot-1');

    await expectLater(
      CloudSaveService.restore(
        accessToken: 'at',
        version: version,
        slotId: 'slot-1',
        snapshotId: 'snap-1',
      ),
      throwsA(
        isA<MdtbbsException>().having(
          (error) => error.message,
          'message',
          contains('不是同一个槽位'),
        ),
      ),
    );
    expect(
      server.requestsTo('/game-saves/slot-1/snapshots/snap-1/manifest'),
      isEmpty,
      reason: '对账在联网之前，一个请求都不该发',
    );
  });

  test('同一份内容的两次上传复用同一个幂等键', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeBinding('slot-1');
    serveSlot('slot-1');
    serveManifestQuota();
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = request.json['sha256'] as List;
      return FakeResponse.ok({'exists': hashes, 'missing': <Object>[]});
    });
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots',
      FakeResponse.ok({'id': 'snap-idem', 'format': 'manifest'}),
    );

    await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );
    await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    final keys = [
      for (final request in server.requestsTo('/game-saves/slot-1/snapshots'))
        request.header('idempotency-key'),
    ];
    expect(keys, hasLength(2));
    expect(keys.first, isNotNull);
    expect(
      keys.first,
      keys.last,
      reason: '内容没变就该复用同一个 key，超时重试才能拿到第一次的结果',
    );
  });

  test('能按链接装的私有模组不带字节，并把下载地址放进快照', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeModFile(
      p.join(version.dataPath, 'mods', 'legacy.jar'),
      'Legacy',
      '1.0',
    );
    writeBinding('slot-1');
    serveSlot('slot-1');
    serveManifestQuota();
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = request.json['sha256'] as List;
      return FakeResponse.ok({'exists': hashes, 'missing': <Object>[]});
    });
    Map<String, dynamic>? snapshotBody;
    server.on('POST', '/game-saves/slot-1/snapshots', (request) {
      snapshotBody = request.json;
      return FakeResponse.ok({'id': 'snap-link', 'format': 'manifest'});
    });
    CloudSaveService.debugClassifySourcesOverride = ({required mods}) async =>
        const CloudModSources([
          CloudModSource(
            internalName: 'legacy',
            url: 'https://github.com/a/b/releases/download/v1.0/legacy.jar',
            repo: 'a/b',
            version: '1.0',
            fileName: 'legacy.jar',
            hasJava: true,
          ),
        ]);
    addTearDown(() => CloudSaveService.debugClassifySourcesOverride = null);

    await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
      // 极端口径：所有模组都「该带字节」；能按链接装的仍然要被排除
      includeBytesWhen: (mod) => true,
    );

    final modSha = sha256OfFile(
      p.join(version.dataPath, 'mods', 'legacy.jar'),
    );
    final checked = server
        .requestsTo('/game-saves/blobs/check')
        .last
        .json['sha256'] as List;
    expect(
      checked,
      isNot(contains(modSha)),
      reason: '能按链接装回来的模组不该占云端配额',
    );

    final files =
        ((snapshotBody!['manifest'] as Map)['files'] as List)
            .cast<Map<String, dynamic>>();
    expect(
      [for (final file in files) file['path']],
      contains(CloudModSources.fileName),
      reason: '下载地址要跟着快照走，换设备恢复才知道去哪下',
    );
  });

  test('强关留下的临时包与标记：下次启动清掉旧的、留新的', () async {
    final temp = Directory(CloudSaveService.tempDirPath)
      ..createSync(recursive: true);
    final stale = File(p.join(temp.path, 'cloud-upload-1.zip'))
      ..writeAsBytesSync([1, 2, 3]);
    stale.setLastModifiedSync(
      DateTime.now().subtract(const Duration(hours: 2)),
    );
    final fresh = File(p.join(temp.path, 'cloud-upload-2.zip'))
      ..writeAsBytesSync([4]);
    final marker = File(CloudSaveService.uploadMarkerPath)
      ..createSync(recursive: true)
      ..writeAsStringSync('{"format":"copper-upload-pending-v1"}');

    CloudSaveService.cleanupUploadLeftovers();

    expect(stale.existsSync(), isFalse, reason: '一小时前的临时包要清掉');
    expect(fresh.existsSync(), isTrue, reason: '正在传的那份不能动');
    expect(marker.existsSync(), isFalse, reason: '标记只提示一次');
  });

  test('云端说缺 blob（SAVE_BLOB_MISSING）：补传后重试建快照', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    writeBinding('slot-1');
    serveSlot('slot-1');
    serveManifestQuota();
    final fileSha = sha256OfFile(
      p.join(version.dataPath, 'saves', '0.msav'),
    );
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = request.json['sha256'] as List;
      return FakeResponse.ok({'exists': hashes, 'missing': <Object>[]});
    });
    var snapshotCalls = 0;
    server.on('POST', '/game-saves/slot-1/snapshots', (request) {
      snapshotCalls++;
      if (snapshotCalls == 1) {
        return FakeResponse.error(
          409,
          'SAVE_BLOB_MISSING',
          details: [
            {
              'missing': [fileSha],
            },
          ],
        );
      }
      return FakeResponse.ok({'id': 'snap-fixed', 'format': 'manifest'});
    });
    server.reply(
      'POST',
      '/game-saves/blobs',
      FakeResponse.ok({
        'upload_id': 'blob-1',
        'upload': {
          'url': '/api/v1/game-saves/blobs/uploads/blob-1/file',
          'headers': <String, String>{},
        },
      }),
    );
    server.reply(
      'PUT',
      '/game-saves/blobs/uploads/blob-1/file',
      FakeResponse.ok(null),
    );

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.snapshot?.id, 'snap-fixed');
    expect(snapshotCalls, 2, reason: '补传之后要重试一次建快照');
    expect(
      server.requestsTo('/game-saves/blobs/uploads/blob-1/file'),
      hasLength(1),
    );
  });

  test('manifest 恢复：按清单下载变化文件并覆盖本机', () async {
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-obelisk-enabled': false,
    });
    final source = Directory.systemTemp.createTempSync('cloud_delta_source');
    addTearDown(() {
      if (source.existsSync()) source.deleteSync(recursive: true);
    });
    writeSettingsBin(p.join(source.path, 'settings.bin'), {
      'mod-obelisk-enabled': true,
      // 云端把 Legacy 禁用着：恢复后文件名要跟着变，否则装好却没生效
      'mod-legacy-enabled': false,
    });
    final restoredSettings = File(
      p.join(source.path, 'settings.bin'),
    ).readAsBytesSync();
    final restoredSha = sha256OfBytes(restoredSettings);
    final modSource = p.join(source.path, 'legacy.jar');
    writeModFile(modSource, 'Legacy', '1.0');
    final modBytes = File(modSource).readAsBytesSync();
    final modSha = sha256OfBytes(modBytes);
    // 本机已经装着同一个 mod 的旧版本：恢复后要被收掉，不能新旧两版一起加载
    writeModFile(p.join(version.dataPath, 'mods', 'legacy-0.9.jar'), 'Legacy', '0.9');
    final fileBytes = <String, List<int>>{
      restoredSha: restoredSettings,
      modSha: modBytes,
    };
    final filePaths = <String, String>{
      restoredSha: 'settings.bin',
      modSha: 'mods/legacy.jar',
    };
    writeBinding('slot-1');
    serveSlot('slot-1');
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-manifest/manifest',
      FakeResponse.ok({
        'format': 'copper-save-manifest-v1',
        'files': [
          {
            'path': 'settings.bin',
            'size': restoredSettings.length,
            'sha256': restoredSha,
          },
          {
            'path': 'mods/legacy.jar',
            'size': modBytes.length,
            'sha256': modSha,
          },
        ],
        'mods': [
          {
            'id': 'legacy',
            'name': 'Legacy',
            'version': '1.0',
            'sha256': modSha,
          },
          // 没随包带字节的模组：恢复后本机没有，补全链路要能认出来
          {'id': 'not-carried', 'name': 'Not Carried', 'version': '2.0'},
        ],
      }),
    );
    server.on(
      'POST',
      '/game-saves/slot-1/snapshots/snap-manifest/blobs/download',
      (request) {
        final hashes = request.json['sha256'] as List;
        return FakeResponse.ok({
          'downloads': [
            for (final hash in hashes)
              {
                'path': filePaths['$hash'],
                'size': fileBytes['$hash']!.length,
                'sha256': '$hash',
                'download': {
                  'url':
                      '/api/v1/game-saves/slot-1/snapshots/snap-manifest/blobs/$hash/file',
                  'headers': <String, String>{},
                },
              },
          ],
        });
      },
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-manifest/blobs/$restoredSha/file',
      FakeResponse(200, restoredSettings),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-manifest/blobs/$modSha/file',
      FakeResponse(200, modBytes),
    );

    final result = await CloudSaveService.restore(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-manifest',
    );

    expect(result.report.written, isNotEmpty);
    expect(
      File(p.join(version.dataPath, 'settings.bin')).readAsBytesSync(),
      restoredSettings,
    );
    final restoredMod = File(
      p.join(version.dataPath, 'mods', 'legacy.jar.disable'),
    );
    expect(restoredMod.existsSync(), isTrue);
    expect(restoredMod.readAsBytesSync(), modBytes);
    expect(
      File(p.join(version.dataPath, 'mods', 'legacy.jar')).existsSync(),
      isFalse,
    );
    expect(
      File(p.join(version.dataPath, 'mods', 'legacy-0.9.jar')).existsSync(),
      isFalse,
      reason: '同一 mod 的旧版本要收掉',
    );
    final mods = result.report.manifest.mods;
    expect(mods, hasLength(2));
    final carried = mods.firstWhere((mod) => mod.internalName == 'legacy');
    expect(carried.fileName, 'legacy.jar');
    expect(carried.includeBytes, isTrue);
    // 补全链路靠这份清单算缺什么：没随包带的那个要能认出来
    final gap = computeRestoreGap(
      dataPath: version.dataPath,
      manifest: result.report.manifest,
      installedGameTags: const [],
    );
    expect(gap.missingMods, hasLength(1));
    expect(gap.missingMods.single.internalName, 'not-carried');
    expect(
      File(p.join(version.dataPath, 'saves', '0.msav')).existsSync(),
      isFalse,
    );
    expect(CloudSaveService.localState(version)?.snapshotId, 'snap-manifest');

    // 恢复后的基线要等于本机重扫结果，否则状态一直显示「本机已改」
    final scan = await CloudManifest.scan(
      version: version,
      deviceName: 'DESKTOP-1',
    );
    expect(CloudSaveService.localState(version)?.files, scan.fileHashes);
  });

  test('manifest 恢复：小文件并发、大文件串行，进度按总量聚合', () async {
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {'k': 'v'});
    writeBinding('slot-1');
    serveSlot('slot-1');

    // 三个小文件（地图 / 蓝图 / 预览图）+ 一个大存档
    final smalls = <String, List<int>>{
      'maps/arena.msav': utf8.encode('地图内容'),
      'schematics/core.msch': utf8.encode('蓝图内容'),
      'previews/arena.png': utf8.encode('预览内容'),
    };
    final large = List<int>.filled(4 * 1024 * 1024 + 1, 7);
    final files = <String, List<int>>{
      for (final entry in smalls.entries) entry.key: entry.value,
      'saves/0.msav': large,
    };
    final shaByPath = {
      for (final entry in files.entries) entry.key: sha256OfBytes(entry.value),
    };
    final totalBytes = files.values.fold(0, (sum, bytes) => sum + bytes.length);

    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-big/manifest',
      FakeResponse.ok({
        'format': 'copper-save-manifest-v1',
        'files': [
          for (final entry in files.entries)
            {
              'path': entry.key,
              'size': entry.value.length,
              'sha256': shaByPath[entry.key],
            },
        ],
      }),
    );
    final shaToPath = {
      for (final entry in shaByPath.entries) entry.value: entry.key,
    };
    server.on(
      'POST',
      '/game-saves/slot-1/snapshots/snap-big/blobs/download',
      (request) {
        final hashes = request.json['sha256'] as List;
        return FakeResponse.ok({
          'downloads': [
            for (final hash in hashes)
              {
                'path': shaToPath['$hash'],
                'size': files[shaToPath['$hash']]!.length,
                'sha256': '$hash',
                'download': {
                  'url':
                      '/api/v1/game-saves/slot-1/snapshots/snap-big/blobs/$hash/file',
                  'headers': <String, String>{},
                },
              },
          ],
        });
      },
    );
    for (final entry in shaByPath.entries) {
      server.reply(
        'GET',
        '/game-saves/slot-1/snapshots/snap-big/blobs/${entry.value}/file',
        FakeResponse(200, files[entry.key]!),
      );
    }

    final states = <HttpDownloadState>[];
    final result = await CloudSaveService.restore(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-big',
      onProgress: states.add,
    );

    expect(result.report.written, hasLength(files.length));
    for (final entry in files.entries) {
      expect(
        File(
          p.joinAll([version.dataPath, ...p.posix.split(entry.key)]),
        ).lengthSync(),
        entry.value.length,
      );
    }
    expect(states, isNotEmpty);
    expect(
      states.every((state) => state.downloaded <= state.total),
      isTrue,
      reason: '聚合进度不能超过总量',
    );
    expect(states.last.total, totalBytes);
    expect(states.last.downloaded, totalBytes);
    expect(states.last.progress, 1.0);

    // 小文件先并发跑完，大文件最后才下（HEAD 探测不算）
    final largeSha = shaByPath['saves/0.msav']!;
    final blobRequests = [
      for (final request in server.requests)
        if (request.method == 'GET' &&
            request.path.contains('/blobs/') &&
            request.path.endsWith('/file'))
          request,
    ];
    expect(
      blobRequests.map((request) => request.path).toList(),
      hasLength(files.length),
    );
    expect(blobRequests.last.path, contains(largeSha));
  });

  test('小文件判定：4 MiB 及以下算小文件', () {
    expect(CloudSaveService.isSmallCloudFile(size: 1024), isTrue);
    expect(
      CloudSaveService.isSmallCloudFile(size: 4 * 1024 * 1024),
      isTrue,
    );
    expect(
      CloudSaveService.isSmallCloudFile(size: 4 * 1024 * 1024 + 1),
      isFalse,
    );
    expect(CloudSaveService.isSmallCloudFile(size: 0), isFalse);
  });
}
