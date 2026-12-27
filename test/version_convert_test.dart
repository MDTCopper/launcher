import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/game_version_convert_task.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/update/version_convert_plan.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/panel/expandable_section.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/pages/versions/convert/version_convert_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Mindustry _makeVersion({
  String id = 'v-1',
  String tag = 'v154',
  String release = 'v154',
  bool isBe = false,
  String path = '/tmp/versions',
  String jarPath = '/tmp/mindustrys/mindustry-v154-12345678.jar',
  LauncherType launcher = LauncherType.mindustry,
  String? launcherPath,
  bool steam = false,
  bool isolation = true,
}) => Mindustry(
  id: id,
  tag: tag,
  release: release,
  path: path,
  jarPath: jarPath,
  launcher: launcher,
  launcherPath: launcherPath,
  isBe: isBe,
  isolation: isolation,
  addTime: DateTime(2026, 1, 1),
  steam: steam,
);

MindustryRelease _makeRelease(
  String tag, {
  bool isBe = false,
  bool withDesktopJar = true,
}) => MindustryRelease(
  tag: tag,
  name: tag,
  releaseDate: '2026-01-01',
  describe: '',
  isBe: isBe,
  assets: withDesktopJar
      ? [
          MindustryReleaseAsset(
            name: isBe ? 'Mindustry-BE-Desktop-$tag.jar' : 'Mindustry.jar',
            officialUrl: 'https://example.com/$tag.jar',
            size: 1024,
          ),
        ]
      : const [],
);

