import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 云存档编排层：本地云包 ↔ 远端接口，走真数据（真 `.msav`、真 zip）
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
    root = Directory.systemTemp.createTempSync('copper_cloud_service');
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

  /// 把「云端已有一个槽位」这条路铺好
  void serveExistingSlot({
    String slotId = 'slot-1',
    String? currentSnapshotId,
  }) {
    server.reply(
      'GET',
      '/game-saves/$slotId',
      FakeResponse.ok({
        'id': slotId,
        'name': 'DESKTOP-1 · v160.5',
        if (currentSnapshotId != null)
          'current_snapshot': {'id': currentSnapshotId},
      }),
    );
    server.reply(
      'GET',
      '/game-saves',
      FakeResponse.ok({
        'slots': [
          {'id': slotId, 'name': 'DESKTOP-1 · v160.5'},
        ],
      }),
    );
    server.reply(
      'POST',
      '/game-saves/$slotId/uploads',
      FakeResponse.ok({
        'upload_id': 'upload-1',
        'upload': {
          'method': 'PUT',
          'url': '/api/v1/game-saves/uploads/upload-1/file',
          'headers': <String, String>{},
        },
      }),
    );
    server.reply(
      'PUT',
      '/game-saves/uploads/upload-1/file',
      FakeResponse.ok(null),
    );
    server.reply(
      'POST',
      '/game-saves/uploads/upload-1/commit',
      FakeResponse.ok({
        'snapshot': {'id': 'snap-1', 'size': 1, 'sha256': 'f' * 64},
      }),
    );
    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, slotId));
  }

  /// 造一份「云端快照」的字节：另一个数据目录里放一份同名存档，打成真云包
  Future<List<int>> cloudArchiveWithSave({
    required String mapname,
    required String fileName,
    Map<String, Object?>? settings,
  }) async {
    final sourceRoot = Directory.systemTemp.createTempSync('copper_cloud_src');
    addTearDown(() {
      if (sourceRoot.existsSync()) sourceRoot.deleteSync(recursive: true);
    });
    final source = fixtureVersion(sourceRoot);
    writeMsavFile(
      p.join(source.dataPath, 'saves', fileName),
      msavMeta(mapname: mapname),
    );
    if (settings != null) {
      writeSettingsBin(p.join(source.dataPath, 'settings.bin'), settings);
    }
    final archivePath = p.join(sourceRoot.path, 'cloud.zip');
    await CloudArchive.export(
      version: source,
      outputPath: archivePath,
      deviceName: 'SOURCE',
    );
    return File(archivePath).readAsBytesSync();
  }

  /// 把「取下载凭据 + 下文件」两条路由铺好
  void serveDownload(String snapshotId, List<int> bytes) {
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots/$snapshotId/download',
      FakeResponse.ok({
        'download': {
          'url': '/api/v1/game-saves/slot-1/snapshots/$snapshotId/file',
          'headers': <String, String>{},
          'size': bytes.length,
          'sha256': sha256OfBytes(bytes),
          'file_name': 'cloud.zip',
        },
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/$snapshotId/file',
      FakeResponse(200, bytes),
    );
  }

  test('首次上传：建槽 → 打包 → 上传 → 提交，并记下数据目录到槽位的绑定', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '我的图'),
    );

    // 云端还没有槽位
    server.reply('GET', '/game-saves', FakeResponse.ok({'slots': []}));
    server.reply(
      'POST',
      '/game-saves',
      FakeResponse.ok({'id': 'slot-9', 'name': 'DESKTOP-1 · v160.5'}),
    );
    server.reply(
      'POST',
      '/game-saves/slot-9/uploads',
      FakeResponse.ok({
        'upload_id': 'upload-9',
        'upload': {
          'url': '/api/v1/game-saves/uploads/upload-9/file',
          'headers': <String, String>{},
        },
      }),
    );
    server.reply(
      'PUT',
      '/game-saves/uploads/upload-9/file',
      FakeResponse.ok(null),
    );
    server.reply(
      'POST',
      '/game-saves/uploads/upload-9/commit',
      FakeResponse.ok({
        'snapshot': {'id': 'snap-9'},
      }),
    );

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.slot.id, 'slot-9');
    expect(result.snapshot?.id, 'snap-9');
    expect(result.dropped, isEmpty, reason: '打包期间文件没被改过');

    // 槽位名按「设备名 · 游戏版本 [pc·jar]」
    final createSlot = server.requestsTo('/game-saves').last;
    expect(
      createSlot.json,
      {'name': 'DESKTOP-1 · v160.5 · v8 Build 160.5 [pc·jar]'},
    );

    // 申请上传时报的 sha256 / size，必须与真正 PUT 上去的字节一致
    final application = server
        .requestsTo('/game-saves/slot-9/uploads')
        .single
        .json;
    final uploaded = server
        .requestsTo('/game-saves/uploads/upload-9/file')
        .single
        .bodyBytes;
    expect(application['size'], uploaded.length);
    expect(application['sha256'], sha256OfBytes(uploaded));
    expect(uploaded.length, result.archiveBytes);
    expect(application['game'], {'version': 'v160.5', 'build': 8});
    // 存档摘要跟着上去：云端列表与冲突对照读的就是它（meta 里 playtime 是毫秒）
    expect(application['save'], {
      'map_name': '我的图',
      'wave': 42,
      'playtime_seconds': 7993,
    });

    // 上去的确实是个能解开的云包，且含那份存档与清单
    final archivePath = p.join(CloudSaveService.tempDirPath, 'verify.zip');
    File(archivePath).writeAsBytesSync(uploaded);
    final reader = await CloudArchiveReader.open(archivePath);
    expect(reader.manifest.game.release, 'v160.5');
    expect(reader.manifest.files.map((file) => file.name), contains('0.msav'));

    // 绑定落盘：下次不用再按名字找
    final bindings = File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).readAsStringSync();
    expect(bindings, contains('slot-9'));
  });

  test('上传中途失败：把服务端那笔上传会话交回去（不交的话配额要等它过期）', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '我的图'),
    );
    serveExistingSlot();
    // 会话已经建好了，PUT 那一步才失败
    server.reply(
      'PUT',
      '/game-saves/uploads/upload-1/file',
      FakeResponse(500, {'error': 'put exploded'}),
    );

    await expectLater(
      CloudSaveService.upload(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
      ),
      throwsA(isA<MdtbbsException>()),
    );

    expect(
      server
          .requestsTo('/game-saves/uploads/upload-1')
          .map((request) => request.method),
      contains('DELETE'),
      reason: '失败后必须交回上传会话',
    );
    expect(
      server.requestsTo('/game-saves/uploads/upload-1/commit'),
      isEmpty,
      reason: '没传上去就不该提交',
    );
  });

  test('用户取消上传：同样交回会话，且取消不被收尾动作换掉', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '我的图'),
    );
    serveExistingSlot();

    final cancelToken = CancelToken();
    Object? captured;
    try {
      await CloudSaveService.upload(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
        cancelToken: cancelToken,
        onStatus: (status) {
          // 会话刚建好、正要传字节那一刻，用户按了任务卡片上的取消
          if (status == '上传云包') cancelToken.cancel('用户在任务抽屉里取消了云存档同步');
        },
      );
    } on Object catch (error) {
      captured = error;
    }

    final error = captured;
    expect(error, isNotNull, reason: '取消要抛出去，不能被吞掉');
    expect(
      error,
      isA<MdtbbsException>(),
      reason: '收尾动作原样往外抛，不改写错误（数据层把 cancel 也包成 MdtbbsException）',
    );
    expect(
      server
          .requestsTo('/game-saves/uploads/upload-1')
          .map((request) => request.method),
      contains('DELETE'),
      reason: '取消后必须交回上传会话',
    );
  });

  test('云端空间不够：先删最旧的未固定快照腾地方，再继续上传', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    serveExistingSlot(currentSnapshotId: 'snap-head');
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({
        'id': 'slot-1',
        'name': 'DESKTOP-1 · v160.5',
        'current_snapshot': {'id': 'snap-head'},
      }),
    );
    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, 'slot-1'));

    // 额度只剩 1 KB：这次上传（几 KB）肯定不够；删快照后账要跟着降（按唯一 blob 计费）
    var usedBytes = 200 * 1024 * 1024 - 1024;
    server.on('GET', '/game-saves/quota', (request) {
      return FakeResponse.ok({
        'used_bytes': usedBytes,
        'limit_bytes': 200 * 1024 * 1024,
      });
    });
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots',
      FakeResponse.ok({
        'snapshots': [
          // 固定的不许碰
          {
            'id': 'snap-pinned',
            'revision': 1,
            'size': 50 * 1024 * 1024,
            'pinned': true,
            'created_at': '2026-01-01T00:00:00Z',
          },
          // 当前 head 也不许碰
          {
            'id': 'snap-head',
            'revision': 3,
            'size': 50 * 1024 * 1024,
            'created_at': '2026-03-01T00:00:00Z',
          },
          // 这两个未固定：先删最旧的
          {
            'id': 'snap-older',
            'revision': 2,
            'size': 1024 * 1024,
            'created_at': '2026-02-01T00:00:00Z',
          },
          {
            'id': 'snap-newer',
            'revision': 2,
            'size': 1024 * 1024,
            'created_at': '2026-02-02T00:00:00Z',
          },
        ],
      }),
    );
    server.on('DELETE', '/game-saves/slot-1/snapshots/snap-older', (request) {
      usedBytes -= 1024 * 1024;
      return FakeResponse.ok(null);
    });

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.quotaGuard.deletedSnapshots, 1);
    expect(result.quotaGuard.freedBytes, 1024 * 1024);
    expect(
      server
          .requestsTo('/game-saves/slot-1/snapshots/snap-older')
          .map((request) => request.method),
      ['DELETE'],
    );
    expect(
      server.requestsTo('/game-saves/slot-1/snapshots/snap-newer'),
      isEmpty,
      reason: '腾够了就不再删',
    );
    expect(
      server.requestsTo('/game-saves/slot-1/snapshots/snap-head'),
      isEmpty,
      reason: '当前 head 不能删',
    );
    expect(
      server.requestsTo('/game-saves/slot-1/snapshots/snap-pinned'),
      isEmpty,
      reason: '固定的不能删',
    );
    expect(
      server.requestsTo('/game-saves/slot-1/uploads'),
      hasLength(1),
      reason: '腾出空间后照常上传',
    );
  });

  test('清完旧快照还是不够：抛 QUOTA_INSUFFICIENT，且一个上传请求都不发', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    serveExistingSlot(currentSnapshotId: 'snap-head');
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({
        'id': 'slot-1',
        'name': 'DESKTOP-1 · v160.5',
        'current_snapshot': {'id': 'snap-head'},
      }),
    );
    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, 'slot-1'));

    server.reply(
      'GET',
      '/game-saves/quota',
      FakeResponse.ok({
        'used_bytes': 200 * 1024 * 1024 - 512,
        'limit_bytes': 200 * 1024 * 1024,
      }),
    );
    // 唯一能删的那个太小，删完还是不够
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots',
      FakeResponse.ok({
        'snapshots': [
          {
            'id': 'snap-tiny',
            'revision': 1,
            'size': 1,
            'created_at': '2026-02-01T00:00:00Z',
          },
        ],
      }),
    );
    server.reply('DELETE', '/game-saves/slot-1/snapshots/snap-tiny', FakeResponse.ok(null));

    await expectLater(
      CloudSaveService.upload(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
      ),
      throwsA(
        isA<MdtbbsException>().having(
          (error) => error.code,
          'code',
          'QUOTA_INSUFFICIENT',
        ),
      ),
    );
    expect(
      server.requestsTo('/game-saves/slot-1/uploads'),
      isEmpty,
      reason: '空间不够就别申请上传',
    );
  });

  test('再上传一次：认本地绑定复用同一个槽位，不再建新的', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    serveExistingSlot();
    // 槽位详情（绑定命中时走这条）
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({
        'id': 'slot-1',
        'name': 'DESKTOP-1 · v160.5',
        'current_snapshot': {'id': 'snap-old'},
      }),
    );

    // 先造一条绑定
    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, 'slot-1'));

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.slot.id, 'slot-1');
    expect(server.requestsTo('/game-saves'), isEmpty, reason: '绑定命中就不该再列槽位');
    expect(
      server.requests.any(
        (request) => request.method == 'POST' && request.path == '/game-saves',
      ),
      isFalse,
      reason: '也不该新建槽位',
    );

    // 已知 head 要作为 base_snapshot_id 报上去（防覆盖别人刚推的）
    final application = server
        .requestsTo('/game-saves/slot-1/uploads')
        .single
        .json;
    expect(application['base_snapshot_id'], 'snap-old');
  });

  test('绑定指向的槽位在云端没了：标 stale，不自动认领、不新建', () async {
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    server.reply(
      'GET',
      '/game-saves/slot-gone',
      FakeResponse.error(404, 'NOT_FOUND'),
    );

    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, 'slot-gone'));

    await expectLater(
      CloudSaveService.upload(
        accessToken: 'at',
        version: version,
        deviceName: 'DESKTOP-1',
      ),
      throwsA(isA<CloudBindingRequiredException>()),
    );
    expect(
      server.requests.any(
        (request) => request.method == 'POST' && request.path == '/game-saves',
      ),
      isFalse,
      reason: '绑定失效不能让自动上传偷偷建新槽',
    );
    final bindings = File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).readAsStringSync();
    expect(bindings, contains('slot-gone'));
  });

  test('commit 可重试失败：原样重发一次，不 DELETE 会话', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '我的图'),
    );
    serveExistingSlot();
    var commits = 0;
    server.on('POST', '/game-saves/uploads/upload-1/commit', (request) {
      commits++;
      if (commits == 1) {
        return FakeResponse.error(
          503,
          'SERVICE_UNAVAILABLE',
          message: '网关抖了一下',
          retryable: true,
        );
      }
      return FakeResponse.ok({
        'snapshot': {'id': 'snap-retry', 'sha256': 'f' * 64},
      });
    });

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.snapshot?.id, 'snap-retry');
    expect(commits, 2, reason: '可重试错误要原样重发 commit');
    expect(
      server
          .requestsTo('/game-saves/uploads/upload-1')
          .map((request) => request.method),
      isNot(contains('DELETE')),
      reason: 'commit 失败不能删会话：可能其实已经提交了',
    );
    expect(CloudSaveService.localState(version)?.snapshotId, 'snap-retry');
  });

  test('服务端说不用传（no_upload_required）：直接按已同步收尾', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '我的图'),
    );
    serveExistingSlot();
    server.reply(
      'POST',
      '/game-saves/slot-1/uploads',
      FakeResponse.ok({
        'upload_id': 'upload-1',
        'no_upload_required': true,
        'snapshot_id': 'snap-head',
      }),
    );

    final result = await CloudSaveService.upload(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(result.alreadyUpToDate, isTrue);
    expect(result.archiveBytes, 0);
    expect(
      server.requestsTo('/game-saves/uploads/upload-1/file'),
      isEmpty,
      reason: 'head 已经是这份内容，不该再传字节',
    );
    expect(
      server.requestsTo('/game-saves/uploads/upload-1/commit'),
      isEmpty,
    );
    expect(CloudSaveService.localState(version)?.snapshotId, 'snap-head');
  });

  test('下载：校验 sha256 后解进数据目录；对不上就丢弃、不落地', () async {
    // 先用另一个版本的数据目录造一份真云包
    final sourceRoot = Directory.systemTemp.createTempSync('copper_cloud_src');
    addTearDown(() {
      if (sourceRoot.existsSync()) sourceRoot.deleteSync(recursive: true);
    });
    final source = fixtureVersion(sourceRoot);
    writeMsavFile(
      p.join(source.dataPath, 'saves', '7.msav'),
      msavMeta(mapname: '云上的图'),
    );
    final archivePath = p.join(sourceRoot.path, 'cloud.zip');
    await CloudArchive.export(
      version: source,
      outputPath: archivePath,
      deviceName: 'SOURCE',
    );
    final bytes = File(archivePath).readAsBytesSync();
    final sha = sha256OfBytes(bytes);

    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots/snap-1/download',
      FakeResponse.ok({
        'download': {
          'method': 'GET',
          'url': '/api/v1/game-saves/slot-1/snapshots/snap-1/file',
          'headers': <String, String>{},
          'size': bytes.length,
          'sha256': sha,
          'file_name': 'cloud.zip',
        },
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-1/file',
      FakeResponse(200, bytes),
    );

    final report = await CloudSaveService.download(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-1',
    );

    expect(report.rejected, isEmpty, reason: '整包都该校验通过');
    expect(report.missingMods, isEmpty);
    final landed = File(p.join(version.dataPath, 'saves', '7.msav'));
    expect(landed.existsSync(), isTrue, reason: '存档应当解到目标数据目录');
    expect(
      sha256OfBytes(landed.readAsBytesSync()),
      sha256OfBytes(
        File(p.join(source.dataPath, 'saves', '7.msav')).readAsBytesSync(),
      ),
      reason: '落地的存档要与源逐字节一致',
    );
  });

  test('下载内容与云端声明的 sha256 对不上：抛错且不落地', () async {
    final bytes = utf8.encode('这不是那份云包');
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots/snap-1/download',
      FakeResponse.ok({
        'download': {
          'url': '/api/v1/game-saves/slot-1/snapshots/snap-1/file',
          'headers': <String, String>{},
          'size': bytes.length,
          'sha256': '0' * 64,
          'file_name': 'cloud.zip',
        },
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-1/file',
      FakeResponse(200, bytes),
    );

    await expectLater(
      CloudSaveService.download(
        accessToken: 'at',
        version: version,
        slotId: 'slot-1',
        snapshotId: 'snap-1',
      ),
      throwsA(isA<Exception>()),
    );
    expect(
      Directory(p.join(version.dataPath, 'saves')).existsSync(),
      isFalse,
      reason: '校验不过就不该往数据目录写',
    );
  });

  test('恢复：先备份本机再覆盖，报告里给出备份路径', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '本机原有', saved: 1758000000000),
    );

    final cloudBytes = await cloudArchiveWithSave(
      mapname: '云上的图',
      fileName: '0.msav',
    );
    serveDownload('snap-1', cloudBytes);

    final result = await CloudSaveService.restore(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-1',
    );

    expect(
      (await FileReader.fromPath(
        p.join(version.dataPath, 'saves', '0.msav'),
      )).meta?['mapname'],
      '云上的图',
      reason: '恢复是覆盖本机，不是留第二份',
    );
    expect(result.report.overwritten, [
      p.join(version.dataPath, 'saves', '0.msav'),
    ]);
    expect(result.report.keptBoth, isEmpty);

    expect(File(result.backupPath).existsSync(), isTrue);
    expect(
      p.dirname(result.backupPath),
      CloudSaveService.backupDirPathFor(version),
    );
    expect(result.backupBytes, greaterThan(0));

    // 备份里必须是**覆盖前**那份，不然「出问题退回去」就是空话
    final scratch = Directory.systemTemp.createTempSync('copper_backup_check');
    addTearDown(() {
      if (scratch.existsSync()) scratch.deleteSync(recursive: true);
    });
    final backupReport = await (await CloudArchiveReader.open(
      result.backupPath,
    )).extractTo(dataPath: scratch.path);
    expect(backupReport.rejected, isEmpty);
    expect(
      (await FileReader.fromPath(
        p.join(scratch.path, 'saves', '0.msav'),
      )).meta?['mapname'],
      '本机原有',
    );
  });

  test('恢复的备份只留最近 5 份', () async {
    final backups = Directory(
      CloudSaveService.backupDirPathFor(version),
    )..createSync(recursive: true);
    for (var index = 1; index <= 6; index++) {
      File(
        p.join(
          backups.path,
          '${CloudSaveService.backupFilePrefix}2026-01-0$index-T00-00-00-000.zip',
        ),
      ).writeAsStringSync('旧备份 $index');
    }

    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    serveDownload(
      'snap-1',
      await cloudArchiveWithSave(mapname: '云上的图', fileName: '0.msav'),
    );

    final result = await CloudSaveService.restore(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-1',
    );

    final remaining = [
      for (final entity in backups.listSync())
        if (entity is File) p.basename(entity.path),
    ]..sort();
    expect(remaining, hasLength(CloudSaveService.backupKeep));
    expect(remaining, contains(p.basename(result.backupPath)));
    expect(
      remaining,
      isNot(
        contains(
          '${CloudSaveService.backupFilePrefix}2026-01-01-T00-00-00-000.zip',
        ),
      ),
      reason: '最旧的那份要被清掉',
    );
  });

  test('备份做不出来就中止：一个下载请求都不发，本机存档不动', () async {
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '本机原有'),
    );
    // 让备份目录建在一个**文件**下面，这样备份必定失败
    final blocker = File(p.join(root.path, 'blocker'))..writeAsStringSync('x');
    CloudSaveService.directoryOverride = blocker.path;

    await expectLater(
      CloudSaveService.restore(
        accessToken: 'at',
        version: version,
        slotId: 'slot-1',
        snapshotId: 'snap-1',
      ),
      throwsA(isA<Exception>()),
    );

    expect(server.requests, isEmpty, reason: '没有退路就不该开始覆盖');
    expect(
      (await FileReader.fromPath(
        p.join(version.dataPath, 'saves', '0.msav'),
      )).meta?['mapname'],
      '本机原有',
    );
  });

  test('固定快照：PATCH 带上 pinned', () async {
    server.reply(
      'PATCH',
      '/game-saves/slot-1/snapshots/snap-1',
      FakeResponse.ok({'id': 'snap-1', 'pinned': true}),
    );

    await CloudSaveService.setSnapshotPinned(
      accessToken: 'at',
      slotId: 'slot-1',
      snapshotId: 'snap-1',
      pinned: true,
    );

    final request = server
        .requestsTo('/game-saves/slot-1/snapshots/snap-1')
        .single;
    expect(request.method, 'PATCH');
    expect(request.json, {'pinned': true});
    expect(request.header('authorization'), 'Bearer at');
  });


  test('包里带 settings.bin 时整份覆盖本机（含键位 / UI / 进度）', () async {
    writeSettingsBin(p.join(version.dataPath, 'settings.bin'), {
      'mod-obelisk-enabled': true,
    });
    writeMsavFile(p.join(version.dataPath, 'saves', '0.msav'), msavMeta());
    serveDownload(
      'snap-1',
      await cloudArchiveWithSave(
        mapname: '云上的图',
        fileName: '0.msav',
        settings: {'mod-obelisk-enabled': false},
      ),
    );

    final report = await CloudSaveService.download(
      accessToken: 'at',
      version: version,
      slotId: 'slot-1',
      snapshotId: 'snap-1',
    );

    expect(report.appliedModStates, 0);
    expect(
      MindustrySettings.fromFile(
        p.join(version.dataPath, 'settings.bin'),
      ).modStates,
      {'obelisk': false},
      reason: '整份覆盖：settings.bin 跟着云端走',
    );
  });

  test('findSlot 只查不建：没有槽位时返回 null，且一个写请求都不发', () async {
    server.reply('GET', '/game-saves', FakeResponse.ok({'slots': <Object>[]}));

    final slot = await CloudSaveService.findSlot(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(slot, isNull);
    expect(
      server.requests.any((request) => request.method != 'GET'),
      isFalse,
      reason: '页面加载只是看状态；建槽要占配额，必须是用户点出来的',
    );
  });

  test('采用本地标签：只改云端槽位名，不新建槽位', () async {
    server.reply(
      'PATCH',
      '/game-saves/slot-1',
      FakeResponse.ok({'id': 'slot-1'}),
    );

    await CloudSaveService.renameCloudSlotToLocalTag(
      accessToken: 'at',
      slotId: 'slot-1',
      version: version,
    );

    final rename = server.requestsTo('/game-saves/slot-1').single;
    expect(rename.method, 'PATCH');
    expect('${rename.json['name']}', contains(version.tag));
    expect(server.requestsTo('/game-saves'), isEmpty);
  });

  test('findSlot 认得本地绑定，不必再按名字找', () async {
    server.reply(
      'GET',
      '/game-saves/slot-1',
      FakeResponse.ok({'id': 'slot-1', 'name': '改过名的槽位'}),
    );
    File(
      p.join(root.path, CloudSaveService.bindingFileName),
    ).writeAsStringSync(_v3Binding(version, 'slot-1'));

    final slot = await CloudSaveService.findSlot(
      accessToken: 'at',
      version: version,
      deviceName: 'DESKTOP-1',
    );

    expect(slot?.id, 'slot-1');
    expect(server.requestsTo('/game-saves'), isEmpty, reason: '绑定命中就不该再列槽位');
  });
}

/// 造一份 v3 绑定；v3 只认账号 + localProfileId
String _v3Binding(Mindustry version, String slotId) {
  const account = 'test-account';
  final profile = CloudSaveService.profileIdOf(version);
  final kind = profile == 'default' ? 'default' : 'instance';
  return jsonEncode({
    'version': 3,
    'owners': {profile: account},
    'accounts': {
      account: {
        'profiles': {
          profile: {
            'slot_id': slotId,
            'cloud_signature': 'slot:$slotId',
            'profile_kind': kind,
            'baseline': true,
            'files': const <String, String>{},
          },
        },
      },
    },
  });
}
