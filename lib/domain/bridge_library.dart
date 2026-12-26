import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/git_refs.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/version_strings.dart' as version_strings;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

part 'bridge_library_natives.dart';

/// Android 桥的**库形态**（`<数据根>/bridge/`）：JRE / 桥 jar / 适配层集中放这里，
/// 多版本复用同一份，与 LoaderLibrary 是同一套思路
///
/// 库里可以有多份桥、多份适配层，**用哪一份由 `runtime.json` 的钉版本决定**
/// （没钉就自动挑）：[selectedBridgeJar] 与 [selectedLoaderWrapper] 是唯一的选法，
/// 调用方不要再按文件名猜版本
///
/// 装：查最新一版 → 下 JRE（两个包）/ arc 原生库 / bridge.jar → 校验齐不齐。
/// 首次运行时装（装完才让进主页）。**换载荷要先删旧文件**：桥会把 `.so` 改成
/// 可执行 + 只读，原地覆盖写不进去（《android-bridge 使用文档》§3.7）
/// 运行环境安装阶段：用于界面准确切换步骤与清空上一阶段的下载进度
enum BridgeInstallStep { jre, bridge }

class BridgeLibrary {
  BridgeLibrary._();

  /// 上次装桥时的启动器构建号：APK 更新后宿主类的编译期桥可能已变，
  /// 旧运行期 bridge.jar 必须重装，否则会出现 NoSuchFieldError
  static String get bridgeBuildMarkerPath =>
      p.join(AppPaths.bridge, '.launcher-build');

  static bool bridgeBuildMatches() {
    try {
      final marker = File(bridgeBuildMarkerPath);
      return marker.existsSync() &&
          marker.readAsStringSync().trim() == '$appBuildNumber';
    } catch (_) {
      return false;
    }
  }

  static bool needsRuntimeRefresh() => !bridgeBuildMatches();

  static void _writeBridgeBuildMarker() {
    try {
      File(bridgeBuildMarkerPath).writeAsStringSync('$appBuildNumber');
    } catch (_) {
      // 写不进去下次会再装一次，不影响本次启动
    }
  }

  /// 库内已有的桥版本（`bridge-<tag>.jar` 的 tag，含 snapshot），版本高的在前
  ///
  /// [bridgeDirPath] 只为用例注入，正常走 [AppPaths.bridge]
  static List<String> localBridgeTags({String? bridgeDirPath}) {
    final bridgeDir = Directory(bridgeDirPath ?? AppPaths.bridge);
    if (!bridgeDir.existsSync()) return const [];
    final tags = [
      for (final entity in bridgeDir.listSync())
        if (entity is File) ?BridgePayload.bridgeTagOf(entity.path),
    ]..sort((a, b) => BridgePayload.compareVersionTags(b, a));
    return tags;
  }

  /// 当前选中的桥版本：runtime.json 里钉住的版本在库里就用它，否则用最新已装
  ///
  /// 钉的版本被清掉 / 从没装过时静默回落到最新；一份都没装返回 null
  static String? selectedBridgeTag({String? bridgeDirPath}) {
    final tags = localBridgeTags(bridgeDirPath: bridgeDirPath);
    if (tags.isEmpty) return null;
    final pinned = BridgeRuntimeOptions.load(
      bridgeDirPath: bridgeDirPath,
    ).bridgeTag;
    if (pinned != null && tags.contains(pinned)) return pinned;
    return tags.first;
  }

  /// 当前选中的那份桥 jar；一份都没装返回 null
  static File? selectedBridgeJar({String? bridgeDirPath}) {
    final tag = selectedBridgeTag(bridgeDirPath: bridgeDirPath);
    if (tag == null) return null;
    return File(
      p.join(
        bridgeDirPath ?? AppPaths.bridge,
        BridgePayload.bridgeJarFileName(tag),
      ),
    );
  }

  /// 钉住桥版本（[tag] 为 null = 跟随最新）：只写 runtime.json，不动库里的文件
  static Future<void> selectBridgeTag(
    String? tag, {
    String? bridgeDirPath,
  }) async {
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    options.bridgeTag = tag;
    await options.save(bridgeDirPath: bridgeDirPath);
  }

