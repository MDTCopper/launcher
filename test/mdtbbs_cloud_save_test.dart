import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_cloud_save_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'mdtbbs_fixtures.dart';

void main() {
  late FakeMdtbbsServer server;
  late Directory tempDir;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    tempDir = Directory.systemTemp.createTempSync('copper_cloud_test');
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    await server.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('地址拼接', () {
    test('绝对地址原样放行', () {
      expect(
        MdtbbsClient.urlOf('https://auth.mdtbbs.cn/api/token'),
        'https://auth.mdtbbs.cn/api/token',
      );
    });

    test('服务端回的站内路径拼站点源，不会拼出 /api/v1/api/v1', () {
      expect(
        MdtbbsClient.urlOf('/api/v1/game-saves/uploads/u1/file'),
        '${server.origin}/api/v1/game-saves/uploads/u1/file',
      );
    });

    test('本层相对路径拼 apiBase', () {
      expect(
        MdtbbsClient.urlOf('/game-saves/quota'),
        '${server.apiBase}/game-saves/quota',
      );
    });
  });

  group('槽位', () {
    test('列表：翻页游标取自 meta.next_cursor，不在 data 里', () async {
      server.reply(
        'GET',
        '/game-saves',
        FakeResponse.ok(
          {
            'slots': [
              {'id': 'slot-1', 'name': 'DESKTOP · v160.5'},
              {'id': 'slot-2', 'name': 'PHONE · v160.5'},
            ],
          },
          meta: {'request_id': 'req_1', 'next_cursor': 'cursor-2'},
        ),
      );

      final page = await MdtbbsCloudSaveApi.listSlots(accessToken: 'at');

      expect(page.slots.map((slot) => slot.id), ['slot-1', 'slot-2']);
      expect(page.slots.first.name, 'DESKTOP · v160.5');
      expect(page.nextCursor, 'cursor-2');
      expect(page.hasMore, isTrue);

      final request = server.requestsTo('/game-saves').single;
      expect(request.header('authorization'), 'Bearer at');
      expect(request.query['limit'], '20');
    });

    test('没给游标时 hasMore 为 false', () async {
      server.reply(
        'GET',
        '/game-saves',
        FakeResponse.ok({
          'slots': [
            {'id': 'slot-1', 'name': 'a'},
          ],
        }),
      );
      final page = await MdtbbsCloudSaveApi.listSlots(accessToken: 'at');
      expect(page.hasMore, isFalse);
    });

    test('建槽位只发 name（契约要求）', () async {
      server.reply(
        'POST',
        '/game-saves',
        FakeResponse.ok({'id': 'slot-9', 'name': '新槽'}),
      );

      final slot = await MdtbbsCloudSaveApi.createSlot(
        accessToken: 'at',
        name: '新槽',
      );

      expect(slot.id, 'slot-9');
      final request = server.requestsTo('/game-saves').single;
      expect(request.json, {'name': '新槽'});
    });

    test('改名走 PATCH，删槽位走 DELETE', () async {
      server.reply('PATCH', '/game-saves/slot-1', FakeResponse.ok(null));
      server.reply('DELETE', '/game-saves/slot-1', FakeResponse.ok(null));

      await MdtbbsCloudSaveApi.renameSlot(
        accessToken: 'at',
        slotId: 'slot-1',
        name: '改过的名字',
      );
      await MdtbbsCloudSaveApi.deleteSlot(accessToken: 'at', slotId: 'slot-1');

      final patch = server.requests.firstWhere(
        (request) => request.method == 'PATCH',
      );
      expect(patch.json, {'name': '改过的名字'});
      expect(
        server.requests.any((request) => request.method == 'DELETE'),
        isTrue,
      );
    });
  });

  group('配额', () {
    test('按真实响应结构解析（2026-10-03 对线上核过的那一份）', () async {
      // 这份结构是打真实接口抄回来的，字段名一个都别改
      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse.ok({
          'used_bytes': 1048576,
          'limit_bytes': 209715200,
          'max_file_size_bytes': 52428800,
          'slots': {'used': 3, 'limit': 100},
          'retention': {
            'max_unpinned_versions_per_slot': 20,
            'max_unpinned_age_days': 90,
          },
        }),
      );

      final quota = await MdtbbsCloudSaveApi.quota(accessToken: 'at');

      expect(quota.usedBytes, 1048576);
      expect(quota.limitBytes, 209715200);
      expect(quota.maxFileSizeBytes, 52428800);
      expect(quota.slotsUsed, 3);
      expect(quota.slotsLimit, 100);
      expect(quota.maxUnpinnedVersionsPerSlot, 20);
      expect(quota.maxUnpinnedAgeDays, 90);
      expect(quota.remainingBytes, 209715200 - 1048576);
    });

    test('体积判定同时看单文件上限与剩余额度', () {
      const quota = CloudSaveQuota(
        usedBytes: 199 * 1024 * 1024,
        limitBytes: 200 * 1024 * 1024,
        maxFileSizeBytes: 50 * 1024 * 1024,
      );

      // 没超单文件上限，但剩余只有 1MiB
      expect(quota.allowsFileSize(10 * 1024 * 1024), isFalse);
      expect(quota.allowsFileSize(512 * 1024), isTrue);
      // 超单文件上限（哪怕额度够）
      expect(quota.allowsFileSize(60 * 1024 * 1024), isFalse);
    });

    test('字段名不认得时字段给 null，原始 JSON 留着便于核对', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse.ok({'something_else': 1}),
      );

      final quota = await MdtbbsCloudSaveApi.quota(accessToken: 'at');

      expect(quota.usedBytes, isNull);
      expect(quota.remainingBytes, isNull);
      // 额度未知时不拦：让服务端去判
      expect(quota.allowsFileSize(999 * 1024 * 1024), isTrue);
      expect(quota.raw['something_else'], 1);
    });
  });

  group('上传三段式', () {
    test('开上传会话：请求体按契约带全字段', () async {
      server.reply(
        'POST',
        '/game-saves/slot-1/uploads',
        FakeResponse.ok({
          'upload_id': 'upload-1',
          'upload': {
            'method': 'PUT',
            'url': '/api/v1/game-saves/uploads/upload-1/file',
            'headers': {'Content-Type': 'application/octet-stream'},
            'expires_at': '2026-10-03T12:00:00.000Z',
          },
        }),
      );

      final session = await MdtbbsCloudSaveApi.createUpload(
        accessToken: 'at',
        slotId: 'slot-1',
        sha256: 'a' * 64,
        size: 4096,
        baseSnapshotId: 'snap-0',
        reason: CloudSaveUploadReason.afterExit,
        conflictPolicy: CloudSaveConflictPolicy.createConflictCopy,
        game: const CloudSaveGameInfo(version: 'v160.5', build: 160),
        save: const CloudSaveDisplayInfo(mapName: 'Salt Flats', wave: 42),
        mods: const [CloudSaveModInfo(id: 'final-campaign', version: '1.0')],
        deviceId: 'DESKTOP-1',
      );

      expect(session.uploadId, 'upload-1');
      expect(session.method, 'PUT');
      expect(session.expiresAt, isNotNull);

      final body = server.requestsTo('/game-saves/slot-1/uploads').single.json;
      expect(body['sha256'], 'a' * 64);
      expect(body['size'], 4096);
      expect(body['base_snapshot_id'], 'snap-0');
      expect(body['reason'], 'after_exit');
      expect(body['conflict_resolution'], 'create_conflict_copy');
      expect(body['device_id'], 'DESKTOP-1');
      expect(body['game'], {'version': 'v160.5', 'build': 160});
      expect(body['save'], {'map_name': 'Salt Flats', 'wave': 42});
      expect(body['mods'], [
        {'id': 'final-campaign', 'version': '1.0'},
      ]);
    });

    test('首次上传不带 base_snapshot_id，可选字段缺省就不发', () async {
      server.reply(
        'POST',
        '/game-saves/slot-1/uploads',
        FakeResponse.ok({
          'upload_id': 'upload-1',
          'upload': {'url': '/api/v1/game-saves/uploads/upload-1/file'},
        }),
      );

      await MdtbbsCloudSaveApi.createUpload(
        accessToken: 'at',
        slotId: 'slot-1',
        sha256: 'b' * 64,
        size: 1,
      );

      final body = server.requestsTo('/game-saves/slot-1/uploads').single.json;
      expect(body.containsKey('base_snapshot_id'), isFalse);
      expect(body.containsKey('confirm_current_snapshot_id'), isFalse);
      expect(body.containsKey('mods'), isFalse);
      expect(body['reason'], 'manual');
    });

    test('PUT 字节：原样送、带 octet-stream，且路径不会重复 /api/v1', () async {
      server.reply(
        'PUT',
        '/game-saves/uploads/upload-1/file',
        FakeResponse.ok(null),
      );

      final bytes = utf8.encode('PK\u0003\u0004fake-zip-payload');
      await MdtbbsCloudSaveApi.putUploadBytes(
        accessToken: 'at',
        session: const CloudSaveUploadSession(
          uploadId: 'upload-1',
          url: '/api/v1/game-saves/uploads/upload-1/file',
        ),
        bytes: bytes,
      );

      // 路径被剥掉前缀后应当正好是这条，多一层就会变成 /api/v1/game-saves/...
      final request = server
          .requestsTo('/game-saves/uploads/upload-1/file')
          .single;
      expect(request.method, 'PUT');
      expect(request.header('authorization'), 'Bearer at');
      expect(
        request.header('content-type'),
        contains('application/octet-stream'),
      );
      expect(request.bodyBytes, bytes);
    });

    test('commit 发空 JSON 对象，并能解出服务端建的快照', () async {
      server.reply(
        'POST',
        '/game-saves/uploads/upload-1/commit',
        FakeResponse.ok({
          'snapshot': {
            'id': 'snap-1',
            'size': 4096,
            'sha256': 'c' * 64,
            'pinned': false,
          },
        }),
      );

      final snapshot = await MdtbbsCloudSaveApi.commitUpload(
        accessToken: 'at',
        uploadId: 'upload-1',
      );

      expect(snapshot?.id, 'snap-1');
      expect(snapshot?.size, 4096);
      final body = server
          .requestsTo('/game-saves/uploads/upload-1/commit')
          .single
          .json;
      expect(body, isEmpty);
    });

    test('响应里没有快照结构时给 null，不当成失败', () async {
      server.reply(
        'POST',
        '/game-saves/uploads/u2/commit',
        FakeResponse.ok(null),
      );
      final snapshot = await MdtbbsCloudSaveApi.commitUpload(
        accessToken: 'at',
        uploadId: 'u2',
      );
      expect(snapshot, isNull);
    });

    test('取消上传走 DELETE（用来释放占住的配额）', () async {
      server.reply('DELETE', '/game-saves/uploads/u3', FakeResponse.ok(null));
      await MdtbbsCloudSaveApi.cancelUpload(accessToken: 'at', uploadId: 'u3');
      expect(
        server.requestsTo('/game-saves/uploads/u3').single.method,
        'DELETE',
      );
    });
  });

  group('容量与冲突错误', () {
    test('冲突时能拿到当前快照 ID（用于让用户决定覆盖还是留副本）', () async {
      server.reply(
        'POST',
        '/game-saves/slot-1/uploads',
        FakeResponse.error(
          409,
          'SAVE_CONFLICT',
          message: '云端已有更新版本',
          details: [
            {'current_snapshot_id': 'snap-new'},
          ],
        ),
      );

      try {
        await MdtbbsCloudSaveApi.createUpload(
          accessToken: 'at',
          slotId: 'slot-1',
          sha256: 'd' * 64,
          size: 10,
        );
        fail('应当抛冲突');
      } on MdtbbsException catch (error) {
        expect(error.isConflict, isTrue);
        expect(error.conflictCurrentSnapshotId, 'snap-new');
      }
    });

    test('配额不足与限流都能识别', () async {
      server.reply(
        'POST',
        '/game-saves/slot-1/uploads',
        FakeResponse.error(413, 'QUOTA_EXCEEDED', message: '超出配额'),
      );
      await expectLater(
        MdtbbsCloudSaveApi.createUpload(
          accessToken: 'at',
          slotId: 'slot-1',
          sha256: 'e' * 64,
          size: 1,
        ),
        throwsA(
          isA<MdtbbsException>().having((e) => e.statusCode, 'statusCode', 413),
        ),
      );

      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse.error(429, 'RATE_LIMITED'),
      );
      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>().having(
            (e) => e.isRateLimited,
            'isRateLimited',
            isTrue,
          ),
        ),
      );
    });
  });

  group('下载', () {
    test('先取凭据再 GET 文件，能按 sha256 校验落地字节', () async {
      final bytes = utf8.encode('PK\u0003\u0004cloud-archive-bytes');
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
            'file_name': 'Example.msav',
          },
        }),
      );
      server.reply(
        'GET',
        '/game-saves/slot-1/snapshots/snap-1/file',
        FakeResponse(200, bytes),
      );

      final ticket = await MdtbbsCloudSaveApi.createDownload(
        accessToken: 'at',
        slotId: 'slot-1',
        snapshotId: 'snap-1',
      );
      expect(ticket.size, bytes.length);
      expect(ticket.sha256, sha);
      expect(ticket.fileName, 'Example.msav');

      final savePath = p.join(tempDir.path, 'downloaded.zip');
      await MdtbbsCloudSaveApi.downloadSnapshotFile(
        accessToken: 'at',
        ticket: ticket,
        savePath: savePath,
      );

      expect(File(savePath).readAsBytesSync(), bytes);
      expect(sha256OfFile(savePath), sha);

      // 下载也要带 Bearer：论坛会在二进制 GET 上再验一次归属。
      // cio 下载前会先 HEAD 探大小 / Range（站点不许 HEAD 时由它自己退化），
      // 所以这条路径上不止一个请求，逐个都要带上
      final fileRequests = server.requestsTo(
        '/game-saves/slot-1/snapshots/snap-1/file',
      );
      expect(fileRequests, isNotEmpty);
      for (final request in fileRequests) {
        expect(request.header('authorization'), 'Bearer at');
      }
      expect(
        fileRequests.any((request) => request.method == 'GET'),
        isTrue,
        reason: '真正取字节的那一步必须是 GET',
      );
    });
  });

  group('认不出的错误体', () {
    test('形状不认识：把服务端原文带出来，别只剩 dio 那句套话', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse(500, {'message': 'Internal Server Error'}),
      );

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having(
                (error) => error.message,
                'message',
                contains('Internal Server Error'),
              ),
        ),
      );
    });

    test('原文只留前 300 字，且换行压平', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse(500, {'detail': '起\n${'很长的错误页' * 200}'}),
      );

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>().having(
            (error) => error.message,
            'message',
            allOf(isNot(contains('\n')), hasLength(301), endsWith('…')),
          ),
        ),
      );
    });

    test('空体：说人话，不把 dio 那段英文套话抛给用户', () async {
      server.reply('GET', '/game-saves/quota', const FakeResponse(500));

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having(
                (error) => error.message,
                'message',
                'HTTP 500 且服务端没给错误详情',
              ),
        ),
      );
    });

    test('JSON 的错误体仍按信封解，不走原文兜底', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        FakeResponse.error(500, 'INTERNAL', message: '服务器开小差了'),
      );

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.code, 'code', 'INTERNAL')
              .having((error) => error.message, 'message', '服务器开小差了'),
        ),
      );
    });
  });

  group('追踪 ID：报障要的那一个', () {
    test('错误体是纯文本（没有信封）时，去响应头里捞', () async {
      // 走 PUT 字节那条路：真机上那个 500 就出在这里
      server.reply(
        'PUT',
        '/game-saves/uploads/up-1/file',
        const FakeResponse(500, 'Internal Server Error', {
          'X-Request-Id': 'req_header_1',
        }),
      );

      await expectLater(
        MdtbbsCloudSaveApi.putUploadBytes(
          accessToken: 'at',
          session: const CloudSaveUploadSession(
            uploadId: 'up-1',
            url: '/api/v1/game-saves/uploads/up-1/file',
          ),
          bytes: const [1, 2, 3],
        ),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having(
                (error) => error.message,
                'message',
                'Internal Server Error',
              )
              .having((error) => error.requestId, 'requestId', 'req_header_1'),
        ),
      );
    });

    test('空体也认响应头，并写进给用户看的那句话', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        const FakeResponse(500, null, {'X-Trace-Id': 'trace_9'}),
      );

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>()
              .having(
                (error) => error.message,
                'message',
                'HTTP 500 且服务端没给错误详情，request_id trace_9',
              )
              .having((error) => error.requestId, 'requestId', 'trace_9'),
        ),
      );
    });

    test('信封里有就用信封的，响应头只是兜底', () async {
      server.reply(
        'GET',
        '/game-saves/quota',
        const FakeResponse(500, {
          'error': {'code': 'INTERNAL', 'message': '服务器开小差了'},
          'meta': {'request_id': 'req_body'},
        }, {
          'X-Request-Id': 'req_header_2',
        }),
      );

      await expectLater(
        MdtbbsCloudSaveApi.quota(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>().having(
            (error) => error.requestId,
            'requestId',
            'req_body',
          ),
        ),
      );
    });
  });
}
