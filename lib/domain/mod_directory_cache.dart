import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

/// 本地 Mod 目录快照：候选文件路径列表与轻量元数据签名
class ModDirectorySnapshot {
  const ModDirectorySnapshot({
    required this.candidatePaths,
    required this.signature,
  });

  final List<String> candidatePaths;
  final String signature;
}

/// 进程级 Mod 目录缓存条目
class _ModCacheEntry {
  const _ModCacheEntry({
    required this.value,
    required this.signature,
    required this.cachedAt,
  });

  final Object value;
  final String signature;
  final DateTime cachedAt;
}

const List<String> _disabledModSuffixes = ['.disable', '.disabled'];

String _stripDisabledSuffix(String fileName) {
  final lower = fileName.toLowerCase();
  for (final suffix in _disabledModSuffixes) {
    if (lower.endsWith(suffix)) {
      return fileName.substring(0, fileName.length - suffix.length);
    }
  }
  return fileName;
}

/// 判断文件名是否为可识别的 Mod 归档（含 `.disable` / `.disabled` 禁用后缀）
bool isModCandidateFileName(String fileName) {
  final baseName = _stripDisabledSuffix(fileName).toLowerCase();
  return baseName.endsWith('.jar') || baseName.endsWith('.zip');
}

String _normalizePathKey(String filePath) {
  final normalized = p.normalize(filePath);
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}

/// 本地 Mod 目录进程级内存缓存与轻量签名工具
///
/// 按候选文件（路径 + 字节数 + `lastModified` 毫秒）与 `settings.bin` 元数据生成签名；
/// 签名一致且未过 TTL 时直接命中内存缓存，跳过 `Isolate.run` 解压 jar
class ModDirectoryCache {
  ModDirectoryCache._();

  /// 默认缓存有效期
  static const Duration defaultTtl = Duration(minutes: 5);

  /// 时钟函数：测试可替换以验证 TTL 过期行为
  static DateTime Function() clock = DateTime.now;

  static final Map<String, _ModCacheEntry> _entries = {};

  /// 生成规范化缓存键（同一组目录与 settings 路径对应唯一键）
  static String buildKey(
    List<String> modsDirPaths, {
    String? settingsFilePath,
  }) {
    final normalizedDirs = modsDirPaths.map(_normalizePathKey).join('|');
    final normalizedSettings = settingsFilePath == null
        ? ''
        : _normalizePathKey(settingsFilePath);
    return '$normalizedDirs::$normalizedSettings';
  }

  /// 异步计算目录快照（候选路径 + 轻量元数据签名）
  static Future<ModDirectorySnapshot> computeSnapshot(
    List<String> modsDirPaths, {
    String? settingsFilePath,
  }) async {
    final candidatePaths = <String>[];
    final seenPaths = <String>{};

    for (final modsDirPath in modsDirPaths) {
      final modsDir = Directory(modsDirPath);
      if (!await modsDir.exists()) continue;

      await for (final entity in modsDir.list()) {
        if (entity is! File) continue;
        final fileName = p.basename(entity.path);
        if (!isModCandidateFileName(fileName)) continue;
        final key = _normalizePathKey(entity.path);
        if (!seenPaths.add(key)) continue;
        candidatePaths.add(entity.path);
      }
    }

    final indexed = <_CandidateMeta>[];
    for (final filePath in candidatePaths) {
      var size = -1;
      var modifiedMs = -1;
      try {
        final stat = await File(filePath).stat();
        if (stat.type != FileSystemEntityType.notFound) {
          size = stat.size;
          modifiedMs = stat.modified.millisecondsSinceEpoch;
        }
      } catch (_) {
        // 读取单个文件元数据失败时保留占位值，避免中断整体签名
      }
      indexed.add(
        _CandidateMeta(
          filePath: filePath,
          key: _normalizePathKey(filePath),
          size: size,
          modifiedMs: modifiedMs,
        ),
      );
    }

    indexed.sort((left, right) => left.key.compareTo(right.key));

    final settingsMeta = await _readSettingsSignature(settingsFilePath);
    final signatureBuffer = StringBuffer(settingsMeta);
    for (final item in indexed) {
      signatureBuffer
        ..write('|')
        ..write(item.key)
        ..write(':')
        ..write(item.size)
        ..write(':')
        ..write(item.modifiedMs);
    }

    return ModDirectorySnapshot(
      candidatePaths: [for (final item in indexed) item.filePath],
      signature: signatureBuffer.toString(),
    );
  }

