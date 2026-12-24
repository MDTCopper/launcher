import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/shell/parts/dynamic_background.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const duration = Duration(seconds: 14);

  group('repaintIntervalFor', () {
    test('窗口越大间隔越长', () {
      expect(
        repaintIntervalFor(const Size(800, 600), duration).inMilliseconds,
        33,
      );
      expect(
        repaintIntervalFor(const Size(1280, 800), duration).inMilliseconds,
        50,
      );
      expect(
        repaintIntervalFor(const Size(1920, 1080), duration).inMilliseconds,
        83,
      );
      expect(
        repaintIntervalFor(const Size(2560, 1440), duration).inMilliseconds,
        125,
      );
    });

    test('周期比间隔还短时，一个周期只出一帧', () {
      expect(
        repaintIntervalFor(
          const Size(800, 600),
          const Duration(milliseconds: 10),
        ).inMilliseconds,
        10,
      );
    });

    test('周期为 0 也不炸（至少 1ms）', () {
      expect(
        repaintIntervalFor(const Size(800, 600), Duration.zero).inMilliseconds,
        1,
      );
    });
  });

  group('route boost duration sync', () {
    test('默认切页脉冲时长与页面舞台和 CuPageRoute 保持一致（610ms）', () {
      final route = CuPageRoute(
        settings: const RouteSettings(name: '/test'),
        trailController: PageTopBarController(),
        pageBuilder: (_, _, _) => const SizedBox.shrink(),
        transitionsBuilder: (_, _, _, child) => child,
      );
      expect(StageTimeline.routeDuration, const Duration(milliseconds: 610));
      expect(route.transitionDuration, StageTimeline.routeDuration);
      expect(route.reverseTransitionDuration, StageTimeline.routeDuration);
      expect(
        resolveDynamicBackgroundBoostDuration(null),
        StageTimeline.routeDuration,
      );
      expect(
        resolveDynamicBackgroundBoostDuration(Duration.zero),
        StageTimeline.routeDuration,
      );
      expect(
        resolveDynamicBackgroundBoostDuration(const Duration(milliseconds: 800)),
        const Duration(milliseconds: 800),
      );
    });
  });

  group('PersonalizationOptions dynamic background serialization', () {
    test('支持多样式与动效模式序列化及未知值安全回退', () {
      final options = PersonalizationOptions(
        themeMode: ThemeMode.dark,
        themeColor: ThemeColor.copper,
        navigationCollapse: false,
        launcherPostLaunchBehavior: LauncherPostLaunchBehavior.none,
        restoreWindowOnGameExit: true,
        dynamicBackgroundStyle: DynamicBackgroundStyle.hexLattice,
        dynamicBackgroundMotion: DynamicBackgroundMotion.transitionOnly,
      );
      final encoded = options.toJson();
      expect(encoded['dynamicBackgroundStyle'], 'hexLattice');
      expect(encoded['dynamicBackgroundMotion'], 'transitionOnly');
      expect(encoded.containsKey('colorfulBackground'), isFalse);

      final decoded = PersonalizationOptions.fromJson(encoded);
      expect(decoded.dynamicBackgroundStyle, DynamicBackgroundStyle.hexLattice);
      expect(
        decoded.dynamicBackgroundMotion,
        DynamicBackgroundMotion.transitionOnly,
      );

      final fallback = PersonalizationOptions.fromJson({
        'dynamicBackgroundStyle': 'future_unknown_style',
        'dynamicBackgroundMotion': 'future_unknown_motion',
      });
      expect(
        fallback.dynamicBackgroundStyle,
        DynamicBackgroundStyle.driftingGrid,
      );
      expect(
        fallback.dynamicBackgroundMotion,
        DynamicBackgroundMotion.continuous,
      );
    });

    test('老配置 homeDriftingGrid=false 自动迁移为关闭动态背景', () {
      final migrated = PersonalizationOptions.fromJson({
        'homeDriftingGrid': false,
      });
      expect(migrated.dynamicBackgroundStyle, DynamicBackgroundStyle.none);
    });
  });

  group('DynamicBackground widget behavior', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: [AppColors.dark]),
        home: Scaffold(body: child),
      );
    }

    testWidgets('所有 5 种背景样式均可正常渲染，关闭样式不挂载 CustomPaint', (
      tester,
    ) async {
      for (final style in DynamicBackgroundStyle.values) {
        await tester.pumpWidget(
          wrap(
            DynamicBackground(
              style: style,
              motion: DynamicBackgroundMotion.still,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump();
        final paintFinder = find.descendant(
          of: find.byType(DynamicBackground),
          matching: find.byType(CustomPaint),
        );
        if (style == DynamicBackgroundStyle.none) {
          expect(paintFinder, findsNothing);
        } else {
          expect(paintFinder, findsOneWidget);
        }
      }
    });

    testWidgets('仅切页动模式平时不启表，触发切页脉冲后按舞台时长启动', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.contourField,
            motion: DynamicBackgroundMotion.transitionOnly,
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();

      final dynamic state = tester.state(find.byType(DynamicBackground));
      expect(state.debugIsTicking, isFalse);

      DynamicBackground.triggerRouteBoost();
      await tester.pump();
      expect(state.debugIsTicking, isTrue);
      expect(
        state.debugActiveBoostDurationMs,
        StageTimeline.routeDuration.inMilliseconds,
      );
    });

    testWidgets('静止模式忽略切页脉冲，始终不启表', (tester) async {
      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.starfieldDrift,
            motion: DynamicBackgroundMotion.still,
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();

      final dynamic state = tester.state(find.byType(DynamicBackground));
      expect(state.debugIsTicking, isFalse);

      DynamicBackground.triggerRouteBoost(
        duration: const Duration(milliseconds: 610),
      );
      await tester.pump();
      expect(state.debugIsTicking, isFalse);
    });

    testWidgets('切换不同背景样式时触发快速位移与淡化过渡，结束后恢复单层', (tester) async {
      final paintFinder = find.descendant(
        of: find.byType(DynamicBackground),
        matching: find.byType(CustomPaint),
      );
      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.driftingGrid,
            motion: DynamicBackgroundMotion.transitionOnly,
            child: SizedBox.expand(),
          ),
        ),
      );
      expect(paintFinder, findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.hexLattice,
            motion: DynamicBackgroundMotion.transitionOnly,
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      final state = tester.state(find.byType(DynamicBackground)) as dynamic;
      expect(state.debugIsStyleTransitioning, isTrue);
      // 过渡中同时绘制旧样式（淡出）与新样式（淡入）
      expect(paintFinder, findsNWidgets(2));

      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(state.debugIsStyleTransitioning, isFalse);
      expect(paintFinder, findsOneWidget);
    });

    testWidgets('游戏启动前加速平滑提速并在进入主界面后平滑回落停表（仅切页动）', (
      tester,
    ) async {
      addTearDown(() => DynamicBackground.setLaunchAccelerating(false));
      DynamicBackground.setLaunchAccelerating(false);

      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.driftingGrid,
            motion: DynamicBackgroundMotion.transitionOnly,
            cycleDuration: Duration(seconds: 10),
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();

      final dynamic state = tester.state(find.byType(DynamicBackground));
      expect(state.debugIsTicking, isFalse);
      expect(state.debugLaunchExtraSpeed, 0.0);
      final double initialPhase = state.debugPhase;

      // 开启启动加速
      DynamicBackground.setLaunchAccelerating(true);
      await tester.pump();
      expect(state.debugIsTicking, isTrue);
      expect(state.debugIsLaunchAccelerating, isTrue);

      // 阶梯推进：速度平滑上升且相位单调递增
      state.debugStepLaunch(const Duration(milliseconds: 200));
      final double speedMidUp = state.debugLaunchExtraSpeed;
      final double phaseMidUp = state.debugPhase;
      expect(speedMidUp, greaterThan(0.0));
      expect(speedMidUp, lessThan(5.0));
      expect(phaseMidUp, greaterThan(initialPhase));

      for (var i = 0; i < 4; i++) {
        state.debugStepLaunch(const Duration(milliseconds: 200));
      }
      expect(state.debugLaunchExtraSpeed, closeTo(5.0, 1e-6));
      final double phasePeak = state.debugPhase;
      expect(phasePeak, greaterThan(phaseMidUp));

      // 游戏进入主界面：关闭加速，速度平滑回落而非瞬间归零
      DynamicBackground.setLaunchAccelerating(false);
      await tester.pump();
      expect(state.debugIsTicking, isTrue);

      state.debugStepLaunch(const Duration(milliseconds: 200));
      final double speedMidDown = state.debugLaunchExtraSpeed;
      expect(speedMidDown, greaterThan(0.0));
      expect(speedMidDown, lessThan(5.0));
      expect(state.debugPhase, greaterThan(phasePeak));

      // 继续推进至完全回落到 0 后，仅切页动模式自动停表
      for (var i = 0; i < 6; i++) {
        state.debugStepLaunch(const Duration(milliseconds: 200));
      }
      expect(state.debugLaunchExtraSpeed, 0.0);
      expect(state.debugIsLaunchAccelerating, isFalse);
      expect(state.debugIsTicking, isFalse);
    });

    test('setLaunchAcceleratingFor 按持有者隔离，互不覆盖', () {
      final ownerA = Object();
      final ownerB = Object();
      addTearDown(() {
        DynamicBackground.setLaunchAcceleratingFor(ownerA, false);
        DynamicBackground.setLaunchAcceleratingFor(ownerB, false);
      });

      DynamicBackground.setLaunchAcceleratingFor(ownerA, true);
      DynamicBackground.setLaunchAcceleratingFor(ownerB, true);
      expect(DynamicBackground.launchAcceleratingNotifier.value, isTrue);

      DynamicBackground.setLaunchAcceleratingFor(ownerA, false);
      expect(DynamicBackground.launchAcceleratingNotifier.value, isTrue);

      DynamicBackground.setLaunchAcceleratingFor(ownerB, false);
      expect(DynamicBackground.launchAcceleratingNotifier.value, isFalse);
    });

    testWidgets('静止模式与关闭样式忽略启动加速', (tester) async {
      addTearDown(() => DynamicBackground.setLaunchAccelerating(false));
      DynamicBackground.setLaunchAccelerating(false);

      await tester.pumpWidget(
        wrap(
          const DynamicBackground(
            style: DynamicBackgroundStyle.hexLattice,
            motion: DynamicBackgroundMotion.still,
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();

      final dynamic state = tester.state(find.byType(DynamicBackground));
      DynamicBackground.setLaunchAccelerating(true);
      await tester.pump();
      expect(state.debugIsTicking, isFalse);
      expect(state.debugLaunchExtraSpeed, 0.0);
    });
  });
}
