import 'dart:convert';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/mindustry_download_task.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';

/// GitHub 走 API 认这个 UA（与下载页的 `gameDownloadHeaders` 同义；那几个在 UI 层）
const _defaultHeaders = {'User-Agent': 'MindustryDownloader'};

/// 从一页官方 release 里挑出云包记的那个游戏版本
///
/// 云包里记的是**发布号**（`v160.5`）与启动器内部的 tag（`v8 Build 160.5`）——
/// 前者才是 GitHub 的 tag，所以先按发布号对，顺手也认一下 tag
/// 比较时忽略大小写与开头那个 `v`（`160.5` / `V160.5` 都算）
MindustryRelease? pickGameRelease(
  Iterable<MindustryRelease> releases,
  CloudGameInfo game,
) {
  final wantedRelease = _normalize(game.release);
  final wantedTag = _normalize(game.tag);
  if (wantedRelease.isEmpty && wantedTag.isEmpty) return null;
  for (final release in releases) {
    final tag = _normalize(release.tag);
    if (tag.isEmpty) continue;
    if (tag == wantedRelease || tag == wantedTag) return release;
  }
  return null;
}

/// 云存档同步时目标本体文件类型的决策结果
///
/// 规则：
/// - 桌面端只运行 `.jar`（即使云端标记为 `.apk` 也会自动转为 `.jar`）；
/// - 手机端（Android）若云存档依赖 CopperLoader（强约束），必须走 `.jar` + 安卓桥；
/// - 手机端若云存档是桌面端上传的原版存档（`isDesktopOrigin == true`，无移动端偏好），
///   默认推荐 `.apk`（ART 直跑），同时允许手动切 `.jar`；
/// - 手机端若云存档带有移动端标记（`[apk]` / `[jar]`），默认沿用该标记并支持转换。
class CloudBodyFormatPlan {
  const CloudBodyFormatPlan({
    required this.defaultFormat,
    required this.taggedFormat,
    required this.requiresBridgeForLoader,
    required this.recommendsApkOnAndroid,
    required this.canUseApk,
    this.isDesktopOriginTag = false,
  });

  /// 同步时默认选中的本体文件类型
  final GameBodyFormat defaultFormat;

  /// 云存档本身记录的文件类型（旧存档未标记时为 null）
  final GameBodyFormat? taggedFormat;

  /// 是否因依赖 CopperLoader 而需要安卓桥（`.jar`）
  final bool requiresBridgeForLoader;

  /// 在 Android 上是否向用户推荐转为 `.apk`（原版 / 非 CopperLoader）
  final bool recommendsApkOnAndroid;

  /// 当前平台 + 存档组合是否允许使用 `.apk`
  final bool canUseApk;

  /// 云端标记是否来自桌面端原版上传（无移动端偏好，手机端据此推荐 APK）
  final bool isDesktopOriginTag;
}

/// 根据云存档标记与当前平台决定默认文件类型与推荐提示
CloudBodyFormatPlan resolveCloudBodyFormatPlan({
  required GameBodyFormat? taggedFormat,
  required bool requiresCopperLoader,
  required bool isAndroid,
  bool isDesktopOrigin = false,
}) {
  if (!isAndroid) {
    return CloudBodyFormatPlan(
      defaultFormat: GameBodyFormat.jar,
      taggedFormat: taggedFormat,
      requiresBridgeForLoader: false,
      recommendsApkOnAndroid: false,
      canUseApk: false,
      isDesktopOriginTag: isDesktopOrigin,
    );
  }
  if (requiresCopperLoader) {
    return CloudBodyFormatPlan(
      defaultFormat: GameBodyFormat.jar,
      taggedFormat: taggedFormat,
      requiresBridgeForLoader: true,
      recommendsApkOnAndroid: false,
      canUseApk: false,
      isDesktopOriginTag: isDesktopOrigin,
    );
  }
  // 桌面端原版上传的 [pc·jar] 不代表手机端必须走桥：手机端默认推荐 APK
  final defaultOnAndroid = isDesktopOrigin
      ? GameBodyFormat.apk
      : (taggedFormat ?? GameBodyFormat.apk);
  return CloudBodyFormatPlan(
    defaultFormat: defaultOnAndroid,
    taggedFormat: taggedFormat,
    requiresBridgeForLoader: false,
    recommendsApkOnAndroid: true,
    canUseApk: true,
    isDesktopOriginTag: isDesktopOrigin,
  );
}

/// 查到本体版本后准备出来的下载任务：交给调用方决定是排进任务抽屉还是就地跑
class GameVersionPrep {
  const GameVersionPrep({
    this.task,
    this.failure,
    this.missingApkSource = false,
  });

  final MindustryDownloadTask? task;

  /// 没准备出来的原因（给人看）
  final String? failure;

  /// 目标要求下载 `.apk` 但当前尚未接入在线 APK 获取源
  final bool missingApkSource;
}

