import 'dart:io';

import 'package:copper_launcher/util/file_drag_out.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 桌面拖出这条路的 Dart 半：递给宿主通道的参数、以及没东西可拖时不碰通道
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late String jarPath;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('drag_out_test');
    jarPath = p.join(temp.path, 'test-mod.jar');
    File(jarPath).writeAsStringSync('jar');
  });

  tearDown(() => temp.deleteSync(recursive: true));

  test('把路径与手势位置递给宿主', () async {
    Map<Object?, Object?>? arguments;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(FileDragOut.channel, (call) async {
          expect(call.method, 'startDrag');
          arguments = call.arguments as Map<Object?, Object?>;
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(FileDragOut.channel, null),
    );

    final dropped = await FileDragOut.start([
      jarPath,
    ], globalPosition: const Offset(12, 34));

    expect(dropped, isTrue);
    expect(arguments!['paths'], [jarPath]);
    expect(arguments!['x'], 12);
    expect(arguments!['y'], 34);
    // 逻辑像素要乘上缩放才是物理像素，宿主那边只认倍率
    expect(arguments!['dpr'], greaterThan(0));
  }, skip: Platform.isWindows ? null : '只有 Windows 写了原生拖出');

  test('没有可拖的文件时不碰通道', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(FileDragOut.channel, (call) async {
          fail('不该发起拖拽：${call.method}');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(FileDragOut.channel, null),
    );

    final dropped = await FileDragOut.start([
      p.join(temp.path, 'gone.jar'),
    ], globalPosition: Offset.zero);

    expect(dropped, isFalse);
  }, skip: Platform.isWindows ? null : '只有 Windows 写了原生拖出');
}
