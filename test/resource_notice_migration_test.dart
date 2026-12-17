import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _modDownloadWarningText =
    '由于githubAPI对匿名访问有 60次/小时 的限制，请不要短时间访问多个模组，访问过的模组已经缓存；'
    '如有条件，可以到设置中添加github访问token';
const _modViewWarningText = '国内访问github受限，可去设置调整github镜像策略';

class _CollapsibleResourceNoticeHost extends StatefulWidget {
  const _CollapsibleResourceNoticeHost({
    required this.text,
    required this.theme,
    this.onNavigate,
  });

  final String text;
  final ThemeData theme;
  final VoidCallback? onNavigate;

  @override
  State<_CollapsibleResourceNoticeHost> createState() =>
      _CollapsibleResourceNoticeHostState();
}

class _CollapsibleResourceNoticeHostState
    extends State<_CollapsibleResourceNoticeHost> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: widget.theme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CuExpand(
                expanded: _visible,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CuNotice(
                    tone: CuNoticeTone.note,
                    text: widget.text,
                    action: CuButton(
                      label: '前往设置',
                      icon: Icons.arrow_outward_outlined,
                      kind: CuButtonKind.quiet,
                      onTap: widget.onNavigate,
                    ),
                    onClose: () => setState(() => _visible = false),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('列表占位内容'),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  tearDown(() {
    NotificationManager.debugReset();
  });

  for (final width in [360.0, 1280.0]) {
    for (final entry in [
      ('light', ThemeData(extensions: const [AppColors.light])),
      (
        'dark',
        ThemeData(
          brightness: Brightness.dark,
          extensions: const [AppColors.dark],
        ),
      ),
    ]) {
      final themeName = entry.$1;
      final theme = entry.$2;

      testWidgets(
        'CuNotice 资源页提示条在 ${width.toInt()}px / $themeName 主题下零溢出且 160ms 平滑收起',
        (tester) async {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          var navigated = 0;
          await tester.pumpWidget(
            _CollapsibleResourceNoticeHost(
              text: _modDownloadWarningText,
              theme: theme,
              onNavigate: () => navigated++,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(CuNotice), findsOneWidget);
          expect(find.text(_modDownloadWarningText), findsOneWidget);
          expect(find.text('前往设置'), findsOneWidget);

          final initialHeight = tester.getSize(find.byType(CuExpand)).height;
          expect(initialHeight, greaterThan(0));

          await tester.tap(find.text('前往设置'));
          await tester.pump();
          expect(navigated, 1);

          // 点击关闭按钮，验证 CuExpand 在 160ms 内平滑收起并在完成后 Offstage
          await tester.tap(find.byIcon(CuIcons.close));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));

          final midHeight = tester.getSize(find.byType(CuExpand)).height;
          expect(midHeight, greaterThan(0));
          expect(midHeight, lessThan(initialHeight));

          await tester.pump(const Duration(milliseconds: 100));
          await tester.pumpAndSettle();

          expect(find.byType(CuNotice), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('ModViewPage 提示文案可通过 CuNotice 展示并关闭', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _CollapsibleResourceNoticeHost(
        text: _modViewWarningText,
        theme: ThemeData(extensions: const [AppColors.light]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(_modViewWarningText), findsOneWidget);
    await tester.tap(find.byIcon(CuIcons.close));
    await tester.pumpAndSettle();
    expect(find.text(_modViewWarningText), findsNothing);
  });

  testWidgets('地图页前置门禁 showFeedbackNotice 按 groupKey 合并展示', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(extensions: const [AppColors.light]),
        home: Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    showFeedbackNotice(
      context: ctx,
      tone: CuNoticeTone.warning,
      icon: Icons.info_outline,
      title: '先选一个版本',
      content: '地图要放进某个版本的地图目录，先在主页选一个版本',
      groupKey: 'map_download_gate',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('先选一个版本'), findsOneWidget);

    showFeedbackNotice(
      context: ctx,
      tone: CuNoticeTone.danger,
      icon: Icons.error_outline,
      title: '该版本不支持',
      content: '[v120] 是 v126 之前的版本，无法指定游戏数据目录，放进去游戏读不到',
      groupKey: 'map_download_gate',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('先选一个版本'), findsNothing);
    expect(find.text('该版本不支持'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });
}
