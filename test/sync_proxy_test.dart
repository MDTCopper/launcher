import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/sync_proxy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory testRoot;

  setUp(() {
    testRoot = Directory.systemTemp.createTempSync('copper_sync_proxy');
    AppPaths.overrideForTesting(testRoot.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    try {
      if (testRoot.existsSync()) testRoot.deleteSync(recursive: true);
    } catch (_) {
      // 临时目录删不掉不影响用例结果
    }
  });

  group('状态文件', () {
    test('写进去再读出来是同一份状态', () async {
      final startedAt = DateTime(2026, 11, 1, 21, 0, 0);
      await SyncProxyStore.writeStatus(
        SyncProxyStatus(
          versionId: 'version-1',
          phase: SyncProxyPhase.downloading,
          startedAt: startedAt,
          updatedAt: startedAt.add(const Duration(seconds: 3)),
          message: '下载云端存档',
          progress: 0.42,
        ),
      );

      final status = await SyncProxyStore.readStatus();
      expect(status, isNotNull);
      expect(status!.versionId, 'version-1');
      expect(status.phase, SyncProxyPhase.downloading);
      expect(status.startedAt, startedAt);
      expect(status.updatedAt, startedAt.add(const Duration(seconds: 3)));
      expect(status.message, '下载云端存档');
      expect(status.progress, closeTo(0.42, 0.0001));
      expect(status.cancelRequested, isFalse);
      expect(status.elapsed, const Duration(seconds: 3));
    });

    test('没有状态文件时返回 null', () async {
      expect(await SyncProxyStore.readStatus(), isNull);
    });

    test('写坏的文件当作没有，不抛', () async {
      final file = File(SyncProxyStore.statusPath);
      await file.parent.create(recursive: true);
      await file.writeAsString('{not json', flush: true);
      expect(await SyncProxyStore.readStatus(), isNull);
    });

    test('缺字段的 JSON 用默认值兜底', () async {
      final file = File(SyncProxyStore.statusPath);
      await file.parent.create(recursive: true);
      await file.writeAsString('{"versionId":"v"}', flush: true);
      final status = await SyncProxyStore.readStatus();
      expect(status, isNotNull);
      expect(status!.phase, SyncProxyPhase.checking);
      expect(status.cancelRequested, isFalse);
    });

    test('clear 把状态文件也删掉', () async {
      await SyncProxyStore.writeStatus(
        SyncProxyStatus(
          versionId: 'v',
          phase: SyncProxyPhase.checking,
          startedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await SyncProxyStore.clear();
      expect(await SyncProxyStore.readStatus(), isNull);
      expect(File(SyncProxyStore.statusPath).existsSync(), isFalse);
    });
  });

  group('取消标记', () {
    test('requestCancel 之后能读到、clearCancel 之后读不到', () async {
      expect(await SyncProxyStore.isCancelRequested(), isFalse);
      await SyncProxyStore.requestCancel();
      expect(await SyncProxyStore.isCancelRequested(), isTrue);
      await SyncProxyStore.clearCancel();
      expect(await SyncProxyStore.isCancelRequested(), isFalse);
    });
  });

  group('3 秒门槛', () {
    test('没到 3 秒不弹代理窗口', () {
      expect(shouldShowSyncProxy(const Duration(milliseconds: 2999)), isFalse);
    });

    test('到 3 秒才弹', () {
      expect(shouldShowSyncProxy(syncProxyShowDelay), isTrue);
      expect(shouldShowSyncProxy(const Duration(seconds: 5)), isTrue);
    });
  });

  group('取消阶段决策', () {
    test('没有取消请求时继续同步', () {
      for (final phase in SyncProxyPhase.values) {
        expect(
          decideOnCancelRequest(phase: phase, cancelRequested: false),
          SyncProxyCancelAction.continueSync,
        );
      }
    });

    test('检查 / 下载阶段取消 = 跳过同步直接启动', () {
      for (final phase in [
        SyncProxyPhase.checking,
        SyncProxyPhase.downloading,
      ]) {
        expect(
          decideOnCancelRequest(phase: phase, cancelRequested: true),
          SyncProxyCancelAction.skipSyncAndLaunch,
        );
      }
    });

    test('写存档阶段取消 = 收尾后再启动，不硬停', () {
      expect(
        decideOnCancelRequest(
          phase: SyncProxyPhase.restoring,
          cancelRequested: true,
        ),
        SyncProxyCancelAction.finishThenLaunch,
      );
    });

    test('已经收尾 / 启动 / 需要界面时取消不再有动作', () {
      for (final phase in [
        SyncProxyPhase.finishing,
        SyncProxyPhase.launching,
        SyncProxyPhase.needsUi,
        SyncProxyPhase.finished,
      ]) {
        expect(
          decideOnCancelRequest(phase: phase, cancelRequested: true),
          SyncProxyCancelAction.continueSync,
          reason: '${phase.name} 不应该改变同步流程',
        );
      }
    });
  });

  group('恢复阶段文字映射', () {
    test('覆盖 / 写入算写存档', () {
      expect(syncProxyPhaseOfRestoreStatus('覆盖本机存档'), SyncProxyPhase.restoring);
      expect(syncProxyPhaseOfRestoreStatus('写入 12 份文件'), SyncProxyPhase.restoring);
    });

    test('下载 / 备份 / 清单算下载阶段', () {
      expect(syncProxyPhaseOfRestoreStatus('下载云端快照'), SyncProxyPhase.downloading);
      expect(syncProxyPhaseOfRestoreStatus('读取云端清单'), SyncProxyPhase.downloading);
      expect(syncProxyPhaseOfRestoreStatus('获取缺失文件地址'), SyncProxyPhase.downloading);
      expect(syncProxyPhaseOfRestoreStatus('备份本机存档'), SyncProxyPhase.downloading);
    });

    test('认不出的文字不改变阶段', () {
      expect(syncProxyPhaseOfRestoreStatus('未知步骤'), isNull);
    });
  });
}
