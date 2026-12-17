import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/mod_update_task.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/domain/update/update_models.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

DataIndexModEntry _fakeEntry(String internalName, String version) {
  return DataIndexModEntry(
    repo: 'example/$internalName',
    internalName: internalName,
    name: internalName,
    author: 'Tester',
    description: '',
    modType: 'java',
    version: version,
    minGameVersion: '146',
    gameVersionRanges: const [GameVersionRange(from: '146', to: '160')],
    iconUrl: null,
    hasIcon: false,
    iconHash: null,
    releasesPath: 'releases/example/$internalName.json',
    pages: const [],
    releaseCount: 1,
    tagCount: 1,
    stars: 0,
    totalDownloads: 0,
    allAssetsDownloads: 0,
    releaseUpdatedAt: null,
    commitUpdatedAt: null,
    releaseDataUpdatedAt: null,
    score: null,
    ranks: const {},
  );
}

DataIndexModVersion _fakeVersion(
  String tag,
  String modVersion, {
  List<GameVersionRange> ranges = const [
    GameVersionRange(from: '146', to: '160'),
  ],
  bool removed = false,
}) {
  return DataIndexModVersion(
    tag: tag,
    kind: 'release',
    modType: 'java',
    modVersion: modVersion,
    minGameVersion: ranges.isNotEmpty ? ranges.first.from : '146',
    gameVersionRanges: ranges,
    downloadUrl: removed ? null : 'https://example.invalid/$tag.jar',
    sizeBytes: 1024,
    downloadCount: 0,
    prerelease: false,
    removed: removed,
    removedAt: null,
    releasedAt: null,
    committedAt: null,
  );
}

