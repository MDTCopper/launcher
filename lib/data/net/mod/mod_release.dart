import 'package:copper_launcher/core/app_constant.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../util/version_strings.dart' as version_strings;
import '../data_index/data_index_models.dart';
import '../github_release.dart';

part 'mod_release.g.dart';

///官方模组列表单元素元数据
///
/// 旧上游（`Anuken/MindustryMods` 的 `mods.json`）与公共数据索引
/// （`MDTCopper/mindustry-data-index`）共用这个模型：
/// 旧字段保持原语义，数据索引额外字段（图标 / 版本文件 / 下载量 / 适配区间）
/// 全部可选，旧构造器调用不受影响
@JsonSerializable()
class ModOfficialListEntry {
  final String repo;
  final String name;
  final String author;
  final DateTime lastUpdated;
  final int stars;
  final String minGameVersion;
  final bool hasScripts;
  final bool hasJava;
  final String description;

  /// 官方列表是否给出了图标；旧列表没有这个字段时为 null，仍按官方图标地址试一次
  final bool? hasIcon;

  /// 数据索引给的可直接请求的图标地址（相对路径已按索引根拼成绝对地址）
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? iconUrl;

  /// 图标内容 hash：优先做图片缓存键
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? iconHash;

  /// 数据索引里该模组的版本文件路径（相对索引根）；没有版本数据时为 null
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? releasesPath;

  /// 数据索引统计的总下载量；旧上游为 null
  @JsonKey(includeFromJson: false, includeToJson: false)
  final int? totalDownloads;

  /// 最新版本适配的游戏版本闭区间；旧上游为空
  @JsonKey(includeFromJson: false, includeToJson: false)
  final List<GameVersionRange> gameVersionRanges;

  /// 数据索引预计算的热度排名（越小越热）；旧上游为 null
  @JsonKey(includeFromJson: false, includeToJson: false)
  final int? heatRank;

  /// 数据索引预计算的全部分区排名（key 与索引 `sortOptions` 一一对应，
  /// 2026-12 起为 heat/explore/updated/downloads/stars/newest；数值越小越靠前）；
  /// 旧上游为空 map
  @JsonKey(includeFromJson: false, includeToJson: false)
  final Map<String, int> ranks;

  /// 模组内部名（mod.json / mod.hjson 的 `name`）；数据索引提供，旧上游为空
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? internalName;

  /// 图标地址：数据索引给了绝对地址就用它，否则回落到旧上游的官方图标位置
  String get officialIconUrl {
    final dataIndexIcon = iconUrl;
    return dataIndexIcon == null || dataIndexIcon.isEmpty
        ? '$githubModIconBase/${repo.replaceAll('/', '_')}'
        : dataIndexIcon;
  }

  /// 已经确认没有图标，避免重建时重复请求
  @JsonKey(includeFromJson: false, includeToJson: false)
  bool iconMissingCache = false;

  @JsonKey(includeFromJson: false)
  int? starsDifferenceCache;

  /// 缓存主仓库，只存分支名(main 或 master)
  @JsonKey(includeFromJson: false)
  String? mainBranchCache;
  ModOfficialListEntry({
    required this.repo,
    required this.name,
    required this.author,
    required this.lastUpdated,
    required this.stars,
    required this.minGameVersion,
    required this.hasScripts,
    required this.hasJava,
    required this.description,
    this.hasIcon,
    this.iconUrl,
    this.iconHash,
    this.releasesPath,
    this.totalDownloads,
    this.gameVersionRanges = const [],
    this.heatRank,
    this.ranks = const {},
    this.internalName,
  });

  /// 数据索引条目 → 列表模型
  ///
  /// - `modType`：`java` → hasJava，`js` → hasScripts，`json` 两者都不是
  /// - 更新时间取 `releaseUpdatedAt`，缺失时退 commit / 版本数据时间
  /// - 图标：`http(s)` 开头原样用，否则拼 [dataIndexRawBase]
  factory ModOfficialListEntry.fromDataIndex(DataIndexModEntry entry) {
    final releaseUpdatedAt = entry.releaseUpdatedAt;
    final commitUpdatedAt = entry.commitUpdatedAt;
    final releaseDataUpdatedAt = entry.releaseDataUpdatedAt;
    final url = entry.iconUrl;
    return ModOfficialListEntry(
      repo: entry.repo,
      name: entry.name,
      author: entry.author,
      lastUpdated:
          releaseUpdatedAt ??
          commitUpdatedAt ??
          releaseDataUpdatedAt ??
          DateTime.fromMillisecondsSinceEpoch(0),
      stars: entry.stars,
      minGameVersion: entry.minGameVersion,
      hasScripts: entry.modType == 'js',
      hasJava: entry.modType == 'java',
      description: entry.description,
      hasIcon: entry.hasIcon ?? (url != null && url.isNotEmpty),
      iconUrl: resolveDataIndexUrl(url),
      iconHash: entry.iconHash,
      releasesPath: entry.releasesPath,
      totalDownloads: entry.totalDownloads,
      gameVersionRanges: entry.gameVersionRanges,
      heatRank: entry.ranks['heat'],
      ranks: entry.ranks,
      internalName: entry.internalName,
    );
  }

