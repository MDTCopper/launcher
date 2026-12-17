import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:copper_launcher/ui/components/scroll/desktop_scroll_view.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/scroll/scroll_fade_mask.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const double _kViewport = 200;

/// 撑满一屏还溢出的列表，用来触发两端淡化与滚动条
List<Widget> _buildItems() => List<Widget>.generate(
  40,
  (index) => SizedBox(height: 24, child: Text('$index')),
);

/// 纯白行：采样遮罩后的像素时，内容本身要是不透明的
List<Widget> _buildWhiteRows() => List<Widget>.generate(
  20,
  (_) => const SizedBox(height: 24, child: ColoredBox(color: Colors.white)),
);

Widget _host({required Widget child}) => MaterialApp(
  home: SizedBox(width: 300, height: _kViewport, child: child),
);

/// 视口 200x200、停在顶部（内容溢出 ⇒ 只淡结束端），取回遮罩后的像素
Future<(ByteData, int, int)> _maskedPixels(
  WidgetTester tester, {
  required double fadeSize,
}) async {
  final boundaryKey = GlobalKey();
  final controller = ScrollController();
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      // Align 给松约束，否则 home 被撑满整屏、截出来的不是 200x200 那块
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: boundaryKey,
          child: SizedBox(
            width: _kViewport,
            height: _kViewport,
            child: CuListView(
              controller: controller,
              fadeSize: fadeSize,
              children: _buildWhiteRows(),
            ),
          ),
        ),
      ),
    ),
  );
  // 首帧后 _updateFade 才算出两端状态，再一帧才把 shader 换上去
  await tester.pump();
  await tester.pump();

  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late ByteData pixels;
  late int width;
  late int height;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    width = image.width;
    height = image.height;
    pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
  });
  return (pixels, width, height);
}

/// 取屏幕正中那一列、距顶 [logicalY] 处的不透明度
int _alpha(ByteData pixels, int width, int height, double logicalY) {
  final y = (logicalY / _kViewport * height).round().clamp(0, height - 1);
  final x = width ~/ 2;
  return pixels.getUint8((y * width + x) * 4 + 3);
}

