// 当前 build 号重构建脚本（可选构建项）
//
// 沿用 lib/core/app_constant.dart 中现有的版本号与 appBuildNumber 直接重构建：
//   - 不递增 build number，默认不改动 app_constant.dart / pubspec.yaml
//   - 交互式按需勾选构建目标、构建模式、Android ABI、ADB 覆盖安装、测试门禁、桌面打包等
//   - 也支持全参数免交互（--yes）
//
// 用法：
//   dart tool/rebuild_current.dart
//   dart tool/rebuild_current.dart --platform android --android-abi arm64 --install-android --yes
//   dart tool/rebuild_current.dart --platform windows --package zip --yes
//   dart tool/rebuild_current.dart --platform windows,android --no-check --yes
import 'dart:io';

import 'build_release.dart';

/// 记录命令行里显式传入了哪些可选开关，避免交互模式重复提问
class _ExplicitFlags {
  bool androidAbi = false;
  bool check = false;
  bool refreshTime = false;
}

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    _printHelp();
    return;
  }

  final explicit = _scanExplicitFlags(args);
  final options = parseBuildArgs(['--rebuild', ...args], printHelp: false);
  if (options == null) {
    _printHelp();
    return;
  }

  final current = readCurrentVersion();
  stdout.writeln(
    '当前版本：${current.displayVersion}（build ${current.buildNumber}，${current.buildTime}）',
  );
  stdout.writeln('重构建模式：沿用当前版本号与 build 号（不递增）\n');

  final targets = options.targets ?? askBuildTargets();
  options.targets = targets;

  final mode =
      options.mode ??
      askBuildChoice(
        question: '构建模式',
        values: BuildMode.values,
        defaultValue: BuildMode.release,
        labelOf: (mode) => mode.label,
      );
  options.mode = mode;

  final hasAndroid = targets.contains(BuildTarget.android);
  final packagableTargets = [
    for (final target in targets)
      if (target.packageFormats.isNotEmpty) target,
  ];

  // Android 可选项：ABI 范围、是否归拢进 build/dist、是否直接 ADB 覆盖安装
  if (hasAndroid) {
    final device = await detectConnectedAndroidDevice(
      preferredSerial: options.androidDevice,
    );
    if (device != null) {
      stdout.writeln('检测到在线 Android 设备：${device.display}');
    }

    if (!explicit.androidAbi && !options.skipConfirm) {
      final defaultAbi = device?.androidAbi ?? AndroidAbi.arm64;
      options.androidAbi = askBuildChoice(
        question: 'Android 构建 ABI',
        values: AndroidAbi.values,
        defaultValue: defaultAbi,
        labelOf: (abi) => abi.label,
      );
    }

    if (mode != BuildMode.debug &&
        options.collectAndroidDist == null &&
        !options.skipConfirm) {
      options.collectAndroidDist = askBuildYesNo(
        '是否将 APK 归拢改名进 build/dist',
        defaultValue: true,
      );
    }

    if (options.installAndroid == null && !options.skipConfirm) {
      if (device != null) {
        options.installAndroid = askBuildYesNo(
          '构建完成后直接通过 ADB 覆盖安装到 ${device.model}',
          defaultValue: true,
        );
      } else {
        options.installAndroid = false;
      }
    }
  }

  // 桌面端可选项：打包格式（重构建默认不打包，需要时再选）
  if (mode != BuildMode.debug &&
      packagableTargets.isNotEmpty &&
      options.packageFormat == null &&
      !options.skipConfirm) {
    final supportedFormats = <PackageFormat>[
      PackageFormat.none,
      for (final target in packagableTargets) ...target.packageFormats,
    ];
    options.packageFormat = askBuildChoice(
      question: '桌面端打包方式',
      values: supportedFormats,
      defaultValue: PackageFormat.none,
      labelOf: (format) => format.label,
    );
  }

  // 通用可选项：测试门禁、是否刷新构建时间、是否打开产物目录
  if (!explicit.check && !options.skipConfirm) {
    options.runChecks = askBuildYesNo(
      '构建前运行 flutter test 质量门禁',
      defaultValue: true,
    );
  }

  if (mode != BuildMode.debug && !explicit.refreshTime && !options.skipConfirm) {
    options.refreshBuildTime = askBuildYesNo(
      '是否刷新 app_constant.dart 中的构建时间（不改版本号与 build 号）',
      defaultValue: false,
    );
  }

  if (options.openFolder == null && !options.skipConfirm) {
    options.openFolder = askBuildYesNo('构建完成后打开产物目录', defaultValue: false);
  }

  await runBuildRelease(options);
}

_ExplicitFlags _scanExplicitFlags(List<String> args) {
  final flags = _ExplicitFlags();
  for (final arg in args) {
    switch (arg) {
      case '--android-abi':
        flags.androidAbi = true;
      case '--check':
      case '--no-check':
        flags.check = true;
      case '--refresh-time':
        flags.refreshTime = true;
    }
  }
  return flags;
}

void _printHelp() {
  stdout.writeln(
    '用法：dart tool/rebuild_current.dart [选项]\n'
    '沿用当前版本号与 appBuildNumber 重构建，不递增 build 号、默认不修改版本文件。\n'
    '\n可选构建项：\n'
    '  --platform <windows,android,linux,macos>  构建目标，可多选、逗号分隔（认首字母 w/a/l/m）\n'
    '  --mode <release|debug|profile>            构建模式（默认 release，认首字母 r/d/p）\n'
    '  --android-abi <all|arm64|arm32|x64>       Android 拆包 ABI（交互模式连手机默认推荐设备 ABI）\n'
    '  --collect-android / --no-collect-android  是否归拢 APK 到 build/dist（默认开启）\n'
    '  --install-android / --no-install-android  构建后通过 adb install -r 覆盖安装到已连手机\n'
    '  --device <serial>                         指定 ADB 设备序列号\n'
    '  --package <none|zip|setup|both|tarball|appimage|dmg>  桌面端打包方式（默认 none）\n'
    '  --no-package                              不打包\n'
    '  --check / --no-check                      构建前是否跑 flutter test 质量门禁（默认开启）\n'
    '  --refresh-time                            仅刷新 appBuildTime 构建时间（默认不改动源码）\n'
    '  --open-folder / --no-open-folder          构建完是否打开产物文件夹\n'
    '  --yes                                     免交互直接按传入参数与默认值执行\n'
    '\n示例：\n'
    '  dart tool/rebuild_current.dart\n'
    '  dart tool/rebuild_current.dart --platform android --android-abi arm64 --install-android --yes\n'
    '  dart tool/rebuild_current.dart --platform windows --package zip --yes',
  );
}