/// 查到云包记的那个本体版本、把下载任务准备好（**不启动**）
///
/// [targetFormat] 指定目标本体类型（默认走桌面版 `.jar`；显式传 `.apk` 时因暂无在线 APK 获取源会
/// 返回 [GameVersionPrep.missingApkSource] = true，由调用方复用本地/已安装 APK 或转为 `.jar`）
Future<GameVersionPrep> prepareGameVersion({
  required CloudGameInfo game,
  GameBodyFormat? targetFormat,
  Map<String, String> headers = _defaultHeaders,
  void Function(String status)? onStatus,
  bool? isolation,
}) async {
  if (targetFormat == GameBodyFormat.apk) {
    return const GameVersionPrep(
      failure: '目前暂未接入在线 APK 获取源，可导入手机已安装/本地 APK，或转换为 JAR（安卓桥）自动下载',
      missingApkSource: true,
    );
  }
  onStatus?.call('读取游戏本体版本列表');
  final releases = await _loadReleases(headers);
  if (releases == null) {
    return const GameVersionPrep(failure: '版本列表拿不到：国内清单和官方 API 都失败了');
  }

  final release = pickGameRelease(releases, game);
  if (release == null) {
    return const GameVersionPrep(failure: '版本列表里没有这个版本（可能太旧）');
  }
  return GameVersionPrep(
    task: MindustryDownloadTask(
      mindustryMeta: release,
      tag: release.tag,
      isolation: isolation,
    ),
  );
}

/// 按下载设置里的来源策略取版本清单：国内 manifest 优先，失败退官方 API
///
/// 与下载页同一套顺序 —— 国内清单的下载地址直接指向 file.mdtbbs.cn
Future<List<MindustryRelease>?> _loadReleases(
  Map<String, String> headers,
) async {
  final strategy = config.setting.downloadOptions.bodySource;
  final tryDomestic = strategy != BodySourceStrategy.githubOnly;
  final tryGithub = strategy != BodySourceStrategy.domesticOnly;
  final domesticFirst = strategy != BodySourceStrategy.githubFirst;

  if (tryDomestic && domesticFirst) {
    final releases = await _fetchManifest(headers);
    if (releases != null) return releases;
  }
  if (tryGithub) {
    final releases = await _fetchGithub(headers);
    if (releases != null) return releases;
  }
  if (tryDomestic && !domesticFirst) {
    final releases = await _fetchManifest(headers);
    if (releases != null) return releases;
  }
  return null;
}

Future<List<MindustryRelease>?> _fetchManifest(
  Map<String, String> headers,
) async {
  try {
    final response = await cio.get<String>(
      mindustryManifestUrl,
      headers: headers,
      responseType: ResponseType.plain,
    );
    return parseMindustryManifest(response.data ?? '');
  } on Object catch (error) {
    addLogAndPrint(.warning, '读国内版本清单失败：$error', tag: 'Cloud');
    return null;
  }
}

Future<List<MindustryRelease>?> _fetchGithub(
  Map<String, String> headers,
) async {
  try {
    // 不能直接 `cio.get<List>`：dio 只在 content-type 是 JSON 时才解，镜像节点
    // 有时回 HTML 错误页 ⇒ 拿原始串自己解（与下载页同一套防御）
    final response = await cio.get<String>(
      '$githubMindustryUrl?per_page=$mindustryVersionPageSize',
      headers: headers,
      responseType: ResponseType.plain,
    );
    final decoded = jsonDecode('${response.data}');
    if (decoded is! List) {
      throw const FormatException('本体 release 列表不是数组');
    }
    return [
      for (final item in decoded)
        if (item is Map)
          MindustryRelease.fromGithubJson(item.cast<String, dynamic>()),
    ];
  } on Object catch (error) {
    addLogAndPrint(.warning, '读官方版本列表失败：$error', tag: 'Cloud');
    return null;
  }
}

/// 把云包里那个游戏版本装回来：拉一页官方 release → 按发布号找 → 起下载任务
///
/// **返回 null = 已经排进下载队列**；返回字符串 = 没排上，内容是给人看的原因
/// 只装**本体**：云包里的 `loaderVersion` 不在这条路上处理（加载器在版本设置里换 / 补）
Future<String?> installGameVersion({
  required CloudGameInfo game,
  Map<String, String> headers = _defaultHeaders,
  void Function(String status)? onStatus,
  bool? isolation,
}) async {
  final prep = await prepareGameVersion(
    game: game,
    headers: headers,
    onStatus: onStatus,
    isolation: isolation,
  );
  final task = prep.task;
  if (task == null) return prep.failure;
  addTask(task);
  addLogAndPrint(.info, '补全游戏版本：${task.tag}', tag: 'Cloud');
  return null;
}

String _normalize(String value) =>
    value.trim().toLowerCase().replaceFirst(RegExp('^v'), '');
