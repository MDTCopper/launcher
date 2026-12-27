import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestTask extends Task {
  _TestTask(this._body, {String title = '测试任务'}) : _title = title;

  final String _title;
  final Future<void> Function(_TestTask self) _body;

  @override
  String get displayTitle => _title;

  @override
  Future<void> runTask() => _body(this);
}

void main() {
  group('CopperIO.describeError', () {
    final req = RequestOptions(path: 'https://example.com/jdk.zip');

    test('ChunkDownloadFailed 输出清晰的分块失败或低速原因，而非取消', () {
      final lowSpeedCause = DioException(
        requestOptions: req,
        type: DioExceptionType.receiveTimeout,
        message: '下载速率过低（持续 20s 低于阈值）',
      );
      final lowSpeedErr = ChunkDownloadFailed(
        2,
        'receiveTimeout',
        cause: lowSpeedCause,
      );
      final lowSpeedText = CopperIO.describeError(lowSpeedErr);
      expect(lowSpeedText, contains('速率过低'));
      expect(lowSpeedText, isNot(contains('cancelled')));

      final timeoutCause = DioException(
        requestOptions: req,
        type: DioExceptionType.receiveTimeout,
      );
      final timeoutErr = ChunkDownloadFailed(
        2,
        'receiveTimeout',
        cause: timeoutCause,
      );
      final timeoutText = CopperIO.describeError(timeoutErr);
      expect(timeoutText, contains('分块 3 失败'));
      expect(timeoutText, contains('接收数据超时'));
      expect(timeoutText, isNot(contains('cancelled')));
    });

    test('receiveTimeout 区分普通空闲超时与低速中止', () {
      final idle = DioException(
        requestOptions: req,
        type: DioExceptionType.receiveTimeout,
      );
      expect(CopperIO.describeError(idle), contains('接收数据超时'));

      final lowSpeed = DioException(
        requestOptions: req,
        type: DioExceptionType.receiveTimeout,
        message: '速率过低（已连续 30s 过慢）',
      );
      expect(CopperIO.describeError(lowSpeed), contains('速率过低'));
    });

    test('DioExceptionType.cancel 仅在用户确实取消时提示已取消，否则标识为非用户主动取消', () {
      final userCancel = CancelToken()..cancel('user');
      final err = DioException.requestCancelled(
        requestOptions: req,
        reason: 'cancelled',
      );

      expect(
        CopperIO.describeError(err, cancelToken: userCancel),
        equals('已取消'),
      );

      final notUserCancel = CancelToken();
      final internalText = CopperIO.describeError(
        err,
        cancelToken: notUserCancel,
      );
      expect(internalText, contains('非用户主动取消'));
      expect(internalText, isNot(contains('manually cancelled')));
    });

    test('常见网络与本地 IO 错误输出中文原因', () {
      final connTimeout = DioException(
        requestOptions: req,
        type: DioExceptionType.connectionTimeout,
      );
      expect(CopperIO.describeError(connTimeout), contains('连接超时'));

      final badResp = DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: req, statusCode: 503),
      );
      expect(CopperIO.describeError(badResp), contains('HTTP 503'));

      final fsErr = DioException(
        requestOptions: req,
        type: DioExceptionType.unknown,
        error: const FileSystemException('No space left on device'),
      );
      expect(CopperIO.describeError(fsErr), contains('文件写入失败'));
    });
  });

  group('CopperIO.download 分块失败不产生误导性 cancel 异常并保留断点文件', () {
    test('单分块失败触发内部中止时保留真实 ChunkDownloadFailed 且记录明细日志', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async => server.close(force: true));

      // 8 MiB 触发多分块并发
      const totalBytes = 8 * 1024 * 1024;
      final chunkData = List<int>.filled(16 * 1024, 0x41);

      server.listen((HttpRequest request) async {
        if (request.method == 'HEAD') {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
          request.response.headers.set(
            HttpHeaders.contentLengthHeader,
            totalBytes,
          );
          await request.response.close();
          return;
        }

        final range = request.headers.value(HttpHeaders.rangeHeader);
        if (range != null && range.startsWith('bytes=0-')) {
          // 首块直接返回 503（非 206），触发分块硬失败
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }

        // 其他兄弟分块保持慢速流式响应，确保首块失败调用 abortToken.cancel() 时兄弟仍在飞行中
        var start = 0;
        var end = totalBytes - 1;
        if (range != null && range.startsWith('bytes=')) {
          final parts = range.substring(6).split('-');
          start = int.tryParse(parts[0]) ?? 0;
          end = int.tryParse(parts[1]) ?? (totalBytes - 1);
        }
        final length = end - start + 1;
        request.response.statusCode = HttpStatus.partialContent;
        request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/$totalBytes',
        );
        request.response.headers.set(HttpHeaders.contentLengthHeader, length);

        try {
          var sent = 0;
          while (sent < length) {
            final toSend = (length - sent) < chunkData.length
                ? (length - sent)
                : chunkData.length;
            request.response.add(
              toSend == chunkData.length
                  ? chunkData
                  : chunkData.sublist(0, toSend),
            );
            await request.response.flush();
            sent += toSend;
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
          await request.response.close();
        } catch (_) {
          // 客户端中止连接属于预期
        }
      });

      final tempDir = await Directory.systemTemp.createTemp('cio_chunk_err_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });
      final savePath = '${tempDir.path}${Platform.pathSeparator}jdk17.zip';
      final cancelToken = CancelToken();
      final logs = <(DownloadLogLevel, String, String?)>[];

      config = AppConfig(version: 'test');
      final cio = CopperIO();

      Object? caught;
      try {
        await cio.download(
          url: 'http://127.0.0.1:${server.port}/jdk17.zip',
          savePath: savePath,
          chunkCount: 4,
          cancelToken: cancelToken,
          deleteOnError: false,
          onLog: (step, {level = DownloadLogLevel.info, detail}) {
            logs.add((level, step, detail));
          },
        );
      } catch (e) {
        caught = e;
      }

      expect(caught, isNotNull);
      // 关键断言：必须是 ChunkDownloadFailed，绝不能被兄弟分块的 abortToken.cancel() 覆盖成 DioExceptionType.cancel
      expect(caught, isA<ChunkDownloadFailed>(), reason: 'caught=$caught');
      expect(
        CopperIO.describeError(caught!, cancelToken: cancelToken),
        isNot(contains('manually cancelled')),
      );

      // 关键断言：deleteOnError: false 时 .part 断点文件被保留
      expect(File('$savePath.part').existsSync(), isTrue, reason: 'caught=$caught logs=$logs');

      // 关键断言：onLog 收到了开始、分块模式与失败的明细日志
      expect(logs, isNotEmpty);
      expect(
        logs.any((l) => l.$2.contains('分块') || (l.$3?.contains('分块') ?? false)),
        isTrue,
        reason: 'logs=$logs',
      );
      expect(logs.any((l) => l.$1 == DownloadLogLevel.error), isTrue);
    });
  });

  group('Task 日志与诊断导出', () {
    test('logDownloadEvent 映射到 flowLogs，startAsync 记录耗时与格式化异常', () async {
      final task = _TestTask((self) async {
        self.logDownloadEvent(
          '发起下载',
          level: DownloadLogLevel.info,
          detail: '目标：jdk17.zip',
        );
        self.logDownloadEvent(
          '分块 #1 重试',
          level: DownloadLogLevel.warning,
          detail: '接收数据超时',
        );
        throw DioException(
          requestOptions: RequestOptions(path: 'https://example.com/jdk.zip'),
          type: DioExceptionType.receiveTimeout,
        );
      }, title: '下载 Java 17');

      await expectLater(
        () => task.startAsync(),
        throwsA(isA<DioException>()),
      );

      expect(task.status, TaskStatus.failed);
      expect(task.flowLogs.any((e) => e.step == '发起下载'), isTrue);
      expect(
        task.flowLogs.any(
          (e) =>
              e.step == '分块 #1 重试' &&
              e.level == TaskFlowLogLevel.warning &&
              (e.detail?.contains('接收数据超时') ?? false),
        ),
        isTrue,
      );
      expect(
        task.flowLogs.any(
          (e) =>
              e.step.startsWith('执行异常') &&
              (e.detail?.contains('接收数据超时') ?? false),
        ),
        isTrue,
      );

      final report = task.exportDiagnosticReport();
      expect(report, contains('下载 Java 17'));
      expect(report, contains('发起下载'));
      expect(report, contains('接收数据超时'));
      expect(report, isNot(contains('manually cancelled')));
    });

    test('正常完成任务记录完成耗时', () async {
      final task = _TestTask((self) async {
        self.addFlowLog('执行核心步骤', detail: '校验通过');
        self.status = TaskStatus.completed;
      });

      await task.startAsync();

      expect(task.status, TaskStatus.completed);
      final doneLog = task.flowLogs.lastWhere((e) => e.step == '任务完成');
      expect(doneLog.detail, contains('耗时'));
    });
  });
}
