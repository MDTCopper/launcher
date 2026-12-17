import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapApp(Widget child) {
  return MaterialApp(
    theme: buildTheme(Brightness.dark, ThemeColor.copper),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  const fourOptions = <CuSelectOption<String>>[
    CuSelectOption(value: 'default', label: 'Default'),
    CuSelectOption(value: 'maximized', label: 'Maximized'),
    CuSelectOption(value: 'fullscreen', label: 'Fullscreen'),
    CuSelectOption(value: 'custom', label: 'Custom'),
  ];

  const fiveOptions = <CuSelectOption<String>>[
    CuSelectOption(value: 'grid', label: 'Drifting Grid'),
    CuSelectOption(value: 'hex', label: 'Hex Lattice'),
    CuSelectOption(value: 'contour', label: 'Contour Field'),
    CuSelectOption(value: 'star', label: 'Starfield'),
    CuSelectOption(value: 'none', label: 'None'),
  ];

  group('AdaptiveSelect', () {
    testWidgets('可选项 <= 4 且宽度充足时渲染 CuSegment 并正确回调', (tester) async {
      String selected = 'default';
      late double minWidth;

      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) {
              minWidth = AdaptiveSelect.measureSegmentMinWidth(
                context: context,
                options: fourOptions,
              );
              return SizedBox(
                width: minWidth + 8,
                child: AdaptiveSelect<String>(
                  options: fourOptions,
                  value: selected,
                  onChanged: (value) => selected = value,
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(minWidth, greaterThan(0));
      expect(find.byType(CuSegment), findsOneWidget);
      expect(find.byType(CuSelect<String>), findsNothing);

      await tester.tap(find.text('Fullscreen').last);
      await tester.pumpAndSettle();
      expect(selected, 'fullscreen');

      // 宽度低于最小分段宽度时，自动切为下拉框
      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: minWidth - 4,
            child: AdaptiveSelect<String>(
              options: fourOptions,
              value: selected,
              onChanged: (value) => selected = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CuSelect<String>), findsOneWidget);
      expect(find.byType(CuSegment), findsNothing);
    });

    testWidgets('分段宽度不足以放满时自动退回 CuSelect 下拉框', (tester) async {
      String selected = 'default';

      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 240,
            child: AdaptiveSelect<String>(
              options: fourOptions,
              value: selected,
              onChanged: (value) => selected = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CuSelect<String>), findsOneWidget);
      expect(find.byType(CuSegment), findsNothing);
    });

    testWidgets('可选项超过 4 个时即使宽度充裕也优先使用 CuSelect 下拉框', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 1000,
            child: AdaptiveSelect<String>(
              options: fiveOptions,
              value: 'grid',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CuSelect<String>), findsOneWidget);
      expect(find.byType(CuSegment), findsNothing);
    });

    testWidgets('支持自定义 maxSegmentOptions 阈值', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 800,
            child: AdaptiveSelect<String>(
              options: fourOptions,
              maxSegmentOptions: 3,
              value: 'default',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CuSelect<String>), findsOneWidget);
      expect(find.byType(CuSegment), findsNothing);
    });

    testWidgets('value 为 null 或未命中选项时退回 CuSelect 显示占位提示', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 480,
            child: AdaptiveSelect<String>(
              options: fourOptions,
              value: null,
              hint: 'Choose window size',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CuSelect<String>), findsOneWidget);
      expect(find.byType(CuSegment), findsNothing);
      expect(find.text('Choose window size'), findsOneWidget);
    });

    testWidgets('无界宽度约束下不抛布局异常（分段与下拉框均安全）', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AdaptiveSelect<String>(
                  options: fourOptions,
                  value: 'default',
                  onChanged: (_) {},
                ),
                const SizedBox(width: 12),
                AdaptiveSelect<String>(
                  options: fiveOptions,
                  value: 'grid',
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(CuSegment), findsOneWidget);
      expect(find.byType(CuSelect<String>), findsOneWidget);
    });

    testWidgets('部分选项带图标时可正常渲染 CuSegment', (tester) async {
      const mixedIconOptions = <CuSelectOption<int>>[
        CuSelectOption(value: 0, label: 'Auto', icon: Icons.auto_mode),
        CuSelectOption(value: 1, label: 'Manual'),
      ];

      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 320,
            child: AdaptiveSelect<int>(
              options: mixedIconOptions,
              value: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(CuSegment), findsOneWidget);
      expect(find.byIcon(Icons.auto_mode), findsOneWidget);
    });

    testWidgets('VersionSettingRow 自动识别 AdaptiveSelect 为可拉伸控件', (
      tester,
    ) async {
      VersionSettingRow.debugInfos.clear();

      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 360,
            child: VersionSettingRow(
              title: 'Window Size',
              description: 'Choose how the game window opens.',
              narrow: true,
              control: AdaptiveSelect<String>(
                options: fourOptions,
                value: 'default',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(VersionSettingRow.debugInfos, isNotEmpty);
      final info = VersionSettingRow.debugInfos.last;
      expect(info.controlKind, 'select');
      expect(info.stretchControl, isTrue);
      expect(info.layout, 'stacked');
    });
  });
}
