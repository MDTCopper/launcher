import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/cloud_pull_task.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 云存档「文件级差量」全链路：上传 / 拉取 / 缺模组 / 整包兼容
///
/// 全部走本机 [FakeMdtbbsServer]，不联网；数据都是真 `.msav`、真 `settings.bin`、
/// 真 zip，因此扫描 / 哈希 / 解包链路是真的在跑。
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
    root = Directory.systemTemp.createTempSync('cloud_delta_e2e');
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = account;
    version = fixtureVersion(root);
    // 「从云拉取」要按本机 profile / 发布号找到已装版本：把配置里的版本表铺好
    config = AppConfig(
      version: 'test',
      versionOptions: VersionOptions(
        selectedVersionId: null,
        versionFolds: [
          VersionFold(tag: '测试分类', path: root.path, versions: [version]),
        ],
      ),
    );
  });

  tearDown(() async {
    MdtbbsClient.resetCsrfToken();
    MdtbbsConfig.resetEndpoints();
    CloudSaveService.directoryOverride = null;
    CloudSaveService.accountOverride = null;
    config = AppConfig(version: 'test');
    await server.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String profile() => CloudSaveService.profileIdOf(version);

  /// 造一条本机绑定（上传 / 拉取都靠它复用同一槽位，而不是去装游戏）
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

  /// 造一份 `settings.bin` 字节（先落临时文件再读回来）
  Uint8List settingsBytes(Map<String, Object?> values) {
    final scratch = Directory.systemTemp.createTempSync('cloud_delta_settings');
    addTearDown(() {
      if (scratch.existsSync()) scratch.deleteSync(recursive: true);
    });
    final path = p.join(scratch.path, 'settings.bin');
    writeSettingsBin(path, values);
    return File(path).readAsBytesSync();
  }

  /// 服务端配额：支持 manifest 快照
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

  /// 把 manifest 里缺失 blob 的下载地址与文件内容铺好
  void serveBlobDownloads({
    required String slotId,
    required String snapshotId,
    required Map<String, List<int>> bytesBySha,
    required Map<String, String> pathBySha,
  }) {
    server.on(
      'POST',
      '/game-saves/$slotId/snapshots/$snapshotId/blobs/download',
      (request) {
        final hashes = (request.json['sha256'] as List).cast<String>();
        return FakeResponse.ok({
          'downloads': [
            for (final hash in hashes)
              {
                'path': pathBySha[hash],
                'size': bytesBySha[hash]!.length,
                'sha256': hash,
                'download': {
                  'url':
                      '/api/v1/game-saves/$slotId/snapshots/$snapshotId/blobs/$hash/file',
                  'headers': <String, String>{},
                },
              },
          ],
        });
      },
    );
    bytesBySha.forEach((hash, bytes) {
      server.reply(
        'GET',
        '/game-saves/$slotId/snapshots/$snapshotId/blobs/$hash/file',
        FakeResponse(200, bytes),
      );
    });
  }

  test('manifest 上传：只传缺失 blob，快照里的 files 与本地相对路径一致', () async {
    // 本地两份文件：一份服务端已有、一份要传
    final msavPath = p.join(version.dataPath, 'saves', '0.msav');
    writeMsavFile(msavPath, msavMeta(mapname: '上传用图'));
    final settingsPath = p.join(version.dataPath, 'settings.bin');
    writeSettingsBin(settingsPath, {'mod-obelisk-enabled': true});
    final msavBytes = File(msavPath).readAsBytesSync();
    final settingsFile = File(settingsPath);
    final msavSha = sha256OfFile(msavPath);
    final settingsSha = sha256OfFile(settingsPath);

    writeBinding('slot-1');
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({'id': 'slot-1', 'name': 'DESKTOP-1 · v160.5'}),
    );
    serveManifestQuota();
    server.on('POST', '/game-saves/blobs/check', (request) {
      final hashes = (request.json['sha256'] as List).cast<String>();
      // 存档缺、settings 已有：只该给缺的那份开上传会话
      return FakeResponse.ok({
        'exists': [
          for (final hash in hashes)
            if (hash == settingsSha) hash,
        ],
        'missing': [
          for (final hash in hashes)
            if (hash != settingsSha) hash,
        ],
      });
    });
    server.reply(
      'POST',
      '/game-saves/blobs',
      FakeResponse.ok({
        'upload_id': 'blob-up-1',
        'upload': {
          'method': 'PUT',
          'url': '/api/v1/game-saves/blobs/uploads/blob-up-1/file',
          'headers': <String, String>{},
        },
      }),
    );
    server.reply(
      'PUT',
      '/game-saves/blobs/uploads/blob-up-1/file',
      FakeResponse.ok(null),
    );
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
    expect(result.archiveBytes, msavBytes.length, reason: '只传了缺的那一份字节');

    // 只对缺失 blob 发 POST /game-saves/blobs（已有的一份不重传）
    final blobSessions = server.requestsTo('/game-saves/blobs');
    expect(blobSessions, hasLength(1));
    expect(blobSessions.single.json, {
      'sha256': msavSha,
      'size': msavBytes.length,
    });
    final uploaded = server
        .requestsTo('/game-saves/blobs/uploads/blob-up-1/file')
        .single
        .bodyBytes;
    expect(uploaded, msavBytes, reason: '上传的就是本地那份字节');

    // 快照请求体里的清单必须与本地文件对得上（含嵌套相对路径）
    final files = ((snapshotBody?['manifest'] as Map)['files'] as List)
        .cast<Map<String, dynamic>>();
    expect(files.map((file) => file['path']).toList(), [
      'saves/0.msav',
      'settings.bin',
    ]);
    expect(files[0]['sha256'], msavSha);
    expect(files[0]['size'], msavBytes.length);
    expect(files[1]['sha256'], settingsSha);
    expect(files[1]['size'], settingsFile.lengthSync());

    expect(
      CloudSaveService.localState(version)?.snapshotId,
      'snap-manifest',
      reason: '上传完要记下同步到哪个快照',
    );
  });

  test('CloudPullTask 全链路：清单差量拉取落地，并把绑定写回 cloud_slots.json', () async {
    // 本机先有一份旧存档：恢复是覆盖式的，备份也要有东西可打
    writeMsavFile(
      p.join(version.dataPath, 'saves', '9.msav'),
      msavMeta(mapname: '本机旧挡'),
    );

    // 云端的两个文件 + 一个随包带字节的模组
    final cloudMsav = buildMsav(msavMeta(mapname: '云上的图'));
    final cloudSettings = settingsBytes({'mod-legacy-enabled': true});
    final cloudMod = Uint8List.fromList([9, 8, 7, 6]);
    final msavSha = sha256OfBytes(cloudMsav);
    final settingsSha = sha256OfBytes(cloudSettings);
    final modSha = sha256OfBytes(cloudMod);
    final bytesBySha = <String, List<int>>{
      msavSha: cloudMsav,
      settingsSha: cloudSettings,
      modSha: cloudMod,
    };
    final pathBySha = <String, String>{
      msavSha: 'saves/0.msav',
      settingsSha: 'settings.bin',
      modSha: 'mods/legacy.jar',
    };

    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({
        'id': 'slot-1',
        'name': 'DESKTOP-1 · v160.5',
        'current_snapshot': {'id': 'snap-manifest'},
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-manifest/manifest',
      FakeResponse.ok({
        'format': 'copper-save-manifest-v1',
        'files': [
          {'path': 'saves/0.msav', 'size': cloudMsav.length, 'sha256': msavSha},
          {
            'path': 'settings.bin',
            'size': cloudSettings.length,
            'sha256': settingsSha,
          },
          {
            'path': 'mods/legacy.jar',
            'size': cloudMod.length,
            'sha256': modSha,
          },
        ],
        'game': {'version': 'v160.5', 'build': 8},
        'mods': [
          {
            'id': 'legacy',
            'name': 'Legacy',
            'version': '1.0',
            'sha256': modSha,
          },
        ],
      }),
    );
    serveBlobDownloads(
      slotId: 'slot-1',
      snapshotId: 'snap-manifest',
      bytesBySha: bytesBySha,
      pathBySha: pathBySha,
    );

    // 绑定先铺好：拉取才知道该恢复进哪个本机版本
    writeBinding('slot-1');
    final slot = CloudSaveSlot(
      id: 'slot-1',
      name: 'DESKTOP-1 · v160.5',
      currentSnapshot: const CloudSaveSnapshot(id: 'snap-manifest'),
    );
    final task = CloudPullTask(accessToken: 'at', slot: slot);

    await task.startAsync();

    expect(task.status, TaskStatus.completed, reason: task.result ?? '');
    expect(task.result, contains('已拉取'));
    expect(task.missingMods, isEmpty);

    // 数据落地：内容与云端逐字节一致
    final landedSave = File(p.join(version.dataPath, 'saves', '0.msav'));
    expect(landedSave.existsSync(), isTrue);
    expect(landedSave.readAsBytesSync(), cloudMsav);
    expect(
      File(p.join(version.dataPath, 'settings.bin')).readAsBytesSync(),
      cloudSettings,
    );
    expect(
      File(p.join(version.dataPath, 'mods', 'legacy.jar')).readAsBytesSync(),
      cloudMod,
    );

    // 绑定写回：快照 id 与逐文件 sha256 都记下来了（report.written 在任务里
    // 不对外暴露，这里用它落盘的等价投影来断言「写了哪些文件」）
    final store = CloudBindingStore.load(
      p.join(root.path, CloudSaveService.bindingFileName),
    );
    final state = store.stateOf(account, profile());
    expect(state, isNotNull);
    expect(state!.slotId, 'slot-1');
    expect(state.snapshotId, 'snap-manifest');
    expect(state.files, isNotEmpty);
    expect(state.files.keys, containsAll(['saves/0.msav', 'settings.bin']));
    expect(state.files['saves/0.msav'], msavSha);
    expect(store.ownerOf(profile()), account);
    // 只下变化的文件：一次批取地址就够
    expect(
      server.requestsTo(
        '/game-saves/slot-1/snapshots/snap-manifest/blobs/download',
      ),
      hasLength(1),
    );
  });

  test('缺模组：没随包带字节的 mod 恢复后能算出来，且可一键补全', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '3.msav'), msavMeta());
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-legacy-enabled': true,
    });

    final cloudSettings = settingsBytes({'mod-legacy-enabled': false});
    final cloudMod = Uint8List.fromList([4, 5, 6, 7]);
    final settingsSha = sha256OfBytes(cloudSettings);
    final modSha = sha256OfBytes(cloudMod);
    final bytesBySha = <String, List<int>>{
      settingsSha: cloudSettings,
      modSha: cloudMod,
    };
    final pathBySha = <String, String>{
      settingsSha: 'settings.bin',
      modSha: 'mods/legacy.jar',
    };

    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-manifest/manifest',
      FakeResponse.ok({
        'format': 'copper-save-manifest-v1',
        'files': [
          {
            'path': 'settings.bin',
            'size': cloudSettings.length,
            'sha256': settingsSha,
          },
          {
            'path': 'mods/legacy.jar',
            'size': cloudMod.length,
            'sha256': modSha,
          },
        ],
        'game': {'version': 'v160.5', 'build': 8},
        'mods': [
          {
            'id': 'legacy',
            'name': 'Legacy',
            'version': '1.0',
            'sha256': modSha,
          },
          // 没随包带字节：恢复后本机不会有它，补全链路要能认出来
          {'id': 'not-carried', 'name': 'Not Carried', 'version': '2.0'},
        ],
      }),
    );
    serveBlobDownloads(
      slotId: 'slot-1',
      snapshotId: 'snap-manifest',
      bytesBySha: bytesBySha,
      pathBySha: pathBySha,
    );

    final result = await CloudSaveService.restore(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-manifest',
    );

    expect(result.report.written, isNotEmpty);
    expect(result.report.rejected, isEmpty);
    expect(
      File(p.join(version.dataPath, 'settings.bin')).readAsBytesSync(),
      cloudSettings,
    );
    // 云端把 legacy 禁用着：恢复后文件名要跟着变（装了但没生效等于没装）
    final disabledMod = File(
      p.join(version.dataPath, 'mods', 'legacy.jar.disable'),
    );
    expect(disabledMod.existsSync(), isTrue);
    expect(disabledMod.readAsBytesSync(), cloudMod);

    final gap = computeRestoreGap(
      dataPath: version.dataPath,
      manifest: result.report.manifest,
      // 本机装着这次要恢复的版本（tag + 发布号都算）
      installedGameTags: [version.tag, version.release],
    );
    expect(gap.missingGame, isNull, reason: '本机有这次要恢复的版本');
    expect(gap.missingMods, hasLength(1));
    expect(gap.missingMods.single.internalName, 'not-carried');
    // 能被补全链路接走：字节不在包里，但有内部名可以查官方列表
    expect(gap.downloadableMods, hasLength(1));
    expect(gap.downloadableMods.single.internalName, 'not-carried');
    expect(gap.undownloadableMods, isEmpty);
    expect(describeRestoreGap(gap), contains('缺 1 个模组'));
  });

  test(
    '整包兼容：GET manifest 回 409 SAVE_SNAPSHOT_FORMAT_MISMATCH 时回退 zip',
    () async {
      // 本机先有一份「同名不同内容」的 settings.bin：覆盖语义下它会被顶掉，
      // 而云包里的新版存档是新增文件（report.written 因此非空）
      writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
        'mod-legacy-enabled': true,
      });
      writeMsavFile(
        p.join(version.dataPath, 'saves', '5.msav'),
        msavMeta(mapname: '本机原有'),
      );

      // 用另一份数据目录造一个真整包
      final sourceRoot = Directory.systemTemp.createTempSync('cloud_delta_zip');
      addTearDown(() {
        if (sourceRoot.existsSync()) sourceRoot.deleteSync(recursive: true);
      });
      final source = fixtureVersion(sourceRoot);
      writeMsavFile(
        p.join(source.dataPath, 'saves', '0.msav'),
        msavMeta(mapname: '云上的图'),
      );
      writeSettingsBin(p.join(source.dataPath, 'settings.bin'), {
        'mod-legacy-enabled': false,
      });
      final cloudSettingsBytes = File(
        p.join(source.dataPath, 'settings.bin'),
      ).readAsBytesSync();
      final archivePath = p.join(sourceRoot.path, 'cloud.zip');
      await CloudArchive.export(
        version: source,
        outputPath: archivePath,
        deviceName: 'SOURCE',
      );
      final cloudBytes = File(archivePath).readAsBytesSync();
      final cloudSha = sha256OfBytes(cloudBytes);

      const manifestPath = '/game-saves/slot-1/snapshots/snap-zip/manifest';
      server.reply(
        'GET',
        manifestPath,
        FakeResponse.error(409, 'SAVE_SNAPSHOT_FORMAT_MISMATCH'),
      );
      server.reply(
        'POST',
        '/game-saves/slot-1/snapshots/snap-zip/download',
        FakeResponse.ok({
          'download': {
            'method': 'GET',
            'url': '/api/v1/game-saves/slot-1/snapshots/snap-zip/file',
            'headers': <String, String>{},
            'size': cloudBytes.length,
            'sha256': cloudSha,
            'file_name': 'cloud.zip',
          },
        }),
      );
      server.reply(
        'GET',
        '/game-saves/slot-1/snapshots/snap-zip/file',
        FakeResponse(200, cloudBytes),
      );

      // 读清单的接口对整包快照给 null（界面据此提示「先恢复一次」）
      expect(
        await CloudSaveService.manifestOfSnapshot(
          accessToken: 'at',
          slotId: 'slot-1',
          snapshotId: 'snap-zip',
        ),
        isNull,
      );

      final result = await CloudSaveService.restore(
        accessToken: 'at',
        version: version,
        slotId: 'slot-1',
        snapshotId: 'snap-zip',
      );

      expect(result.report.written, isNotEmpty);
      expect(result.report.rejected, isEmpty);
      final landedPath = p.join(version.dataPath, 'saves', '0.msav');
      expect(result.report.written, contains(landedPath));
      expect(
        (await FileReader.fromPath(landedPath)).meta?['mapname'],
        '云上的图',
        reason: '整包恢复同样要覆盖进目标数据目录',
      );
      final overwrittenSettings = p.join(version.dataPath, 'settings.bin');
      expect(result.report.overwritten, contains(overwrittenSettings));
      expect(
        File(overwrittenSettings).readAsBytesSync(),
        cloudSettingsBytes,
        reason: '同名不同内容的本机文件被云包顶掉',
      );
      expect(File(result.backupPath).existsSync(), isTrue);

      // 确实先试了 manifest（读清单一次 + 恢复自己一次），再走整包下载
      expect(
        server.requestsTo(manifestPath),
        hasLength(2),
        reason: 'manifestOfSnapshot 探过一次，恢复又按 manifest 分支试了一次',
      );
      expect(
        server.requestsTo('/game-saves/slot-1/snapshots/snap-zip/download'),
        hasLength(1),
      );
      // 下载管线会先 HEAD 探大小（本机假服务端不回 Accept-Ranges，退化为单流），
      // 真正的文件内容只该 GET 一次
      final fileGets = [
        for (final request in server.requestsTo(
          '/game-saves/slot-1/snapshots/snap-zip/file',
        ))
          if (request.method == 'GET') request,
      ];
      expect(fileGets, hasLength(1));
    },
  );
}
