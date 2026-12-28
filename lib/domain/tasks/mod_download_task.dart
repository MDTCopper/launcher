import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:path/path.dart' as p;

import 'package:copper_launcher/domain/task_log.dart';
import '../../util/format/byte_unit.dart';
import '../mod_install.dart';
import '../task.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

class JavaModDownloadTask extends Task {
  final ModOfficialListEntry modListMeta;
  final ModRelease modMeta;
  final int mainAssetIndex;
  final String savePath;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;

  File? file;

  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;

  List<HttpChunkInfo> chunks = [];

  /// 去重时要在哪些目录里找同一个 mod 的旧文件；不传就只看 [savePath]
  final List<String>? modsDirs;

  /// 目标数据目录的 settings.bin：旧版本可能只在设置里被禁用；不传就只看文件名
  final String? settingsPath;

  JavaModDownloadTask({
    required this.modListMeta,
    required this.modMeta,
    required this.savePath,
    this.mainAssetIndex = 0,
    this.modsDirs,
    this.settingsPath,
  });

  @override
  TaskIcon get displayIcon => TaskIcon.mod;

  @override
  String get displayTitle => '下载模组 ${modListMeta.name}';

  @override
  String? get displaySubtitle => super.displaySubtitle ?? modMeta.tag;

  @override
  bool get keepsAliveInBackground => true;

  @override
  bool get canPause => status == TaskStatus.process;

  @override
  bool get canResume => status == TaskStatus.paused;

  @override
  void cancel() {
    _pausedByUser = false;
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() {
    if (status != TaskStatus.process) return;
    _pausedByUser = true;
    super.pause();
    cancelToken.cancel('paused');
  }

  @override
  void resume() {
    if (status != TaskStatus.paused) return;
    _pausedByUser = false;
    cancelToken = CancelToken();
    super.resume();
  }

  Future<void> _deleteQuietly(File? target) async {
    if (target == null) return;
    try {
      if (await target.exists()) await target.delete();
    } catch (_) {}
  }

  Future<void> _download() async {
    final modTag = '${modListMeta.name}(${modMeta.tag})';
    var downloadCompleted = false;

    recordTaskLog(
      LogEntry(LogType.info, '开始下载 Java 模组 [$modTag]', detail: '保存目录：$savePath'),
    );
    addLog(.info, '下载模组 [$modTag]：类型 Java', tag: 'ModDownload');

    try {
      if (modMeta.assets.isEmpty ||
          mainAssetIndex < 0 ||
          mainAssetIndex >= modMeta.assets.length) {
        throw const FormatException('模组元数据未提供可用的下载资产：可能未编译 Java 并发布');
      }

      final asset = modMeta.assets[mainAssetIndex];
      final rawName = p.basename(asset.name.trim().replaceAll('\\', '/'));
      final fileName = WindowsFileNameValidator.sanitizeFileName(
        rawName.isEmpty ? '${modListMeta.name}.jar' : rawName,
      );

      var path = p.join(savePath, fileName);
      final targetFile = File(path);
      file = targetFile;
      await targetFile.parent.create(recursive: true);

      final url = asset.url;

      addFlowLog('准备下载资产：$fileName', detail: logSafeUrl(url));
      await cio.download(
        url: url,
        savePath: targetFile.path,
        cancelToken: cancelToken,
        deleteOnError: false,
        onLog: logDownloadEvent,
        onStatus: (s) {
          totalSize = s.total;
          downloadedSize = s.downloaded;
          speed = s.speed;
          progress = s.total > 0 ? (s.downloaded / s.total).clamp(0.0, 1.0) : 0;
          chunks = s.chunks;
          setTransferProgress(
            TaskTransferProgress(
              doneBytes: s.downloaded,
              totalBytes: s.total,
              bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
              phase: '正在下载模组',
            ),
          );
          updateDisplay();
        },
      );
      downloadCompleted = true;

      //校验：合并是否损坏 + 能否解析
      if (totalSize > 0 && await targetFile.length() != totalSize) {
        throw Exception('文件可能在合并过程中损坏');
      }
      final reader = await FileReader.fromPath(path);
      final mod = reader.mod;
      if (mod == null) throw Exception('mod.json 解析失败');

      //同一个 mod 只留刚下载的这份：旧版本文件删掉，旧版本是禁用态就沿用禁用名
      final installed = await dedupeInstalledMod(
        installedPath: path,
        mod: mod,
        modsDirs: modsDirs ?? [savePath],
        modStates: await readInstalledModStates(settingsPath),
      );
      path = installed.path;
      file = File(path);

      status = TaskStatus.completed;

      recordTaskLog(
        LogEntry(LogType.success, '[$modTag] 下载并校验完成', detail: path),
      );
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          recordTaskLog(LogEntry(LogType.info, '已暂停下载'));
        } else {
          status = TaskStatus.cancel;
          if (downloadCompleted) {
            await _deleteQuietly(file);
          } else if (file != null) {
            await _deleteQuietly(File('${file!.path}.part'));
            await _deleteQuietly(File('${file!.path}.part.json'));
          }
          debugPrint('取消下载：$e');
          recordTaskLog(LogEntry(LogType.info, '已取消下载'));
        }
      } else {
        final reason = CopperIO.describeError(e, cancelToken: cancelToken);
        status = TaskStatus.failed;
        debugPrint('模组下载失败：$reason');
        recordTaskLog(LogEntry(LogType.error, '模组下载失败', detail: reason));
        feedbackNotice(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '模组下载失败',
          content: reason,
          groupKey: 'mod_download_err',
        );
        addLog(.error, removeNewlines('$e'), tag: 'ModDownload');
        // 仅清理本次已落盘但校验未通过的新文件，绝不删用户原有的正常模组
        if (downloadCompleted) {
          await _deleteQuietly(file);
        }
      }
    } finally {
      updateDisplay();
    }
  }

  @override
  Future<void> runTask() async {
    await _download();
  }
}

