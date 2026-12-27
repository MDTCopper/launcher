import 'package:json_annotation/json_annotation.dart';

part 'github_release.g.dart';

/// api.github 返回格式
@JsonSerializable()
class GithubApiRelease {
  final String name;

  @JsonKey(name: 'tag_name')
  final String tag;
  @JsonKey(name: 'published_at')
  final String releaseDate;
  final List<GithubApiReleaseAsset> assets;
  @JsonKey(name: 'body')
  final String describe;

  GithubApiRelease({
    required this.name,
    required this.tag,
    required this.releaseDate,
    required this.assets,
    required this.describe,
  });

  /// 返回指定后缀的 release asset（如 `.jar` / `.zip`）
  ///
  /// - `.jar`：对齐原版 Mindustry `ModsDialog.githubImportJavaMod` 选包规则——
  ///   优先 `dexed` 开头的 `.jar`，其余严格保持 GitHub API 返回顺序（不按体积排序），
  ///   避免 `claj-server.jar` 等体积更大的附属/服务端包排到前面
  /// - 其余后缀（如 `.zip`）：按体积从大到小排序
  List<GithubApiReleaseAsset> assetsOfType(String extension) {
    final ext = extension.toLowerCase();
    final matches = [
      for (final it in assets)
        if (it.name.toLowerCase().endsWith(ext)) it,
    ];
    if (ext == '.jar') {
      final dexed = <GithubApiReleaseAsset>[];
      final others = <GithubApiReleaseAsset>[];
      for (final it in matches) {
        if (it.name.toLowerCase().startsWith('dexed')) {
          dexed.add(it);
        } else {
          others.add(it);
        }
      }
      return [...dexed, ...others];
    }
    matches.sort((a, b) => b.size.compareTo(a.size));
    return matches;
  }
}

@JsonSerializable()
class GithubApiReleaseAsset {
  @JsonKey(name: "browser_download_url")
  final String url;
  final int size;
  @JsonKey(name: 'download_count')
  final int downloadCount;
  final String name;

  GithubApiReleaseAsset({
    required this.name,
    required this.url,
    required this.size,
    required this.downloadCount,
  });

  factory GithubApiReleaseAsset.fromJson(Map<String, dynamic> json) =>
      _$GithubApiReleaseAssetFromJson(json);
}
