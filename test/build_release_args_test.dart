import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/build_release.dart';

void main() {
  group('build_release CLI 参数解析', () {
    test('--rebuild 与 --current 启用当前 build 号重构建且默认开启测试门禁', () {
      final rebuild = parseBuildArgs(['--rebuild'], printHelp: false)!;
      expect(rebuild.useCurrentVersion, isTrue);
      expect(rebuild.runChecks, isTrue);
      expect(rebuild.refreshBuildTime, isFalse);
      expect(rebuild.androidAbi, AndroidAbi.all);

      final current = parseBuildArgs([
        '--current',
        '--refresh-time',
        '--no-check',
        '--android-abi',
        'arm64',
        '--install-android',
        '--no-collect-android',
        '--device',
        'ABC123',
      ], printHelp: false)!;
      expect(current.useCurrentVersion, isTrue);
      expect(current.refreshBuildTime, isTrue);
      expect(current.runChecks, isFalse);
      expect(current.androidAbi, AndroidAbi.arm64);
      expect(current.installAndroid, isTrue);
      expect(current.collectAndroidDist, isFalse);
      expect(current.androidDevice, 'ABC123');
    });

    test('--android-abi 兼容简称与全称，非法值抛 ArgumentError', () {
      expect(
        parseBuildArgs(['--android-abi', 'arm64-v8a'], printHelp: false)!
            .androidAbi,
        AndroidAbi.arm64,
      );
      expect(
        parseBuildArgs(['--android-abi', 'armeabi-v7a'], printHelp: false)!
            .androidAbi,
        AndroidAbi.arm32,
      );
      expect(
        parseBuildArgs(['--android-abi', 'x86_64'], printHelp: false)!
            .androidAbi,
        AndroidAbi.x64,
      );
      expect(
        () => parseBuildArgs(['--android-abi', 'mips'], printHelp: false),
        throwsArgumentError,
      );
    });
  });

  group('Android 构建参数与 APK ABI 解析', () {
    test('buildArgumentsForTarget 按所选 ABI 拼接 --split-per-abi 与 --target-platform', () {
      expect(
        buildArgumentsForTarget(
          BuildTarget.android,
          BuildMode.release,
          androidAbi: AndroidAbi.all,
        ),
        ['build', 'apk', '--release', '--split-per-abi'],
      );
      expect(
        buildArgumentsForTarget(
          BuildTarget.android,
          BuildMode.release,
          androidAbi: AndroidAbi.arm64,
        ),
        [
          'build',
          'apk',
          '--release',
          '--split-per-abi',
          '--target-platform',
          'android-arm64',
        ],
      );
      expect(
        buildArgumentsForTarget(
          BuildTarget.windows,
          BuildMode.release,
          androidAbi: AndroidAbi.arm64,
        ),
        ['build', 'windows', '--release'],
      );
    });

    test('abiPartOfApk 兼容 release / profile / debug 拆包文件名与 universal 包', () {
      expect(abiPartOfApk(File('app-arm64-v8a-release.apk')), '-arm64-v8a');
      expect(abiPartOfApk(File('app-armeabi-v7a-profile.apk')), '-armeabi-v7a');
      expect(abiPartOfApk(File('app-x86_64-debug.apk')), '-x86_64');
      expect(abiPartOfApk(File('app-release.apk')), '');
    });

    test('AndroidAbi.fromDeviceAbi 正确映射设备 ABI', () {
      expect(AndroidAbi.fromDeviceAbi('arm64-v8a\n'), AndroidAbi.arm64);
      expect(AndroidAbi.fromDeviceAbi('armeabi-v7a'), AndroidAbi.arm32);
      expect(AndroidAbi.fromDeviceAbi('x86_64'), AndroidAbi.x64);
      expect(AndroidAbi.fromDeviceAbi('unknown'), isNull);
    });
  });
}