class ZipModDownloadTask extends Task {
  final ModOfficialListEntry modListMeta;
  final ModRelease modMeta;
  final int mainAssetIndex;
  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;
  final String savePath;
  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;
  File? file;

  /// 去重时要在哪些目录里找同一个 mod 的旧文件；不传就只看 [savePath]
  final List<String>? modsDirs;

  /// 目标数据目录的 settings.bin：旧版本可能只在设置里被禁用；不传就只看文件名
  final String? settingsPath;

  ZipModDownloadTask(
    this.modListMeta,
    this.modMeta,
    this.savePath, {
    this.mainAssetIndex = 0,
    this.modsDirs,
    this.settingsPath,
  }) : assert(!modListMeta.hasJava, '下载模组只能为非Java');

  @override
  TaskIcon get displayIcon => TaskIcon.mod;

  @override
  String get displayTitle => '下载模组 ${modListMeta.name}';

  @override
  String? get displaySubtitle => super.displaySubtitle ?? modMeta.tag;

  void _updateProgress(int size, int total) {
    if (total > 0) {
      progress = (size / total).clamp(0.0, 1.0);
      return;
    }
    //没有总大小，只能做一个伪进度
    total = 2 * MB;
    progress = size / (total + size);
  }

  Future<void> _progressMoveTo100() async {
    final p = progress ?? 0.0;
    if (p >= 1.0) {
      progress = 1.0;
      updateDisplay();
      return;
    }

    final times = (8 + 20 * (1 - p)).ceil();

    for (int i = 0; i < times; i++) {
      final c = CurveTween(
        curve: Curves.fastEaseInToSlowEaseOut,
      ).transform(i / times);
      progress = min(1.0, c * (1 - p) + p);
      updateDisplay();
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<void> _deleteQuietly(File? target) async {
    if (target == null) return;
    try {
      if (await target.exists()) await target.delete();
    } catch (_) {}
  }

  Future<void> _download() async {
    final modTag = '${modListMeta.name} (${modMeta.tag})';
    var downloadCompleted = false;

    recordTaskLog(
      LogEntry(LogType.info, '开始下载 Zip 模组 [$modTag]', detail: '保存目录：$savePath'),
    );
    addLog(.info, '下载模组 [$modTag]：类型 Zip', tag: 'ModDownload');

    if (modMeta.assets.isEmpty ||
        mainAssetIndex < 0 ||
        mainAssetIndex >= modMeta.assets.length) {
      //一般情况不会触发
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '模组下载失败',
        content: '模组元数据未提供下载链接：可能未正常发布',
        groupKey: 'mod_download_err',
      );
      status = .failed;
      updateDisplay();
      return;
    }
    // 有 assets 时文件名用 asset.name（清洗路径段后保留原扩展名）
    final asset = modMeta.assets[mainAssetIndex];
    final rawName = p.basename(asset.name.trim().replaceAll('\\', '/'));
    final fileName = WindowsFileNameValidator.sanitizeFileName(
      rawName.isEmpty ? '${modListMeta.name}.zip' : rawName,
    );
    final url = asset.url;

    try {
      var path = p.join(savePath, fileName);

      final targetFile = File(path);
      file = targetFile;
      await targetFile.parent.create(recursive: true);

      addFlowLog('准备下载资产：$fileName', detail: logSafeUrl(url));
      await cio.download(
        url: url,
        savePath: path,
        cancelToken: cancelToken,
        deleteOnError: false,
        onLog: logDownloadEvent,
        onStatus: (s) {
          downloadedSize = s.downloaded;
          totalSize = s.total;
          speed = s.speed;
          _updateProgress(s.downloaded, s.total > 0 ? s.total : -1);
          setTransferProgress(
            TaskTransferProgress(
              doneBytes: s.downloaded,
              totalBytes: s.total,
              bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
              phase: '正在下载模组',
            ),
          );
          updateDisplay();
        },
      );
      downloadCompleted = true;

      //校验：合并是否损坏 + 能否解析（未知总大小跳过）
      if (totalSize > 0 && await targetFile.length() != totalSize) {
        throw Exception('文件可能在合并过程中损坏');
      }

      final reader = await FileReader.fromPath(path);
      final mod = reader.mod;
      if (mod == null) throw Exception('mod.json 解析失败');

      //同一个 mod 只留刚下载的这份：旧版本文件删掉，旧版本是禁用态就沿用禁用名
      final installed = await dedupeInstalledMod(
        installedPath: path,
        mod: mod,
        modsDirs: modsDirs ?? [savePath],
        modStates: await readInstalledModStates(settingsPath),
      );
      path = installed.path;
      file = File(path);

      await _progressMoveTo100();

      status = TaskStatus.completed;
      recordTaskLog(
        LogEntry(LogType.success, '[$modTag] 下载并校验完成', detail: file!.path),
      );
      addLog(.info, '[$modTag] 下载完成，存储路径 [${file!.path}]', tag: 'ModDownload');
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          recordTaskLog(LogEntry(LogType.info, '已暂停下载'));
        } else {
          status = TaskStatus.cancel;
          if (downloadCompleted) {
            await _deleteQuietly(file);
          } else if (file != null) {
            await _deleteQuietly(File('${file!.path}.part'));
            await _deleteQuietly(File('${file!.path}.part.json'));
          }
          recordTaskLog(LogEntry(LogType.info, '已取消下载'));
          addLog(.info, '取消下载 [$modTag]', tag: 'ModDownload');
        }
      } else {
        final reason = CopperIO.describeError(e, cancelToken: cancelToken);
        status = TaskStatus.failed;
        recordTaskLog(LogEntry(LogType.error, '模组下载失败', detail: reason));
        feedbackNotice(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '模组下载失败',
          content: reason,
          groupKey: 'mod_download_err',
        );
        addLog(.error, '模组下载失败：${removeNewlines('$e')}', tag: 'ModDownload');
        if (downloadCompleted) await _deleteQuietly(file);
      }
    } finally {
      updateDisplay();
    }
  }

  @override
  bool get keepsAliveInBackground => true;

  @override
  bool get canPause => status == TaskStatus.process;

  @override
  bool get canResume => status == TaskStatus.paused;

  @override
  void cancel() {
    _pausedByUser = false;
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() {
    if (status != TaskStatus.process) return;
    _pausedByUser = true;
    super.pause();
    cancelToken.cancel('paused');
  }

  @override
  void resume() {
    if (status != TaskStatus.paused) return;
    _pausedByUser = false;
    cancelToken = CancelToken();
    super.resume();
  }

  @override
  Future<void> runTask() async {
    await _download();
  }
}

