import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/launcher_setting_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LauncherUpdate channel selection', () {
    const releases = [
      LauncherRelease(
        tag: 'v0.3.0-alpha2',
        name: 'v0.3.0 alpha 2',
        body: '',
        htmlUrl: 'https://example.com/alpha',
        prerelease: true,
        assets: [],
      ),
      LauncherRelease(
        tag: 'v0.2.5-beta1',
        name: 'v0.2.5 beta 1',
        body: '',
        htmlUrl: 'https://example.com/beta',
        prerelease: true,
        assets: [],
      ),
      LauncherRelease(
        tag: 'v0.2.1',
        name: 'v0.2.1',
        body: '',
        htmlUrl: 'https://example.com/release',
        prerelease: false,
        assets: [],
      ),
    ];

    test('parseChannelName parses valid names and rejects unknown values', () {
      expect(LauncherUpdate.parseChannelName('alpha'), LauncherChannel.alpha);
      expect(LauncherUpdate.parseChannelName('BETA'), LauncherChannel.beta);
      expect(
        LauncherUpdate.parseChannelName(' release '),
        LauncherChannel.release,
      );
      expect(LauncherUpdate.parseChannelName('canary'), isNull);
      expect(LauncherUpdate.parseChannelName(null), isNull);
    });

    test('newestFor respects explicit channel override over local build channel', () {
      final localRelease = parseLocalVersion('v0.2.0', 1);
      final localAlpha = parseLocalVersion('v0.2.0 alpha 3', 9);

      // 正式版用户主动切到内测通道：可收到 alpha
      expect(
        LauncherUpdate.newestFor(
          local: localRelease,
          releases: releases,
          channel: LauncherChannel.alpha,
        )?.tag,
        'v0.3.0-alpha2',
      );
      // 正式版用户切到公测通道：只收到 beta/release，不吃 alpha
      expect(
        LauncherUpdate.newestFor(
          local: localRelease,
          releases: releases,
          channel: LauncherChannel.beta,
        )?.tag,
        'v0.2.5-beta1',
      );
      // 内测版用户切到正式通道：只收到 release
      expect(
        LauncherUpdate.newestFor(
          local: localAlpha,
          releases: releases,
          channel: LauncherChannel.release,
        )?.tag,
        'v0.2.1',
      );
    });
  });

  group('AboutPage & LauncherSettingPage update channel UI', () {
    late Directory tempDir;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = await Directory.systemTemp.createTemp('about_update_channel_');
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

    testWidgets('关于页保留身份与当前构建通道徽标，不再展示更新设置项', (tester) async {
      final theme = buildTheme(Brightness.dark, ThemeColor.copper);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: const Scaffold(body: AboutPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Copper Launcher'), findsOneWidget);
      expect(find.text('MIT'), findsOneWidget);
      expect(find.text('更新通道'), findsNothing);
      expect(find.text('自动检查更新'), findsNothing);
    });

    testWidgets('启动器设置页展示统一风格的更新通道分段选择并可切换通道', (tester) async {
      LauncherUpdate.debugSelectedChannelOverride = LauncherChannel.alpha;
      addTearDown(() => LauncherUpdate.debugSelectedChannelOverride = null);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final theme = buildTheme(Brightness.dark, ThemeColor.copper);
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
      final target = find.byKey(const ValueKey('launcherUpdateChannelSelect'));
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

      expect(find.text('更新通道'), findsOneWidget);
      expect(find.textContaining('第一时间获取最新功能'), findsOneWidget);

      // 点击切换为正式版通道
      await tester.tap(find.text('正式').last);
      await tester.pumpAndSettle();
      expect(LauncherUpdate.selectedUpdateChannel, LauncherChannel.release);
      expect(find.textContaining('经过完整测试的稳定版本'), findsOneWidget);

      // 点击切换为公测版通道
      await tester.tap(find.text('公测').last);
      await tester.pumpAndSettle();
      expect(LauncherUpdate.selectedUpdateChannel, LauncherChannel.beta);
      expect(find.textContaining('抢先体验即将发布的新特性'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
