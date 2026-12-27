import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import '../core/app_constant.dart';
import '../core/app_paths.dart';
import '../util/format/string_cleaner.dart';
import '../util/io/copper_io.dart';
import '../util/io/git_refs.dart';
import '../util/io/log.dart';
import '../data/mindustry/mindustry.dart';
import 'payload_import.dart';

/// 加载器选择的**结果**（只表达"选了什么"，不负责落地）
///
/// 选择页只产出它；「下载 / 收进库」由调用方决定 —— 下载游戏那条路要把 loader 的下载
/// **并进本体下载任务**（带进度、失败可见），不能在选择页里偷偷下掉
class LoaderChoice {
  const LoaderChoice.library(String this.loaderPath)
    : remote = null,
      localFile = null,
      pickLocalFile = false,
      useNone = false;

  const LoaderChoice.download({required String tag, required String url})
    : loaderPath = null,
      remote = (tag: tag, url: url),
      localFile = null,
      pickLocalFile = false,
      useNone = false;

  /// 用户选了本地 jar：已经在界面上挑好文件了就带路径，
  /// 只表达"想去挑文件"时 [pickLocalFile] 为 true（挑文件要界面，得在 UI 层做）
  const LoaderChoice.localFile([String? path])
    : loaderPath = null,
      remote = null,
      localFile = path,
      pickLocalFile = path == null,
      useNone = false;

  const LoaderChoice.none()
    : loaderPath = null,
      remote = null,
      localFile = null,
      pickLocalFile = false,
      useNone = true;

  /// 库内已有的 loader 绝对路径
  final String? loaderPath;

  /// 远程待下载的版本
  final ({String tag, String url})? remote;

  /// 用户指定的本地 jar 路径（可能还没挑）
  final String? localFile;

  /// 只是想去挑本地文件（还没挑）
  final bool pickLocalFile;

  /// 不用加载器（原版启动）
  final bool useNone;

  /// 界面用的一句话：`Copper 0.1.2` / `Copper 0.1.2（下载）` / `本地 jar` / `原版 Jar`
  String get describe {
    if (useNone) return '原版 Jar';
    if (loaderPath case final path?) {
      return 'Copper ${LoaderLibrary.versionOf(File(path)) ?? ''}'.trim();
    }
    if (remote case final item?) return 'Copper ${item.tag}（下载）';
    return '本地 jar';
  }
}

/// 模组加载器库（`<数据根>/copper_loader/`）：loader jar 集中放这里，
/// 多个版本复用同一份，与本体库 [AppPaths.mindustrys] 是同一套思路
///
/// 现在只有 Copper 一家；以后接别的加载器时按同样的方式扩展（键是 loader 类型）
class LoaderLibrary {
  /// Copper 加载器的仓库：release 里的 `loader-<版本>.jar`（旧版为 `standalone-<版本>.jar` / `desktop-<版本>.jar`）
  /// 现已集成 Android 适配入口 `copper.wrapper.Main`，桌面与 Android JVM 后端共用同一份 loader jar
  static const String loaderRepo = 'MDTCopper/loader';

  /// loader jar 的下载地址（按产物命名规则拼，纯函数）
  ///
  /// loader 仓库的最新 release 产物名是 `loader-<tag>.jar`（已集成 Android loader-wrapper），
  /// 拿到 tag 就能拼出地址 —— 不用查 API
  @visibleForTesting
  static String desktopAssetUrlOf(String tag) =>
      '$githubCOM/$loaderRepo/releases/download/$tag/loader-$tag.jar';

  /// 查最新一版的桌面 loader；网络 / 解析失败返回 null
  static Future<({String tag, String url})?> fetchLatestDesktop() async {
    final releases = await fetchReleases(limit: 1);
    return releases.isEmpty ? null : releases.first;
  }

