import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

/// 启动前因读写共享默认数据目录而触发的确认类型
enum SharedDataDirPromptKind {
  /// 共享目录记录的大版本低于当前启动版本（跨大版本向上升级）
  upgradeSharedDir,

  /// 共享目录记录的大版本高于当前启动版本，或无记录时启动 v6 及更早老版本
  downgradeOrLegacySharedSaves,

  /// 当前平台无法隔离该老版本，只能直接读写共享默认存档
  cannotIsolate,
}

/// 共享存档确认弹窗的用户选择
enum SharedDataDirPromptResult {
  /// 取消本次启动
  cancel,

  /// 维持共享目录直接启动（向上升级时会推进水位线）
  launchAsIs,

  /// 为当前版本开启版本隔离并启动（不动共享目录）
  isolateAndLaunch,
}

/// 启动前评估出的共享目录风险决策
class SharedDataDirDecision {
  const SharedDataDirDecision({
    required this.kind,
    this.currentMajor,
    this.recordedMajor,
  });

  final SharedDataDirPromptKind kind;
  final MindustryMajorVersion? currentMajor;
  final MindustryMajorVersion? recordedMajor;
}

/// 共享默认数据目录的版本水位线与启动前闸门
///
/// 仅针对「真正读写默认共享数据目录」的未隔离官方正式版生效：
/// - BE / Copper 等不可共享版本强制隔离，不经过共享目录
/// - 已隔离 / Steam / 外置数据目录版本不更新水位线，也不触发共享目录提示
class SharedDataDirGuard {
  SharedDataDirGuard._();

  static const _fileName = 'shared_data_dir_state.json';

  @visibleForTesting
  static File? debugStateFileOverride;

  @visibleForTesting
  static String? debugDefaultGameDataOverride;

  static double? _cachedMaxBuild;
  static String? _cachedStatePath;
  static DateTime? _cachedStateMtime;

  static File? _stateFile() {
    if (debugStateFileOverride != null) return debugStateFileOverride;
    final dataDir = AppPaths.copperLauncher;
    if (dataDir.isEmpty) return null;
    return File(p.join(dataDir, _fileName));
  }

  static String? _defaultGameDataDir() =>
      debugDefaultGameDataOverride ?? AppPaths.defaultGameData;

  @visibleForTesting
  static void resetForTesting() {
    _cachedMaxBuild = null;
    _cachedStatePath = null;
    _cachedStateMtime = null;
    debugStateFileOverride = null;
    debugDefaultGameDataOverride = null;
  }

  /// 读取已持久化的共享目录最高使用 build；无记录返回 null
  ///
  /// 按路径 + mtime 做轻量缓存，避免跨进程更新后永远读到旧值。
  static double? readMaxBuild() {
    final file = _stateFile();
    if (file == null || !file.existsSync()) {
      _cachedMaxBuild = null;
      _cachedStatePath = file?.path;
      _cachedStateMtime = null;
      return null;
    }
    try {
      final mtime = file.lastModifiedSync();
      if (_cachedStatePath == file.path &&
          _cachedStateMtime == mtime &&
          _cachedMaxBuild != null) {
        return _cachedMaxBuild;
      }
      final raw = jsonDecode(file.readAsStringSync());
      double? parsed;
      if (raw is Map<String, dynamic>) {
        final v = raw['maxBuild'];
        if (v is num && v > 0) {
          parsed = v.toDouble();
        }
      }
      _cachedMaxBuild = parsed;
      _cachedStatePath = file.path;
      _cachedStateMtime = mtime;
    } catch (e) {
      addLog(.warning, '读取共享目录版本记录失败，已忽略：$e', tag: 'Launch');
    }
    return _cachedMaxBuild;
  }

