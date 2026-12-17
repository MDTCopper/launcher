import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';

/// 选中版本时走的是 [VersionOptions.findVersion]：找不到就会把选中清成 null，
/// 界面上退回「选择版本」。这里盯的是「记录形态一边相对一边绝对」的情形 ——
/// 老配置的 fold 记绝对路径，而新下载的版本记相对路径（2026-09-21 用户实测的 bug）
void main() {
  late Directory pathsRoot;
  late String absoluteVersions;

  setUpAll(() {
    pathsRoot = Directory.systemTemp.createTempSync('find_version_paths');
    AppPaths.overrideForTesting(pathsRoot.path);
    absoluteVersions = AppPaths.resolveStoredPath('versions');
  });

  tearDownAll(() {
    AppPaths.overrideForTesting(null);
    if (pathsRoot.existsSync()) pathsRoot.deleteSync(recursive: true);
  });

  Mindustry makeVersion({required String id, required String path}) =>
      Mindustry(
        id: id,
        tag: id,
        release: 'v1',
        path: path,
        jarPath: 'mindustrys/mindustry-v1-abcdef12.jar',
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 9, 21),
      );

  test('fold 记绝对、版本记相对（老 fold + 新下载）：找得到，选中不会被清空', () {
    final version = makeVersion(id: 'new-download', path: 'versions');
    final fold = VersionFold(
      tag: '默认文件夹',
      path: absoluteVersions,
      versions: [version],
    );
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(options.findVersion(version), same(version));
  });

  test('反过来（fold 记相对、版本记绝对）也找得到', () {
    final version = makeVersion(id: 'old-record', path: absoluteVersions);
    final fold = VersionFold(
      tag: '默认文件夹',
      path: 'versions',
      versions: [version],
    );
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(options.findVersion(version), same(version));
  });

  test('路径对不上（数据根搬过）时按 id 兜底', () {
    final version = makeVersion(id: 'moved', path: 'versions');
    final fold = VersionFold(
      tag: '旧目录',
      path: r'D:\搬走了\versions',
      versions: [version],
    );
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(options.findVersion(version), same(version));
  });

  test('id 不在配置里返回 null（调用方据此清空选中）', () {
    final fold = VersionFold(
      tag: '默认文件夹',
      path: 'versions',
      versions: [makeVersion(id: 'a', path: 'versions')],
    );
    final options = VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    );

    expect(
      options.findVersion(makeVersion(id: 'ghost', path: 'versions')),
      isNull,
    );
  });
}
