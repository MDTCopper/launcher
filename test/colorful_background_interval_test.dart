import 'package:copper_launcher/ui/shell/parts/colorful_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 彩色背景的重绘间隔：改成定时器驱动后，它**就是**出帧频率
/// （以前挂在 vsync 上，60/120Hz 屏每个刷新帧都白出一帧）
void main() {
  const duration = Duration(seconds: 14);

  test('窗口越大间隔越长', () {
    expect(
      repaintIntervalFor(const Size(800, 600), duration).inMilliseconds,
      33,
    );
    expect(
      repaintIntervalFor(const Size(1280, 800), duration).inMilliseconds,
      50,
    );
    expect(
      repaintIntervalFor(const Size(1920, 1080), duration).inMilliseconds,
      83,
    );
    expect(
      repaintIntervalFor(const Size(2560, 1440), duration).inMilliseconds,
      125,
    );
  });

  test('周期比间隔还短时，一个周期只出一帧', () {
    expect(
      repaintIntervalFor(
        const Size(800, 600),
        const Duration(milliseconds: 10),
      ).inMilliseconds,
      10,
    );
  });

  test('周期为 0 也不炸（至少 1ms）', () {
    expect(
      repaintIntervalFor(const Size(800, 600), Duration.zero).inMilliseconds,
      1,
    );
  });
}
