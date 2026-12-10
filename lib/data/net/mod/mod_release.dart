import 'package:copper_launcher/core/app_constant.dart';
import 'package:json_annotation/json_annotation.dart';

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

  ModRelease({
    required super.name,
    required super.tag,
    required super.releaseDate,
    required super.assets,
    required super.describe,
    this.minGameVersion,
    this.gameVersionRanges = const [],
  });

  /// 数据索引版本 → 版本模型；下载地址按类型补成 `.jar` / `.zip` 文件名，
  /// 让下载任务里「按后缀选资产」的逻辑继续成立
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
