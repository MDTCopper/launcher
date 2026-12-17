import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

/// 手机上已安装的独立版 Mindustry 包信息
class AndroidInstalledMindustry {
  const AndroidInstalledMindustry({
    required this.packageName,
    required this.dataDir,
    this.versionName,
    this.versionCode,
  });

  final String packageName;
  final String dataDir;
  final String? versionName;
  final int? versionCode;
}

/// Android 手机版 Mindustry 存档探测、授权与版本识别
class AndroidLocalGameImport {
  AndroidLocalGameImport._();

  static const MethodChannel _channel = MethodChannel(
    'io.github.copper.launcher/android_local_game',
  );

  static const List<String> defaultDataDirs = [
    '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
    '/storage/emulated/0/Android/data/io.anuke.mindustry.be/files',
  ];

  /// 通过原生 PackageManager 读取手机上已安装的独立版 Mindustry
  static Future<AndroidInstalledMindustry?> detectInstalled() async {
    if (!Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getInstalledMindustryInfo',
      );
      if (raw == null) return null;
      final pkg = raw['packageName'] as String?;
      final dataDir = raw['dataDir'] as String?;
      if (pkg == null || pkg.isEmpty || dataDir == null || dataDir.isEmpty) {
        return null;
      }
      return AndroidInstalledMindustry(
        packageName: pkg,
        dataDir: dataDir,
        versionName: raw['versionName'] as String?,
        versionCode: (raw['versionCode'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 探测当前进程可直接枚举读取的手机版 Mindustry 数据目录
  static String? probeReadableDataDir({String? preferredPath}) {
    final candidates = <String>[
      if (preferredPath != null && preferredPath.trim().isNotEmpty)
        preferredPath.trim(),
      ...defaultDataDirs,
    ];
    final seen = <String>{};
    for (final candidate in candidates) {
      if (!seen.add(candidate)) continue;
      try {
        final dir = Directory(candidate);
        if (!dir.existsSync()) continue;
        // 真正枚举一次目录，确认未被 Android 11+ 分区存储拦截
        dir.listSync(followLinks: false);
        return candidate;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// 引导用户授予存储访问权限（优先所有文件访问，低版本回落传统存储权限）
  static Future<bool> requestStorageAuthorization() async {
    if (!Platform.isAndroid) return false;
    var granted = await Permission.manageExternalStorage.isGranted;
    if (!granted) {
      granted =
          await Permission.manageExternalStorage.request() ==
          PermissionStatus.granted;
    }
    if (granted) return true;
    return await Permission.storage.isGranted ||
        await Permission.storage.request() == PermissionStatus.granted;
  }

  /// 依次从已安装 APK 版本名、存档目录崩溃日志推断官方发布版本号（如 `v146` / `v154.3`）
  static String? resolveVersionTag({
    AndroidInstalledMindustry? installed,
    String? sourceDataPath,
  }) {
    final fromPkg = parseMindustryVersionTag(installed?.versionName ?? '');
    if (fromPkg != null) return fromPkg;

    if (sourceDataPath != null && sourceDataPath.isNotEmpty) {
      final fromCrash = _parseVersionFromCrashes(sourceDataPath);
      if (fromCrash != null) return fromCrash;
    }
    return null;
  }

  /// 解析 Mindustry 版本字符串为 GitHub / 清单可匹配的发布号（如 `v146`、`v146.1`）
  ///
  /// 兼容格式：
  /// - `8-official-146` / `7-official-146.1`
  /// - `v146` / `v154.3` / `146` / `146.1`
  /// - `build 146.1` / `release build 146`
  static String? parseMindustryVersionTag(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;

    // 1. Android APK 常见格式：`8-official-146` / `7-official-146.1` / `8-be-26000`
    final hyphenMatch = RegExp(
      r'(?:official|release|be)[-_ ]+v?(\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (hyphenMatch != null) {
      return 'v${hyphenMatch.group(1)}';
    }

    // 2. `build 146.1` / `v146.1`
    final buildMatch = RegExp(
      r'(?:build\s+|v)(\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (buildMatch != null) {
      return 'v${buildMatch.group(1)}';
    }

    // 3. 纯数字版本号（例如 `146` 或 `146.1`）
    final plainMatch = RegExp(r'^(\d+(?:\.\d+)?)$').firstMatch(text);
    if (plainMatch != null) {
      return 'v${plainMatch.group(1)}';
    }

    return null;
  }

  /// 在默认版本目录中生成不重复的 tag（如 `v146` 已存在则顺延 `v146 (2)`）
  static String uniqueTagFor(String baseTag) {
    final clean = baseTag.trim();
    final existing = <String>{
      for (final fold in config.versionOptions.versionFolds)
        for (final v in fold.versions) v.tag.toLowerCase(),
    };
    if (!existing.contains(clean.toLowerCase())) return clean;
    for (var i = 2; i < 100; i++) {
      final candidate = '$clean ($i)';
      if (!existing.contains(candidate.toLowerCase())) return candidate;
    }
    return '$clean (${DateTime.now().millisecondsSinceEpoch})';
  }

  static String? _parseVersionFromCrashes(String dataDir) {
    try {
      final crashesDir = Directory(p.join(dataDir, 'crashes'));
      if (!crashesDir.existsSync()) return null;
      final files = crashesDir
          .listSync(followLinks: false)
          .whereType<File>()
          .toList();
      if (files.isEmpty) return null;
      files.sort((a, b) {
        try {
          return b.lastModifiedSync().compareTo(a.lastModifiedSync());
        } catch (_) {
          return 0;
        }
      });
      for (final file in files.take(3)) {
        final content = file.readAsStringSync();
        final match = RegExp(
          r'Version:\s*([^\r\n]+)',
          caseSensitive: false,
        ).firstMatch(content);
        if (match != null) {
          final parsed = parseMindustryVersionTag(match.group(1) ?? '');
          if (parsed != null) return parsed;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
