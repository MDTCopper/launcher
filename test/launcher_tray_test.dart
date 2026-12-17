import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('状态栏宿主探测的输出解析', () {
    test('gdbus 的 `<true>` / `<false>`', () {
      expect(LauncherTray.parseTrayProbeOutput('(<true>,)\n'), isTrue);
      expect(LauncherTray.parseTrayProbeOutput('(<false>,)\n'), isFalse);
    });

    test('dbus-send 的 `boolean true` 与 busctl 的 `b true`', () {
      expect(
        LauncherTray.parseTrayProbeOutput(
          'method return time=1.2 sender=:1.0 -> destination=:1.2 '
          'serial=3 reply_serial=2\n   boolean true\n',
        ),
        isTrue,
      );
      expect(LauncherTray.parseTrayProbeOutput('b true\n'), isTrue);
      expect(LauncherTray.parseTrayProbeOutput('b false\n'), isFalse);
    });

    test('读不出结论（没有 watcher / 命令报错）返回 null', () {
      expect(LauncherTray.parseTrayProbeOutput(''), isNull);
      expect(
        LauncherTray.parseTrayProbeOutput(
          'Error: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown: '
          'The name org.kde.StatusNotifierWatcher was not provided',
        ),
        isNull,
      );
    });
  });
}
