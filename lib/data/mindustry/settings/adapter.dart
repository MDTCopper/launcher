import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/data/mindustry/settings/setting_metadata.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/util/io/remote_data.dart';
import 'package:flutter/foundation.dart';

/// 版本设置适配：优先读数据索引 `mindustry/setting-adapter/current.json`
/// （跟随最新 Mindustry 的一张完整表，每项带 `name`/`description` 的中英译文）
///
/// 所有版本共用同一份设置项；`minSupportedBuild` 返回 null
/// 表里的分类 / 平台 / 选项按内置人工目录补齐，数据表里没有的人工项追加在后面
/// 数据索引不可用时回落到 launcher remote 的「base + changes」文件
/// 解析结果按内容缓存，数据变化时自动失效
class SettingAdapter {
  /// 数据索引里的最新版完整设置表（跟随最新 Mindustry，顶层带 `build` 水位）
  static const String dataIndexTablePath =
      'mindustry/setting-adapter/current.json';

  static String? _tableContent;
  static List<SettingSpec>? _tableCache;

  /// 当前已缓存适配表支持的最高游戏 build（来自 current.json 顶层 `build` 字段）
  static int? _tableSupportedBuild;

  /// 本次进程是否已检查过本地磁盘缓存
  static bool _diskChecked = false;

  /// 本次进程已尝试向远端拉取过的最高目标 build，防止离线或远端未发布新版时反复请求
  static int? _attemptedRemoteBuild;

  static String? _indexContent;
  static String? _fileContent;
  static final Map<int, List<SettingSpec>> _resolved = {};

  /// 测试钩子：可替换远端拉取实现以验证按版本水位按需拉取
  @visibleForTesting
  static Future<String?> Function(String relativePath)? debugFetchOverride;

  /// 内存里已就绪的适配表（同步可读，供设置页首帧直接使用）
  static List<SettingSpec>? get cachedSpecs => _tableCache;

  /// 内存里已就绪适配表支持的最高 build
  static int? get cachedSupportedBuild => _tableSupportedBuild;

  /// 当前内存缓存是否已覆盖目标 [build]（覆盖时无需磁盘/网络异步加载）
  static bool isCoveredByCache(int? build) {
    if (_tableCache == null || _tableCache!.isEmpty) return false;
    if (build == null) return true;
    final supported = _tableSupportedBuild;
    if (supported == null || build <= supported) return true;
    final attempted = _attemptedRemoteBuild;
    return attempted != null && build <= attempted;
  }

  /// 测试复位：清空内存缓存与拉取水位
  @visibleForTesting
  static void resetCacheForTesting() {
    _tableContent = null;
    _tableCache = null;
    _tableSupportedBuild = null;
    _diskChecked = false;
    _attemptedRemoteBuild = null;
    _indexContent = null;
    _fileContent = null;
    _resolved.clear();
    debugFetchOverride = null;
  }

  /// 按目标 [build] 加载适配表：
  /// 1. 内存缓存已覆盖该版本（`build <= supportedBuild`）→ 直接返回，零 IO 零网络；
  /// 2. 否则先读本地磁盘缓存，若已覆盖该版本 → 载入内存并直接返回，不联网；
  /// 3. 仅当无本地缓存或 `build > supportedBuild`（且本进程尚未针对该 build 试过拉取）
  ///    时才向远端拉取一次；失败则继续使用旧缓存，无缓存时回落旧版 remote 适配文件。
  static Future<List<SettingSpec>?> loadForBuild(int build) async {
    if (isCoveredByCache(build)) return _tableCache;

    if (!_diskChecked) {
      _diskChecked = true;
      final cachedText = await DataIndexClient.readCachedText(
        dataIndexTablePath,
      );
      if (cachedText != null) {
        _ingestTable(cachedText);
      }
      if (isCoveredByCache(build)) return _tableCache;
    }

    final shouldFetch =
        _attemptedRemoteBuild == null || build > _attemptedRemoteBuild!;
    if (shouldFetch) {
      _attemptedRemoteBuild =
          (_attemptedRemoteBuild == null || build > _attemptedRemoteBuild!)
          ? build
          : _attemptedRemoteBuild;
      final fetched = await (debugFetchOverride != null
          ? debugFetchOverride!(dataIndexTablePath)
          : DataIndexClient.fetchAndCacheText(dataIndexTablePath));
      if (fetched != null) {
        _ingestTable(fetched);
      }
    }

    if (_tableCache != null && _tableCache!.isNotEmpty) return _tableCache;
    return _loadLegacy(build);
  }

  /// 启动或安装新版本时预热适配器：先读磁盘缓存，仅在无缓存或本地最高版本超过
  /// 适配器支持水位时才发起网络拉取。
  static Future<void> warmupForLocalVersions(Iterable<int> localBuilds) async {
    int? maxBuild;
    for (final build in localBuilds) {
      if (build <= 0) continue;
      if (maxBuild == null || build > maxBuild) {
        maxBuild = build;
      }
    }
    if (maxBuild != null) {
      await loadForBuild(maxBuild);
      return;
    }
    if (!_diskChecked) {
      _diskChecked = true;
      final cachedText = await DataIndexClient.readCachedText(
        dataIndexTablePath,
      );
      if (cachedText != null) {
        _ingestTable(cachedText);
      }
    }
  }

  static void _ingestTable(String content) {
    if (_tableContent == content && _tableCache != null) return;
    final parsed = parseTable(content);
    if (parsed == null) return;
    _tableCache = mergeWithCatalog(parsed.specs);
    _tableSupportedBuild = parsed.build;
    _tableContent = content;
  }