  /// 查远程可下的 loader 版本列表（新的在前）；失败返回空列表
  ///
  /// **先走 git ref 广告**（列 tag 不消耗 GitHub API 的匿名额度，额度打满时会 403，
  /// 那正是这个功能最容易挂的时候），拿不到再退 API（API 能拿到产物清单）
  static Future<List<({String tag, String url})>> fetchReleases({
    int limit = 10,
  }) async {
    try {
      final tags = await GitRefs.fetchTags(loaderRepo);
      final fromTags = releasesFromTags(tags, limit: limit);
      if (fromTags.isNotEmpty) return fromTags;
    } catch (e) {
      addLogAndPrint(
        .warning,
        '列加载器 tag 失败，改查 release 接口：${removeNewlines('$e')}',
        tag: 'Loader',
      );
    }

    try {
      final decoded = await fetchJsonBody(
        '$githubAPI/repos/$loaderRepo/releases?per_page=$limit',
      );
      return parseReleases(decoded);
    } catch (e) {
      addLogAndPrint(
        .warning,
        '查询加载器版本列表失败：${removeNewlines('$e')}',
        tag: 'Loader',
      );
      return const [];
    }
  }

  /// 从 tag 列表拼出可下载版本（纯函数）：支持数字版、预发布版（如 `0.2.0-alpha1` / `v0.2.0`）
  /// 以及滚动 `snapshot`，版本高的在前、取前 [limit] 个
  @visibleForTesting
  static List<({String tag, String url})> releasesFromTags(
    List<String> tags, {
    int limit = 10,
  }) {
    final versionTags = [
      for (final raw in tags)
        if (_isValidReleaseTag(raw.trim())) raw.trim(),
    ]..sort((a, b) => compareVersion(b, a));

    return [
      for (final tag in versionTags.take(limit))
        (tag: tag, url: desktopAssetUrlOf(tag)),
    ];
  }

  /// 接受 `0.2.0`、`v0.2.0`、`0.2.0-alpha1`、`0.2.0-snapshot` 等语义化/预发布版本
  static final RegExp _versionTagPattern = RegExp(
    r'^v?\d+(?:\.\d+)*(?:-[0-9A-Za-z][0-9A-Za-z.-]*)?$',
  );

  /// 识别 `standalone-` / `desktop-` / `copper-loader-` / `loader-` 等常见前缀
  static final RegExp _knownJarPrefixPattern = RegExp(
    r'^(?:standalone|desktop|copper[-_]?loader|loader)[-_]',
    caseSensitive: false,
  );

  /// 从任意文件名末尾提取版本号（含预发布后缀，如 `my-copper-0.2.0-alpha1` → `0.2.0-alpha1`）
  static final RegExp _trailingVersionPattern = RegExp(
    r'(?:^|[-_\s])v?(\d+(?:\.\d+)*(?:-[0-9A-Za-z][0-9A-Za-z.-]*)?)$',
  );

  static bool _isSnapshotTag(String value) => value.toLowerCase() == 'snapshot';

  static bool _isValidReleaseTag(String value) =>
      _isSnapshotTag(value) || _versionTagPattern.hasMatch(value);

  /// 归一化版本字符串：去首尾空白，去掉可选前导 `v`；`snapshot` 统一小写
  static String? normalizeVersion(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (_isSnapshotTag(trimmed)) return 'snapshot';
    if (!_versionTagPattern.hasMatch(trimmed)) return null;
    return trimmed.startsWith('v') || trimmed.startsWith('V')
        ? trimmed.substring(1)
        : trimmed;
  }

