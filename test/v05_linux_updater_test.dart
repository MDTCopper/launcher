import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LauncherUpdate Linux support', () {
    const assets = [
      LauncherAsset(
        name: 'CopperLauncher-v0.5.0-windows-x64-setup.exe',
        url: 'https://example.com/win-setup.exe',
      ),
      LauncherAsset(
        name: 'CopperLauncher-v0.5.0-linux-x64.tar.gz',
        url: 'https://example.com/linux.tar.gz',
      ),
      LauncherAsset(
        name: 'CopperLauncher-v0.5.0-linux-x64.AppImage',
        url: 'https://example.com/linux.AppImage',
      ),
    ];

    test('pickLinuxAsset matches preferred format and falls back cleanly', () {
      expect(
        LauncherUpdate.pickLinuxAsset(assets, preferAppImage: true)?.name,
        'CopperLauncher-v0.5.0-linux-x64.AppImage',
      );
      expect(
        LauncherUpdate.pickLinuxAsset(assets, preferAppImage: false)?.name,
        'CopperLauncher-v0.5.0-linux-x64.tar.gz',
      );
      expect(
        LauncherUpdate.pickLinuxAsset(
          [assets[1]],
          preferAppImage: true,
        )?.name,
        'CopperLauncher-v0.5.0-linux-x64.tar.gz',
      );
      expect(
        LauncherUpdate.pickLinuxAsset([assets[0]], preferAppImage: true),
        isNull,
      );
    });

    test('buildLinuxAppImageUpdateScript quotes paths and replaces safely', () {
      final script = LauncherUpdate.buildLinuxAppImageUpdateScript(
        newAppImagePath: "/tmp/copper's dir/new.AppImage",
        targetAppImagePath: '/home/user/Applications/Copper Launcher.AppImage',
        processId: 4321,
      );
      expect(script, contains('#!/bin/sh'));
      expect(script, contains('kill -0 4321'));
      expect(script, contains(r"NEW='/tmp/copper'\''s dir/new.AppImage'"));
      expect(
        script,
        contains("TARGET='/home/user/Applications/Copper Launcher.AppImage'"),
      );
      expect(script, contains('chmod +x "\$NEW"'));
      expect(script, contains('mv -f "\$NEW" "\$TARGET"'));
      expect(script, contains('nohup "\$TARGET"'));
    });

    test('buildLinuxTarballUpdateScript extracts tarball and relaunches exe', () {
      final script = LauncherUpdate.buildLinuxTarballUpdateScript(
        tarballPath: '/tmp/update.tar.gz',
        installDirPath: '/opt/copper launcher',
        exePath: '/opt/copper launcher/copper_launcher',
        processId: 99,
      );
      expect(script, contains('#!/bin/sh'));
      expect(script, contains('kill -0 99'));
      expect(
        script,
        contains('tar -xzf "\$TAR" --strip-components=1 -C "\$TARGET"'),
      );
      expect(script, contains('nohup "\$EXE"'));
    });
  });
}
