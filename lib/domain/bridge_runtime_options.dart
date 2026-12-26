import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// `android-bridge` 的 OpenGL ES 渲染请求模式（对齐 `BridgeOptions.GLMode`）
enum BridgeGlMode {
  /// 默认不传 `--gl3`/`--gl2`，由桥按设备支持自动选最高版本
  auto,

  /// 显式传 `--gl3` 请求 OpenGL ES 3
  gl3,

  /// 显式传 `--gl2` 请求 OpenGL ES 2（需要 ES3 的分支会拒绝）
  gl2;

  static BridgeGlMode? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'auto':
        return BridgeGlMode.auto;
      case 'gl3':
      case '3':
        return BridgeGlMode.gl3;
      case 'gl2':
      case '2':
        return BridgeGlMode.gl2;
      default:
        return null;
    }
  }
}

/// `android-bridge` 的日志级别（对齐 `-d` / `--verbose`）
enum BridgeLogLevel {
  /// 默认（INFO）
  normal,

  /// `-d` / `--debug`：桥与游戏同时开启调试日志
  debug,

  /// `--verbose`：桥详细日志（同时游戏开启 debug）
  verbose;

  static BridgeLogLevel? tryParse(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'normal':
      case 'info':
        return BridgeLogLevel.normal;
      case 'debug':
      case 'd':
        return BridgeLogLevel.debug;
      case 'verbose':
        return BridgeLogLevel.verbose;
      default:
        return null;
    }
  }
}

/// 移动端运行环境的用户选择：哪些版本钉住、哪些跟随最新，以及 ART / JVM 后端全局选项
///
/// 落盘在 `<bridgeRoot>/runtime.json`（与运行环境文件放一起，不污染跨平台 `config.json`）。
/// 所有版本字段都可空：null 表示「跟随最新 / 按默认」，非空表示钉到具体版本。
class BridgeRuntimeOptions {
  BridgeRuntimeOptions({
    this.jreVersion,
    this.bridgeTag,
    this.copperLoaderVersion,
    this.copperLoaderVanillaMode = false,
    this.androidWrapperTag,
    this.bridgeGlMode = BridgeGlMode.auto,
    this.bridgeAngle = false,
    this.bridgeAnglePath = '',
    this.bridgeNoJvmArgs = false,
    this.bridgeLogLevel = BridgeLogLevel.normal,
    this.bridgeLogcat = false,
    this.bridgeExtraArgs = '',
    this.androidWrapperDebug = false,
  });

  /// Java 主版本号（`17` / `25` 等）；null = 跟随最新
  String? jreVersion;

  /// `android-bridge` 的 release tag（`snapshot` 等）；null = 跟随最新
  String? bridgeTag;

  /// 全局默认 Copper Loader 版本；null = 跟随最新
  String? copperLoaderVersion;

  /// 全局默认是否启用 Copper Loader 原版模式（`--vanilla`）
  bool copperLoaderVanillaMode;

  /// `android-wrapper`（ART 后端直跑 .apk）的 release tag；null = 跟随最新
  String? androidWrapperTag;

  /// JVM 后端默认 OpenGL ES 渲染模式（默认 `auto`，由桥按设备自动选择）
  BridgeGlMode bridgeGlMode;

  /// JVM 后端是否启用系统 ANGLE 渲染层（`--angle`）
  bool bridgeAngle;

  /// JVM 后端自定义 ANGLE 库目录（`--angle-path <path>`，非空时自动启用 ANGLE）
  String bridgeAnglePath;

  /// JVM 后端是否禁用桥内置的 JVM 调优参数（`--no-jvm-args`）
  bool bridgeNoJvmArgs;

  /// JVM 后端默认日志级别（`normal` / `debug` (`-d`) / `verbose` (`--verbose`)）
  BridgeLogLevel bridgeLogLevel;

  /// JVM 后端默认是否同步输出到 Android logcat（`--logcat`，对齐桥默认关闭）
  bool bridgeLogcat;

  /// JVM 后端全局附加桥参数（追加在桥选项末尾、`--` 之前）
  String bridgeExtraArgs;

  /// ART 后端（android-wrapper）默认是否开启调试日志（`-d`）
  bool androidWrapperDebug;

  static String filePath({String? bridgeDirPath}) =>
      p.join(bridgeDirPath ?? AppPaths.bridgeRoot, 'runtime.json');