  factory ModOfficialListEntry.fromJson(Map<String, dynamic> json) =>
      _$ModOfficialListEntryFromJson(json);

  Map<String, dynamic> modMetaToJson() => _$ModOfficialListEntryToJson(this);

  @override
  String toString() {
    return 'ModOfficialListMeta{name: $name, author:$author}';
  }
}

/// 数据索引里的相对路径 → 绝对地址：`http(s)` 开头原样用，否则拼索引根
String? resolveDataIndexUrl(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return value;
  }
  return '$dataIndexRawBase${value.startsWith('/') ? value.substring(1) : value}';
}

/// 版本号文本去掉 `v` / `V` 前缀：`v160.7` → `160.7`
String normalizeGameVersion(String? raw) {
  return (raw ?? '').trim().replaceFirst(RegExp('^[vV]'), '');
}

/// 版本号文本 → 数字：兼容 `154` / `v154` / `v154.2`；读不出返回 null
double? parseGameVersionNumber(String? raw) {
  final text = normalizeGameVersion(raw);
  if (text.isEmpty) return null;
  return double.tryParse(text);
}

/// 统一的「该模组 / 该版本是否支持目标游戏版本」判断
///
/// 口径：**区间优先** —— `gameVersionRanges` 非空时，用任意区间是否包含
/// [targetVersion]（真实游戏版本字符串，如 `160.7`）判定；没有区间时回落到
/// 旧口径（`minGameVersion` 落在 [legacyThreshold]~[targetVersionNumber] 区间内）。
/// 返回 null 表示无法判断（没给目标版本 / 版本号读不出）。
bool? resolveGameVersionSupport({
  required List<GameVersionRange> ranges,
  required String targetVersion,
  required double? targetVersionNumber,
  required int legacyThreshold,
  required String? minGameVersion,
}) {
  final normalizedTarget = normalizeGameVersion(targetVersion);
  if (ranges.isNotEmpty && normalizedTarget.isNotEmpty) {
    return ranges.any((range) => range.contains(normalizedTarget));
  }

  final modMin = parseGameVersionNumber(minGameVersion);
  if (modMin == null || targetVersionNumber == null) return null;
  return modMin >= legacyThreshold && modMin <= targetVersionNumber;
}

/// 适配区间 → 可读文案（前高后小）：纯区间 `160.7-146`；多区间按最高版本降序用 ` / ` 连接，
/// 超过 [maxSegments] 段时以「等 N 段」收尾
String formatGameVersionRanges(
  List<GameVersionRange> ranges, {
  int maxSegments = 2,
}) {
  if (ranges.isEmpty) return '';
  final sorted = List<GameVersionRange>.of(ranges)
    ..sort((a, b) {
      final byTo = version_strings.compareVersion(b.to, a.to);
      return byTo != 0 ? byTo : version_strings.compareVersion(b.from, a.from);
    });
  String formatSegment(GameVersionRange range) {
    final from = normalizeGameVersion(range.from);
    final to = normalizeGameVersion(range.to);
    if (from.isEmpty && to.isEmpty) return '';
    if (to.isEmpty) return from;
    if (from.isEmpty || from == to) return to;
    return '$to-$from';
  }
  final shown = [
    for (final range in sorted.take(maxSegments)) formatSegment(range),
  ].where((s) => s.isNotEmpty).join(' / ');
  if (sorted.length <= maxSegments) return shown;
  return '$shown 等 ${sorted.length} 段';
}

/// 汇总大范围适配段（前高后小：最大支持版本 - 最小支持版本）：
/// 如 `[135-135, 146-146, 154-160.7]` → `160.7-135`；起止相同返回单版本号 `146`；空返回空串
String formatGameVersionSpan(List<GameVersionRange> ranges) {
  if (ranges.isEmpty) return '';
  var minFrom = ranges.first.from;
  var maxTo = ranges.first.to;
  for (final range in ranges.skip(1)) {
    if (version_strings.compareVersion(range.from, minFrom) < 0) {
      minFrom = range.from;
    }
    if (version_strings.compareVersion(range.to, maxTo) > 0) {
      maxTo = range.to;
    }
  }
  final from = normalizeGameVersion(minFrom);
  final to = normalizeGameVersion(maxTo);
  if (from.isEmpty && to.isEmpty) return '';
  if (to.isEmpty) return from;
  if (from.isEmpty || from == to) return to;
  return '$to-$from';
}

