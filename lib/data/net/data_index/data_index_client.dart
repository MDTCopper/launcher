import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/app_constant.dart';
import '../../../core/app_paths.dart';
import '../../../util/format/string_cleaner.dart';
import '../../../util/io/copper_io.dart';
import '../../../util/io/log.dart';
import '../mindustry/mindustry_release.dart';
import '../mindustry/mindustry_release_list_snapshot.dart';
import 'data_index_models.dart';

/// 公共数据索引（[dataIndexRepo]）的读取与本地缓存
///
/// - 请求走 [cio]（自带 github 镜像回退与系统代理）
/// - 缓存落在 [AppPaths.dataIndexCache]，按远端相对路径存
///   （`index.json` / `releases/<owner>/<repo>.json` / `mindustry/versions.json`）
/// - 每类数据有自己的有效期：没过期直接用缓存，过期才重拉；拉取失败回落到旧缓存，
///   离线时仍能检查更新
class DataIndexClient {
  /// 模组索引有效期：索引每 2 小时刷新一次
  static const Duration modIndexMaxAge = Duration(hours: 2);

  /// per-mod 版本文件有效期：最新 100 个 tag 每 2 小时刷新
  static const Duration modReleasesMaxAge = Duration(hours: 2);

  /// 游戏版本列表有效期：索引每约 30 分钟刷新一次
  static const Duration mindustryVersionsMaxAge = Duration(minutes: 30);

  /// 模组索引：官方列表 / 社区列表
  ///
  /// 默认读 `index.json`（已按 `recommendVisible` 过滤）；[full] 为 true 时读
  /// `index-full.json`（全量，含隐藏模组，界面自己按 `score.recommendVisible` 过滤）
  static Future<DataIndexModIndex?> loadModIndex({
    bool community = false,
    bool refresh = false,
    bool full = false,
    CancelToken? cancelToken,
  }) async {
    final relativePath = full
        ? (community ? 'community/index-full.json' : 'index-full.json')
        : (community ? 'community/index.json' : 'index.json');
    final content = await loadText(
      relativePath,
      maxAge: modIndexMaxAge,
      refresh: refresh,
      cancelToken: cancelToken,
    );
    if (content == null) return null;

    final index = _parseSafely(DataIndexModIndex.parse, content);
    if (index == null) {
      addLog(
        .warning,
        '模组索引解析失败（${community ? '社区' : '官方'}）',
        tag: 'DataIndex',
      );
    }
    return index;
  }