InstalledModFile _fakeInstalled(
  String modsDir,
  String internalName,
  String version, {
  bool disabled = false,
}) {
  return InstalledModFile(
    path: p.join(modsDir, '$internalName.jar${disabled ? '.disable' : ''}'),
    internalName: internalName,
    disabled: disabled,
    version: version,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late Mindustry gameVersion;
  late String modsDir;

  setUp(() {
    config = AppConfig(version: '1');
    tempRoot = Directory.systemTemp.createTempSync('mod_update_task_test');
    gameVersion = fixtureVersion(tempRoot);
    modsDir = gameVersion.modsPath;
    Directory(modsDir).createSync(recursive: true);
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  test('重检全部已选模组（含先前未检查/不可更新项），跳过最新项并汇报批量进度', () async {
    final alpha = _fakeInstalled(modsDir, 'alpha-mod', '1.0.0');
    final beta = _fakeInstalled(modsDir, 'beta-mod', '2.0.0');
    final gamma = _fakeInstalled(modsDir, 'gamma-mod', '1.0.0', disabled: true);

    final checkedTargets = <String>[];
    final appliedMods = <String>[];
    final progressHistory = <double>[];
    var wrapCalls = 0;
    ModUpdateSummary? finishedSummary;

    final task = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha, beta, gamma],
      displayNames: const {
        'alpha-mod': 'Alpha Mod',
        'beta-mod': 'Beta Mod',
        'gamma-mod': 'Gamma Mod',
      },
      wrapFileWrite: (action) async {
        wrapCalls++;
        await action();
      },
      onFinished: (summary) => finishedSummary = summary,
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async {
        checkedTargets.addAll(targets.map((e) => e.internalName));
        onProgress?.call(1, 3);
        onProgress?.call(3, 3);
        return ModUpdateCheck(
          checkedCount: 3,
          mods: [
            ModUpdate(
              entry: _fakeEntry('alpha-mod', '1.2.0'),
              installed: alpha,
              targetVersion: _fakeVersion('v1.2.0', '1.2.0'),
            ),
            ModUpdate(
              entry: _fakeEntry('beta-mod', '2.0.0'),
              installed: beta,
              targetVersion: null,
            ),
            ModUpdate(
              entry: _fakeEntry('gamma-mod', '1.5.0'),
              installed: gamma,
              targetVersion: _fakeVersion('v1.5.0', '1.5.0'),
            ),
          ],
        );
      },
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async {
        appliedMods.add(update.installed.internalName);
        onStatus?.call(
          HttpDownloadState(
            status: HttpDownloadStatus.downloading,
            downloaded: 50,
            total: 100,
          ),
        );
        return ModInstallOutcome(
          path: update.installed.path,
          disabled: update.installed.disabled,
          removed: const [],
        );
      },
    );

    task.addListener(() {
      final value = task.progress;
      if (value != null &&
          (progressHistory.isEmpty || progressHistory.last != value)) {
        progressHistory.add(value);
      }
    });

    await task.startAsync();

    expect(checkedTargets, ['alpha-mod', 'beta-mod', 'gamma-mod']);
    expect(appliedMods, ['alpha-mod', 'gamma-mod']);
    expect(wrapCalls, 2);
    expect(task.status, TaskStatus.completed);
    expect(task.progress, 1.0);
    expect(progressHistory.first, 0.0);
    expect(progressHistory, contains(0.2));
    expect(progressHistory.last, 1.0);
    expect(finishedSummary, isNotNull);
    expect(finishedSummary!.updatedCount, 2);
    expect(finishedSummary!.upToDateCount, 1);
    expect(finishedSummary!.failedCount, 0);
    expect(finishedSummary!.cancelled, isFalse);
  });

  test('全部模组均已是最新时不调用 applier 并正常完成', () async {
    final alpha = _fakeInstalled(modsDir, 'alpha-mod', '1.0.0');
    var applyCalled = false;

    final task = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha],
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async => ModUpdateCheck(
        checkedCount: 1,
        mods: [
          ModUpdate(
            entry: _fakeEntry('alpha-mod', '1.0.0'),
            installed: alpha,
            targetVersion: null,
          ),
        ],
      ),
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async {
        applyCalled = true;
        return ModInstallOutcome(
          path: update.installed.path,
          disabled: false,
          removed: const [],
        );
      },
    );

    await task.startAsync();

    expect(applyCalled, isFalse);
    expect(task.status, TaskStatus.completed);
    expect(task.progress, 1.0);
    expect(task.summary?.updatedCount, 0);
    expect(task.summary?.upToDateCount, 1);
  });

  test('取消信号：在检索阶段和批量更新阶段取消均能及时中止', () async {
    final alpha = _fakeInstalled(modsDir, 'alpha-mod', '1.0.0');
    final beta = _fakeInstalled(modsDir, 'beta-mod', '1.0.0');

    var applyCount = 0;
    late ModUpdateTask cancelDuringCheckTask;
    cancelDuringCheckTask = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha],
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async {
        cancelDuringCheckTask.cancel();
        return const ModUpdateCheck();
      },
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async {
        applyCount++;
        return ModInstallOutcome(
          path: update.installed.path,
          disabled: false,
          removed: const [],
        );
      },
    );

    await cancelDuringCheckTask.startAsync();
    expect(cancelDuringCheckTask.status, TaskStatus.cancel);
    expect(cancelDuringCheckTask.summary?.cancelled, isTrue);
    expect(applyCount, 0);

    final appliedInBatch = <String>[];
    late ModUpdateTask cancelDuringApplyTask;
    cancelDuringApplyTask = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha, beta],
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async => ModUpdateCheck(
        checkedCount: 2,
        mods: [
          ModUpdate(
            entry: _fakeEntry('alpha-mod', '1.1.0'),
            installed: alpha,
            targetVersion: _fakeVersion('v1.1.0', '1.1.0'),
          ),
          ModUpdate(
            entry: _fakeEntry('beta-mod', '1.1.0'),
            installed: beta,
            targetVersion: _fakeVersion('v1.1.0', '1.1.0'),
          ),
        ],
      ),
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async {
        appliedInBatch.add(update.installed.internalName);
        cancelDuringApplyTask.cancel();
        return ModInstallOutcome(
          path: update.installed.path,
          disabled: false,
          removed: const [],
        );
      },
    );

    await cancelDuringApplyTask.startAsync();
    expect(cancelDuringApplyTask.status, TaskStatus.cancel);
    expect(cancelDuringApplyTask.summary?.cancelled, isTrue);
    expect(appliedInBatch, ['alpha-mod']);
  });

  test('失败隔离：单个模组更新失败不影响后续模组更新，全部失败才标为 failed', () async {
    final alpha = _fakeInstalled(modsDir, 'alpha-mod', '1.0.0');
    final beta = _fakeInstalled(modsDir, 'beta-mod', '1.0.0');

    final partialTask = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha, beta],
      displayNames: const {'alpha-mod': 'Alpha Mod', 'beta-mod': 'Beta Mod'},
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async => ModUpdateCheck(
        checkedCount: 2,
        mods: [
          ModUpdate(
            entry: _fakeEntry('alpha-mod', '1.1.0'),
            installed: alpha,
            targetVersion: _fakeVersion('v1.1.0', '1.1.0'),
          ),
          ModUpdate(
            entry: _fakeEntry('beta-mod', '1.1.0'),
            installed: beta,
            targetVersion: _fakeVersion('v1.1.0', '1.1.0'),
          ),
        ],
      ),
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async {
        if (update.installed.internalName == 'alpha-mod') {
          throw const HttpException('simulated download error');
        }
        return ModInstallOutcome(
          path: update.installed.path,
          disabled: false,
          removed: const [],
        );
      },
    );

    await partialTask.startAsync();
    expect(partialTask.status, TaskStatus.completed);
    expect(partialTask.summary?.updatedCount, 1);
    expect(partialTask.summary?.failedCount, 1);
    expect(partialTask.summary?.failedMods, ['Alpha Mod']);

    final allFailTask = ModUpdateTask(
      gameVersion: gameVersion,
      targets: [alpha],
      checker: ({
        required gameVersion,
        required targets,
        required cancelToken,
        onProgress,
      }) async => ModUpdateCheck(
        checkedCount: 1,
        mods: [
          ModUpdate(
            entry: _fakeEntry('alpha-mod', '1.1.0'),
            installed: alpha,
            targetVersion: _fakeVersion('v1.1.0', '1.1.0'),
          ),
        ],
      ),
      applier: ({
        required gameVersion,
        required update,
        required cancelToken,
        onStatus,
      }) async => throw const HttpException('simulated download error'),
    );

    await allFailTask.startAsync();
    expect(allFailTask.status, TaskStatus.failed);
    expect(allFailTask.summary?.updatedCount, 0);
    expect(allFailTask.summary?.failedCount, 1);
  });

  group('ModUpdateService.selectTargetVersion 顺序与存在性判据', () {
    test('1. 常规递增升级：列表更靠前的新版被选中', () {
      final versions = [
        _fakeVersion('v2.0.0', '2.0.0'),
        _fakeVersion('v1.0.0', '1.0.0'),
      ];
      final target = ModUpdateService.selectTargetVersion(
        versions,
        gameVersion: '154',
        installedVersion: '1.0.0',
      );
      expect(target?.modVersion, '2.0.0');
    });

    test('2. 非递增版本号升级：本地 2.0 遇到列表更靠前的 1.5 仍判定可更新', () {
      final versions = [
        _fakeVersion('v1.5.0', '1.5.0'),
        _fakeVersion('v2.0.0', '2.0.0'),
      ];
      final target = ModUpdateService.selectTargetVersion(
        versions,
        gameVersion: '154',
        installedVersion: '2.0.0',
      );
      expect(target?.modVersion, '1.5.0');
    });

    test('3. 最新不兼容时退到中间兼容版', () {
      final versions = [
        _fakeVersion(
          'v3.0.0',
          '3.0.0',
          ranges: const [GameVersionRange(from: '160', to: '170')],
        ),
        _fakeVersion(
          'v2.0.0',
          '2.0.0',
          ranges: const [GameVersionRange(from: '146', to: '158')],
        ),
        _fakeVersion(
          'v1.0.0',
          '1.0.0',
          ranges: const [GameVersionRange(from: '146', to: '158')],
        ),
      ];
      final target = ModUpdateService.selectTargetVersion(
        versions,
        gameVersion: '154',
        installedVersion: '1.0.0',
      );
      expect(target?.modVersion, '2.0.0');
    });

    test('4. 已是最新兼容版时不降级，已是列表首项时返回 null', () {
      final versions = [
        _fakeVersion(
          'v3.0.0',
          '3.0.0',
          ranges: const [GameVersionRange(from: '160', to: '170')],
        ),
        _fakeVersion(
          'v2.0.0',
          '2.0.0',
          ranges: const [GameVersionRange(from: '146', to: '158')],
        ),
        _fakeVersion(
          'v1.0.0',
          '1.0.0',
          ranges: const [GameVersionRange(from: '146', to: '158')],
        ),
      ];
      expect(
        ModUpdateService.selectTargetVersion(
          versions,
          gameVersion: '154',
          installedVersion: '2.0.0',
        ),
        isNull,
      );
      expect(
        ModUpdateService.selectTargetVersion(
          versions,
          gameVersion: '165',
          installedVersion: '3.0.0',
        ),
        isNull,
      );
    });

    test('5. 自编译/不存在或空版本号（installedIndex == -1）返回 null 不误报更新', () {
      final versions = [
        _fakeVersion('v2.0.0', '2.0.0'),
        _fakeVersion('v1.0.0', '1.0.0'),
      ];
      expect(
        ModUpdateService.selectTargetVersion(
          versions,
          gameVersion: '154',
          installedVersion: '9.9.9-custom',
        ),
        isNull,
      );
      expect(
        ModUpdateService.selectTargetVersion(
          versions,
          gameVersion: '154',
          installedVersion: '',
        ),
        isNull,
      );
    });
  });
}
