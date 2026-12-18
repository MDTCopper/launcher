import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/pages/onboarding/bridge_install_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

Future<void> _capture(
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

Widget _wrap(GlobalKey boundaryKey, Widget child) {
  final useCjk = Platform.environment['RENDER_SHOTS_DIR'] != null;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  final theme = useCjk
      ? base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'TestCJK'),
        )
      : base;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: RepaintBoundary(key: boundaryKey, child: child),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_bridge_install_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    BridgeInstallPage.debugVersionsLoader = null;
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets('BridgeInstallPage confirm, advanced options, skip & visual render', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var skipped = false;
    final key = GlobalKey();

    // 1. Confirm state (collapsed)
    await tester.pumpWidget(
      _wrap(
        key,
        BridgeInstallPage.debugState(
          key: const ValueKey('confirm'),
          onReady: () {},
          onSkip: () => skipped = true,
          debugState: const BridgeInstallDebugState(
            phase: BridgeInstallPhase.confirm,
            jreVersions: ['25', '21', '17'],
            bridgeTags: ['v0.2.0', 'v0.1.9'],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('确认并开始准备'), findsOneWidget);
    expect(find.text('跳过（不建议）'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, key, 'bridge_install_new_confirm.png');

    // 2. Expand Advanced Options & verify controls
    await tester.tap(find.text('高级选项'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('镜像策略'), findsOneWidget);
    expect(find.text('代理方式'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, key, 'bridge_install_new_advanced.png');

    // 3. Skip confirmation dialog
    await tester.ensureVisible(find.text('跳过（不建议）'));
    await tester.tap(find.text('跳过（不建议）'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('确认跳过运行环境准备？'), findsOneWidget);
    await tester.tap(find.text('仍要跳过'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(skipped, isTrue);

    // 4. Installing state: total == 0 must NOT render CuPercentBar
    await tester.pumpWidget(
      _wrap(
        key,
        BridgeInstallPage.debugState(
          key: const ValueKey('installing_zero'),
          onReady: () {},
          debugState: BridgeInstallDebugState(
            phase: BridgeInstallPhase.installing,
            abi: 'arm64-v8a',
            activeStep: 1,
            status: '正在解压 Java 运行环境…',
            download: HttpDownloadState(downloaded: 0, total: 0, progress: 0),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(CuPercentBar), findsNothing);
    expect(tester.takeException(), isNull);

    // 5. Installing state: downloading with known total
    await tester.pumpWidget(
      _wrap(
        key,
        BridgeInstallPage.debugState(
          key: const ValueKey('installing_dl'),
          onReady: () {},
          debugState: BridgeInstallDebugState(
            phase: BridgeInstallPhase.installing,
            abi: 'arm64-v8a',
            activeStep: 1,
            status: '正在下载 Java 运行环境…',
            download: HttpDownloadState(
              downloaded: 24 * 1024 * 1024,
              total: 52 * 1024 * 1024,
              speed: 3.4 * 1024 * 1024,
              progress: 24 / 52,
              status: HttpDownloadStatus.downloading,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(CuPercentBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, key, 'bridge_install_new_installing.png');

    // 6. Failed state + Adjust Options jump back to confirm with advanced open
    await tester.pumpWidget(
      _wrap(
        key,
        BridgeInstallPage.debugState(
          key: const ValueKey('failed'),
          onReady: () {},
          onSkip: () {},
          debugState: const BridgeInstallDebugState(
            phase: BridgeInstallPhase.failed,
            error:
                'HandshakeException: Connection terminated during handshake (OS Error: Connection reset by peer)',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('调整配置'), findsOneWidget);
    expect(find.text('复制'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, key, 'bridge_install_new_failed.png');

    await tester.tap(find.text('调整配置'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('确认并开始准备'), findsOneWidget);
    expect(find.text('镜像策略'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tear down DynamicBackground timers cleanly
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
