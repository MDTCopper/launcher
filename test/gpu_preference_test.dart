import 'dart:io';

import 'package:copper_launcher/util/gpu_preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 「使用高性能显卡」：Windows 走注册表（写进去 / 清掉要真的生效），
/// Linux 走环境变量（纯函数），其它平台不掺和
void main() {
  test('Windows：给 java.exe 写高性能首选项，关掉时清掉', () async {
    if (!Platform.isWindows) return;

    final fakeJava = File(
      p.join(Directory.systemTemp.path, 'copper-gpu-test.exe'),
    )..writeAsStringSync('stub');
    addTearDown(() async {
      // 用例自己收尾：把可能写进去的那项删掉，再删假 exe
      GpuPreference.applyToExecutable(
        executablePath: fakeJava.path,
        preferHighPerformance: false,
      );
      if (fakeJava.existsSync()) fakeJava.deleteSync();
    });

    GpuPreference.applyToExecutable(
      executablePath: fakeJava.path,
      preferHighPerformance: true,
    );
    expect(
      await _readRegistry(fakeJava.path),
      GpuPreference.highPerformanceValue,
      reason: '写进去的应该是系统自己那种值（GpuPreference=2;）',
    );

    GpuPreference.applyToExecutable(
      executablePath: fakeJava.path,
      preferHighPerformance: false,
    );
    expect(await _readRegistry(fakeJava.path), isNull, reason: '关掉要回到系统默认');
  });

  test('一致就不必写：注册表现值与目标状态比对', () {
    expect(
      GpuPreference.registryValueMatches(
        current: GpuPreference.highPerformanceValue,
        preferHighPerformance: true,
      ),
      isTrue,
    );
    expect(
      GpuPreference.registryValueMatches(
        current: null,
        preferHighPerformance: true,
      ),
      isFalse,
    );
    expect(
      GpuPreference.registryValueMatches(
        current: 'GpuPreference=1;',
        preferHighPerformance: false,
      ),
      isFalse,
      reason: '省电那项不是我们写的，关掉时也不该动它',
    );
    expect(
      GpuPreference.registryValueMatches(
        current: null,
        preferHighPerformance: false,
      ),
      isTrue,
    );
  });

  test('环境变量只在 Linux 且开着时给', () {
    final enabled = GpuPreference.launchEnvironment(
      preferHighPerformance: true,
    );
    final disabled = GpuPreference.launchEnvironment(
      preferHighPerformance: false,
    );

    expect(disabled, isEmpty);
    if (Platform.isLinux) {
      expect(enabled['DRI_PRIME'], '1');
      expect(enabled['__NV_PRIME_RENDER_OFFLOAD'], '1');
      expect(enabled['__GLX_VENDOR_LIBRARY_NAME'], 'nvidia');
    } else {
      expect(enabled, isEmpty, reason: 'Windows 走注册表，Android 走桥参数');
    }
  });
}

/// 用系统自带的 `reg query` 读回那一项，确认真的写进注册表了
/// （`reg` 要带根键，所以这里补 `HKCU\`）
Future<String?> _readRegistry(String executablePath) async {
  final result = await Process.run('reg', [
    'query',
    'HKCU\\${GpuPreference.registryKey}',
    '/v',
    executablePath,
  ]);
  if (result.exitCode != 0) return null;

  for (final line in '${result.stdout}'.split('\n')) {
    final marker = line.indexOf('REG_SZ');
    if (marker < 0) continue;
    return line.substring(marker + 'REG_SZ'.length).trim();
  }
  return null;
}
