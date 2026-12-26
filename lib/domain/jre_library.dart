import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// 本地已安装的一份 Java 运行环境条目（支持不同版本与同版本不同变体，如 `jbr-21` / `openjdk-21`）
class JreEntry {
  const JreEntry({
    required this.id,
    required this.rootPath,
    required this.majorVersion,
    required this.implementor,
    required this.bytes,
  });

  /// 目录名 / 标识（在线安装默认为大版本号如 `25`，导入或重命名后可为 `jbr-21`、`OpenJDK 21` 等）
  final String id;
  final String rootPath;

  /// 从 `release` 文件或名称识别出的 Java 大版本号（如 `21`、`25`），识别不出为 null
  final String? majorVersion;

  /// 从 `release` 文件 `IMPLEMENTOR` 字段读出的发行商（如 `JetBrains s.r.o.`），识别不出为 null
  final String? implementor;

  final int bytes;
}

/// Android 桥的 **Java 运行环境库**（`<桥载荷根>/bridge/java/<条目名>/`）
///
/// 每个子目录一份 JRE 根（`bin/java` + `lib/modules`）。
/// - 在线安装的官方发行版按 Java 大版本命名（`17` / `25` …）；
/// - 本地导入或重命名的 JRE 支持任意安全名称（如 `jbr-21`、`openjdk-21`、`JBR 21 优化版`），
///   允许同一 Java 大版本的不同变体并存与独立选择；
/// - 用哪一份由 `runtime.json` 的 `jreVersion` 钉住，没钉就自动挑列表第一项（大版本高的优先）。
class JreLibrary {
  JreLibrary._();

  /// 能当 JRE 导入的压缩包后缀：与 [extractArchive] 支持的形态一致
  static const _archiveSuffixes = [
    '.zip',
    '.tar.xz',
    '.txz',
    '.tar.gz',
    '.tgz',
  ];

  /// 库目录 `bridge/java`；[bridgeDirPath] 只为用例注入，正常走 [AppPaths.bridge]
  static String javaDirPath({String? bridgeDirPath}) =>
      p.join(bridgeDirPath ?? AppPaths.bridge, 'java');

  /// 旧装法的 JRE 根 `bridge/jre`（兼容用；第一次读库时会尝试归位到 `java/<版本>`）
  static String legacyJreRootPath({String? bridgeDirPath}) =>
      bridgeDirPath == null ? AppPaths.bridgeJre : p.join(bridgeDirPath, 'jre');

  /// 某个 JRE 条目的根路径
  static String jreRootPathOf(String version, {String? bridgeDirPath}) =>
      p.join(javaDirPath(bridgeDirPath: bridgeDirPath), version);

