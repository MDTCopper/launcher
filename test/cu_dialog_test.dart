import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/pages/design/template_widgets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildHost({
  required Brightness brightness,
  required Size size,
  bool disableAnimations = false,
  required Widget Function(BuildContext) builder,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      theme: buildTheme(brightness, ThemeColor.copper),
      home: Scaffold(
        body: Builder(builder: builder),
      ),
    ),
  );
}

Future<BuildContext> _pumpHost(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(1280, 720),
  bool disableAnimations = false,
}) async {
  late BuildContext capturedContext;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    _buildHost(
      brightness: brightness,
      size: size,
      disableAnimations: disableAnimations,
      builder: (context) {
        capturedContext = context;
        return const SizedBox.shrink();
      },
    ),
  );
  return capturedContext;
}

void main() {
  group('CuDialog 融合方案核心能力与布局', () {
    testWidgets('桌面端渲染右上角 X 且点击关闭，移动端不渲染 X', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final ctx = await _pumpHost(tester);
        bool? result;
        final future = CuDialog.show(
          ctx,
          kind: CuDialogKind.confirm,
          title: '桌面端弹窗',
          message: '内容说明',
        ).then((v) => result = v);
        await tester.pumpAndSettle();

        expect(find.byKey(CuDialog.closeButtonKey), findsOneWidget);
        await tester.tap(find.byKey(CuDialog.closeButtonKey));
        await tester.pumpAndSettle();
        await future;
        expect(result, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final ctx = await _pumpHost(tester, size: const Size(360, 720));
        bool? result;
        final future = CuDialog.show(
          ctx,
          kind: CuDialogKind.confirm,
          title: '移动端弹窗',
          message: '内容说明',
        ).then((v) => result = v);
        await tester.pumpAndSettle();

        expect(find.byKey(CuDialog.closeButtonKey), findsNothing);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        await future;
        expect(result, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('showCloseButton 参数可双向覆盖平台默认', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final ctx = await _pumpHost(tester);
        final future = CuDialog.show(
          ctx,
          kind: CuDialogKind.confirm,
          title: '桌面端强制隐藏 X',
          showCloseButton: false,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CuDialog.closeButtonKey), findsNothing);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        await future;
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final ctx = await _pumpHost(tester, size: const Size(360, 720));
        final future = CuDialog.show(
          ctx,
          kind: CuDialogKind.confirm,
          title: '移动端强制显示 X',
          showCloseButton: true,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CuDialog.closeButtonKey), findsOneWidget);
        await tester.tap(find.byKey(CuDialog.closeButtonKey));
        await tester.pumpAndSettle();
        await future;
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('内部无 Divider 横线，简短弹窗底条同色、高内容弹窗底条 sunken 分色', (tester) async {
      final ctx = await _pumpHost(tester);
      final skin = cuSkinOf(ctx);

      final shortFuture = CuDialog.show(
        ctx,
        kind: CuDialogKind.warning,
        title: '删除版本',
        message: '将移除本地文件。',
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(CuDialog.cardKey),
          matching: find.byType(Divider),
        ),
        findsNothing,
      );

      final cardBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(CuDialog.cardKey),
          matching: find.byType(DecoratedBox),
        ).first,
      );
      final cardDecoration = cardBox.decoration as BoxDecoration;

      final shortBarBox = tester.widget<DecoratedBox>(
        find.byKey(CuDialog.actionsBarKey),
      );
      final shortBarDecoration = shortBarBox.decoration as BoxDecoration;

      expect(cardDecoration.color, equals(skin.surface));
      expect(shortBarDecoration.color, equals(skin.surface));
      expect(shortBarDecoration.border, isNull);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await shortFuture;

      // 高内容（> 140px）自动切换为 sunken 色面分隔
      final tallFuture = CuDialog.show(
        ctx,
        kind: CuDialogKind.confirm,
        title: '高内容弹窗',
        content: const SizedBox(height: 180, child: Text('详细对比内容')),
      );
      await tester.pumpAndSettle();

      final tallBarBox = tester.widget<DecoratedBox>(
        find.byKey(CuDialog.actionsBarKey),
      );
      final tallBarDecoration = tallBarBox.decoration as BoxDecoration;
      expect(tallBarDecoration.color, equals(skin.sunken));
      expect(tallBarDecoration.color, isNot(equals(skin.surface)));

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tallFuture;
    });

    testWidgets('危险按钮使用全红实心 CuButton(solid, danger: true)', (tester) async {
      final ctx = await _pumpHost(tester);
      final skin = cuSkinOf(ctx);

      final future = CuDialog.show(
        ctx,
        kind: CuDialogKind.warning,
        title: '危险操作',
        message: '确认删除？',
      );
      await tester.pumpAndSettle();

      final dangerCuButton = tester.widget<CuButton>(
        find.widgetWithText(CuButton, '确定'),
      );
      expect(dangerCuButton.kind, equals(CuButtonKind.solid));
      expect(dangerCuButton.danger, isTrue);

      final dangerTemplate = tester.widget<TemplateButton>(
        find.widgetWithText(TemplateButton, '确定'),
      );
      expect(dangerTemplate.kind, equals(TemplateButtonKind.solid));
      expect(dangerTemplate.danger, isTrue);
      expect(skin.danger, isNot(equals(skin.accent)));

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await future;
    });

    testWidgets('CuDialog.show 向后兼容并在关闭后执行回调', (tester) async {
      final ctx = await _pumpHost(tester);
      var callbackRan = false;
      var dialogStillOpenInCallback = true;

      final future = CuDialog.show(
        ctx,
        kind: CuDialogKind.confirm,
        title: '确认操作',
        message: '确定继续吗？',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '继续',
            style: CuDialogActionStyle.primary,
            onTap: () {
              callbackRan = true;
              dialogStillOpenInCallback = Navigator.of(ctx).canPop();
            },
          ),
        ],
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('继续'));
      await tester.pumpAndSettle();
      final result = await future;

      expect(result, isTrue);
      expect(callbackRan, isTrue);
      expect(dialogStillOpenInCallback, isFalse);
    });

    testWidgets('CuDialog.showValue<T> 返回选中动作的泛型值，取消/Esc 返回 null', (tester) async {
      final ctx = await _pumpHost(tester);

      final future1 = CuDialog.showValue<String>(
        ctx,
        kind: CuDialogKind.content,
        title: '选择同步策略',
        message: '请选择如何处理本地与云端存档差异。',
        actions: const [
          CuDialogAction(label: '取消', value: null),
          CuDialogAction(label: '保留本地', value: 'local'),
          CuDialogAction(label: '使用云端', value: 'cloud'),
          CuDialogAction(
            label: '合并',
            style: CuDialogActionStyle.primary,
            value: 'merge',
          ),
        ],
      );
      await tester.pumpAndSettle();

      if (find.text('使用云端').evaluate().isEmpty) {
        await tester.tap(find.byKey(CuDialog.moreActionsButtonKey));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('使用云端'));
      await tester.pumpAndSettle();
      expect(await future1, equals('cloud'));

      final future2 = CuDialog.showValue<String>(
        ctx,
        kind: CuDialogKind.content,
        title: 'Esc 返回 null',
        actions: const [
          CuDialogAction(
            label: '确定',
            style: CuDialogActionStyle.primary,
            value: 'ok',
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await future2, isNull);
    });

    testWidgets('CuDialog.showPanel<T> 支持自定义内容自行 Navigator.pop<T> 与可选底条', (tester) async {
      final ctx = await _pumpHost(tester);

      final future = CuDialog.showPanel<int>(
        ctx,
        title: '自定义表单面板',
        maxWidth: 520,
        builder: (dialogContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('内部表单区域'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(42),
              child: const Text('提交 42'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final card = tester.widget<ConstrainedBox>(find.byKey(CuDialog.cardKey));
      expect(card.constraints.maxWidth, equals(520));
      expect(find.byKey(CuDialog.actionsBarKey), findsNothing);

      await tester.tap(find.text('提交 42'));
      await tester.pumpAndSettle();
      expect(await future, equals(42));
    });

    testWidgets('支持 4 按钮、leadingAction、enabled: false 禁用态与自定义 maxWidth', (tester) async {
      final ctx = await _pumpHost(tester);
      var disabledTapped = false;
      var leadingTapped = false;

      final future = CuDialog.showValue<String>(
        ctx,
        kind: CuDialogKind.confirm,
        title: '多动作决策',
        maxWidth: 560,
        leadingAction: CuDialogAction(
          label: '重置',
          icon: Icons.refresh_rounded,
          value: 'reset',
          onTap: () => leadingTapped = true,
        ),
        actions: [
          const CuDialogAction(label: '稍后', value: 'later'),
          const CuDialogAction(label: '跳过', value: 'skip'),
          CuDialogAction(
            label: '不可用',
            value: 'disabled',
            enabled: false,
            onTap: () => disabledTapped = true,
          ),
          const CuDialogAction(
            label: '立即应用',
            style: CuDialogActionStyle.primary,
            value: 'apply',
          ),
        ],
      );
      await tester.pumpAndSettle();

      final card = tester.widget<ConstrainedBox>(find.byKey(CuDialog.cardKey));
      expect(card.constraints.maxWidth, equals(560));

      await tester.tap(find.text('不可用'));
      await tester.pumpAndSettle();
      expect(disabledTapped, isFalse);
      expect(find.byKey(CuDialog.cardKey), findsOneWidget);

      await tester.tap(find.text('重置'));
      await tester.pumpAndSettle();
      expect(await future, equals('reset'));
      expect(leadingTapped, isTrue);
    });

    testWidgets('打开时不自动聚焦按钮且无焦点外框，Enter 不提交，Esc 关闭', (tester) async {
      final ctx = await _pumpHost(tester);

      final future1 = CuDialog.show(
        ctx,
        kind: CuDialogKind.confirm,
        title: '键盘测试',
        message: 'Enter 不应提交，Esc 应关闭。',
      );
      await tester.pumpAndSettle();

      // 弹窗内按钮不应被自动聚焦
      final primaryFinder = find.widgetWithText(CuButton, '确定');
      expect(Focus.maybeOf(tester.element(primaryFinder))?.hasPrimaryFocus ?? false, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(CuDialog.cardKey), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await future1, isFalse);

      final future2 = CuDialog.show(
        ctx,
        kind: CuDialogKind.warning,
        title: 'Esc 关闭测试',
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await future2, isFalse);
    });

    testWidgets('360px 窄屏与 1280px 宽屏明暗双主题 0 溢出，窄屏多余次要动作收进二级菜单且最多两排', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final size in [const Size(360, 720), const Size(1280, 720)]) {
          final ctx = await _pumpHost(
            tester,
            brightness: brightness,
            size: size,
            disableAnimations: true,
          );
          final future = CuDialog.showValue<String>(
            ctx,
            kind: CuDialogKind.warning,
            title: '删除版本「Mindustry v146」并清理本地缓存目录？',
            message: '确认后将移除 286 MB 游戏文件与关联模组配置，云端存档不受影响。',
            leadingAction: const CuDialogAction(
              label: '打开目录',
              icon: Icons.folder_open_rounded,
              value: 'open',
            ),
            actions: const [
              CuDialogAction(
                label: '取消',
                iconOnlyOnNarrow: true,
                value: 'cancel',
              ),
              CuDialogAction(label: '仅删缓存', value: 'cache'),
              CuDialogAction(label: '备份后删', value: 'backup'),
              CuDialogAction(
                label: '确认删除',
                style: CuDialogActionStyle.danger,
                value: 'delete',
              ),
            ],
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 窄屏下多余次要动作收进 CuMenuButton，且按钮区严格单排一层（<= 44px）
          if (size.width <= 360) {
            expect(find.byType(CuMenuButton), findsOneWidget);
            final barHeight = tester.getSize(find.byKey(CuDialog.actionsAreaKey)).height;
            expect(barHeight, lessThanOrEqualTo(44));
          }

          // 无半透明主题色图标按钮（plain 必须为 false）
          final actionIconButtons = tester.widgetList<CuIconButton>(
            find.descendant(
              of: find.byKey(CuDialog.actionsAreaKey),
              matching: find.byType(CuIconButton),
            ),
          );
          for (final iconBtn in actionIconButtons) {
            expect(iconBtn.plain, isFalse);
          }

          // 唯一 solid 主按钮
          final solidButtons = tester
              .widgetList<CuButton>(find.byType(CuButton))
              .where((b) => b.kind == CuButtonKind.solid);
          expect(solidButtons.length, equals(1));

          await tester.tap(find.text('确认删除'));
          await tester.pumpAndSettle();
          expect(await future, equals('delete'));
        }
      }
    });

    testWidgets('showConfirmationPopup 薄委托与新 CuDialog 对齐', (tester) async {
      final ctx = await _pumpHost(tester);
      var confirmed = false;

      final future = showConfirmationPopup<void>(
        context: ctx,
        type: ConfirmationType.warning,
        title: '旧入口兼容',
        content: '确认执行操作？',
        action: () => confirmed = true,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(CuDialog.cardKey), findsOneWidget);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      await future;
      expect(confirmed, isTrue);
    });

    testWidgets('全局顶层入口 showCuDialog 在嵌套 Navigator / 抽屉内挂载到 root Navigator 覆盖全屏', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final scaffoldKey = GlobalKey<ScaffoldState>();
      late BuildContext nestedContext;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1280, 720),
            disableAnimations: true,
          ),
          child: MaterialApp(
            theme: buildTheme(Brightness.dark, ThemeColor.copper),
            home: Scaffold(
              key: scaffoldKey,
              drawer: Drawer(
                child: Builder(
                  builder: (drawerCtx) => TextButton(
                    onPressed: () {
                      showCuDialog(
                        context: drawerCtx,
                        kind: CuDialogKind.confirm,
                        title: '抽屉内触发全局弹窗',
                        message: '应挂载到最顶层 root Navigator。',
                      );
                    },
                    child: const Text('抽屉弹弹窗'),
                  ),
                ),
              ),
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (ctx) {
                        nestedContext = ctx;
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 从 240x240 嵌套 Navigator 内弹出，依然挂载到 1280x720 root Navigator 居中覆盖全屏
      final fNested = showCuDialogValue<String>(
        context: nestedContext,
        kind: CuDialogKind.confirm,
        title: '嵌套路由弹窗',
        actions: const [
          CuDialogAction(label: '关闭', style: CuDialogActionStyle.primary, value: 'ok'),
        ],
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byKey(CuDialog.cardKey)), equals(const Offset(640, 360)));
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(await fNested, equals('ok'));

      // 从打开的 Drawer 内触发弹窗，同样居中覆盖全屏（压在 Drawer 之上）
      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('抽屉弹弹窗'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byKey(CuDialog.cardKey)), equals(const Offset(640, 360)));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    });
  });
}
