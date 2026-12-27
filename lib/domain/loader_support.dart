import 'package:flutter/foundation.dart' show visibleForTesting;

import '../core/app_constant.dart';
import '../util/format/string_cleaner.dart';
import '../util/io/copper_io.dart';
import '../util/io/log.dart';
import '../util/version_filter.dart';
import 'loader_library.dart';

/// Copper 加载器的版本适配表
///
/// 表在 loader 仓库根目录的 `support.json`：**键是 loader 版本范围、值是游戏版本范围**，
/// 两边都用 Copper 的版本过滤器语法（见 loader wiki 的 `developers/versions`）
///
/// 加载器自己并不读这张表，它是给启动器判断「某个 loader 版本能不能配这个游戏版本」用的
class LoaderSupport {
  const LoaderSupport(this.entries);

  /// 每条规则：loader 版本范围 → 支持的游戏版本范围
  final List<({VersionFilter loader, VersionFilter game})> entries;

  static const String supportUrl =
      '$githubRAW/${LoaderLibrary.loaderRepo}/main/support.json';

  static LoaderSupport? _cached;
  static DateTime? _cachedAt;
  static Future<LoaderSupport?>? _loading;
  static const Duration _cacheTtl = Duration(minutes: 5);

  /// 查一次适配表并短期缓存（默认 5 分钟过期；传 `refresh: true` 绕过本地与 CDN 缓存）
  ///
  /// 拉不到返回 null：调用方按未知处理，兜底还有 [Mindustry.loaderMinRelease] 那条硬编码下限
  static Future<LoaderSupport?> load({bool refresh = false}) async {
    final expired =
        _cachedAt == null || DateTime.now().difference(_cachedAt!) >= _cacheTtl;
    if (refresh || expired) {
      _cached = null;
      _cachedAt = null;
      _loading = null;
    }
    if (_cached != null) return _cached;
    if (_loading != null) return _loading;

    _loading = _fetch(bustCache: refresh);
    final loaded = await _loading;
    if (loaded != null) {
      _cached = loaded;
      _cachedAt = DateTime.now();
    }
    _loading = null;
    return loaded;
  }

  static Future<LoaderSupport?> _fetch({bool bustCache = false}) async {
    try {
      final url = bustCache
          ? '$supportUrl?t=${DateTime.now().millisecondsSinceEpoch}'
          : supportUrl;
      final parsed = parse(
        await fetchJsonBody(
          url,
          headers: bustCache
              ? const {
                  'User-Agent': 'CopperLauncher',
                  'Cache-Control': 'no-cache',
                }
              : null,
        ),
      );
      addLog(.info, '加载器适配表：${parsed.entries.length} 条规则', tag: 'Loader');
      return parsed;
    } catch (e) {
      addLogAndPrint(
        .warning,
        '获取加载器适配表失败：${removeNewlines('$e')}',
        tag: 'Loader',
      );
      return null;
    }
  }

  /// 从 `support.json` 的内容解析
  @visibleForTesting
  static LoaderSupport parse(dynamic json) {
    final entries = <({VersionFilter loader, VersionFilter game})>[];
    if (json is Map) {
      json.forEach((key, value) {
        entries.add((
          loader: VersionFilter.parse(key),
          game: VersionFilter.parseGame(value),
        ));
      });
    }
    return LoaderSupport(entries);
  }

  /// 空的适配表（拿不到表时用它，所有判断都是「未知」）
  static const LoaderSupport empty = LoaderSupport([]);

  /// [loaderVersion] 能不能配 [gameVersion]
  ///
  /// - 命中某条 loader 范围且游戏范围也满足 → true
  /// - 命中某条 loader 范围但游戏范围不满足 → false（明确不支持）
  /// - 没有任何 loader 范围命中（或版本号不全）→ null（未知）
  bool? supports({
    required String? loaderVersion,
    required String? gameVersion,
    int? gameMajor,
  }) {
    if (loaderVersion == null || gameVersion == null) return null;
    final rawLoader = loaderVersion.trim();
    final normalizedGame = gameVersion.trim().replaceFirst(RegExp(r'^[vV]'), '');
    if (rawLoader.isEmpty || normalizedGame.isEmpty) return null;

    // 1. 先按原样匹配（兼容精确规则，如专门为 `snapshot` 写的条目）
    var matched = false;
    for (final entry in entries) {
      if (!entry.loader.matches(rawLoader)) continue;
      matched = true;
      if (entry.game.matches(normalizedGame, major: gameMajor)) return true;
    }
    if (matched) return false;

    // 2. 归一化 `v` 前缀、预发布后缀（如 `v0.2.0-beta.1` → `0.2.0`）以及滚动 `snapshot`
    final normalizedLoader = _normalizeLoaderVersion(rawLoader);
    if (normalizedLoader == null || normalizedLoader == rawLoader) return null;

    for (final entry in entries) {
      if (!entry.loader.matches(normalizedLoader)) continue;
      matched = true;
      if (entry.game.matches(normalizedGame, major: gameMajor)) return true;
    }
    return matched ? false : null;
  }

  /// 将 `v0.2.0`、`0.2.0-alpha.1`、`snapshot` 等形式归一到可参与 SemVer 范围比较的版本
  static String? _normalizeLoaderVersion(String raw) {
    final lower = raw.toLowerCase();
    if (lower == 'snapshot' || lower.endsWith('-snapshot')) {
      return '999999.0.0';
    }
    final stripped = raw
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split(RegExp(r'[-+]'))
        .first
        .trim();
    return SemVer.tryParse(stripped) == null ? null : stripped;
  }
}
