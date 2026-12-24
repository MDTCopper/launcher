import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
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

  group('AboutPage channel UI', () {
    testWidgets('展示当前构建通道徽标，并可在更新通道卡片切换通道', (tester) async {
      LauncherUpdate.debugSelectedChannelOverride =
          LauncherUpdate.currentBuildChannel;
      addTearDown(() => LauncherUpdate.debugSelectedChannelOverride = null);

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

      // Copper Launcher 瓦片与更新通道卡片正常展示
      expect(find.text('Copper Launcher'), findsOneWidget);
      expect(find.text('MIT'), findsOneWidget);
      expect(find.text('更新通道'), findsOneWidget);
      expect(find.text('RELEASE'), findsOneWidget);
      expect(find.text('BETA'), findsOneWidget);
      expect(find.text('ALPHA'), findsOneWidget);
      expect(find.textContaining('经过完整测试的稳定版本'), findsOneWidget);
      expect(find.textContaining('抢先体验即将发布的新特性'), findsOneWidget);
      expect(find.textContaining('第一时间获取最新功能'), findsOneWidget);

      // 点击切换为正式通道
      await tester.tap(find.text('RELEASE'));
      await tester.pumpAndSettle();
      expect(LauncherUpdate.selectedUpdateChannel, LauncherChannel.release);

      // 点击切换为公测通道
      await tester.tap(find.text('BETA'));
      await tester.pumpAndSettle();
      expect(LauncherUpdate.selectedUpdateChannel, LauncherChannel.beta);
    });
  });
}
