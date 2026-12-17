import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';

/// 下载预算：把「四层重试相乘」收成有限的次数 / 停滞上限 / 总时限
void main() {
  group('尝试次数', () {
    test('上限内放行，超了抛预算异常且「没开始的那次」不计入次数', () {
      final budget = DownloadBudget();

      for (var i = 0; i < 10; i++) {
        budget.noteAttempt('第 $i 次');
      }
      expect(budget.attempts, 10);

      expect(
        () => budget.noteAttempt('第 11 次'),
        throwsA(
          isA<DownloadBudgetExceeded>().having(
            (e) => e.reason,
            'reason',
            contains('尝试次数过多'),
          ),
        ),
      );
      expect(budget.attempts, 10, reason: '抛出那次一次请求都没发，不能算进去');
    });

    test('预算异常的消息能让用户看懂（含次数、用时与下一步）', () {
      final budget = DownloadBudget();
      DownloadBudgetExceeded? error;
      try {
        for (var i = 0; i < 11; i++) {
          budget.noteAttempt('整单重来');
        }
      } on DownloadBudgetExceeded catch (e) {
        error = e;
      }

      final text = error!.toString();
      expect(text, contains('下载已停止'));
      expect(text, contains('10 次'));
      expect(text, contains('重新开始即可'));
      expect(text, contains('整单重来'));
    });
  });

  group('停滞判定', () {
    test('开始新路由（还没收到字节）会重置停滞计时', () {
      final budget = DownloadBudget();
      budget.lastProgressAt = DateTime.now().subtract(
        const Duration(seconds: 80),
      );

      budget.notePhaseStart();
      budget.checkStall('应当放行：刚开始一条新路由');
    });

    test('已经收到过字节就不重置（避免用新路由掩盖真停滞）', () {
      final budget = DownloadBudget();
      budget.noteProgress(1024);
      final afterProgress = budget.lastProgressAt;
      budget.lastProgressAt = DateTime.now().subtract(
        const Duration(seconds: 100),
      );

      budget.notePhaseStart();
      expect(budget.lastProgressAt, isNot(afterProgress));
      expect(
        () => budget.checkStall('已收过字节后又停了 100 秒'),
        throwsA(isA<DownloadBudgetExceeded>()),
      );
    });

    test('进度归零后新进度能重新刷新计时', () {
      final budget = DownloadBudget();
      budget.noteProgress(1024);
      budget.resetProgress();
      budget.lastProgressAt = DateTime.now().subtract(
        const Duration(seconds: 100),
      );

      budget.noteProgress(10);
      expect(
        DateTime.now().difference(budget.lastProgressAt).inSeconds,
        lessThan(5),
        reason: '重下归零后 10 字节也是真进展',
      );
    });

    test('有进展就重置停滞计时', () {
      final budget = DownloadBudget();
      budget.lastProgressAt = DateTime.now().subtract(
        const Duration(seconds: 120),
      );

      budget.noteProgress(1024);
      budget.checkStall('应当放行：刚刚有进展');

      expect(
        DateTime.now().difference(budget.lastProgressAt).inSeconds,
        lessThan(5),
      );
    });

    test('字节数没变不算进展（重复上报不刷新计时）', () {
      final budget = DownloadBudget();
      final before = budget.lastProgressAt;

      budget.noteProgress(0);
      budget.noteProgress(0);

      expect(budget.lastProgressAt, before);
    });

    test('超过停滞上限就抛，且原因带秒数', () {
      final budget = DownloadBudget();
      budget.lastProgressAt = DateTime.now().subtract(
        const Duration(seconds: 100),
      );

      expect(
        () => budget.checkStall('分块 3 重试'),
        throwsA(
          isA<DownloadBudgetExceeded>()
              .having((e) => e.phase, 'phase', '分块 3 重试')
              .having((e) => e.reason, 'reason', contains('没有任何新数据')),
        ),
      );
    });
  });

  group('按体积放宽总时限', () {
    test('大文件把 deadline 往后推，小文件不动', () {
      final budget = DownloadBudget();
      final initial = budget.deadline;

      budget.applySize(1024);
      expect(budget.deadline, initial, reason: '小文件不该改时限');

      budget.applySize(200 * 1024 * 1024);
      expect(budget.deadline.isAfter(initial), isTrue);
    });

    test('用户限速低于 48KB/s 时按限速估（否则会被自己设的限速逼到超时）', () {
      final slow = DownloadBudget();
      slow.applySize(16 * 1024 * 1024, speedLimit: 20 * 1024);
      final normal = DownloadBudget();
      normal.applySize(16 * 1024 * 1024);

      expect(
        slow.deadline.isAfter(normal.deadline),
        isTrue,
        reason: '限速 20KB/s 的估算时限要比 48KB/s 的长',
      );
    });
  });
}