/// 源码下载任务：下载 GitHub 仓库源码 zip
///
/// 可选 [modMeta]（对应某版本 tag）；为空则下载最新仓库源码（main/master 分支）。
/// 源码 zip 无总大小，走伪进度；未经编译的 java 源码无法直接载入（由页面提醒）。
class SourceModDownloadTask extends Task {
  final ModOfficialListEntry modListMeta;
  final ModRelease? modMeta;
  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;
  final String savePath;
  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;
  File? file;

  /// 去重时要在哪些目录里找同一个 mod 的旧文件；不传就只看 [savePath]
  final List<String>? modsDirs;

  /// 目标数据目录的 settings.bin：旧版本可能只在设置里被禁用；不传就只看文件名
  final String? settingsPath;

  SourceModDownloadTask({
    required this.modListMeta,
    required this.modMeta,
    required this.savePath,
    this.modsDirs,
    this.settingsPath,
  });

  @override
  TaskIcon get displayIcon => TaskIcon.mod;

  @override
  String get displayTitle => '下载源码 ${modListMeta.name}';

  @override
  String? get displaySubtitle => super.displaySubtitle ?? modMeta?.tag;

  /// 找一个能下的源码归档分支：先探 `main` / `master`，再问仓库的默认分支
  ///
  /// GitHub 的归档地址先回 302、跟着重定向才 200，所以判据是「2xx / 3xx 都算能下」——
  /// 只认 206 会把 main 分支的仓库误判成「找不到模组仓库」
  Future<String?> _detectBranch(String base) async {
    for (final branch in const ['main', 'master']) {
      if (await _canDownloadArchive('$base$branch.zip')) return branch;
    }
    try {
      final response = await cio.get('$githubAPI/repos/${modListMeta.repo}');
      final data = response.data;
      final decoded = data is Map ? data : jsonDecode('$data');
      if (decoded is! Map) return null;
      final branch = '${decoded['default_branch'] ?? ''}'.trim();
      if (branch.isEmpty) return null;
      if (await _canDownloadArchive('$base$branch.zip')) return branch;
      addLog(
        .warning,
        '${modListMeta.repo} 的默认分支 $branch 也下不了归档',
        tag: 'ModDownload',
      );
    } on Object catch (error) {
      addLog(
        .warning,
        '查 ${modListMeta.repo} 的默认分支失败：$error',
        tag: 'ModDownload',
      );
    }
    return null;
  }