  /// 仅当本次启动确实直接读写默认共享数据目录时，更新最高使用 build（原子写入）
  static void recordSharedLaunch(Mindustry version) {
    if (version.steam || version.hasExternalDataDir || version.isolation) {
      return;
    }
    final build = version.releaseDouble;
    if (build <= 0) return;

    final existing = readMaxBuild();
    if (existing != null && existing >= build) return;

    final file = _stateFile();
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      final tmp = File('${file.path}.tmp');
      tmp.writeAsStringSync(jsonEncode({'maxBuild': build}), flush: true);
      try {
        tmp.renameSync(file.path);
      } on FileSystemException {
        if (file.existsSync()) file.deleteSync();
        tmp.renameSync(file.path);
      }
      _cachedMaxBuild = build;
      _cachedStatePath = file.path;
      _cachedStateMtime = file.lastModifiedSync();
    } catch (e) {
      addLog(.warning, '写入共享目录版本记录失败：$e', tag: 'Launch');
    }
  }

  /// 启动前评估：返回 null 表示可直接放行
  static SharedDataDirDecision? evaluate(Mindustry version) {
    if (version.steam || version.hasExternalDataDir || version.isolation) {
      return null;
    }
    if (!version.supportsResourceImport) {
      return SharedDataDirDecision(
        kind: SharedDataDirPromptKind.cannotIsolate,
        currentMajor: version.releaseDouble > 0
            ? MindustryMajorVersion.ofBuild(version.releaseDouble)
            : null,
      );
    }

    final currentBuild = version.releaseDouble;
    if (currentBuild <= 0) return null;

    final currentMajor = MindustryMajorVersion.ofBuild(currentBuild);
    final recordedBuild =
        readMaxBuild() ?? sniffMaxBuildFromSaves(_defaultGameDataDir());

    if (recordedBuild != null && recordedBuild > 0) {
      final recordedMajor = MindustryMajorVersion.ofBuild(recordedBuild);
      if (currentMajor.minBuild > recordedMajor.minBuild) {
        return SharedDataDirDecision(
          kind: SharedDataDirPromptKind.upgradeSharedDir,
          currentMajor: currentMajor,
          recordedMajor: recordedMajor,
        );
      }
      if (currentMajor.minBuild < recordedMajor.minBuild) {
        return SharedDataDirDecision(
          kind: SharedDataDirPromptKind.downgradeOrLegacySharedSaves,
          currentMajor: currentMajor,
          recordedMajor: recordedMajor,
        );
      }
      return null;
    }

    // 首次无记录且共享目录里也没有可嗅探的存档：仅对 v6 及更早老版本给保底提醒
    if (currentBuild < MindustryMajorVersion.v7.minBuild) {
      return SharedDataDirDecision(
        kind: SharedDataDirPromptKind.downgradeOrLegacySharedSaves,
        currentMajor: currentMajor,
      );
    }
    return null;
  }

  /// 从默认共享数据目录的 `saves/*.msav` 嗅探最高 SaveVersion 对应的大版本起始 build
  ///
  /// Mindustry SaveIO.java 历史对照：
  /// - Save1–3: v5 (build 97+)
  /// - Save4: v6 (build 105+)
  /// - Save5–7: v7 (build 127+)
  /// - Save8+: v8+ (build 147+)
  @visibleForTesting
  static double? sniffMaxBuildFromSaves(String? defaultGameDataDir) {
    if (defaultGameDataDir == null || defaultGameDataDir.isEmpty) return null;
    final savesDir = Directory(p.join(defaultGameDataDir, 'saves'));
    if (!savesDir.existsSync()) return null;

    double? maxBuild;
    try {
      for (final entity in savesDir.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path).toLowerCase();
        if (!name.endsWith('.msav') || name.endsWith('-backup.msav')) continue;
        final saveVer = _readMsavVersion(entity);
        if (saveVer == null) continue;
        final mappedBuild = _minBuildForSaveVersion(saveVer);
        if (mappedBuild != null && (maxBuild == null || mappedBuild > maxBuild)) {
          maxBuild = mappedBuild;
        }
      }
    } catch (_) {
      return maxBuild;
    }
    return maxBuild;
  }

  /// 分块流式解压 `.msav`：只读出前 8 字节头（`'MSAV'` + big-endian int32）即停止，
  /// 避免大存档全量读入内存导致启动前卡顿或 OOM。
  static int? _readMsavVersion(File file) {
    RandomAccessFile? raf;
    try {
      raf = file.openSync();
      final header = Uint8List(8);
      var collected = 0;
      final sink = _BoundedByteSink(header, (n) => collected = n);
      final decoder = ZLibDecoder().startChunkedConversion(sink);

      const chunkSize = 4096;
      const maxCompressedRead = 64 * 1024;
      var totalRead = 0;
      while (collected < 8 && totalRead < maxCompressedRead) {
        final chunk = raf.readSync(chunkSize);
        if (chunk.isEmpty) break;
        totalRead += chunk.length;
        decoder.add(chunk);
      }
      if (collected < 8) {
        decoder.close();
      }
      if (collected < 8) return null;
      // Header: 'M', 'S', 'A', 'V'
      if (header[0] != 0x4D ||
          header[1] != 0x53 ||
          header[2] != 0x41 ||
          header[3] != 0x56) {
        return null;
      }
      final bd = ByteData.sublistView(header, 4, 8);
      return bd.getInt32(0, Endian.big);
    } catch (_) {
      return null;
    } finally {
      try {
        raf?.closeSync();
      } catch (_) {}
    }
  }

  static double? _minBuildForSaveVersion(int saveVersion) {
    if (saveVersion >= 8) return MindustryMajorVersion.v8Plus.minBuild;
    if (saveVersion >= 5) return MindustryMajorVersion.v7.minBuild;
    if (saveVersion == 4) return MindustryMajorVersion.v6.minBuild;
    if (saveVersion >= 1) return MindustryMajorVersion.v5.minBuild;
    return null;
  }
}

class _BoundedByteSink implements Sink<List<int>> {
  _BoundedByteSink(this.target, this.onCountChanged);

  final Uint8List target;
  final void Function(int count) onCountChanged;
  int _count = 0;

  @override
  void add(List<int> data) {
    if (_count >= target.length) return;
    final remaining = target.length - _count;
    final toCopy = data.length < remaining ? data.length : remaining;
    for (var i = 0; i < toCopy; i++) {
      target[_count + i] = data[i];
    }
    _count += toCopy;
    onCountChanged(_count);
  }

  @override
  void close() {}
}