  /// 库内已有的适配层 jar，版本高的在前
  static List<File> _localWrapperJars({String? bridgeDirPath}) {
    final bridgeDir = Directory(bridgeDirPath ?? AppPaths.bridge);
    if (!bridgeDir.existsSync()) return const [];
    final jars =
        [
          for (final entity in bridgeDir.listSync())
            if (entity is File &&
                _wrapperJarPattern.hasMatch(p.basename(entity.path)))
              entity,
        ]..sort(
          (a, b) => BridgePayload.compareVersionTags(
            wrapperVersionOf(b),
            wrapperVersionOf(a),
          ),
        );
    return jars;
  }

  /// 库内已有的适配层版本（`loader-wrapper-<版本>.jar` 的版本），版本高的在前
  static List<String> localWrapperVersions({String? bridgeDirPath}) => [
    for (final wrapper in _localWrapperJars(bridgeDirPath: bridgeDirPath))
      ?wrapperVersionOf(wrapper),
  ];

  /// 从文件名读适配层版本：`.../loader-wrapper-0.1.2.jar` → `0.1.2`
  static String? wrapperVersionOf(File wrapper) =>
      _wrapperJarPattern.firstMatch(p.basename(wrapper.path))?.group(1);

  static final RegExp _wrapperJarPattern = RegExp(
    r'^loader-wrapper-(\d+(?:\.\d+)*)\.jar$',
  );

  /// 当前选中的适配层 jar：钉住的版本在库里就用它，否则用库里最新的那份
  ///
  /// 不再按 loader 版本挑兼容：wrapper 是薄适配层，自适配任意 loader 版本，
  /// 读两份 jar 的版本属性再比对只会多两次 IO 和一张误报
  static File? selectedLoaderWrapper({String? bridgeDirPath}) {
    final jars = _localWrapperJars(bridgeDirPath: bridgeDirPath);
    if (jars.isEmpty) return null;

    final pinned = BridgeRuntimeOptions.load(
      bridgeDirPath: bridgeDirPath,
    ).wrapperVersion;
    if (pinned != null) {
      for (final wrapper in jars) {
        if (wrapperVersionOf(wrapper) == pinned) return wrapper;
      }
    }
    return jars.first;
  }

  /// 从按版本倒序的适配层里挑第一份与桌面 loader 兼容的（纯函数）
  ///
  /// 只按 jar 里记的 `loaderVersion` 与桌面 loader 版本是否相同判；
  /// 当前选法已不按 loader 版本比对，这个函数只为既有用例保留
  @visibleForTesting
  static File? pickWrapperForLoader({
    required List<File> wrappers,
    required Map<String, String?> wrapperLoaderVersions,
    required String? desktopLoaderVersion,
  }) {
    for (final wrapper in wrappers) {
      final wrapperLoaderVersion = wrapperLoaderVersions[wrapper.path];
      if (wrapperLoaderVersion == null || desktopLoaderVersion == null) {
        continue;
      }
      if (wrapperLoaderVersion.trim() == desktopLoaderVersion.trim()) {
        return wrapper;
      }
    }
    return null;
  }

  /// 钉住适配层版本（[version] 为 null = 自动用库里最新的）：只写 runtime.json
  static Future<void> selectLoaderWrapperVersion(
    String? version, {
    String? bridgeDirPath,
  }) async {
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    options.wrapperVersion = version;
    await options.save(bridgeDirPath: bridgeDirPath);
  }

