import 'dart:async';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/future/readme_loader.dart';
import 'package:copper_launcher/ui/components/future/readme_source.dart';
import 'package:copper_launcher/ui/components/future/readme_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ModOfficialListEntry _sampleMod() => ModOfficialListEntry(
  repo: 'author/repo',
  name: 'demo',
  author: 'author',
  lastUpdated: DateTime(2026, 12, 3),
  stars: 0,
  minGameVersion: '136',
  hasScripts: true,
  hasJava: false,
  description: '',
);

Widget _wrapWithTheme({
  required Widget child,
  Size viewport = const Size(900, 700),
  bool dark = false,
}) {
  return MediaQuery(
    data: MediaQueryData(size: viewport),
    child: MaterialApp(
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        extensions: [dark ? AppColors.dark : AppColors.light],
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('ModNetReadmeLoader 载入动画与过渡', () {
    testWidgets('载入中渲染 DotMatrixLoading 且不溢出，完成后平滑切换且尺寸不跳动', (
      tester,
    ) async {
      final completer = Completer<String?>();
      await tester.binding.setSurfaceSize(const Size(900, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithTheme(
          child: ModNetReadmeLoader(
            mod: _sampleMod(),
            readmeFetcher: (_) => completer.future,
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final dotFinder = find.byType(DotMatrixLoading);
      expect(dotFinder, findsOneWidget);
      expect(find.byType(ReadmeSkeleton), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      final dotWidget = tester.widget<DotMatrixLoading>(dotFinder);
      expect(dotWidget.size, inInclusiveRange(28.0, 36.0));

      final loadingBoxSize = tester.getSize(find.byType(ModNetReadmeLoader));

      completer.complete('# Demo Title\n\nHello Copper');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.byType(ReadmeView), findsOneWidget);
      expect(find.text('Demo Title'), findsOneWidget);
      expect(find.text('Hello Copper'), findsOneWidget);
      expect(find.byType(DotMatrixLoading), findsNothing);

      final loadedBoxSize = tester.getSize(find.byType(ModNetReadmeLoader));
      expect(loadedBoxSize, loadingBoxSize);
    });

    testWidgets('窄屏与暗色主题下无布局溢出', (tester) async {
      final completer = Completer<String?>();
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithTheme(
          viewport: const Size(360, 640),
          dark: true,
          child: ModNetReadmeLoader(
            mod: _sampleMod(),
            readmeFetcher: (_) => completer.future,
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final dotWidget = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(dotWidget.size, inInclusiveRange(28.0, 36.0));

      completer.complete(null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('没有找到 README'), findsOneWidget);
    });
  });

  group('ReadmeNetworkImage 载入占位', () {
    testWidgets('载入中渲染 DotMatrixLoading 并保持指定占位尺寸，完成后切换为图片内容', (
      tester,
    ) async {
      final completer = Completer<Widget?>();

      await tester.pumpWidget(
        _wrapWithTheme(
          child: ReadmeNetworkImage(
            uri: Uri.parse('https://example.com/banner.png'),
            source: ReadmeSource.ofMod(_sampleMod()),
            width: 240,
            height: 120,
            imageLoader: () => completer.future,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(DotMatrixLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      final loadingSize = tester.getSize(find.byType(ReadmeNetworkImage));
      expect(loadingSize, const Size(240, 120));

      completer.complete(
        const SizedBox(width: 240, height: 120, child: Text('loaded-image')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('loaded-image'), findsOneWidget);
      expect(find.byType(DotMatrixLoading), findsNothing);
    });

    testWidgets('未指定宽高时使用紧凑 DotMatrixLoading，失败时显示错误占位', (
      tester,
    ) async {
      final completer = Completer<Widget?>();

      await tester.pumpWidget(
        _wrapWithTheme(
          child: ReadmeNetworkImage(
            uri: Uri.parse('https://example.com/badge.svg'),
            source: ReadmeSource.ofMod(_sampleMod()),
            onError: const Text('img-error'),
            imageLoader: () => completer.future,
          ),
        ),
      );
      await tester.pump();

      final dotWidget = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(dotWidget.size, 20.0);

      completer.complete(null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('img-error'), findsOneWidget);
      expect(find.byType(DotMatrixLoading), findsNothing);
    });
  });
}