  /// 从 release JSON 里挑桌面产物（纯函数，便于用例覆盖）
  @visibleForTesting
  static ({String tag, String url})? parseDesktopAsset(dynamic json) {
    if (json is! Map) return null;
    final tag = json['tag_name'];
    final assets = json['assets'];
    if (tag is! String || assets is! List) return null;
    ({String tag, String url})? standaloneFallback;
    ({String tag, String url})? desktopFallback;
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = asset['name'];
      final url = asset['browser_download_url'];
      if (name is String && url is String && name.endsWith('.jar')) {
        if (name.startsWith('loader-')) {
          return (tag: tag, url: url);
        }
        if (standaloneFallback == null && name.startsWith('standalone-')) {
          standaloneFallback = (tag: tag, url: url);
        }
        if (desktopFallback == null && name.startsWith('desktop-')) {
          desktopFallback = (tag: tag, url: url);
        }
      }
    }
    return standaloneFallback ?? desktopFallback;
  }

  /// 从 release 列表 JSON 里挑出所有带桌面产物的版本（纯函数）
  @visibleForTesting
  static List<({String tag, String url})> parseReleases(dynamic json) {
    if (json is! List) return const [];
    return [for (final release in json) ?parseDesktopAsset(release)];
  }

  /// 库内已有的 loader 版本号集合（`loader-0.2.0.jar` / `loader-snapshot.jar` → `0.2.0` / `snapshot`）
  static Set<String> localVersions() => {
    for (final jar in list()) ?versionOf(jar),
  };

  /// 下载 Copper loader 到加载器库，返回库内文件的绝对路径
  ///
  /// 固定版本号且库里已有 `loader-<tag>.jar` 时默认直接复用；
  /// 滚动 `snapshot` 或显式传 [force] 为 true 时走临时文件原子覆盖，并清掉同版本旧前缀文件
  static Future<String> downloadDesktop({
    required String tag,
    required String url,
    bool force = false,
    CancelToken? cancelToken,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
  }) async {
    final libraryDir = Directory(AppPaths.copperLoader);
    await libraryDir.create(recursive: true);
    final target = File(p.join(libraryDir.path, 'loader-$tag.jar'));
    final shouldRedownload = force || _isSnapshotTag(tag);
    if (!shouldRedownload && await target.exists()) {
      onLog?.call(
        '复用加载器库缓存：loader-$tag.jar',
        level: DownloadLogLevel.success,
        detail: target.path,
      );
      return target.path;
    }

    final tempPath =
        '${target.path}.tmp.${DateTime.now().microsecondsSinceEpoch}';
    try {
      // 状态整份透出去（总大小 / 已下载 / 速度都在里面），调用方要显示具体进度
      await cio.download(
        url: url,
        savePath: tempPath,
        cancelToken: cancelToken,
        onStatus: onStatus,
        onLog: onLog,
      );
      await _replaceFileAtomically(File(tempPath), target);
    } catch (_) {
      final leftover = File(tempPath);
      if (await leftover.exists()) {
        try {
          await leftover.delete();
        } catch (_) {}
      }
      rethrow;
    }
    await _cleanupLegacySameVersionJars(
      libraryDir: libraryDir,
      version: normalizeVersion(tag) ?? tag,
      keepPath: target.path,
    );
    return target.path;
  }

  static Future<void> _replaceFileAtomically(File tempFile, File target) async {
    try {
      await tempFile.rename(target.path);
      return;
    } on FileSystemException {
      // Windows 上 rename 无法直接覆盖已存在文件：先删旧文件再改名
    }
    if (await target.exists()) {
      await target.delete();
    }
    await tempFile.rename(target.path);
  }

  /// 清理同版本的旧前缀产物（`standalone-<ver>.jar` / `desktop-<ver>.jar`），避免库内重复出现
  static Future<void> _cleanupLegacySameVersionJars({
    required Directory libraryDir,
    required String version,
    required String keepPath,
  }) async {
    if (!libraryDir.existsSync()) return;
    final canonicalKeep = p.canonicalize(keepPath);
    for (final entity in libraryDir.listSync()) {
      if (entity is! File) continue;
      if (!entity.path.toLowerCase().endsWith('.jar')) continue;
      if (p.canonicalize(entity.path) == canonicalKeep) continue;
      final name = p.basename(entity.path).toLowerCase();
      if (!name.startsWith('standalone-') && !name.startsWith('desktop-')) {
        continue;
      }
      if (versionOf(entity) != version) continue;
      try {
        await entity.delete();
        addLog(
          .info,
          '加载器库：已移除同版本旧产物 ${p.basename(entity.path)}',
          tag: 'Loader',
        );
      } catch (_) {}
    }
  }

  /// 收进库里：同名文件已存在就直接复用，否则复制过去
  ///
  /// 返回库内文件的**绝对路径**（调用方按记录形态存进版本里）
  static Future<String> importIntoLibrary(File source) async {
    final libraryDir = Directory(AppPaths.copperLoader);
    await libraryDir.create(recursive: true);
    final target = File(p.join(libraryDir.path, p.basename(source.path)));
    if (!await target.exists()) {
      await source.copy(target.path);
    }
    return target.path;
  }

  /// 本地导入 Copper loader jar：校验版本读得出来，收成 `loader-<版本>.jar`
  ///
  /// 版本以 jar 里 `version.properties` 的 `version`（及 `snapshot=true`）为准，
  /// 用户给的文件名不必带版本；返回库内路径，写进版本记录时再用 [storedPathForRecord] 转一次
  static Future<String> importDesktopJar(File source) async {
    final rawVersion = await readJarProperty(
      source.path,
      'version.properties',
      'version',
    );
    final snapshotFlag = await readJarProperty(
      source.path,
      'version.properties',
      'snapshot',
    );
    final normalized = normalizeVersion(rawVersion);
    if (normalized == null) {
      throw const PayloadImportException(
        '这个 jar 里读不到可用的 loader 版本（version.properties 的 version），'
        '不是 Copper 的桌面 loader',
      );
    }

    final isSnapshot = snapshotFlag?.trim().toLowerCase() == 'true';
    final effectiveVersion =
        isSnapshot && !normalized.toLowerCase().contains('snapshot')
        ? '$normalized-snapshot'
        : normalized;

    final targetPath = p.join(
      AppPaths.copperLoader,
      'loader-$effectiveVersion.jar',
    );
    await copyFileAtomically(source, targetPath);
    await _cleanupLegacySameVersionJars(
      libraryDir: Directory(AppPaths.copperLoader),
      version: effectiveVersion,
      keepPath: targetPath,
    );
    addLogAndPrint(
      .info,
      '加载器库：本地导入了 loader-$effectiveVersion.jar',
      tag: 'Loader',
    );
    return targetPath;
  }

  /// 版本记录的 `launcherPath` 该写什么形态：数据根里记相对路径，换盘 / 搬家后还能用
  static String storedPathForRecord(String libraryPath) =>
      AppPaths.toStoredPath(libraryPath);

  /// 库里现有的 loader jar（按文件名升序）
  static List<File> list() {
    final libraryDir = Directory(AppPaths.copperLoader);
    if (!libraryDir.existsSync()) return const [];
    final jars =
        libraryDir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.toLowerCase().endsWith('.jar'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return jars;
  }

  /// 没指定 loader 时的兜底：库里**版本最高**的那个
  static String? fallbackPath() => newestOf(list())?.path;

  /// 统计当前所有游戏实例正在引用的 loader jar 规范路径集合：
  /// - 显式指定了 `launcherPath` 的加载器实例引用对应文件；
  /// - 未显式指定 `launcherPath` 的加载器实例隐式引用库内最新版本 [newestOf]。
  static Set<String> referencedCanonicalPaths(
    Iterable<Mindustry> versions, {
    List<File>? jars,
  }) {
    final available = jars ?? list();
    final newest = newestOf(available);
    final referenced = <String>{};
    for (final version in versions) {
      if (!version.isViaLoader) continue;
      final resolved = version.resolvedLauncherPath;
      if (resolved != null && resolved.trim().isNotEmpty) {
        referenced.add(p.canonicalize(resolved));
      } else if (newest != null) {
        referenced.add(p.canonicalize(newest.path));
      }
    }
    return referenced;
  }

  /// 统计某个 loader jar 当前被多少个游戏实例引用
  static int referenceCountOf(
    File jar,
    Iterable<Mindustry> versions, {
    List<File>? jars,
  }) {
    final available = jars ?? list();
    final target = p.canonicalize(jar.path);
    final newest = newestOf(available);
    final newestCanonical = newest == null ? null : p.canonicalize(newest.path);
    var count = 0;
    for (final version in versions) {
      if (!version.isViaLoader) continue;
      final resolved = version.resolvedLauncherPath;
      if (resolved != null && resolved.trim().isNotEmpty) {
        if (p.canonicalize(resolved) == target) count++;
      } else if (newestCanonical != null && newestCanonical == target) {
        count++;
      }
    }
    return count;
  }

  /// 清理加载器库中所有无任何游戏实例引用的 loader jar，返回成功删除的文件列表
  static Future<List<File>> cleanupUnreferencedJars(
    Iterable<Mindustry> versions,
  ) async {
    final jars = list();
    if (jars.isEmpty) return const [];
    final referenced = referencedCanonicalPaths(versions, jars: jars);
    final deleted = <File>[];
    for (final jar in jars) {
      if (referenced.contains(p.canonicalize(jar.path))) continue;
      if (await deleteJar(jar)) {
        deleted.add(jar);
      }
    }
    return deleted;
  }

  /// 当某个实例释放了对 loader 的引用（删除实例、切换 loader 版本、切回原版等）时调用：
  /// 若该被释放的 loader 引用数归零，则自动尝试清理库内**所有**无引用版本。
  static Future<List<File>> cleanupIfDroppedToZero({
    required String? previousLauncherPath,
    required Iterable<Mindustry> versions,
    bool wasImplicitFallback = false,
  }) async {
    final jars = list();
    if (jars.isEmpty) return const [];
    final referenced = referencedCanonicalPaths(versions, jars: jars);

    bool droppedToZero = false;
    if (previousLauncherPath != null && previousLauncherPath.trim().isNotEmpty) {
      droppedToZero = !referenced.contains(p.canonicalize(previousLauncherPath));
    } else if (wasImplicitFallback) {
      final newest = newestOf(jars);
      if (newest != null) {
        droppedToZero = !referenced.contains(p.canonicalize(newest.path));
      }
    }
    if (!droppedToZero) return const [];
    return cleanupUnreferencedJars(versions);
  }

  /// 从库内文件里挑版本最高的（纯函数）
  static File? newestOf(List<File> jars) {
    if (jars.isEmpty) return null;
    final sorted = [...jars]..sort(_compareJarPreference);
    return sorted.last;
  }

  /// 同版本时优先新版统一命名 `loader-*.jar`，其次 `standalone-*.jar`，最后旧版 `desktop-*.jar`
  static int _compareJarPreference(File a, File b) {
    final byVersion = compareVersion(versionOf(a), versionOf(b));
    if (byVersion != 0) return byVersion;
    return _prefixRank(a).compareTo(_prefixRank(b));
  }

  static int _prefixRank(File jar) {
    final name = p.basename(jar.path).toLowerCase();
    if (name.startsWith('loader-')) return 3;
    if (name.startsWith('standalone-')) return 2;
    if (name.startsWith('desktop-')) return 1;
    return 0;
  }

  /// 比较两个 loader 版本号：
  /// - 解析不出版本（`null`）排最前
  /// - 滚动 `snapshot` 视为最新，排在所有数字版本之后
  /// - 数字段逐段比较（忽略可选前导 `v`）；数字段相同时，正式版 > 预发布版（带 `-xxx`）
  static int compareVersion(String? a, String? b) {
    final left = normalizeVersion(a);
    final right = normalizeVersion(b);
    if (left == null || right == null) {
      if (left == right) return 0;
      return left == null ? -1 : 1;
    }
    if (left == right) return 0;
    if (left == 'snapshot') return 1;
    if (right == 'snapshot') return -1;

    final leftDash = left.indexOf('-');
    final rightDash = right.indexOf('-');
    final leftCore = leftDash >= 0 ? left.substring(0, leftDash) : left;
    final rightCore = rightDash >= 0 ? right.substring(0, rightDash) : right;
    final leftPre = leftDash >= 0 ? left.substring(leftDash + 1) : null;
    final rightPre = rightDash >= 0 ? right.substring(rightDash + 1) : null;

    final leftNums = leftCore.split('.').map(int.tryParse).toList();
    final rightNums = rightCore.split('.').map(int.tryParse).toList();
    final len = leftNums.length > rightNums.length
        ? leftNums.length
        : rightNums.length;
    for (var i = 0; i < len; i++) {
      final l = i < leftNums.length ? (leftNums[i] ?? 0) : 0;
      final r = i < rightNums.length ? (rightNums[i] ?? 0) : 0;
      if (l != r) return l.compareTo(r);
    }

    if (leftPre == null && rightPre == null) return 0;
    if (leftPre == null) return 1; // 正式版高于同数字预发布版
    if (rightPre == null) return -1;
    return _comparePrerelease(leftPre, rightPre);
  }

  static int _comparePrerelease(String a, String b) {
    final leftTokens = RegExp(r'\d+|[A-Za-z]+').allMatches(a).map((m) => m.group(0)!).toList();
    final rightTokens = RegExp(r'\d+|[A-Za-z]+').allMatches(b).map((m) => m.group(0)!).toList();
    final len = leftTokens.length < rightTokens.length
        ? leftTokens.length
        : rightTokens.length;
    for (var i = 0; i < len; i++) {
      final lNum = int.tryParse(leftTokens[i]);
      final rNum = int.tryParse(rightTokens[i]);
      if (lNum != null && rNum != null) {
        if (lNum != rNum) return lNum.compareTo(rNum);
      } else {
        final cmp = leftTokens[i].toLowerCase().compareTo(
          rightTokens[i].toLowerCase(),
        );
        if (cmp != 0) return cmp;
      }
    }
    return leftTokens.length.compareTo(rightTokens.length);
  }

  /// 取可用的 loader：优先 [recordedPath] 指定的（文件真在才算），其次库里版本最高的
  static String? usablePath(String? recordedPath) {
    if (recordedPath != null && File(recordedPath).existsSync()) {
      return recordedPath;
    }
    return fallbackPath();
  }

  /// 删除加载器库里的单个 loader jar
  static Future<bool> deleteJar(File jar) async {
    if (!jar.existsSync()) return false;
    try {
      await jar.delete();
      addLogAndPrint(.info, '加载器库：已删除 ${p.basename(jar.path)}', tag: 'Loader');
      return true;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '加载器库：删除 ${p.basename(jar.path)} 失败：${removeNewlines('$error')}',
        tag: 'Loader',
      );
      return false;
    }
  }

  /// 从文件名里读 loader 版本：
  /// - `loader-0.2.0.jar`（及旧版 `standalone-0.2.0.jar` / `desktop-0.1.1.jar`）→ `0.2.0` / `0.1.1`
  /// - `loader-snapshot.jar`（及旧版 `standalone-snapshot.jar` / `desktop-snapshot.jar`）→ `snapshot`
  /// - `loader-0.2.0-snapshot.jar` / `loader-0.2.0-alpha1.jar` → `0.2.0-snapshot` / `0.2.0-alpha1`
  /// - `loader-v0.2.0.jar` → `0.2.0`
  ///
  /// 取不到就返回 null
  static String? versionOf(File loader) {
    final name = p.basenameWithoutExtension(loader.path).trim();
    if (name.isEmpty) return null;

    // 1. 先剥离常见前缀（standalone- / desktop- / copper-loader- / loader-）
    final stripped = name.replaceFirst(_knownJarPrefixPattern, '');
    final direct = normalizeVersion(stripped);
    if (direct != null) return direct;

    // 2. 兜底匹配任意自定义文件名末尾的版本号或 snapshot 标记
    if (RegExp(r'(?:^|[-_\s])snapshot$', caseSensitive: false).hasMatch(name)) {
      return 'snapshot';
    }
    final trailing = _trailingVersionPattern.firstMatch(name)?.group(1);
    return normalizeVersion(trailing);
  }
}
