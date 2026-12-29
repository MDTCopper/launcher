import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/adapter.dart';

import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/copper_io.dart';

import '../../core/app_config.dart';
import '../../data/models.dart';
import '../apk_signature_verifier.dart';
import '../mindustry_body.dart';
import 'package:copper_launcher/domain/task_log.dart';
import '../../core/app_paths.dart';
import '../../util/io/file_reader.dart';
import '../loader_library.dart';
import '../task.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

/// 加载器没配好（下载失败 / 收进库失败）
///
/// 单独一个类型是为了让任务收尾时分辨：本体已经下好了，**别把它一起删掉**
/// （下次重试能直接复用本体库那份）
class LoaderSetupException implements Exception {
  LoaderSetupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 本体下好了但建不出版本记录（目标版本目录找不到等）
///
/// 单独一个类型是为了让收尾给出明确中文原因，并且**保留已下好的本体**
class VersionCreateException implements Exception {
  VersionCreateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 下载完成后要建的版本记录
///
/// 启动方式由 [loaderPath] 决定：选了 loader 就建 Copper 版本（loader 按记录形态存），
/// 没选就是原版启动；抽出来是为了让用例直接验这条规则
@visibleForTesting
Mindustry buildDownloadedVersion({
  required String id,
  required String tag,
  required String bodyPath,
  required String path,
  required bool isBe,
  required String release,
  required bool isolation,
  int? versionNumber,
  String? loaderPath,
}) => Mindustry(
  id: id,
  launcher: loaderPath == null ? LauncherType.mindustry : LauncherType.copper,
  launcherPath: loaderPath == null ? null : AppPaths.toStoredPath(loaderPath),
  tag: tag,
  jarPath: AppPaths.toStoredPath(bodyPath),
  isBe: isBe,
  path: AppPaths.toStoredPath(path),
  release: release,
  addTime: DateTime.now(),
  isolation: isolation,
  versionNumber: versionNumber,
);

///官方渠道下载，path路径默认为 [项目//version]
class MindustryDownloadTask extends Task {
  final MindustryRelease mindustryMeta;

  ///自定义存储路径
  late final String path;

  ///需要标签
  final String tag;

  ///下载时选的加载器（**选择结果**，还没落地）；null = 原版启动。
  ///
  /// 下载（或收进库）在本任务里做 —— 与本体一起下、进度与失败都看得见；
  /// 选了就建 Copper 版本，省得下完再「换启动器新建」
  final LoaderChoice? loader;

  /// 覆盖「游戏默认隔离设置」；云存档新建版本时强制隔离，避免共用数据目录
  final bool? isolation;

  CancelToken cancelToken = CancelToken();
  bool _pausedByUser = false;
  late File file;

  /// 下载完成后建好的版本记录；版本没建出来时为 null
  ///
  /// 调用方要拿「刚建的那一条」而不是按 release 回查：本机可能有同 release 的旧版本
  Mindustry? createdVersion;

  ///本次是否真下了新文件：出错只清自己下的那份，本体库里复用来的绝不删
  bool isFreshDownload = false;
  int totalSize = 0;
  int downloadedSize = 0;
  double speed = 0.0;

  ///当前阶段的说明（如「正在下载加载器 0.1.2」）；null = 正在下本体
  String? phaseText;

  @override
  TaskIcon get displayIcon => TaskIcon.game;

  @override
  String get displayTitle => '下载游戏 $tag';

  @override
  String? get displaySubtitle => phaseText ?? super.displaySubtitle;

  List<HttpChunkInfo> chunks = [];

  ///下载器报的阶段（连接中 / 下载中 / 合并中…）：单流下载没有分块，状态只能从它看
  HttpDownloadStatus downloadStatus = HttpDownloadStatus.idle;

