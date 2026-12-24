import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _SliderHarness extends StatefulWidget {
  const _SliderHarness({
    required this.initialValue,
    this.divisions = 10,
    this.brightness = Brightness.dark,
    this.controller,
    this.showAdjustmentPanel = false,
    this.onAdjustmentPanelClosed,
    this.editable = false,
    this.min = 0,
    this.max = 10,
    this.decimalPlaces = 0,
    this.unit,
    this.onNumberSubmitted,
  });

  final double initialValue;
  final int divisions;
  final Brightness brightness;
  final CuSliderController? controller;
  final bool showAdjustmentPanel;
  final VoidCallback? onAdjustmentPanelClosed;
  final bool editable;
  final double min;
  final double max;
  final int decimalPlaces;
  final String? unit;
  final ValueChanged<double>? onNumberSubmitted;

  @override
  State<_SliderHarness> createState() => _SliderHarnessState();
}

class _SliderHarnessState extends State<_SliderHarness> {
  late double _value = widget.initialValue;
  final List<double> changes = <double>[];

  String get _label {
    if (widget.divisions <= 0) {
      return '${(_value * 100).round()}%';
    }
    final step = (_value * widget.divisions).round();
    return '$step GB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = buildTheme(widget.brightness, ThemeColor.copper);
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
            width: 420,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: CuSlider(
              title: '自定义内存上限',
              value: _value,
              divisions: widget.divisions,
              valueLabel: _label,
              minLabel: '0 GB',
              maxLabel: '${widget.divisions} GB',
              controller: widget.controller,
              showAdjustmentPanel: widget.showAdjustmentPanel,
              onAdjustmentPanelClosed: widget.onAdjustmentPanelClosed,
              editable: widget.editable,
              min: widget.min,
              max: widget.max,
              decimalPlaces: widget.decimalPlaces,
              unit: widget.unit,
              onNumberSubmitted: widget.onNumberSubmitted,
              onChanged: (next) {
                changes.add(next);
                setState(() {
                  _value = widget.divisions > 0
                      ? (next * widget.divisions).round() / widget.divisions
                      : next;
                });
              },
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('长按触发聚拢加粗覆盖与纯数值浮窗，松手即收且不提供常驻方式', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.5));
    await tester.pumpAndSettle();

    final fillIdle = tester.getRect(find.byKey(CuSlider.fillKey));
    final inactiveIdle = tester.getRect(find.byKey(CuSlider.inactiveTrackKey));
    final handleIdle = tester.getRect(find.byKey(CuSlider.handleKey));

    expect(fillIdle.height, CuSlider.trackHeight);
    expect(inactiveIdle.height, CuSlider.trackHeight);
    expect(handleIdle.width, closeTo(CuSlider.thumbWidthIdle, 0.01));
    expect(handleIdle.height, closeTo(CuSlider.thumbHeightIdle, 0.01));
    expect(handleIdle.left - fillIdle.right, closeTo(CuSlider.gapIdle, 0.5));
    expect(
      inactiveIdle.left - handleIdle.right,
      closeTo(CuSlider.gapIdle, 0.5),
    );

    // 长按竖杠：横条聚拢被加粗竖杠覆盖；只弹纯数值浮窗，不出现正负微调按钮
    final gesture = await tester.startGesture(handleIdle.center);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    final fillMerged = tester.getRect(find.byKey(CuSlider.fillKey));
    final inactiveMerged = tester.getRect(
      find.byKey(CuSlider.inactiveTrackKey),
    );
    final handleMerged = tester.getRect(find.byKey(CuSlider.handleKey));

    expect(handleMerged.width, closeTo(CuSlider.thumbWidthMerged, 0.01));
    expect(handleMerged.height, closeTo(CuSlider.thumbHeightMerged, 0.01));
    expect(fillMerged.right, greaterThanOrEqualTo(handleMerged.left));
    expect(inactiveMerged.left, lessThanOrEqualTo(handleMerged.right));

    expect(find.byType(CuFrostedPanel), findsOneWidget);
    expect(find.byIcon(CuIcons.remove), findsNothing);
    expect(find.byIcon(CuIcons.add), findsNothing);

    // 原地松手：竖杠复原且纯数值浮窗立即收起，绝不常驻
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(CuSlider.handleKey)).width,
      closeTo(CuSlider.thumbWidthIdle, 0.01),
    );
    expect(find.byType(CuFrostedPanel), findsNothing);

    // 点击标题行数值也不会弹出任何浮窗
    await tester.tap(find.text('5 GB'));
    await tester.pumpAndSettle();
    expect(find.byType(CuFrostedPanel), findsNothing);
  });

  testWidgets('常规水平拖动同样触发聚拢加粗与纯数值浮窗，松手复原并收起', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.2));
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    final handleCenter = tester.getCenter(find.byKey(CuSlider.handleKey));

    final gesture = await tester.startGesture(handleCenter);
    await gesture.moveBy(Offset(trackRect.width * 0.3, 0));
    await tester.pumpAndSettle();

    final fillDragged = tester.getRect(find.byKey(CuSlider.fillKey));
    final inactiveDragged = tester.getRect(
      find.byKey(CuSlider.inactiveTrackKey),
    );
    final handleDragged = tester.getRect(find.byKey(CuSlider.handleKey));

    expect(handleDragged.width, closeTo(CuSlider.thumbWidthMerged, 0.01));
    expect(handleDragged.height, closeTo(CuSlider.thumbHeightMerged, 0.01));
    expect(fillDragged.right, greaterThanOrEqualTo(handleDragged.left));
    expect(inactiveDragged.left, lessThanOrEqualTo(handleDragged.right));

    expect(find.byType(CuFrostedPanel), findsOneWidget);
    expect(find.byIcon(CuIcons.remove), findsNothing);
    expect(find.byIcon(CuIcons.add), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(CuSlider.handleKey)).width,
      closeTo(CuSlider.thumbWidthIdle, 0.01),
    );
    expect(find.byType(CuFrostedPanel), findsNothing);
    expect(find.text('5 GB'), findsOneWidget);
  });

  testWidgets('回归：长按两次竖条后点击轨道其他位置不乱弹', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.5));
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));

    for (var round = 0; round < 2; round++) {
      final handleCenter = tester.getCenter(find.byKey(CuSlider.handleKey));
      final press = await tester.startGesture(handleCenter);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 250));
      await press.up();
      await tester.pumpAndSettle();
    }

    final startX = tester.getCenter(find.byKey(CuSlider.handleKey)).dx;

    final targetTap = Offset(
      trackRect.left + trackRect.width * 0.8,
      trackRect.center.dy,
    );
    await tester.tapAt(targetTap);

    var previousX = startX;
    for (var frame = 0; frame < 16; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final currentX = tester.getCenter(find.byKey(CuSlider.handleKey)).dx;
      expect(
        currentX,
        greaterThanOrEqualTo(previousX - 0.01),
        reason: '第 $frame 帧出现回弹：prev=$previousX current=$currentX',
      );
      previousX = currentX;
    }

    await tester.pumpAndSettle();
    final finalX = tester.getCenter(find.byKey(CuSlider.handleKey)).dx;
    final expectedX =
        trackRect.left +
        CuSlider.thumbWidthIdle / 2 +
        (trackRect.width - CuSlider.thumbWidthIdle) * 0.8;
    expect(finalX, closeTo(expectedX, 1.0));
  });

  testWidgets('外露控制器在滑动条正上方打开调整浮窗面板并支持正负步进与关闭', (tester) async {
    final controller = CuSliderController();
    var closedCount = 0;

    await tester.pumpWidget(
      _SliderHarness(
        initialValue: 0.2,
        brightness: Brightness.light,
        controller: controller,
        onAdjustmentPanelClosed: () => closedCount++,
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.isAdjustmentPanelOpen, isFalse);
    expect(find.byType(CuFrostedPanel), findsNothing);

    controller.openAdjustmentPanel();
    await tester.pumpAndSettle();

    expect(controller.isAdjustmentPanelOpen, isTrue);
    expect(find.byType(CuFrostedPanel), findsOneWidget);
    expect(find.byIcon(CuIcons.remove), findsOneWidget);
    expect(find.byIcon(CuIcons.add), findsOneWidget);
    expect(find.byType(CuTextField), findsNothing);

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    final panelRect = tester.getRect(find.byType(CuFrostedPanel));
    expect(panelRect.center.dx, closeTo(trackRect.center.dx, 1.0));
    expect(panelRect.bottom, lessThanOrEqualTo(trackRect.top));

    await tester.tap(find.byIcon(CuIcons.add));
    await tester.pumpAndSettle();
    expect(find.text('3 GB'), findsWidgets);

    await tester.tap(find.byIcon(CuIcons.remove));
    await tester.pumpAndSettle();
    expect(find.text('2 GB'), findsWidgets);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(controller.isAdjustmentPanelOpen, isFalse);
    expect(find.byType(CuFrostedPanel), findsNothing);
    expect(closedCount, 1);
  });

  testWidgets('参数 showAdjustmentPanel + editable 打开可编辑数字的调整浮窗面板', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _SliderHarness(
        initialValue: 0.4,
        showAdjustmentPanel: true,
        editable: true,
        min: 0,
        max: 10,
        unit: 'GB',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CuFrostedPanel), findsOneWidget);
    expect(find.byType(CuTextField), findsOneWidget);

    final inputFinder = find.descendant(
      of: find.byType(CuTextField),
      matching: find.byType(EditableText),
    );
    await tester.enterText(inputFinder, '8');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('8 GB'), findsOneWidget);

    await tester.tap(find.byIcon(CuIcons.remove));
    await tester.pumpAndSettle();
    expect(find.text('7 GB'), findsOneWidget);
    final editableText = tester.widget<EditableText>(inputFinder);
    expect(editableText.controller.text, '7');
  });

  testWidgets('自定义数字编辑回调与小数位参数生效', (tester) async {
    double? submitted;
    await tester.pumpWidget(
      _SliderHarness(
        initialValue: 0.5,
        showAdjustmentPanel: true,
        editable: true,
        decimalPlaces: 1,
        unit: 'GB',
        onNumberSubmitted: (value) => submitted = value,
      ),
    );
    await tester.pumpAndSettle();

    final inputFinder = find.descendant(
      of: find.byType(CuTextField),
      matching: find.byType(EditableText),
    );
    await tester.enterText(inputFinder, '3.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(submitted, closeTo(3.5, 0.001));
  });

  testWidgets('长按竖条拖动按轨道坐标跟手且松手收起纯数值浮窗', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.3));
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    final handleCenter = tester.getCenter(find.byKey(CuSlider.handleKey));

    final gesture = await tester.startGesture(handleCenter);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await gesture.moveBy(Offset(trackRect.width * 0.4, 0));
    await tester.pump();
    expect(find.byType(CuFrostedPanel), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(CuFrostedPanel), findsNothing);
    expect(find.text('7 GB'), findsOneWidget);
  });

  testWidgets('点击动画中途再次点击从当前帧平滑转向无跳变', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.2));
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));

    await tester.tapAt(
      Offset(trackRect.left + trackRect.width * 0.9, trackRect.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 80));
    final midFlightX = tester.getCenter(find.byKey(CuSlider.handleKey)).dx;

    await tester.tapAt(
      Offset(trackRect.left + trackRect.width * 0.1, trackRect.center.dy),
    );

    var previousX = midFlightX;
    for (var frame = 0; frame < 16; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final currentX = tester.getCenter(find.byKey(CuSlider.handleKey)).dx;
      expect(
        currentX,
        lessThanOrEqualTo(previousX + 0.01),
        reason: '中途转向第 $frame 帧出现反向跳变：prev=$previousX current=$currentX',
      );
      previousX = currentX;
    }

    await tester.pumpAndSettle();
    expect(find.text('1 GB'), findsOneWidget);
  });

  testWidgets('长按被系统取消时竖杠复原且不卡死合并态', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.5));
    await tester.pumpAndSettle();

    final handleCenter = tester.getCenter(find.byKey(CuSlider.handleKey));
    final gesture = await tester.startGesture(handleCenter);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(CuSlider.handleKey)).width,
      closeTo(CuSlider.thumbWidthMerged, 0.01),
    );

    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(CuSlider.handleKey)).width,
      closeTo(CuSlider.thumbWidthIdle, 0.01),
    );
    expect(find.byType(CuFrostedPanel), findsNothing);
  });

  testWidgets('连续模式键盘方向键可正常步进', (tester) async {
    await tester.pumpWidget(
      const _SliderHarness(initialValue: 0.5, divisions: 0),
    );
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    await tester.tapAt(trackRect.center);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('55%'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('底部最小/最大刻度文本分别贴齐轨道左右两端', (tester) async {
    await tester.pumpWidget(const _SliderHarness(initialValue: 0.5));
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    final minRect = tester.getRect(find.text('0 GB'));
    final maxRect = tester.getRect(find.text('10 GB'));

    expect(minRect.left, closeTo(trackRect.left, 0.5));
    expect(maxRect.right, closeTo(trackRect.right, 0.5));
  });

  testWidgets('仅传入 maxLabel 时底部最大值刻度仍贴齐轨道右端', (tester) async {
    final theme = buildTheme(Brightness.dark, ThemeColor.copper);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: CuSlider(
                value: 0.5,
                maxLabel: '16 GB',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final trackRect = tester.getRect(find.byKey(CuSlider.trackKey));
    final maxRect = tester.getRect(find.text('16 GB'));
    expect(maxRect.right, closeTo(trackRect.right, 0.5));
  });
}
