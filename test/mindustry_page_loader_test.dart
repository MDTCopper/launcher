import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/dialog/loader_picker_dialog.dart';
import 'package:copper_launcher/ui/pages/mindustry/mindustry_download_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

MindustryRelease _release(
  String tag,
  String name,
  String date, {
  bool be = false,
}) => MindustryRelease(
  tag: tag,
  name: name,
  releaseDate: date,
  describe: '',
  isBe: be,
  assets: [
    MindustryReleaseAsset(
      name: be ? 'Mindustry-BE-Desktop-27793.jar' : 'Mindustry.jar',
      officialUrl:
          'https://github.com/Anuken/Mindustry/releases/download/$tag/Mindustry.jar',
      size: 60 * 1024 * 1024,
    ),
  ],
);

List<MindustryRelease> _sampleReleases() => [
  _release('v160.5', 'v8 Build 160.5', '2026-11-20T10:00:00Z'),
  _release('v159.7', 'v8 Build 159.7', '2026-11-02T10:00:00Z'),
  _release('v146', 'v7 Build 146', '2026-08-21T10:00:00Z'),
  _release('v136', 'v7 Build 136', '2026-05-01T10:00:00Z'),
  _release('v126', 'v6 Build 126', '2026-02-11T10:00:00Z'),
];

MindustryRelease _betaRelease() => _release(
  '27793',
  'BE Build 27793',
  '2026-11-25T10:00:00Z',
  be: true,
);

Future<void> _loadFontsIfRendering() async {
  if (Platform.environment['RENDER_SHOTS_DIR'] == null) return;
  final cjk = File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
  if (cjk.existsSync()) {
    await (FontLoader('TestCJK')
          ..addFont(Future.value(ByteData.sublistView(cjk.readAsBytesSync()))))
        .load();
  }
  final icons = File('assets/fonts/copper_icons.ttf');
  if (icons.existsSync()) {
    await (FontLoader('CopperIcons')
          ..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
        .load();
  }
}

Future<void> _captureIfRequested(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2.0);
  final bytes = await tester.runAsync(() async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('$outDir/$filename').writeAsBytesSync(bytes);
}

Widget _wrapApp(GlobalKey boundaryKey, Widget child) {
  final useCjk = Platform.environment['RENDER_SHOTS_DIR'] != null;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  final colors = base.extension<AppColors>()!;
  final theme = useCjk
      ? base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'TestCJK'),
          primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'TestCJK'),
        )
      : base;
  return RepaintBoundary(
    key: boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme,
      home: Scaffold(backgroundColor: colors.pageBackground, body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempRoot;

  setUpAll(() async {
    tempRoot = await Directory.systemTemp.createTemp('copper_mindustry_ui_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    MindustryDownloadPage.debugReset();
    LoaderSelectorView.debugRemoteLoaders = null;
    LoaderSelectorView.debugSupport = null;
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      try {
        await tempRoot.delete(recursive: true);
      } catch (_) {}
    }
  });

  setUp(() {
    MindustryDownloadPage.debugReset();
    MindustryDownloadPage.debugSeed(
      versions: _sampleReleases(),
      latestBeta: _betaRelease(),
    );
    LoaderSelectorView.debugRemoteLoaders = const [
      (
        tag: '0.1.3',
        url:
            'https://github.com/MDTCopper/loader/releases/download/0.1.3/loader-0.1.3.jar',
      ),
      (
        tag: '0.1.2',
        url:
            'https://github.com/MDTCopper/loader/releases/download/0.1.2/loader-0.1.2.jar',
      ),
      (
        tag: '0.1.0',
        url:
            'https://github.com/MDTCopper/loader/releases/download/0.1.0/loader-0.1.0.jar',
      ),
    ];
    LoaderSelectorView.debugSupport = LoaderSupport.parse({
      '>=0.1.2': '146 - 160.8 || 24369 - 27928',
      '<0.1.2': '>=126 <146',
    });
  });

  testWidgets('三档视口渲染无溢出，宽屏不重复操作按钮，排序支持升降序', (tester) async {
    addTearDown(tester.view.reset);
    for (final spec in const [
      (size: Size(360, 720), name: 'mindustry_narrow_360.png'),
      (size: Size(880, 495), name: 'mindustry_standard_880.png'),
      (size: Size(1280, 720), name: 'mindustry_wide_1280.png'),
    ]) {
      tester.view.physicalSize = spec.size;
      tester.view.devicePixelRatio = 1.0;

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        _wrapApp(boundaryKey, const MindustryDownloadPage()),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      if (spec.size.width >= 1200) {
        expect(find.text('下载指定 build'), findsOneWidget);
      }

      final sortSelect = find.byWidgetPredicate(
        (w) => w is CuSelect && w.sortDescending != null,
      );
      expect(sortSelect, findsOneWidget);

      await _captureIfRequested(tester, boundaryKey, spec.name);
    }
  });

  testWidgets('下载弹窗内嵌原版/Copper 加载器分段切换与自动预选', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(880, 620);
    tester.view.devicePixelRatio = 1.0;

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      _wrapApp(boundaryKey, const MindustryDownloadPage()),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const ValueKey('mindustry-row-v160.5')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    expect(find.byType(CuSegment), findsOneWidget);
    expect(find.byType(LoaderSelectorView), findsNothing);

    await tester.tap(find.text('Copper 模组加载器').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    expect(find.byType(LoaderSelectorView), findsOneWidget);
    expect(find.text('Copper 0.1.3'), findsOneWidget);
    expect(find.text('推荐'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _captureIfRequested(
      tester,
      boundaryKey,
      'mindustry_download_loader_dialog.png',
    );

    await tester.tap(find.text('原版启动').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.byType(LoaderSelectorView), findsNothing);
  });
}