  MindustryDownloadTask({
    required this.mindustryMeta,
    required this.tag,
    this.loader,
    this.isolation,
    String? path,
  }) {
    this.path = path ?? AppPaths.versions;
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

  Future<void> _download() async {
    recordTaskLog(
      LogEntry(
        LogType.info,
        '开始下载游戏 [$tag]',
        detail: '发布号：${mindustryMeta.tag} | BE：${mindustryMeta.isBe} | 目录：$path',
      ),
    );

    try {
      //本体库里已有这个版本的可用 .jar 本体就直接复用，不再下一次（避免误复用 .apk）
      final reusableVersion = MindustryBody.findUsableLibraryBody(
        isBe: mindustryMeta.isBe,
        release: mindustryMeta.tag,
        bodyFormat: GameBodyFormat.jar,
      );
      if (reusableVersion != null) {
        file = File(reusableVersion.resolvedJarPath);
        addFlowLog(
          '复用本地本体库已有文件',
          level: TaskFlowLogLevel.success,
          detail: file.path,
        );
        addLog(
          .info,
          '本体库中已有 [$tag] 的游戏本体，复用 ${file.path}',
          tag: 'GameDownload',
        );
        await _addIntoConfig(bodyFilePath: reusableVersion.resolvedJarPath);
        progress = 1.0;
        status = TaskStatus.completed;

        recordTaskLog(LogEntry(LogType.success, '复用本体库中已有的 [$tag] 游戏本体'));
        return;
      }

      final jarAsset = mindustryMeta.desktopJarAsset;
      if (jarAsset == null) {
        throw Exception('该版本 release 里没有游戏本体，无法下载');
      }

      //按来源策略依次尝试：优先的那档失败（网络类 / 校验不过）就换另一边再试一次
      final candidateUrls = jarAsset.urlsFor(
        config.setting.downloadOptions.bodySource,
      );
      if (candidateUrls.isEmpty) {
        throw Exception('该版本没有可用的下载来源');
      }

      Object? lastError;
      for (var index = 0; index < candidateUrls.length; index++) {
        final candidateUrl = candidateUrls[index];
        final isLastCandidate = index == candidateUrls.length - 1;
        try {
          //每换一个来源都从头算进度，免得沿用上一档的残值
          totalSize = 0;
          downloadedSize = 0;
          progress = 0;
          speed = 0;

          //本体进本体库集中存放（与导入共用一份，变体直接引用）；文件名带来源 hash，
          //同一 URL 永远落到同一路径，断点续传不受影响
          file = File(
            await MindustryBody.downloadPath(
              identity: mindustryMeta.tag,
              sourceUrl: candidateUrl,
            ),
          );
          if (!await file.exists()) {
            await file.create(recursive: true);
          }
          isFreshDownload = true;

          addFlowLog(
            '尝试下载来源 (${index + 1}/${candidateUrls.length})',
            detail: logSafeUrl(candidateUrl),
          );
          addLog(.info, '下载游戏 [$tag]：${logSafeUrl(candidateUrl)}', tag: 'GameDownload');

          await cio.download(
            url: candidateUrl,
            savePath: file.path,
            cancelToken: cancelToken,
            deleteOnError: false,
            onLog: logDownloadEvent,
            onStatus: (s) {
              totalSize = s.total;
              downloadedSize = s.downloaded;
              speed = s.speed;
              progress = s.total > 0 ? s.downloaded / s.total : 0;
              chunks = s.chunks;
              downloadStatus = s.status;
              setTransferProgress(
                TaskTransferProgress(
                  doneBytes: s.downloaded,
                  totalBytes: s.total,
                  bytesPerSecond: s.speed > 0 ? s.speed.round() : null,
                  phase: s.status == HttpDownloadStatus.merging
                      ? '正在合并分块…'
                      : '正在下载游戏本体',
                ),
              );
              updateDisplay();
            },
          );
          //检查文件完整性
          if (totalSize > 0 && await file.length() != totalSize) {
            throw Exception('文件可能在合并过程中损坏');
          }
          // 来源给了 sha256 就核对一遍（国内 manifest 带、GitHub API 不带）
          final expectedSha256 = jarAsset.sha256;
          if (expectedSha256 != null && expectedSha256.isNotEmpty) {
            final actualSha256 = await MindustryBody.hashFileSha256(file);
            if (actualSha256.toLowerCase() != expectedSha256.toLowerCase()) {
              throw Exception('游戏本体校验失败：sha256 与来源不一致');
            }
            addFlowLog('本体 SHA-256 校验通过', level: TaskFlowLogLevel.success);
            addLog(.info, '[$tag] 本体 sha256 校验通过', tag: 'GameDownload');
          }

          lastError = null;
          break;
        } catch (e) {
          //用户取消 / 暂停照旧往上抛，不换来源重试
          if (cancelToken.isCancelled ||
              (e is DioException && CancelToken.isCancel(e))) {
            rethrow;
          }

          lastError = e;
          if (!isLastCandidate) {
            final reason = CopperIO.describeError(e, cancelToken: cancelToken);
            addFlowLog(
              '当前来源下载失败，切换下一来源',
              level: TaskFlowLogLevel.warning,
              detail: reason,
            );
            addLog(
              .warning,
              '[$tag] 这个来源没下成，换下一个来源：${removeNewlines('$e')}',
              tag: 'GameDownload',
            );
          }
        }
      }
      if (lastError != null) throw lastError;
      if (file.path.toLowerCase().endsWith('.apk')) {
        await ApkSignatureVerifier.verifyAndWarn(file.path, label: tag);
      }
      await _addIntoConfig();
      status = TaskStatus.completed;

      recordTaskLog(
        LogEntry(LogType.success, '[$tag] 下载并创建版本完成', detail: file.path),
      );
      addLog(
        .info,
        '[$tag] 下载完成：游戏本体 ${file.path}，版本目录 $path',
        tag: 'GameDownload',
      );
    } on LoaderSetupException catch (e) {
      // 本体已经下好了：这条失败只说明加载器没配好，**别把本体一起删掉**
      // （本体库那份留着，下次重试直接复用）
      status = TaskStatus.failed;
      debugPrint('加载器没配好：$e');
      recordTaskLog(LogEntry(LogType.error, '$e'));
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.close,
        title: '加载器没配好',
        content: '$e',
        groupKey: 'mindustry_download_err',
      );
      addLog(.error, '加载器没配好：${removeNewlines('$e')}', tag: 'Loader');
    } on VersionCreateException catch (e) {
      // 本体已经下好了，缺的是版本目录：只报「没建出版本」，不删本体、也不报下载完成
      status = TaskStatus.failed;
      recordTaskLog(LogEntry(LogType.error, '$e'));
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '创建版本失败',
        content: '$e',
        groupKey: 'mindustry_download_err',
      );
      addLog(.error, '创建版本失败：${removeNewlines('$e')}', tag: 'GameDownload');
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        if (_pausedByUser || e.toString().contains('paused')) {
          status = TaskStatus.paused;
        } else if (e.toString().contains('cancel')) {
          status = TaskStatus.cancel;
          Future.delayed(Duration(milliseconds: 300), () async {
            await _deleteIfFresh(file, isFreshDownload);
          });
          debugPrint('取消下载：$e');

          recordTaskLog(LogEntry(LogType.info, '已取消下载'));
          addLog(.info, '已取消下载 [$tag]', tag: 'GameDownload');
        }
      } else {
        final reason = CopperIO.describeError(e, cancelToken: cancelToken);
        status = TaskStatus.failed;
        debugPrint('网络错误：$e');
        recordTaskLog(LogEntry(LogType.error, '网络错误', detail: reason));
        feedbackNotice(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '游戏下载失败',
          content: reason,
          groupKey: 'mindustry_download_err',
        );
        addLog(.warning, '网络错误：${removeNewlines('$e')}', tag: 'GameDownload');
        await _deleteIfFresh(file, isFreshDownload);
      }
    } catch (e) {
      final reason = CopperIO.describeError(e, cancelToken: cancelToken);
      status = TaskStatus.failed;
      debugPrint('未知错误$e');
      recordTaskLog(LogEntry(LogType.error, '下载失败', detail: reason));
      feedbackNotice(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '游戏下载失败',
        content: reason,
        groupKey: 'mindustry_download_err',
      );
      addLog(.error, '未知错误：${removeNewlines('$e')}', tag: 'GameDownload');
      await _deleteIfFresh(file, isFreshDownload);
    } finally {
      updateDisplay();
    }
  }