  /// 某个模组的版本文件（`releases/<owner>/<repo>.json` 或其中一页）
  static Future<DataIndexModReleases?> loadModReleases(
    String releasesPath, {
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    final content = await loadText(
      releasesPath,
      maxAge: modReleasesMaxAge,
      refresh: refresh,
      cancelToken: cancelToken,
    );
    if (content == null) return null;

    final releases = _parseSafely(DataIndexModReleases.parse, content);
    if (releases == null) {
      addLog(.warning, '模组版本文件解析失败：$releasesPath', tag: 'DataIndex');
    }
    return releases;
  }

  /// 全局依赖图（`dependencies.json`）：节点、反向依赖与缺失依赖
  static Future<DataIndexDependencyIndex?> loadDependencies({
    bool refresh = false,
  }) async {
    final content = await loadText(
      'dependencies.json',
      maxAge: mindustryVersionsMaxAge,
      refresh: refresh,
    );
    if (content == null) return null;
    final index = _parseSafely(DataIndexDependencyIndex.parse, content);
    if (index == null) {
      addLog(.warning, '依赖图解析失败', tag: 'DataIndex');
    }
    return index;
  }

  /// 游戏版本列表（正式版全量 + 最新 BE），字段与启动器快照同构，直接复用同一份解析
  static Future<List<MindustryRelease>?> loadMindustryVersions({
    bool refresh = false,
  }) async {
    final content = await loadText(
      'mindustry/versions.json',
      maxAge: mindustryVersionsMaxAge,
      refresh: refresh,
    );
    if (content == null) return null;

    final releases =
        _parseSafely(MindustryReleaseListSnapshot.parse, content) ??
        const <MindustryRelease>[];
    if (releases.isEmpty) {
      addLog(.warning, '游戏版本列表解析失败', tag: 'DataIndex');
      return null;
    }
    return releases;
  }

  /// 相对数据索引根的路径 → raw 地址（地址带镜像回退，见 [cio]）
  static String urlOf(String relativePath) => '$dataIndexRawBase$relativePath';

  /// 仅读取本地磁盘缓存，不检查 TTL、不发起网络请求；无缓存或读取失败返回 null
  static Future<String?> readCachedText(String relativePath) async {
    final safePath = safeRelativePath(relativePath);
    if (safePath == null) return null;
    final cacheFile = _resolveCacheFile(safePath);
    if (cacheFile == null) return null;
    if (!await cacheFile.exists()) return null;
    try {
      return await cacheFile.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  /// 直接拉取远端文本并在 HTTP 200 时写入磁盘缓存；失败返回 null（不回落旧缓存）
  static Future<String?> fetchAndCacheText(String relativePath) async {
    final safePath = safeRelativePath(relativePath);
    final cacheFile = safePath == null ? null : _resolveCacheFile(safePath);
    if (safePath == null || cacheFile == null) {
      addLog(.warning, '数据索引路径不合法：$relativePath', tag: 'DataIndex');
      return null;
    }
    try {
      final response = await cio.get<String>(
        urlOf(safePath),
        responseType: ResponseType.plain,
      );
      final content = response.data;
      if (response.statusCode != 200 || content == null) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      await _writeCache(cacheFile, content);
      return content;
    } catch (error) {
      addLog(
        .warning,
        '拉取数据索引失败（$safePath）：${removeNewlines('$error')}',
        tag: 'DataIndex',
      );
      return null;
    }
  }

  /// 读一份数据：缓存没过期就用缓存，否则重拉；拉取失败时回落到旧缓存
  ///
  /// [relativePath] 是相对数据索引根的路径；越界路径（绝对路径 / `..`）直接拒绝
  static Future<String?> loadText(
    String relativePath, {
    required Duration maxAge,
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    final safePath = safeRelativePath(relativePath);
    final cacheFile = safePath == null ? null : _resolveCacheFile(safePath);
    if (safePath == null || cacheFile == null) {
      addLog(.warning, '数据索引路径不合法：$relativePath', tag: 'DataIndex');
      return null;
    }
    final hasCache = await cacheFile.exists();
    if (hasCache && !refresh) {
      try {
        final modified = (await cacheFile.stat()).modified;
        if (DateTime.now().difference(modified) < maxAge) {
          return await cacheFile.readAsString();
        }
      } on FileSystemException {
        // 缓存读不出来就当没有，下面照常拉取
      }
    }

    if (cancelToken?.isCancelled == true) return null;

    try {
      final response = await cio.get<String>(
        urlOf(safePath),
        responseType: ResponseType.plain,
        cancelToken: cancelToken,
      );
      final content = response.data;
      if (response.statusCode != 200 || content == null) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      await _writeCache(cacheFile, content);
      return content;
    } catch (error) {
      if (cancelToken?.isCancelled == true) return null;
      if (hasCache) {
        try {
          final cachedContent = await cacheFile.readAsString();
          addLog(
            .warning,
            '拉取数据索引失败，改用旧缓存（$safePath）：${removeNewlines('$error')}',
            tag: 'DataIndex',
          );
          return cachedContent;
        } catch (_) {
          // 旧缓存也读不出来（被占用 / 写坏了）就当没有缓存，别把异常抛给调用方
        }
      }
      addLog(
        .warning,
        '拉取数据索引失败（$safePath）：${removeNewlines('$error')}',
        tag: 'DataIndex',
      );
      return null;
    }
  }

  /// 把相对路径规范成安全的缓存路径；绝对路径、`..` 越界返回 null
  static String? safeRelativePath(String relativePath) {
    final unified = relativePath.trim().replaceAll('\\', '/');
    if (unified.isEmpty || unified.contains('\x00')) return null;
    // `p.posix` 认不出盘符与 UNC，单独拦一次（`C:/x`、`C:x`、`//server/share`）
    if (_driveLetterPath.hasMatch(unified) || unified.startsWith('//')) {
      return null;
    }
    if (unified.contains(':')) return null;
    if (p.posix.isAbsolute(unified)) return null;

    final normalized = p.posix.normalize(unified);
    if (normalized == '.' ||
        normalized == '..' ||
        normalized.startsWith('../')) {
      return null;
    }
    return normalized;
  }

  static File? _resolveCacheFile(String safePath) {
    final rootPath = p.normalize(p.absolute(AppPaths.dataIndexCache));
    final targetPath = p.normalize(
      p.joinAll([rootPath, ...safePath.split('/')]),
    );
    if (!p.isWithin(rootPath, targetPath)) return null;
    return File(targetPath);
  }

  /// 解析坏缓存不往外抛：解析异常一律按「解析失败」返回 null
  static T? _parseSafely<T>(T? Function(String content) parse, String content) {
    try {
      return parse(content);
    } catch (_) {
      return null;
    }
  }

  static final RegExp _driveLetterPath = RegExp(r'^[A-Za-z]:');

  /// 先写同目录临时文件再 rename：中途失败只留一个临时文件，不会送出半截缓存
  static Future<void> _writeCache(File cacheFile, String content) async {
    // 带 pid：启动器与后台服务可能同时刷新，各写各的临时文件，不互相踩
    final tempFile = File('${cacheFile.path}.$pid.tmp');
    try {
      await cacheFile.parent.create(recursive: true);
      await tempFile.writeAsString(content, flush: true);
      await tempFile.rename(cacheFile.path);
    } catch (error) {
      addLog(
        .warning,
        '写数据索引缓存失败：${cacheFile.path}，${removeNewlines('$error')}',
        tag: 'DataIndex',
      );
      await _deleteQuietly(tempFile);
    }
  }

  /// 清临时文件失败只能忽略（不能把写缓存的结果搅坏）
  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
