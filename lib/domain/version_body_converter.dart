import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// 版本本体文件类型转换（`.jar` ↔ `.apk`）与独立 APK 实例创建
///
/// 转换时保留版本身份（[Mindustry.id] / [Mindustry.tag] / [Mindustry.dataPath] /
/// [Mindustry.isolation] / 云存档绑定），只切换本体路径并维护运行缓存：
/// - 转为 `.apk`（Android ART `android-wrapper`）：不支持 CopperLoader，若原本走加载器则回落原版；
/// - 转为 `.jar`（桌面 JVM / Android 桥）：可继续启用 CopperLoader，同时清理旧的 wrapper 缓存。
class VersionBodyConverter {
  VersionBodyConverter._();

  /// 将现有版本转换为 `.apk`（ART 直跑）
  ///
  /// [apkPath] 可以是库内已有 APK 或外部本地/已提取的 APK 文件；不在本体库内时自动收进库。
  /// 返回 `true` 表示转换成功并已保存配置。
  static Future<bool> convertToApk(
    Mindustry version, {
    required String apkPath,
  }) async {
    if (VersionConversionLock.instance.isLocked(version.id)) {
      addLog(.warning, '转换为 APK 被拦：实例 [${version.tag}] 正在更新或转换中', tag: 'Wrapper');
      return false;
    }
    final source = File(apkPath);
    if (!await source.exists()) {
      addLog(.warning, '转换为 APK 失败：文件不存在 $apkPath', tag: 'Wrapper');
      return false;
    }

    final storedBodyPath = await _ensureInLibrary(
      source,
      identity: version.release.isNotEmpty ? version.release : version.tag,
      expectedFormat: GameBodyFormat.apk,
    );
    if (storedBodyPath == null) return false;

    await WrapperLauncher.deleteCacheFor(version);
    // 保留原隔离状态，防止仅靠 CopperLoader 强制隔离的实例转为 APK 后退回共享目录
    final wasIsolated = version.isolation;
    final droppedCopper = version.isViaLoader;
    version.jarPath = AppPaths.toStoredPath(storedBodyPath);
    version.bodyIsUserFile = false;
    if (wasIsolated) {
      version.isolation = true;
    }
    // APK 走 ART wrapper，不支持 CopperLoader / Mixin
    final prevLoaderPath = version.resolvedLauncherPath;
    if (droppedCopper) {
      version.launcher = LauncherType.mindustry;
      version.launcherPath = null;
    }

    await config.save();
    if (droppedCopper) {
      final allVersions = config.versionOptions.versionFolds
          .expand((fold) => fold.versions)
          .toList();
      await LoaderLibrary.cleanupIfDroppedToZero(
        previousLauncherPath: prevLoaderPath,
        wasImplicitFallback: prevLoaderPath == null,
        versions: allVersions,
      );
    }
    await CloudSaveService.updateLocalBodyFormat(version);
    addLog(
      .info,
      '版本 [${version.tag}] 已转换为 APK（ART）：${version.resolvedJarPath}'
      '${droppedCopper ? '（已切回原版启动）' : ''}',
      tag: 'Wrapper',
    );
    return true;
  }

  /// 将现有版本转换为 `.jar`（桌面 JVM / Android 桥）
  ///
  /// [jarPath] 可以是本体库内已有 `.jar` 或外部本地 `.jar`；不在库内时自动收进库。
  static Future<bool> convertToJar(
    Mindustry version, {
    required String jarPath,
  }) async {
    if (VersionConversionLock.instance.isLocked(version.id)) {
      addLog(.warning, '转换为 JAR 被拦：实例 [${version.tag}] 正在更新或转换中', tag: 'Version');
      return false;
    }
    final source = File(jarPath);
    if (!await source.exists()) {
      addLog(.warning, '转换为 JAR 失败：文件不存在 $jarPath', tag: 'Version');
      return false;
    }

    final storedBodyPath = await _ensureInLibrary(
      source,
      identity: version.release.isNotEmpty ? version.release : version.tag,
      expectedFormat: GameBodyFormat.jar,
    );
    if (storedBodyPath == null) return false;

    if (version.isApk) {
      await WrapperLauncher.deleteCacheFor(version);
    }
    version.jarPath = AppPaths.toStoredPath(storedBodyPath);
    version.bodyIsUserFile = false;

    await config.save();
    await CloudSaveService.updateLocalBodyFormat(version);
    addLog(
      .info,
      '版本 [${version.tag}] 已转换为 JAR（安卓桥/JVM）：${version.resolvedJarPath}',
      tag: 'Version',
    );
    return true;
  }

