import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 本地「上次同步」状态 + 状态判断 + 冲突先比内容
void main() {
  late FakeMdtbbsServer server;
  late Directory root;
  late Mindustry version;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    root = Directory.systemTemp.createTempSync('copper_sync_state');
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = 'test-account';
    version = fixtureVersion(root);
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    CloudSaveService.directoryOverride = null;
    CloudSaveService.accountOverride = null;
    await server.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String bindingPath() => p.join(root.path, CloudSaveService.bindingFileName);

  CloudSaveSlot slotWith(String? snapshotId, {String? sha256}) => CloudSaveSlot(
    id: 'slot-1',
    name: 'DESKTOP-1 · v160.5',
    currentSnapshot: snapshotId == null
        ? null
        : CloudSaveSnapshot(
            id: snapshotId,
            size: 1,
            sha256: sha256 ?? 'a' * 64,
          ),
  );

  group('状态判断（纯函数）', () {
    const hashes = {'saves/0.msav': 'sha-1'};

    test('没有槽位 → noSlot', () {
      expect(
        CloudSaveService.statusOf(slot: null, state: null, localHashes: hashes),
        CloudSyncStatus.noSlot,
      );
    });

    test('本机与上次记录一致、云端 head 也没变 → upToDate', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-1'),
          state: const CloudSyncState(
            slotId: 'slot-1',
            snapshotId: 'snap-1',
            files: hashes,
          ),
          localHashes: hashes,
        ),
        CloudSyncStatus.upToDate,
      );
    });

    test('本机改了、云端没变 → pendingUpload', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-1'),
          state: const CloudSyncState(
            slotId: 'slot-1',
            snapshotId: 'snap-1',
            files: hashes,
          ),
          localHashes: const {'saves/0.msav': 'sha-改了'},
        ),
        CloudSyncStatus.pendingUpload,
      );
    });

    test('本机没动、云端有新的 → pendingDownload', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-2'),
          state: const CloudSyncState(
            slotId: 'slot-1',
            snapshotId: 'snap-1',
            files: hashes,
          ),
          localHashes: hashes,
        ),
        CloudSyncStatus.pendingDownload,
      );
    });

    test('两边都改了 → conflicted', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-2'),
          state: const CloudSyncState(
            slotId: 'slot-1',
            snapshotId: 'snap-1',
            files: hashes,
          ),
          localHashes: const {'saves/0.msav': 'sha-改了'},
        ),
        CloudSyncStatus.conflicted,
      );
    });

    test('多一个 / 少一个文件也算改过', () {
      for (final local in [
        {'saves/0.msav': 'sha-1', 'maps/a.msav': 'sha-2'},
        <String, String>{},
      ]) {
        expect(
          CloudSaveService.statusOf(
            slot: slotWith('snap-1'),
            state: const CloudSyncState(
              slotId: 'slot-1',
              snapshotId: 'snap-1',
              files: hashes,
            ),
            localHashes: local,
          ),
          CloudSyncStatus.pendingUpload,
          reason: '文件集合变了也是「本机改过」',
        );
      }
    });

    test('没有上次记录：本机空目录 + 云端有 head → 可以下载', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-1'),
          state: null,
          localHashes: const {},
        ),
        CloudSyncStatus.pendingDownload,
      );
    });

    test('没有上次记录：本机有存档 + 云端有 head → 让用户选（不当成能覆盖）', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith('snap-1'),
          state: null,
          localHashes: hashes,
        ),
        CloudSyncStatus.conflicted,
      );
    });

    test('槽位建了但一个快照都没有 → 先上传', () {
      expect(
        CloudSaveService.statusOf(
          slot: slotWith(null),
          state: null,
          localHashes: const {},
        ),
        CloudSyncStatus.upToDate,
        reason: '两边都空就算一致',
      );
    });
  });

  group('绑定文件', () {
    test('老形态（v2 值）直接忽略，不做迁移', () {
      File(
        bindingPath(),
      ).writeAsStringSync(jsonEncode({_key(version.dataPath): 'slot-1'}));

      expect(CloudSaveService.localState(version), isNull);
    });

    test('v3 绑定命中：只认本地槽位，不按名字认领', () async {
      final profile = CloudSaveService.profileIdOf(version);
      File(bindingPath()).writeAsStringSync(
        jsonEncode({
          'version': 3,
          'owners': {profile: 'test-account'},
          'accounts': {
            'test-account': {
              'profiles': {
                profile: {
                  'slot_id': 'slot-old',
                  'cloud_signature': 'slot:slot-old',
                  'snapshot_id': 'snap-9',
                  'profile_kind': 'instance',
                  'baseline': true,
                  'files': {'saves/0.msav': 'sha-1'},
                },
              },
            },
          },
        }),
      );

      server.reply(
        'GET',
        '/game-saves/slot-old',
        FakeResponse.ok({
          'id': 'slot-old',
          'name': '改过名的槽位',
          'current_snapshot': {'id': 'snap-9'},
        }),
      );

      final slot = await CloudSaveService.findSlot(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
      );

      expect(slot?.id, 'slot-old');
      expect(server.requestsTo('/game-saves'), isEmpty);
      expect(CloudSaveService.localState(version)?.snapshotId, 'snap-9');
    });
  });

  group('冲突先比内容', () {
    /// 铺好「已有槽位 + 上传会话」两条路；createUpload 由用例自己接管
    void serveUploadBase() {
      final profile = CloudSaveService.profileIdOf(version);
      File(bindingPath()).writeAsStringSync(
        jsonEncode({
          'version': 3,
          'owners': {profile: 'test-account'},
          'accounts': {
            'test-account': {
              'profiles': {
                profile: {
                  'slot_id': 'slot-1',
                  'cloud_signature': 'slot:slot-1',
                  'profile_kind': 'instance',
                  'baseline': true,
                  'files': {'saves/0.msav': 'old-hash'},
                },
              },
            },
          },
        }),
      );
      server.reply(
        'GET',
        '/game-saves',
        FakeResponse.ok({
          'slots': [
            {
              'id': 'slot-1',
              'name': CloudSaveService.slotNameFor(
                deviceName: 'DESKTOP-1',
                game: CloudGameInfo.fromVersion(version),
              ),
              'current_snapshot': {'id': 'snap-head', 'sha256': 'x' * 64},
            },
          ],
        }),
      );
    }

    test('云端 head 与本机这份同哈希：不当冲突，按已同步收尾', () async {
      writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
      serveUploadBase();

      // 服务端说冲突，但 head 的 sha256 正是我们这次要传的那份
      String? declaredSha;
      server.on('POST', '/game-saves/slot-1/uploads', (request) {
        declaredSha = '${request.json['sha256']}';
        return FakeResponse.error(409, 'CONFLICT', message: '云端已更新');
      });
      server.on('GET', '/game-saves/slot-1', (_) {
        return FakeResponse.ok({
          'id': 'slot-1',
          'name': 'DESKTOP-1 · v160.5',
          'current_snapshot': {'id': 'snap-head', 'sha256': declaredSha},
        });
      });

      final result = await CloudSaveService.upload(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
      );

      expect(result.alreadyUpToDate, isTrue);
      expect(result.snapshot?.id, 'snap-head');
      expect(
        server.requestsTo('/game-saves/slot-1/uploads'),
        hasLength(1),
        reason: '比完内容就收手，不该再开第二次上传会话',
      );
      expect(
        CloudSaveService.localState(version)?.snapshotId,
        'snap-head',
        reason: '记下「已经同步到这个快照」，下次状态判断才准',
      );
    });

    test('云端 head 是别的内容：仍然按冲突抛出去，让上层问用户', () async {
      writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
      serveUploadBase();

      server.reply(
        'POST',
        '/game-saves/slot-1/uploads',
        FakeResponse.error(409, 'CONFLICT', message: '云端已更新'),
      );
      server.reply(
        'GET',
        '/game-saves/slot-1',
        FakeResponse.ok({
          'id': 'slot-1',
          'name': 'DESKTOP-1 · v160.5',
          'current_snapshot': {'id': 'snap-head', 'sha256': 'f' * 64},
        }),
      );

      Object? thrown;
      try {
        await CloudSaveService.upload(
          accessToken: 'at',
          version: version,
          deviceName: 'DESKTOP-1',
        );
      } catch (error) {
        thrown = error;
      }

      expect(thrown, isA<CloudSaveConflictException>());
      expect(
        thrown,
        isA<MdtbbsException>(),
        reason: '既有 `on MdtbbsException` 的调用点不用改',
      );
      final conflict = thrown! as CloudSaveConflictException;
      expect(conflict.outcome.status, CloudSyncStatus.conflicted);
      expect(conflict.outcome.remote?.snapshotId, 'snap-head');
      expect(
        conflict.outcome.local.mapName,
        'Ancient Caldera',
        reason: '抛出前刚扫过清单，本机这一侧是现成的',
      );
      expect(CloudSaveService.localState(version)?.snapshotId, isNull);
    });
  });

  group('完整判断：两侧信息', () {
    CloudManifest manifestWith({
      String deviceName = 'DESKTOP-1',
      String sha256 = 'sha-本机',
      String mapName = 'Ancient Caldera',
      int wave = 42,
      int playtime = 7993185,
      int saved = 1759000000000,
    }) => CloudManifest(
      game: CloudGameInfo.fromVersion(version),
      exportedAt: DateTime(2026, 10, 6),
      deviceName: deviceName,
      files: [
        CloudFileEntry(
          category: CloudCategory.save,
          name: '0.msav',
          size: 100,
          sha256: sha256,
          meta: {
            'mapname': mapName,
            'wave': wave,
            'playtime': playtime,
            'saved': saved,
          },
        ),
      ],
    );

    test('本机侧：地图 / 波次 / 时长（meta 是毫秒，给出去是秒）', () {
      final outcome = CloudSaveService.outcomeOf(
        slot: null,
        state: null,
        manifest: manifestWith(),
      );

      expect(outcome.status, CloudSyncStatus.noSlot);
      expect(outcome.slotId, isNull);
      expect(outcome.local.deviceName, 'DESKTOP-1');
      expect(outcome.local.mapName, 'Ancient Caldera');
      expect(outcome.local.wave, 42);
      expect(outcome.local.playtimeSeconds, 7993);
      expect(
        outcome.local.savedAt,
        DateTime.fromMillisecondsSinceEpoch(1759000000000),
      );
      expect(outcome.local.fileCount, 1);
      expect(outcome.local.totalBytes, 100);
      expect(outcome.remote, isNull);
      expect(outcome.changedFiles, isEmpty, reason: '没有上次记录 ⇒ 没有基线，说不出「变了哪些」');
    });

    test('本机侧只认存档：地图再新也不算「本机在玩的那份」', () {
      final manifest = CloudManifest(
        game: CloudGameInfo.fromVersion(version),
        exportedAt: DateTime(2026, 10, 6),
        deviceName: 'DESKTOP-1',
        files: [
          CloudFileEntry(
            category: CloudCategory.save,
            name: '0.msav',
            size: 10,
            sha256: 'sha-存档',
            meta: const {
              'mapname': '我的图',
              'wave': 9,
              'playtime': 2000,
              'saved': 2000,
            },
          ),
          CloudFileEntry(
            category: CloudCategory.map,
            name: 'm.msav',
            size: 10,
            sha256: 'sha-地图',
            meta: const {
              'mapname': '这是一张地图',
              'wave': 1,
              'playtime': 1000,
              'saved': 9999999999999,
            },
          ),
        ],
      );

      final outcome = CloudSaveService.outcomeOf(
        slot: null,
        state: null,
        manifest: manifest,
      );

      expect(outcome.local.mapName, '我的图');
      expect(outcome.local.wave, 9);
    });

    test('meta 读不出来就是 null：别把展示用的占位当数据发出去', () {
      final manifest = CloudManifest(
        game: CloudGameInfo.fromVersion(version),
        exportedAt: DateTime(2026, 10, 6),
        deviceName: 'DESKTOP-1',
        files: [
          CloudFileEntry(
            category: CloudCategory.save,
            name: '0.msav',
            size: 10,
            sha256: 'sha-1',
            meta: const {'wave': 0, 'playtime': 0, 'saved': 0},
          ),
        ],
      );

      final outcome = CloudSaveService.outcomeOf(
        slot: null,
        state: null,
        manifest: manifest,
      );

      expect(outcome.local.mapName, isNull);
      expect(outcome.local.wave, isNull, reason: '波次 0 当作读不出来');
      expect(outcome.local.playtimeSeconds, isNull);
      expect(outcome.local.savedAt, isNull);
    });

    test('云端侧：地图 / 波次 / 设备 / 体积都从 head 来', () {
      final slot = CloudSaveSlot(
        id: 'slot-1',
        name: 'PHONE · v160.5',
        currentSnapshot: CloudSaveSnapshot(
          id: 'snap-2',
          revision: 2,
          size: 1099,
          sha256: 'x' * 64,
          createdAt: DateTime.utc(2026, 10, 6, 10),
          source: const CloudSaveSource(deviceId: 'PHONE'),
          save: const CloudSaveDisplayInfo(
            mapName: '云图',
            wave: 30,
            playtimeSeconds: 600,
          ),
          mods: const CloudSaveModSummary(count: 3),
        ),
      );

      final outcome = CloudSaveService.outcomeOf(
        slot: slot,
        state: const CloudSyncState(
          slotId: 'slot-1',
          snapshotId: 'snap-1',
          files: {'saves/0.msav': 'sha-上次'},
        ),
        manifest: manifestWith(),
      );

      expect(outcome.status, CloudSyncStatus.conflicted);
      expect(outcome.currentSnapshotId, 'snap-2');
      expect(outcome.remote?.snapshotId, 'snap-2');
      expect(outcome.remote?.revision, 2);
      expect(outcome.remote?.deviceName, 'PHONE');
      expect(outcome.remote?.mapName, '云图');
      expect(outcome.remote?.wave, 30);
      expect(outcome.remote?.playtimeSeconds, 600);
      expect(outcome.remote?.createdAt, DateTime.utc(2026, 10, 6, 10));
      expect(outcome.remote?.totalBytes, 1099);
      expect(outcome.remote?.modCount, 3);
      expect(outcome.local.mapName, 'Ancient Caldera', reason: '两侧各说各的');
    });

    test('changedFiles：内容变了与没了的都算，且已排序', () {
      final manifest = CloudManifest(
        game: CloudGameInfo.fromVersion(version),
        exportedAt: DateTime(2026, 10, 6),
        deviceName: 'DESKTOP-1',
        files: [
          CloudFileEntry(
            category: CloudCategory.save,
            name: '0.msav',
            size: 10,
            sha256: 'sha-新',
            meta: const {'mapname': '图', 'wave': 1, 'playtime': 1000},
          ),
          CloudFileEntry(
            category: CloudCategory.map,
            name: 'a.msav',
            size: 10,
            sha256: 'sha-新图',
          ),
        ],
      );

      final outcome = CloudSaveService.outcomeOf(
        slot: null,
        state: const CloudSyncState(
          slotId: 'slot-1',
          snapshotId: 'snap-1',
          files: {'saves/0.msav': 'sha-旧', 'schematics/gone.msch': 'sha-没了'},
        ),
        manifest: manifest,
      );

      expect(outcome.changedFiles, [
        'maps/a.msav',
        'saves/0.msav',
        'schematics/gone.msch',
      ]);
    });

    test('绑定存在但没有逐文件哈希 ⇒ 不算「全改了」，只报没有基线', () {
      // 清掉同步记录后再 _bind 出来的就是这种（有槽位、files 为空）；
      // 以前会把当前每个文件都算成「改了」，冲突弹窗上就出现「改了 190 多个文件」
      final outcome = CloudSaveService.outcomeOf(
        slot: slotWith('snap-1'),
        state: const CloudSyncState(slotId: 'slot-1'),
        manifest: manifestWith(),
      );

      expect(outcome.changedFiles, isEmpty);
      expect(outcome.hasBaseline, isFalse);
    });

    test('有基线时 hasBaseline 为真（界面才敢报「改了 N 个文件」）', () {
      final outcome = CloudSaveService.outcomeOf(
        slot: slotWith('snap-1'),
        state: const CloudSyncState(
          slotId: 'slot-1',
          files: {'saves/0.msav': 'sha-本机'},
        ),
        manifest: manifestWith(),
      );

      expect(outcome.hasBaseline, isTrue);
      expect(outcome.changedFiles, isEmpty, reason: '内容一致 ⇒ 一个都没改');
    });
  });

  test('syncStatus：扫一遍本机后给出状态与槽位', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    final profile = CloudSaveService.profileIdOf(version);
    File(bindingPath()).writeAsStringSync(
      jsonEncode({
        'version': 3,
        'owners': {profile: 'test-account'},
        'accounts': {
          'test-account': {
            'profiles': {
              profile: {
                'slot_id': 'slot-1',
                'cloud_signature': 'slot:slot-1',
                'snapshot_id': 'snap-old',
                'profile_kind': 'instance',
                'baseline': true,
                'files': {'saves/0.msav': 'old-hash'},
              },
            },
          },
        },
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({
        'id': 'slot-1',
        'name': 'DESKTOP-1 · v160.5 · v8 Build 160.5',
        'current_snapshot': {'id': 'snap-1', 'sha256': 'x' * 64},
      }),
    );

    final result = await CloudSaveService.syncStatus(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.slot?.id, 'slot-1');
    expect(result.local.fileCount, 1);
    expect(result.local.mapName, 'Ancient Caldera');
    expect(
      result.status,
      CloudSyncStatus.conflicted,
      reason: '没有上次记录、本机又有存档 ⇒ 让用户选，别替他把一边盖掉',
    );
  });

  group('云存档开关（按数据目录记）', () {
    test('没记过就是没开', () {
      expect(CloudSaveService.isEnabled(version), isFalse);
    });

    test('开 / 关都能落盘，共用同一份数据目录的版本跟着一起变', () async {
      await CloudSaveService.setGlobalEnabled(true);
      await CloudSaveService.setEnabled(version, true);
      expect(CloudSaveService.isEnabled(version), isTrue);
      expect(File(CloudSaveService.enabledPath).existsSync(), isTrue);
      // 同步单元是数据目录：同一份目录的另一个版本（tag 不同、目录相同）同样是开的
      expect(
        CloudSaveService.isEnabled(
          fixtureVersion(root, tag: version.tag, release: version.release),
        ),
        isTrue,
      );

      await CloudSaveService.setEnabled(version, false);
      expect(CloudSaveService.isEnabled(version), isFalse);
    });

    test('换一份数据目录互不影响', () async {
      await CloudSaveService.setGlobalEnabled(true);
      await CloudSaveService.setEnabled(version, true);

      final other = fixtureVersion(
        Directory(p.join(root.path, 'other'))..createSync(recursive: true),
        tag: 'v8 Build 159.7',
        release: 'v159.7',
      );
      expect(CloudSaveService.isEnabled(other), isFalse);
    });

    test('开关文件坏掉时按「都没开」处理，不抛', () {
      File(CloudSaveService.enabledPath)
        ..createSync(recursive: true)
        ..writeAsStringSync('{ 这不是 json');
      expect(CloudSaveService.isEnabled(version), isFalse);
    });
  });
}

/// 与 `CloudSaveService` 内部同一套路径归一（Windows 大小写不敏感）
String _key(String dataPath) {
  final normalized = p.normalize(dataPath);
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}