  /// 校验并清理自定义 JRE 条目名：允许中英文、数字、点、下划线、短横线与空格；禁止路径穿越与斜杠
  static String sanitizeEntryName(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) {
      throw const PayloadImportException('名称不能为空');
    }
    if (cleaned.length > 64) {
      throw const PayloadImportException('名称不能超过 64 个字符');
    }
    if (cleaned.startsWith('.') ||
        cleaned.contains('/') ||
        cleaned.contains('\\') ||
        cleaned.contains('..') ||
        cleaned.contains(':')) {
      throw const PayloadImportException('名称不能包含 /、\\、:、.. 或以点开头');
    }
    return cleaned;
  }

  /// 列出库里已有的 JRE 条目详情（含大版本、发行商、占用空间），大版本高的在前
  static List<JreEntry> listEntries({String? bridgeDirPath}) {
    final roots = _installedRoots(bridgeDirPath: bridgeDirPath);
    final entries = <JreEntry>[
      for (final entry in roots.entries)
        JreEntry(
          id: entry.key,
          rootPath: entry.value,
          majorVersion: _javaMajorOfJre(entry.value, dirName: entry.key),
          implementor: _readImplementor(entry.value),
          bytes: _dirSizeOf(entry.value),
        ),
    ];
    entries.sort((a, b) => _compareEntries(b, a));
    return entries;
  }

  /// 库里已有的 JRE 条目名（只算 `bin/java` 与 `lib/modules` 都在的目录），大版本高的在前
  static List<String> localVersions({String? bridgeDirPath}) =>
      _installedRoots(bridgeDirPath: bridgeDirPath).keys.toList()
        ..sort((a, b) => _compareVersions(b, a));

  /// 当前选的 JRE 条目名：钉住的优先（**即使还没装**，启动时也要按它装）→ 库里第一项
  /// → 一份都没有返回 null
  static String? selectedVersion({String? bridgeDirPath}) {
    final pinned = BridgeRuntimeOptions.load(
      bridgeDirPath: bridgeDirPath,
    ).jreVersion;
    if (pinned != null && pinned.isNotEmpty) return pinned;

    final versions = localVersions(bridgeDirPath: bridgeDirPath);
    return versions.isEmpty ? null : versions.first;
  }

  /// 选中那份 JRE 的根路径
  ///
  /// 一份都没有时给旧装法路径 `bridge/jre`，`--java` 有个确定落点
  static String selectedJreRoot({String? bridgeDirPath}) {
    final version = selectedVersion(bridgeDirPath: bridgeDirPath);
    if (version == null) {
      return legacyJreRootPath(bridgeDirPath: bridgeDirPath);
    }
    final roots = _installedRoots(bridgeDirPath: bridgeDirPath);
    return roots[version] ??
        jreRootPathOf(version, bridgeDirPath: bridgeDirPath);
  }

  /// 钉住用哪个 JRE 条目（null = 跟随最新）：只写 runtime.json，不动库里的文件
  static Future<void> selectJreVersion(
    String? version, {
    String? bridgeDirPath,
  }) async {
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    options.jreVersion = version;
    await options.save(bridgeDirPath: bridgeDirPath);
  }

  /// 选中的那份齐不齐：钉住的版本没装也算不齐（启动时按它装）
  static bool isReady({String? bridgeDirPath}) {
    final version = selectedVersion(bridgeDirPath: bridgeDirPath);
    return version != null && hasVersion(version, bridgeDirPath: bridgeDirPath);
  }

  /// Android 版本设置里把单版本 JRE 存在 `Mindustry.java` 里的约定前缀
  static const String mindustryJavaPrefix = 'jre:';

  /// 构造存入 `Mindustry.java` 的 Android JRE 键（如 `jre:25`、`jre:jbr-21`）
  static String mindustryJavaKey(String version) => '$mindustryJavaPrefix$version';

  /// 从 `Mindustry.java` 读出 Android 指定的 JRE 条目名；桌面路径 / `auto` / null 返回 null
  static String? versionFromMindustryJava(String? java) {
    if (java == null || !java.startsWith(mindustryJavaPrefix)) return null;
    final ver = java.substring(mindustryJavaPrefix.length).trim();
    if (ver.isEmpty ||
        ver.startsWith('.') ||
        ver.contains('/') ||
        ver.contains('\\') ||
        ver.contains('..')) {
      return null;
    }
    return ver;
  }

  /// 为待导入的压缩包或目录生成建议名称（自动去后缀并避开已有重名）
  static String suggestImportName(
    String sourcePath, {
    String? bridgeDirPath,
  }) {
    var base = p.basename(p.normalize(sourcePath)).trim();
    final lower = base.toLowerCase();
    for (final suffix in _archiveSuffixes) {
      if (lower.endsWith(suffix)) {
        base = base.substring(0, base.length - suffix.length);
        break;
      }
    }
    base = base.replaceAll(RegExp(r'[/\\:]'), '-').trim();
    while (base.startsWith('.')) {
      base = base.substring(1).trim();
    }
    if (base.isEmpty) {
      if (FileSystemEntity.typeSync(sourcePath) ==
          FileSystemEntityType.directory) {
        final jreRoot = _jreRootIn(sourcePath);
        final major = jreRoot == null ? null : _javaMajorOfJre(jreRoot);
        if (major != null) base = 'jre-$major';
      }
    }
    if (base.isEmpty) base = 'custom-jre';
    if (base.length > 56) base = base.substring(0, 56).trim();

    final existing = localVersions(bridgeDirPath: bridgeDirPath).toSet();
    if (!existing.contains(base)) return base;
    for (var i = 2; i <= 99; i++) {
      final candidate = '$base-$i';
      if (!existing.contains(candidate)) return candidate;
    }
    return '$base-${DateTime.now().millisecondsSinceEpoch}';
  }

  /// 重命名本地已安装的 JRE 条目，同步更新 `runtime.json` 中的 `jreVersion` 钉选
  static Future<String> renameVersion(
    String oldId,
    String newRawName, {
    String? bridgeDirPath,
  }) async {
    final newId = sanitizeEntryName(newRawName);
    if (newId == oldId) return oldId;
    final roots = _installedRoots(bridgeDirPath: bridgeDirPath);
    final oldPath = roots[oldId];
    if (oldPath == null) {
      throw PayloadImportException('找不到名为 $oldId 的 Java 运行环境');
    }
    if (roots.containsKey(newId)) {
      throw PayloadImportException('已存在名为 $newId 的 Java 运行环境');
    }

    final targetDir = Directory(
      jreRootPathOf(newId, bridgeDirPath: bridgeDirPath),
    );
    await targetDir.parent.create(recursive: true);
    await Directory(oldPath).rename(targetDir.path);

    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.jreVersion == oldId) {
      options.jreVersion = newId;
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    addLogAndPrint(
      .info,
      'Android 桥：Java 运行环境已重命名 $oldId → $newId',
      tag: 'Bridge',
    );
    return newId;
  }

  /// 删除本地已安装的指定 JRE 条目；若刚好是当前钉选则同时清除钉选
  static Future<bool> deleteVersion(
    String version, {
    String? bridgeDirPath,
  }) async {
    final roots = _installedRoots(bridgeDirPath: bridgeDirPath);
    final rootPath = roots[version];
    if (rootPath == null) return false;
    final dir = Directory(rootPath);
    if (dir.existsSync()) {
      _deleteQuietly(dir);
    }
    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.jreVersion == version) {
      options.jreVersion = null;
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return !dir.existsSync();
  }

  /// 指定 JRE 条目那份齐不齐（联网安装前判断要不要重下）
  static bool hasVersion(String version, {String? bridgeDirPath}) =>
      _installedRoots(bridgeDirPath: bridgeDirPath).containsKey(version);

  /// 按条目名或 Java 大版本号查找本地已安装的匹配 JRE（解决重命名后一键装齐重复下载同一个 Java）
  static JreEntry? findMatchingEntry(
    String versionOrId, {
    String? bridgeDirPath,
  }) {
    final target = versionOrId.trim();
    if (target.isEmpty) return null;
    final entries = listEntries(bridgeDirPath: bridgeDirPath);
    for (final entry in entries) {
      if (entry.id == target) return entry;
    }
    if (int.tryParse(target) != null) {
      for (final entry in entries) {
        if (entry.majorVersion == target) return entry;
      }
    }
    return null;
  }

  /// 是否已安装指定条目名，或已安装同 Java 大版本的重命名条目
  static bool hasEntryOrMajorVersion(
    String versionOrId, {
    String? bridgeDirPath,
  }) => findMatchingEntry(versionOrId, bridgeDirPath: bridgeDirPath) != null;

  /// 本地导入 Java 运行环境：压缩包（zip / tar.xz / tar.gz）或已经解压好的目录
  ///
  /// 先收进与库同层的临时目录，验过 `bin/java` 与 `lib/modules` 才换到
  /// `bridge/java/<条目名>/`；中途失败旧的那份原样留着，返回落到的 JRE 根路径。
  ///
  /// [name] / [version] 支持自定义变体名称（如 `jbr-21`、`openjdk-21`、`25`）；
  /// 都不给时按 `release` 文件大版本号识别，若同大版本已存在则结合发行商或后缀避开覆盖。
  static Future<String> importJre(
    String sourcePath, {
    String? version,
    String? name,
    void Function(String status)? onStatus,
    String? bridgeDirPath,
  }) async {
    final sourceType = FileSystemEntity.typeSync(sourcePath);
    if (sourceType == FileSystemEntityType.notFound) {
      throw const PayloadImportException('选的路径不在了，重新选一次');
    }
    if (sourceType == FileSystemEntityType.file &&
        !_archiveSuffixes.any(
          (suffix) => sourcePath.toLowerCase().endsWith(suffix),
        )) {
      throw const PayloadImportException(
        '只收 zip / tar.xz / tar.gz 压缩包，或者已经解压好的 JRE 目录',
      );
    }

    final rootPath = bridgeDirPath ?? AppPaths.bridge;
    Directory(rootPath).createSync(recursive: true);
    // 临时目录与库同一层：换到位靠改名，不跨文件系统复制
    final stagingDir = Directory(p.join(rootPath, 'tmp', 'jre-importing'));
    _deleteQuietly(stagingDir);
    stagingDir.createSync(recursive: true);

    late final String targetId;
    try {
      final String stagedJreRootPath;
      if (sourceType == FileSystemEntityType.directory) {
        onStatus?.call('正在收集本地 Java 运行环境…');
        final sourceJreRootPath = _jreRootIn(sourcePath);
        if (sourceJreRootPath == null) {
          throw const PayloadImportException(
            '这个目录里没有 bin/java 和 lib/modules，不是可用的 Java 运行环境',
          );
        }
        await _copyDirectoryContents(Directory(sourceJreRootPath), stagingDir);
        stagedJreRootPath = stagingDir.path;
      } else {
        onStatus?.call('正在解压 Java 运行环境…');
        await extractArchive(sourcePath, stagingDir.path);
        final extractedJreRootPath = _jreRootIn(stagingDir.path);
        if (extractedJreRootPath == null) {
          throw const PayloadImportException(
            '这个压缩包里没有 bin/java 和 lib/modules，不是可用的 Java 运行环境',
          );
        }
        stagedJreRootPath = extractedJreRootPath;
      }

      targetId = _resolveImportId(
        explicitName: name,
        explicitVersion: version,
        stagedJreRootPath: stagedJreRootPath,
        sourcePath: sourcePath,
        fromDirectory: sourceType == FileSystemEntityType.directory,
        bridgeDirPath: bridgeDirPath,
      );

      onStatus?.call('正在放入 Java 运行环境…');
      await _replaceVersionDirectory(
        stagedJreRootPath,
        targetId,
        bridgeDirPath: bridgeDirPath,
      );
    } on PayloadImportException {
      rethrow;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '本地导入 Java 运行环境失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      throw const PayloadImportException('这份文件收不进来：解压或复制出错，换一份再试');
    } finally {
      // 换到位后这里只剩空壳或压缩包自带的散件
      _deleteQuietly(stagingDir);
    }

    final jreRootPath = jreRootPathOf(
      targetId,
      bridgeDirPath: bridgeDirPath,
    );
    await _ensureJavaExecutable(jreRootPath);
    await selectJreVersion(targetId, bridgeDirPath: bridgeDirPath);
    addLogAndPrint(
      .info,
      'Android 桥：本地导入了 Java 运行环境（$targetId）',
      tag: 'Bridge',
    );
    return jreRootPath;
  }

  /// 联网安装用：把下好的两个包叠在同一棵树解开，落到 `bridge/java/<版本>/`
  ///
  /// [version] 是 Java 大版本（release tag `jre<版本>` 决定的那个）；解完写一份
  /// `.installed-version` 标记便于排查；[archivePaths] 解完就删。先解到临时目录，
  /// 验过才换到位，中途失败旧的同版本那份原样留着
  static Future<String> installJreFromArchive({
    required String version,
    required List<String> archivePaths,
    void Function(String status)? onStatus,
    String? bridgeDirPath,
  }) async {
    final targetVersion = _normalizeVersion(version);
    final rootPath = bridgeDirPath ?? AppPaths.bridge;
    final stagingDir = Directory(p.join(rootPath, 'tmp', 'jre-installing'));
    _deleteQuietly(stagingDir);
    stagingDir.createSync(recursive: true);

    try {
      onStatus?.call('正在解压 Java 运行环境…');
      for (final archivePath in archivePaths) {
        // 两个包都对着 JRE 根打的，直接叠在同一棵树
        await extractArchive(archivePath, stagingDir.path);
      }
      final extractedJreRootPath = _jreRootIn(stagingDir.path);
      if (extractedJreRootPath == null) {
        throw const PayloadImportException(
          '解出来的文件里没有 bin/java 和 lib/modules，下载可能不完整',
        );
      }

      onStatus?.call('正在放入 Java 运行环境…');
      await _replaceVersionDirectory(
        extractedJreRootPath,
        targetVersion,
        bridgeDirPath: bridgeDirPath,
      );
    } finally {
      // 留着解压到一半的树只会占地方；压缩包不动，失败时还能直接重试
      _deleteQuietly(stagingDir);
    }

    final jreRootPath = jreRootPathOf(
      targetVersion,
      bridgeDirPath: bridgeDirPath,
    );
    await File(
      p.join(jreRootPath, '.installed-version'),
    ).writeAsString(targetVersion);
    await _ensureJavaExecutable(jreRootPath);
    for (final archivePath in archivePaths) {
      _deleteQuietly(File(archivePath));
    }
    return jreRootPath;
  }

  /// 解析导入落盘的条目名：优先显式 [explicitName] / [explicitVersion]，否则从 `release` 或文件名推断
  static String _resolveImportId({
    required String? explicitName,
    required String? explicitVersion,
    required String stagedJreRootPath,
    required String sourcePath,
    required bool fromDirectory,
    String? bridgeDirPath,
  }) {
    if (explicitName != null && explicitName.trim().isNotEmpty) {
      return sanitizeEntryName(explicitName);
    }
    if (explicitVersion != null && explicitVersion.trim().isNotEmpty) {
      return sanitizeEntryName(explicitVersion);
    }
    final version = _javaMajorOfJre(
      stagedJreRootPath,
      dirName: fromDirectory ? p.basename(p.normalize(sourcePath)) : null,
    );
    if (version == null) {
      return suggestImportName(sourcePath, bridgeDirPath: bridgeDirPath);
    }
    return version;
  }

  /// 联网安装用的 Java 大版本校验：只收纯数字（`17` / `25`）
  static String _normalizeVersion(String raw) {
    final cleaned = raw.trim();
    if (!RegExp(r'^\d+$').hasMatch(cleaned) || int.parse(cleaned) < 8) {
      throw const PayloadImportException('Java 版本要写成大版本号，例如 17、25');
    }
    return cleaned;
  }

  /// 一份 JRE 的 Java 大版本：`release` 里的 `JAVA_VERSION="25.0.1"` → `25`；
  /// 没有就退回目录名（纯数字，或 `jdk-17` / `jbr-21` / `jre25` 这类形态）
  static String? _javaMajorOfJre(String rootPath, {String? dirName}) {
    final release = File(p.join(rootPath, 'release'));
    if (release.existsSync()) {
      try {
        final match = _releaseVersionPattern.firstMatch(
          release.readAsStringSync(),
        );
        if (match != null) return match.group(1);
      } catch (_) {
        // 读不出来就退回目录名
      }
    }
    return _majorFromName(dirName ?? p.basename(rootPath));
  }

  /// 从 `release` 文件读取 `IMPLEMENTOR` 字段（如 `JetBrains s.r.o.`、`Eclipse Adoptium`）
  static String? _readImplementor(String rootPath) {
    final release = File(p.join(rootPath, 'release'));
    if (!release.existsSync()) return null;
    try {
      final match = _releaseImplementorPattern.firstMatch(
        release.readAsStringSync(),
      );
      final raw = match?.group(1)?.trim();
      if (raw == null || raw.isEmpty) return null;
      return raw;
    } catch (_) {
      return null;
    }
  }

  static String? _majorFromName(String name) {
    final trimmed = name.trim();
    final pure = RegExp(r'^(\d+)$').firstMatch(trimmed);
    final tagged = RegExp(
      r'(?:^|[-_\s])(?:jre|jdk|java|jbr|openjdk|temurin|zulu|graalvm)[-_.\s]?(\d+)(?:\D|$)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    final raw = pure?.group(1) ?? tagged?.group(1);
    if (raw == null) return null;
    final value = int.tryParse(raw);
    // 旧装法的目录名是构建号（可能是 6 这种小数字），不当版本用
    return value != null && value >= 8 ? '$value' : null;
  }

  /// 库里的条目名 → JRE 根。按目录名分别索引，支持同大版本的多变体并存
  static Map<String, String> _installedRoots({String? bridgeDirPath}) {
    _migrateLegacyLayout(bridgeDirPath: bridgeDirPath);
    final roots = <String, String>{};

    final javaDir = Directory(javaDirPath(bridgeDirPath: bridgeDirPath));
    if (javaDir.existsSync()) {
      for (final entity in javaDir.listSync()) {
        if (entity is! Directory || !_looksLikeJre(entity.path)) continue;
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        roots[name] = entity.path;
      }
    }

    // 迁移失败 / 还没搬的平铺那份：仍算已安装，只是根还在 bridge/jre
    final legacyRoot = legacyJreRootPath(bridgeDirPath: bridgeDirPath);
    if (_looksLikeJre(legacyRoot)) {
      final version = _javaMajorOfJre(legacyRoot, dirName: null) ?? 'jre';
      roots.putIfAbsent(version, () => legacyRoot);
    }
    return roots;
  }

  /// 把旧布局归位：平铺 `bridge/jre` 与纯小数字构建号 `java/<1..7>` → `java/<大版本>`
  ///
  /// 不再碰自定义变体目录名（如 `jbr-21`、`openjdk-21`），以免覆盖或误删用户命名的变体。
  static void _migrateLegacyLayout({String? bridgeDirPath}) {
    final javaDir = Directory(javaDirPath(bridgeDirPath: bridgeDirPath));
    if (!_migratedDirs.add(javaDir.path)) return;
    try {
      javaDir.createSync(recursive: true);
    } catch (_) {
      return;
    }

    final legacyRoot = legacyJreRootPath(bridgeDirPath: bridgeDirPath);
    if (_looksLikeJre(legacyRoot)) {
      final version = _javaMajorOfJre(legacyRoot, dirName: null);
      if (version != null) {
        final target = Directory(
          jreRootPathOf(version, bridgeDirPath: bridgeDirPath),
        );
        if (!_looksLikeJre(target.path)) {
          _moveJreDirectory(Directory(legacyRoot), target);
        }
      }
    }

    final entities = javaDir.listSync();
    for (final entity in entities) {
      if (entity is! Directory || !_looksLikeJre(entity.path)) continue;
      final name = p.basename(entity.path);
      final numericBuild = int.tryParse(name);
      // 仅归位旧版小构建号目录（< 8），保留所有大版本号与自定义变体名称
      if (numericBuild == null || numericBuild >= 8) continue;
      final version = _javaMajorOfJre(entity.path, dirName: name);
      if (version == null || version == name) continue;
      final target = Directory(
        jreRootPathOf(version, bridgeDirPath: bridgeDirPath),
      );
      if (_looksLikeJre(target.path)) {
        _deleteQuietly(entity);
        addLogAndPrint(
          .info,
          'Android 桥：删掉重复的旧构建号 Java 运行环境 ${entity.path}（已有 Java $version）',
          tag: 'Bridge',
        );
        continue;
      }
      _moveJreDirectory(entity, target);
    }
  }

  static void _moveJreDirectory(Directory from, Directory to) {
    try {
      if (to.existsSync()) _deleteQuietly(to);
      from.renameSync(to.path);
      addLogAndPrint(
        .info,
        'Android 桥：Java 运行环境按大版本归位 '
        '${p.basename(from.path)} → ${p.basename(to.path)}',
        tag: 'Bridge',
      );
    } catch (error) {
      addLogAndPrint(
        .warning,
        'Java 运行环境归位失败（${from.path}）：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
    }
  }

  /// 找 JRE 根：含 `bin/java` 与 `lib/modules` 的那一层，压缩包里常还套一层目录
  static String? _jreRootIn(String rootPath) {
    if (_looksLikeJre(rootPath)) return rootPath;
    final rootDir = Directory(rootPath);
    if (!rootDir.existsSync()) return null;
    for (final entity in rootDir.listSync()) {
      if (entity is Directory && _looksLikeJre(entity.path)) {
        return entity.path;
      }
    }
    return null;
  }

  /// 这一层是不是 JRE：`bin/java`（ABI 分包给的）与 `lib/modules`（ABI 无关包给的）都在
  static bool _looksLikeJre(String dirPath) =>
      File(p.join(dirPath, 'bin', 'java')).existsSync() &&
      File(p.join(dirPath, 'lib', 'modules')).existsSync();

  /// 把 [sourceDir] 里的内容按相对结构复制到 [targetDir]
  static Future<void> _copyDirectoryContents(
    Directory sourceDir,
    Directory targetDir,
  ) async {
    await targetDir.create(recursive: true);
    await for (final entity in sourceDir.list(
      recursive: true,
      followLinks: false,
    )) {
      final relativePath = p.relative(entity.path, from: sourceDir.path);
      final targetPath = p.join(targetDir.path, relativePath);
      if (entity is Directory) {
        await Directory(targetPath).create(recursive: true);
      } else if (entity is File) {
        await Directory(p.dirname(targetPath)).create(recursive: true);
        await entity.copy(targetPath);
      }
    }
  }

  /// 把验过的目录换到 `bridge/java/<条目名>`：旧的先挪到临时目录，新的挪过去再删旧的
  static Future<void> _replaceVersionDirectory(
    String stagedJreRootPath,
    String version, {
    String? bridgeDirPath,
  }) async {
    final targetDir = Directory(
      jreRootPathOf(version, bridgeDirPath: bridgeDirPath),
    );
    final backupDir = Directory(
      p.join(bridgeDirPath ?? AppPaths.bridge, 'tmp', 'jre-old'),
    );
    _deleteQuietly(backupDir);
    await targetDir.parent.create(recursive: true);

    final hasOldJre = targetDir.existsSync();
    if (hasOldJre) await targetDir.rename(backupDir.path);
    try {
      await Directory(stagedJreRootPath).rename(targetDir.path);
    } catch (error) {
      // 新的没挪过去就把旧的挪回来，别让这个版本凭空没了
      if (hasOldJre && backupDir.existsSync()) {
        await backupDir.rename(targetDir.path);
      }
      rethrow;
    }
    if (hasOldJre) _deleteQuietly(backupDir);
  }

  /// 解压 / 复制都不带权限位，非 Windows 上给 `bin/java` 补个可执行位
  static Future<void> _ensureJavaExecutable(String jreRootPath) async {
    if (Platform.isWindows) return;
    final javaPath = p.join(jreRootPath, 'bin', 'java');
    if (!File(javaPath).existsSync()) return;

    try {
      final result = await Process.run('chmod', ['755', javaPath]);
      if (result.exitCode == 0) return;
    } catch (_) {
      // 没有 chmod 的环境（沙箱）不让导入因此失败
    }
    addLogAndPrint(
      .warning,
      'Java 运行环境的 bin/java 没补上可执行位，启动前要确认权限',
      tag: 'Bridge',
    );
  }

  static int _dirSizeOf(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return 0;
    var total = 0;
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            total += entity.lengthSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
    return total;
  }

  static int _compareEntries(JreEntry a, JreEntry b) {
    final left = int.tryParse(a.majorVersion ?? '');
    final right = int.tryParse(b.majorVersion ?? '');
    if (left != null && right != null && left != right) {
      return left.compareTo(right);
    }
    if (left != null && right == null) return 1;
    if (left == null && right != null) return -1;
    return a.id.toLowerCase().compareTo(b.id.toLowerCase());
  }

  static int _compareVersions(String a, String b) {
    final left = int.tryParse(a) ?? int.tryParse(_majorFromName(a) ?? '');
    final right = int.tryParse(b) ?? int.tryParse(_majorFromName(b) ?? '');
    if (left != null && right != null && left != right) {
      return left.compareTo(right);
    }
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static void _deleteQuietly(FileSystemEntity entity) {
    try {
      if (entity.existsSync()) entity.deleteSync(recursive: true);
    } catch (error) {
      addLogAndPrint(
        .warning,
        '整理 Java 运行环境时删不掉 ${entity.path}：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
    }
  }

  /// 已经扫过旧布局的库目录（同一进程只归位一次，避免每次读都碰文件系统）
  static final Set<String> _migratedDirs = <String>{};

  /// `release` 里的 `JAVA_VERSION="25.0.1"` → `25`
  static final RegExp _releaseVersionPattern = RegExp(
    r'^JAVA_VERSION="?(\d+)',
    multiLine: true,
  );

  /// `release` 里的 `IMPLEMENTOR="JetBrains s.r.o."`
  static final RegExp _releaseImplementorPattern = RegExp(
    r'^IMPLEMENTOR="?([^"\r\n]+)"?',
    multiLine: true,
  );
}
