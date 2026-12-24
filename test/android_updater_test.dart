import 'dart:ffi' show Abi;

import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_filex/open_filex.dart';

void main() {
  group('LauncherUpdate Android support', () {
    const splitAssets = [
      LauncherAsset(
        name: 'copper-launcher-v0.5.0-windows-x64-setup.exe',
        url: 'https://example.com/win-setup.exe',
      ),
      LauncherAsset(
        name: 'copper-launcher-v0.5.0-android-arm64-v8a.apk',
        url: 'https://example.com/android-arm64.apk',
      ),
      LauncherAsset(
        name: 'copper-launcher-v0.5.0-android-armeabi-v7a.apk',
        url: 'https://example.com/android-arm32.apk',
      ),
      LauncherAsset(
        name: 'copper-launcher-v0.5.0-android-x86_64.apk',
        url: 'https://example.com/android-x64.apk',
      ),
    ];

    const universalAsset = LauncherAsset(
      name: 'copper-launcher-v0.5.0-android.apk',
      url: 'https://example.com/android-universal.apk',
    );

    test('androidAbiNameFor maps Android ABIs and ignores desktop ABIs', () {
      expect(LauncherUpdate.androidAbiNameFor(Abi.androidArm64), 'arm64-v8a');
      expect(LauncherUpdate.androidAbiNameFor(Abi.androidArm), 'armeabi-v7a');
      expect(LauncherUpdate.androidAbiNameFor(Abi.androidX64), 'x86_64');
      expect(LauncherUpdate.androidAbiNameFor(Abi.androidIA32), 'x86');
      expect(LauncherUpdate.androidAbiNameFor(Abi.windowsX64), isNull);
      expect(LauncherUpdate.androidAbiNameFor(Abi.linuxX64), isNull);
    });

    test('pickAndroidAsset selects exact ABI split APK when present', () {
      expect(
        LauncherUpdate.pickAndroidAsset(splitAssets, abi: 'arm64-v8a')?.name,
        'copper-launcher-v0.5.0-android-arm64-v8a.apk',
      );
      expect(
        LauncherUpdate.pickAndroidAsset(splitAssets, abi: 'armeabi-v7a')?.name,
        'copper-launcher-v0.5.0-android-armeabi-v7a.apk',
      );
      expect(
        LauncherUpdate.pickAndroidAsset(splitAssets, abi: 'x86_64')?.name,
        'copper-launcher-v0.5.0-android-x86_64.apk',
      );
    });

    test('pickAndroidAsset falls back to universal APK when ABI is missing', () {
      final mixed = [splitAssets.first, splitAssets[2], universalAsset];
      expect(
        LauncherUpdate.pickAndroidAsset(mixed, abi: 'arm64-v8a')?.name,
        'copper-launcher-v0.5.0-android.apk',
      );
    });

    test(
      'pickAndroidAsset returns null instead of incompatible ABI when no universal APK exists',
      () {
        final onlyArm32 = [splitAssets.first, splitAssets[2]];
        expect(
          LauncherUpdate.pickAndroidAsset(onlyArm32, abi: 'arm64-v8a'),
          isNull,
        );
        expect(
          LauncherUpdate.pickAndroidAsset([splitAssets.first], abi: 'arm64-v8a'),
          isNull,
        );
      },
    );

    test('installAndroidApk delegates to override hook cleanly', () async {
      String? receivedPath;
      LauncherUpdate.androidApkInstallerOverride = (path) async {
        receivedPath = path;
        return OpenResult(type: ResultType.done, message: 'ok');
      };
      addTearDown(() => LauncherUpdate.androidApkInstallerOverride = null);

      final result = await LauncherUpdate.installAndroidApk('/tmp/test.apk');
      expect(receivedPath, '/tmp/test.apk');
      expect(result.type, ResultType.done);
    });

    test('pickAndroidAsset with null ABI only falls back to universal APK', () {
      expect(
        LauncherUpdate.pickAndroidAsset(splitAssets, abi: null),
        isNull,
      );
      expect(
        LauncherUpdate.pickAndroidAsset([...splitAssets, universalAsset], abi: null)?.name,
        universalAsset.name,
      );
    });

    test('pickAndroidAsset matches ABI token boundaries accurately', () {
      const assets = [
        LauncherAsset(
          name: 'copper-launcher_v0.5.0_x86_64.apk',
          url: 'https://example.com/x86_64.apk',
        ),
        LauncherAsset(
          name: 'copper-launcher_v0.5.0_arm64-v8a.apk',
          url: 'https://example.com/arm64.apk',
        ),
      ];
      expect(
        LauncherUpdate.pickAndroidAsset(assets, abi: 'x86'),
        isNull,
      );
      expect(
        LauncherUpdate.pickAndroidAsset(assets, abi: 'arm64-v8a')?.name,
        'copper-launcher_v0.5.0_arm64-v8a.apk',
      );
    });

    test('sanitizeAssetFileName strips path traversal and rejects invalid names', () {
      expect(
        LauncherUpdate.sanitizeAssetFileName('../../evil/update.apk'),
        'update.apk',
      );
      expect(
        LauncherUpdate.sanitizeAssetFileName(r'..\nested\setup.exe'),
        'setup.exe',
      );
      expect(() => LauncherUpdate.sanitizeAssetFileName('..'), throwsArgumentError);
      expect(() => LauncherUpdate.sanitizeAssetFileName('.'), throwsArgumentError);
      expect(() => LauncherUpdate.sanitizeAssetFileName('   '), throwsArgumentError);
    });

    test('unknown app sources permission hooks delegate cleanly', () async {
      var opened = false;
      LauncherUpdate.canRequestAndroidPackageInstallsOverride = () async => false;
      LauncherUpdate.openAndroidUnknownAppSourcesOverride = () async {
        opened = true;
        return true;
      };
      addTearDown(() {
        LauncherUpdate.canRequestAndroidPackageInstallsOverride = null;
        LauncherUpdate.openAndroidUnknownAppSourcesOverride = null;
      });

      expect(await LauncherUpdate.canRequestAndroidPackageInstalls(), isFalse);
      expect(await LauncherUpdate.openAndroidUnknownAppSourcesSettings(), isTrue);
      expect(opened, isTrue);
    });
  });
}
