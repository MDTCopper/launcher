import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// `android-wrapper`（ART 直跑 APK）的缓存路径与命令行参数组装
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

  /// 清理该实例的 wrapper 运行缓存（删除实例时同步调用）
  static Future<void> deleteCacheFor(Mindustry version) async {
    final cachePath = cacheDirPathFor(version);
    final dir = Directory(cachePath);
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
      addLog(
        .info,
        '删除版本 [${version.tag}]：已清理 wrapper 缓存 $cachePath',
        tag: 'Wrapper',
      );
    } catch (error) {
      addLog(
        .warning,
        '删除版本 [${version.tag}]：清理 wrapper 缓存失败 $cachePath，${removeNewlines('$error')}',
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
