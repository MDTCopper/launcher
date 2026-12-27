import 'package:copper_launcher/core/app_paths.dart';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/dialog/launcher_update_dialog.dart';
import 'package:copper_launcher/ui/pages/setting/launcher_setting_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LauncherRelease _rel({
  required String tag,
  String? name,
  String body = '常规优化',
  bool prerelease = false,
  List<LauncherAsset> assets = const [],
}) => LauncherRelease(
  tag: tag,
  name: name ?? tag,
  body: body,
  htmlUrl: 'https://example.invalid/releases/$tag',
  prerelease: prerelease,
  assets: assets,
);

List<LauncherAsset> _platformAssets() {
  if (Platform.isWindows) {
    return const [
      LauncherAsset(
        name: 'CopperLauncher-0.5.0-windows-setup.exe',
        url: 'https://example.invalid/setup.exe',
      ),
    ];
  }
  if (Platform.isLinux) {
    return const [
      LauncherAsset(
        name: 'CopperLauncher-0.5.0-linux-x86_64.AppImage',
        url: 'https://example.invalid/app.AppImage',
      ),
    ];
  }
  return const [
    LauncherAsset(
      name: 'CopperLauncher-0.5.0-android-universal.apk',
      url: 'https://example.invalid/app.apk',
    ),
  ];
}

