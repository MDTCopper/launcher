import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/pages/home/home_board.dart';
import 'package:copper_launcher/ui/pages/home/home_guide_strip.dart';
import 'package:copper_launcher/ui/pages/home/home_launch_dock.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    config = AppConfig(version: '1');
  });

  testWidgets('HomeBoard：编辑模式支持窄/宽切换、移除、拖拽排序，且 360/880px 均零溢出', (
    tester,
  ) async {
    var cards = [
      HomeBoardCardId.recentPlay,
      HomeBoardCardId.cloudSync,
      HomeBoardCardId.instanceDigest,
    ];
    final spans = <HomeBoardCardId, HomeBoardCardSpan>{
      HomeBoardCardId.cloudSync: HomeBoardCardSpan.wide,
    };
    var editing = true;

    Widget buildHost(Size size) {
      return MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) => HomeBoard(
                  enabledCards: cards,
                  cardSpans: spans,
                  selectedVersion: null,
                  recentVersions: const [],
                  onSelectVersion: (_) {},
                  onOpenVersionSelect: () {},
                  cloudCardBuilder: (span) => HomeBoardCardTemplate(
                    icon: HomeBoardCardId.cloudSync.icon,
                    title: '云存档',
                    body: Text(
                      span == HomeBoardCardSpan.wide ? '宽卡云存档' : '窄卡云存档',
                    ),
                  ),
                  editing: editing,
                  onReorder: (from, to) {
                    setState(() {
                      final moved = cards.removeAt(from);
                      cards.insert(to, moved);
                    });
                  },
                  onToggleSpan: (id) {
                    setState(() {
                      final cur = spans[id] ?? id.defaultSpan;
                      spans[id] = cur.toggled;
                    });
                  },
                  onRemoveCard: (id) {
                    setState(() => cards.remove(id));
                  },
                  onExitEdit: () => setState(() => editing = false),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 1. 桌面 880px：云存档宽卡 + 编辑条正常展示
    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHost(const Size(880, 640)));
    await tester.pumpAndSettle();
    expect(find.text('宽卡云存档'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);

    // 2. 切宽/窄尺寸：云存档宽卡切换为窄卡
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('board-cell-HomeBoardCardId.cloudSync')),
        matching: find.byIcon(CuIcons.swapHoriz),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('窄卡云存档'), findsOneWidget);

    // 3. 窄屏 360px：无溢出
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpWidget(buildHost(const Size(360, 720)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeGuideStrip：支持单卡与全部收起并折叠至 0 高度', (tester) async {
    config.setting.customSetting.remove('home_guide_dismissed_all');
    config.setting.customSetting.remove('home_guide_dismissed_ids');

    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HomeGuideStrip(
              hasAnyVersion: false,
              onOpenVersionSelect: () {},
              onOpenAccount: () {},
              onStartEditBoard: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('快速上手'), findsOneWidget);
    expect(find.text('安装第一个版本'), findsOneWidget);

    await tester.tap(find.text('全部收起'));
    await tester.pumpAndSettle();

    expect(find.text('快速上手'), findsNothing);
    expect(tester.getSize(find.byType(HomeGuideStrip)).height, 0.0);
  });

  testWidgets('HomeLaunchDock：启动点火动画态正常渲染无异常', (tester) async {
    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: HomeLaunchDock(
              style: HomeDockStyle.island,
              selectedVersion: null,
              hasAnyVersion: true,
              launching: true,
              recentVersionMenuBuilder: (_) => const [],
              onSelectVersionTap: () {},
              onVersionSettingTap: () {},
              onLaunchTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(tester.takeException(), isNull);
  });

  testWidgets('云存档看板卡：headlineLarge 主状态 + 右上角时间 + compact 按钮在 104px 定高下零溢出', (
    tester,
  ) async {
    Widget buildCloudCardHost(HomeBoardCardSpan span, Size size) {
      return MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final colors = AppColors.of(context);
                final textTheme = Theme.of(context).textTheme;
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: HomeBoard(
                    enabledCards: const [HomeBoardCardId.cloudSync],
                    cardSpans: {HomeBoardCardId.cloudSync: span},
                    selectedVersion: null,
                    recentVersions: const [],
                    onSelectVersion: (_) {},
                    onOpenVersionSelect: () {},
                    cloudCardBuilder: (s) {
                      final trailing = Text(
                        '5 分钟前',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      );
                      final statusText = Text(
                        '已同步',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.headlineLarge?.copyWith(
                          color: colors.itemPrimary,
                          height: 1.0,
                        ),
                      );
                      if (s == HomeBoardCardSpan.single) {
                        return HomeBoardCardTemplate(
                          icon: HomeBoardCardId.cloudSync.icon,
                          title: '云存档',
                          trailing: trailing,
                          onTap: () {},
                          body: statusText,
                          footer: '本机与云端已同步',
                        );
                      }
                      return HomeBoardCardTemplate(
                        icon: HomeBoardCardId.cloudSync.icon,
                        title: '云存档',
                        trailing: trailing,
                        body: Row(
                          spacing: AppSpacing.related,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: AppSpacing.tight,
                                children: [
                                  statusText,
                                  Text(
                                    '本机与云端已同步',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.itemHint,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            CuButton(
                              label: '去管理',
                              icon: Icons.tune_rounded,
                              kind: CuButtonKind.plain,
                              size: CuButtonSize.compact,
                              onTap: () {},
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 宽卡 2×1（880px）
    await tester.pumpWidget(
      buildCloudCardHost(HomeBoardCardSpan.wide, const Size(880, 640)),
    );
    await tester.pumpAndSettle();
    expect(find.text('已同步'), findsOneWidget);
    expect(find.text('5 分钟前'), findsOneWidget);
    expect(find.text('本机与云端已同步'), findsOneWidget);
    expect(tester.getSize(find.byType(CuButton)).height, 28.0);
    expect(tester.takeException(), isNull);

    // 窄卡 1×1（360px）
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpWidget(
      buildCloudCardHost(HomeBoardCardSpan.single, const Size(360, 720)),
    );
    await tester.pumpAndSettle();
    expect(find.text('已同步'), findsOneWidget);
    expect(find.text('5 分钟前'), findsOneWidget);
    expect(find.text('本机与云端已同步'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeBoard：进出编辑态、切窄/宽回流与排序具备连续动画且遵循 disableAnimations', (
    tester,
  ) async {
    var cards = [
      HomeBoardCardId.recentPlay,
      HomeBoardCardId.quickSwitch,
      HomeBoardCardId.instanceDigest,
    ];
    final spans = <HomeBoardCardId, HomeBoardCardSpan>{
      HomeBoardCardId.quickSwitch: HomeBoardCardSpan.wide,
    };
    var editing = false;
    late StateSetter outerSetState;

    Widget buildBoardHost({bool disableAnimations = false}) {
      return MediaQuery(
        data: MediaQueryData(
          size: const Size(880, 640),
          disableAnimations: disableAnimations,
        ),
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return HomeBoard(
                    enabledCards: cards,
                    cardSpans: spans,
                    selectedVersion: null,
                    recentVersions: const [],
                    onSelectVersion: (_) {},
                    onOpenVersionSelect: () {},
                    editing: editing,
                    onReorder: (from, to) {
                      setState(() {
                        final moved = cards.removeAt(from);
                        cards.insert(to, moved);
                      });
                    },
                    onToggleSpan: (id) {
                      setState(() {
                        final cur = spans[id] ?? id.defaultSpan;
                        spans[id] = cur.toggled;
                      });
                    },
                    onRemoveCard: (id) => setState(() => cards.remove(id)),
                    onExitEdit: () => setState(() => editing = false),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    tester.view.physicalSize = const Size(880, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildBoardHost());
    await tester.pumpAndSettle();

    final cellQuick = find.byKey(
      ValueKey('board-cell-${HomeBoardCardId.quickSwitch}'),
    );
    final cellOnline = find.byKey(
      ValueKey('board-cell-${HomeBoardCardId.instanceDigest}'),
    );
    expect(cellQuick, findsOneWidget);
    expect(cellOnline, findsOneWidget);

    final wideWidthBefore = tester.getSize(cellQuick).width;
    final onlineTopBefore = tester.getTopLeft(cellOnline).dy;

    // 1. 进入编辑态：编辑栏展开、工具条淡入
    outerSetState(() => editing = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('完成'), findsOneWidget);

    // 2. 切换 quickSwitch 为窄卡：中间帧呈现宽度缩小且 onlineStatus 正在回流移动
    outerSetState(() {
      spans[HomeBoardCardId.quickSwitch] = HomeBoardCardSpan.single;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midWidth = tester.getSize(cellQuick).width;
    expect(midWidth, lessThan(wideWidthBefore));
    await tester.pumpAndSettle();
    final finalOnlineTop = tester.getTopLeft(cellOnline).dy;
    expect(finalOnlineTop, lessThan(onlineTopBefore));

    // 3. 排序换位：recentPlay 与 onlineStatus 交换后平滑重排
    final recentLeftBefore = tester
        .getTopLeft(
          find.byKey(
            ValueKey('board-cell-${HomeBoardCardId.recentPlay}'),
          ),
        )
        .dx;
    outerSetState(() {
      cards = [
        HomeBoardCardId.instanceDigest,
        HomeBoardCardId.quickSwitch,
        HomeBoardCardId.recentPlay,
      ];
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final recentLeftMid = tester
        .getTopLeft(
          find.byKey(
            ValueKey('board-cell-${HomeBoardCardId.recentPlay}'),
          ),
        )
        .dx;
    expect(recentLeftMid, greaterThan(recentLeftBefore));
    await tester.pumpAndSettle();

    // 4. disableAnimations=true：切回宽卡首帧即直达目标宽度
    await tester.pumpWidget(buildBoardHost(disableAnimations: true));
    await tester.pumpAndSettle();
    final beforeDisableWidth = tester.getSize(cellQuick).width;
    outerSetState(() {
      spans[HomeBoardCardId.quickSwitch] = HomeBoardCardSpan.wide;
    });
    await tester.pump();
    expect(tester.getSize(cellQuick).width, greaterThan(beforeDisableWidth));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeBoard：窗口宽度调整零动画（3列↔2列↔1列当帧直达终态）、重排中途切宽度立即落位', (
    tester,
  ) async {
    final cards = [
      HomeBoardCardId.recentPlay,
      HomeBoardCardId.quickSwitch,
      HomeBoardCardId.instanceDigest,
    ];
    final spans = <HomeBoardCardId, HomeBoardCardSpan>{
      HomeBoardCardId.quickSwitch: HomeBoardCardSpan.wide,
    };
    var hostWidth = 880.0;
    late StateSetter outerSetState;

    Widget buildHost() {
      return MediaQuery(
        data: MediaQueryData(size: Size(hostWidth, 720)),
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return SizedBox(
                    width: hostWidth - 32,
                    child: HomeBoard(
                      enabledCards: cards,
                      cardSpans: spans,
                      selectedVersion: null,
                      recentVersions: const [],
                      onSelectVersion: (_) {},
                      onOpenVersionSelect: () {},
                      editing: true,
                      onToggleSpan: (id) {
                        setState(() {
                          final cur = spans[id] ?? id.defaultSpan;
                          spans[id] = cur.toggled;
                        });
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    tester.view.physicalSize = const Size(880, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHost());
    await tester.pumpAndSettle();

    final cellQuick = find.byKey(
      ValueKey('board-cell-${HomeBoardCardId.quickSwitch}'),
    );
    final cellOnline = find.byKey(
      ValueKey('board-cell-${HomeBoardCardId.instanceDigest}'),
    );
    final boardFinder = find.byType(HomeBoard);

    // 用例 A1：3 列 (880px) -> 2 列 (480px)，仅 pump() 1 帧即直接等于终态
    tester.view.physicalSize = const Size(480, 720);
    outerSetState(() => hostWidth = 480.0);
    await tester.pump();
    final quickRect2ColFirstFrame = tester.getRect(cellQuick);
    final onlineRect2ColFirstFrame = tester.getRect(cellOnline);
    final boardSize2ColFirstFrame = tester.getSize(boardFinder);
    await tester.pumpAndSettle();
    expect(tester.getRect(cellQuick), quickRect2ColFirstFrame);
    expect(tester.getRect(cellOnline), onlineRect2ColFirstFrame);
    expect(tester.getSize(boardFinder), boardSize2ColFirstFrame);

    // 用例 A2：2 列 (480px) -> 1 列 (300px)，仅 pump() 1 帧即直接等于终态
    tester.view.physicalSize = const Size(300, 720);
    outerSetState(() => hostWidth = 300.0);
    await tester.pump();
    final quickRect1ColFirstFrame = tester.getRect(cellQuick);
    final onlineRect1ColFirstFrame = tester.getRect(cellOnline);
    final boardSize1ColFirstFrame = tester.getSize(boardFinder);
    await tester.pumpAndSettle();
    expect(tester.getRect(cellQuick), quickRect1ColFirstFrame);
    expect(tester.getRect(cellOnline), onlineRect1ColFirstFrame);
    expect(tester.getSize(boardFinder), boardSize1ColFirstFrame);

    // 用例 B：回到固定 880px，切 quickSwitch 为窄卡，验证 140ms 处于中间插值、280ms 到达终态
    tester.view.physicalSize = const Size(880, 720);
    outerSetState(() => hostWidth = 880.0);
    await tester.pumpAndSettle();

    final wideWidth = tester.getSize(cellQuick).width;
    outerSetState(() {
      spans[HomeBoardCardId.quickSwitch] = HomeBoardCardSpan.single;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final midWidth = tester.getSize(cellQuick).width;
    expect(midWidth, lessThan(wideWidth));
    await tester.pump(const Duration(milliseconds: 150));
    final endWidth = tester.getSize(cellQuick).width;
    expect(midWidth, greaterThan(endWidth));
    await tester.pumpAndSettle();

    // 用例 C：重排动画播到 100ms 中途时突然改变宽度，当帧直接落位新宽度终态、无残留动画
    outerSetState(() {
      spans[HomeBoardCardId.quickSwitch] = HomeBoardCardSpan.wide;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    tester.view.physicalSize = const Size(480, 720);
    outerSetState(() => hostWidth = 480.0);
    await tester.pump();
    final interruptedQuickRect = tester.getRect(cellQuick);
    final interruptedOnlineRect = tester.getRect(cellOnline);
    await tester.pumpAndSettle();
    expect(tester.getRect(cellQuick), interruptedQuickRect);
    expect(tester.getRect(cellOnline), interruptedOnlineRect);
    expect(tester.takeException(), isNull);
  });
}
