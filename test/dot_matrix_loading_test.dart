import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final theme = buildTheme(Brightness.dark, ThemeColor.copper);

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    );
  }

  testWidgets('DotMatrixLoading 默认 blink 态正常推进帧且无异常', (tester) async {
    await tester.pumpWidget(wrap(const DotMatrixLoading(size: 40)));
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('DotMatrixLoading steadyAll: true 停表且仅随机点亮少量几颗灯、默认无底点背景色', (
    tester,
  ) async {
    final steadyDots = DotMatrixLoading.debugSteadyDotsFor(size: 18);
    expect(steadyDots.length, inInclusiveRange(2, 4));

    await tester.pumpWidget(
      wrap(
        const DotMatrixLoading(
          size: 18,
          accentColor: Colors.redAccent,
          steadyAll: true,
        ),
      ),
    );

    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 显式传入非透明 trackColor 时亦可正常渲染且无动画 ticker
    await tester.pumpWidget(
      wrap(
        const DotMatrixLoading(
          size: 40,
          accentColor: Colors.redAccent,
          trackColor: Colors.white24,
          steadyAll: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DotMatrixLoading 18px 按钮尺寸在闪动与常亮态间动态原地切换不卡死', (tester) async {
    var accent = Colors.white;
    var track = Colors.white24;
    var steadyAll = false;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) {
            outerSetState = setState;
            return DotMatrixLoading(
              size: 18,
              accentColor: accent,
              trackColor: track,
              steadyAll: steadyAll,
            );
          },
        ),
      ),
    );

    // 1. 中性色闪动
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 240));

    // 2. 切为绿灯闪动
    outerSetState(() {
      accent = Colors.greenAccent;
      track = Colors.transparent;
      steadyAll = false;
    });
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 240));

    // 3. 切为错误态红灯全部常亮 → 停表
    outerSetState(() {
      accent = Colors.redAccent;
      steadyAll = true;
    });
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);

    // 4. 恢复闪动 → 重新起表
    outerSetState(() {
      accent = Colors.white;
      steadyAll = false;
    });
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 240));

    expect(tester.takeException(), isNull);
  });

  testWidgets('DotMatrixLoading 不同种子采样多组散点且可覆盖外圈圆内格点，未传 seed 正常渲染', (
    tester,
  ) async {
    final samples = <Set<({int col, int row})>>{};
    var hitsOuterRing = false;
    for (var s = 1; s <= 12; s++) {
      final dots = DotMatrixLoading.debugSteadyDotsFor(size: 18, seed: s);
      expect(dots.length, inInclusiveRange(2, 4));
      samples.add(dots.toSet());
      for (final cell in dots) {
        if (cell.col == 0 || cell.col == 4 || cell.row == 0 || cell.row == 4) {
          hitsOuterRing = true;
        }
      }
    }
    expect(samples.length, greaterThan(1));
    expect(hitsOuterRing, isTrue);

    await tester.pumpWidget(
      wrap(
        const DotMatrixLoading(
          size: 18,
          accentColor: Colors.redAccent,
          steadyAll: true,
        ),
      ),
    );
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}
