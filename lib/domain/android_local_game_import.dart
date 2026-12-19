import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

/// 手机上已安装的独立版 / 第三方 Mindustry 客户端包信息
class AndroidInstalledMindustry {
  const AndroidInstalledMindustry({
    required this.packageName,
    required this.dataDir,
    this.appName,
    this.versionName,
    this.versionCode,
    this.apkPath,
    this.isSplitApk = false,
    this.sdkInt,
  });

  final String packageName;
  final String dataDir;
  final String? appName;
  final String? versionName;
  final int? versionCode;

  /// 已安装应用的 APK 路径（`publicSourceDir` / `sourceDir`）
  final String? apkPath;

  /// 是否为 Play Store / AAB Split APK（分包时单抽 base.apk 可能缺失原生 .so）
  final bool isSplitApk;

  /// Android API 等级（例如 Android 11 = 30，Android 13 = 33）
  final int? sdkInt;

  /// Android 11+ (API 30+) 内核层封禁第三方应用直接访问其他应用的 `Android/data`
  bool get hasScopedAndroidDataRestriction => (sdkInt ?? 30) >= 30;

  /// 能否直接抽取单体 APK 交给 `android-wrapper` 运行
  bool get canImportApk =>
      apkPath != null && apkPath!.trim().isNotEmpty && !isSplitApk;

  /// 展示名（优先应用标签，回退包名）
  String get displayLabel =>
      (appName != null && appName!.trim().isNotEmpty) ? appName!.trim() : packageName;

  /// 导入为本地实例时的默认 tag
  String get defaultImportTag {
    final parsed = versionName == null
        ? null
        : AndroidLocalGameImport.parseMindustryVersionTag(versionName!);
    if (packageName == 'io.anuke.mindustry' && parsed != null) return parsed;
    if (packageName == 'io.anuke.mindustry.be' && parsed != null) {
      return '$parsed BE';
    }
    final ver = (versionName ?? '').trim();
    if (ver.isNotEmpty && !displayLabel.contains(ver)) {
      return '$displayLabel $ver';
    }
    return displayLabel;
  }

  static AndroidInstalledMindustry? fromMap(Map<Object?, Object?>? raw) {
    if (raw == null) return null;
    final pkg = raw['packageName'] as String?;
    final dataDir = raw['dataDir'] as String?;
    if (pkg == null || pkg.isEmpty || dataDir == null || dataDir.isEmpty) {
      return null;
    }
    return AndroidInstalledMindustry(
      packageName: pkg,
      dataDir: dataDir,
      appName: raw['appName'] as String?,
      versionName: raw['versionName'] as String?,
      versionCode: (raw['versionCode'] as num?)?.toInt(),
      apkPath: raw['apkPath'] as String?,
      isSplitApk: raw['isSplitApk'] == true,
      sdkInt: (raw['sdkInt'] as num?)?.toInt(),
    );
  }
}

/// Android 手机版 Mindustry 存档探测、授权、压缩包解包与版本识别
class AndroidLocalGameImport {
  AndroidLocalGameImport._();

  static const MethodChannel _channel = MethodChannel(
    'io.github.copper.launcher/android_local_game',
  );

  static const List<String> defaultDataDirs = [
    '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
    '/storage/emulated/0/Android/data/io.anuke.mindustry.be/files',
  ];

  static const Set<String> _dataRootMarkers = {
    'saves',
    'maps',
    'schematics',
    'mods',
    'copper',
    'crashes',
    'settings.bin',
  };

