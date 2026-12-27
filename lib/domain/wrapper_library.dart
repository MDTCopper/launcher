import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/git_refs.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/version_strings.dart' as version_strings;
import 'package:path/path.dart' as p;

/// `android-wrapper` 的本地库管理、拉取与安装
///
/// `wrapper.jar` 统一存放在应用内部私有目录 [AppPaths.bridge] 下（多实例共用一份），
/// 命名 `wrapper-<tag>.jar`（亦兼容开发者直接放入的 `wrapper.jar`）。
class WrapperLibrary {
  WrapperLibrary._();

  /// 库内已有的 wrapper tag（高版本在前，优先级：正式版本号 > `snapshot` > `local`）
  static List<String> localWrapperTags({String? bridgeDirPath}) {
    final dir = Directory(bridgeDirPath ?? AppPaths.bridge);
    if (!dir.existsSync()) return const [];
    final tags = <String>[
      for (final entity in dir.listSync())
        if (entity is File && entity.lengthSync() > 0)
          ?WrapperPayload.wrapperTagOf(entity.path),
    ]..sort((a, b) => WrapperPayload.compareTags(b, a));
    return tags;
  }

  /// 当前选中的 wrapper tag：若 `runtime.json` 钉住且本地存在则优先，否则取最高版本
  static String? selectedWrapperTag({String? bridgeDirPath}) {
    final tags = localWrapperTags(bridgeDirPath: bridgeDirPath);
    if (tags.isEmpty) return null;
    final pinned = BridgeRuntimeOptions.load(
      bridgeDirPath: bridgeDirPath,
    ).androidWrapperTag;
    if (pinned != null && tags.contains(pinned)) return pinned;
    return tags.first;
  }

