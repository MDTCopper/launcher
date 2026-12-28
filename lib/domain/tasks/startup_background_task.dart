import 'package:copper_launcher/domain/app_feedback.dart';
import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mindustry/settings/adapter.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/github_mirror.dart';
import 'package:copper_launcher/util/io/java/java_finder.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/remote_data.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/util/format/string_cleaner.dart';

///启动后台初始化任务：刷新 remote 数据、加载镜像节点、检查 Java 环境、
///检查游戏文件完整性。由 main 在进入 app 前添加，进任务抽屉自跑，不阻塞首帧。
class StartupBackgroundTask extends Task {
  @override
  TaskIcon get displayIcon => TaskIcon.search;

  @override
  String get displayTitle => '校验';

  @override
  String? get displaySubtitle => describe;

  ///当前步骤描述
  String? describe;

  ///已完成步骤数，用于折算进度
  int _completedSteps = 0;

  ///是否包含 Java 环境检查步骤：仅桌面端
  final bool _includeJavaCheck = isDesktop;

  ///总步骤数，每完成一步进度前进一步（桌面 5 步，移动 4 步）
  int get _totalSteps => _includeJavaCheck ? 5 : 4;

  StartupBackgroundTask() {
    progress = 0.0;
  }

  bool get _shouldStop => status == TaskStatus.cancel;

  @override
  Future<void> runTask() async {
    //镜像节点必须先加载：后面几步要拉 github 文件，直连 raw 不通的网络只能靠镜像兜底
    await _runStep('正在加载镜像节点', GithubMirror.instance.load);
    if (_shouldStop) return;
    await _runStep('正在刷新远程数据', _refreshRemoteAndAdapter);
    if (_shouldStop) return;
    await _runStep('正在同步模组版本门禁', ModVersionGate.instance.loadFromRemote);
    if (_shouldStop) return;
    if (_includeJavaCheck) {
      await _runStep('正在检查 Java 环境', _checkJavaEnvironment);
      if (_shouldStop) return;
    }
    await _runStep('正在检查游戏文件', _checkAndPromptGameIssues);
    if (_shouldStop) return;

    describe = '后台校验完成';
    progress = 1.0;
    status = TaskStatus.completed;
    updateDisplay();
  }

  ///刷新远程数据，并按本地最高游戏版本水位预热游戏设置适配器
  Future<void> _refreshRemoteAndAdapter() async {
    await RemoteData.refresh();
    final localBuilds = [
      for (final fold in config.versionOptions.versionFolds)
        for (final v in fold.versions) v.releaseInt,
    ];
    await SettingAdapter.warmupForLocalVersions(localBuilds);
  }

  ///执行单个步骤：先更新描述，完成后折算进度
  Future<void> _runStep(String label, Future<void> Function() step) async {
    final sw = Stopwatch()..start();
    describe = '$label（${_completedSteps + 1}/$_totalSteps）';
    addFlowLog(describe!);
    updateDisplay();
    try {
      await step();
      sw.stop();
      addFlowLog(
        '$label完成',
        level: TaskFlowLogLevel.success,
        detail: '耗时 ${sw.elapsedMilliseconds}ms',
      );
    } catch (e) {
      sw.stop();
      final errText = removeNewlines('$e');
      addFlowLog(
        '$label失败',
        level: TaskFlowLogLevel.warning,
        detail: '$errText（耗时 ${sw.elapsedMilliseconds}ms）',
      );
      addLogAndPrint(
        .warning,
        '$label失败：$errText',
        tag: 'Startup',
      );
    }
    _completedSteps++;
    progress = (_completedSteps / _totalSteps).clamp(0.0, 1.0);
    updateDisplay();
  }

  ///检查 Java 环境：一处都没登记过就先浅扫一遍常见位置
  ///（否则「自动选择」在空列表里挑不出东西，第一次点启动只会报缺 Java）；
  ///已登记的则校验失效项，选中失效时回退自动选择
  Future<void> _checkJavaEnvironment() async {
    final javaOptions = config.setting.launchOptions.javaOptions;

    if (javaOptions.javas.isEmpty) {
      //浅扫即可（环境变量 + 常见安装目录）；深扫是全盘递归，不能放启动路径上
      final found = await JavaFinder.getJavaInstallationsInfo();
      if (found.isEmpty) {
        addFlowLog('常见位置未发现可用 Java', level: TaskFlowLogLevel.warning);
        addLogAndPrint(
          .warning,
          '常见位置未找到可用 Java：启动游戏前需手动添加或下载',
          tag: 'Startup',
        );
        return;
      }
      javaOptions.javas = found;
      await config.save();
      addFlowLog(
        '已自动登记 ${found.length} 个本机 Java',
        level: TaskFlowLogLevel.info,
        detail: found.map((j) => 'Java ${j.version}: ${j.path}').join('\n'),
      );
      addLogAndPrint(.info, '自动登记可用 Java：${found.length} 个', tag: 'Startup');
      return;
    }

    final invalid = await JavaFinder.validateConfiguredJavas();
    if (invalid > 0) {
      addFlowLog(
        '发现 $invalid 个失效 Java 配置路径',
        level: TaskFlowLogLevel.warning,
      );
      addLogAndPrint(
        .warning,
        '$invalid 个 Java 配置路径失效：已标记，选中时回退自动选择',
        tag: 'Startup',
      );
      await config.save();
    } else {
      addFlowLog('已登记的 ${javaOptions.javas.length} 个 Java 路径均有效');
    }
  }