  /// 通过原生 PackageManager 读取手机上已安装的独立版 Mindustry
  static Future<AndroidInstalledMindustry?> detectInstalled() async {
    if (!Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getInstalledMindustryInfo',
      );
      return AndroidInstalledMindustry.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 列出手机上已安装的 Mindustry / 第三方魔改端（如 MindustryX / X 端）
  static Future<List<AndroidInstalledMindustry>> listInstalledApps({
    bool includeAllUserApps = false,
  }) async {
    if (!Platform.isAndroid) return const [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'listInstalledMindustryApps',
        <String, dynamic>{'includeAllUserApps': includeAllUserApps},
      );
      if (raw == null) return const [];
      return [
        for (final item in raw)
          if (item is Map<Object?, Object?>)
            ?AndroidInstalledMindustry.fromMap(item),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  /// 通过原生层把已安装应用的 APK 复制到目标路径（后台线程执行，不阻塞 UI）
  static Future<String?> extractInstalledApk({
    required String packageName,
    required String destPath,
  }) async {
    if (!Platform.isAndroid) return null;
    try {
      final path = await _channel.invokeMethod<String>(
        'extractInstalledApk',
        <String, dynamic>{'packageName': packageName, 'destPath': destPath},
      );
      if (path == null || path.trim().isEmpty) return null;
      return path.trim();
    } on MissingPluginException {
      return null;
    }
  }

  /// 抽取手机已安装应用的 APK 并直接收进本体库（`AppPaths.wrapperApks`），同时自动清理临时目录
  ///
  /// 供「版本类型转换（JAR → APK）」与「云存档按 APK 拉取」复用，避免临时 APK 残留。
  static Future<String?> extractInstalledApkToLibrary(
    AndroidInstalledMindustry app, {
    Future<String?> Function(String packageName, String destPath)? extractor,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp(
      'copper_apk_extract_',
    );
    try {
      final tempApkPath = p.join(tempDir.path, '${app.packageName}.apk');
      final extractedPath = extractor != null
          ? await extractor(app.packageName, tempApkPath)
          : await extractInstalledApk(
              packageName: app.packageName,
              destPath: tempApkPath,
            );
      if (extractedPath == null || !File(extractedPath).existsSync()) {
        return null;
      }
      var identity = app.packageName;
      try {
        final reader = await FileReader.fromPath(extractedPath);
        final meta = reader.mindustry;
        if (meta != null && meta.build.trim().isNotEmpty) {
          final isBe =
              meta.type == 'bleeding-edge' ||
              app.packageName == 'io.anuke.mindustry.be';
          identity = isBe
              ? 'Build ${meta.build.trim()}'
              : 'v${meta.build.trim()}';
        }
      } catch (_) {}
      return await MindustryBody.importIntoLibrary(
        File(extractedPath),
        identity: identity,
      );
    } finally {
      await cleanupStagingDir(tempDir.path);
    }
  }

  /// 直接抽取手机上已安装的 APK 并创建独立的 `android-wrapper` 隔离版本
  ///
  /// 流程：原生拷贝 `publicSourceDir` 到临时文件 → 解析元数据（兼容无 `version.properties` 的第三方客户端）
  /// → 收进应用内部 `AppPaths.wrapperApks` → 建隔离版本记录并保存配置。
  static Future<Mindustry?> importInstalledApkAsVersion({
    required AndroidInstalledMindustry app,
    VersionFold? targetFold,
    String? tag,
    Future<String?> Function(String packageName, String destPath)? extractor,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp(
      'copper_apk_extract_',
    );
    try {
      final tempApkPath = p.join(tempDir.path, '${app.packageName}.apk');
      final extractedPath = extractor != null
          ? await extractor(app.packageName, tempApkPath)
          : await extractInstalledApk(
              packageName: app.packageName,
              destPath: tempApkPath,
            );
      if (extractedPath == null || !File(extractedPath).existsSync()) {
        return null;
      }

      final reader = await FileReader.fromPath(extractedPath);
      final meta = reader.mindustry;
      final isBe =
          meta?.type == 'bleeding-edge' ||
          app.packageName == 'io.anuke.mindustry.be';
      final hasBuild = meta != null && meta.build.trim().isNotEmpty;
      final parsedRelease = hasBuild
          ? (isBe ? meta.build.trim() : 'v${meta.build.trim()}')
          : (parseMindustryVersionTag(app.versionName ?? '') ?? 'apk');
      final bodyIdentity = hasBuild
          ? (isBe ? 'Build ${meta.build.trim()}' : 'v${meta.build.trim()}')
          : app.packageName;

      final storedApkAbs = await MindustryBody.importIntoLibrary(
        File(extractedPath),
        identity: bodyIdentity,
      );
      if (storedApkAbs == null) return null;

      final fold = targetFold ?? defaultVersionFold();
      final finalTag = uniqueTagFor(
        (tag != null && tag.trim().isNotEmpty) ? tag.trim() : app.defaultImportTag,
      );
      final version = Mindustry(
        id: const Uuid().v4(),
        launcher: LauncherType.mindustry,
        tag: finalTag,
        jarPath: AppPaths.toStoredPath(storedApkAbs),
        isBe: isBe,
        path: fold.path,
        release: parsedRelease,
        versionNumber: int.tryParse(meta?.version.trim() ?? ''),
        addTime: DateTime.now(),
        isolation: true,
      );
      fold.versions.add(version);
      config.save();
      addLog(
        .info,
        '直接导入已安装 APK [${version.tag}]（${app.packageName}）→ $storedApkAbs',
        tag: 'Wrapper',
      );
      return version;
    } finally {
      await cleanupStagingDir(tempDir.path);
    }
  }

  /// 通过原生 SAF (`ACTION_OPEN_DOCUMENT_TREE` + `EXTRA_INITIAL_URI`) 直达
  /// `Android/data/<pkg>/files` 授权并复制到可读缓存暂存目录。
  ///
  /// 返回暂存目录路径（导入完成后应调用 [cleanupStagingDir] 清理）；用户取消返回 null。
  static Future<String?> pickDataDirViaSaf({String? packageName}) async {
    if (!Platform.isAndroid) return null;
    try {
      final stagedPath = await _channel.invokeMethod<String>(
        'pickDataDirViaSaf',
        <String, dynamic>{
          if (packageName != null && packageName.trim().isNotEmpty)
            'packageName': packageName.trim(),
        },
      );
      if (stagedPath == null || stagedPath.trim().isEmpty) return null;
      return stagedPath.trim();
    } on MissingPluginException {
      return null;
    }
  }

  /// 将 Mindustry 游戏内「设置 → 游戏数据 → 导出数据」生成的 `.zip` 存档压缩包
  /// 解压到临时暂存目录，供后续统一导入（导入完成后应调用 [cleanupStagingDir] 清理）。
  static Future<String> extractExportedZipToStaging(String zipPath) async {
    final stagingDir = await Directory.systemTemp.createTemp(
      'copper_android_import_',
    );
    try {
      await extractArchive(zipPath, stagingDir.path);
      return stagingDir.path;
    } catch (_) {
      await cleanupStagingDir(stagingDir.path);
      rethrow;
    }
  }

  /// 从 SAF 复制目录或 `.zip` 解压目录中定位真正的 Mindustry 数据根
  /// （包含 `saves` / `maps` / `schematics` / `mods` / `settings.bin` 等）。
  ///
  /// 兼容三种常见结构：
  /// 1. 根目录直接包含 `saves/` 等；
  /// 2. 根目录内有 `files/` 子目录（例如用户授权了 `Android/data/<pkg>`）；
  /// 3. 压缩包外多包了一层单个子文件夹（最多向下探两层）。
  static String resolveMindustryDataRoot(String rootDirPath) {
    final root = Directory(rootDirPath);
    if (!root.existsSync()) return rootDirPath;
    if (_looksLikeMindustryDataRoot(root)) return root.path;

    // 常见情况：授权到了 Android/data/<pkg>，真正数据在 files/ 下
    final filesSub = Directory(p.join(root.path, 'files'));
    if (filesSub.existsSync() && _looksLikeMindustryDataRoot(filesSub)) {
      return filesSub.path;
    }

    // 压缩包多包了一层（或两层）目录
    var current = root;
    for (var depth = 0; depth < 2; depth++) {
      final subDirs = _listImmediateSubDirs(current);
      if (subDirs.length != 1) break;
      current = subDirs.first;
      if (_looksLikeMindustryDataRoot(current)) return current.path;
      final nestedFiles = Directory(p.join(current.path, 'files'));
      if (nestedFiles.existsSync() &&
          _looksLikeMindustryDataRoot(nestedFiles)) {
        return nestedFiles.path;
      }
    }

    return rootDirPath;
  }

  /// 清理 SAF 复制或压缩包解压产生的临时暂存目录
  static Future<void> cleanupStagingDir(String? stagingPath) async {
    if (stagingPath == null || stagingPath.trim().isEmpty) return;
    try {
      final dir = Directory(stagingPath);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      // 缓存清理失败不影响主流程
    }
  }

  static bool _looksLikeMindustryDataRoot(Directory dir) {
    try {
      for (final entity in dir.listSync(followLinks: false)) {
        final name = p.basename(entity.path).toLowerCase();
        if (_dataRootMarkers.contains(name)) return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static List<Directory> _listImmediateSubDirs(Directory dir) {
    try {
      return dir
          .listSync(followLinks: false)
          .whereType<Directory>()
          .where((d) => !p.basename(d.path).startsWith('__MACOSX'))
          .toList();
    } catch (_) {
      return const [];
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

  /// 引导用户授予存储访问权限（仅用于 Android 10 及以下可直接读 `Android/data` 的设备）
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