  /// 当前选中的 `wrapper.jar` 文件；传入 [preferredTag] 时优先使用该本地版本，
  /// 不存在则回落到全局选中的版本；一份都没装返回 null
  static File? selectedWrapperJar({
    String? preferredTag,
    String? bridgeDirPath,
  }) {
    final trimmed = preferredTag?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final candidate = File(
        p.join(
          bridgeDirPath ?? AppPaths.bridge,
          WrapperPayload.wrapperJarFileName(trimmed),
        ),
      );
      if (candidate.existsSync() && candidate.lengthSync() > 0) {
        return candidate;
      }
    }
    final tag = selectedWrapperTag(bridgeDirPath: bridgeDirPath);
    if (tag == null) return null;
    return File(
      p.join(
        bridgeDirPath ?? AppPaths.bridge,
        WrapperPayload.wrapperJarFileName(tag),
      ),
    );
  }

  /// 钉住 wrapper tag（null = 跟随最新）
  static Future<void> selectWrapperTag(
    String? tag, {
    String? bridgeDirPath,
  }) async {
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    options.androidWrapperTag = tag;
    await options.save(bridgeDirPath: bridgeDirPath);
  }

  /// 删除本地已安装的指定 `android-wrapper` tag；若刚好是当前钉选则重置为跟随最新
  static Future<bool> deleteWrapperTag(
    String tag, {
    String? bridgeDirPath,
  }) async {
    final file = File(
      p.join(
        bridgeDirPath ?? AppPaths.bridge,
        WrapperPayload.wrapperJarFileName(tag),
      ),
    );
    if (!file.existsSync()) return false;
    try {
      file.deleteSync();
    } catch (error) {
      addLogAndPrint(
        .warning,
        '删除 android-wrapper（$tag）失败：${removeNewlines('$error')}',
        tag: 'Wrapper',
      );
      return false;
    }
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.androidWrapperTag == tag) {
      options.androidWrapperTag = null;
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return true;
  }

  /// 本地是否已有可用的 `wrapper.jar`
  static bool isWrapperReady({String? bridgeDirPath}) {
    final jar = selectedWrapperJar(bridgeDirPath: bridgeDirPath);
    return jar != null && jar.existsSync() && jar.lengthSync() > 0;
  }

  /// 查询远端最新 `android-wrapper` 版本：先走 git ref 广告，失败再回退 GitHub Releases API
  static Future<({String tag, String url})?> fetchLatestWrapper() async {
    try {
      final tags = await GitRefs.fetchTags(WrapperPayload.wrapperRepo);
      final tag = WrapperPayload.newestVersionTag(tags);
      if (tag != null) {
        return (tag: tag, url: WrapperPayload.wrapperJarUrl(tag: tag));
      }
      return (
        tag: WrapperPayload.wrapperSnapshot,
        url: WrapperPayload.wrapperJarUrl(),
      );
    } catch (error) {
      addLogAndPrint(
        .warning,
        '列 android-wrapper tag 失败，改查 release 接口：${removeNewlines('$error')}',
        tag: 'Wrapper',
      );
    }

    try {
      final response = await cio.get<dynamic>(
        '$githubAPI/repos/${WrapperPayload.wrapperRepo}/releases?per_page=10',
      );
      return parseLatestRelease(response.data);
    } catch (error) {
      addLogAndPrint(
        .warning,
        '查询 android-wrapper 版本失败：${removeNewlines('$error')}',
        tag: 'Wrapper',
      );
      return null;
    }
  }

  /// 从 GitHub Releases JSON 里挑选最高版本的 `wrapper-*.jar`（无版本号时回退 `snapshot`）
  static ({String tag, String url})? parseLatestRelease(Object? body) {
    final Object? decoded;
    try {
      decoded = body is String ? jsonDecode(body) : body;
    } catch (_) {
      return null;
    }
    if (decoded is! List) return null;

    final versioned = <({String tag, String url})>[];
    ({String tag, String url})? snapshot;
    for (final release in decoded) {
      if (release is! Map) continue;
      final assets = release['assets'];
      if (assets is! List) continue;
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name'];
        final url = asset['browser_download_url'];
        if (name is! String || url is! String) continue;
        final tag = WrapperPayload.wrapperTagOf(name);
        if (tag == null || tag == WrapperPayload.wrapperLocalTag) continue;
        if (tag == WrapperPayload.wrapperSnapshot) {
          snapshot ??= (tag: tag, url: url);
        } else {
          versioned.add((tag: tag, url: url));
        }
      }
    }

    if (versioned.isNotEmpty) {
      versioned.sort((a, b) => version_strings.compareVersion(b.tag, a.tag));
      return versioned.first;
    }
    return snapshot;
  }

  /// 下载并安装 `wrapper.jar` 到应用内部目录 [AppPaths.bridge]；返回实际安装的 tag
  static Future<String> installWrapperJar({
    String? tag,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
    DownloadLogCallback? onLog,
    String? bridgeDirPath,
  }) async {
    final targetDir = bridgeDirPath ?? AppPaths.bridge;
    final pinned = BridgeRuntimeOptions.load(
      bridgeDirPath: targetDir,
    ).androidWrapperTag;
    var resolvedTag = tag ?? pinned;
    String url;

    if (resolvedTag != null && resolvedTag != WrapperPayload.wrapperLocalTag) {
      url = WrapperPayload.wrapperJarUrl(tag: resolvedTag);
    } else {
      onStatus?.call('正在查询 android-wrapper 版本…');
      final latest = await fetchLatestWrapper();
      resolvedTag = latest?.tag ?? WrapperPayload.wrapperSnapshot;
      url = latest?.url ?? WrapperPayload.wrapperJarUrl(tag: resolvedTag);
    }

    final targetPath = p.join(
      targetDir,
      WrapperPayload.wrapperJarFileName(resolvedTag),
    );
    final targetFile = File(targetPath);
    if (!force && targetFile.existsSync() && targetFile.lengthSync() > 0) {
      return resolvedTag;
    }

    await Directory(targetDir).create(recursive: true);
    final partPath = '$targetPath.part';
    final partFile = File(partPath);
    if (partFile.existsSync()) {
      try {
        partFile.deleteSync();
      } catch (_) {}
    }

    onStatus?.call('正在下载 android-wrapper（$resolvedTag）…');
    try {
      await cio.download(
        url: url,
        savePath: partPath,
        cancelToken: cancelToken,
        onStatus: onProgress,
        onLog: onLog,
      );
      if (!partFile.existsSync() || partFile.lengthSync() == 0) {
        throw StateError('下载后的 wrapper.jar 为空');
      }
      // 旧文件可能被原生层 setReadOnly()，先删再原子重命名
      if (targetFile.existsSync()) {
        try {
          targetFile.deleteSync();
        } catch (_) {}
      }
      await partFile.rename(targetPath);
      addLogAndPrint(
        .info,
        'android-wrapper 已就绪：$resolvedTag → $targetPath',
        tag: 'Wrapper',
      );
      return resolvedTag;
    } catch (_) {
      if (partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// 确保 `wrapper.jar` 可用：优先 [preferredTag]，本地已有直接返回，缺失时自动下载到内部存储
  static Future<File?> ensureWrapperJar({
    String? preferredTag,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
    String? bridgeDirPath,
  }) async {
    final trimmed = preferredTag?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final exact = File(
        p.join(
          bridgeDirPath ?? AppPaths.bridge,
          WrapperPayload.wrapperJarFileName(trimmed),
        ),
      );
      if (exact.existsSync() && exact.lengthSync() > 0) {
        return exact;
      }
    }
    final existing = selectedWrapperJar(
      preferredTag: preferredTag,
      bridgeDirPath: bridgeDirPath,
    );
    if (trimmed == null &&
        existing != null &&
        existing.existsSync() &&
        existing.lengthSync() > 0) {
      return existing;
    }
    try {
      final tag = await installWrapperJar(
        tag: (trimmed != null &&
                trimmed.isNotEmpty &&
                trimmed != WrapperPayload.wrapperLocalTag)
            ? trimmed
            : null,
        cancelToken: cancelToken,
        onStatus: onStatus,
        onProgress: onProgress,
        bridgeDirPath: bridgeDirPath,
      );
      final target = File(
        p.join(
          bridgeDirPath ?? AppPaths.bridge,
          WrapperPayload.wrapperJarFileName(tag),
        ),
      );
      return target.existsSync() ? target : null;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '准备 android-wrapper 失败：${removeNewlines('$error')}',
        tag: 'Wrapper',
      );
      return null;
    }
  }

  /// 手动导入本地构建的 `wrapper.jar` / `wrapper-*.jar` 到内部私有目录
  static Future<File> importWrapperJar(
    File source, {
    String? bridgeDirPath,
  }) async {
    if (!source.existsSync() || source.lengthSync() == 0) {
      throw ArgumentError('wrapper jar 不存在或为空：${source.path}');
    }
    final targetDir = bridgeDirPath ?? AppPaths.bridge;
    await Directory(targetDir).create(recursive: true);

    final tag =
        WrapperPayload.wrapperTagOf(source.path) ??
        WrapperPayload.wrapperLocalTag;
    final targetPath = p.join(
      targetDir,
      WrapperPayload.wrapperJarFileName(tag),
    );
    final target = File(targetPath);
    if (p.normalize(source.path) == p.normalize(targetPath)) return target;
    if (target.existsSync()) {
      try {
        target.deleteSync();
      } catch (_) {}
    }
    return source.copy(targetPath);
  }
}
