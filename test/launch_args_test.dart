import 'dart:io';

import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/tasks/mindustry_download_task.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/auto_memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('launch_args_test');
    AppPaths.overrideForTesting(root.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  ///本体不建出来：这些用例只看参数怎么拼
  Mindustry makeVersion({
    required bool viaLoader,
    String release = 'v160.4',
    bool isBe = false,
  }) => Mindustry(
    id: '$release Build',
    tag: '$release Build',
    release: release,
    path: root.path,
    jarPath: p.join(root.path, 'mindustry.jar'),
    launcher: viaLoader ? LauncherType.copper : LauncherType.mindustry,
    launcherPath: viaLoader
        ? p.join(AppPaths.copperLoader, 'desktop-0.1.1.jar')
        : null,
    isBe: isBe,
    isolation: true,
    addTime: DateTime(2026, 9, 18),
    versionNumber: 8,
  );

  test('v146 门禁：老版本不支持加载器，BE 一律算支持', () {
    expect(
      makeVersion(viaLoader: false, release: 'v160.4').supportsLoader,
      isTrue,
    );
    expect(
      makeVersion(viaLoader: false, release: 'v146').supportsLoader,
      isTrue,
      reason: 'loader 最低兼容 v146（含）',
    );
    expect(
      makeVersion(viaLoader: false, release: 'v145').supportsLoader,
      isFalse,
    );
    expect(
      makeVersion(viaLoader: false, release: 'v88').supportsLoader,
      isFalse,
    );
    expect(
      makeVersion(
        viaLoader: false,
        release: '27793',
        isBe: true,
      ).supportsLoader,
      isTrue,
      reason: 'BE 的 build 号不走 vNNN 这套编号，一律按支持处理',
    );
  });

  test('官方启动：-Dmindustry.data.dir + -jar 游戏本体', () {
    final version = makeVersion(viaLoader: false);

    final args = MindustryLauncher.buildLaunchArguments(
      mindustry: version,
      loaderPath: null,
    );

    expect(args, [
      '-Xmx512m',
      '-Dmindustry.data.dir=${version.dataPath}',
      '-jar',
      version.resolvedJarPath,
    ]);
  });

  test('Copper 启动：-jar loader + -G 游戏本体 + -D 数据目录 + --', () {
    final version = makeVersion(viaLoader: true);
    final loaderPath = p.join(AppPaths.copperLoader, 'desktop-0.1.1.jar');

    final args = MindustryLauncher.buildLaunchArguments(
      mindustry: version,
      loaderPath: loaderPath,
      extraArgs: const ['-Dfile.encoding=UTF-8'],
    );

    expect(args, [
      '-Xmx512m',
      '-Dfile.encoding=UTF-8',
      '-jar',
      loaderPath,
      '-G',
      version.resolvedJarPath,
      '-D',
      version.dataPath,
      '--',
    ], reason: '数据目录交给加载器，不能再塞 -Dmindustry.data.dir（否则两边可能不一致）');
    expect(args.contains('-Dmindustry.data.dir=${version.dataPath}'), isFalse);
  });

  test('Copper 启动 + 版本级 loader 参数：排在 -D 之后、-- 之前', () {
    final version = makeVersion(viaLoader: true);
    final loaderPath = p.join(AppPaths.copperLoader, 'desktop-0.1.1.jar');

    final args = MindustryLauncher.buildLaunchArguments(
      mindustry: version,
      loaderPath: loaderPath,
      loaderArgs: const ['--mixin-log', 'core', '--verbose'],
    );

    expect(args, [
      '-Xmx512m',
      '-jar',
      loaderPath,
      '-G',
      version.resolvedJarPath,
      '-D',
      version.dataDirOverridePath,
      '--mixin-log',
      'core',
      '--verbose',
      '--',
    ], reason: 'loader 参数是给加载器自己的，必须在游戏参数分隔符 -- 之前');
  });

  test('modsPaths：走加载器时 Copper 与原版两个目录，否则只有一个', () {
    final vanilla = makeVersion(viaLoader: false);
    final copper = makeVersion(viaLoader: true);

    expect(vanilla.modsPaths, [vanilla.modsPath]);
    expect(copper.modsPaths, [
      p.join(copper.dataPath, 'copper', 'mods'),
      copper.modsPath,
    ]);
  });

  test('模组落点：Copper 原生进 copper/mods，原版进 mods', () {
    final version = makeVersion(viaLoader: true);

    expect(
      version.modsPathFor(copper: true),
      p.join(version.dataPath, 'copper', 'mods'),
    );
    expect(version.modsPathFor(copper: false), version.modsPath);
    expect(
      modsDirPathIn(version.dataPath, copper: true),
      p.join(version.dataPath, 'copper', 'mods'),
      reason: '导入器没有版本对象时用同一个函数算落点',
    );
  });

  test('下载时选了 loader → 直接建成 Copper 版本且记下 loader', () {
    final plain = buildDownloadedVersion(
      id: 'v1',
      tag: 'v160.4 实验',
      bodyPath: p.join(root.path, 'mindustrys', 'mindustry-v160.4.jar'),
      path: root.path,
      isBe: false,
      release: 'v160.4',
      isolation: true,
      versionNumber: 8,
    );
    expect(plain.launcher, LauncherType.mindustry);
    expect(plain.launcherPath, isNull);
    expect(plain.isViaLoader, isFalse);

    final loaderPath = p.join(AppPaths.copperLoader, 'desktop-0.1.1.jar');
    final withLoader = buildDownloadedVersion(
      id: 'v2',
      tag: 'v160.4 实验 Copper',
      bodyPath: p.join(root.path, 'mindustrys', 'mindustry-v160.4.jar'),
      path: root.path,
      isBe: false,
      release: 'v160.4',
      isolation: true,
      versionNumber: 8,
      loaderPath: loaderPath,
    );
    expect(withLoader.launcher, LauncherType.copper);
    expect(withLoader.isViaLoader, isTrue);
    expect(
      withLoader.resolvedLauncherPath,
      loaderPath,
      reason: 'loader 路径要能解析回绝对路径（数据根内的记相对）',
    );
    expect(
      withLoader.launcherPath,
      AppPaths.toStoredPath(loaderPath),
      reason: '写进配置的是记录形态',
    );
  });

  test('sumEnabledModSizesIn：两个模组目录一起算，禁用的不计', () async {
    final copperMods = Directory(p.join(root.path, 'copper-mods'))
      ..createSync(recursive: true);
    final vanillaMods = Directory(p.join(root.path, 'vanilla-mods'))
      ..createSync(recursive: true);
    await File(
      p.join(copperMods.path, 'copper-mod.jar'),
    ).writeAsBytes(List.filled(100, 0));
    await File(
      p.join(vanillaMods.path, 'vanilla-mod.jar'),
    ).writeAsBytes(List.filled(50, 0));
    await File(
      p.join(vanillaMods.path, 'disabled-mod.jar.disable'),
    ).writeAsBytes(List.filled(30, 0));

    expect(
      await sumEnabledModSizesIn([copperMods.path, vanillaMods.path]),
      150,
      reason: '内存估算要把 copper/mods 与原版 mods 都算上，禁用的不计',
    );
  });

  test('原版模式（--vanilla）：单版本覆写优先于全局默认且不重复注入', () async {
    final version = makeVersion(viaLoader: true)..loaderArgs = '--verbose';

    // 全局默认关闭、单版本跟随全局 → 不注入 --vanilla
    expect(
      MindustryLauncher.resolveLoaderArgs(version, globalVanillaMode: false),
      ['--verbose'],
    );

    // 全局默认开启、单版本跟随全局 → 自动注入 --vanilla
    expect(
      MindustryLauncher.resolveLoaderArgs(version, globalVanillaMode: true),
      ['--vanilla', '--verbose'],
    );

    // 全局默认开启、单版本显式关闭 → 不注入 --vanilla
    version.loaderVanillaMode = false;
    expect(
      MindustryLauncher.resolveLoaderArgs(version, globalVanillaMode: true),
      ['--verbose'],
    );

    // 全局默认关闭、单版本显式开启 → 注入 --vanilla
    version.loaderVanillaMode = true;
    expect(
      MindustryLauncher.resolveLoaderArgs(version, globalVanillaMode: false),
      ['--vanilla', '--verbose'],
    );

    // 已手写 --vanilla 时不重复注入
    version.loaderArgs = '--verbose --vanilla';
    expect(
      MindustryLauncher.resolveLoaderArgs(version, globalVanillaMode: false),
      ['--verbose', '--vanilla'],
    );

    // 全局选项落盘后由默认读取路径生效
    final opts = BridgeRuntimeOptions(copperLoaderVanillaMode: true);
    await opts.save();
    expect(BridgeRuntimeOptions.load().copperLoaderVanillaMode, isTrue);

    final followGlobal = makeVersion(viaLoader: true);
    expect(MindustryLauncher.resolveLoaderArgs(followGlobal), ['--vanilla']);

    // Mindustry JSON 序列化往返保留 loaderVanillaMode
    final roundTripped = Mindustry.fromJson(version.toJson());
    expect(roundTripped.loaderVanillaMode, isTrue);

    // isVanillaModeActive 综合开关与手写 --vanilla，非加载器版本恒为 false
    expect(
      MindustryLauncher.isVanillaModeActive(
        makeVersion(viaLoader: false)..loaderVanillaMode = true,
        globalVanillaMode: true,
      ),
      isFalse,
    );
    expect(
      MindustryLauncher.isVanillaModeActive(
        makeVersion(viaLoader: true)
          ..loaderVanillaMode = false
          ..loaderArgs = '--verbose --vanilla',
        globalVanillaMode: false,
      ),
      isTrue,
    );

    // stripVanillaFlagFromLoaderArgs 精准清理独立 --vanilla 且保留其余参数
    expect(MindustryLauncher.stripVanillaFlagFromLoaderArgs('--vanilla'), isNull);
    expect(
      MindustryLauncher.stripVanillaFlagFromLoaderArgs(
        '--verbose --vanilla --mixin-flag "a b"',
      ),
      '--verbose --mixin-flag "a b"',
    );
    expect(
      MindustryLauncher.stripVanillaFlagFromLoaderArgs('--vanilla-extra'),
      '--vanilla-extra',
    );
  });
}