  /// 查桥的最新版本（**版本号形态的 tag**，不要 snapshot：快照每次 push 都会变）
  ///
  /// 先走 git ref 广告（不吃 GitHub API 匿名额度），拿不到再退 release 接口
  static Future<({String tag, String url})?> fetchLatestBridge() async {
    try {
      final tags = await GitRefs.fetchTags(BridgePayload.bridgeRepo);
      final tag = BridgePayload.newestVersionTag(tags);
      if (tag != null) {
        return (tag: tag, url: BridgePayload.bridgeJarUrl(tag: tag));
      }
      // 一个版本号 tag 都没有（桥仓库现在就是这样，只有 snapshot）：用快照
      return (
        tag: BridgePayload.bridgeSnapshot,
        url: BridgePayload.bridgeJarUrl(),
      );
    } catch (error) {
      addLogAndPrint(
        .warning,
        '列桥的 tag 失败，改查 release 接口：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
    }

    try {
      final decoded = await fetchJsonBody(
        '$githubAPI/repos/${BridgePayload.bridgeRepo}/releases?per_page=10',
      );
      return parseLatestRelease(decoded);
    } catch (error) {
      addLogAndPrint(
        .warning,
        '查询桥版本失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      return null;
    }
  }

  /// 从 release 列表里挑一个可下的桥 jar（纯函数）
  ///
  /// **优先版本号发行版**（`bridge-0.1.3.jar`，挑版本最高的）；一个都没有才退回
  /// `bridge-snapshot.jar` —— 它也是正式 release，只是每次 push 会重建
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
        final tag = _tagOfBridgeAsset(name);
        if (tag == null) continue;
        if (tag == BridgePayload.bridgeSnapshot) {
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

  /// `bridge-0.1.3.jar` → `0.1.3`、`bridge-snapshot.jar` → `snapshot`；
  /// 其它命名返回 null
  static String? _tagOfBridgeAsset(String name) {
    if (name == 'bridge-${BridgePayload.bridgeSnapshot}.jar') {
      return BridgePayload.bridgeSnapshot;
    }
    return RegExp(r'^bridge-(\d+(?:\.\d+)*)\.jar$').firstMatch(name)?.group(1);
  }

  /// 装一份能跑的载荷，返回落点（调用方用 `missingFiles()` 复核一遍）
  ///
  /// [bridgeTag] 不给就查最新一版；[onStatus] 给界面看的一句话，[onProgress]
  /// 拿整份下载状态（总大小 / 已下载 / 速度）
  static Future<BridgePayloadPaths> install({
    required String abi,
    required String arcRef,
    String? bridgeTag,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) async {
    final runtimeTag = await installRuntime(
      abi: abi,
      bridgeTag: bridgeTag,
      cancelToken: cancelToken,
      onStatus: onStatus,
      onProgress: onProgress,
    );
    final arcLibNames = await installArcNatives(
      arcRef: arcRef,
      abi: abi,
      cancelToken: cancelToken,
      onStatus: onStatus,
    );

    return BridgePayload.pathsFor(
      abi: abi,
      arcRef: arcRef,
      arcLibNames: arcLibNames,
      jreDirPath: JreLibrary.selectedJreRoot(),
      bridgeTag: runtimeTag,
    );
  }

  /// 装**与游戏版本无关**的那份：JRE + 桥 jar，返回实际用的桥版本
  ///
  /// 首次运行的安装页只装它（arc 原生库跟着具体游戏版本走，见 [installArcNatives]）；
  /// [force] 为 true 时不管本地是不是齐的都重下（设置页的「重装」用它）
  static Future<String> installRuntime({
    required String abi,
    String? bridgeTag,
    bool force = false,
    BridgeRuntimeOptions? runtimeOptions,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
    void Function(BridgeInstallStep step)? onStep,
  }) async {
    final packageName = BridgePayload.jrePackageFor(abi);
    if (packageName == null) {
      throw StateError('不支持的设备 ABI：$abi（JRE 只有 arm64 / arm / x86_64 分包）');
    }

    final options = runtimeOptions ?? BridgeRuntimeOptions.load();
    var tag = bridgeTag ?? options.bridgeTag;
    if (tag == null) {
      final latest = await fetchLatestBridge();
      if (latest == null) throw StateError('查不到桥的可用版本');
      tag = latest.tag;
    }

    await Directory(AppPaths.bridge).create(recursive: true);
    onStep?.call(BridgeInstallStep.jre);
    await installJre(
      abi: abi,
      force: force,
      runtimeOptions: options,
      cancelToken: cancelToken,
      onStatus: onStatus,
      onProgress: onProgress,
    );
    onStep?.call(BridgeInstallStep.bridge);
    await installBridgeJar(
      tag: tag,
      force: force || needsRuntimeRefresh(),
      cancelToken: cancelToken,
      onStatus: onStatus,
      onProgress: onProgress,
    );
    _writeBridgeBuildMarker();

    return tag;
  }

  /// 首次运行的「装没装完」检查（**不联网**）：JRE 两个包都在 + 桥 jar 在
  ///
  /// JRE 的落点与选择由 [JreLibrary] 定（多版本里有选中那份；只剩旧装法就用旧目录）
  ///
  /// [bridgeDirPath] 只为用例注入，正常走 [AppPaths.bridge]
  static bool isRuntimeReady({String? bridgeDirPath}) {
    final hasJre = JreLibrary.isReady(bridgeDirPath: bridgeDirPath);
    final bridgeJar = selectedBridgeJar(bridgeDirPath: bridgeDirPath);
    if (!hasJre || bridgeJar == null) return false;
    // 用例注入目录不依赖启动器构建号；真机要保证运行期桥与本 APK 编译期桥匹配
    if (bridgeDirPath != null) return true;
    return bridgeBuildMatches();
  }

  /// 只装 Java 运行环境（设置页那一行用；门禁与一键走 [installRuntime]）
  ///
  /// [version] 不给就用钉住的 Java 大版本；都没钉就跟随上游最新的 `jre<版本>`。
  /// [force] 为 true 时无条件重下
  static Future<void> installJre({
    required String abi,
    String? version,
    bool force = false,
    BridgeRuntimeOptions? runtimeOptions,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) async {
    if (BridgePayload.jrePackageFor(abi) == null) {
      throw StateError('不支持的设备 ABI：$abi（JRE 只有 arm64 / arm / x86_64 分包）');
    }
    await _installJre(
      abi: abi,
      pinnedVersion:
          version ?? (runtimeOptions ?? BridgeRuntimeOptions.load()).jreVersion,
      force: force,
      cancelToken: cancelToken,
      onStatus: onStatus,
      onProgress: onProgress,
    );
  }

  /// 只装桥 jar（[tag] 不给就用钉住的版本，都没钉就查最新一版）
  static Future<String> installBridgeJar({
    String? tag,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) async {
    var target = tag ?? BridgeRuntimeOptions.load().bridgeTag;
    if (target == null) {
      final latest = await fetchLatestBridge();
      if (latest == null) throw StateError('查不到桥的可用版本');
      target = latest.tag;
    }

    await Directory(AppPaths.bridge).create(recursive: true);
    await _installBridgeJar(
      tag: target,
      force: force,
      cancelToken: cancelToken,
      onStatus: onStatus,
      onProgress: onProgress,
    );
    _writeBridgeBuildMarker();
    return target;
  }

  /// 只装模组加载器适配层（走 mod 时才用得上；不装上也不影响原版启动）
  ///
  /// [version] 不给就用钉住的版本，都没钉才用内置的默认版本
  static Future<String> installLoaderWrapper({
    String? version,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) async {
    var targetVersion = version ?? BridgeRuntimeOptions.load().wrapperVersion;
    if (targetVersion == null) {
      final remoteVersions = await fetchLoaderWrapperVersions();
      targetVersion = remoteVersions.isNotEmpty
          ? remoteVersions.first
          : BridgePayload.loaderWrapperVersion;
    }
    final target = File(
      BridgePayload.loaderWrapperJarFilePath(version: targetVersion),
    );
    await target.parent.create(recursive: true);

    if (target.existsSync()) {
      if (!force) {
        onStatus?.call('模组加载器适配层已就绪');
        return target.path;
      }
      // 桥会把载荷改成只读，重装要先把旧文件删掉（原地覆盖写不进去）
      try {
        target.deleteSync();
      } catch (error) {
        addLogAndPrint(
          .warning,
          '删旧的模组加载器适配层失败：${removeNewlines('$error')}',
          tag: 'Bridge',
        );
      }
    }

    onStatus?.call('正在下载模组加载器适配层…');
    await cio.download(
      url: BridgePayload.loaderWrapperJarUrl(version: targetVersion),
      savePath: target.path,
      cancelToken: cancelToken,
    );
    addLogAndPrint(
      .info,
      'Android 桥：模组加载器适配层装好了'
      '（${wrapperVersionOf(target) ?? BridgePayload.loaderWrapperVersion}）',
      tag: 'Bridge',
    );
    return target.path;
  }

  /// 本地导入桥 jar：校验像个 jar，落到 `bridge-<tag>.jar`
  ///
  /// [tag] 不给就从文件名读（`bridge-0.1.3.jar` / `0.1.3.jar` / `bridge-snapshot.jar`）；
  /// 与联网安装一样记下启动器构建号，[isRuntimeReady] 才认这份载荷
  static Future<String> importBridgeJar(File source, {String? tag}) async {
    final entries = await readJarEntryNames(source.path);
    final looksLikeBridge =
        entries.contains('META-INF/MANIFEST.MF') &&
        entries.any((name) => name.endsWith('.class'));
    if (!looksLikeBridge) {
      throw const PayloadImportException(
        '这个 jar 不像是桥：里面缺 MANIFEST.MF 或 class 文件',
      );
    }

    final resolvedTag = _bridgeTagOf(tag ?? p.basename(source.path));
    if (resolvedTag == null) {
      throw const PayloadImportException(
        '读不出桥的版本：文件名要写成 bridge-<版本>.jar（如 bridge-0.1.3.jar），'
        '或导入时指定版本',
      );
    }

    final targetPath = BridgePayload.bridgeJarFilePath(resolvedTag);
    await copyFileAtomically(source, targetPath);
    _writeBridgeBuildMarker();
    addLogAndPrint(.info, 'Android 桥：本地导入了桥 $resolvedTag', tag: 'Bridge');
    return targetPath;
  }

  /// 本地导入 Java 运行环境：压缩包（zip / tar.xz）或已经解压好的目录
  ///
  /// 主体在 [JreLibrary.importJre]（落到 `bridge/java/<Java 大版本>/`，验过才换，失败保留旧）；
  /// [version] 不给就按导入内容里的 `release` 文件 / 目录名认版本
  static Future<String> importJre(
    String sourcePath, {
    String? version,
    String? name,
    void Function(String status)? onStatus,
  }) => JreLibrary.importJre(
    sourcePath,
    version: version,
    name: name,
    onStatus: onStatus,
  );

  /// 本地导入模组加载器适配层：校验 jar 里的 `loaderVersion` 读得出来，
  /// 落到 `loader-wrapper-<版本>.jar`（钉了适配层版本就按钉的那个名字收）
  static Future<String> importLoaderWrapper(File source) async {
    final loaderVersion = await readJarProperty(
      source.path,
      'wrapper-version.properties',
      'loaderVersion',
    );
    if (loaderVersion == null) {
      throw const PayloadImportException(
        '这个 jar 不是模组加载器适配层：读不到 wrapper-version.properties 里的 loaderVersion',
      );
    }

    final fileVersion = wrapperVersionOf(source);
    final targetPath = BridgePayload.loaderWrapperJarFilePath(
      version: fileVersion ?? BridgeRuntimeOptions.load().wrapperVersion,
    );
    await copyFileAtomically(source, targetPath);
    addLogAndPrint(
      .info,
      'Android 桥：本地导入了模组加载器适配层（针对 loader $loaderVersion）',
      tag: 'Bridge',
    );
    return targetPath;
  }

  /// 从参数或文件名认出桥的版本号：`bridge-0.1.3.jar` → `0.1.3`、`snapshot` 原样
  ///
  /// 认不出来返回 null：落盘名字必须是 `bridge-<版本>.jar`，
  /// [BridgePayload.installedBridgeJar] 才认得出这份载荷
  static String? _bridgeTagOf(String raw) {
    var name = p.basename(raw.trim());
    if (name.toLowerCase().endsWith('.jar')) {
      name = name.substring(0, name.length - '.jar'.length);
    }
    if (name.startsWith('bridge-')) name = name.substring('bridge-'.length);
    if (name == BridgePayload.bridgeSnapshot) return name;
    return RegExp(r'^\d+(?:\.\d+)*$').hasMatch(name) ? name : null;
  }

  /// 查询 `loader-wrapper` 仓库可选版本（按版本号降序）
  static Future<List<String>> fetchLoaderWrapperVersions() async {
    try {
      final tags = await GitRefs.fetchTags(BridgePayload.loaderWrapperRepo);
      final versions = <String>{
        for (final tag in tags)
          if (RegExp(r'^\d+(?:\.\d+)*$').hasMatch(tag.trim())) tag.trim(),
      }.toList()
        ..sort((a, b) => BridgePayload.compareVersionTags(b, a));
      return versions;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '查 ${BridgePayload.loaderWrapperRepo} 的版本失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      return const [];
    }
  }

  /// 删除本地已安装的指定桥 tag；若刚好是当前钉选则清除钉选
  static Future<bool> deleteBridgeTag(
    String tag, {
    String? bridgeDirPath,
  }) async {
    final file = File(
      p.join(
        bridgeDirPath ?? AppPaths.bridge,
        BridgePayload.bridgeJarFileName(tag),
      ),
    );
    if (!file.existsSync()) return false;
    _deleteQuietly(file);
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.bridgeTag == tag) {
      options.bridgeTag = null;
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return !file.existsSync();
  }

  /// 删除本地已安装的指定 loader-wrapper 版本；若刚好是当前钉选则清除钉选
  static Future<bool> deleteLoaderWrapperVersion(
    String version, {
    String? bridgeDirPath,
  }) async {
    final file = File(
      p.join(
        bridgeDirPath ?? AppPaths.bridge,
        BridgePayload.loaderWrapperJarFileName(version),
      ),
    );
    if (!file.existsSync()) return false;
    _deleteQuietly(file);
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.wrapperVersion == version) {
      options.wrapperVersion = null;
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return !file.existsSync();
  }

  /// 清理本地缓存的游戏安卓移动库（Arc / GDX 原生 `.so` 库）；下次启动按版本重新下载
  static Future<void> clearNativeLibs({String? bridgeDirPath}) async {
    final arcDir = Directory(p.join(bridgeDirPath ?? AppPaths.bridge, 'arc'));
    _deleteQuietly(arcDir);
  }

  /// 可选的版本列表（设置页的下拉用）：Java 大版本（来自 `jre<版本>` tag）与桥 tag
  static Future<({List<String> jreVersions, List<String> bridgeTags})>
  fetchAvailableVersions() async {
    Future<List<String>> tagsOf(String repo) async {
      try {
        return await GitRefs.fetchTags(repo);
      } catch (error) {
        addLogAndPrint(
          .warning,
          '查 $repo 的版本失败：${removeNewlines('$error')}',
          tag: 'Bridge',
        );
        return const [];
      }
    }

    return (
      jreVersions: BridgePayload.jreVersionsOfTags(
        await tagsOf(BridgePayload.jreRepo),
      ),
      bridgeTags: await tagsOf(BridgePayload.bridgeRepo),
    );
  }

  /// 问设备自己是什么 ABI（桥的 JRE 要按 ABI 选分包）
  ///
  /// 走 `getprop`：`ro.product.cpu.abi` 是主 ABI，拿不到再读 `abilist` 挑一个支持的。
  /// 都问不出来返回 null（调用方报错让用户反馈，别瞎猜）
  static Future<String?> detectDeviceAbi() async {
    // 原生 Build.SUPPORTED_ABIS 最可靠；拿不到再退回 getprop
    try {
      final native = BridgePayload.pickSupportedAbi(
        await AndroidCall.getSupportedAbis(),
      );
      if (native != null) return native;
    } catch (_) {}
    const keys = ['ro.product.cpu.abi', 'ro.product.cpu.abilist'];
    for (final key in keys) {
      try {
        final result = await Process.run('getprop', [key]);
        if (result.exitCode != 0) continue;
        final abi = BridgePayload.pickSupportedAbi(
          '${result.stdout}'.split(','),
        );
        if (abi != null) return abi;
      } catch (_) {
        // 没有 getprop / 不允许执行：换下一个键，最后返回 null
      }
    }
    return null;
  }

  /// 读一遍运行环境的现状（给设置页看）：各项版本与占用空间
  ///
  /// 不联网、只读本地；JRE 取 [JreLibrary] 选中的那份（钉住的优先，否则最新）。
  /// [bridgeDirPath] 只为用例注入，正常走 [AppPaths.bridge]
  static Future<BridgeRuntimeStatus> readRuntimeStatus({
    String? bridgeDirPath,
  }) async {
    final jreVersion = JreLibrary.selectedVersion(bridgeDirPath: bridgeDirPath);
    final jreInstalled =
        jreVersion != null &&
        JreLibrary.hasVersion(jreVersion, bridgeDirPath: bridgeDirPath);
    final jreRootPath = JreLibrary.selectedJreRoot(
      bridgeDirPath: bridgeDirPath,
    );
    final bridgeJar = selectedBridgeJar(bridgeDirPath: bridgeDirPath);
    final wrapperJar = selectedLoaderWrapper(bridgeDirPath: bridgeDirPath);
    final androidWrapperJar = WrapperLibrary.selectedWrapperJar(
      bridgeDirPath: bridgeDirPath,
    );

    final arcDirPath = p.join(bridgeDirPath ?? AppPaths.bridge, 'arc');
    final arcDir = Directory(arcDirPath);
    final nativeLibCount = arcDir.existsSync()
        ? arcDir.listSync().whereType<Directory>().length
        : 0;
    final nativeLibBytes = arcDir.existsSync() ? _sizeOf(arcDirPath) : 0;

    return BridgeRuntimeStatus(
      isReady: isRuntimeReady(bridgeDirPath: bridgeDirPath),
      jreVersion: jreVersion,
      jreInstalled: jreInstalled,
      jreVersions: JreLibrary.localVersions(bridgeDirPath: bridgeDirPath),
      jreBytes: jreInstalled ? _sizeOf(jreRootPath) : 0,
      bridgeTag: bridgeJar == null
          ? null
          : BridgePayload.bridgeTagOf(bridgeJar.path),
      bridgeTags: localBridgeTags(bridgeDirPath: bridgeDirPath),
      bridgeBytes: bridgeJar == null ? 0 : _sizeOf(bridgeJar.path),
      wrapperVersion: wrapperJar == null ? null : wrapperVersionOf(wrapperJar),
      wrapperVersions: localWrapperVersions(bridgeDirPath: bridgeDirPath),
      wrapperBytes: wrapperJar == null ? 0 : _sizeOf(wrapperJar.path),
      androidWrapperReady: WrapperLibrary.isWrapperReady(
        bridgeDirPath: bridgeDirPath,
      ),
      androidWrapperTag: androidWrapperJar == null
          ? null
          : WrapperPayload.wrapperTagOf(androidWrapperJar.path),
      androidWrapperTags: WrapperLibrary.localWrapperTags(
        bridgeDirPath: bridgeDirPath,
      ),
      androidWrapperBytes: androidWrapperJar == null
          ? 0
          : _sizeOf(androidWrapperJar.path),
      nativeLibCount: nativeLibCount,
      nativeLibBytes: nativeLibBytes,
    );
  }

  /// 清掉**与游戏版本无关**的那份载荷：JRE（新布局的整库 + 旧装法那份）+ 桥 jar +
  /// 适配层 + 临时目录
  ///
  /// 留着 arc 原生库（它按游戏版本的 arc ref 分目录，清了要按版本重下）；
  /// 清完 [isRuntimeReady] 会变 false，下次启动会重新走安装页。
  /// 桥会把载荷里的文件改成只读，Android 上删只读文件没问题（看目录写权限），
  /// 单个删不掉只记一条日志，不让整次清理失败
  static Future<void> clearRuntime({String? bridgeDirPath}) async {
    final rootPath = bridgeDirPath ?? AppPaths.bridge;

    _deleteQuietly(Directory(p.join(rootPath, 'java')));
    _deleteQuietly(Directory(p.join(rootPath, 'jre')));
    _deleteQuietly(Directory(p.join(rootPath, 'tmp')));
    _deleteQuietly(File(p.join(rootPath, 'jre-version')));
    _deleteQuietly(File(p.join(rootPath, '.launcher-build')));

    final dir = Directory(rootPath);
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      final isBridgeJar = name.startsWith('bridge-');
      final isWrapperJar = name.startsWith('loader-wrapper-');
      final isAndroidWrapperJar = WrapperPayload.wrapperTagOf(name) != null;
      if (isBridgeJar || isWrapperJar || isAndroidWrapperJar) {
        _deleteQuietly(entity);
      }
    }
  }

  /// 目录 / 文件占多少字节；不存在返回 0
  static int _sizeOf(String path) {
    final type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.directory) {
      var total = 0;
      for (final entity in Directory(path).listSync(recursive: true)) {
        if (entity is File) {
          try {
            total += entity.lengthSync();
          } catch (_) {
            // 个别文件读不到（权限 / 正在被写）就跳过，别让整块统计失败
          }
        }
      }
      return total;
    }
    if (type == FileSystemEntityType.file) {
      try {
        return File(path).lengthSync();
      } catch (_) {
        return 0;
      }
    }
    return 0;
  }

  static void _deleteQuietly(FileSystemEntity entity) {
    try {
      if (entity.existsSync()) entity.deleteSync(recursive: true);
    } catch (error) {
      addLogAndPrint(
        .warning,
        '清理运行环境时删不掉 ${entity.path}：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
    }
  }

  static Future<void> _installJre({
    required String abi,
    String? pinnedVersion,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) => _BridgeLibraryNatives._installJre(
    abi: abi,
    pinnedVersion: pinnedVersion,
    force: force,
    cancelToken: cancelToken,
    onStatus: onStatus,
    onProgress: onProgress,
  );

  static Future<String?> fetchLatestJreVersion({
    CancelToken? cancelToken,
  }) => _BridgeLibraryNatives.fetchLatestJreVersion(cancelToken: cancelToken);

  static Future<List<String>> installNatives({
    required NativeLibPlan plan,
    required String abi,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) => _BridgeLibraryNatives.installNatives(
    plan: plan,
    abi: abi,
    cancelToken: cancelToken,
    onStatus: onStatus,
  );

  static Future<List<String>> installArcNatives({
    required String arcRef,
    required String abi,
    bool includeBox2d = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) => _BridgeLibraryNatives.installArcNatives(
    arcRef: arcRef,
    abi: abi,
    includeBox2d: includeBox2d,
    cancelToken: cancelToken,
    onStatus: onStatus,
  );

  static Future<String?> ensureLoaderWrapper({
    required String? desktopLoaderPath,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) => _BridgeLibraryNatives.ensureLoaderWrapper(
    desktopLoaderPath: desktopLoaderPath,
    cancelToken: cancelToken,
    onStatus: onStatus,
  );

  static Future<void> _installBridgeJar({
    required String tag,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) => _BridgeLibraryNatives._installBridgeJar(
    tag: tag,
    force: force,
    cancelToken: cancelToken,
    onStatus: onStatus,
    onProgress: onProgress,
  );
}

/// 运行环境的现状：给设置页展示用（版本号 + 占用空间）
class BridgeRuntimeStatus {
  const BridgeRuntimeStatus({
    required this.isReady,
    required this.jreVersion,
    required this.jreInstalled,
    required this.jreVersions,
    required this.jreBytes,
    required this.bridgeTag,
    this.bridgeTags = const [],
    required this.bridgeBytes,
    required this.wrapperVersion,
    this.wrapperVersions = const [],
    required this.wrapperBytes,
    this.androidWrapperReady = false,
    this.androidWrapperTag,
    this.androidWrapperTags = const [],
    this.androidWrapperBytes = 0,
    this.nativeLibCount = 0,
    this.nativeLibBytes = 0,
  });

  /// JVM 后端基础件（JRE 与桥 jar）是否齐备（与 [BridgeLibrary.isRuntimeReady] 同口径）
  final bool isReady;

  /// 当前要用的 Java 大版本（`17` / `25`…）：钉住的优先，没钉就是库里最高的
  final String? jreVersion;

  /// [jreVersion] 那份是否已经装在库里（钉住但还没装时为 false）
  final bool jreInstalled;

  /// 库里已经装好的 Java 大版本（高的在前）
  final List<String> jreVersions;

  /// 选中那份 JRE 占用的空间
  final int jreBytes;

  /// 桥 jar 的 tag（`snapshot` / `0.1.3`…），没有为 null
  final String? bridgeTag;
  final List<String> bridgeTags;
  final int bridgeBytes;

  /// 模组加载器适配层的版本号，没装为 null
  final String? wrapperVersion;
  final List<String> wrapperVersions;
  final int wrapperBytes;

  /// ART 后端（android-wrapper）是否就绪
  final bool androidWrapperReady;

  /// android-wrapper 的 tag（`snapshot` / `0.1.0` / `local`），没装为 null
  final String? androidWrapperTag;
  final List<String> androidWrapperTags;
  final int androidWrapperBytes;

  /// 本地缓存的游戏安卓移动库（Arc / GDX 原生库）条目数与占用字节
  final int nativeLibCount;
  final int nativeLibBytes;

  /// 各项运行环境基础件加起来的占用
  int get totalBytes =>
      jreBytes + bridgeBytes + wrapperBytes + androidWrapperBytes;
}