  Future<void> _deleteIfFresh(File file, bool isFreshDownload) async {
    if (!isFreshDownload) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// 把这次的结果记进配置：找到目标 fold 就把版本加进去
  ///
  /// 找不到 fold 抛 [VersionCreateException]，任务据它收尾成失败
  Future<void> _addIntoConfig({String? bodyFilePath}) async {
    // 复用本体库里已有本体时，文件路径由调用方给进来（此时 file 不由本次下载产生）；
    // 读文件要绝对路径，写进配置走记录形态（数据根内记相对）
    final bodyPath = bodyFilePath ?? file.path;

    // 选了的加载器在这里落地（库内复用 / 本地收进库 / 远程下载）——
    // 失败会抛 LoaderSetupException，任务收尾成失败且**不建版本**
    final loaderPath = await _resolveLoader();

    // 大版本号从 jar 的 version.properties 读（FileReader 已实现），github tag 只有 build 号
    int? versionNumber;
    try {
      final reader = await FileReader.fromPath(bodyPath);
      final meta = reader.mindustry;
      versionNumber = int.tryParse(meta?.version ?? '');
    } catch (e) {
      addLogAndPrint(
        .warning,
        '读取游戏版本元数据失败：${removeNewlines('$e')}',
        tag: 'GameDownload',
      );
    }

    final launcher = loaderPath == null
        ? LauncherType.mindustry
        : LauncherType.copper;

    final mindustry = buildDownloadedVersion(
      id: id,
      tag: tag,
      bodyPath: bodyPath,
      path: path,
      isBe: mindustryMeta.isBe,
      release: mindustryMeta.tag,
      loaderPath: loaderPath,
      // 隔离与否取设置页的「游戏默认隔离设置」；云存档这类调用方能强制覆盖
      isolation:
          isolation ??
          config.setting.launchOptions.isIsolatedByDefault(
            isBe: mindustryMeta.isBe,
            launcher: launcher,
          ),
      versionNumber: versionNumber,
    );

    // 找 fold 用解析后的路径比：记录形态可能是相对、也可能还是老的绝对路径
    final foldIndex = config.versionOptions.versionFolds.indexWhere(
      (fold) =>
          AppPaths.resolveStoredPath(fold.path) ==
          AppPaths.resolveStoredPath(mindustry.path),
    );
    if (foldIndex != -1) {
      config.versionOptions.versionFolds[foldIndex].versions.add(mindustry);
      config.saveAsJson();
      createdVersion = mindustry;
      // 新版本下载完成后若超过当前适配表水位，后台按需刷新设置适配器
      unawaited(SettingAdapter.warmupForLocalVersions([mindustry.releaseInt]));
      //版本建在哪、用什么启动、隔离开没开——后续「导入/存档跑到别处去了」都要靠这条对账
      addLog(
        .info,
        '创建版本 [${mindustry.tag}]（下载）：启动方式 '
        '${mindustry.isViaLoader ? 'Copper 加载器' : '原版'}，'
        '存档隔离${mindustry.isolation ? '开启' : '关闭'}，数据目录：${mindustry.dataPath}',
        tag: 'GameDownload',
      );
    } else {
      //todo 新的路径可以询问玩家是否创建，不创建就移入默认文件夹
      addLogAndPrint(.error, '无法同步配置文件', tag: 'GameDownload');
      // 找不到要放版本的 fold 就不能算下载成功，抛出去让任务收尾成失败
      throw VersionCreateException(
        '没有找到版本目录，[$tag] 没能建出来；到「版本设置」里新建这个目录后重试',
      );
    }
  }

  /// 把选好的加载器落到实处，返回可用的绝对路径（null = 原版启动）
  ///
  /// - 库内已有的：直接用（不重复下载）
  /// - 本地 jar：收进加载器库
  /// - 远程版本：下载（进度接到本任务的进度条上）
  ///
  /// 任何一步失败都抛 [LoaderSetupException]，由 [_download] 收尾成「任务失败」，
  /// 不建版本 —— 用户要的是 Copper 版本，别默默给一个原版
  Future<String?> _resolveLoader() async {
    final choice = loader;
    if (choice == null || choice.useNone) return null;
    if (choice.loaderPath case final path?) return path;

    final localPath = choice.localFile;
    if (localPath != null) {
      try {
        return await LoaderLibrary.importIntoLibrary(File(localPath));
      } catch (e) {
        throw LoaderSetupException('加载器没放进加载器库：${removeNewlines('$e')}');
      }
    }

    final remote = choice.remote;
    if (remote == null) return null;

    phaseText = '正在下载加载器 ${remote.tag}';
    downloadedSize = 0;
    totalSize = 0;
    chunks = [];
    progress = 0;
    updateDisplay();
    TaskLogManager.addLog(LogEntry(LogType.info, '正在下载加载器 ${remote.tag}'));
    addLog(.info, '下载加载器 [${remote.tag}]：${logSafeUrl(remote.url)}', tag: 'Loader');

    try {
      addFlowLog('开始下载加载器 ${remote.tag}', detail: logSafeUrl(remote.url));
      final path = await LoaderLibrary.downloadDesktop(
        tag: remote.tag,
        url: remote.url,
        cancelToken: cancelToken,
        onLog: logDownloadEvent,
        onStatus: (state) {
          // 加载器那一段也把字节数与速度填进去：进度行显示的就是它（本体的那份已经被
          // 上面重置过，两段不会混）
          progress = state.progress;
          totalSize = state.total;
          downloadedSize = state.downloaded;
          speed = state.speed;
          setTransferProgress(
            TaskTransferProgress(
              doneBytes: state.downloaded,
              totalBytes: state.total,
              bytesPerSecond: state.speed > 0 ? state.speed.round() : null,
              phase: '正在下载加载器 ${remote.tag}',
            ),
          );
          updateDisplay();
        },
      );
      addLog(.info, '加载器已就位：$path', tag: 'Loader');
      return path;
    } catch (e) {
      throw LoaderSetupException(
        '加载器 ${remote.tag} 没下下来：${removeNewlines('$e')}',
      );
    }
  }

}