  ///默认版本文件夹不存在就建回来
  ///
  ///下载 / 导入只写版本记录、不建这个目录，全新数据根上它必然不存在；
  ///不补的话下次启动会被当成「目录缺失」，连下好的本体一起进删除清单
  Future<void> _ensureDefaultVersionsFolder() async {
    final folder = Directory(AppPaths.versions);
    if (await folder.exists()) return;
    try {
      await folder.create(recursive: true);
      addLog(.info, '默认版本文件夹不存在，已自动创建：${folder.path}', tag: 'Startup');
    } on Object catch (e) {
      addLog(
        .warning,
        '默认版本文件夹创建失败：${folder.path}，${removeNewlines('$e')}',
        tag: 'Startup',
      );
    }
  }

  ///分块残留的保留期：目标 jar 都不在了还放着这么久，只能是孤儿
  static const _stalePartAge = Duration(days: 7);

  ///旧格式分块临时文件名：`<目标>.jar.temp.<i>`，当前代码不再生成
  static final RegExp _legacyTempName = RegExp(r'\.jar\.temp\.');

  ///现行分块残留对应的目标 jar 名；不是 `.part` / `.part.json` 返回 null
  static String? _partTargetName(String fileName) {
    if (fileName.endsWith('.part.json')) {
      return fileName.substring(0, fileName.length - '.part.json'.length);
    }
    if (fileName.endsWith('.part')) {
      return fileName.substring(0, fileName.length - '.part'.length);
    }
    return null;
  }

  ///清扫本体库里的下载残留
  ///
  ///旧格式 `<目标>.jar.temp.<i>` 早就不再生成了，见一个删一个；
  ///现行 `<目标>.jar.part` / `.part.json` 可能是还没下完的续传现场，
  ///只有目标 jar 已不存在且过期很久才算孤儿
  static Future<void> cleanupStaleDownloadParts({Directory? libraryDir}) async {
    final dir = libraryDir ?? Directory(AppPaths.mindustrys);
    if (!await dir.exists()) return;

    final now = DateTime.now();
    var removed = 0;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final fileName = p.basename(entity.path);
      final isLegacyTemp = _legacyTempName.hasMatch(fileName);
      final targetName = _partTargetName(fileName);
      if (!isLegacyTemp && targetName == null) continue;

      try {
        if (!isLegacyTemp) {
          //目标 jar 还在 ⇒ 活的续传现场；没过期也可能还在下
          final targetPath = p.join(dir.path, targetName!);
          final targetExists = await File(targetPath).exists();
          final expired =
              now.difference(await entity.lastModified()) > _stalePartAge;
          if (targetExists || !expired) continue;
        }
        await entity.delete();
        removed++;
      } catch (e) {
        addLog(
          .warning,
          '下载残留删除失败：${entity.path}，${removeNewlines('$e')}',
          tag: 'Startup',
        );
      }
    }