  /// 基于一份本地或库内 `.apk` 新建隔离版本（云存档按 APK 拉取时使用）
  static Future<Mindustry?> createIsolatedApkVersion({
    required String apkPath,
    required String release,
    bool isBe = false,
    int? versionNumber,
    String? preferredTag,
    VersionFold? targetFold,
  }) async {
    final source = File(apkPath);
    if (!await source.exists()) return null;

    var resolvedRelease = release.trim();
    var resolvedIsBe = isBe;
    var resolvedVersionNumber = versionNumber;
    try {
      final reader = await FileReader.fromPath(apkPath);
      final meta = reader.mindustry;
      if (meta != null) {
        if (resolvedRelease.isEmpty && meta.build.trim().isNotEmpty) {
          resolvedIsBe = meta.type == 'bleeding-edge';
          resolvedRelease = resolvedIsBe
              ? meta.build.trim()
              : 'v${meta.build.trim()}';
        }
        resolvedVersionNumber ??= int.tryParse(meta.version);
      }
    } catch (_) {
      // 第三方客户端或精简 APK 读不出 version.properties 时沿用调用方给定的 release
    }

    final fold = targetFold ?? _defaultFold();
    if (fold == null) return null;

    final identity = resolvedRelease.isNotEmpty
        ? resolvedRelease
        : p.basenameWithoutExtension(apkPath);
    final libraryPath = await _ensureInLibrary(
      source,
      identity: identity,
      expectedFormat: GameBodyFormat.apk,
    );
    if (libraryPath == null) return null;

    final rawBaseTag = (preferredTag ?? '').trim().isNotEmpty
        ? preferredTag!.trim()
        : (resolvedRelease.isNotEmpty ? resolvedRelease : identity);
    final safeBase = _sanitizeTag(rawBaseTag);
    final tag = _uniqueTag(safeBase);

    final version = Mindustry(
      id: const Uuid().v4(),
      tag: tag,
      release: resolvedRelease.isNotEmpty ? resolvedRelease : '0',
      path: AppPaths.toStoredPath(fold.resolvedPath),
      jarPath: AppPaths.toStoredPath(libraryPath),
      launcher: LauncherType.mindustry,
      isBe: resolvedIsBe,
      isolation: true,
      addTime: DateTime.now(),
      versionNumber: resolvedVersionNumber,
      bodyIsUserFile: false,
    );

    await Directory(version.dataPath).create(recursive: true);
    fold.versions.add(version);
    await config.save();
    addLog(
      .info,
      '创建隔离 APK 版本 [${version.tag}]（release=${version.release}）：$libraryPath',
      tag: 'Wrapper',
    );
    return version;
  }

  static Future<String?> _ensureInLibrary(
    File source, {
    required String identity,
    required GameBodyFormat expectedFormat,
  }) async {
    final normalized = p.normalize(source.path).toLowerCase();
    final targetRoot = expectedFormat == GameBodyFormat.apk && Platform.isAndroid
        ? AppPaths.wrapperApks
        : AppPaths.mindustrys;
    if (p.isWithin(p.normalize(targetRoot).toLowerCase(), normalized) &&
        source.path.toLowerCase().endsWith(expectedFormat.extension)) {
      return source.path;
    }
    return MindustryBody.importIntoLibrary(source, identity: identity);
  }

  static VersionFold? _defaultFold() {
    if (config.versionOptions.versionFolds.isEmpty) {
      defaultVersionFold();
    }
    return config.versionOptions.versionFolds.isEmpty
        ? null
        : config.versionOptions.versionFolds.first;
  }

  static String _sanitizeTag(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (cleaned.isEmpty ||
        WindowsFileNameValidator.tagValidate(cleaned) != null) {
      return 'Mindustry APK';
    }
    return cleaned;
  }

  static String _uniqueTag(String base) {
    final used = {
      for (final fold in config.versionOptions.versionFolds) ...[
        fold.tag,
        for (final version in fold.versions) version.tag,
      ],
    };
    var candidate = base;
    var index = 1;
    while (used.contains(candidate)) {
      candidate = '$base(${index++})';
    }
    return candidate;
  }
}