  /// 最新完整表不区分适配范围，所有版本共用；返回 null 表示不按 build 过滤
  static Future<int?> minSupportedBuild() async => null;

  /// 解析数据索引 current.json，同时提取顶层 `build` 水位与 `settings` 列表
  @visibleForTesting
  static ({int? build, List<SettingSpec> specs})? parseTable(String content) {
    final dynamic decoded;
    try {
      decoded = decodeRemote(content);
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;
    final settings = decoded['settings'];
    if (settings is! List<dynamic>) return null;

    final specs = <SettingSpec>[];
    for (final item in settings) {
      if (item is! Map<String, dynamic>) continue;
      final spec = SettingSpec.fromJson(item);
      if (spec != null) specs.add(spec);
    }
    if (specs.isEmpty) return null;
    final build = (decoded['build'] as num?)?.toInt();
    return (build: build, specs: specs);
  }

  /// 解析数据索引 current.json：`{settings:[{key,name:{en,zh_CN},description:{...}}]}`
  @visibleForTesting
  static List<SettingSpec>? applyTable(String content) =>
      parseTable(content)?.specs;

  /// 数据表与内置人工目录按 key 合并：分类 / 平台 / 选项 / 单位与显示参数
  /// 用人工值，标题、描述与类型保留数据表的值；数据表里没有的人工项追加在后面
  @visibleForTesting
  static List<SettingSpec> mergeWithCatalog(
    List<SettingSpec> table, [
    List<SettingSpec> catalog = mindustrySettingCatalog,
  ]) {
    final humanByKey = {for (final spec in catalog) spec.key: spec};
    final tableKeys = {for (final spec in table) spec.key};

    final merged = <SettingSpec>[];
    for (final spec in table) {
      final human = humanByKey[spec.key];
      merged.add(human == null ? spec : spec.overlayWith(human));
    }
    for (final spec in catalog) {
      if (!tableKeys.contains(spec.key)) merged.add(spec);
    }
    return merged;
  }

  static Future<List<SettingSpec>?> _loadLegacy(int build) async {
    final indexContent = await RemoteData.load(settingAdapterIndexFile);
    if (indexContent == null) return null;

    final file = _resolveFile(indexContent, build);
    if (file == null) return null;

    final content = await RemoteData.load('setting_adapter/$file');
    if (content == null) return null;

    // 内容未变且该 build 已算过 → 直接用缓存，避免每次进页面重算
    if (_indexContent == indexContent && _fileContent == content) {
      final cached = _resolved[build];
      if (cached != null) return cached;
    }

    final specs = applyDeltas(content, build);
    if (specs == null) return null;

    _indexContent = indexContent;
    _fileContent = content;
    _resolved[build] = specs;
    return specs;
  }

  /// 从索引内容里取最小的 `min_build`；无规则时返回 null
  @visibleForTesting
  static int? minBuildOf(String indexContent) {
    final dynamic index;
    try {
      index = decodeRemote(indexContent);
    } catch (_) {
      return null;
    }
    if (index is! Map<String, dynamic>) return null;

    int? min;
    for (final rule in (index['rules'] as List<dynamic>? ?? const [])) {
      final item = rule as Map<String, dynamic>?;
      final value = (item?['min_build'] as num?)?.toInt();
      if (value != null && (min == null || value < min)) min = value;
    }
    return min;
  }

  /// 从索引内容里找 [build] 对应的适配文件名；无命中返回 null
  static String? _resolveFile(String indexContent, int build) {
    final dynamic index;
    try {
      index = decodeRemote(indexContent);
    } catch (_) {
      return null;
    }
    if (index is! Map<String, dynamic>) return null;

    for (final rule in (index['rules'] as List<dynamic>? ?? const [])) {
      final item = rule as Map<String, dynamic>?;
      if (item == null) continue;
      final min = (item['min_build'] as num?)?.toInt();
      final max = (item['max_build'] as num?)?.toInt();
      if (min != null && max != null && build >= min && build <= max) {
        return item['file'] as String?;
      }
    }
    return null;
  }

  /// 解析适配文件并应用 [build] 之前的差量；格式非法返回 null
  ///
  /// 只认「base + changes」的新格式（见上）；旧格式返回 null
  @visibleForTesting
  static List<SettingSpec>? applyDeltas(String content, int build) {
    final dynamic decoded;
    try {
      decoded = decodeRemote(content);
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;

    final base = decoded['base'] as List<dynamic>?;
    if (base == null) return null;

    final state = <String, SettingSpec>{};
    for (final item in base) {
      if (item is! Map<String, dynamic>) continue;
      final spec = SettingSpec.fromJson(item);
      if (spec != null) state[spec.key] = spec;
    }
    if (state.isEmpty) return null;

    final changes = decoded['changes'] as List<dynamic>? ?? const [];
    for (final change in changes) {
      if (change is! Map<String, dynamic>) continue;
      final atBuild = (change['build'] as num?)?.toInt();
      if (atBuild == null || atBuild > build) continue;

      for (final key in (change['remove'] as List<dynamic>? ?? const [])) {
        state.remove(key.toString());
      }
      for (final add in (change['add'] as List<dynamic>? ?? const [])) {
        if (add is! Map<String, dynamic>) continue;
        final spec = SettingSpec.fromJson(add);
        if (spec != null) state[spec.key] = spec;
      }
    }

    return state.values.toList();
  }
}