void main() {
  late Directory tempRoot;

  setUp(() async {
    config = AppConfig(version: 'test');
    VersionConversionLock.instance.debugReset();
    GameInstance.debugManagedOverride = () => const [];
    tempRoot = await Directory.systemTemp.createTemp('copper_convert_test_');
    AppPaths.overrideForTesting(tempRoot.path);
  });

  tearDown(() async {
    VersionConversionLock.instance.debugReset();
    GameInstance.debugManagedOverride = null;
    AppPaths.overrideForTesting(null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('VersionConversionLock & GameInstance', () {
    test('locks instance, blocks launch, and releases cleanly', () {
      final v = _makeVersion(id: 'inst-lock');
      expect(VersionConversionLock.instance.isLocked(v.id), isFalse);
      expect(GameInstance.blockReason(v), GameLaunchBlock.none);

      expect(VersionConversionLock.instance.lock(v.id, 'task-1'), isTrue);
      expect(VersionConversionLock.instance.lock(v.id, 'task-2'), isFalse);
      expect(VersionConversionLock.instance.isLocked(v.id), isTrue);
      expect(GameInstance.blockReason(v), GameLaunchBlock.converting);

      // 持有者不匹配时不释放
      VersionConversionLock.instance.unlock(v.id, taskId: 'task-2');
      expect(VersionConversionLock.instance.isLocked(v.id), isTrue);

      VersionConversionLock.instance.unlock(v.id, taskId: 'task-1');
      expect(VersionConversionLock.instance.isLocked(v.id), isFalse);
      expect(GameInstance.blockReason(v), GameLaunchBlock.none);
    });
  });

  group('VersionConvertPlanner', () {
    test('classifies upgrade, downgrade, crossFamily, and same', () {
      final v154 = _makeVersion(release: 'v154');
      expect(
        VersionConvertPlanner.classifyDirection(
          source: v154,
          target: _makeRelease('v159'),
        ),
        VersionConvertDirection.upgrade,
      );
      expect(
        VersionConvertPlanner.classifyDirection(
          source: v154,
          target: _makeRelease('v146'),
        ),
        VersionConvertDirection.downgrade,
      );
      expect(
        VersionConvertPlanner.classifyDirection(
          source: v154,
          target: _makeRelease('28888', isBe: true),
        ),
        VersionConvertDirection.crossFamily,
      );
      expect(
        VersionConvertPlanner.classifyDirection(
          source: v154,
          target: _makeRelease('v154'),
        ),
        VersionConvertDirection.same,
      );
    });

    test('downgrade emits danger save-corruption check & recommends backup', () async {
      final v154 = _makeVersion(release: 'v154', path: tempRoot.path);
      final plan = await VersionConvertPlanner.analyze(
        source: v154,
        target: _makeRelease('v146'),
        installedModsOverride: const [],
        modIndexOverride: null,
        hasCloudBindingOverride: false,
        isRunningOverride: false,
        isLockedOverride: false,
        cachedBodyPathOverride: p.join(tempRoot.path, 'cached.jar'),
      );

      expect(plan.direction, VersionConvertDirection.downgrade);
      expect(plan.hasBlocker, isFalse);
      expect(plan.hasDanger, isTrue);
      expect(plan.recommendsBackup, isTrue);
      expect(
        plan.checks.any(
          (c) =>
              c.id == 'direction_downgrade' &&
              c.severity == ConvertCheckSeverity.danger,
        ),
        isTrue,
      );
    });

    test('blocks Steam, running, locked, or same-version conversions', () async {
      final steamV = _makeVersion(
        release: 'v154',
        path: tempRoot.path,
        steam: true,
      );
      final plan = await VersionConvertPlanner.analyze(
        source: steamV,
        target: _makeRelease('v154'),
        installedModsOverride: const [],
        modIndexOverride: null,
        hasCloudBindingOverride: false,
        isRunningOverride: true,
        isLockedOverride: true,
      );

      expect(plan.hasBlocker, isTrue);
      final ids = plan.checks
          .where((c) => c.severity == ConvertCheckSeverity.blocker)
          .map((c) => c.id)
          .toSet();
      expect(
        ids,
        containsAll([
          'steam_blocked',
          'running_blocked',
          'locked_blocked',
          'same_version',
        ]),
      );
    });

    test('detects unsupported loader target (< v146) and allows dropping to vanilla', () async {
      final vCopper = _makeVersion(
        release: 'v154',
        path: tempRoot.path,
        launcher: LauncherType.copper,
      );
      final blockedPlan = await VersionConvertPlanner.analyze(
        source: vCopper,
        target: _makeRelease('v136'),
        dropLoaderToVanilla: false,
        installedModsOverride: const [],
        modIndexOverride: null,
        hasCloudBindingOverride: false,
        isRunningOverride: false,
        isLockedOverride: false,
        cachedBodyPathOverride: p.join(tempRoot.path, 'v136.jar'),
      );
      expect(
        blockedPlan.loaderPlan.status,
        LoaderConvertStatus.unsupportedTarget,
      );
      expect(blockedPlan.hasBlocker, isTrue);

      final dropPlan = await VersionConvertPlanner.analyze(
        source: vCopper,
        target: _makeRelease('v136'),
        dropLoaderToVanilla: true,
        installedModsOverride: const [
          InstalledModFile(
            path: '/tmp/copper_mod.jar',
            internalName: 'my-copper-mod',
            disabled: false,
            copper: true,
          ),
        ],
        modIndexOverride: null,
        hasCloudBindingOverride: false,
        isRunningOverride: false,
        isLockedOverride: false,
        cachedBodyPathOverride: p.join(tempRoot.path, 'v136.jar'),
      );
      expect(dropPlan.hasBlocker, isFalse);
      expect(dropPlan.modItems.single.status, ModConvertStatus.copperDropped);
    });

    test('finds remote compatible loader when local loader does not match', () async {
      final vCopper = _makeVersion(
        release: 'v146',
        path: tempRoot.path,
        launcher: LauncherType.copper,
      );
      final support = LoaderSupport.parse({
        '>=0.2.0': '>=154',
        '0.1.0': '146',
      });
      final plan = await VersionConvertPlanner.analyze(
        source: vCopper,
        target: _makeRelease('v159'),
        installedModsOverride: const [],
        modIndexOverride: null,
        loaderSupportOverride: support,
        localLoadersOverride: const [],
        remoteLoadersOverride: const [
          (tag: '0.2.1', url: 'https://example.com/loader-0.2.1.jar'),
        ],
        hasCloudBindingOverride: false,
        isRunningOverride: false,
        isLockedOverride: false,
        cachedBodyPathOverride: p.join(tempRoot.path, 'v159.jar'),
      );
      expect(plan.loaderPlan.status, LoaderConvertStatus.downloadRemote);
      expect(plan.loaderPlan.targetVersion, '0.2.1');
    });
  });

  group('GameVersionConvertTask read-only & atomic apply', () {
    test('keeps instance untouched and unlocks when Phase 1 fails', () async {
      final foldDir = Directory(p.join(tempRoot.path, 'versions'))
        ..createSync(recursive: true);
      final v = _makeVersion(
        id: 'fail-inst',
        tag: 'TestInst',
        release: 'v154',
        path: foldDir.path,
        jarPath: p.join(tempRoot.path, 'old.jar'),
      );
      final savesDir = Directory(v.savesPath)..createSync(recursive: true);
      final saveFile = File(p.join(savesDir.path, 'sector.msav'))
        ..writeAsStringSync('original-save');

      final plan = await VersionConvertPlanner.analyze(
        source: v,
        target: _makeRelease('v159'),
        installedModsOverride: const [],
        modIndexOverride: null,
        hasCloudBindingOverride: false,
        isRunningOverride: false,
        isLockedOverride: false,
      );

      var sawLockDuringDownload = false;
      final task = GameVersionConvertTask(
        version: v,
        plan: plan,
        options: const VersionConvertOptions(backupDataBeforeApply: true),
        prepareBodyOverride: (_) async {
          sawLockDuringDownload = VersionConversionLock.instance.isLocked(v.id);
          throw Exception('network timeout');
        },
        saveConfigOverride: () async {},
      );

      await task.startAsync();

      expect(sawLockDuringDownload, isTrue);
      expect(task.status, TaskStatus.failed);
      expect(VersionConversionLock.instance.isLocked(v.id), isFalse);
      // 原实例完全未被改动
      expect(v.release, 'v154');
      expect(saveFile.readAsStringSync(), 'original-save');
    });

    test('applies backup, disables incompatible mod, updates config, and cleans loader on success', () async {
      final foldDir = Directory(p.join(tempRoot.path, 'versions'))
        ..createSync(recursive: true);
      final oldLoader = p.join(tempRoot.path, 'copper-0.1.0.jar');
      final newBody = File(p.join(tempRoot.path, 'v136.jar'))
        ..writeAsStringSync('fake-jar');

      final v = _makeVersion(
        id: 'ok-inst',
        tag: 'OkInst',
        release: 'v154',
        path: foldDir.path,
        jarPath: p.join(tempRoot.path, 'old.jar'),
        launcher: LauncherType.copper,
        launcherPath: oldLoader,
      );
      Directory(v.savesPath).createSync(recursive: true);
      File(p.join(v.savesPath, 'save1.msav')).writeAsStringSync('save-data');
      Directory(v.modsPath).createSync(recursive: true);
      final incompatModFile = File(p.join(v.modsPath, 'old-mod.zip'))
        ..writeAsStringSync('mod');

      final plan = VersionConvertPlan(
        source: v,
        target: _makeRelease('v136'),
        direction: VersionConvertDirection.downgrade,
        crossesMajorVersion: true,
        crossesV126Boundary: false,
        cachedBodyPath: newBody.path,
        loaderPlan: const LoaderConvertPlan(
          status: LoaderConvertStatus.unsupportedTarget,
          currentVersion: '0.1.0',
        ),
        modItems: [
          ModConvertItem(
            installed: InstalledModFile(
              path: incompatModFile.path,
              internalName: 'old-mod',
              disabled: false,
            ),
            displayName: 'Old Mod',
            status: ModConvertStatus.noCompatibleRelease,
          ),
        ],
        modIndexAvailable: true,
        hasCloudBinding: false,
        checks: const [],
      );

      var saved = false;
      var cleanedLoader = false;
      final backupRoot = Directory(p.join(tempRoot.path, 'backups'))
        ..createSync(recursive: true);

      final task = GameVersionConvertTask(
        version: v,
        plan: plan,
        options: const VersionConvertOptions(
          dropLoaderToVanilla: true,
          disableIncompatibleMods: true,
          backupDataBeforeApply: true,
        ),
        prepareBodyOverride: (_) async => newBody.path,
        saveConfigOverride: () async => saved = true,
        cleanupLoaderOverride: (_, _) async => cleanedLoader = true,
        backupRootOverride: backupRoot.path,
      );

      await task.startAsync();

      expect(task.status, TaskStatus.completed);
      expect(VersionConversionLock.instance.isLocked(v.id), isFalse);
      expect(saved, isTrue);
      expect(cleanedLoader, isTrue);
      expect(v.release, 'v136');
      expect(v.launcher, LauncherType.mindustry);
      expect(v.launcherPath, isNull);
      // 不兼容模组已自动禁用
      expect(incompatModFile.existsSync(), isFalse);
      expect(File('${incompatModFile.path}.disable').existsSync(), isTrue);
      // 备份已创建
      expect(backupRoot.listSync().isNotEmpty, isTrue);
    });
  });

  group('VersionIcon updating overlay', () {
    testWidgets('shows refresh overlay while locked and removes on unlock', (
      tester,
    ) async {
      final v = _makeVersion(id: 'icon-test');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: VersionIcon(version: v, height: 48)),
          ),
        ),
      );
      expect(find.byIcon(CuIcons.refresh), findsNothing);

      VersionConversionLock.instance.lock(v.id, 'task-icon');
      await tester.pump();
      expect(find.byIcon(CuIcons.refresh), findsOneWidget);

      VersionConversionLock.instance.unlock(v.id, taskId: 'task-icon');
      await tester.pump();
      expect(find.byIcon(CuIcons.refresh), findsNothing);
    });
  });

  group('VersionConvertPage UI system & responsive layout', () {
    Widget buildTestHost({
      required Mindustry source,
      required List<MindustryRelease> releases,
      required VersionConvertPlan plan,
      Locale locale = const Locale('zh'),
    }) {
      return MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.dark().copyWith(
          extensions: [AppColors.dark],
        ),
        home: Scaffold(
          body: VersionConvertPage(
            version: source,
            initialReleases: releases,
            initialPlan: plan,
          ),
        ),
      );
    }

    VersionConvertPlan buildSamplePlan(
      Mindustry source,
      MindustryRelease target,
    ) {
      const modA = InstalledModFile(
        path: '/tmp/mods/foo.jar',
        internalName: 'foo-mod',
        disabled: false,
        version: '1.2.0',
        copper: false,
      );
      const modB = InstalledModFile(
        path: '/tmp/mods/bar.jar',
        internalName: 'bar-mod',
        disabled: false,
        version: '0.9.0',
        copper: true,
      );
      return VersionConvertPlan(
        source: source,
        target: target,
        direction: VersionConvertDirection.downgrade,
        crossesMajorVersion: true,
        crossesV126Boundary: false,
        cachedBodyPath: null,
        modIndexAvailable: true,
        hasCloudBinding: false,
        checks: const [
          ConvertCheckItem(
            id: 'downgrade',
            severity: ConvertCheckSeverity.danger,
            title: '降级存在存档损坏风险',
            detail: '目标版本低于当前版本，旧版可能无法读取新版存档格式。',
          ),
          ConvertCheckItem(
            id: 'loader',
            severity: ConvertCheckSeverity.warning,
            title: '未找到适配目标版本的 Copper Loader',
            detail: '建议开启切回原版启动，避免启动崩溃。',
          ),
        ],
        loaderPlan: const LoaderConvertPlan(
          status: LoaderConvertStatus.noCompatibleLoader,
        ),
        modItems: [
          ModConvertItem(
            installed: modA,
            displayName: 'Foo Expansion',
            status: ModConvertStatus.autoReplace,
            reason: '可替换为 v1.1.0',
          ),
          ModConvertItem(
            installed: modB,
            displayName: 'Bar Copper Mod',
            status: ModConvertStatus.noCompatibleRelease,
            reason: '目标版本无适配包',
          ),
        ],
      );
    }

    for (final entry in <(String, Size)>[
      ('narrow 360x800', const Size(360, 800)),
      ('medium 880x720', const Size(880, 720)),
      ('wide 1280x900', const Size(1280, 900)),
    ]) {
      testWidgets('renders cleanly with zero overflow at ${entry.$1}', (
        tester,
      ) async {
        tester.view.physicalSize = entry.$2;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final source = _makeVersion(
          id: 'ui-src',
          tag: 'v154 主力存档',
          release: 'v154',
          launcher: LauncherType.copper,
        );
        final target = _makeRelease('v146');
        final releases = [
          _makeRelease('v159'),
          _makeRelease('v154'),
          target,
        ];
        final plan = buildSamplePlan(source, target);

        await tester.pumpWidget(
          buildTestHost(source: source, releases: releases, plan: plan),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(CuContentPanel), findsWidgets);
        expect(find.byType(VersionSettingCard), findsOneWidget);
        expect(find.byType(VersionSettingRow), findsWidgets);
        expect(find.byType(ExpandableSection), findsOneWidget);
        expect(find.byType(CuListTile), findsWidgets);
      });
    }
  });
}
