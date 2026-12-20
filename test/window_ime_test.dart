import 'package:copper_launcher/util/window_ime.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// `WindowIme` 的通道口径：detach / restore 各调一次，失败不抛
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    WindowIme.resetForTesting();
    WindowIme.debugIsWindowsOverride = true;
  });
  tearDown(WindowIme.resetForTesting);

  const channel = MethodChannel('io.github.copper.launcher/window_ime');

  test('detach 摘、restore 挂，并记下摘的是哪类窗口', () async {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      // 原生端报 int：1 焦点 / 2 视图 / 3 顶层
      return call.method == 'detach' ? 2 : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await WindowIme.detach(), isTrue);
    expect(WindowIme.lastTarget, 2);
    await WindowIme.restore();
    expect(calls, ['detach', 'restore']);
  });

  test('没有原生端时 detach 返回 false，不抛', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await WindowIme.detach(), isFalse);
    expect(WindowIme.lastTarget, 0);
    await WindowIme.restore();
  });

  test('旧原生端回 bool 也兼容', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'detach' ? true : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await WindowIme.detach(), isTrue);
    await WindowIme.restore();
  });
}
