// Mindustry.dataPath / dataDirOverridePath / supportsResourceImport 测试：
// - 隔离版：v126 起数据目录就是 `<版本目录>/data`，更早的游戏会自己再套一层 `Mindustry`
// - release 读不出 build 时不动落点（仍按 v126 起口径），导入也不放行
// - 覆盖用的外层路径：隔离版给外层，其余口径与 dataPath 相同（启动参数 / 环境变量用它）
// - 非隔离版走官方默认目录，Steam 版用外置绑定，两者都不嵌套
// - 导入门禁：v126 起靠官方参数；更早的只在能隐式顶走系统目录的平台放开

import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUpAll(() async {
    // 非隔离版要读官方默认数据目录，flutter test 里没人跑 AppPaths.init
    await AppPaths.initDefaultDataPath();
  });

  setUp(() {
    root = Directory.systemTemp.createTempSync('mindustry_data_path_test');
    AppPaths.overrideForTesting(root.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  ///本体不建出来：这些用例只看路径怎么算
  Mindustry makeVersion({
    String release = 'v160.4',
    bool isolation = true,
    bool steam = false,
    String? externalDataPath,
  }) => Mindustry(
    id: '$release Build',
    tag: '$release Build',
    release: release,
    path: AppPaths.toStoredPath(root.path),
    jarPath: AppPaths.toStoredPath(p.join(root.path, 'mindustry.jar')),
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: isolation,
    addTime: DateTime(2026, 11, 3),
    versionNumber: 8,
    steam: steam,
    externalDataPath: externalDataPath,
  );

  group('隔离版 dataPath', () {
    test('v125：游戏自己再套一层 Mindustry，数据目录是 <版本目录>/data/Mindustry', () {
      final version = makeVersion(release: 'v125');

      expect(
        version.dataPath,
        p.join(root.path, 'v125 Build', 'data', 'Mindustry'),
      );
      expect(
        version.modsPath,
        p.join(root.path, 'v125 Build', 'data', 'Mindustry', 'mods'),
        reason: '导入 / 模组页的落点要跟着 dataPath 走',
      );
      expect(
        version.dataDirOverridePath,
        p.join(root.path, 'v125 Build', 'data'),
        reason: '交给游戏的是外层，游戏会自己套 Mindustry',
      );
    });

    test('v126 边界起：数据目录就是 <版本目录>/data，不再嵌套', () {
      for (final release in ['v126', 'v159.7']) {
        final version = makeVersion(release: release);

        expect(version.dataPath, p.join(root.path, '$release Build', 'data'));
        expect(version.dataDirOverridePath, version.dataPath);
      }
    });

    test('启动时 -Dmindustry.data.dir 给外层路径，v126 前不带嵌套的 Mindustry', () {
      final old = makeVersion(release: 'v125');
      final args = MindustryLauncher.buildLaunchArguments(
        mindustry: old,
        loaderPath: null,
      );

      expect(args, contains('-Dmindustry.data.dir=${old.dataDirOverridePath}'));
      expect(
        args.contains('-Dmindustry.data.dir=${old.dataPath}'),
        isFalse,
        reason: '数据目录参数给嵌套后的路径会让游戏多套一层',
      );
    });
  });

  test('非隔离版：走官方默认数据目录，覆盖路径与 dataPath 相同', () {
    final version = makeVersion(release: 'v125', isolation: false);

    expect(version.dataPath, AppPaths.defaultGameData);
    expect(version.dataDirOverridePath, version.dataPath);
  });

  test('Steam 版：外置数据目录优先，隔离与否都不改绑定', () {
    final external = p.join(root.parent.path, 'SteamLibrary', 'Mindustry');
    final version = makeVersion(
      release: 'v160.5',
      isolation: false,
      steam: true,
      externalDataPath: external,
    );

    expect(version.dataPath, p.normalize(external));
    expect(version.dataDirOverridePath, version.dataPath);
  });

  group('supportsResourceImport 平台差异', () {
    test('v126 起官方数据目录参数生效，全都支持导入', () {
      expect(makeVersion(release: 'v126').supportsResourceImport, isTrue);
      expect(makeVersion(release: 'v159.7').supportsResourceImport, isTrue);
    });

    test('release 读不出 build：不改落点，也不放行导入', () {
      final version = makeVersion(release: '');

      expect(
        version.dataPath,
        p.join(version.foldPath, 'data'),
        reason: '分不清新老版本时按现代口径，别把既有版本的落点搬走',
      );
      expect(version.supportsResourceImport, isFalse);
    });

    test('Windows：老版本靠 APPDATA 隐式顶走，也能导入', () {
      expect(makeVersion(release: 'v125').supportsResourceImport, isTrue);
      expect(makeVersion(release: 'v88').supportsResourceImport, isTrue);
      expect(
        makeVersion(release: 'v125', isolation: false).supportsResourceImport,
        isTrue,
      );
    }, skip: Platform.isWindows ? null : '只有 Windows 的 APPDATA 覆盖全版本一致');

    test('Linux：v104 起才能靠 XDG_DATA_HOME 顶走，再早的不支持', () {
      expect(makeVersion(release: 'v125').supportsResourceImport, isTrue);
      expect(makeVersion(release: 'v88').supportsResourceImport, isFalse);
    }, skip: Platform.isLinux ? null : '只有 Linux 才有 XDG_DATA_HOME');

    test(
      'Android / macOS：老版本没有可覆盖的目录，导入仍不支持',
      () {
        expect(makeVersion(release: 'v125').supportsResourceImport, isFalse);
        expect(makeVersion(release: 'v88').supportsResourceImport, isFalse);
      },
      skip: Platform.isAndroid || Platform.isMacOS
          ? null
          : '只有 Android / macOS 没有这类变量',
    );
  });
}
