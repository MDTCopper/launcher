import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/github_mirror.dart';
import 'package:copper_launcher/util/io/mirror_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mirror = GithubMirror.instance;
  const githubUrl =
      'https://github.com/Anuken/Mindustry/releases/download/v159.7/Mindustry.jar';

  setUp(() {
    mirror.debugReset();
    config = AppConfig(
      version: 'test',
      versionOptions: VersionOptions(
        selectedVersionId: null,
        versionFolds: const [],
      ),
      setting: Setting.fromJson({}),
    );
    cio.disableProxy();
  });

  group('下载吞吐记忆与普通请求可达记忆隔离', () {
    test('普通请求 markDirectOk 不污染大文件下载的吞吐探测状态', () {
      mirror.markDirectOk(githubUrl);

      expect(mirror.isDirectVerified(githubUrl), isTrue);
      expect(
        mirror.isDirectVerified(githubUrl, forDownload: true),
        isFalse,
        reason: '普通小请求直连成功不能让大文件下载跳过吞吐探测',
      );
    });

    test('下载直连胜出后才记下载直连可用，且镜像偏好只影响下载不连累普通请求', () {
      mirror.markMirrorPreferred(githubUrl, forDownload: true);
      expect(mirror.shouldPreferMirror(githubUrl, forDownload: true), isTrue);
      expect(mirror.shouldPreferMirror(githubUrl), isFalse);

      mirror.markDirectOk(githubUrl, forDownload: true);
      expect(mirror.isDirectVerified(githubUrl, forDownload: true), isTrue);
      expect(mirror.shouldPreferMirror(githubUrl, forDownload: true), isFalse);

      mirror.markDirectFailed(githubUrl);
      expect(mirror.isDirectVerified(githubUrl, forDownload: true), isFalse);
      expect(mirror.isDirectVerified(githubUrl), isFalse);
    });

    test('下载吞吐记忆过 TTL 后失效并重新探测', () {
      mirror.debugMarkDownloadDirectOk(
        MirrorFamily.github,
        DateTime.now().subtract(const Duration(minutes: 4)),
      );
      expect(mirror.isDirectVerified(githubUrl, forDownload: true), isFalse);

      mirror.debugMarkDownloadMirrorPreferred(
        MirrorFamily.github,
        DateTime.now().subtract(const Duration(minutes: 4)),
      );
      expect(mirror.shouldPreferMirror(githubUrl, forDownload: true), isFalse);
    });
  });

  group('raceReachableWithCancel 竞速与取消联动', () {
    test('先完成者胜出并立刻取消输家令牌', () async {
      final tokens = <String, CancelToken>{};
      final winner = await cio.raceReachableWithCancel(
        ['slow-direct', 'fast-mirror'],
        (candidate, token) async {
          tokens[candidate] = token;
          if (candidate == 'fast-mirror') {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return true;
          }
          await Future<void>.delayed(const Duration(seconds: 5));
          return !token.isCancelled;
        },
      );

      expect(winner, 'fast-mirror');
      expect(tokens['fast-mirror']?.isCancelled, isFalse);
      expect(tokens['slow-direct']?.isCancelled, isTrue);
    });

    test('外部取消令牌会中止所有候选探测并返回 null', () async {
      final parentCancel = CancelToken();
      final childTokens = <CancelToken>[];

      final future = cio.raceReachableWithCancel(
        ['a', 'b'],
        (candidate, token) async {
          childTokens.add(token);
          await Future<void>.delayed(const Duration(seconds: 5));
          return !token.isCancelled;
        },
        cancelToken: parentCancel,
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      parentCancel.cancel('user-cancel');

      expect(await future, isNull);
      expect(childTokens.every((t) => t.isCancelled), isTrue);
    });
  });

  group('Range 样片吞吐探测（本地真实 HTTP 仿真）', () {
    late HttpServer server;
    var serverBytesSentOnNonRange = 0;

    setUp(() async {
      serverBytesSentOnNonRange = 0;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final path = request.uri.path;
        if (path == '/fast-head-slow-body') {
          // 响应头立即返回，但正文限速到 ~32KB/s，模拟直连 RTT 快但下载慢
          request.response.statusCode = HttpStatus.partialContent;
          request.response.headers.set('Accept-Ranges', 'bytes');
          request.response.headers.set('Content-Range', 'bytes 0-131071/1048576');
          request.response.headers.contentLength = 128 * KB;
          await request.response.flush();
          final chunk = Uint8List(4 * KB);
          try {
            for (var i = 0; i < 32; i++) {
              request.response.add(chunk);
              await request.response.flush();
              await Future<void>.delayed(const Duration(milliseconds: 120));
            }
          } catch (_) {}
          try {
            await request.response.close();
          } catch (_) {}
          return;
        }

        if (path == '/slow-head-fast-body') {
          // 响应头慢 150ms，但正文满速写出 128KB，模拟镜像多一跳但带宽高
          await Future<void>.delayed(const Duration(milliseconds: 150));
          request.response.statusCode = HttpStatus.partialContent;
          request.response.headers.set('Accept-Ranges', 'bytes');
          request.response.headers.set('Content-Range', 'bytes 0-131071/1048576');
          request.response.headers.contentLength = 128 * KB;
          request.response.add(Uint8List(128 * KB));
          await request.response.close();
          return;
        }

        if (path == '/non-range-huge') {
          // 忽略 Range 回 200 试图吐 4MB，验证探测收满 64KB 后立即断开
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentLength = 4 * MB;
          final chunk = Uint8List(32 * KB);
          try {
            for (var i = 0; i < 128; i++) {
              request.response.add(chunk);
              serverBytesSentOnNonRange += chunk.length;
              await request.response.flush();
              await Future<void>.delayed(const Duration(milliseconds: 15));
            }
          } catch (_) {}
          try {
            await request.response.close();
          } catch (_) {}
          return;
        }

        if (path == '/error-502') {
          request.response.statusCode = HttpStatus.badGateway;
          request.response.write('bad gateway');
          await request.response.close();
          return;
        }

        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('首包快但正文慢的直连会输给首包略慢但吞吐高的镜像', () async {
      final base = 'http://${server.address.host}:${server.port}';
      final slowDirectUrl = '$base/fast-head-slow-body';
      final fastMirrorUrl = '$base/slow-head-fast-body';

      final winner = await cio.raceReachableWithCancel(
        [slowDirectUrl, fastMirrorUrl],
        (candidate, token) => cio.probeDownloadSample(
          candidate,
          cancelToken: token,
          sampleBytes: 128 * KB,
        ),
      );

      expect(winner, fastMirrorUrl);
    });

    test('服务端忽略 Range 回 200 整包时收满样片即断开，不会拉完整份大文件', () async {
      final url = 'http://${server.address.host}:${server.port}/non-range-huge';
      final rate = await cio.probeDownloadRate(
        url,
        sampleBytes: 64 * KB,
      );

      expect(rate, isNotNull);
      expect(rate!, greaterThan(0));
      expect(serverBytesSentOnNonRange, lessThan(2 * MB));
    });

    test('502 等坏节点不会被样片探测判成可用', () async {
      final url = 'http://${server.address.host}:${server.port}/error-502';
      final rate = await cio.probeDownloadRate(url, sampleBytes: 64 * KB);
      expect(rate, isNull);
    });
  });
}