  Future<bool> _canDownloadArchive(String url) async {
    try {
      final response = await cio.head(url);
      final status = response.statusCode;
      return status != null && status >= 200 && status < 400;
    } on Object catch (error) {
      addLog(.warning, '探测源码归档失败：${logSafeUrl(url)}（${error.runtimeType}）', tag: 'ModDownload');
      return false;
    }
  }

  void _updateProgress(int size, int total) {
    if (total > 0) {
      progress = (size / total).clamp(0.0, 1.0);
      return;
    }
    // 源码 zip 无总大小，伪进度
    total = 2 * MB;
    progress = size / (total + size);
  }

  Future<void> _progressMoveTo100() async {
    final p = progress ?? 0.0;
    if (p >= 1.0) {
      progress = 1.0;
      updateDisplay();
      return;
    }
    final times = (8 + 20 * (1 - p)).ceil();
    for (int i = 0; i < times; i++) {
      final c = CurveTween(
        curve: Curves.fastEaseInToSlowEaseOut,
      ).transform(i / times);
      progress = min(1.0, c * (1 - p) + p);
      updateDisplay();
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<void> _deleteQuietly(File? target) async {
    if (target == null) return;
    try {
      if (await target.exists()) await target.delete();
    } catch (_) {}
  }

  Future<void> _download() async {
    final modTag = modMeta == null
        ? modListMeta.name
        : '${modListMeta.name}(${modMeta!.tag})';
    var downloadCompleted = false;

    recordTaskLog(
      LogEntry(
        LogType.info,
        '开始下载模组源码 [$modTag]',
        detail: '仓库：${modListMeta.repo} | 保存目录：$savePath',
      ),
    );
    addLog(
      .info,
      '下载源码 [$modTag]：类型 ${modListMeta.hasJava ? 'Java' : 'Zip'}',
      tag: 'ModDownload',
    );

    var fileName = modMeta == null
        ? '${modListMeta.name}-source'
        : '${modListMeta.name}-${modMeta!.tag}-source';
    fileName = WindowsFileNameValidator.sanitizeFileName('$fileName.zip');

    var url = '$githubCOM/${modListMeta.repo}/archive/refs/';
    if (modMeta != null) {
      url += 'tags/${modMeta!.tag}';
    } else {
      url += 'heads/';
      var branch = modListMeta.mainBranchCache;
      branch ??= await _detectBranch(url);
      if (branch == null) {
        feedbackNotice(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '源码下载失败',
          content: '找不到模组仓库',
          groupKey: 'mod_download_err',
        );
        TaskLogManager.addLog(LogEntry(LogType.error, '找不到模组仓库'));
        addLog(.warning, '找不到模组仓库', tag: 'ModDownload');
        status = .failed;
        updateDisplay();
        return;
      }
      url += branch;
    }
    url += '.zip';

    try {
      final path = p.join(savePath, fileName);
      var targetFile = File(path);
      file = targetFile;
      await targetFile.parent.create(recursive: true);

      addFlowLog('准备下载源码归档：$fileName', detail: logSafeUrl(url));
      await cio.download(
        url: url,
        savePath: path,
        cancelToken: cancelToken,
        deleteOnError: false,
        onLog: logDownloadEvent,
        onStatus: (s) {
          downloadedSize = s.downloaded;
          totalSize = s.total;
          speed = s.speed;
          _updateProgress(s.downloaded, s.total > 0 ? s.total : -1);
          setTransferProgress(
            TaskTransferProgress(
              doneBytes: s.downloaded,
              totalBytes: s.total,
              bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
              phase: '正在下载源码包',
            ),
          );
          updateDisplay();
        },
      );
      downloadCompleted = true;

      // 源码 zip 可能无根目录 mod.json，解析失败不阻塞——有则改名成真实 mod 名
      final reader = await FileReader.fromPath(path);
      final mod = reader.mod;
      if (mod != null) {
        final newName = WindowsFileNameValidator.sanitizeFileName(
          '${mod.name}-${mod.version}.zip',
        );
        if (newName != fileName) {
          final newPath = p.join(savePath, newName);
          final newFile = File(newPath);
          try {
            await targetFile.rename(newPath);
            targetFile = File(newPath);
          } on FileSystemException {
            //rename 到已存在的名字会失败：改成覆盖复制再删原文件，
            //不能先把目标删了，否则复制失败时新旧都没了
            await targetFile.copy(newFile.path);
            await targetFile.delete();
            targetFile = newFile;
          }
          file = targetFile;
        }
        //同一个 mod 只留这份：旧版本文件删掉，旧版本是禁用态就沿用禁用名
        final installed = await dedupeInstalledMod(
          installedPath: targetFile.path,
          mod: mod,
          modsDirs: modsDirs ?? [savePath],
          modStates: await readInstalledModStates(settingsPath),
        );
        targetFile = File(installed.path);
        file = targetFile;
      }

      await _progressMoveTo100();

      status = TaskStatus.completed;
      recordTaskLog(
        LogEntry(LogType.success, '[$modTag] 源码下载完成', detail: targetFile.path),
      );
      addLog(.info, '[$modTag] 源码下载完成，存储路径 [${targetFile.path}]', tag: 'ModDownload');
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (_pausedByUser) {
          status = TaskStatus.paused;
          recordTaskLog(LogEntry(LogType.info, '已暂停下载源码'));
        } else {
          status = TaskStatus.cancel;
          if (downloadCompleted) {
            await _deleteQuietly(file);
          } else if (file != null) {
            await _deleteQuietly(File('${file!.path}.part'));
            await _deleteQuietly(File('${file!.path}.part.json'));
          }
          recordTaskLog(LogEntry(LogType.info, '已取消下载源码'));
          addLog(.info, '取消下载源码 [$modTag]', tag: 'ModDownload');
        }
      } else {
        final reason = CopperIO.describeError(e, cancelToken: cancelToken);
        status = TaskStatus.failed;
        recordTaskLog(LogEntry(LogType.error, '源码下载失败', detail: reason));
        feedbackNotice(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '源码下载失败',
          content: reason,
          groupKey: 'mod_download_err',
        );
        addLog(.error, '源码下载失败：${removeNewlines('$e')}', tag: 'ModDownload');
        if (downloadCompleted) await _deleteQuietly(file);
      }
    } finally {
      updateDisplay();
    }
  }

  @override
  bool get keepsAliveInBackground => true;

  @override
  bool get canPause => status == TaskStatus.process;

  @override
  bool get canResume => status == TaskStatus.paused;

  @override
  void cancel() {
    _pausedByUser = false;
    super.cancel();
    cancelToken.cancel('cancel');
  }

  @override
  void pause() {
    if (status != TaskStatus.process) return;
    _pausedByUser = true;
    super.pause();
    cancelToken.cancel('paused');
  }

  @override
  void resume() {
    if (status != TaskStatus.paused) return;
    _pausedByUser = false;
    cancelToken = CancelToken();
    super.resume();
  }

  @override
  Future<void> runTask() async {
    await _download();
  }
}
