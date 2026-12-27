import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/pages/mindustry/mindustry_download_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Future<void> _loadCjkFontIfNeeded() async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  const candidates = [
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      final loader = FontLoader('TestCJK')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

ThemeData _testTheme() {
  final useCjk = (Platform.environment['RENDER_SHOTS_DIR'] ?? '').isNotEmpty;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  return useCjk
      ? base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'TestCJK'))
      : base;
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
    image.dispose();
    return byteData?.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File(p.join(outDir, filename)).writeAsBytesSync(bytes);
}

MindustryRelease _release({
  required String tag,
  required String name,
  bool isBe = false,
  String date = '2025-12-01T00:00:00Z',
  bool withAsset = true,
  String url = 'https://github.com/Anuken/Mindustry/releases/download/v146/Mindustry.jar',
}) => MindustryRelease(
  tag: tag,
  name: name,
  releaseDate: date,
  describe: '',
  isBe: isBe,
  assets: withAsset
      ? [
          MindustryReleaseAsset(
            name: 'Mindustry.jar',
            size: 64 * 1024 * 1024,
            officialUrl: url,
          ),
        ]
      : const [],
);

void main() {
  late Directory tempRoot;

  setUpAll(() async {
    tempRoot = await Directory.systemTemp.createTemp('v05_mindustry_audit_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
    await _loadCjkFontIfNeeded();
  });

  tearDownAll(() async {
    MindustryDownloadPage.debugReset();
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      try {
        await tempRoot.delete(recursive: true);
      } catch (_) {}
    }
  });

  setUp(() {
    MindustryDownloadPage.debugReset();
    config.setting.downloadOptions.bodySource =
        BodySourceStrategy.domesticFirst;
  });

  Widget wrapPage(GlobalKey boundaryKey) {
    final bottomNav = ShellBottomNavController();
    addTearDown(bottomNav.dispose);
    return MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _testTheme(),
      home: ShellBottomNavScope(
        controller: bottomNav,
        child: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: const MindustryDownloadPage(),
          ),
        ),
      ),
    );
  }

  testWidgets(
    '分类计数包含最新 BE 且剔除无资产版本，宽屏/窄屏渲染零溢出并生成截图',
    (tester) async {
      MindustryDownloadPage.debugSeed(
        versions: [
          _release(tag: 'v150-empty', name: 'Draft v150', withAsset: false),
          _release(tag: 'v146', name: 'v146', date: '2024-03-10T00:00:00Z'),
          _release(tag: 'v145.1', name: 'v145.1', date: '2023-08-20T00:00:00Z'),
          _release(tag: 'v135', name: 'v135', date: '2022-01-15T00:00:00Z'),
        ],
        latestBeta: _release(
          tag: '26400',
          name: 'BE 26400',
          isBe: true,
          date: '2026-12-10T00:00:00Z',
        ),
      );

      addTearDown(tester.view.reset);

      // 1280px 宽屏：3 个有效正式版 + 1 个最新 BE = 共 4 个版本
      tester.view.physicalSize = const Size(1280, 760);
      tester.view.devicePixelRatio = 1.0;
      final wideKey = GlobalKey();
      await tester.pumpWidget(wrapPage(wideKey));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull);
      // 总计应为 4（不含无资产的 Draft v150）
      expect(find.textContaining('4'), findsWidgets);
      expect(find.text('Draft v150'), findsNothing);
      await _captureIfRequested(
        tester,
        wideKey,
        'v05_mindustry_download_1280.png',
      );

      // 360px 窄屏
      tester.view.physicalSize = const Size(360, 720);
      final narrowKey = GlobalKey();
      await tester.pumpWidget(wrapPage(narrowKey));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull);
      await _captureIfRequested(
        tester,
        narrowKey,
        'v05_mindustry_download_360.png',
      );
    },
  );

  testWidgets('仅国内源且该版本无国内镜像时，下载弹窗禁用开始下载按钮', (tester) async {
    config.setting.downloadOptions.bodySource = BodySourceStrategy.domesticOnly;
    MindustryDownloadPage.debugSeed(
      versions: [
        _release(
          tag: 'v146',
          name: 'v146-github-only',
          url: 'https://github.com/Anuken/Mindustry/releases/download/v146/Mindustry.jar',
        ),
      ],
    );

    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1024, 720);
    tester.view.devicePixelRatio = 1.0;

    final key = GlobalKey();
    await tester.pumpWidget(wrapPage(key));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    await tester.tap(find.byKey(const ValueKey('mindustry-row-v146')));
    await tester.pump(const Duration(milliseconds: 250));

    final startBtnFinder = find.widgetWithText(CuButton, '开始下载');
    expect(startBtnFinder, findsOneWidget);
    final startBtn = tester.widget<CuButton>(startBtnFinder);
    expect(startBtn.enabled, isFalse);
  });

  testWidgets('加载态不会触发重复刷新循环', (tester) async {
    MindustryDownloadPage.debugForceLoading = true;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;

    final key = GlobalKey();
    await tester.pumpWidget(wrapPage(key));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(MindustryDownloadPage.debugFetchCount, 1);
  });

  testWidgets('异步载入完成后通过 SectionStage 舞台动画切换到版本列表与最新版卡片', (tester) async {
    final completer = Completer<bool>();
    MindustryDownloadPage.debugFetchLoader = () => completer.future;

    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1024, 720);
    tester.view.devicePixelRatio = 1.0;

    final key = GlobalKey();
    await tester.pumpWidget(wrapPage(key));
    await tester.pump(const Duration(milliseconds: 50));

    // 载入中：显示加载态，尚未出现版本行
    expect(find.byType(DotMatrixLoading), findsOneWidget);
    expect(find.byKey(const ValueKey('mindustry-row-v146')), findsNothing);

    // 模拟网络拉取完成并写入结果
    MindustryDownloadPage.debugSeed(
      versions: [
        _release(tag: 'v146', name: 'v146', date: '2024-03-10T00:00:00Z'),
        _release(tag: 'v135', name: 'v135', date: '2022-01-15T00:00:00Z'),
      ],
      latestBeta: _release(
        tag: '26400',
        name: 'BE 26400',
        isBe: true,
        date: '2026-12-10T00:00:00Z',
      ),
    );
    completer.complete(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    // 过渡中段：加载态正在退场队列播放退场，版本列表与最新版卡片均在舞台时间轴推进中
    expect(find.byType(DotMatrixLoading), findsOneWidget);
    final rowFinder = find.byKey(const ValueKey('mindustry-row-v146'));
    expect(rowFinder, findsOneWidget);
    final rowScope = StageScope.maybeOf(tester.element(rowFinder));
    expect(rowScope, isNotNull);
    expect(rowScope!.timeline.value, greaterThan(0.0));
    expect(rowScope.timeline.value, lessThan(1.0));

    final latestStageFinder = find.byKey(const ValueKey('mindustry-latest-stage'));
    expect(latestStageFinder, findsOneWidget);
    final latestTitleFinder = find.descendant(
      of: latestStageFinder,
      matching: find.text('最新正式版'),
    );
    expect(latestTitleFinder, findsOneWidget);
    final latestScope = StageScope.maybeOf(tester.element(latestTitleFinder));
    expect(latestScope, isNotNull);
    expect(latestScope!.timeline.value, greaterThan(0.0));
    expect(latestScope.timeline.value, lessThan(1.0));

    // 动画落定后：加载态已退清，新列表保持就位
    await tester.pumpAndSettle();
    expect(find.byType(DotMatrixLoading), findsNothing);
    expect(rowFinder, findsOneWidget);
    expect(StageScope.maybeOf(tester.element(rowFinder))?.timeline.value, 1.0);
  });
}
