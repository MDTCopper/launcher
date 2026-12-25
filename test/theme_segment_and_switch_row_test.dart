import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CuSegment 主题平滑过渡', () {
    test('CuSkin.lerp 连续插值分段高亮色槽与禁用底色，不在 t=0.5 瞬切', () {
      final dark = CuSkin.of(hue: 32, dark: true);
      final light = CuSkin.of(hue: 32, dark: false);

      final at25 = CuSkin.lerp(dark, light, 0.25);
      final at75 = CuSkin.lerp(dark, light, 0.75);

      expect(at25.segmentHighlightTop, isNot(dark.segmentHighlightTop));
      expect(at25.segmentHighlightTop, isNot(light.segmentHighlightTop));
      expect(at25.segmentHighlightBottom, isNot(dark.segmentHighlightBottom));
      expect(at25.segmentHighlightBottom, isNot(light.segmentHighlightBottom));
      expect(at25.segmentHighlightFace, isNot(dark.segmentHighlightFace));
      expect(at25.segmentHighlightFace, isNot(light.segmentHighlightFace));
      expect(at75.segmentHighlightTop, isNot(light.segmentHighlightTop));
      expect(at25.standardDisabledSurface, isNot(dark.standardDisabledSurface));
      expect(at25.barrier, isNot(dark.barrier));
    });

    testWidgets('暗亮主题切换中段，CuSegment 高亮渐变处于中间插值色而非瞬切', (tester) async {
      final mode = ValueNotifier<ThemeMode>(ThemeMode.dark);
      addTearDown(mode.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: mode,
          builder: (context, themeMode, _) => MaterialApp(
            theme: buildTheme(Brightness.light, ThemeColor.copper),
            darkTheme: buildTheme(Brightness.dark, ThemeColor.copper),
            themeMode: themeMode,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  child: CuSegment(
                    options: const ['深色', '跟随系统', '浅色'],
                    value: 0,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      List<Color> readHighlightColors() {
        final box = tester.widget<DecoratedBox>(
          find.byKey(CuSegment.highlightKey),
        );
        final decoration = box.decoration as BoxDecoration;
        return (decoration.gradient! as LinearGradient).colors;
      }

      final darkColors = readHighlightColors();

      mode.value = ThemeMode.light;
      await tester.pump();
      // 推进到 AnimatedTheme 过渡中段（未到终点）
      await tester.pump(const Duration(milliseconds: 80));
      final midColors = readHighlightColors();

      await tester.pumpAndSettle();
      final lightColors = readHighlightColors();

      expect(darkColors, isNot(lightColors));
      expect(midColors[0], isNot(darkColors[0]));
      expect(midColors[0], isNot(lightColors[0]));
      expect(midColors[1], isNot(darkColors[1]));
      expect(midColors[1], isNot(lightColors[1]));
    });
  });

  group('VersionSettingRow 开关行位置', () {
    testWidgets('窄屏下即使说明较长超过两行，CuSwitch 仍固定在右侧而非掉到左下角', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: VersionSettingRow(
                  title: '横屏锁定',
                  description:
                      '开启后仅启动器固定横屏；关闭时跟随手机系统旋转锁（这是一段特意写得很长以触发超过两行换行的说明文案）',
                  narrow: true,
                  controlMinWidth: 52,
                  control: CuSwitch(value: false, onChanged: (_) {}),
                ),
              ),
            ),
          ),
        ),
      );

      final titleRect = tester.getRect(find.text('横屏锁定'));
      final switchRect = tester.getRect(find.byType(CuSwitch));

      // 开关应位于标题右侧，而非换行掉到左下角
      expect(switchRect.left, greaterThan(titleRect.right));
      expect((switchRect.center.dy - titleRect.center.dy).abs(), lessThan(20));
    });
  });
}
