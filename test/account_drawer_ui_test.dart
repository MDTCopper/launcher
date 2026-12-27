import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_notification_service.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/pages/account/friends_page.dart';
import 'package:copper_launcher/ui/pages/account/notifications_page.dart';
import 'package:copper_launcher/ui/shell/app_shell.dart';
import 'package:copper_launcher/ui/shell/navigation_rail.dart' as cu_rail;
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  final recordedErrors = <FlutterErrorDetails>[];
  FlutterExceptionHandler? previousOnError;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('account_drawer_ui_test_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
    recordedErrors.clear();
    previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      recordedErrors.add(details);
    };
  });

  tearDown(() {
    FlutterError.onError = previousOnError;
    AccountManager.instance.snapshot.value = const AccountSnapshot(
      loggedIn: false,
    );
    MdtbbsNotificationService.instance.items.value = const [];
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      try {
        tempRoot.deleteSync(recursive: true);
      } on FileSystemException {
        // 忽略 Windows 临时目录句柄释放延迟
      }
    }
  });

  Future<void> pumpShell(WidgetTester tester, Size logicalSize) async {
    tester.view.physicalSize = logicalSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: const AppShell(windowActions: ShellWindowActions()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  void expectNoLayoutOverflow() {
    final overflowErrors = recordedErrors.where((details) {
      final text = details.exceptionAsString();
      return text.contains('RenderFlex overflowed') ||
          text.contains('A RenderFlex overflowed');
    }).toList();
    expect(overflowErrors, isEmpty, reason: '不应出现任何布局溢出');
  }

  Future<void> tapNavTab(WidgetTester tester, String label) async {
    final target = find
        .descendant(
          of: find.byKey(const ValueKey('account-drawer-nav')),
          matching: find.text(label),
        )
        .last;
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets('360x450 窄屏桌面尺寸打开左抽屉后，点返回按钮与按 Esc 均可退出', (
    tester,
  ) async {
    await pumpShell(tester, const Size(360, 450));

    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    expect(scaffoldState.isDrawerOpen, isFalse);

    // 打开左抽屉
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isTrue);

    // 窄屏下抽屉铺满 360px 宽，必须能通过顶部返回按钮关闭，且提示走 HintLayer
    final closeBtn = find.byKey(const ValueKey('account-drawer-close'));
    expect(closeBtn, findsOneWidget);
    expect(
      find.descendant(of: closeBtn, matching: find.byType(HintLayer)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: closeBtn, matching: find.byType(Tooltip)),
      findsNothing,
    );
    await tester.tap(closeBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isFalse);

    // 再次打开并用 Esc 退出
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isFalse);

    expectNoLayoutOverflow();
  });

  testWidgets('1280x720 宽屏下左右抽屉宽度一致，左抽屉顶栏固定在 Divider 上方且内容带舞台错峰', (
    tester,
  ) async {
    await pumpShell(tester, const Size(1280, 720));

    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isTrue);
    final leftWidth = tester.getRect(find.byType(Drawer)).width;

    expect(find.byKey(const ValueKey('account-drawer-close')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Divider),
      ),
      findsOneWidget,
    );
    // 顶栏分页栏固定在滚动区之外，与右抽屉对齐
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('account-drawer-nav')),
        matching: find.byType(CuSingleChildScrollView),
      ),
      findsNothing,
    );
    // 账户页三张卡片各自拥有独立舞台槽位（0 / 1 / 2）
    final accountStageItems = tester
        .widgetList<StageItem>(
          find.descendant(
            of: find.byType(AccountPage),
            matching: find.byType(StageItem),
          ),
        )
        .map((item) => item.slot)
        .toList();
    expect(accountStageItems, containsAll([0, 1, 2]));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isFalse);

    // 打开右抽屉校验宽度与左抽屉完全一致
    scaffoldState.openEndDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isEndDrawerOpen, isTrue);
    final rightWidth = tester.getRect(find.byType(Drawer)).width;
    expect(rightWidth, closeTo(leftWidth, 0.5));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expectNoLayoutOverflow();
  });

  testWidgets('未覆盖游戏内名称时默认回填 BBS 用户名，已有自定义名称不受影响', (tester) async {
    AccountManager.instance.snapshot.value = const AccountSnapshot(
      loggedIn: true,
      username: 'BbsUser01',
    );

    await pumpShell(tester, const Size(480, 720));
    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final fieldFinder = find.descendant(
      of: find.byKey(const ValueKey('account-game-identity')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(fieldFinder).controller.text, 'BbsUser01');
    expect(find.textContaining('默认使用 BBS 用户名'), findsWidgets);

    // 清空后直接保存仍默认使用 BBS 用户名
    await tester.enterText(fieldFinder, '');
    await tester.tap(find.byKey(const ValueKey('account-identity-save')));
    await tester.pump();
    expect(config.setting.currentGameUser?.name, 'BbsUser01');

    // 手动覆盖为自定义名称后不再回退
    await tester.enterText(fieldFinder, 'CustomHero');
    await tester.tap(find.byKey(const ValueKey('account-identity-save')));
    await tester.pump();
    expect(config.setting.currentGameUser?.name, 'CustomHero');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('4 个页签在 360px / 420px / 620px 抽屉宽度下切换正常且 0 溢出', (
    tester,
  ) async {
    // 360px 窗口 -> 360px 抽屉；1167px -> 420px 抽屉；1800px -> 620px 抽屉
    for (final windowSize in const [
      Size(360, 450),
      Size(1167, 720),
      Size(1800, 900),
    ]) {
      await pumpShell(tester, windowSize);
      final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AccountPage), findsOneWidget);

      await tapNavTab(tester, '好友');
      expect(find.byType(FriendsPage), findsOneWidget);

      await tapNavTab(tester, '云存档');

      await tapNavTab(tester, '通知');
      expect(find.byType(NotificationsPage), findsOneWidget);

      await tapNavTab(tester, '账户');
      expect(find.byType(AccountPage), findsOneWidget);

      expectNoLayoutOverflow();
    }
  });

  testWidgets('账户页 / 好友页 / 通知页核心操作入口完整', (tester) async {
    MdtbbsNotificationService.instance.items.value = [
      MdtbbsNoticeItem(
        id: 'friend:req1',
        kind: MdtbbsNoticeKind.friendRequest,
        title: '测试玩家想加你为好友',
        body: '点击下方按钮处理请求',
        time: DateTime(2026, 12, 3, 12, 0),
        read: false,
      ),
    ];

    await pumpShell(tester, const Size(480, 720));
    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 账户页三块核心卡片与操作入口
    expect(find.byKey(const ValueKey('account-identity-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-game-identity')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('account-community-card')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('account-identity-save')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-pick-color')), findsOneWidget);

    // 切到好友页：搜索框、添加按钮、去登录入口均在；点去登录切回账户页
    await tapNavTab(tester, '好友');
    expect(find.byKey(const ValueKey('friends-search-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('friends-add-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('friends-go-login')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('friends-go-login')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(AccountPage), findsOneWidget);

    // 切到通知页：未读角标、全部已读、同意/拒绝入口都在
    await tapNavTab(tester, '通知');
    expect(
      find.byKey(const ValueKey('notifications-mark-all-read')),
      findsOneWidget,
    );
    expect(find.text('接受'), findsOneWidget);
    expect(find.text('拒绝'), findsOneWidget);

    expectNoLayoutOverflow();
  });

  testWidgets('抽屉打开时屏蔽主侧边栏拖拽调宽热区，且左抽屉页签带方向切换与 16px 上边距', (tester) async {
    await pumpShell(tester, const Size(1280, 720));

    final railFinder = find.byType(cu_rail.NavigationRail);
    expect(railFinder, findsOneWidget);
    final initialRailRect = tester.getRect(railFinder);

    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaffoldState.isDrawerOpen, isTrue);

    // 主侧边栏外层 IgnorePointer 已激活
    final railIgnore = tester.widget<IgnorePointer>(
      find.ancestor(of: railFinder, matching: find.byType(IgnorePointer)).first,
    );
    expect(railIgnore.ignoring, isTrue);

    // 在抽屉内部（恰好位于主侧栏右边界 x = initialRailRect.right）长按并向左拖，侧栏宽度绝不变
    final dragPoint = Offset(initialRailRect.right, 300);
    final gesture = await tester.startGesture(dragPoint);
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(railFinder).width, initialRailRect.width);

    // 4 页签 CuSegment 固定在顶栏内，下方经 Divider 与内容区留出呼吸间距
    final navRect = tester.getRect(
      find.byKey(const ValueKey('account-drawer-nav')),
    );
    final cardRect = tester.getRect(
      find.byKey(const ValueKey('account-identity-card')),
    );
    expect(cardRect.top - navRect.bottom, greaterThanOrEqualTo(AppSpacing.group));

    // 左抽屉页签使用 SectionStage.section，向后/向前切换方向正确
    final stageFinder = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(SectionStage),
    );
    expect(stageFinder, findsOneWidget);
    await tapNavTab(tester, '云存档');
    final stageForward = tester.widget<SectionStage>(stageFinder.first);
    expect(stageForward.stageId, 2);
    expect(stageForward.direction.enter.dx, greaterThan(0));

    await tapNavTab(tester, '账户');
    final stageBackward = tester.widget<SectionStage>(stageFinder.first);
    expect(stageBackward.stageId, 0);
    expect(stageBackward.direction.enter.dx, lessThan(0));

    expectNoLayoutOverflow();
  });

  testWidgets('SectionStage 开启 animateHeight 且 clipContent=false 时不硬裁剪', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: SectionStage.section(
            stageId: 0,
            animateHeight: true,
            clipContent: false,
            child: SizedBox(width: 200, height: 100),
          ),
        ),
      ),
    );
    await tester.pump();

    final animatedSize = tester.widget<AnimatedSize>(find.byType(AnimatedSize));
    expect(animatedSize.clipBehavior, Clip.none);
  });
}
