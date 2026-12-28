import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/archive_extract.dart' as archive_extract;
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;

/// 一个 JDK 版本的下载信息（地址 / 体积 / 语义化版本）
class JavaReleaseInfo {
  final int majorVersion;
  final String version;
  final String downloadUrl;
  final int size;

  const JavaReleaseInfo({
    required this.majorVersion,
    required this.version,
    required this.downloadUrl,
    required this.size,
  });
}

/// 配置 JAVA_HOME / PATH 的结果：哪些是这次写进去的、哪些本来就有
class EnvironmentConfigResult {
  bool javaHomeSet = false;
  bool javaHomeAlreadySet = false;
  bool pathUpdated = false;
  String? javaHome;
  String? existingJavaHome;

  bool get isFullyConfigured =>
      (javaHomeSet || javaHomeAlreadySet) && pathUpdated;
}

/// 从 Adoptium 取 JDK 下载地址、下载解压到启动器的 java 目录；
/// 另带一份「把 java 写进 JAVA_HOME / PATH」的环境配置
class JavaDownloader {
  static const String _apiBase = 'https://api.adoptium.net/v3';

  /// 获取可用的 Java 主版本号列表（8 及以上）
  static Future<List<int>> getAvailableVersions() async {
    try {
      final response = await cio.get(
        '$_apiBase/info/available_releases',
        responseType: ResponseType.json,
      );
      final data = response.data;
      if (data != null && data['available_releases'] is List) {
        final releases = data['available_releases'] as List;
        return releases
            .map((v) => (v as num).toInt())
            .where((v) => v >= 8)
            .toList()
          ..sort();
      }
    } catch (_) {}
    return [8, 11, 17, 21];
  }

