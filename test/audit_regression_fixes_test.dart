import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/mod_download_task.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/log_share.dart';
import 'package:copper_launcher/util/math/speed_calculate.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  setUp(() {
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

  group('PageTopBarController dispose safety', () {
    test('double dispose and post-dispose setter calls do not throw', () {
      final controller = PageTopBarController();
      controller.setSections(['A']);
      controller.dispose();

      expect(() => controller.dispose(), returnsNormally);
      expect(() => controller.setSuffix('x'), returnsNormally);
      expect(() => controller.setSections(const ['B']), returnsNormally);
      expect(() => controller.setBackHandler(() {}), returnsNormally);
      expect(() => controller.setSectionOptions(const []), returnsNormally);
    });
  });

  group('Windows system proxy scheme parsing', () {
    test('handles host:port, scheme prefix, and per-protocol syntax', () {
      expect(
        CopperIO.resolveWindowsProxyForScheme('127.0.0.1:7890', 'https'),
        '127.0.0.1:7890',
      );
      expect(
        CopperIO.resolveWindowsProxyForScheme('http://127.0.0.1:7890/', 'https'),
        '127.0.0.1:7890',
      );
      expect(
        CopperIO.resolveWindowsProxyForScheme(
          'http=127.0.0.1:7890;https=127.0.0.1:7891;ftp=127.0.0.1:7892',
          'https',
        ),
        '127.0.0.1:7891',
      );
      expect(
        CopperIO.resolveWindowsProxyForScheme(
          'http=http://127.0.0.1:7890;socks=127.0.0.1:7895',
          'https',
        ),
        '127.0.0.1:7890',
      );
      expect(
        CopperIO.resolveWindowsProxyForScheme('socks=127.0.0.1:7895', 'https'),
        isNull,
      );
    });
  });

  group('cio Range probe rejection & chunked missing parent dir', () {
    late HttpServer server;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('copper_audit_cio_');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final payload = Uint8List.fromList(
        List<int>.generate(2 * MB + 16 * KB, (i) => i & 0xff),
      );
      server.listen((request) async {
        final path = request.uri.path;
        if (path == '/html-error-200') {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.html;
          request.response.write('<html><body>Access Denied</body></html>');
          await request.response.close();
          return;
        }
        if (path == '/text-block-200') {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.text;
          request.response.write('rate limit exceeded');
          await request.response.close();
          return;
        }
        if (path == '/chunked-file.bin') {
          request.response.headers.set('Accept-Ranges', 'bytes');
          if (request.method == 'HEAD') {
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.contentLength = payload.length;
            await request.response.close();
            return;
          }
          final rangeHeader = request.headers.value('range');
          if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
            final parts = rangeHeader.substring(6).split('-');
            final start = int.parse(parts[0]);
            final end = parts[1].isEmpty ? payload.length - 1 : int.parse(parts[1]);
            final slice = payload.sublist(start, end + 1);
            request.response.statusCode = HttpStatus.partialContent;
            request.response.headers.set(
              'Content-Range',
              'bytes $start-$end/${payload.length}',
            );
            request.response.headers.contentLength = slice.length;
            request.response.add(slice);
            await request.response.close();
            return;
          }
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentLength = payload.length;
          request.response.add(payload);
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('probeDownloadRate rejects 200 OK HTML and tiny text block pages', () async {
      final base = 'http://${server.address.host}:${server.port}';
      expect(
        await cio.probeDownloadRate('$base/html-error-200', sampleBytes: 64 * KB),
        isNull,
      );
      expect(
        await cio.probeDownloadRate('$base/text-block-200', sampleBytes: 64 * KB),
        isNull,
      );
    });

    test('chunked download automatically creates missing parent directory', () async {
      final base = 'http://${server.address.host}:${server.port}';
      final savePath = p.join(tempDir.path, 'nested', 'maps', 'big_map.msav');
      expect(Directory(p.dirname(savePath)).existsSync(), isFalse);

      await cio.download(
        url: '$base/chunked-file.bin',
        savePath: savePath,
        chunkCount: 2,
      );

      final out = File(savePath);
      expect(out.existsSync(), isTrue);
      expect(out.lengthSync(), 2 * MB + 16 * KB);
    });
  });

  group('SpeedCalculator reset safety', () {
    test('never reports negative or NaN speed when notifier resets to 0', () async {
      final notifier = ValueNotifier<int>(1024 * 1024);
      final speeds = <double>[];
      final calc = SpeedCalculator(
        dataNotifier: notifier,
        interval: const Duration(milliseconds: 25),
        updateCallback: speeds.add,
      );
      addTearDown(calc.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      notifier.value = 2 * 1024 * 1024;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      // 模拟单流 206→200 进度归零
      notifier.value = 0;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      notifier.value = 512 * 1024;
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(speeds, isNotEmpty);
      for (final s in speeds) {
        expect(s.isFinite, isTrue);
        expect(s, greaterThanOrEqualTo(0.0));
      }
    });
  });

  group('extractArchive background Isolate + zip-slip protection', () {
    test('extracts normal entries and skips traversal paths', () async {
      final tempDir = await Directory.systemTemp.createTemp('copper_extract_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final archive = Archive()
        ..addFile(ArchiveFile('jdk/bin/java.txt', 4, [1, 2, 3, 4]))
        ..addFile(ArchiveFile('../escape.txt', 3, [9, 9, 9]));
      final zipBytes = ZipEncoder().encode(archive);
      final zipFile = File(p.join(tempDir.path, 'sample.zip'))
        ..writeAsBytesSync(zipBytes);
      final outDir = p.join(tempDir.path, 'out');

      await extractArchive(zipFile.path, outDir);

      expect(File(p.join(outDir, 'jdk', 'bin', 'java.txt')).existsSync(), isTrue);
      expect(File(p.join(tempDir.path, 'escape.txt')).existsSync(), isFalse);
    });
  });

  group('ModDownloadTask boundary safety', () {
    test('JavaModDownloadTask empty assets fails cleanly without LateInitializationError', () async {
      final tempDir = await Directory.systemTemp.createTemp('copper_mod_dl_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final task = JavaModDownloadTask(
        modListMeta: ModOfficialListEntry(
          repo: 'owner/mod',
          name: 'TestMod',
          internalName: 'test-mod',
          author: 'tester',
          lastUpdated: DateTime(2026),
          stars: 0,
          minGameVersion: '146',
          hasScripts: false,
          hasJava: true,
          description: '',
        ),
        modMeta: ModRelease(
          tag: 'v1.0',
          name: 'v1.0',
          describe: '',
          releaseDate: '2026-01-01T00:00:00Z',
          assets: const [],
        ),
        savePath: tempDir.path,
      );

      await task.runTask();
      expect(task.status, TaskStatus.failed);
    });

    test('ZipModDownloadTask mainAssetIndex == assets.length fails cleanly without RangeError', () async {
      final tempDir = await Directory.systemTemp.createTemp('copper_zip_dl_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final task = ZipModDownloadTask(
        ModOfficialListEntry(
          repo: 'owner/zipmod',
          name: 'ZipMod',
          internalName: 'zip-mod',
          author: 'tester',
          lastUpdated: DateTime(2026),
          stars: 0,
          minGameVersion: '146',
          hasScripts: true,
          hasJava: false,
          description: '',
        ),
        ModRelease(
          tag: 'v1.0',
          name: 'v1.0',
          describe: '',
          releaseDate: '2026-01-01T00:00:00Z',
          assets: [
            GithubApiReleaseAsset(
              name: 'only.zip',
              url: 'https://example.com/only.zip',
              size: 10,
              downloadCount: 0,
            ),
          ],
        ),
        tempDir.path,
        mainAssetIndex: 1,
      );

      await task.runTask();
      expect(task.status, TaskStatus.failed);
    });
  });

  group('copyLogForShare temp directory isolation', () {
    test('copies into copper_log_share subdir', () async {
      final tempDir = await Directory.systemTemp.createTemp('copper_log_src_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      final src = File(p.join(tempDir.path, 'sample.log'))
        ..writeAsStringSync('hello log');
      final copied = copyLogForShare(src, fileName: 'audit-test-sample.log');
      addTearDown(() {
        if (copied.existsSync()) copied.deleteSync();
      });

      expect(copied.existsSync(), isTrue);
      expect(p.basename(p.dirname(copied.path)), 'copper_log_share');
      expect(copied.readAsStringSync(), 'hello log');
    });
  });
}
