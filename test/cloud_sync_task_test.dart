import 'dart:async';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';

/// 云存档自动同步的任务卡片：状态机、进度、取消
void main() {
  CloudSyncTask build({
    CloudSyncDirection direction = CloudSyncDirection.upload,
    String versionTag = 'v8 Build 160.5',
    required Future<String> Function(CloudSyncTask task) onRun,
  }) =>
      CloudSyncTask(direction: direction, versionTag: versionTag, onRun: onRun);

  test('跑完一轮：进度到 1、状态已完成、拿得到那句结果', () async {
    final sync = build(
      onRun: (task) async {
        task.setPhase('打包本机存档');
        task.acceptBytes(50, 100);
        expect(task.progress, 0.5);
        return '已上传 50 字节';
      },
    );

    expect(sync.status, TaskStatus.pending);
    await sync.runTask();

    expect(sync.status, TaskStatus.completed);
    expect(sync.succeeded, isTrue);
    expect(sync.progress, 1.0);
    expect(sync.result, '已上传 50 字节');
    expect(sync.error, isNull);
  });

  test('失败：状态失败、结果留着那句话、原始异常给调用方分类', () async {
    final boom = StateError('网络断了');
    final sync = build(onRun: (_) async => throw boom);

    await sync.runTask();

    expect(sync.status, TaskStatus.failed);
    expect(sync.succeeded, isFalse);
    expect(sync.result, contains('网络断了'));
    expect(sync.error, same(boom));
  });

  test('取消：状态是已取消（不被失败覆盖）、取消令牌发出去、done 不挂住', () async {
    final sync = build(onRun: (_) async => throw StateError('cancelled'));
    sync.cancel();

    expect(sync.status, TaskStatus.cancel);
    expect(sync.cancelToken.isCancelled, isTrue);

    await sync.runTask();
    expect(sync.status, TaskStatus.cancel, reason: '用户按的取消不该被改写成失败');
    await sync.done; // 不挂住
  });

  test('取消不等于收尾：写盘还在跑时 done 不能提前完成', () async {
    final writing = Completer<void>();
    final sync = build(
      onRun: (task) async {
        // 模拟已经进入写存档：取消令牌发了也照样写完
        await writing.future;
        return '写入 3 份';
      },
    );
    final running = sync.runTask();
    await Future<void>.delayed(Duration.zero);

    sync.cancel();
    var done = false;
    unawaited(sync.done.then((_) => done = true));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(done, isFalse, reason: '写盘没结束就不能让等 done 的一方放行启动');

    writing.complete();
    await running;
    await Future<void>.delayed(Duration.zero);
    expect(sync.status, TaskStatus.cancel, reason: '收尾正常也不把取消改成已完成');
    expect(done, isTrue);
  });

  test('登出 / 换号就取消同步任务', () async {
    final running = Completer<void>();
    final sync = build(
      onRun: (task) async {
        await running.future;
        return '写完了';
      },
    );
    AccountManager.instance.snapshot.value = const AccountSnapshot(
      loggedIn: true,
    );
    sync.cancelWhenLoggedOut();
    final done = sync.runTask();

    // 模拟账号层广播「未登录」
    AccountManager.instance.snapshot.value = const AccountSnapshot(
      loggedIn: false,
    );
    await Future<void>.delayed(Duration.zero);

    expect(sync.status, TaskStatus.cancel);
    expect(sync.cancelToken.isCancelled, isTrue);

    running.complete();
    await done;
  });

  test('下载那条路：HttpDownloadState 的 progress 直接用', () {
    final sync = build(
      direction: CloudSyncDirection.download,
      onRun: (_) async => '',
    );

    sync.acceptProgress(
      HttpDownloadState(downloaded: 30, total: 60, progress: 0.5),
    );

    expect(sync.progress, 0.5);
  });

  test('总量未知时不写进度（别在卡片上显示假的百分比）', () {
    final sync = build(onRun: (_) async => '');

    sync.acceptBytes(123, 0);

    expect(sync.progress, isNull);
  });

  test('同一个版本同一个方向是同一张卡，换方向 / 换版本就是另一张', () {
    final upload = build(onRun: (_) async => '');
    final again = build(onRun: (_) async => '');
    final download = build(
      direction: CloudSyncDirection.download,
      onRun: (_) async => '',
    );
    final other = build(versionTag: 'v7 Build 146', onRun: (_) async => '');

    expect(upload.id, again.id);
    expect(download.id, isNot(upload.id));
    expect(other.id, isNot(upload.id));
  });

  test('卡片标题按方向分（上传 / 恢复）', () async {
    // buildDisplayWidget 要 BuildContext，这里只核标题用的那个方向分支
    final upload = build(onRun: (_) async => '');
    final download = build(
      direction: CloudSyncDirection.download,
      onRun: (_) async => '',
    );

    expect(upload.direction, CloudSyncDirection.upload);
    expect(download.direction, CloudSyncDirection.download);
  });

  group('队列与总体进度', () {
    test('总体进度按权重加权：本体 5、模组 1', () {
      final sync = build(
        direction: CloudSyncDirection.download,
        onRun: (_) async => '',
      );
      final restore = CloudTaskItem(title: '恢复云端存档');
      final game = CloudTaskItem(title: '游戏本体 v160.5', weight: 5);
      final mod = CloudTaskItem(title: 'New Horizon');
      sync.setQueue([restore, game, mod]);

      sync.updateQueueItem(restore, done: true);
      sync.updateQueueItem(game, progress: 0.5);

      // (1 + 5*0.5 + 0) / 7
      expect(sync.progress, closeTo(3.5 / 7, 1e-9));

      sync.updateQueueItem(mod, done: true);
      // (1 + 5*0.5 + 1) / 7
      expect(sync.progress, closeTo(4.5 / 7, 1e-9));
    });

    test('队列模式下单条传输进度不会覆盖总体', () {
      final sync = build(
        direction: CloudSyncDirection.download,
        onRun: (_) async => '',
      );
      sync.setQueue([CloudTaskItem(title: '恢复云端存档')]);

      sync.acceptProgress(
        HttpDownloadState(downloaded: 50, total: 100, progress: 0.5),
      );

      expect(sync.progress, 0);
    });

    test('队列项可以标记失败，进度保留在它停下的地方', () {
      final sync = build(onRun: (_) async => '');
      final item = CloudTaskItem(title: 'Cataclysm');
      sync.setQueue([item]);
      sync.updateQueueItem(item, progress: 0.3);
      sync.updateQueueItem(item, failed: true);

      expect(item.failed, isTrue);
      expect(sync.progress, closeTo(0.3, 1e-9));
    });

    test('撤掉占位项后，总体进度回到已完成的比例', () {
      final sync = build(onRun: (_) async => '');
      final restore = CloudTaskItem(title: '恢复云端存档');
      final placeholder = CloudTaskItem(title: '补全模组（读取列表…）', weight: 2);
      sync.setQueue([restore, placeholder]);
      sync.updateQueueItem(restore, done: true);

      expect(sync.progress, closeTo(1 / 3, 1e-9));

      sync.removeQueueItem(placeholder);
      expect(sync.progress, 1);
    });

    test('卡片只列未完成项；不足两条时用最近的已完成补位', () {
      final sync = build(onRun: (_) async => '');
      final done1 = CloudTaskItem(title: '已完成 1');
      final done2 = CloudTaskItem(title: '已完成 2');
      final running = CloudTaskItem(title: '进行中');
      final pending = CloudTaskItem(title: '待开始');
      sync.setQueue([done1, done2, running, pending]);
      sync.updateQueueItem(done1, done: true);
      sync.updateQueueItem(done2, done: true);

      expect(sync.visibleQueueItems(), [running, pending]);

      sync.updateQueueItem(running, done: true);
      final shown = sync.visibleQueueItems();
      expect(shown.length, 2);
      expect(shown.first.title, '待开始');
      expect(shown.last.title, '进行中');
    });
  });
}
