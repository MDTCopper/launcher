import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_stable_text.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/shell/parts/shell_breadcrumb.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapBar({
  required List<ShellBreadcrumb> crumbs,
  required double width,
  Brightness brightness = Brightness.dark,
}) {
  final theme = buildTheme(brightness, ThemeColor.copper);
  final colors = theme.extension<AppColors>()!;
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: Scaffold(
      backgroundColor: colors.pageBackground,
      body: Center(
        child: Container(
          width: width,
          height: 40,
          color: colors.cardBackground,
          alignment: Alignment.centerLeft,
          child: ShellBreadcrumbBar(crumbs: crumbs),
        ),
      ),
    ),
  );
}

Finder _findRouteLabel(String label) => find.byWidgetPredicate(
  (widget) => widget is CuStableText && widget.text == label,
);

Finder _findEllipsisButton() => find.ancestor(
  of: find.byIcon(CuIcons.moreHoriz),
  matching: find.byType(CuPressable),
);

void main() {
  tearDown(() {
    ContextMenu.dismiss(immediate: true);
  });

  testWidgets('空间足够时全展开不显示省略按钮', (tester) async {
    final crumbs = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('版本设置', current: true),
    ];

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 520));
    await tester.pumpAndSettle();

    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('主页'), findsOneWidget);
    expect(_findRouteLabel('版本列表'), findsOneWidget);
    expect(_findRouteLabel('版本设置'), findsOneWidget);
  });

  testWidgets('压栈超宽时前序路由动画推入省略入口，退栈后新路由被吸收旧路由显现', (tester) async {
    final initial = [
      ShellBreadcrumb('主页', onTap: () {}),
      const ShellBreadcrumb('版本列表', current: true),
    ];

    await tester.pumpWidget(_wrapBar(crumbs: initial, width: 220));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('主页'), findsOneWidget);
    expect(_findRouteLabel('版本列表'), findsOneWidget);

    final pushed = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('高级版本设置', current: true),
    ];
    await tester.pumpWidget(_wrapBar(crumbs: pushed, width: 220));

    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);
    expect(_findEllipsisButton(), findsOneWidget);

    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsOneWidget);
    expect(_findRouteLabel('高级版本设置'), findsOneWidget);
    expect(_findRouteLabel('主页'), findsNothing);

    await tester.pumpWidget(_wrapBar(crumbs: initial, width: 220));
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('主页'), findsOneWidget);
    expect(_findRouteLabel('版本列表'), findsOneWidget);
    expect(_findRouteLabel('高级版本设置'), findsNothing);
  });

  testWidgets('仅变化 tag 也能触发折叠与展开更新', (tester) async {
    final shortTag = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('版本设置', tag: 'v1', current: true),
    ];
    await tester.pumpWidget(_wrapBar(crumbs: shortTag, width: 280));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);

    final longTag = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb(
        '版本设置',
        tag: 'v146-custom-modpack-release',
        current: true,
      ),
    ];
    await tester.pumpWidget(_wrapBar(crumbs: longTag, width: 280));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsOneWidget);
    expect(find.text('v146-custom-modpack-release'), findsOneWidget);

    await tester.pumpWidget(_wrapBar(crumbs: shortTag, width: 280));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('主页'), findsOneWidget);
  });

  testWidgets('仅窗口宽度变化时跳过动画当帧瞬变重排', (tester) async {
    final crumbs = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('版本设置', current: true),
    ];

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 420));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 170));
    expect(_findEllipsisButton(), findsOneWidget);
    expect(_findRouteLabel('主页'), findsNothing);
    expect(_findRouteLabel('版本设置'), findsOneWidget);

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 420));
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('主页'), findsOneWidget);
    expect(_findRouteLabel('版本列表'), findsOneWidget);
  });

  testWidgets('优先级：当前页（版本设置）优先级大于页内 boxed 分项（启动）', (tester) async {
    final crumbs = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('版本设置', current: true),
      const ShellBreadcrumb('启动', boxed: true),
    ];

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 460));
    await tester.pumpAndSettle();
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('版本设置'), findsOneWidget);
    expect(find.text('启动'), findsOneWidget);

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 220));
    expect(_findEllipsisButton(), findsOneWidget);
    expect(_findRouteLabel('主页'), findsNothing);
    expect(_findRouteLabel('版本设置'), findsOneWidget);
    expect(find.text('启动'), findsOneWidget);

    await tester.pumpWidget(_wrapBar(crumbs: crumbs, width: 155));
    expect(_findEllipsisButton(), findsOneWidget);
    expect(_findRouteLabel('版本设置'), findsOneWidget);
    expect(find.text('启动'), findsNothing);
  });

  testWidgets('整条顶栏连最新路由都放不下时优雅截断且不溢出', (tester) async {
    final deep = [
      ShellBreadcrumb('主页', onTap: () {}),
      const ShellBreadcrumb(
        '非常长的自定义模组整合包版本高级设置页面',
        tag: 'v146-ultra-long-tag',
        current: true,
      ),
    ];
    await tester.pumpWidget(_wrapBar(crumbs: deep, width: 150));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_findEllipsisButton(), findsOneWidget);
    expect(_findRouteLabel('非常长的自定义模组整合包版本高级设置页面'), findsOneWidget);

    final single = [
      const ShellBreadcrumb(
        '非常长的根页面标题名称测试文本',
        tag: 'extra-tag',
        current: true,
      ),
    ];
    await tester.pumpWidget(_wrapBar(crumbs: single, width: 120));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_findEllipsisButton(), findsNothing);
    expect(_findRouteLabel('非常长的根页面标题名称测试文本'), findsOneWidget);
  });

  testWidgets('点击省略入口弹出全局 ContextMenu 完整路由列表，按钮无激活态，点击可跳转', (
    tester,
  ) async {
    var jumpedTarget = '';
    final crumbs = [
      ShellBreadcrumb('主页', onTap: () => jumpedTarget = '主页'),
      ShellBreadcrumb('版本列表', onTap: () => jumpedTarget = '版本列表'),
      const ShellBreadcrumb('版本设置', tag: 'v146', current: true),
      const ShellBreadcrumb('启动', boxed: true),
    ];

    await tester.pumpWidget(
      _wrapBar(crumbs: crumbs, width: 155, brightness: Brightness.light),
    );
    await tester.pumpAndSettle();

    await tester.tap(_findEllipsisButton());
    await tester.pumpAndSettle();

    // 使用全局 ContextMenu 弹出完整列表
    expect(ContextMenu.isShowing, isTrue);
    expect(find.byType(ContextMenuPanel), findsOneWidget);
    expect(find.text('主页'), findsOneWidget);
    expect(find.text('版本列表'), findsOneWidget);
    expect(find.text('版本设置 v146'), findsOneWidget);
    expect(find.text('启动'), findsOneWidget);

    // 省略按钮不带 selected 激活态
    final ellipsisButton = tester.widget<CuPressable>(_findEllipsisButton());
    expect(ellipsisButton.selected, isFalse);

    // 点击「版本列表」跳转并收起菜单
    await tester.tap(find.text('版本列表'));
    await tester.pumpAndSettle();

    expect(jumpedTarget, '版本列表');
    expect(ContextMenu.isShowing, isFalse);
  });

  testWidgets('回归：开启 ContextMenu 后路由栈变化，再次点击省略入口仍可正常打开', (tester) async {
    final stack3 = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      const ShellBreadcrumb('版本设置', current: true),
    ];
    final stack4 = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本列表', onTap: () {}),
      ShellBreadcrumb('版本设置', onTap: () {}),
      const ShellBreadcrumb('模组管理', current: true),
    ];
    final stack1 = [const ShellBreadcrumb('主页', current: true)];

    await tester.pumpWidget(_wrapBar(crumbs: stack3, width: 170));
    await tester.pumpAndSettle();

    await tester.tap(_findEllipsisButton());
    await tester.pumpAndSettle();
    expect(ContextMenu.isShowing, isTrue);

    // 菜单开启期间路由压栈：旧菜单自动收起，之后再点正常打开
    await tester.pumpWidget(_wrapBar(crumbs: stack4, width: 170));
    await tester.pumpAndSettle();
    expect(ContextMenu.isShowing, isFalse);

    await tester.tap(_findEllipsisButton());
    await tester.pumpAndSettle();
    expect(ContextMenu.isShowing, isTrue);
    expect(find.text('模组管理'), findsWidgets);

    // 菜单开启期间弹回根再压深：再次点击依然正常打开
    await tester.pumpWidget(_wrapBar(crumbs: stack1, width: 170));
    await tester.pumpAndSettle();
    expect(ContextMenu.isShowing, isFalse);

    await tester.pumpWidget(_wrapBar(crumbs: stack4, width: 170));
    await tester.pumpAndSettle();
    await tester.tap(_findEllipsisButton());
    await tester.pumpAndSettle();
    expect(ContextMenu.isShowing, isTrue);
  });

  testWidgets('回归：版本选择进入版本设置时，「默认文件夹」不向右偏移也不跳回', (tester) async {
    final before = [
      ShellBreadcrumb('主页', onTap: () {}),
      const ShellBreadcrumb('版本选择', current: true),
      const ShellBreadcrumb('默认文件夹', boxed: true),
    ];
    final after = [
      ShellBreadcrumb('主页', onTap: () {}),
      ShellBreadcrumb('版本选择', onTap: () {}),
      const ShellBreadcrumb('默认文件夹', boxed: true),
      const ShellBreadcrumb('版本设置 - 150.1', current: true),
      const ShellBreadcrumb('启动设置', boxed: true),
    ];

    await tester.pumpWidget(_wrapBar(crumbs: before, width: 640));
    await tester.pumpAndSettle();
    final initialDx = tester.getTopLeft(find.text('默认文件夹')).dx;

    await tester.pumpWidget(_wrapBar(crumbs: after, width: 640));
    for (var frame = 0; frame < 16; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final currentDx = tester.getTopLeft(find.text('默认文件夹')).dx;
      expect(
        currentDx,
        closeTo(initialDx, 0.01),
        reason: '第 $frame 帧「默认文件夹」发生水平抖动：before=$initialDx current=$currentDx',
      );
    }

    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('默认文件夹')).dx,
      closeTo(initialDx, 0.01),
    );
  });
}