  /// 获取某个主版本的发布信息（下载链接、大小等）
  static Future<JavaReleaseInfo?> getReleaseInfo(int version) async {
    try {
      final platformStr = _getPlatformString();
      final arch = _getArchString();

      final response = await cio.get(
        '$_apiBase/assets/latest/$version/hotspot',
        responseType: ResponseType.json,
      );

      final List releases = response.data as List;
      for (final release in releases) {
        if (release is! Map) continue;

        //Adoptium API 曾用 binaries[] 数组，现为 binary 单数对象；两者都兼容
        final raw = release['binaries'] ?? release['binary'];
        final List binaries;
        if (raw is List) {
          binaries = raw;
        } else if (raw is Map) {
          binaries = [raw];
        } else {
          continue;
        }

        for (final binary in binaries) {
          if (binary is! Map) continue;

          final os = binary['os']?.toString();
          final architecture = binary['architecture']?.toString();
          final imageType = binary['image_type']?.toString();
          final pkg = binary['package'] as Map<String, dynamic>?;

          if (os == platformStr &&
              architecture == arch &&
              imageType == 'jdk' &&
              pkg != null) {
            final versionData =
                release['version_data'] as Map<String, dynamic>?;

            return JavaReleaseInfo(
              majorVersion: version,
              version: versionData?['semver']?.toString() ?? version.toString(),
              downloadUrl: pkg['link']?.toString() ?? '',
              size: (pkg['size'] as num?)?.toInt() ?? 0,
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// 下载并解压 Java，返回 java 可执行文件的路径
  static Future<String?> downloadAndInstall({
    required int version,
    required String installDirPath,
    CancelToken? cancelToken,
    void Function(double progress)? onProgress,
    void Function(String status)? onStatus,
    HttpStatusCallback? onDownloadState,
    DownloadLogCallback? onLog,
  }) async {
    final extractDirPath = path.join(installDirPath, 'jdk-$version');
    //已安装则直接复用，跳过下载解压
    final existingJava = _findJavaExecutable(extractDirPath);
    if (existingJava != null) {
      onLog?.call(
        '检测到本地已安装 Java $version，直接复用',
        level: DownloadLogLevel.success,
        detail: existingJava,
      );
      onStatus?.call('Java $version 已安装');
      onProgress?.call(1.0);
      return existingJava;
    }

    final platformStr = _getPlatformString();
    final archStr = _getArchString();
    onLog?.call(
      '向 Adoptium 查询 Java $version 发行信息',
      detail: '平台：$platformStr / 架构：$archStr',
    );
    onStatus?.call('正在获取Java版本信息...');
    final info = await getReleaseInfo(version);
    if (info == null) {
      onLog?.call(
        '未能获取 Java $version 发行信息',
        level: DownloadLogLevel.error,
        detail: 'Adoptium API 未返回匹配的 $platformStr/$archStr JDK 包',
      );
      onStatus?.call('无法获取Java $version 的版本信息');
      return null;
    }

    final sizeMb = info.size > 0
        ? '${(info.size / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '未知大小';
    onLog?.call(
      '已获取发行信息：JDK ${info.version}（$sizeMb）',
      detail: '下载地址：${logSafeUrl(info.downloadUrl)}',
    );
    onStatus?.call('正在下载Java ${info.version}...');

    final archiveName = Platform.isWindows
        ? 'java-$version-temp.zip'
        : 'java-$version-temp.tar.gz';
    final archivePath = path.join(installDirPath, archiveName);

    await Directory(installDirPath).create(recursive: true);

    // 解压出 java 可执行文件才算装好；网络失败保留 .part 以便下次断点续传，
    // 仅在用户主动取消或解压失败时清理临时包与半份目录
    var installSucceeded = false;
    var downloadSucceeded = false;
    try {
      await cio.download(
        url: info.downloadUrl,
        savePath: archivePath,
        cancelToken: cancelToken,
        deleteOnError: false,
        onLog: onLog,
        onStatus: (state) {
          onDownloadState?.call(state);
          onProgress?.call(state.progress);
        },
      );
      downloadSucceeded = true;

      onLog?.call('开始解压 JDK 归档', detail: '目标目录：$extractDirPath');
      onStatus?.call('正在解压Java...');
      await extractArchive(archivePath, extractDirPath);

      final javaExe = _findJavaExecutable(extractDirPath);
      if (javaExe == null) {
        onLog?.call(
          '解压完成但未找到 Java 可执行文件',
          level: DownloadLogLevel.error,
          detail: '检查目录：$extractDirPath',
        );
        onStatus?.call('解压完成但未找到Java可执行文件');
        return null;
      }
      if (!Platform.isWindows) {
        await _ensureJdkExecutable(javaExe);
      }
      installSucceeded = true;

      // 先确认解出来的 JDK 可用再清临时包：删不掉只是留一个垃圾文件，不能连累装好的 JDK
      await _deleteQuietly(File(archivePath));
      onLog?.call(
        'Java ${info.version} 解压并校验通过',
        level: DownloadLogLevel.success,
        detail: javaExe,
      );

      onStatus?.call('Java ${info.version} 安装完成');
      return javaExe;
    } catch (e) {
      final cancelled = cancelToken?.isCancelled == true;
      final reason = CopperIO.describeError(e, cancelToken: cancelToken);
      if (cancelled) {
        onLog?.call('用户已取消 Java $version 下载', level: DownloadLogLevel.warning);
        onStatus?.call('已取消下载');
      } else {
        onLog?.call(
          downloadSucceeded ? 'Java $version 解压失败' : 'Java $version 下载失败',
          level: DownloadLogLevel.error,
          detail: reason,
        );
        onStatus?.call('安装失败：$reason');
      }
      return null;
    } finally {
      if (!installSucceeded) {
        await _deleteQuietly(Directory(extractDirPath));
        if (downloadSucceeded || cancelToken?.isCancelled == true) {
          await _deleteQuietly(File(archivePath));
          await _deleteQuietly(File('$archivePath.part'));
          await _deleteQuietly(File('$archivePath.part.json'));
        }
      }
    }
  }

  /// 清理失败只记警告：清理本身再抛会把已经装好的 JDK 一起带走
  static Future<void> _deleteQuietly(FileSystemEntity entity) async {
    try {
      if (entity is Directory) {
        if (await entity.exists()) await entity.delete(recursive: true);
      } else if (await entity.exists()) {
        await entity.delete();
      }
    } catch (error) {
      addLog(.warning, 'Java 安装清理失败：${removeNewlines('$error')}', tag: 'Java');
    }
  }

  /// 解压 zip / tar.gz 存档到指定目录
  ///
  /// 实现搬到 [extractArchive]（与 Android 桥的载荷共用，那边还要 tar.xz）
  @visibleForTesting
  static Future<void> extractArchive(
    String archivePath,
    String extractDirPath,
  ) => archive_extract.extractArchive(archivePath, extractDirPath);

  /// 在解压目录中查找 java 可执行文件
  static String? _findJavaExecutable(String dirPath) {
    final javaExeName = Platform.isWindows ? 'java.exe' : 'java';
    final directory = Directory(dirPath);
    if (!directory.existsSync()) return null;

    // 检查目录本身
    final directPath = path.join(dirPath, 'bin', javaExeName);
    if (File(directPath).existsSync()) return directPath;

    // 检查一层子目录（解压后通常有一层顶层文件夹）
    for (final entity in directory.listSync()) {
      if (entity is Directory) {
        final javaPath = path.join(entity.path, 'bin', javaExeName);
        if (File(javaPath).existsSync()) return javaPath;
      }
    }

    return null;
  }

  /// Linux / macOS 兜底确保 JDK bin/* 与 lib/jspawnhelper 具备可执行权限
  static Future<void> _ensureJdkExecutable(String javaExePath) async {
    final binDir = Directory(path.dirname(javaExePath));
    final jdkHome = path.dirname(binDir.path);
    final targets = <String>[javaExePath];
    if (binDir.existsSync()) {
      for (final entity in binDir.listSync()) {
        if (entity is File && entity.path != javaExePath) {
          targets.add(entity.path);
        }
      }
    }
    final jspawnhelper = File(path.join(jdkHome, 'lib', 'jspawnhelper'));
    if (jspawnhelper.existsSync()) {
      targets.add(jspawnhelper.path);
    }
    try {
      await Process.run('chmod', ['+x', ...targets]);
    } catch (_) {}
  }

  /// 读取 Windows 注册表用户级 PATH（避免把系统 PATH 一并塞回 setx 造成 1024 字符截断）
  static Future<String?> _readWindowsUserPath() async {
    try {
      final res = await Process.run('reg', [
        'query',
        r'HKCU\Environment',
        '/v',
        'Path',
      ], runInShell: false).timeout(const Duration(seconds: 5));
      if (res.exitCode != 0) return '';
      final match = RegExp(
        r'Path\s+REG_(?:EXPAND_)?SZ\s+(.*)',
        caseSensitive: false,
      ).firstMatch(res.stdout.toString());
      return match?.group(1)?.trim() ?? '';
    } catch (_) {
      return null;
    }
  }

  /// 配置 JAVA_HOME 和 PATH 环境变量
  ///
  /// JAVA_HOME 只能有一个，如果已经存在则不会覆盖；
  /// PATH 仅在用户级 PATH 中追加且受限于 setx 1024 字符安全阈值
  static Future<EnvironmentConfigResult> configureEnvironmentVariables(
    String javaHomePath,
  ) async {
    // javaHomePath 是 java.exe 的路径，需要取其上层 bin 的上级目录作为 JAVA_HOME
    final javaExeName = Platform.isWindows ? 'java.exe' : 'java';
    final javaHome = javaHomePath.endsWith(javaExeName)
        ? path.dirname(path.dirname(javaHomePath))
        : javaHomePath;

    final result = EnvironmentConfigResult();

    if (Platform.isWindows) {
      final existingJavaHome = Platform.environment['JAVA_HOME'];

      if (existingJavaHome != null && existingJavaHome.isNotEmpty) {
        result.javaHomeAlreadySet = true;
        result.existingJavaHome = existingJavaHome;
      } else {
        try {
          final res = await Process.run('setx', [
            'JAVA_HOME',
            javaHome,
          ], runInShell: false).timeout(const Duration(seconds: 10));
          if (res.exitCode == 0) {
            result.javaHomeSet = true;
            result.javaHome = javaHome;
          }
        } catch (_) {}
      }

      // 仅读写用户级 PATH，避免合并系统 PATH 后超过 setx 1024 字符上限导致截断
      final binDir = path.join(javaHome, 'bin');
      final userPath = await _readWindowsUserPath();
      if (userPath != null) {
        final alreadyInPath = userPath
            .split(';')
            .any((entry) => entry.trim().toLowerCase() == binDir.toLowerCase());
        if (alreadyInPath) {
          result.pathUpdated = true;
        } else {
          final newPath = userPath.isEmpty
              ? binDir
              : (userPath.endsWith(';') ? '$userPath$binDir' : '$userPath;$binDir');
          if (newPath.length <= 1024) {
            try {
              final res = await Process.run('setx', [
                'PATH',
                newPath,
              ], runInShell: false).timeout(const Duration(seconds: 10));
              if (res.exitCode == 0) {
                result.pathUpdated = true;
              }
            } catch (_) {}
          }
        }
      }
    } else if (Platform.isLinux || Platform.isMacOS) {
      final existingJavaHome = Platform.environment['JAVA_HOME'];

      if (existingJavaHome != null && existingJavaHome.isNotEmpty) {
        result.javaHomeAlreadySet = true;
        result.existingJavaHome = existingJavaHome;
      } else {
        result.javaHomeSet = true;
        result.javaHome = javaHome;
        await _appendToShellProfiles(javaHome);
      }
    }

    return result;
  }

  /// 将 JAVA_HOME 导出语句追加到 shell 配置文件
  static Future<void> _appendToShellProfiles(String javaHome) async {
    final home =
        Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        '';
    if (home.isEmpty) return;
    if (javaHome.isEmpty ||
        javaHome.contains('\n') ||
        javaHome.contains('\r') ||
        javaHome.contains('\x00')) {
      return;
    }
    final quotedJavaHome = "'${javaHome.replaceAll("'", "'\\''")}'";

    final exportLine =
        '\n# Java - Added by CopperLauncher\n'
        'export JAVA_HOME=$quotedJavaHome\n'
        'export PATH="\$JAVA_HOME/bin:\$PATH"\n';

    final profiles = [
      path.join(home, '.bashrc'),
      path.join(home, '.zshrc'),
      path.join(home, '.profile'),
    ];

    for (final profile in profiles) {
      final file = File(profile);
      if (await file.exists()) {
        try {
          final content = await file.readAsString();
          // 只追加导出语句本身；连 content 一起写会把整个配置文件翻倍
          if (!content.contains('JAVA_HOME')) {
            await file.writeAsString(exportLine, mode: FileMode.append);
          }
        } catch (_) {}
      }
    }
  }

  static String _getPlatformString() {
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    if (Platform.isMacOS) return 'mac';
    return 'linux';
  }

  static String _getArchString() {
    if (Platform.isWindows) {
      final arch = Platform.environment['PROCESSOR_ARCHITECTURE']
          ?.toLowerCase();
      if (arch == 'arm64') return 'aarch64';
      return 'x64';
    }
    if (Platform.isMacOS) {
      try {
        final result = Process.runSync('uname', ['-m'], runInShell: false);
        if (result.stdout.toString().trim() == 'arm64') return 'aarch64';
      } catch (_) {}
      return 'x64';
    }
    if (Platform.isLinux) {
      try {
        final result = Process.runSync('uname', ['-m'], runInShell: false);
        final machine = result.stdout.toString().trim();
        if (machine == 'aarch64') return 'aarch64';
      } catch (_) {}
      return 'x64';
    }
    return 'x64';
  }
}