  /// 同步计算目录快照：供页面 `initState` 首帧判定缓存命中，避免先闪骨架
  static ModDirectorySnapshot computeSnapshotSync(
    List<String> modsDirPaths, {
    String? settingsFilePath,
  }) {
    final candidatePaths = <String>[];
    final seenPaths = <String>{};

    for (final modsDirPath in modsDirPaths) {
      final modsDir = Directory(modsDirPath);
      if (!modsDir.existsSync()) continue;

      for (final entity in modsDir.listSync()) {
        if (entity is! File) continue;
        final fileName = p.basename(entity.path);
        if (!isModCandidateFileName(fileName)) continue;
        final key = _normalizePathKey(entity.path);
        if (!seenPaths.add(key)) continue;
        candidatePaths.add(entity.path);
      }
    }

    final indexed = <_CandidateMeta>[];
    for (final filePath in candidatePaths) {
      var size = -1;
      var modifiedMs = -1;
      try {
        final stat = File(filePath).statSync();
        if (stat.type != FileSystemEntityType.notFound) {
          size = stat.size;
          modifiedMs = stat.modified.millisecondsSinceEpoch;
        }
      } catch (_) {
        // 读取单个文件元数据失败时保留占位值，避免中断整体签名
      }
      indexed.add(
        _CandidateMeta(
          filePath: filePath,
          key: _normalizePathKey(filePath),
          size: size,
          modifiedMs: modifiedMs,
        ),
      );
    }

    indexed.sort((left, right) => left.key.compareTo(right.key));

    final settingsMeta = _readSettingsSignatureSync(settingsFilePath);
    final signatureBuffer = StringBuffer(settingsMeta);
    for (final item in indexed) {
      signatureBuffer
        ..write('|')
        ..write(item.key)
        ..write(':')
        ..write(item.size)
        ..write(':')
        ..write(item.modifiedMs);
    }

    return ModDirectorySnapshot(
      candidatePaths: [for (final item in indexed) item.filePath],
      signature: signatureBuffer.toString(),
    );
  }

  static Future<String> _readSettingsSignature(String? settingsFilePath) async {
    if (settingsFilePath == null || settingsFilePath.isEmpty) return 's:none';
    try {
      final stat = await File(settingsFilePath).stat();
      if (stat.type == FileSystemEntityType.notFound) return 's:missing';
      return 's:${stat.size}:${stat.modified.millisecondsSinceEpoch}';
    } catch (_) {
      return 's:error';
    }
  }

  static String _readSettingsSignatureSync(String? settingsFilePath) {
    if (settingsFilePath == null || settingsFilePath.isEmpty) return 's:none';
    try {
      final stat = File(settingsFilePath).statSync();
      if (stat.type == FileSystemEntityType.notFound) return 's:missing';
      return 's:${stat.size}:${stat.modified.millisecondsSinceEpoch}';
    } catch (_) {
      return 's:error';
    }
  }

  /// 读取缓存：签名不匹配或超过 [ttl] 时自动失效并返回 `null`
  static T? get<T extends Object>(
    String cacheKey, {
    required String signature,
    Duration ttl = defaultTtl,
  }) {
    final entry = _entries[cacheKey];
    if (entry == null) return null;

    if (clock().difference(entry.cachedAt) > ttl) {
      _entries.remove(cacheKey);
      return null;
    }

    if (entry.signature != signature) {
      _entries.remove(cacheKey);
      return null;
    }

    final value = entry.value;
    return value is T ? value : null;
  }

  /// 写入或更新缓存
  static void put<T extends Object>(
    String cacheKey, {
    required T value,
    required String signature,
  }) {
    _entries[cacheKey] = _ModCacheEntry(
      value: value,
      signature: signature,
      cachedAt: clock(),
    );
  }

  /// 手动失效指定键的缓存
  static void invalidate(String cacheKey) {
    _entries.remove(cacheKey);
  }

  /// 清空全部缓存
  static void clear() {
    _entries.clear();
  }

  /// 测试重置：清空缓存并恢复默认时钟
  static void resetForTesting() {
    _entries.clear();
    clock = DateTime.now;
  }
}

class _CandidateMeta {
  const _CandidateMeta({
    required this.filePath,
    required this.key,
    required this.size,
    required this.modifiedMs,
  });

  final String filePath;
  final String key;
  final int size;
  final int modifiedMs;
}

/// 基于 `Directory.watch` 的 Mod 目录防抖监听控制器
///
/// - 默认 300ms 防抖，合并批量拖入 / 解压 / 覆盖产生的连续事件；
/// - 兼容目录尚不存在或平台不支持 watch 时优雅降级不崩；
/// - 支持 `suppressFor` / `runSuppressed` 抑制内部写操作引发的冗余重扫；
/// - `dispose` 彻底取消全部 `StreamSubscription` 与防抖 `Timer`
class ModDirectoryWatcher {
  ModDirectoryWatcher({
    required List<String> modsDirPaths,
    String? settingsFilePath,
    required void Function() onChanged,
    Duration debounceDuration = const Duration(milliseconds: 300),
    DateTime Function()? clock,
  }) : _modsDirPaths = List<String>.unmodifiable(modsDirPaths),
       _settingsFilePath = settingsFilePath,
       _onChanged = onChanged,
       _debounceDuration = debounceDuration,
       _clock = clock ?? ModDirectoryCache.clock;

  final List<String> _modsDirPaths;
  final String? _settingsFilePath;
  final void Function() _onChanged;
  final Duration _debounceDuration;
  final DateTime Function() _clock;