void main() {
  testWidgets('桌面端：淡化遮罩挂在滚动容器内部，不盖自绘滚动条', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _host(
        child: CuListView(controller: controller, children: _buildItems()),
      ),
    );
    await tester.pump();

    expect(find.byType(ScrollFadeMask), findsOneWidget);
    // 遮罩必须是容器的后代：滚动条画在容器 Stack 上层，才不会被一起淡化
    expect(
      find.descendant(
        of: find.byType(DesktopScrollViewContainer),
        matching: find.byType(ScrollFadeMask),
      ),
      findsOneWidget,
    );
  });

  testWidgets('关掉滚动条后不画它，遮罩照旧', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _host(
        child: CuListView(
          controller: controller,
          showScrollbar: false,
          children: _buildItems(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AnimatedContainer), findsNothing);
    expect(find.byType(ScrollFadeMask), findsOneWidget);
  });

  testWidgets('只淡结束端时，遮罩只占底部那一条', (tester) async {
    final (pixels, width, height) = await _maskedPixels(tester, fadeSize: 20);

    expect(_alpha(pixels, width, height, 10), greaterThanOrEqualTo(250));
    // 中间不能淡：整段都在淡的话这里会掉到一半（曾如此）
    expect(_alpha(pixels, width, height, 100), greaterThanOrEqualTo(250));
    expect(_alpha(pixels, width, height, 199), lessThan(60));
  });

  testWidgets('fadeSize 决定遮罩厚度', (tester) async {
    final (thin, thinWidth, thinHeight) = await _maskedPixels(
      tester,
      fadeSize: 20,
    );
    final (thick, thickWidth, thickHeight) = await _maskedPixels(
      tester,
      fadeSize: 40,
    );

    // 离底端 30px：20 的遮罩够不到（不淡），40 的已经淡上了
    expect(_alpha(thin, thinWidth, thinHeight, 170), greaterThanOrEqualTo(250));
    expect(_alpha(thick, thickWidth, thickHeight, 170), lessThan(240));
  });

  testWidgets('非整数 DPR 与非整数宽高下，横纵四向起止边缘不漏像素且中间不透明', (
    tester,
  ) async {
    Future<(ByteData, int, int)> captureEdge({
      required Axis axis,
      required double dpr,
      required double width,
      required double height,
      required double offset,
    }) async {
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.resetDevicePixelRatio);

      final boundaryKey = GlobalKey();
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: boundaryKey,
              child: Padding(
                padding: EdgeInsets.only(top: offset, left: offset),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: ScrollFadeMask(
                    controller: controller,
                    scrollDirection: axis,
                    fadeSize: 20,
                    child: SingleChildScrollView(
                      controller: controller,
                      scrollDirection: axis,
                      // 抗锯齿裁剪会让子节点覆盖到亚像素边缘，用于复现 maskRect 漏边问题
                      clipBehavior: Clip.antiAlias,
                      child: axis == Axis.vertical
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _buildWhiteRows(),
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: List<Widget>.generate(
                                20,
                                (_) => const SizedBox(
                                  width: 24,
                                  child: ColoredBox(color: Colors.white),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // 滚到中间位置，同时激活起始端与结束端遮罩
      controller.jumpTo(50);
      await tester.pump();
      await tester.pump();

      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      late ByteData pixels;
      late int imgWidth;
      late int imgHeight;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: dpr);
        imgWidth = image.width;
        imgHeight = image.height;
        pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        image.dispose();
      });
      return (pixels, imgWidth, imgHeight);
    }

    int maxAlphaAlongLine(
      ByteData pixels,
      int imgWidth,
      int imgHeight, {
      required int coord,
      required bool isRow,
    }) {
      var maxA = 0;
      final limit = isRow ? imgWidth : imgHeight;
      for (var i = 0; i < limit; i++) {
        final x = isRow ? i : coord;
        final y = isRow ? coord : i;
        final a = pixels.getUint8((y * imgWidth + x) * 4 + 3);
        if (a > maxA) maxA = a;
      }
      return maxA;
    }

    for (final axis in [Axis.vertical, Axis.horizontal]) {
      for (final dpr in [1.25, 1.5]) {
        for (final mainLen in [199.2, 200.3]) {
          for (final offset in [0.3, 0.7]) {
            final w = axis == Axis.horizontal ? mainLen : 200.3;
            final h = axis == Axis.vertical ? mainLen : 200.3;
            final (pixels, imgW, imgH) = await captureEdge(
              axis: axis,
              dpr: dpr,
              width: w,
              height: h,
              offset: offset,
            );

            final isRow = axis == Axis.vertical;
            final startCoord = (offset * dpr).floor();
            final midCoord = (isRow ? imgH : imgW) ~/ 2;
            final endCoord = (isRow ? imgH : imgW) - 1;

            // 起始与结束边缘整条边线都必须被遮罩淡化（修复前此处最高可达 128）
            expect(
              maxAlphaAlongLine(
                pixels,
                imgW,
                imgH,
                coord: startCoord,
                isRow: isRow,
              ),
              lessThan(25),
              reason: 'start edge leaked: axis=$axis dpr=$dpr len=$mainLen off=$offset',
            );
            expect(
              maxAlphaAlongLine(
                pixels,
                imgW,
                imgH,
                coord: endCoord,
                isRow: isRow,
              ),
              lessThan(25),
              reason: 'end edge leaked: axis=$axis dpr=$dpr len=$mainLen off=$offset',
            );
            // 中间段保持全不透明
            expect(
              pixels.getUint8(
                ((isRow ? midCoord : imgH ~/ 2) * imgW +
                            (isRow ? imgW ~/ 2 : midCoord)) *
                        4 +
                    3,
              ),
              greaterThanOrEqualTo(250),
              reason: 'middle should stay opaque: axis=$axis dpr=$dpr len=$mainLen off=$offset',
            );
          }
        }
      }
    }
  });
}