void main() {
  group('LauncherUpdate 自动检查策略与分类', () {
    tearDown(() {
      LauncherUpdate.debugAutoUpdateModeOverride = null;
      LauncherUpdate.debugSelectedChannelOverride = null;
      LauncherUpdate.debugIgnoredTagsOverride = null;
      LauncherUpdate.debugSnoozeUntilOverride = null;
      LauncherUpdate.debugClockOverride = null;
      LauncherUpdate.debugFetchReleasesOverride = null;
    });

    test('classifyRelease 正确识别普通 / 重要更新（标明与长篇幅）/ 严重 Bug 修复', () {
      expect(
        LauncherUpdate.classifyRelease(_rel(tag: 'v0.5.1', body: '微调按钮间距')),
        LauncherUpdateImportance.normal,
      );
      expect(
        LauncherUpdate.classifyRelease(
          _rel(tag: 'v0.6.0', body: '[重要更新] 重构联机与云同步架构'),
        ),
        LauncherUpdateImportance.major,
      );
      expect(
        LauncherUpdate.classifyRelease(
          _rel(tag: 'v0.6.1', body: '更新内容详情：${'这是一段很长的更新说明。' * 70}'),
        ),
        LauncherUpdateImportance.major,
      );
      expect(
        LauncherUpdate.classifyRelease(
          _rel(tag: 'v0.6.2', body: '本次为【严重bug修复】，修复存档写入异常'),
        ),
        LauncherUpdateImportance.critical,
      );
      expect(
        LauncherUpdate.classifyRelease(
          _rel(tag: 'v0.6.3', name: 'v0.6.3 [hotfix]', body: 'Fix crash'),
        ),
        LauncherUpdateImportance.critical,
      );
    });

    test('四档提醒策略（every / major / critical / off）按规则过滤', () {
      final local = parseLocalVersion('v0.5.0', null);
      final normalRel = _rel(tag: 'v0.5.1', body: '小改动');
      final majorRel = _rel(tag: 'v0.5.2', body: '重要版本更新：全新特性');
      final criticalRel = _rel(tag: 'v0.5.3', body: '严重bug修复：修复崩溃');

      // every：普通更新即可提醒
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [normalRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.1',
      );

      // major：跳过普通更新，命中重要更新和严重修复
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [normalRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.major,
          ignoredTags: const {},
        ),
        isNull,
      );
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [majorRel, normalRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.major,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.2',
      );
      // 跨版本升级：最新是普通补丁但中间经过重要更新，仍提醒最新一版
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [
            _rel(tag: 'v0.5.4', body: '顺手修了个错别字'),
            majorRel,
          ],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.major,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.4',
      );

      // critical：跳过普通与重要更新，仅命中严重修复
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [majorRel, normalRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.critical,
          ignoredTags: const {},
        ),
        isNull,
      );
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [criticalRel, majorRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.critical,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.3',
      );

      // off：永不提醒
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [criticalRel],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.off,
          ignoredTags: const {},
        ),
        isNull,
      );
    });

    test('仅提醒所选通道及更稳定通道的更新（alpha 接收全部通道）', () {
      final localAlpha = parseLocalVersion('v0.5.0 alpha 1', 1);
      final localBeta = parseLocalVersion('v0.5.0 beta 1', 1);
      final localRelease = parseLocalVersion('v0.5.0', null);

      final releases = [
        _rel(tag: 'v0.6.0-alpha1', prerelease: true),
        _rel(tag: 'v0.5.5-beta1', prerelease: true),
        _rel(tag: 'v0.5.2', prerelease: false),
      ];

      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: localAlpha,
          releases: releases,
          channel: LauncherChannel.alpha,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {},
        )?.release.tag,
        'v0.6.0-alpha1',
      );
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: localBeta,
          releases: releases,
          channel: LauncherChannel.beta,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.5-beta1',
      );
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: localRelease,
          releases: releases,
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {},
        )?.release.tag,
        'v0.5.2',
      );
    });

    test('「下次一定」忽略指定版本，但更新的新版本出现后会重新提醒', () {
      final local = parseLocalVersion('v0.5.0', null);
      final v51 = _rel(tag: 'v0.5.1');
      final v52 = _rel(tag: 'v0.5.2');

      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [v51],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {'v0.5.1'},
        ),
        isNull,
      );
      expect(
        LauncherUpdate.selectAutoUpdateCandidate(
          local: local,
          releases: [v52, v51],
          channel: LauncherChannel.release,
          mode: LauncherAutoUpdateMode.every,
          ignoredTags: const {'v0.5.1'},
        )?.release.tag,
        'v0.5.2',
      );
    });

    test('「xx 天内不再提醒」覆盖自动检查：期间即使有新严重更新也不发请求不提醒，过期后恢复', () async {
      final t0 = DateTime.utc(2026, 12, 24, 10, 0);
      var fetchCalls = 0;

      LauncherUpdate.debugClockOverride = () => t0;
      LauncherUpdate.debugAutoUpdateModeOverride = LauncherAutoUpdateMode.every;
      LauncherUpdate.debugSelectedChannelOverride = LauncherChannel.release;
      LauncherUpdate.debugIgnoredTagsOverride = const {};
      LauncherUpdate.debugSnoozeUntilOverride = t0.add(const Duration(days: 7));
      LauncherUpdate.debugFetchReleasesOverride = () async {
        fetchCalls++;
        return [_rel(tag: 'v0.9.0', body: '[严重bug修复] 紧急修复')];
      };

      // 暂停期内：直接短路，不拉网、不提醒
      expect(LauncherUpdate.shouldAutoCheckNow(now: t0), isFalse);
      final duringSnooze = await LauncherUpdate.checkAutoUpdate(
        local: parseLocalVersion('v0.5.0', null),
        now: t0.add(const Duration(days: 6)),
      );
      expect(duringSnooze, isNull);
      expect(fetchCalls, 0);

      // 超过 7 天后：恢复检查并命中更新
      final afterSnooze = await LauncherUpdate.checkAutoUpdate(
        local: parseLocalVersion('v0.5.0', null),
        now: t0.add(const Duration(days: 7, minutes: 1)),
      );
      expect(afterSnooze?.release.tag, 'v0.9.0');
      expect(fetchCalls, 1);
    });
  });

  group('自动更新提醒弹窗与启动器设置页 UI 回归', () {
    late Directory tempDir;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = await Directory.systemTemp.createTemp('auto_update_check_');
      AppPaths.overrideForTesting(tempDir.path);
      await initAppConfig();
    });

    tearDownAll(() async {
      await config.flushSave();
      AppPaths.overrideForTesting(null);
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });
    tearDown(() {
      LauncherUpdate.debugAutoUpdateModeOverride = null;
      LauncherUpdate.debugSelectedChannelOverride = null;
      LauncherUpdate.debugIgnoredTagsOverride = null;
      LauncherUpdate.debugSnoozeUntilOverride = null;
      LauncherUpdate.debugClockOverride = null;
    });

    testWidgets('提醒弹窗支持「下次一定」「后台更新」及二级菜单（7/30/90 天 / 永不）', (
      tester,
    ) async {
      final now = DateTime.utc(2026, 12, 24, 12, 0);
      LauncherUpdate.debugClockOverride = () => now;
      LauncherUpdate.debugAutoUpdateModeOverride = LauncherAutoUpdateMode.every;
      LauncherUpdate.debugIgnoredTagsOverride = <String>{};
      LauncherUpdate.debugSnoozeUntilOverride = now.subtract(
        const Duration(days: 1),
      );

      final release = _rel(
        tag: 'v0.8.0',
        name: 'Copper Launcher v0.8.0',
        body: '[重要更新] 新功能说明',
        assets: _platformAssets(),
      );

      LauncherRelease? startedRelease;
      LauncherAsset? startedAsset;

      final theme = buildTheme(Brightness.dark, ThemeColor.copper);
      late BuildContext hostContext;
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. 「下次一定」忽略当前版本
      final f1 = showLauncherAutoUpdatePrompt(
        context: hostContext,
        release: release,
        channel: LauncherChannel.release,
      );
      await tester.pumpAndSettle();
      expect(find.text('发现新版本'), findsOneWidget);
      expect(find.text('重要更新'), findsOneWidget);
      await tester.tap(find.text('下次一定'));
      await tester.pumpAndSettle();
      await f1;
      expect(LauncherUpdate.isTagIgnored('v0.8.0'), isTrue);

      // 2. 「更新」后台触发更新任务
      final f2 = showLauncherAutoUpdatePrompt(
        context: hostContext,
        release: release,
        channel: LauncherChannel.release,
        onStartBackgroundUpdate: (r, a) {
          startedRelease = r;
          startedAsset = a;
        },
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();
      await f2;
      expect(startedRelease?.tag, 'v0.8.0');
      expect(startedAsset, isNotNull);

      // 3. 二级菜单选择「30 天内不再提醒」
      final f3 = showLauncherAutoUpdatePrompt(
        context: hostContext,
        release: release,
        channel: LauncherChannel.release,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('不再提醒'));
      await tester.pumpAndSettle();
      expect(find.text('7 天内不再提醒'), findsOneWidget);
      expect(find.text('30 天内不再提醒'), findsOneWidget);
      expect(find.text('90 天内不再提醒'), findsOneWidget);
      expect(find.text('永不（关闭自动检查）'), findsOneWidget);
      await tester.tap(find.text('30 天内不再提醒'));
      await tester.pumpAndSettle();
      await f3;
      expect(LauncherUpdate.isSnoozedAt(now), isTrue);
      expect(
        LauncherUpdate.snoozeUntil,
        now.add(const Duration(days: 30)),
      );

      // 4. 二级菜单选择「永不（关闭自动检查）」
      final f4 = showLauncherAutoUpdatePrompt(
        context: hostContext,
        release: release,
        channel: LauncherChannel.release,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('不再提醒'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('永不（关闭自动检查）'));
      await tester.pumpAndSettle();
      await f4;
      expect(LauncherUpdate.autoUpdateMode, LauncherAutoUpdateMode.off);
    });

    testWidgets('LauncherSettingPage 展示自动检查策略下拉与暂停期恢复按钮', (tester) async {
      final now = DateTime.utc(2026, 12, 24, 12, 0);
      LauncherUpdate.debugClockOverride = () => now;
      LauncherUpdate.debugSelectedChannelOverride = LauncherChannel.release;
      LauncherUpdate.debugAutoUpdateModeOverride = LauncherAutoUpdateMode.major;
      LauncherUpdate.debugSnoozeUntilOverride = now.add(
        const Duration(days: 7),
      );

      final theme = buildTheme(Brightness.dark, ThemeColor.copper);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: const Scaffold(body: LauncherSettingPage()),
        ),
      );
      await tester.pumpAndSettle();

      // 桌面 CuListView 禁用手势拖动，改用滚动位置步进定位目标控件
      final target = find.byKey(const ValueKey('launcherAutoUpdateSelect'));
      final scrollState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      for (var offset = 0.0;
          target.evaluate().isEmpty && offset <= scrollState.position.maxScrollExtent + 300;
          offset += 300) {
        scrollState.position.jumpTo(
          offset.clamp(0.0, scrollState.position.maxScrollExtent),
        );
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();

      expect(find.text('自动检查更新'), findsOneWidget);
      expect(find.text('重要版本更新'), findsOneWidget);
      expect(find.text('立即恢复'), findsOneWidget);

      // 点「立即恢复」清除暂停
      await tester.tap(find.text('立即恢复'));
      await tester.pumpAndSettle();
      expect(LauncherUpdate.isSnoozedAt(now), isFalse);
      expect(find.text('立即恢复'), findsNothing);

      // 展开下拉框并切换为「仅严重 Bug 修复」
      await tester.tap(find.byKey(const ValueKey('launcherAutoUpdateSelect')));
      await tester.pumpAndSettle();
      expect(find.text('每次更新都提醒'), findsOneWidget);
      expect(find.text('仅严重 Bug 修复'), findsOneWidget);
      expect(find.text('不提醒'), findsOneWidget);

      await tester.tap(find.text('仅严重 Bug 修复'));
      await tester.pumpAndSettle();
      expect(LauncherUpdate.autoUpdateMode, LauncherAutoUpdateMode.critical);
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