  final List<StreamSubscription<FileSystemEvent>> _subscriptions = [];
  Timer? _debounceTimer;
  DateTime? _suppressedUntil;
  int _suppressedDepth = 0;
  bool _disposed = false;

  /// 是否已释放
  bool get isDisposed => _disposed;

  /// 当前已成功挂载的目录监听数量
  int get watchedDirectoryCount => _subscriptions.length;

  /// 是否处于内部写操作抑制窗内
  bool get isSuppressed {
    if (_suppressedDepth > 0) return true;
    final until = _suppressedUntil;
    if (until == null) return false;
    return _clock().isBefore(until);
  }

  /// 启动监听（重复调用安全；目录不存在或平台不支持时静默跳过）
  void start() {
    if (_disposed) return;
    _cancelSubscriptions();

    final watchedDirs = <String>{};
    final normalizedModsDirs = _modsDirPaths.map(_normalizePathKey).toSet();
    final normalizedSettingsPath = _settingsFilePath == null
        ? null
        : _normalizePathKey(_settingsFilePath);

    for (final modsDirPath in _modsDirPaths) {
      _attachWatcher(
        modsDirPath,
        watchedDirs: watchedDirs,
        normalizedModsDirs: normalizedModsDirs,
        normalizedSettingsPath: normalizedSettingsPath,
      );
    }

    if (_settingsFilePath != null && _settingsFilePath.isNotEmpty) {
      final settingsParentPath = p.dirname(_settingsFilePath);
      _attachWatcher(
        settingsParentPath,
        watchedDirs: watchedDirs,
        normalizedModsDirs: normalizedModsDirs,
        normalizedSettingsPath: normalizedSettingsPath,
      );
    }
  }

  void _attachWatcher(
    String dirPath, {
    required Set<String> watchedDirs,
    required Set<String> normalizedModsDirs,
    required String? normalizedSettingsPath,
  }) {
    final normalizedDir = _normalizePathKey(dirPath);
    if (!watchedDirs.add(normalizedDir)) return;

    final targetDir = Directory(dirPath);
    try {
      if (!targetDir.existsSync()) return;
      final subscription = targetDir.watch(recursive: false).listen(
        (event) => _handleEvent(
          event,
          normalizedModsDirs: normalizedModsDirs,
          normalizedSettingsPath: normalizedSettingsPath,
        ),
        onError: (_) {
          // 平台或权限异常时优雅降级，不向上抛出未捕获异常
        },
        cancelOnError: false,
      );
      _subscriptions.add(subscription);
    } catch (_) {
      // 目录不存在或当前平台不支持 FileSystemEntity.watch 时优雅降级
    }
  }

  void _handleEvent(
    FileSystemEvent event, {
    required Set<String> normalizedModsDirs,
    required String? normalizedSettingsPath,
  }) {
    if (_disposed || isSuppressed) return;

    if (!_isRelevantEvent(
      event,
      normalizedModsDirs: normalizedModsDirs,
      normalizedSettingsPath: normalizedSettingsPath,
    )) {
      return;
    }

    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      _debounceTimer = null;
      if (_disposed || isSuppressed) return;
      _onChanged();
    });
  }

  bool _isRelevantEvent(
    FileSystemEvent event, {
    required Set<String> normalizedModsDirs,
    required String? normalizedSettingsPath,
  }) {
    final candidatePaths = <String>[
      event.path,
      if (event is FileSystemMoveEvent && event.destination != null)
        event.destination!,
    ];

    for (final candidatePath in candidatePaths) {
      final normalizedPath = _normalizePathKey(candidatePath);
      if (normalizedSettingsPath != null &&
          normalizedPath == normalizedSettingsPath) {
        return true;
      }

      final parentKey = _normalizePathKey(p.dirname(candidatePath));
      if (normalizedModsDirs.contains(parentKey) &&
          isModCandidateFileName(p.basename(candidatePath))) {
        return true;
      }
    }
    return false;
  }

  /// 开启或延长内部写操作抑制窗（防止启停 / 删除 / 导入触发多余重扫）
  void suppressFor(Duration duration) {
    if (_disposed || duration <= Duration.zero) return;
    final candidateUntil = _clock().add(duration);
    final currentUntil = _suppressedUntil;
    if (currentUntil == null || candidateUntil.isAfter(currentUntil)) {
      _suppressedUntil = candidateUntil;
    }
  }

  /// 在抑制窗内执行内部写操作，并在结束后保留一段尾部抑制窗覆盖延迟的 OS 文件事件
  Future<T> runSuppressed<T>(
    Future<T> Function() action, {
    Duration tailWindow = const Duration(milliseconds: 500),
  }) async {
    _suppressedDepth++;
    try {
      return await action();
    } finally {
      _suppressedDepth--;
      suppressFor(tailWindow);
    }
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  /// 释放全部监听与防抖定时器
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _cancelSubscriptions();
  }
}
