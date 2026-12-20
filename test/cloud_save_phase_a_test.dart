import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('cloud_phase_a_');
    AppPaths.overrideForTesting(root.path);
    await AppPaths.initDefaultDataPath();
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = '91';
    await initAppConfig();
    VersionCloudSaveContent.resetTestingHooks();
  });

  tearDown(() {
    ToastManager.debugReset();
    VersionCloudSaveContent.resetTestingHooks();
    CloudSaveService.directoryOverride = null;
    CloudSaveService.accountOverride = null;
    AppPaths.overrideForTesting(null);
    try {
      if (root.existsSync()) root.deleteSync(recursive: true);
    } catch (_) {}
  });

  Widget buildHost({
    required Mindustry version,
    Size size = const Size(880, 760),
    bool animate = false,
  }) {
    return MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: VersionCloudSaveContent(
            version: version,
            animate: animate,
            live: true,
          ),
        ),
      ),
    );
  }

  Future<void> pumpAtSize(
    WidgetTester tester, {
    required Mindustry version,
    Size size = const Size(880, 760),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHost(version: version, size: size));
    await tester.pumpAndSettle();
  }

  CloudSaveSlot sampleSlot({
    String id = 'slot-1',
    String name = 'DESKTOP · v160.5 · Mindustry v160 #a1b2c3d4',
    int revision = 12,
  }) {
    final now = DateTime.now().subtract(const Duration(hours: 2));
    return CloudSaveSlot(
      id: id,
      name: name,
      currentSnapshot: CloudSaveSnapshot(
        id: 'snap-$revision',
        slotId: id,
        revision: revision,
        createdAt: now,
        size: 12 * 1024 * 1024,
        source: const CloudSaveSource(deviceId: 'LAPTOP-DEV'),
        save: const CloudSaveDisplayInfo(
          mapName: '荒芜焦土',
          wave: 42,
          playtimeSeconds: 3600,
        ),
      ),
    );
  }

  test('CloudSaveService.isolatedStateOf 只读查询休眠隔离绑定', () {
    final v = fixtureVersion(root, tag: 'nh-pack', isolation: false);
    expect(CloudSaveService.isolatedStateOf(v), isNull);

    final store = CloudBindingStore();
    store.putState(
      '91',
      'instance:${v.id}',
      const CloudSyncState(
        slotId: 'slot-iso',
        boundTag: 'nh-pack',
        profileKind: 'instance',
      ),
    );
    store.save(CloudSaveService.bindingPath);

    final state = CloudSaveService.isolatedStateOf(v);
    expect(state, isNotNull);
    expect(state!.slotId, 'slot-iso');
    expect(state.boundTag, 'nh-pack');
  });

  group('8 态主控卡', () {
    testWidgets('1. upToDate 已同步态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      final slot = sampleSlot();
      VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
        slot: slot,
        syncOutcome: CloudSyncOutcome(
          status: CloudSyncStatus.upToDate,
          local: const CloudSyncSide(fileCount: 10, totalBytes: 1024 * 1024),
          slot: slot,
          remote: CloudSyncSide(
            revision: 12,
            deviceName: 'LAPTOP-DEV',
            createdAt: DateTime.now().subtract(const Duration(hours: 1)),
          ),
        ),
      );
      await pumpAtSize(tester, version: v);
      expect(find.text('本机与云端已同步'), findsOneWidget);
      expect(find.text('已同步'), findsOneWidget);
      expect(find.text('立即上传'), findsOneWidget);
    });

    testWidgets('2. pendingUpload 待上传态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      final slot = sampleSlot();
      VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
        slot: slot,
        syncOutcome: CloudSyncOutcome(
          status: CloudSyncStatus.pendingUpload,
          local: CloudSyncSide(
            mapName: '盐碱荒滩',
            wave: 55,
            savedAt: DateTime.now().subtract(const Duration(minutes: 10)),
            fileCount: 18,
            totalBytes: 12 * 1024 * 1024,
          ),
          slot: slot,
          remote: CloudSyncSide(
            revision: 12,
            createdAt: DateTime.now().subtract(const Duration(hours: 3)),
          ),
          changedFiles: const ['saves/0.msav', 'settings.bin'],
          hasBaseline: true,
        ),
      );
      await pumpAtSize(tester, version: v);
      expect(find.text('本机有 2 处新进度待上传'), findsOneWidget);
      expect(find.text('待上传'), findsOneWidget);
      expect(find.text('上传到云端'), findsOneWidget);
    });

    testWidgets('3. pendingDownload 云端有更新态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      final slot = sampleSlot(revision: 14);
      VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
        slot: slot,
        syncOutcome: CloudSyncOutcome(
          status: CloudSyncStatus.pendingDownload,
          local: const CloudSyncSide(fileCount: 10, totalBytes: 1024 * 1024),
          slot: slot,
          remote: CloudSyncSide(
            revision: 14,
            deviceName: 'OFFICE-PC',
            mapName: '核能生产综合体',
            wave: 66,
            createdAt: DateTime.now().subtract(const Duration(hours: 1)),
          ),
        ),
      );
      await pumpAtSize(tester, version: v);
      expect(find.text('云端有更新'), findsOneWidget);
      expect(find.text('下载覆盖本机'), findsOneWidget);
      expect(find.text('用本机覆盖云端'), findsOneWidget);
    });

    testWidgets('4. conflicted 双边冲突左右对比卡', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      final slot = sampleSlot(revision: 13);
      VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
        slot: slot,
        syncOutcome: CloudSyncOutcome(
          status: CloudSyncStatus.conflicted,
          local: CloudSyncSide(
            mapName: '荒芜焦土',
            wave: 42,
            savedAt: DateTime.now().subtract(const Duration(minutes: 15)),
            fileCount: 18,
            totalBytes: 12 * 1024 * 1024,
          ),
          slot: slot,
          remote: CloudSyncSide(
            revision: 13,
            deviceName: 'LAPTOP-DEV',
            mapName: '盐碱荒滩',
            wave: 55,
            createdAt: DateTime.now().subtract(const Duration(hours: 1)),
            totalBytes: 13 * 1024 * 1024,
          ),
          changedFiles: const ['saves/0.msav', 'saves/1.msav', 'settings.bin'],
          hasBaseline: true,
        ),
      );
      await pumpAtSize(tester, version: v);
      expect(find.text('本机与云端均有新进度（存在冲突）'), findsOneWidget);
      expect(find.text('本机存档'), findsOneWidget);
      expect(find.text('云端存档'), findsOneWidget);
      expect(find.text('保留本机'), findsOneWidget);
      expect(find.text('采用云端'), findsOneWidget);
    });

    testWidgets('5. boundUnsynced 仅关联未同步态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      final slot = sampleSlot(revision: 8);
      VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
        slot: slot,
        boundWithoutBaseline: true,
        syncOutcome: CloudSyncOutcome(
          status: CloudSyncStatus.boundUnsynced,
          local: const CloudSyncSide(fileCount: 4, totalBytes: 2048),
          slot: slot,
          remote: CloudSyncSide(revision: 8, deviceName: 'LAPTOP-DEV'),
        ),
      );
      await pumpAtSize(tester, version: v);
      expect(find.textContaining('请选择首次同步方向'), findsOneWidget);
      expect(find.text('下载云端'), findsOneWidget);
      expect(find.text('上传本机'), findsOneWidget);
      expect(find.text('取消关联'), findsOneWidget);
    });

    testWidgets('6. noSlot 未关联引导二选一', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      VersionCloudSaveContent.debugSeedOverride =
          const VersionCloudSavePreviewSeed();
      await pumpAtSize(tester, version: v);
      expect(find.text('新建云端存档'), findsOneWidget);
      expect(find.text('立即新建并上传'), findsOneWidget);
      expect(find.text('关联已有云端存档'), findsOneWidget);
      expect(find.text('选择云端存档…'), findsOneWidget);
    });

    testWidgets('7. locked 归属锁定态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      VersionCloudSaveContent.debugSeedOverride =
          const VersionCloudSavePreviewSeed(lockedOwner: '10086');
      await pumpAtSize(tester, version: v);
      expect(find.text('此数据目录当前归属账号 10086'), findsOneWidget);
      expect(find.text('接管归属到当前账号'), findsOneWidget);
    });

    testWidgets('8. stale 绑定失效态', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5');
      VersionCloudSaveContent.debugSeedOverride =
          const VersionCloudSavePreviewSeed(staleBound: true);
      await pumpAtSize(tester, version: v);
      expect(find.text('关联的云端存档已不存在'), findsOneWidget);
      expect(find.text('重新新建并上传'), findsOneWidget);
      expect(find.text('关联其他云端存档…'), findsOneWidget);
      expect(find.text('解除失效关联'), findsOneWidget);
    });
  });

  testWidgets('默认存档展示休眠独立绑定提示，点击「开启存档隔离」立即切换并保存', (tester) async {
    final v = fixtureVersion(root, tag: 'my-v160', isolation: false);
    VersionCloudSaveContent.debugSeedOverride =
        const VersionCloudSavePreviewSeed(
          sharedDefaultCount: 2,
          dormantIsolatedSlot: CloudSyncState(
            slotId: 'slot-iso',
            boundTag: 'my-v160',
            profileKind: 'instance',
          ),
        );
    await pumpAtSize(tester, version: v);

    expect(find.text('当前正在使用「默认存档」（未开启存档隔离）'), findsOneWidget);
    expect(find.textContaining('你之前为该版本保留的独立云存档「my-v160」仍在'), findsOneWidget);
    expect(find.text('开启存档隔离'), findsOneWidget);

    await tester.tap(find.text('开启存档隔离'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));

    expect(v.isolation, isTrue);
  });

  testWidgets('全局总开关关闭时，开启单版本云存档自动连带打开全局总开关', (tester) async {
    final v = fixtureVersion(root, tag: 'v160.5');
    await CloudSaveService.setGlobalEnabled(false);
    expect(CloudSaveService.globallyEnabled, isFalse);

    await pumpAtSize(tester, version: v);
    expect(find.text('开启云存档（同时打开全局开关）'), findsOneWidget);

    await tester.tap(find.byType(CuSwitch));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));

    expect(CloudSaveService.globallyEnabled, isTrue);
    expect(CloudSaveService.isEnabled(v), isTrue);
  });

  testWidgets('一站式关联向导弹窗：列槽位 + 名称差异处理 + 三种同步方向', (tester) async {
    final v = fixtureVersion(root, tag: 'Mindustry v160', isolation: true);
    final slots = [
      sampleSlot(
        id: 'slot-default',
        name: 'DESKTOP · 默认存档 #11223344',
        revision: 1,
      ),
      sampleSlot(
        id: 'slot-nh',
        name: 'LAPTOP · v160.5 · New Horizon #deadbeef',
        revision: 14,
      ),
    ];
    VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
      cloudSlots: slots,
    );
    await pumpAtSize(tester, version: v);

    await tester.tap(find.text('选择云端存档…'));
    await tester.pumpAndSettle();

    // 默认存档不出现在可绑定列表，独立槽位出现
    expect(find.text('关联云端存档到「Mindustry v160」'), findsOneWidget);
    expect(find.text('New Horizon'), findsOneWidget);
    expect(find.text('未关联本机'), findsOneWidget);
    // 名称不同内联提示
    expect(find.text('名称不同：本机「Mindustry v160」vs 云端「New Horizon」'), findsOneWidget);
    expect(find.text('跟随云端改名（推荐）'), findsWidgets);
    expect(find.text('同步为本机名（改云端）'), findsWidgets);
    // 三种首次同步方向
    expect(find.text('仅关联，稍后同步'), findsOneWidget);
    expect(find.text('关联并上传本机'), findsOneWidget);
    expect(find.text('关联并下载云端'), findsOneWidget);
  });

  testWidgets('历史版本与回档：CuSegment 切换云端历史与本机自备份，去掉工程徽标并折叠数据目录', (tester) async {
    final v = fixtureVersion(root, tag: 'v160.5');
    final slot = sampleSlot(revision: 12);
    final snapshots = [
      slot.currentSnapshot!,
      CloudSaveSnapshot(
        id: 'snap-11',
        slotId: slot.id,
        revision: 11,
        format: 'manifest',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        size: 10 * 1024 * 1024,
        source: const CloudSaveSource(deviceId: 'DESKTOP-HOME'),
      ),
    ];
    final backups = [
      CloudBackupFile(
        path: p.join(root.path, 'backup-1.zip'),
        name: 'cloud-backup-2026-12-03T10-00-00.zip',
        bytes: 8 * 1024 * 1024,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];
    VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
      slot: slot,
      snapshots: snapshots,
      backups: backups,
    );
    await pumpAtSize(tester, version: v);

    expect(find.text('历史版本与回档'), findsOneWidget);
    expect(find.text('云端历史 (2)'), findsWidgets);
    expect(find.text('本机自备份 (1)'), findsWidgets);
    expect(find.text('回档'), findsNWidgets(2));
    // 去掉了裸露的「差量」/「整包」徽标
    expect(find.text('差量'), findsNothing);
    expect(find.text('整包'), findsNothing);

    // 切换到本机自备份
    await tester.tap(find.text('本机自备份 (1)').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('的自备份'), findsOneWidget);
    expect(find.text('回档'), findsOneWidget);

    // 底部折叠区默认收起，不裸露 dataPath
    expect(find.text(v.dataPath), findsNothing);
    await tester.tap(find.text('展开数据目录、删除槽位与规则说明'));
    await tester.pumpAndSettle();
    expect(find.text(v.dataPath), findsOneWidget);
  });

  group('响应式 360 / 880 / 1280px 零溢出', () {
    for (final width in [360.0, 880.0, 1280.0]) {
      testWidgets('宽度 ${width.toInt()}px 下冲突对比 + 历史卡 + 关联向导均 0 溢出', (
        tester,
      ) async {
        final v = fixtureVersion(root, tag: 'v160.5');
        final slot = sampleSlot(revision: 13);
        VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
          slot: slot,
          snapshots: [slot.currentSnapshot!],
          cloudSlots: [
            sampleSlot(
              id: 'slot-nh',
              name: 'LAPTOP · v160.5 · New Horizon #deadbeef',
              revision: 14,
            ),
          ],
          quota: const CloudSaveQuota(
            usedBytes: 64 * 1024 * 1024,
            limitBytes: 200 * 1024 * 1024,
          ),
          estimate: const CloudUploadEstimate(
            bytes: 12 * 1024 * 1024,
            fileCount: 18,
            modCount: 2,
          ),
          syncOutcome: CloudSyncOutcome(
            status: CloudSyncStatus.conflicted,
            local: CloudSyncSide(
              mapName: '荒芜焦土',
              wave: 42,
              savedAt: DateTime.now().subtract(const Duration(minutes: 10)),
              fileCount: 18,
              totalBytes: 12 * 1024 * 1024,
            ),
            slot: slot,
            remote: CloudSyncSide(
              revision: 13,
              deviceName: 'LAPTOP-DEV',
              mapName: '盐碱荒滩',
              wave: 55,
              createdAt: DateTime.now().subtract(const Duration(hours: 1)),
              totalBytes: 13 * 1024 * 1024,
            ),
            changedFiles: const ['saves/0.msav'],
            hasBaseline: true,
          ),
        );

        await pumpAtSize(tester, version: v, size: Size(width, 800));
        // 点开更换关联弹窗验证弹窗内也 0 溢出
        await tester.ensureVisible(find.text('更换关联'));
        await tester.tap(find.text('更换关联'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('载入态与跨存档防串显', () {
    testWidgets('1. 加载中展示清晰载入态，且尊重 disableAnimations', (tester) async {
      final v = fixtureVersion(root, tag: 'v160.5', isolation: true);
      VersionCloudSaveContent.debugSeedOverride =
          const VersionCloudSavePreviewSeed(loading: true);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: buildHost(version: v),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('正在检查云端与本机存档状态…'), findsOneWidget);
      expect(find.text('正在读取云端历史…'), findsOneWidget);
      expect(find.text('新建云端存档'), findsNothing);
      expect(find.text('关联的云端存档已不存在'), findsNothing);

      final indicators = tester
          .widgetList<DotMatrixLoading>(find.byType(DotMatrixLoading))
          .toList();
      expect(indicators, isNotEmpty);
      for (final indicator in indicators) {
        expect(indicator.steadyAll, isTrue);
      }
    });

    testWidgets('2. 切换版本或切换隔离态时绝不串显上一个存档的云存档', (tester) async {
      final vA = fixtureVersion(root, tag: 'pack-a', isolation: true);
      final vB = fixtureVersion(root, tag: 'pack-b', isolation: true);
      final slotA = sampleSlot(id: 'slot-a', revision: 12);

      // 模拟慢网请求挂起：有缓存的 vA 先显缓存，切到无缓存或切隔离态时立刻清零进载入态
      final pendingCompleter =
          Completer<
            ({
              CloudSaveSlot? slot,
              List<CloudSaveSnapshot> snapshots,
              CloudSyncOutcome outcome,
            })
          >();
      VersionCloudSaveContent.debugFetchOverride = (_) =>
          pendingCompleter.future;

      VersionCloudSaveContent.debugSeedCacheFor(
        vA,
        slot: slotA,
        snapshots: [slotA.currentSnapshot!],
        outcome: CloudSyncOutcome(
          status: CloudSyncStatus.upToDate,
          local: const CloudSyncSide(fileCount: 5, totalBytes: 1024),
          slot: slotA,
          remote: CloudSyncSide(
            revision: 12,
            createdAt: DateTime.now().subtract(const Duration(hours: 1)),
          ),
        ),
      );

      Widget hostFor(Mindustry version) => MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: buildHost(version: version),
      );

      await tester.pumpWidget(hostFor(vA));
      await tester.pump();
      expect(find.text('本机与云端已同步'), findsOneWidget);
      expect(find.text('第 12 版'), findsOneWidget);

      // 切换到无缓存的 vB：必须立即清空 vA 的槽位与快照并进入载入态
      await tester.pumpWidget(hostFor(vB));
      await tester.pump();
      expect(find.text('本机与云端已同步'), findsNothing);
      expect(find.text('第 12 版'), findsNothing);
      expect(find.text('荒芜焦土'), findsNothing);
      expect(find.text('正在检查云端与本机存档状态…'), findsOneWidget);

      // 回到 vA 后原地关闭隔离（切回 default 存档）：即使同一 Mindustry 实例也必须清空隔离槽位
      await tester.pumpWidget(hostFor(vA));
      await tester.pump();
      expect(find.text('第 12 版'), findsOneWidget);

      vA.isolation = false;
      await tester.pumpWidget(hostFor(vA));
      await tester.pump();
      expect(find.text('第 12 版'), findsNothing);
      expect(find.text('本机与云端已同步'), findsNothing);
      expect(find.text('正在检查云端与本机存档状态…'), findsOneWidget);
    });

    testWidgets('3. 异步竞态：旧版本 _reload 晚返回时不回写新版本页面', (tester) async {
      final vA = fixtureVersion(root, tag: 'pack-a', isolation: true);
      final vB = fixtureVersion(root, tag: 'pack-b', isolation: true);
      final completerA =
          Completer<
            ({
              CloudSaveSlot? slot,
              List<CloudSaveSnapshot> snapshots,
              CloudSyncOutcome outcome,
            })
          >();
      final completerB =
          Completer<
            ({
              CloudSaveSlot? slot,
              List<CloudSaveSnapshot> snapshots,
              CloudSyncOutcome outcome,
            })
          >();

      VersionCloudSaveContent.debugFetchOverride = (version) {
        if (version.id == vA.id) return completerA.future;
        return completerB.future;
      };

      // 进入 vA：尚未返回时显示载入态
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: buildHost(version: vA),
        ),
      );
      await tester.pump();
      expect(find.text('正在检查云端与本机存档状态…'), findsOneWidget);

      // vA 还在请求中就切到 vB
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: buildHost(version: vB),
        ),
      );
      await tester.pump();
      expect(find.text('正在检查云端与本机存档状态…'), findsOneWidget);

      // vB 先返回
      final slotB = sampleSlot(id: 'slot-b', revision: 99);
      completerB.complete((
        slot: slotB,
        snapshots: [slotB.currentSnapshot!],
        outcome: CloudSyncOutcome(
          status: CloudSyncStatus.upToDate,
          local: const CloudSyncSide(fileCount: 3, totalBytes: 512),
          slot: slotB,
          remote: CloudSyncSide(revision: 99),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('第 99 版'), findsOneWidget);

      // 迟到的 vA 返回：绝不能覆盖当前 vB 的页面
      final slotA = sampleSlot(id: 'slot-a', revision: 12);
      completerA.complete((
        slot: slotA,
        snapshots: [slotA.currentSnapshot!],
        outcome: CloudSyncOutcome(
          status: CloudSyncStatus.upToDate,
          local: const CloudSyncSide(fileCount: 8, totalBytes: 2048),
          slot: slotA,
          remote: CloudSyncSide(revision: 12),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('第 99 版'), findsOneWidget);
      expect(find.text('第 12 版'), findsNothing);
    });

    testWidgets('4. 标准窗口 880×760 下容器受限（460px / 520px）时自动切窄布局且 0 溢出', (
      tester,
    ) async {
      for (final containerWidth in [460.0, 520.0]) {
        final v = fixtureVersion(root, tag: 'v160.5', isolation: false);
        final slot = sampleSlot(revision: 14);
        VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
          slot: slot,
          snapshots: [slot.currentSnapshot!],
          sharedDefaultCount: 2,
          syncOutcome: CloudSyncOutcome(
            status: CloudSyncStatus.pendingDownload,
            local: const CloudSyncSide(fileCount: 10, totalBytes: 1024 * 1024),
            slot: slot,
            remote: CloudSyncSide(
              revision: 14,
              deviceName: 'OFFICE-PC',
              mapName: '核能生产综合体',
              wave: 66,
              createdAt: DateTime.now().subtract(const Duration(hours: 1)),
            ),
          ),
        );

        tester.view.physicalSize = const Size(880, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildTheme(Brightness.dark, ThemeColor.copper),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: containerWidth,
                    child: VersionCloudSaveContent(
                      key: ValueKey(containerWidth),
                      version: v,
                      animate: false,
                      live: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 默认存档警告：按钮自动折到说明下方，不挤扁正文
        final noticeTitleRect = tester.getRect(
          find.text('当前正在使用「默认存档」（未开启存档隔离）'),
        );
        final isolateBtnRect = tester.getRect(find.text('开启存档隔离'));
        expect(isolateBtnRect.top, greaterThan(noticeTitleRect.bottom));

        // 主控卡双按钮在受限宽度下自动切到下方 Wrap 排布，不挤扁标题
        final statusTitleRect = tester.getRect(find.textContaining('云端有更新进度'));
        final downloadBtnRect = tester.getRect(find.text('下载覆盖本机'));
        expect(downloadBtnRect.top, greaterThan(statusTitleRect.bottom));

        // 展开「更多与高级」验证数据目录与危险按钮均正常切窄布局
        await tester.ensureVisible(find.text('展开数据目录、删除槽位与规则说明'));
        await tester.tap(find.text('展开数据目录、删除槽位与规则说明'));
        await tester.pumpAndSettle();
        expect(find.text(v.dataPath), findsOneWidget);
        expect(find.text('删除云端存档'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
