import 'package:copper_launcher/domain/android_background_download.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDownloadTask extends Task {
  _FakeDownloadTask({
    required String id,
    required this.title,
    this.keepAlive = true,
  }) : super(id: id);

  final String title;
  final bool keepAlive;
  bool canceled = false;

  @override
  bool get keepsAliveInBackground => keepAlive;

  @override
  String get displayTitle => title;

  @override
  void cancel() {
    canceled = true;
    super.cancel();
  }

  @override
  Future<void> runTask() async {}
}

void main() {
  test('单任务下载启动通知、请求一次权限并在完成后撤掉通知附带摘要', () async {
    var now = DateTime(2026, 12, 18, 20, 0, 0);
    final updates = <(String, String, int)>[];
    final stops = <(String?, String?)>[];
    var permissionCalls = 0;

    final controller = AndroidBackgroundDownload.forTest(
      onUpdate: (title, subtitle, permille) async {
        updates.add((title, subtitle, permille));
      },
      onStop: (title, text) async {
        stops.add((title, text));
      },
      onRequestPermission: () async {
        permissionCalls++;
      },
      now: () => now,
    );

    final task = _FakeDownloadTask(id: 'dl-1', title: 'Mindustry v160.8');
    task.status = TaskStatus.process;
    task.progress = 0.25;
    task.setTransferProgress(
      const TaskTransferProgress(
        doneBytes: 25 * 1024 * 1024,
        totalBytes: 100 * 1024 * 1024,
        bytesPerSecond: 5 * 1024 * 1024,
      ),
    );

    controller.sync([task]);
    expect(permissionCalls, 1);
    expect(updates.length, 1);
    expect(updates.first.$1, 'Mindustry v160.8');
    expect(updates.first.$2, contains('25.0 MB / 100.0 MB'));
    expect(updates.first.$2, contains('5.0 MB/s'));
    expect(updates.first.$3, 250);

    // 450ms 内高频更新被节流
    now = now.add(const Duration(milliseconds: 200));
    task.progress = 0.40;
    controller.sync([task]);
    expect(updates.length, 1);

    // 超过节流窗口后放行且不再重复申请权限
    now = now.add(const Duration(milliseconds: 400));
    task.progress = 0.50;
    controller.sync([task]);
    expect(updates.length, 2);
    expect(updates.last.$3, 500);
    expect(permissionCalls, 1);

    // 完成收尾：撤掉常驻通知并给出完成摘要
    task.status = TaskStatus.completed;
    controller.sync([task]);
    expect(stops.length, 1);
    expect(stops.first.$1, '下载完成：Mindustry v160.8');
    expect(stops.first.$2, isNotNull);
  });

  test('多任务并发下载聚合总进度与总速率', () async {
    final now = DateTime(2026, 12, 18, 20, 0, 0);
    final updates = <(String, String, int)>[];

    final controller = AndroidBackgroundDownload.forTest(
      onUpdate: (title, subtitle, permille) async {
        updates.add((title, subtitle, permille));
      },
      onStop: (_, _) async {},
      onRequestPermission: () async {},
      now: () => now,
    );

    final t1 = _FakeDownloadTask(id: 'm1', title: '模组 A')
      ..status = TaskStatus.process
      ..progress = 0.2
      ..setTransferProgress(
        const TaskTransferProgress(doneBytes: 100, bytesPerSecond: 2 * 1024 * 1024),
      );
    final t2 = _FakeDownloadTask(id: 'm2', title: '模组 B')
      ..status = TaskStatus.process
      ..progress = 0.6
      ..setTransferProgress(
        const TaskTransferProgress(doneBytes: 200, bytesPerSecond: 3 * 1024 * 1024),
      );
    final nonDownload = _FakeDownloadTask(
      id: 'other',
      title: '蓝图渲染',
      keepAlive: false,
    )..status = TaskStatus.process;

    controller.sync([t1, t2, nonDownload]);
    expect(updates.length, 1);
    expect(updates.first.$1, '正在后台下载 · 2 项任务');
    expect(updates.first.$2, contains('5.0 MB/s'));
    expect(updates.first.$3, 400);
  });

  test('非后台下载任务不触发通知，通知栏取消仅中止下载任务且不弹完成摘要', () async {
    final now = DateTime(2026, 12, 18, 20, 0, 0);
    final updates = <(String, String, int)>[];
    final stops = <(String?, String?)>[];

    final controller = AndroidBackgroundDownload.forTest(
      onUpdate: (title, subtitle, permille) async {
        updates.add((title, subtitle, permille));
      },
      onStop: (title, text) async {
        stops.add((title, text));
      },
      onRequestPermission: () async {},
      now: () => now,
    );

    final nonDownload = _FakeDownloadTask(
      id: 'other',
      title: '普通任务',
      keepAlive: false,
    )..status = TaskStatus.process;

    controller.sync([nonDownload]);
    expect(updates, isEmpty);

    final dl = _FakeDownloadTask(id: 'dl', title: 'Java 17')
      ..status = TaskStatus.process;
    controller.sync([dl, nonDownload]);
    expect(updates.length, 1);

    controller.handleNotificationCancel([dl, nonDownload]);
    expect(dl.canceled, isTrue);
    expect(nonDownload.canceled, isFalse);

    controller.sync([dl, nonDownload]);
    expect(stops.length, 1);
    expect(stops.first.$1, isNull);
    expect(stops.first.$2, isNull);
  });
}
