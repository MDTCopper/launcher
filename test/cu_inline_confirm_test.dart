import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/pages/design/template_widgets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {Size size = const Size(880, 760)}) {
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: buildTheme(Brightness.light, ThemeColor.copper),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets('CuInlineConfirm: 悬停不弹出，改为点击触发且取消/外部/Esc 可收起', (
    tester,
  ) async {
    var confirmed = 0;

    await tester.pumpWidget(
      _wrap(
        CuInlineConfirm(
          hint: '删除后无法恢复',
          confirmLabel: '确认删除',
          onConfirm: () => confirmed++,
          child: CuButton(
            label: '删除',
            kind: CuButtonKind.plain,
            onTap: () {},
          ),
        ),
      ),
    );

    // 1. 鼠标悬停等待 500ms：不应弹出气泡
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('删除')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);

    // 2. 点击触发：弹出气泡，且含取消与危险确认按钮
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);
    expect(find.byKey(CuInlineConfirm.cancelKey), findsOneWidget);
    expect(find.byKey(CuInlineConfirm.confirmKey), findsOneWidget);
    final cancelBtn = tester.widget<CuButton>(
      find.byKey(CuInlineConfirm.cancelKey),
    );
    expect(cancelBtn.size, CuButtonSize.compact);
    expect(cancelBtn.icon, CuIcons.close);
    final confirmBtn = tester.widget<CuButton>(
      find.byKey(CuInlineConfirm.confirmKey),
    );
    expect(confirmBtn.kind, CuButtonKind.solid);
    expect(confirmBtn.size, CuButtonSize.compact);
    expect(confirmBtn.icon, Icons.circle_outlined);
    expect(confirmBtn.danger, isTrue);

    // 短描述使用最小宽度（明显小于 maxWidth 上限），且按钮位于描述文字下方
    final bubbleRect = tester.getRect(find.byKey(CuInlineConfirm.bubbleKey));
    expect(bubbleRect.width, lessThan(240));
    final hintRect = tester.getRect(find.text('删除后无法恢复'));
    final cancelRect = tester.getRect(find.byKey(CuInlineConfirm.cancelKey));
    final confirmRect = tester.getRect(find.byKey(CuInlineConfirm.confirmKey));
    expect(cancelRect.top, greaterThanOrEqualTo(hintRect.bottom));
    expect(confirmRect.top, greaterThanOrEqualTo(hintRect.bottom));

    // 3. 点取消收起，不触发回调
    await tester.tap(find.byKey(CuInlineConfirm.cancelKey));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);
    expect(confirmed, 0);

    // 4. 再次点击打开，按 Esc 收起
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);
    expect(confirmed, 0);

    // 5. 再次点击打开，点外部收起
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);
    expect(confirmed, 0);

    // 6. 再次点击打开，点确认执行回调并关闭
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);
    expect(confirmed, 1);
  });

  testWidgets('CuInlineConfirm: 超长描述最多一行省略且 360px 窄屏气泡不溢出屏幕', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const longHint = '只删云端这一份历史快照，本机存档与其它快照不动；删了不可恢复';
    await tester.pumpWidget(
      _wrap(
        CuInlineConfirm(
          hint: longHint,
          confirmLabel: '确认删除',
          onConfirm: () {},
          child: CuButton(label: '删除', onTap: () {}),
        ),
        size: const Size(360, 640),
      ),
    );

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final hintText = tester.widget<Text>(find.text(longHint));
    expect(hintText.maxLines, 1);
    expect(hintText.softWrap, isFalse);
    expect(hintText.overflow, TextOverflow.ellipsis);

    final rect = tester.getRect(find.byKey(CuInlineConfirm.bubbleKey));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    expect(rect.width, lessThanOrEqualTo(312));
  });

  testWidgets('TemplateNotice: 宽容器行内排布，窄容器（<460px）自动折到下方且不与关闭钮重叠', (
    tester,
  ) async {
    Widget buildNotice(double width) {
      return _wrap(
        SizedBox(
          width: width,
          child: Builder(
            builder: (context) => TemplateNotice(
              skin: cuSkinOf(context),
              title: '提示标题',
              text: '这是一段需要足够空间阅读的提示说明文案。',
              action: CuButton(
                label: '立即处理',
                kind: CuButtonKind.plain,
                onTap: () {},
              ),
              onClose: () {},
            ),
          ),
        ),
      );
    }

    // 宽容器：action 与正文同一行
    await tester.pumpWidget(buildNotice(600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final wideTextRect = tester.getRect(find.text('这是一段需要足够空间阅读的提示说明文案。'));
    final wideActionRect = tester.getRect(find.text('立即处理'));
    expect(wideActionRect.left, greaterThan(wideTextRect.left));

    // 窄容器（即使外层窗口是 880px 桌面标准屏，容器 < 460px 也自动切窄布局）
    await tester.pumpWidget(buildNotice(400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final narrowTextRect = tester.getRect(find.text('这是一段需要足够空间阅读的提示说明文案。'));
    final narrowActionRect = tester.getRect(find.text('立即处理'));
    final closeRect = tester.getRect(find.byIcon(CuIcons.close));
    expect(narrowActionRect.top, greaterThanOrEqualTo(narrowTextRect.bottom));
    expect(narrowActionRect.overlaps(closeRect), isFalse);
  });

  testWidgets('CuInlineConfirmController: 保留子按钮原生悬停/点击，支持 toggle/open/dismiss', (
    tester,
  ) async {
    final controller = CuInlineConfirmController();
    var confirmed = 0;
    var triggerTaps = 0;

    await tester.pumpWidget(
      _wrap(
        CuInlineConfirm(
          controller: controller,
          hint: '停止运行中的实例？',
          confirmLabel: '确认停止',
          onConfirm: () => confirmed++,
          child: CuButton(
            label: '运行中...',
            kind: CuButtonKind.plain,
            onTap: () {
              triggerTaps++;
              controller.toggle();
            },
          ),
        ),
      ),
    );

    expect(controller.isOpen, isFalse);

    // 1. 点击子按钮：子按钮自身 onTap 触发并打开气泡
    await tester.tap(find.text('运行中...'));
    await tester.pumpAndSettle();
    expect(triggerTaps, 1);
    expect(controller.isOpen, isTrue);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

    // 2. 再次点击子按钮：toggle 收起气泡
    await tester.tap(find.text('运行中...'));
    await tester.pumpAndSettle();
    expect(triggerTaps, 2);
    expect(controller.isOpen, isFalse);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);

    // 3. 编程式 open / dismiss
    controller.open();
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

    controller.dismiss();
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);

    // 4. 打开后点击确认按钮：执行回调并关闭
    await tester.tap(find.text('运行中...'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
    await tester.pumpAndSettle();
    expect(confirmed, 1);
    expect(controller.isOpen, isFalse);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);
  });

  testWidgets('CuInlineConfirm: 锚点宽度微缩/扩展时气泡保持打开并跟随居中', (tester) async {
    final controller = CuInlineConfirmController();
    var confirmed = 0;
    var anchorWidth = 160.0;
    late StateSetter setLocalState;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            setLocalState = setState;
            return CuInlineConfirm(
              controller: controller,
              hint: '停止运行中的实例？',
              confirmLabel: '确认停止',
              onConfirm: () => confirmed++,
              child: SizedBox(
                width: anchorWidth,
                child: CuButton(
                  label: '运行',
                  kind: CuButtonKind.plain,
                  size: CuButtonSize.compact,
                  onTap: controller.toggle,
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('运行'));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

    // 锚点宽度在气泡展开后小幅收缩
    setLocalState(() => anchorWidth = 120.0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controller.isOpen, isTrue);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);
    final anchorRect = tester.getRect(find.byType(CuButton).first);
    final bubbleRect = tester.getRect(find.byKey(CuInlineConfirm.bubbleKey));
    expect((bubbleRect.center.dx - anchorRect.center.dx).abs(), lessThan(2.0));

    // 锚点宽度小幅扩展后依然保持打开并可正常确认
    setLocalState(() => anchorWidth = 180.0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

    await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
    await tester.pumpAndSettle();
    expect(confirmed, 1);
    expect(controller.isOpen, isFalse);
  });
}
