import 'dart:io';

import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';

///下载失败时的错误出口：直连与镜像两半的原因都要带上，
///别让「无可用镜像节点」把直连的真因吞掉
void main() {
  group('错误合成', () {
    test('直连是 DioException 时保持类型，消息里补上镜像那半', () {
      final direct = DioException(
        requestOptions: RequestOptions(path: 'https://github.com/a'),
        type: DioExceptionType.connectionTimeout,
      );
      const mirrorError = MirrorUnavailable(
        null,
        reason: '没有测通的镜像节点（6 个候选全部探测失败）',
      );

      final combined = combineRouteFailure(direct, mirrorError);

      expect(combined, isA<DioException>());
      final result = combined as DioException;
      expect(result.type, DioExceptionType.connectionTimeout);
      expect(result.message, contains('connectionTimeout'));
      expect(result.message, contains('没有测通的镜像节点'));
      expect(isTransportFailure(result), isTrue, reason: '上层照旧按网络错误提示');
    });

    test('节点逐个失败时，消息里带上每个节点与原因', () {
      const mirrorError = MirrorUnavailable(
        null,
        attempts: [
          (node: 'https://gh-a/', reason: 'connectionTimeout'),
          (node: 'https://gh-b/', reason: 'HTTP 429'),
        ],
      );

      expect(
        mirrorError.toString(),
        '镜像节点全部失败（https://gh-a/ connectionTimeout、https://gh-b/ HTTP 429）',
      );
    });

    test('没有候选时给一句能看懂的原因', () {
      const mirrorError = MirrorUnavailable(null, reason: '没有可用的镜像节点（一个都没配置）');
      expect(mirrorError.toString(), '没有可用的镜像节点（一个都没配置）');
    });

    test('直连不是 DioException 时原样返回，别伪装成网络错误', () {
      final original = FileSystemException('写盘失败');
      final combined = combineRouteFailure(
        original,
        const MirrorUnavailable(null, reason: '镜像未启用'),
      );
      expect(identical(combined, original), isTrue);
    });

    test('错误日志里的 dio 描述带消息，不只剩一个类型名', () {
      final error = DioException(
        requestOptions: RequestOptions(path: 'https://github.com/a'),
        type: DioExceptionType.connectionTimeout,
        message: '直连 connectionTimeout；镜像节点全部失败（https://gh-a/ HTTP 502）',
      );
      final text = dioFailureText(error);
      expect(text, contains('connectionTimeout'));
      expect(text, contains('https://gh-a/ HTTP 502'));
    });

    test('没有消息时退回类型名', () {
      final error = DioException(
        requestOptions: RequestOptions(path: 'https://github.com/a'),
        type: DioExceptionType.badResponse,
      );
      expect(dioFailureText(error), 'badResponse');
    });

    test('镜像那半是预算用尽时原样返回预算异常，不被合成成网络错误', () {
      final direct = DioException(
        requestOptions: RequestOptions(path: 'https://github.com/a'),
        type: DioExceptionType.connectionTimeout,
      );
      final budget = DownloadBudgetExceeded(
        attempts: 10,
        elapsed: const Duration(minutes: 3),
        phase: '整单重来',
        reason: '尝试次数过多',
      );

      final combined = combineRouteFailure(direct, budget);

      expect(identical(combined, budget), isTrue, reason: '上层要靠类型决定保不保 .part');
    });
  });

  group('分块失败要不要换镜像（与单流同口径）', () {
    test('GitHub 403（匿名限流）在分块路也该回退镜像', () {
      final cause = DioException(
        requestOptions: RequestOptions(
          path: 'https://raw.githubusercontent.com/a',
        ),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(
            path: 'https://raw.githubusercontent.com/a',
          ),
          statusCode: 403,
        ),
      );
      final chunkFailure = ChunkDownloadFailed(0, 'badResponse', cause: cause);

      expect(
        shouldFallbackToMirror(
          chunkFailure,
          'https://raw.githubusercontent.com/a',
        ),
        isTrue,
      );
    });

    test('非 GitHub 的 403 不回退（换源也一样）', () {
      final cause = DioException(
        requestOptions: RequestOptions(path: 'https://example.com/a'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: 'https://example.com/a'),
          statusCode: 403,
        ),
      );
      final chunkFailure = ChunkDownloadFailed(0, 'badResponse', cause: cause);

      expect(
        shouldFallbackToMirror(chunkFailure, 'https://example.com/a'),
        isFalse,
      );
    });
  });
}