  static BridgeRuntimeOptions load({String? bridgeDirPath}) {
    final file = File(filePath(bridgeDirPath: bridgeDirPath));
    if (!file.existsSync()) return BridgeRuntimeOptions();
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return BridgeRuntimeOptions();
      String? readString(String key) {
        final value = decoded[key];
        if (value is! String) return null;
        final trimmed = value.trim();
        return trimmed.isEmpty ? null : trimmed;
      }

      BridgeGlMode readGlMode() {
        final parsed = BridgeGlMode.tryParse(decoded['bridgeGlMode']);
        if (parsed != null) return parsed;
        if (decoded['bridgeGl3'] is bool) {
          return (decoded['bridgeGl3'] as bool)
              ? BridgeGlMode.gl3
              : BridgeGlMode.gl2;
        }
        return BridgeGlMode.auto;
      }

      return BridgeRuntimeOptions(
        jreVersion: readString('jreVersion'),
        bridgeTag: readString('bridgeTag'),
        copperLoaderVersion: readString('copperLoaderVersion'),
        copperLoaderVanillaMode: decoded['copperLoaderVanillaMode'] is bool
            ? decoded['copperLoaderVanillaMode'] as bool
            : false,
        androidWrapperTag: readString('androidWrapperTag'),
        bridgeGlMode: readGlMode(),
        bridgeAngle: decoded['bridgeAngle'] is bool
            ? decoded['bridgeAngle'] as bool
            : false,
        bridgeAnglePath: decoded['bridgeAnglePath'] is String
            ? (decoded['bridgeAnglePath'] as String).trim()
            : '',
        bridgeNoJvmArgs: decoded['bridgeNoJvmArgs'] is bool
            ? decoded['bridgeNoJvmArgs'] as bool
            : false,
        bridgeLogLevel:
            BridgeLogLevel.tryParse(decoded['bridgeLogLevel']) ??
            BridgeLogLevel.normal,
        bridgeLogcat: decoded['bridgeLogcat'] is bool
            ? decoded['bridgeLogcat'] as bool
            : false,
        bridgeExtraArgs: decoded['bridgeExtraArgs'] is String
            ? (decoded['bridgeExtraArgs'] as String).trim()
            : '',
        androidWrapperDebug: decoded['androidWrapperDebug'] is bool
            ? decoded['androidWrapperDebug'] as bool
            : false,
      );
    } catch (e) {
      addLog(.warning, '读取移动端运行环境配置失败，按默认处理：$e', tag: 'Bridge');
      return BridgeRuntimeOptions();
    }
  }

  Future<void> save({String? bridgeDirPath}) async {
    final file = File(filePath(bridgeDirPath: bridgeDirPath));
    await file.parent.create(recursive: true);
    final payload = <String, Object>{
      if (jreVersion != null && jreVersion!.trim().isNotEmpty)
        'jreVersion': jreVersion!.trim(),
      if (bridgeTag != null && bridgeTag!.trim().isNotEmpty)
        'bridgeTag': bridgeTag!.trim(),
      if (copperLoaderVersion != null && copperLoaderVersion!.trim().isNotEmpty)
        'copperLoaderVersion': copperLoaderVersion!.trim(),
      if (copperLoaderVanillaMode) 'copperLoaderVanillaMode': true,
      if (androidWrapperTag != null && androidWrapperTag!.trim().isNotEmpty)
        'androidWrapperTag': androidWrapperTag!.trim(),
      if (bridgeGlMode != BridgeGlMode.auto)
        'bridgeGlMode': bridgeGlMode.name,
      if (bridgeAngle) 'bridgeAngle': true,
      if (bridgeAnglePath.trim().isNotEmpty)
        'bridgeAnglePath': bridgeAnglePath.trim(),
      if (bridgeNoJvmArgs) 'bridgeNoJvmArgs': true,
      if (bridgeLogLevel != BridgeLogLevel.normal)
        'bridgeLogLevel': bridgeLogLevel.name,
      if (bridgeLogcat) 'bridgeLogcat': true,
      if (bridgeExtraArgs.trim().isNotEmpty)
        'bridgeExtraArgs': bridgeExtraArgs.trim(),
      if (androidWrapperDebug) 'androidWrapperDebug': true,
    };
    await file.writeAsString(jsonEncode(payload));
  }
}
