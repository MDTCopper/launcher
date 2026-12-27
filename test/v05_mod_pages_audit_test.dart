import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/future/readme_loader.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/pages/resource/mod_download_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  final copperLoader = FontLoader('CopperIcons')
    ..addFont(
      File('assets/fonts/copper_icons.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(Uint8List.fromList(b))),
    );
  await copperLoader.load();

  for (final path in [
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc',
  ]) {
    final file = File(path);
    if (file.existsSync()) {
      final cjkLoader = FontLoader('TestCJK')
        ..addFont(
          file
              .readAsBytes()
              .then((b) => ByteData.sublistView(Uint8List.fromList(b))),
        );
      await cjkLoader.load();
      break;
    }
  }
}

Future<void> _captureIfRequested(
  WidgetTester tester,
  GlobalKey key,
  String filename,
) async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('$outDir/$filename').writeAsBytesSync(bytes);
}

ModOfficialListEntry _sampleMod() => ModOfficialListEntry(
      repo: 'rainfallllll/obelisk',
      name: '[accent]Obelisk 方碑[]',
      author: '[gold]rainfallllll[]',
      description: '[stat]工业热力学[]与轨道物流科幻拓展模组，包含多级产线与太空站系统。',
      stars: 312,
      lastUpdated: DateTime.now().subtract(const Duration(days: 5)),
      hasJava: true,
      hasScripts: true,
      hasIcon: false,
      totalDownloads: 9200,
      minGameVersion: '146',
      releasesPath: 'mods/rainfallllll-obelisk.json',
      gameVersionRanges: const [
        GameVersionRange(from: '146', to: '154'),
      ],
    );

List<ModRelease> _sampleReleases() => [
      ModRelease(
        name: 'Obelisk v0.5.0-beta',
        describe: 'Beta release',
        tag: 'v0.5.0-beta',
        releaseDate: '2026-12-12T08:00:00Z',
        downloadCount: 1840,
        sizeBytes: 14 * 1024 * 1024,
        minGameVersion: '146',
        gameVersionRanges: const [GameVersionRange(from: '146', to: '154')],
        assets: [
          GithubApiReleaseAsset(
            name: 'obelisk-v0.5.0-beta.jar',
            url: 'https://example.invalid/obelisk-v0.5.0-beta.jar',
            size: 14 * 1024 * 1024,
            downloadCount: 1840,
          ),
        ],
      ),
      ModRelease(
        name: 'Obelisk v0.4.2',
        describe: 'Stable release',
        tag: 'v0.4.2',
        releaseDate: '2026-11-20T10:30:00Z',
        downloadCount: 5320,
        sizeBytes: 12 * 1024 * 1024,
        minGameVersion: '146',
        gameVersionRanges: const [GameVersionRange(from: '146', to: '149')],
        assets: [
          GithubApiReleaseAsset(
            name: 'obelisk-v0.4.2.jar',
            url: 'https://example.invalid/obelisk-v0.4.2.jar',
            size: 12 * 1024 * 1024,
            downloadCount: 5320,
          ),
        ],
      ),
    ];

Widget _wrapModDownload(GlobalKey boundaryKey, ModOfficialListEntry mod) {
  final colors = AppColors.dark;
  return RepaintBoundary(
    key: boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: colors.pageBackground,
        extensions: [colors],
        textTheme: ThemeData.dark().textTheme.apply(
              fontFamily: 'TestCJK',
              bodyColor: colors.itemPrimary,
              displayColor: colors.itemPrimary,
            ),
      ),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: RouteSettings(
          name: '/mod_view/download',
          arguments: {'mod': mod},
        ),
        builder: (_) => Scaffold(
          backgroundColor: colors.pageBackground,
          body: const ModDownloadPage(),
        ),
      ),
    ),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    tempDir = Directory.systemTemp.createTempSync('copper_mod_audit_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
  });

  tearDownAll(() {
    ModDownloadPage.debugSelectedVersionOverride = null;
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('ModDownloadPage 窄屏/宽屏与详情/下载/README 附属弹窗零溢出且清理颜色标签', (
    tester,
  ) async {
    final mod = _sampleMod();
    ModDownloadPage.debugSelectedVersionOverride = '154';
    ModDownloadPage.debugSeedForTesting(
      mod: mod,
      releases: _sampleReleases(),
    );

    // 1. 窄屏 360×800
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final narrowKey = GlobalKey();
    await tester.pumpWidget(_wrapModDownload(narrowKey, mod));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Obelisk 方碑'), findsWidgets);
    expect(find.textContaining('[accent]'), findsNothing);
    await _captureIfRequested(tester, narrowKey, 'mod_download_narrow_360.png');

    // 2. 宽屏 1280×800 + 详情弹窗 + 下载确认弹窗 + README 弹窗
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final wideKey = GlobalKey();
    await tester.pumpWidget(_wrapModDownload(wideKey, mod));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, wideKey, 'mod_download_wide_1280.png');

    // 打开详情弹窗
    await tester.tap(find.byIcon(CuIcons.info));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('[stat]'), findsNothing);
    await _captureIfRequested(tester, wideKey, 'mod_detail_dialog.png');
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    // 打开下载确认弹窗
    await tester.tap(find.text('Obelisk v0.5.0-beta'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('obelisk-v0.5.0-beta.jar'), findsOneWidget);
    await _captureIfRequested(tester, wideKey, 'mod_download_dialog.png');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    // 打开 README 弹窗（注入离线 Markdown 避免真实网络请求）
    final ctx = tester.element(find.byType(ModDownloadPage));
    CuDialog.showPanel<void>(
      ctx,
      title: 'Obelisk 方碑 README',
      icon: CuIcons.article,
      maxWidth: 720,
      contentMaxHeight: 540,
      builder: (_) => ModNetReadmeLoader(
        mod: mod,
        readmeFetcher: (_) async =>
            '# Obelisk 方碑\n\n> [!IMPORTANT]\n> 需要 Mindustry v146+ 运行环境。\n\n- 工业热力学与轨道物流\n- 31 关战役与空间站体系',
      ),
      actions: const [
        CuDialogAction<void>(
          label: '关闭',
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byIcon(CuIcons.arrowBack), findsNothing);
    await _captureIfRequested(tester, wideKey, 'mod_readme_dialog.png');
  });
}
