import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:uuid/uuid.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

///把本地 Mindustry 游戏文件（jar / zip）导入为一个版本
///
/// 流程：让用户命名 tag（默认按 jar 里的版本信息给）→ 把本体收进本体库
/// （[AppPaths.mindustrys]，与下载共用一份）→ 按设置页的「游戏默认隔离设置」
/// 定隔离 → 建版本记录并保存
///
/// [reader] 是已经识别过的文件（游戏本体动辄上百 MB，不重复读盘）
/// [targetFold] 不传时落到默认文件夹（[AppPaths.versions]，与下载落点一致）
///
/// 返回新建的版本；用户取消、不是游戏本体、写入失败时返回 null（失败会弹通知）
Future<Mindustry?> importLocalGame({
  required FileReader reader,
  VersionFold? targetFold,
  required Future<String?> Function(
    String defaultTag,
    String? Function(String) validate,
  )
  promptTag,
}) async {
  final meta = reader.mindustry;
  if (reader.type != ResourceType.mindustry || meta == null) {
    AppFeedback.notify(
      icon: FeedbackIcon.close,
      title: '类型错误',
      content: '该文件不是有效的 Mindustry 游戏文件，请确认文件存在',
    );
    addLog(
      .warning,
      '类型错误：文件 [${reader.path}] 不是有效的 Mindustry 游戏文件',
      tag: 'Import',
    );
    return null;
  }

  final fold = targetFold ?? defaultVersionFold();
  final isApk = p.extension(reader.path).toLowerCase() == '.apk';
  final isBe = meta.type == 'bleeding-edge';
  final hasBuild = meta.build.trim().isNotEmpty;
  final fallbackName = p.basenameWithoutExtension(reader.path).trim();
  final defaultTag = !hasBuild
      ? (fallbackName.isEmpty ? 'Mindustry APK' : fallbackName)
      : isBe
      ? 'Build ${meta.build}'
      : meta.version.trim().isNotEmpty
      ? 'v${meta.version} Build ${meta.build}'
      : 'Build ${meta.build}';
  final usedTags = versionTags();

  final tag = await promptTag(defaultTag, (tag) {
    final error = WindowsFileNameValidator.tagValidate(tag);
    if (error != null) return error;
    if (usedTags.contains(tag)) return '名称已存在';
    return null;
  });
  if (tag == null) return null;

  //本体收进本体库集中存放（同一份文件重复导入时直接复用库内那份）；
  //版本目录只留版本自己的数据，不再往里塞本体
  final bodyIdentity = !hasBuild
      ? (fallbackName.isEmpty ? 'apk' : fallbackName)
      : isBe
      ? 'Build ${meta.build}'
      : meta.version.trim().isNotEmpty
      ? 'v${meta.version} Build ${meta.build}'
      : 'Build ${meta.build}';
  final jarPath = await MindustryBody.importIntoLibrary(
    File(reader.path),
    identity: bodyIdentity,
  );
  if (jarPath == null) {
    AppFeedback.notify(
      icon: FeedbackIcon.close,
      title: '导入失败',
      content: '无法把游戏本体写入本体库，请检查磁盘空间与写入权限',
    );
    addLog(
      .warning,
      '导入失败：文件 [${reader.path}] 无法写入本体库 [${isApk && Platform.isAndroid ? AppPaths.wrapperApks : AppPaths.mindustrys}]',
      tag: 'Import',
    );
    return null;
  }

  final releaseText = !hasBuild
      ? (isApk ? 'apk' : '')
      : isBe
      ? meta.build
      : 'v${meta.build}';
  final version = Mindustry(
    id: const Uuid().v4(),
    launcher: LauncherType.mindustry,
    tag: tag,
    jarPath: AppPaths.toStoredPath(jarPath),
    isBe: isBe,
    path: fold.path,
    release: releaseText,
    versionNumber: int.tryParse(meta.version.trim()),
    addTime: DateTime.now(),
    //隔离与否取设置页的「游戏默认隔离设置」，不再写死
    isolation: config.setting.launchOptions.isIsolatedByDefault(
      isBe: isBe,
      launcher: LauncherType.mindustry,
    ),
  );
  fold.versions.add(version);
  config.save();
  addLog(
    .info,
    '导入本地游戏 [${version.tag}]：游戏本体 $jarPath，存档隔离${version.isolation ? '开启' : '关闭'}',
    tag: 'Import',
  );
  return version;
}

///默认文件夹：与下载落点一致（[AppPaths.versions]）；配置里找不到就用第一个兜底
///
///一个分类都没有时（启动时把缺失目录的记录删光了）按 [VersionOptions] 的口径补一个，
///否则 `folds.first` 会抛 StateError
VersionFold defaultVersionFold() {
  final defaultPath = p.normalize(AppPaths.versions);
  final folds = config.versionOptions.versionFolds;
  for (final fold in folds) {
    //按解析后的路径比：记录形态可能是相对、也可能还是老的绝对路径
    if (p.normalize(fold.resolvedPath) == defaultPath) return fold;
  }
  if (folds.isEmpty) {
    final fold = VersionFold(
      tag: isDesktop ? '默认文件夹' : '默认分类',
      path: AppPaths.toStoredPath(AppPaths.versions),
      versions: [],
    );
    folds.add(fold);
    addLog(.info, '版本分类空了，重建默认分类：${fold.resolvedPath}', tag: 'Import');
    return fold;
  }
  return folds.first;
}

///配置里已被占用的版本 tag（跨全部 fold），用于命名查重
Set<String> versionTags() => {
  for (final fold in config.versionOptions.versionFolds)
    for (final version in fold.versions) version.tag,
};