/// 没有适配区间时的最简回落文案：`minGameVersion` → `154+`；读不出返回空串
String formatFallbackMinGameVersion(String? minGameVersion) {
  final min = normalizeGameVersion(minGameVersion);
  return min.isEmpty ? '' : '$min+';
}

/// 下载量 → 紧凑文案：`999` / `1.2k` / `12.3k` / `1.2m`；空或负数按 0
String formatDownloadCount(int? value) {
  final count = value == null || value < 0 ? 0 : value;
  if (count < 1000) return '$count';
  if (count < 1000000) {
    return '${_trimZero(count / 1000)}k';
  }
  return '${_trimZero(count / 1000000)}m';
}

/// 除以单位后最多留 1 位小数，并去掉无意义的 `.0`
String _trimZero(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

///模组githubAPI,版本元数据
///
/// 数据索引的版本（[DataIndexModVersion]）也映射到这个模型，
/// 下载任务仍按 assets 取下载地址 / 体积 / 文件名
@JsonSerializable()
class ModRelease extends GithubApiRelease {
  /// 该 tag 自己的最低游戏版本要求（数据索引直接给，旧 GitHub 列表为 null）
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String? minGameVersion;

  /// 该 tag 适配的游戏版本闭区间
  @JsonKey(includeFromJson: false, includeToJson: false)
  final List<GameVersionRange> gameVersionRanges;

  /// 该版本下载量；数据索引新 schema 已不提供 → null = 未知（不要显示成 0）
  @JsonKey(includeFromJson: false, includeToJson: false)
  final int? downloadCount;

  /// 该版本资产体积；数据索引新 schema 已不提供 → null = 未知（不要显示成 0）
  @JsonKey(includeFromJson: false, includeToJson: false)
  final int? sizeBytes;

  ModRelease({
    required super.name,
    required super.tag,
    required super.releaseDate,
    required super.assets,
    required super.describe,
    this.minGameVersion,
    this.gameVersionRanges = const [],
    this.downloadCount,
    this.sizeBytes,
  });

  /// 数据索引版本 → 版本模型；下载地址按类型补成 `.jar` / `.zip` 文件名，
  /// 让下载任务里「按后缀选资产」的逻辑继续成立
  ///
  /// 新 schema 的版本文件不再给 `sizeBytes / downloadCount`（也没有
  /// `removed / prerelease / releasedAt`）：缺失时保留 null = 未知，
  /// assets 上的 0 只是模型硬性字段的占位，UI 一律读这两个可空字段
  factory ModRelease.fromDataIndexVersion(
    DataIndexModVersion version, {
    required bool isJava,
  }) {
    final url = version.downloadUrl?.trim() ?? '';
    final assets = url.isEmpty
        ? const <GithubApiReleaseAsset>[]
        : [
            GithubApiReleaseAsset(
              url: url,
              size: version.sizeBytes ?? 0,
              downloadCount: version.downloadCount ?? 0,
              name: _assetNameOf(url, version.tag, isJava: isJava),
            ),
          ];
    return ModRelease(
      name: version.modVersion.isNotEmpty ? version.modVersion : version.tag,
      tag: version.tag,
      releaseDate: version.releasedAt ?? version.committedAt ?? '',
      assets: assets,
      describe: version.modVersion,
      minGameVersion: version.minGameVersion,
      gameVersionRanges: version.gameVersionRanges,
      downloadCount: version.downloadCount,
      sizeBytes: version.sizeBytes,
    );
  }

  /// 批量映射并过滤「已从仓库删除」的留档版本
  static List<ModRelease> listFromDataIndexVersions(
    Iterable<DataIndexModVersion> versions, {
    required bool isJava,
  }) => [
    for (final version in versions)
      if (!version.removed)
        ModRelease.fromDataIndexVersion(version, isJava: isJava),
  ];

  factory ModRelease.fromJson(Map<String, dynamic> json) =>
      _$ModReleaseFromJson(json);
}

/// 下载地址 → 文件名：能取到带后缀的 basename 就用它，否则按类型补后缀
String _assetNameOf(String url, String tag, {required bool isJava}) {
  final path = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  final basename = path.isEmpty ? '' : path.last;
  final lower = basename.toLowerCase();
  if (lower.endsWith('.jar') || lower.endsWith('.zip')) return basename;
  final safeTag = tag.replaceAll(RegExp(r'[^\w.\-]'), '_');
  if (safeTag.isNotEmpty) {
    return '$safeTag${isJava ? '.jar' : '.zip'}';
  }
  return isJava ? 'mod.jar' : 'mod.zip';
}
