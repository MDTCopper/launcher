import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/tasks/mod_update_task.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/domain/update/update_models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 造带完整字段的模组 jar（支持 author / description / copper / conflicts）
void _writeRichModFile(
  String path, {
  required String name,
  required String version,
  String author = 'Tester',
  String description = '',
  bool copper = false,
  bool hidden = false,
  List<String> dependencies = const [],
  List<String> conflicts = const [],
}) {
  final fileName = copper ? 'copper.mod.json' : 'mod.json';
  final payload = copper
      ? {
          'version': 1,
          'meta': {
            'name': name,
            'version': version,
            'author': author,
            'description': description,
            if (hidden) 'hidden': true,
            'dependencies': {for (final dep in dependencies) dep: '*'},
            'conflicts': conflicts,
          },
        }
      : {
          'name': name,
          'version': version,
          'author': author,
          'description': description,
          'dependencies': dependencies,
        };
  final archive = Archive()
    ..add(ArchiveFile.string(fileName, jsonEncode(payload)));
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
}

/// 挂出带路由参数与主题壳的 VersionSettingPage 并切换到「模组」分段
Future<void> _pumpModsSection(
  WidgetTester tester, {
  required Mindustry version,
  Size surfaceSize = const Size(960, 760),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final topBar = PageTopBarController();
  final bottomNav = ShellBottomNavController();
  addTearDown(topBar.dispose);
  addTearDown(bottomNav.dispose);

  final theme = buildTheme(Brightness.dark, ThemeColor.copper);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme,
      onGenerateRoute: (settings) {
        return MaterialPageRoute<void>(
          settings: RouteSettings(
            name: versionSettingPageRouteKey,
            arguments: {'version': version},
          ),
          builder: (_) => PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: const Scaffold(body: VersionSettingPage()),
            ),
          ),
        );
      },
    ),
  );
  await tester.pumpAndSettle();

  // 切到「模组」分段（CuSegment 在 Stack 里先放隐形粗体占位，点 .last 命中真实文字）
  await tester.tap(find.text('模组').last);
  await tester.pump();
  for (var attempt = 0; attempt < 30; attempt++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    if (find.text('正在读取…').evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempRoot;
  late Mindustry version;
  late String modsDir;

  setUp(() {
    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    tempRoot = Directory.systemTemp.createTempSync('version_setting_mods_test');
    version = fixtureVersion(tempRoot);
    modsDir = version.modsPath;
    Directory(modsDir).createSync(recursive: true);

    _writeRichModFile(
      p.join(modsDir, 'copper-core-1.0.jar'),
      name: 'Copper Core',
      version: '1.0.0',
      author: 'Copper Team',
      description: '加载器核心运行库',
      copper: true,
    );
    _writeRichModFile(
      p.join(modsDir, 'alpha-mod.jar'),
      name: 'Alpha Expansion',
      version: '2.1.0',
      author: 'Alice',
      description: '一个扩展科技树的测试模组',
      copper: true,
      conflicts: ['beta-conflict'],
    );
    _writeRichModFile(
      p.join(modsDir, 'beta-mod.jar'),
      name: 'Beta Tech',
      version: '1.5.0',
      author: 'Bob',
      description: '原版科技模组',
      dependencies: ['alpha-expansion'],
    );
    _writeRichModFile(
      p.join(modsDir, 'gamma-mod.jar.disable'),
      name: 'Gamma Legacy',
      version: '0.9.0',
      author: 'Charlie',
      description: '已禁用的旧模组',
    );
  });

  tearDown(() {
    VersionSettingPage.resetTestingHooks();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  test('prepareModFilesForSharing：启用态零拷贝，禁用态剥离 .disable 且避免重名冲突', () async {
    final shareRoot = Directory(p.join(tempRoot.path, 'share_tmp'));
    final enabledPath = p.join(modsDir, 'beta-mod.jar');
    final disabledPath = p.join(modsDir, 'gamma-mod.jar.disable');

    final copperDir = modsDirPathIn(version.dataPath, copper: true);
    final duplicateDisabledPath = p.join(copperDir, 'gamma-mod.jar.disabled');
    File(duplicateDisabledPath)
      ..createSync(recursive: true)
      ..writeAsStringSync('duplicate-bytes');

    final prepared = await prepareModFilesForSharing(
      [
        enabledPath,
        disabledPath,
        duplicateDisabledPath,
        p.join(modsDir, 'missing.jar'),
      ],
      tempRoot: shareRoot,
    );

    expect(prepared.length, 3);
    expect(prepared[0], enabledPath);
    expect(p.basename(prepared[1]), 'gamma-mod.jar');
    expect(p.basename(prepared[2]), 'gamma-mod_2.jar');
    expect(File(prepared[1]).existsSync(), isTrue);
    expect(File(prepared[2]).readAsStringSync(), 'duplicate-bytes');
  });

  testWidgets('筛选（无框 Tab / Copper / CuSearchField / 只看异常）与卡片/列表视图切换', (
    tester,
  ) async {
    await _pumpModsSection(tester, version: version);

    expect(find.byType(CuSearchField), findsOneWidget);
    expect(find.byType(CuViewModeSwitch), findsOneWidget);
    // 搜索框与卡片/列表视图分项统一按标准控件高（40px，与版本设置分项同高）对齐
    expect(tester.getSize(find.byType(CuSearchField)).height, 40.0);
    expect(tester.getSize(find.byType(CuViewModeSwitch)).height, 40.0);
    expect(find.text('Copper Core'), findsOneWidget);
    expect(find.text('Alpha Expansion'), findsOneWidget);
    expect(find.text('Beta Tech'), findsOneWidget);
    expect(find.text('Gamma Legacy'), findsOneWidget);

    // 切到卡片视图：展示模组描述
    await tester.tap(find.text('卡片').last);
    await tester.pumpAndSettle();
    expect(find.text('一个扩展科技树的测试模组'), findsOneWidget);

    // 切回列表视图
    await tester.tap(find.text('列表').last);
    await tester.pumpAndSettle();

    // 冲突提示条与「只看异常」
    expect(find.textContaining('存在版本不兼容或冲突'), findsOneWidget);
    await tester.tap(find.text('只看异常'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha Expansion'), findsOneWidget);
    expect(find.text('Beta Tech'), findsNothing);

    await tester.tap(find.text('只看异常'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已禁用 (1)').last);
    await tester.pumpAndSettle();
    expect(find.text('Gamma Legacy'), findsOneWidget);
    expect(find.text('Alpha Expansion'), findsNothing);

    await tester.tap(find.text('全部 (4)').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CuSearchField), 'Bob');
    await tester.pumpAndSettle();
    expect(find.text('Beta Tech'), findsOneWidget);
    expect(find.text('Alpha Expansion'), findsNothing);

    await tester.enterText(find.byType(CuSearchField), 'not-exist-xyz');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的模组'), findsOneWidget);
    await tester.tap(find.text('清空筛选'));
    await tester.pumpAndSettle();
    expect(find.text('Beta Tech'), findsOneWidget);
  });

  testWidgets('拨动 CuSwitch 启停模组并重命名文件，但不打乱当前排序；核心模组锁定', (
    tester,
  ) async {
    await _pumpModsSection(tester, version: version);

    final switches = tester.widgetList<CuSwitch>(find.byType(CuSwitch)).toList();
    expect(switches.length, 4);
    expect(switches[0].enabled, isFalse);
    expect(switches[1].enabled, isTrue);

    final alphaYBefore = tester.getTopLeft(find.text('Alpha Expansion')).dy;
    final betaYBefore = tester.getTopLeft(find.text('Beta Tech')).dy;
    expect(alphaYBefore, lessThan(betaYBefore));

    // 禁用 Alpha Expansion
    await tester.tap(find.byType(CuSwitch).at(1));
    await tester.pump();
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      if (find.text('2 / 4 已启用').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(File(p.join(modsDir, 'alpha-mod.jar')).existsSync(), isFalse);
    expect(File(p.join(modsDir, 'alpha-mod.jar.disable')).existsSync(), isTrue);
    expect(find.text('2 / 4 已启用'), findsOneWidget);

    // 禁用后仍留在 Beta Tech 上方，不跳位
    final alphaYAfter = tester.getTopLeft(find.text('Alpha Expansion')).dy;
    final betaYAfter = tester.getTopLeft(find.text('Beta Tech')).dy;
    expect(alphaYAfter, lessThan(betaYAfter));
  });

  testWidgets('单击模组条目与点击图标均进入多选并滑出复选框与底部浮岛，退出后浮岛卸载', (
    tester,
  ) async {
    await _pumpModsSection(tester, version: version);

    expect(find.text('多选'), findsOneWidget);
    expect(find.text('已选 1 项'), findsNothing);

    // 单击 Alpha Expansion 直接进入多选并选中它
    await tester.tap(find.text('Alpha Expansion'));
    await tester.pumpAndSettle();

    expect(find.text('退出多选'), findsOneWidget);
    expect(find.text('已选 1 项'), findsOneWidget);

    final checkboxes = tester
        .widgetList<CuCheckbox>(find.byType(CuCheckbox))
        .toList();
    expect(checkboxes.length, 4);
    expect(checkboxes[0].enabled, isFalse);
    expect(checkboxes[1].value, isTrue);

    // 点工具栏「退出多选」后动画退场并卸掉浮岛
    await tester.tap(find.text('退出多选'));
    await tester.pumpAndSettle();
    expect(find.text('多选'), findsOneWidget);
    expect(find.text('已选 1 项'), findsNothing);

    // 点击 40×40 图标（宽屏索引 2 = Alpha Expansion）同样进入多选
    await tester.tap(find.byIcon(CuIcons.mod).at(2));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);
  });

  testWidgets('桌面端快捷键（Ctrl+A / Esc）与 Shift+点击 连选且不抢搜索框焦点', (
    tester,
  ) async {
    await _pumpModsSection(tester, version: version);

    // 单击 Beta Tech 选中 1 项
    await tester.tap(find.text('Beta Tech'));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);

    // Shift+点击 Gamma Legacy 连选（共 2 项）
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.text('Gamma Legacy'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('已选 2 项'), findsOneWidget);

    // Esc 退出多选
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('已选 2 项'), findsNothing);
    expect(find.text('多选'), findsOneWidget);

    // 搜索框聚焦时按 Ctrl+A 不应选中模组
    await tester.tap(find.byType(CuSearchField));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CuSearchField), 'Alpha');
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.textContaining('已选'), findsNothing);

    // 搜索框聚焦时按 Esc 清空搜索，再按 Esc 失焦后 Ctrl+A 全选 3 项非核心模组
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.text('已选 3 项'), findsOneWidget);
  });

  testWidgets('360px 窄屏右键激活底部菜单组件（对齐版本选择页），列表与卡片均无溢出', (
    tester,
  ) async {
    await _pumpModsSection(
      tester,
      version: version,
      surfaceSize: const Size(360, 780),
    );

    expect(find.text('全部'), findsAtLeastNWidgets(1));
    expect(find.text('Alpha Expansion'), findsOneWidget);

    // 窄屏下右键点击模组行应弹出 CuBottomSheetMenu
    final center = tester.getCenter(find.text('Alpha Expansion'));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(CuBottomSheetMenu.sheetKey), findsOneWidget);

    // 按 Esc 关闭底部菜单
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(CuBottomSheetMenu.sheetKey), findsNothing);

    // 切到卡片视图并单击选中，确认两行浮舱与卡片均无溢出
    await tester.tap(find.text('卡片').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha Expansion'));
    await tester.pumpAndSettle();

    expect(find.text('已选 1 项'), findsOneWidget);
    final batchDock = find.ancestor(
      of: find.text('已选 1 项'),
      matching: find.byType(CuFrostedPanel),
    );
    expect(
      find.descendant(of: batchDock, matching: find.byIcon(CuIcons.check)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: batchDock, matching: find.byIcon(CuIcons.block)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: batchDock, matching: find.byIcon(CuIcons.trash)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('360/480/560/620/720/880/1280px 全宽段工具栏与批量操作浮舱 0 溢出', (
    tester,
  ) async {
    const widths = <double>[360, 480, 560, 620, 720, 880, 1280];
    for (final width in widths) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await _pumpModsSection(
        tester,
        version: version,
        surfaceSize: Size(width, 780),
      );

      // 620px 及以上（内容区 >= 560px）标准/宽布局下搜索框与视图切换应同排（不提前折行）
      if (width >= 620) {
        final searchTop = tester.getTopLeft(find.byType(CuSearchField)).dy;
        final switchTop = tester.getTopLeft(find.byType(CuViewModeSwitch)).dy;
        expect(
          (searchTop - switchTop).abs(),
          lessThan(12),
          reason: 'width=$width 工具栏搜索框与视图切换应单行对齐',
        );
      }

      // 选中一项触发批量操作浮舱，再点「全选」切到「取消全选」最宽文案
      await tester.tap(find.text('Alpha Expansion'));
      await tester.pumpAndSettle();
      expect(
        find.text('已选 1 项'),
        findsOneWidget,
        reason: 'width=$width 应显示批量浮舱',
      );

      await tester.tap(find.text('全选'));
      await tester.pumpAndSettle();
      expect(
        find.text('取消全选'),
        findsOneWidget,
        reason: 'width=$width 应支持全选切换',
      );

      expect(
        tester.takeException(),
        isNull,
        reason: 'width=$width 下工具栏或批量操作浮舱发生溢出或异常',
      );
    }
  });

  testWidgets('Windows 拖出分享文件接线：列表与卡片单条拖出、多选批量拖出与禁用态去后缀', (
    tester,
  ) async {
    if (!Platform.isWindows) return;

    final dragCalls = <List<String>>[];
    const dragChannel = MethodChannel('io.github.copper.launcher/dragout');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      dragChannel,
      (call) async {
        if (call.method == 'startDrag') {
          final args = call.arguments as Map<Object?, Object?>;
          final paths = (args['paths'] as List<Object?>).cast<String>();
          dragCalls.add(paths);
          return true;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        dragChannel,
        null,
      ),
    );

    await _pumpModsSection(tester, version: version);

    // 1. 列表视图单条拖出禁用态模组（Gamma Legacy 为 .jar.disable，应剥离后缀）
    await tester.ensureVisible(find.text('Gamma Legacy'));
    await tester.pumpAndSettle();
    final gammaStart = tester.getCenter(find.text('Gamma Legacy'));
    final listDrag = await tester.startGesture(
      gammaStart,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryButton,
    );
    await listDrag.moveBy(const Offset(24, 0));
    await tester.pump();
    for (var attempt = 0; attempt < 15 && dragCalls.isEmpty; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await listDrag.up();
    await tester.pumpAndSettle();

    expect(dragCalls.length, 1);
    expect(dragCalls.last.length, 1);
    expect(p.basename(dragCalls.last.first), 'gamma-mod.jar');

    // 2. 切到卡片视图，多选 2 个模组后从其中之一拖出，应整批一起拖出
    await tester.tap(find.text('卡片').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alpha Expansion'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gamma Legacy'));
    await tester.tap(find.text('Gamma Legacy'));
    await tester.pumpAndSettle();
    expect(find.text('已选 2 项'), findsOneWidget);

    await tester.ensureVisible(find.text('Alpha Expansion'));
    final alphaCardStart = tester.getCenter(find.text('Alpha Expansion'));
    final cardDrag = await tester.startGesture(
      alphaCardStart,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryButton,
    );
    await cardDrag.moveBy(const Offset(24, 0));
    await tester.pump();
    for (var attempt = 0; attempt < 15 && dragCalls.length < 2; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await cardDrag.up();
    await tester.pumpAndSettle();

    expect(dragCalls.length, 2);
    final batchNames = dragCalls.last.map(p.basename).toSet();
    expect(batchNames, {'alpha-mod.jar', 'gamma-mod.jar'});
  });

  testWidgets('标准横屏下切分段进出时骨架与模组列表均响应外层 StageDirection 横向位移', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        onGenerateRoute: (settings) {
          return MaterialPageRoute<void>(
            settings: RouteSettings(
              name: versionSettingPageRouteKey,
              arguments: {'version': version},
            ),
            builder: (_) => PageTopBarScope(
              controller: topBar,
              child: ShellBottomNavScope(
                controller: bottomNav,
                child: const Scaffold(body: VersionSettingPage()),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    // 1. 切到「模组」分段：在骨架期推进 160ms，验证骨架区已跟随外层横向 StageDirection 位移
    await tester.tap(find.text('模组').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));

    final collectionFinder = find.byWidgetPredicate(
      (widget) => widget is CuCollectionView,
    );
    // 若仍在骨架态（正在读取…），检查其祖先 StageTranslateTransition 存在水平位移
    if (find.text('正在读取…').evaluate().isNotEmpty) {
      final translateFinder = find.descendant(
        of: collectionFinder,
        matching: find.byType(StageTranslateTransition),
      );
      expect(translateFinder, findsAtLeastNWidgets(1));
      final translate = tester.widget<StageTranslateTransition>(
        translateFinder.first,
      );
      expect(translate.offset.value.dx, greaterThan(0));
    }

    // 等待模组扫描完成并落位
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      if (find.text('正在读取…').evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Alpha Expansion'), findsOneWidget);

    // 2. 从「模组」切回「快捷与诊断」：验证退场中的模组行响应外层 StageDirection 横向退场位移与透明度衰减
    await tester.tap(find.text('快捷与诊断').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final outgoingAlpha = find.text('Alpha Expansion');
    expect(outgoingAlpha, findsOneWidget);
    final rowTranslates = tester
        .widgetList<StageTranslateTransition>(
          find.ancestor(
            of: outgoingAlpha,
            matching: find.byType(StageTranslateTransition),
          ),
        )
        .toList();
    expect(rowTranslates, isNotEmpty);
    expect(rowTranslates.any((t) => t.offset.value.dx != 0), isTrue);

    final rowFades = tester
        .widgetList<FadeTransition>(
          find.ancestor(of: outgoingAlpha, matching: find.byType(FadeTransition)),
        )
        .toList();
    expect(rowFades.any((f) => f.opacity.value < 1.0), isTrue);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('缓存命中首帧直接渲染不闪骨架且不递增 modScanCount；外部新增模组静默增量刷新', (
    tester,
  ) async {
    await _pumpModsSection(tester, version: version);
    expect(VersionSettingPage.modScanCount, 1);
    expect(find.text('Alpha Expansion'), findsOneWidget);

    // 1. 离开模组段切到「启动设置」再切回：命中进程缓存，首帧即渲染列表且不显示骨架，modScanCount 保持 1
    await tester.tap(find.text('启动设置').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('模组').last);
    await tester.pump();
    expect(find.text('正在读取…'), findsNothing);
    expect(find.text('Alpha Expansion'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(VersionSettingPage.modScanCount, 1);

    // 2. 外部往 mods/ 新增一个模组：Directory.watch 防抖后静默刷新且不闪回骨架
    _writeRichModFile(
      p.join(modsDir, 'delta-external.jar'),
      name: 'Delta External',
      version: '1.2.0',
      author: 'Dave',
      description: '外部放入的模组',
    );
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('正在读取…'), findsNothing);
      if (find.text('Delta External').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Delta External'), findsOneWidget);
    expect(VersionSettingPage.modScanCount, 2);
  });

  testWidgets('模组段视图模式切换持久化并在重进页面后恢复', (tester) async {
    final collectionFinder = find.byWidgetPredicate(
      (widget) => widget is CuCollectionView,
    );
    await _pumpModsSection(tester, version: version);
    expect(
      tester.widget<CuCollectionView>(collectionFinder).mode,
      CuCollectionViewMode.list,
    );

    await tester.tap(find.text('卡片').last);
    await tester.pumpAndSettle();
    expect(
      PageViewModeStore.read(PageViewModeKeys.versionMods),
      CuCollectionViewMode.cards,
    );

    // 重新挂载页面并进入模组段：应自动恢复卡片视图
    await _pumpModsSection(tester, version: version);
    expect(
      tester.widget<CuCollectionView>(collectionFinder).mode,
      CuCollectionViewMode.cards,
    );
  });

  testWidgets('可更新分项筛选与计数、静默检查无“检查中”文案、批量条与单条派发 ModUpdateTask', (
    tester,
  ) async {
    final checkCompleter = Completer<ModUpdateCheck>();
    VersionSettingPage.debugModUpdateChecker = (gameVersion, installedMods) {
      return checkCompleter.future;
    };

    final submittedTasks = <ModUpdateTask>[];
    VersionSettingPage.debugOnModUpdateTaskSubmitted = submittedTasks.add;

    await _pumpModsSection(tester, version: version);

    // 1. 后台检查尚在进行中：页面绝不出现“检查中 / 正在检查”，无更新计数时页签显示「可更新」
    expect(find.textContaining('检查中'), findsNothing);
    expect(find.textContaining('正在检查'), findsNothing);
    expect(find.text('可更新').last, findsOneWidget);

    // 2. 完成后台检查：仅 alpha-expansion 有可支持新版 2.5.0
    final alphaInstalled = InstalledModFile(
      path: p.join(modsDir, 'alpha-mod.jar'),
      internalName: 'alpha-expansion',
      disabled: false,
      version: '2.1.0',
      copper: true,
    );
    checkCompleter.complete(
      ModUpdateCheck(
        checkedCount: 3,
        mods: [
          ModUpdate(
            entry: DataIndexModEntry(
              repo: 'example/alpha-expansion',
              internalName: 'alpha-expansion',
              name: 'Alpha Expansion',
              author: 'Alice',
              description: '',
              modType: 'copper',
              version: '2.5.0',
              minGameVersion: '146',
              gameVersionRanges: const [
                GameVersionRange(from: '146', to: '160'),
              ],
              iconUrl: null,
              hasIcon: false,
              iconHash: null,
              releasesPath: 'releases/example/alpha-expansion.json',
              pages: const [],
              releaseCount: 1,
              tagCount: 1,
              stars: 0,
              totalDownloads: 0,
              allAssetsDownloads: 0,
              releaseUpdatedAt: null,
              commitUpdatedAt: null,
              releaseDataUpdatedAt: null,
              score: null,
              ranks: const {},
            ),
            installed: alphaInstalled,
            targetVersion: const DataIndexModVersion(
              tag: 'v2.5.0',
              kind: 'release',
              modType: 'copper',
              modVersion: '2.5.0',
              minGameVersion: '146',
              gameVersionRanges: [GameVersionRange(from: '146', to: '160')],
              downloadUrl: 'https://example.invalid/alpha-2.5.0.jar',
              sizeBytes: 2048,
              downloadCount: 0,
              prerelease: false,
              removed: false,
              removedAt: null,
              releasedAt: null,
              committedAt: null,
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('可更新 (1)').last, findsOneWidget);
    expect(find.text('可更新 2.5.0'), findsOneWidget);
    expect(find.textContaining('检查中'), findsNothing);

    // 3. 切到「可更新 (1)」仅展示存在可支持新版的模组，且可直接点单条更新
    await tester.tap(find.text('可更新 (1)').last);
    await tester.pumpAndSettle();
    expect(find.text('Alpha Expansion'), findsOneWidget);
    expect(find.text('Beta Tech'), findsNothing);
    expect(find.text('Gamma Legacy'), findsNothing);
    expect(find.text('Copper Core'), findsNothing);

    await tester.tap(find.widgetWithIcon(CuIconButton, CuIcons.arrowUp));
    await tester.pumpAndSettle();
    expect(submittedTasks.length, 1);
    expect(
      submittedTasks.single.targets.map((e) => e.internalName).toList(),
      ['alpha-expansion'],
    );

    // 4. 切回「全部」，全选所有非核心模组（含先前未判定可更新的 Beta / Gamma），点批量条「更新」
    await tester.tap(find.text('全部 (4)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha Expansion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全选'));
    await tester.pumpAndSettle();
    expect(find.text('已选 3 项'), findsOneWidget);

    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(submittedTasks.length, 2);
    expect(
      submittedTasks.last.targets.map((e) => e.internalName).toSet(),
      {'alpha-expansion', 'beta-tech', 'gamma-legacy'},
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('模组页工具栏使用 CuButton、操作描述右对齐并支持 DropTarget 拖入', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_mods_ui_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    final version = fixtureVersion(tempDir, tag: 'v146-ui');
    Directory(version.modsPath).createSync(recursive: true);
    _writeRichModFile(
      p.join(version.modsPath, 'alpha.jar'),
      name: 'Alpha UI Mod',
      version: '1.0.0',
    );

    await _pumpModsSection(
      tester,
      version: version,
      surfaceSize: const Size(1024, 760),
    );

    // 1. 「多选」与「导入模组」均使用标准 CuButton
    expect(find.widgetWithText(CuButton, '多选'), findsOneWidget);
    expect(find.widgetWithText(CuButton, '导入模组'), findsOneWidget);

    // 2. 操作描述右对齐
    final hintFinder = find.textContaining('单击多选');
    expect(hintFinder, findsOneWidget);
    final hintText = tester.widget<Text>(hintFinder);
    expect(hintText.textAlign, TextAlign.right);

    // 3. 模组页包裹 DropTarget 承接文件拖入
    expect(find.byType(DropTarget), findsOneWidget);

    // 4. 点击「多选」切换为 CuButton('退出多选')
    await tester.tap(find.widgetWithText(CuButton, '多选'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CuButton, '退出多选'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('模组页 360px 窄屏下可更新页签与徽标使用紧凑短文案且零溢出', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_mods_narrow_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    final version = fixtureVersion(tempDir, tag: 'v146-narrow');
    Directory(version.modsPath).createSync(recursive: true);
    final modPath = p.join(version.modsPath, 'alpha-mod.jar');
    _writeRichModFile(
      modPath,
      name: 'Alpha Expansion',
      version: '2.1.0',
      copper: true,
    );

    VersionSettingPage.debugModUpdateChecker = (_, _) async => ModUpdateCheck(
      checkedCount: 1,
      mods: [
        ModUpdate(
          entry: DataIndexModEntry(
            repo: 'example/alpha-expansion',
            internalName: 'alpha-expansion',
            name: 'Alpha Expansion',
            author: 'Tester',
            description: '',
            modType: 'copper',
            version: '2.5.0-long-beta',
            minGameVersion: '146',
            gameVersionRanges: const [
              GameVersionRange(from: '146', to: '160'),
            ],
            iconUrl: null,
            hasIcon: false,
            iconHash: null,
            releasesPath: 'releases/example/alpha-expansion.json',
            pages: const [],
            releaseCount: 1,
            tagCount: 1,
            stars: 0,
            totalDownloads: 0,
            allAssetsDownloads: 0,
            releaseUpdatedAt: null,
            commitUpdatedAt: null,
            releaseDataUpdatedAt: null,
            score: null,
            ranks: const {},
          ),
          installed: InstalledModFile(
            path: modPath,
            internalName: 'alpha-expansion',
            disabled: false,
            version: '2.1.0',
            copper: true,
          ),
          targetVersion: const DataIndexModVersion(
            tag: 'v2.5.0',
            kind: 'release',
            modType: 'copper',
            modVersion: '2.5.0-long-beta',
            minGameVersion: '146',
            gameVersionRanges: [GameVersionRange(from: '146', to: '160')],
            downloadUrl: 'https://example.invalid/alpha-2.5.0.jar',
            sizeBytes: 2048,
            downloadCount: 0,
            prerelease: false,
            removed: false,
            removedAt: null,
            releasedAt: null,
            committedAt: null,
          ),
        ),
      ],
    );

    await _pumpModsSection(
      tester,
      version: version,
      surfaceSize: const Size(360, 760),
    );

    expect(find.text('更新(1)').last, findsOneWidget);
    expect(find.text('可更新'), findsOneWidget);
    expect(find.text('可更新 2.5.0-long-beta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('模组页联动原版模式：展示提示条与跳过徽标（忽略隐藏插件与原版模组），可一键关闭且 360px 零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_mods_vanilla_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    final version = Mindustry(
      id: 'v150-copper-vanilla',
      tag: 'v150 Copper',
      release: 'v150',
      path: tempDir.path,
      jarPath: p.join(tempDir.path, 'mindustry-v150.jar'),
      launcher: LauncherType.copper,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 12, 1),
      versionNumber: 8,
      loaderVanillaMode: true,
      loaderArgs: '--verbose --vanilla',
    );
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
    config.versionOptions.selectedVersion = version;

    final copperModsDir = Directory(version.modsPathFor(copper: true))
      ..createSync(recursive: true);
    final vanillaModsDir = Directory(version.modsPath)
      ..createSync(recursive: true);

    _writeRichModFile(
      p.join(copperModsDir.path, 'copper-content.jar'),
      name: 'Copper Content',
      version: '1.0.0',
      copper: true,
    );
    _writeRichModFile(
      p.join(copperModsDir.path, 'copper-hidden.jar'),
      name: 'Copper Hidden Helper',
      version: '1.0.0',
      copper: true,
      hidden: true,
    );
    _writeRichModFile(
      p.join(vanillaModsDir.path, 'vanilla-mod.zip'),
      name: 'Vanilla Mod',
      version: '1.0.0',
      copper: false,
    );

    // 360px 窄屏与 1280px 宽屏均零溢出且准确展示提示条与 1 个「原版模式跳过」徽标
    for (final size in [const Size(360, 820), const Size(1280, 820)]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await _pumpModsSection(tester, version: version, surfaceSize: size);

      expect(
        find.byKey(const ValueKey('vs_mods_vanilla_mode_banner')),
        findsOneWidget,
      );
      expect(
        find.text('当前处于原版模式（--vanilla），有 1 个已启用的非隐藏 Copper 内容模组将在启动时被跳过（原版模组与隐藏插件仍生效）'),
        findsOneWidget,
      );
      expect(find.text('原版模式跳过'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    // 一键关闭原版模式：同步写回 loaderVanillaMode = false 并清理 loaderArgs 中的 --vanilla
    await tester.tap(find.byKey(const ValueKey('vs_mods_disable_vanilla_btn')));
    await tester.pumpAndSettle();

    expect(version.loaderVanillaMode, isFalse);
    expect(version.loaderArgs, '--verbose');
    expect(
      find.byKey(const ValueKey('vs_mods_vanilla_mode_banner')),
      findsNothing,
    );
    expect(find.text('原版模式跳过'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
