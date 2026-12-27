import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// `android-wrapper`（ART 后端直跑 APK）的缓存路径与命令行参数组装
///
/// 严格遵循 `copper.wrapper.Wrapper` 参数约定：
/// - `buildWrapper` 只接受 `-G`、`-C`、可选 `-d`
/// - `launchWrapper` 只接受 `-G`、`-D`、`-C`、可选 `-d`
/// - 不透传 `bridge` 的 JVM 参数、`--gl3` 或 loader 参数
class WrapperLauncher {
  WrapperLauncher._();

  /// 判断游戏本体路径是否为 Android APK
  static bool isApkPath(String path) =>
      path.trim().toLowerCase().endsWith('.apk');

  /// 该实例独享的 wrapper 缓存目录（参数 `-C`）
  ///
  /// 必须位于应用内部私有存储（[AppPaths.bridgeRoot]）并按 `version.id` 严格隔离：
  /// 即使多个实例共用同一份 `.apk`，也不能共享 `-C`，否则 `getCacheDir()/mods` 会互相污染。
  static String cacheDirPathFor(Mindustry version) =>
      AppPaths.wrapperCacheDirPath(version.id);

  /// 统计该实例 wrapper 缓存目录的占用字节数；不存在返回 0
  static int cacheBytesFor(Mindustry version) {
    final dir = Directory(cacheDirPathFor(version));
    if (!dir.existsSync()) return 0;
    var total = 0;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is File) {
        try {
          total += entity.lengthSync();
        } catch (_) {}
      }
    }
    return total;
  }

  /// 清理该实例的 wrapper 运行缓存（删除实例或用户在版本设置里手动清理时调用）
  static Future<void> deleteCacheFor(Mindustry version) async {
    final cachePath = cacheDirPathFor(version);
    final dir = Directory(cachePath);
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
      addLog(
        .info,
        '清理版本 [${version.tag}] wrapper 缓存：$cachePath',
        tag: 'Wrapper',
      );
    } catch (error) {
      addLog(
        .warning,
        '清理版本 [${version.tag}] wrapper 缓存失败 $cachePath，${removeNewlines('$error')}',
        tag: 'Wrapper',
      );
    }
  }

  /// 组装 `AndroidCall.buildWrapper` 参数（阶段 1：后台构建/校验缓存）
  static List<String> buildArguments({
    required String apkPath,
    required String cacheDirPath,
    bool debug = false,
  }) => <String>[
    '-G',
    apkPath,
    '-C',
    cacheDirPath,
    if (debug) '-d',
  ];

  /// 组装 `AndroidCall.launchWrapper` 参数（阶段 2：启动游戏 Activity）
  static List<String> launchArguments({
    required String apkPath,
    required String dataPath,
    required String cacheDirPath,
    bool debug = false,
  }) => <String>[
    '-G',
    apkPath,
    '-D',
    dataPath,
    '-C',
    cacheDirPath,
    if (debug) '-d',
  ];

  /// `wrapper` 写出的运行日志路径（`<dataDir>/wrapper_log.txt`）
  static String wrapperLogPathIn(String dataDirPath) =>
      p.join(dataDirPath, 'wrapper_log.txt');
}

/// 单个版本的 ART 后端（`android-wrapper`）启动参数
///
/// 落盘到 `<版本 fold>/bridge/wrapper-params.json`：
/// - `debug`（bool?，null = 跟随全局）：是否附加 `-d` 输出调试日志
class WrapperLaunchParams {
  const WrapperLaunchParams({
    this.debugOverride,
    this.wrapperTagOverride,
  });

  static const String fileName = 'wrapper-params.json';

  static const WrapperLaunchParams defaults = WrapperLaunchParams();

  /// 三态覆盖值：null 表示跟随全局 `BridgeRuntimeOptions.androidWrapperDebug`
  final bool? debugOverride;

  /// 单版本 `android-wrapper` 标签覆盖：null 表示跟随全局 `BridgeRuntimeOptions.androidWrapperTag`
  final String? wrapperTagOverride;

  static String filePathFor(Mindustry version) =>
      p.join(BridgeLauncher.bridgeDirPathFor(version), fileName);

  static WrapperLaunchParams loadFor(Mindustry version, {bool? android}) {
    if (!(android ?? Platform.isAndroid)) return defaults;
    final file = File(filePathFor(version));
    if (!file.existsSync()) return defaults;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return defaults;
      final rawTag = decoded['wrapperTag'] is String
          ? (decoded['wrapperTag'] as String).trim()
          : '';
      return WrapperLaunchParams(
        debugOverride: decoded['debug'] is bool ? decoded['debug'] as bool : null,
        wrapperTagOverride: rawTag.isEmpty ? null : rawTag,
      );
    } catch (_) {
      return defaults;
    }
  }

  static Future<void> saveFor(
    Mindustry version, {
    bool? debug,
    String? wrapperTag,
  }) async {
    final file = File(filePathFor(version));
    final trimmedTag = wrapperTag?.trim() ?? '';
    if (debug == null && trimmedTag.isEmpty) {
      if (file.existsSync()) {
        await file.delete();
      }
      return;
    }
    await file.parent.create(recursive: true);
    final payload = <String, dynamic>{
      if (debug != null) 'debug': debug,
      if (trimmedTag.isNotEmpty) 'wrapperTag': trimmedTag,
    };
    await file.writeAsString(jsonEncode(payload));
  }

  bool resolveDebug({required bool globalDefault}) =>
      debugOverride ?? globalDefault;
}
