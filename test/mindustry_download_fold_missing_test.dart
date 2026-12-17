import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/mindustry_download_task.dart';
import 'package:copper_launcher/ui/shell/drawer/log_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 下载完成但找不到目标 fold 时：任务必须失败，不能报「下载完成」
void main() {
  // 任务里的通知要读 shell 的 GlobalKey，binding 没装好会在异步里抛
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('download_fold_missing');
    AppPaths.overrideForTesting(root.path);
    // 建版本时日志要读默认游戏数据目录，正常启动由 AppPaths.init 填，用例里自己补
    await AppPaths.initDefaultDataPath();
    await initAppConfig();
    TaskLogManager.removeAll();
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    TaskLogManager.removeAll();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('目标 fold 不在：任务失败、不建版本、错误日志说明原因', () async {
    // 本体库里已有这个版本，走「复用本体」分支就不会真下载，只跑建版本那一段
    final bodyFile =
        File(p.join(AppPaths.mindustrys, 'mindustry-v160.7-reuse.jar'))
          ..createSync(recursive: true)
          ..writeAsStringSync('jar');
    config.versionOptions.versionFolds.first.versions.add(
      Mindustry(
        id: 'lib-v160.7',
        tag: 'v160.7',
        release: 'v160.7',
        path: AppPaths.toStoredPath(p.join(AppPaths.versions, 'v160.7')),
        jarPath: AppPaths.toStoredPath(bodyFile.path),
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: false,
        addTime: DateTime(2026, 1, 1),
      ),
    );

    final task = MindustryDownloadTask(
      mindustryMeta: MindustryRelease(
        tag: 'v160.7',
        name: 'v160.7',
        releaseDate: '2026-01-01T00:00:00Z',
        describe: '',
        isBe: false,
        assets: const [],
      ),
      tag: 'v160.7',
      // 这个目录没有任何 fold 记录
      path: p.join(root.path, 'unknown_fold', 'v160.7'),
    );

    await task.runTask();

    expect(task.status, TaskStatus.failed, reason: '建不出版本就不能算下载完成');
    expect(task.createdVersion, isNull);
    final errorLogs = TaskLogManager.logList
        .where((entry) => entry.type == LogType.error)
        .map((entry) => entry.describe);
    expect(errorLogs.any((message) => message.contains('版本目录')), isTrue);
  });

  test('fold 在时照旧建出版本', () async {
    final bodyFile =
        File(p.join(AppPaths.mindustrys, 'mindustry-v160.7-ok.jar'))
          ..createSync(recursive: true)
          ..writeAsStringSync('jar');
    config.versionOptions.versionFolds.first.versions.add(
      Mindustry(
        id: 'lib-v160.7-ok',
        tag: 'v160.7',
        release: 'v160.7',
        path: AppPaths.toStoredPath(p.join(AppPaths.versions, 'v160.7')),
        jarPath: AppPaths.toStoredPath(bodyFile.path),
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: false,
        addTime: DateTime(2026, 1, 1),
      ),
    );

    final task = MindustryDownloadTask(
      mindustryMeta: MindustryRelease(
        tag: 'v160.7',
        name: 'v160.7',
        releaseDate: '2026-01-01T00:00:00Z',
        describe: '',
        isBe: false,
        assets: const [],
      ),
      tag: 'v160.7',
      path: AppPaths.versions,
    );

    await task.runTask();

    expect(task.status, TaskStatus.completed);
    expect(task.createdVersion, isNotNull);
  });
}
