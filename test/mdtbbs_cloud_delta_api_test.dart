import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_cloud_save_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'mdtbbs_fixtures.dart';

/// 文件级差量上传的新 API：请求形状 / 解析 / 下载
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late FakeMdtbbsServer server;
  final shaA = List.filled(64, 'a').join();
  final shaB = List.filled(64, 'b').join();

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    await server.close();
  });

  test('checkBlobs 解析 exists / missing', () async {
    server.reply(
      'POST',
      '/game-saves/blobs/check',
      FakeResponse.ok({
        'exists': [shaA],
        'missing': [shaB],
      }),
    );

    final result = await MdtbbsCloudSaveApi.checkBlobs(
      accessToken: 'at',
      sha256: [shaA, shaB],
    );

    expect(result.exists, {shaA});
    expect(result.missing, {shaB});
    final body = server
        .requestsTo('/game-saves/blobs/check')
        .single
        .json;
    expect(body['sha256'], [shaA, shaB]);
  });

  test('blob 上传会话 / PUT 字节', () async {
    server.reply(
      'POST',
      '/game-saves/blobs',
      FakeResponse.ok({
        'upload_id': 'upload-1',
        'upload': {
          'url': '/api/v1/game-saves/blobs/uploads/upload-1/file',
          'headers': {'Content-Type': 'application/octet-stream'},
        },
      }),
    );
    server.reply(
      'PUT',
      '/game-saves/blobs/uploads/upload-1/file',
      FakeResponse.ok(null),
    );

    final upload = await MdtbbsCloudSaveApi.createBlobUpload(
      accessToken: 'at',
      sha256: shaA,
      size: 3,
    );
    expect(upload.uploadId, 'upload-1');
    expect(upload.noUploadRequired, isFalse);

    await MdtbbsCloudSaveApi.putBlobBytes(
      accessToken: 'at',
      upload: upload,
      bytes: Uint8List.fromList([1, 2, 3]),
    );
    final put = server
        .requestsTo('/game-saves/blobs/uploads/upload-1/file')
        .single;
    expect(put.bodyBytes, [1, 2, 3]);
  });

  test('manifest 快照创建 / 读取 / 按 blob 下载', () async {
    final manifest = CloudSaveManifestPayload(
      files: [
        CloudSaveManifestFile(path: 'saves/0.msav', size: 3, sha256: shaA),
      ],
      game: {'version': 'v160.7', 'build': 8},
    );
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots',
      FakeResponse.ok({
        'id': 'snap-1',
        'format': 'manifest',
        'file_count': 1,
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-1/manifest',
      FakeResponse.ok({
        'format': 'copper-save-manifest-v1',
        'files': [
          {'path': 'saves/0.msav', 'size': 3, 'sha256': shaA},
        ],
        'game': {'version': 'v160.7', 'build': 8},
      }),
    );
    server.reply(
      'POST',
      '/game-saves/slot-1/snapshots/snap-1/blobs/download',
      FakeResponse.ok({
        'downloads': [
          {
            'path': 'saves/0.msav',
            'size': 3,
            'sha256': shaA,
            'download': {
              'url':
                  '/api/v1/game-saves/slot-1/snapshots/snap-1/blobs/$shaA/file',
              'headers': <String, String>{},
            },
          },
        ],
      }),
    );
    server.reply(
      'GET',
      '/game-saves/slot-1/snapshots/snap-1/blobs/$shaA/file',
      FakeResponse(200, [1, 2, 3]),
    );

    final snapshot = await MdtbbsCloudSaveApi.createManifestSnapshot(
      accessToken: 'at',
      slotId: 'slot-1',
      manifest: manifest,
      baseSnapshotId: 'snap-0',
    );
    expect(snapshot?.id, 'snap-1');
    expect(snapshot?.format, 'manifest');
    final create = server
        .requestsTo('/game-saves/slot-1/snapshots')
        .single;
    expect(create.json['manifest']['files'], hasLength(1));
    expect(create.json['base_snapshot_id'], 'snap-0');
    expect(create.headers.containsKey('idempotency-key'), isTrue);

    final remote = await MdtbbsCloudSaveApi.manifest(
      accessToken: 'at',
      slotId: 'slot-1',
      snapshotId: 'snap-1',
    );
    expect(remote.files.single.path, 'saves/0.msav');
    expect(remote.game?['version'], 'v160.7');

    final downloads = await MdtbbsCloudSaveApi.blobDownloads(
      accessToken: 'at',
      slotId: 'slot-1',
      snapshotId: 'snap-1',
      sha256: [shaA],
    );
    expect(downloads.single.sha256, shaA);
    expect(downloads.single.path, 'saves/0.msav');

    final dir = Directory.systemTemp.createTempSync('cloud_blob_download');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final target = p.join(dir.path, '0.msav');
    await MdtbbsCloudSaveApi.downloadBlobFile(
      accessToken: 'at',
      download: downloads.single,
      savePath: target,
    );
    expect(File(target).readAsBytesSync(), [1, 2, 3]);
  });
}