    if (removed > 0) {
      addLog(.info, '已清理 $removed 个下载残留文件', tag: 'Startup');
    }
  }

  ///检查缺失目录/版本，引用检测出孤儿本体，一并询问是否删除
  Future<void> _checkAndPromptGameIssues() async {
    //先清下载残留：残留文件不该混进下面的引用检测
    await cleanupStaleDownloadParts();

    final folds = config.versionOptions.versionFolds;

    final missingFolds = <VersionFold>[];
    final missingVersions = <Mindustry>[];
    for (final fold in folds) {
      if (!await Directory(fold.resolvedPath).exists()) {
        //默认版本文件夹归启动器自己管：下载 / 导入只写记录、不建这个目录，
        //所以「记录在、目录不在」是常态，建回来即可，不能当成目录缺失
        if (p.equals(fold.resolvedPath, AppPaths.versions)) {
          await _ensureDefaultVersionsFolder();
        } else if (fold.versions.isNotEmpty) {
          missingFolds.add(fold);
          addLog(
            .warning,
            '游戏目录 [${fold.tag}] 不存在：${fold.resolvedPath}',
            tag: 'Startup',
          );
          continue;
        }
      }
      for (final version in fold.versions) {
        if (!await File(version.resolvedJarPath).exists()) {
          missingVersions.add(version);
          addLog(
            .warning,
            '版本 [${version.tag}] 缺少游戏本体：${version.resolvedJarPath}',
            tag: 'Startup',
          );
        }
      }
    }

    // 引用检测（比较与去重都按绝对路径，记录形态可能是相对）
    final brokenLower = <String>{
      for (final fold in missingFolds)
        for (final version in fold.versions)
          p.normalize(version.resolvedJarPath).toLowerCase(),
      for (final version in missingVersions)
        p.normalize(version.resolvedJarPath).toLowerCase(),
    };
    final survivingLower = <String>{
      for (final fold in folds)
        for (final version in fold.versions)
          p.normalize(version.resolvedJarPath).toLowerCase(),
    }..removeAll(brokenLower);

    final orphanJars = <String>[];
    final seenOrphan = <String>{};
    void considerOrphan(String jarPath) {
      final norm = p.normalize(jarPath).toLowerCase();
      if (seenOrphan.add(norm) &&
          !survivingLower.contains(norm) &&
          File(jarPath).existsSync()) {
        orphanJars.add(jarPath);
      }
    }

    for (final fold in missingFolds) {
      for (final version in fold.versions) {
        considerOrphan(version.resolvedJarPath);
      }
    }
    for (final version in missingVersions) {
      considerOrphan(version.resolvedJarPath);
    }

    // 本体库里的孤儿：库内文件必然是启动器放的，没被任何记录引用就能清
    //
    // 只认启动器自己的命名（`mindustry-<身份>-<hash8>.jar`）：下载的临时 / 分块文件
    // （`<目标>.part` / `<目标>.part.json`）也落在这个目录里，它们不是本体，也不该被列成「无引用」——
    // 删了等于丢掉续传缓存
    final libraryDir = Directory(AppPaths.mindustrys);
    if (await libraryDir.exists()) {
      await for (final entity in libraryDir.list()) {
        if (entity is! File) continue;
        if (!MindustryBody.isLibraryBodyName(p.basename(entity.path))) continue;
        considerOrphan(entity.path);
      }
    }

    final count =
        missingFolds.length + missingVersions.length + orphanJars.length;
    if (count == 0) return;

    // 应用首帧后几秒：检查缺失目录 / 版本 + 引用检测，有缺失则询问是否删除
    unawaited(
      Future<void>.delayed(const Duration(seconds: 3), () async {
        final detail = [
          for (final fold in missingFolds) '目录 [${fold.tag}] 已不存在',
          for (final version in missingVersions) '版本 [${version.tag}] 缺少游戏本体',
          for (final jar in orphanJars) '无引用游戏本体：$jar',
        ].join('\n');
        final confirmed = await AppFeedback.confirmWarning(
          title: '检测到缺失或被孤立的游戏文件',
          message:
              '以下记录或文件是否删除？\n$detail\n\n'
              '（缺失记录只删记录；无引用的游戏本体将删除文件）',
        );
        if (confirmed != true) return;
        for (final fold in missingFolds) {
          config.versionOptions.versionFolds.remove(fold);
          addLog(.info, '已删除缺失目录记录 [${fold.tag}]', tag: 'Startup');
        }
        for (final version in missingVersions) {
          for (final fold in config.versionOptions.versionFolds) {
            fold.versions.remove(version);
            if (version.isViaLoader) {
              final remaining = config.versionOptions.versionFolds
                  .expand((f) => f.versions)
                  .toList();
              await LoaderLibrary.cleanupIfDroppedToZero(
                previousLauncherPath: version.resolvedLauncherPath,
                wasImplicitFallback: version.resolvedLauncherPath == null,
                versions: remaining,
              );
            }
          }
          addLog(.info, '已删除缺失版本记录 [${version.tag}]', tag: 'Startup');
        }
        for (final jar in orphanJars) {
          try {
            await File(jar).delete();
            addLog(.info, '已删除无引用游戏本体：$jar', tag: 'Startup');
          } catch (e) {
            addLog(
              .warning,
              '无引用游戏本体删除失败：$jar，${removeNewlines('$e')}',
              tag: 'Startup',
            );
          }
        }
        await config.save();
      }),
    );
  }

}
