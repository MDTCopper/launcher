import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_meta.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/resource/map_view_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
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

List<MindustryTopMapMeta> _sampleMaps() => [
      MindustryTopMapMeta(
        id: 1001,
        name: '[accent]星环前哨站[]',
        description: '[stat]双核心协作防守[]，资源丰富，适合 4–8 人联机推进。',
        mode: MindustryTopMapMode.survive,
        width: 480,
        height: 480,
        tags: const [MindustryTopMapTag(label: 'v154')],
        previewUrl: 'https://example.invalid/map-audit-1.png',
        latestThreadId: 5001,
      ),
      MindustryTopMapMeta(
        id: 1002,
        name: '[gold]赤铁峡谷 PVP[]',
        description: '对称地形对抗，开局自带基础产线与电力枢纽。',
        mode: MindustryTopMapMode.pvp,
        width: 320,
        height: 320,
        tags: const [MindustryTopMapTag(label: 'v7')],
        previewUrl: 'https://example.invalid/map-audit-2.png',
        latestThreadId: 5002,
      ),
      MindustryTopMapMeta(
        id: 1003,
        name: '轨道试验场',
        description: '全资源沙盒蓝图测试与热力学验证区。',
        mode: MindustryTopMapMode.sandbox,
        width: 256,
        height: 256,
        tags: const [MindustryTopMapTag(label: 'v160')],
        previewUrl: 'https://example.invalid/map-audit-3.png',
        latestThreadId: 5003,
      ),
    ];

Widget _wrapMapPage(GlobalKey key) {
  final colors = AppColors.dark;
  return RepaintBoundary(
    key: key,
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
      home: Scaffold(
        backgroundColor: colors.pageBackground,
        body: const MapViewPage(),
      ),
    ),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    tempDir = Directory.systemTemp.createTempSync('copper_map_audit_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
  });

  tearDownAll(() {
    MapViewPage.debugDetailLoader = null;
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('MapViewPage 清理颜色标签、宽窄屏详情弹窗零溢出', (tester) async {
    MapViewPage.debugSeedMapsForTesting(_sampleMaps());
    MapViewPage.debugDetailLoader = (id) async => MindustryTopMapDetail.fromJson({
          'hash': id,
          'name': '[accent]星环前哨站[]',
          'thread': 5001,
          'user': {'name': '[gold]Commander[]', 'gid': 'u1'},
          'tags': {
            'name': '[accent]Orbital Outpost[]',
            'build': 154,
            'wave': 45,
            'mods': ['obelisk', 'betamindy'],
            'saved': 1765000000000,
          },
        });

    // 1. 窄屏 360×800 + 详情弹窗
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final narrowKey = GlobalKey();
    await tester.pumpWidget(_wrapMapPage(narrowKey));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('星环前哨站'), findsOneWidget);
    expect(find.textContaining('[accent]'), findsNothing);
    await _captureIfRequested(tester, narrowKey, 'map_audit_narrow_360.png');

    await tester.tap(find.text('星环前哨站'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('[stat]'), findsNothing);
    expect(find.textContaining('[gold]'), findsNothing);
    await _captureIfRequested(tester, narrowKey, 'map_detail_narrow_360.png');
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    // 2. 宽屏 1280×800 + 详情弹窗
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final wideKey = GlobalKey();
    await tester.pumpWidget(_wrapMapPage(wideKey));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, wideKey, 'map_audit_wide_1280.png');

    await tester.tap(find.text('星环前哨站'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, wideKey, 'map_detail_wide_1280.png');
  });
}
