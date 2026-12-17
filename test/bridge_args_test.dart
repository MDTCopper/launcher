import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 桥（android-bridge）的参数向量：口径来自《android-bridge 使用文档》§4.3 / §5 / §7
void main() {
  const gameJar = '/data/mindustrys/mindustry-v160.4.jar';
  const dataPath = '/data/versions/v8 Build 160.4/data';
  const cacheDirPath = '/data/versions/v8 Build 160.4/bridge/cache';
  const jreDirPath = '/data/bridge/jre';
  const arcDirPath = '/data/bridge/arc/93033a05/arm64-v8a';
  const wrapperJar = '/data/bridge/loader-wrapper-0.1.0.jar';
  const loaderJar = '/data/copper_loader/desktop-0.2.0.jar';

  List<String> build({
    bool withArc = true,
    String? angleDir,
    bool gl3 = true,
    bool logcat = true,
    List<String> jvmArgs = const [],
    List<String> loaderJars = const [],
    String? loaderMainClass,
    List<String> loaderArgs = const [],
    List<String> gameArgs = const [],
  }) => BridgeLauncher.buildArguments(
    gameJar: gameJar,
    dataPath: dataPath,
    cacheDirPath: cacheDirPath,
    jreDirPath: jreDirPath,
    arcDirPath: withArc ? arcDirPath : null,
    angleDirPath: angleDir,
    gl3: gl3,
    logcat: logcat,
    jvmArgs: jvmArgs,
    loaderJars: loaderJars,
    loaderMainClass: loaderMainClass,
    loaderArgs: loaderArgs,
    gameArgs: gameArgs,
  );

  group('桥自己的选项', () {
    test('必需四条路径齐、--java 指向 JRE 的 bin/java', () {
      final args = build();

      expect(
        args,
        containsAllInOrder([
          '-G',
          gameJar,
          '-D',
          dataPath,
          '-C',
          cacheDirPath,
          '--java',
          p.join(jreDirPath, 'bin', 'java'),
          '--arc-lib',
          arcDirPath,
        ]),
      );
      expect(args, contains('--gl3'));
      expect(args, contains('--logcat'));
    });

    test('绝不自己传 --bridge-jar / --abi（前者组件工厂追加、后者桥自己认）', () {
      final args = build(
        loaderJars: const [wrapperJar, loaderJar],
        loaderMainClass: 'copper.wrapper.Main',
        gameArgs: const ['-width', '800'],
      );

      expect(args, isNot(contains('--bridge-jar')));
      expect(args, isNot(contains('--abi')));
    });

    test('不带桌面专属参数（窗口参数与 -Dmindustry.data.dir 桥会当未知选项报错）', () {
      final args = build();

      expect(
        args.any((arg) => arg.startsWith('-Dmindustry.data.dir')),
        isFalse,
      );
      expect(
        args.any(
          (arg) => const ['-width', '-height', '-maximized'].contains(arg),
        ),
        isFalse,
      );

      // 用户 jvmParameter 里塞了桌面专属参数时，启动那条路会先把它滤掉
      expect(
        BridgeLauncher.isDesktopOnlyJvmArg('-Dmindustry.data.dir=/data/x'),
        isTrue,
      );
      expect(BridgeLauncher.isDesktopOnlyJvmArg('-Xmx3072m'), isFalse);
    });

    test('查不到该版本的 arc 时干脆不给 --arc-lib（照起，别变成参数错）', () {
      final args = build(withArc: false);

      expect(args, isNot(contains('--arc-lib')));
      expect(
        args,
        containsAllInOrder(['--java', p.join(jreDirPath, 'bin', 'java')]),
      );
      expect(args, contains('--gl3'));
    });

    test('gl2 / 关 logcat / 给 ANGLE 目录', () {
      final args = build(gl3: false, logcat: false, angleDir: '/data/angle');

      expect(args, contains('--gl2'));
      expect(args, isNot(contains('--gl3')));
      expect(args, isNot(contains('--logcat')));
      expect(args, containsAllInOrder(['--angle-path', '/data/angle']));
    });

    test('JVM 参数一条一个 -J，值可以以 - 开头', () {
      final args = build(jvmArgs: const ['-Xmx3072m', '-XX:+UseSerialGC']);

      expect(
        args,
        containsAllInOrder(['-J', '-Xmx3072m', '-J', '-XX:+UseSerialGC']),
      );
    });

    test('注入 loader：-L 的顺序就是 classpath 顺序，主类跟在后面', () {
      final args = build(
        loaderJars: const [wrapperJar, loaderJar],
        loaderMainClass: 'copper.wrapper.Main',
      );

      expect(
        args,
        containsAllInOrder([
          '-L',
          wrapperJar,
          '-L',
          loaderJar,
          '--main',
          'copper.wrapper.Main',
        ]),
      );
    });
  });

  group('位置参数（-- 是唯一的口子）', () {
    test('不注入 loader：一层 --，后面直接是游戏参数', () {
      final args = build(gameArgs: const ['-width', '800']);

      final dashDash = args.indexOf('--');
      expect(dashDash, greaterThan(0));
      expect(args.sublist(dashDash), ['--', '-width', '800']);
      expect(args.sublist(dashDash + 1).contains('--'), isFalse);
    });

    test('注入 loader：两层 --（loader 选项在前，游戏参数在第二个之后）', () {
      final args = build(
        loaderJars: const [wrapperJar, loaderJar],
        loaderMainClass: 'copper.wrapper.Main',
        loaderArgs: const ['--mixin-log', 'core'],
        gameArgs: const ['-width', '800'],
      );

      final first = args.indexOf('--');
      final second = args.indexOf('--', first + 1);
      expect(second, greaterThan(first));
      expect(args.sublist(first), [
        '--',
        '--mixin-log',
        'core',
        '--',
        '-width',
        '800',
      ]);
    });

    test('注入 loader + loader 参数：第一个 -- 到第二个 -- 之间是它，之后是游戏参数', () {
      final args = build(
        loaderJars: const [wrapperJar, loaderJar],
        loaderMainClass: 'copper.wrapper.Main',
        loaderArgs: const ['--mixin-log', 'core', '--verbose'],
        gameArgs: const ['-width', '800'],
      );

      final first = args.indexOf('--');
      final second = args.indexOf('--', first + 1);
      expect(args.sublist(first + 1, second), [
        '--mixin-log',
        'core',
        '--verbose',
      ]);
      expect(args.sublist(second + 1), ['-width', '800']);
    });

    test('没有位置参数时不套 --', () {
      expect(build().contains('--'), isFalse);
      expect(build(loaderJars: const [wrapperJar]).contains('--'), isFalse);
    });
  });

  group('从启动器现有设置搬参数', () {
    test('内存 → -Xmx<n>m，版本的 jvmParameter 按空白切', () {
      expect(BridgeLauncher.jvmArgsFrom(maxMemory: Memory(gb: 3)), [
        '-Xmx3072m',
      ]);
      expect(BridgeLauncher.jvmArgsFrom(jvmParameter: '-XX:+UseZGC  -Xms1g'), [
        '-XX:+UseZGC',
        '-Xms1g',
      ]);
      expect(
        BridgeLauncher.jvmArgsFrom(
          maxMemory: Memory(gb: 2),
          jvmParameter: '-XX:+UseZGC',
        ),
        ['-Xmx2048m', '-XX:+UseZGC'],
      );
    });

    test('没设内存 / 没写 jvmParameter 时什么都不产', () {
      expect(BridgeLauncher.jvmArgsFrom(), isEmpty);
      expect(BridgeLauncher.jvmArgsFrom(maxMemory: Memory()), isEmpty);
      expect(BridgeLauncher.jvmArgsFrom(jvmParameter: '   '), isEmpty);
    });

    test('32 位 ARM 换 SerialGC（桥默认注入的 G1 会让 JVM 崩）', () {
      expect(BridgeLauncher.gcSafetyArgsFor('armeabi-v7a'), [
        '-XX:+UseSerialGC',
      ]);
      expect(BridgeLauncher.gcSafetyArgsFor('arm64-v8a'), isEmpty);
      expect(BridgeLauncher.gcSafetyArgsFor('x86_64'), isEmpty);
    });
  });

  test('每版本一份运行期目录：-C = <版本目录>/bridge/cache', () {
    final versionPath = p.absolute(p.join('data', 'versions'));
    final version = Mindustry(
      id: 'v8 Build 160.4',
      tag: 'v8 Build 160.4',
      release: 'v160.4',
      path: versionPath,
      jarPath: p.join(versionPath, 'v8 Build 160.4', 'game.jar'),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 9, 29),
    );

    expect(
      BridgeLauncher.cacheDirPathFor(version),
      p.join(versionPath, 'v8 Build 160.4', 'bridge', 'cache'),
    );
  });

  group('本体 jar 的版本信息（查 arc 的入口）', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('bridge_jar_test'));
    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    /// 造一个「像本体 jar」的 zip：带 / 不带 `version.properties` 两种；
    /// [wrapperProperties] 造的是 wrapper 那种（`wrapper-version.properties`）
    String makeJar({String? properties, String? wrapperProperties}) {
      final archive = Archive();
      archive.add(ArchiveFile.string('mindustry/core/Version.class', 'x'));
      if (properties != null) {
        archive.add(ArchiveFile.string('version.properties', properties));
      }
      if (wrapperProperties != null) {
        archive.add(
          ArchiveFile.string('wrapper-version.properties', wrapperProperties),
        );
      }
      final jarPath = p.join(root.path, 'mindustry-test.jar');
      File(jarPath).writeAsBytesSync(ZipEncoder().encode(archive));
      return jarPath;
    }

    test(
      '从 jar 里读出 commitHash（BE 版本靠它查 gradle.properties 的 archash）',
      () async {
        final jarPath = makeJar(
          properties: 'number=8\nbuild=27898\ncommitHash=3a54813\n',
        );

        expect(await BridgeLauncher.commitHashOfJar(jarPath), '3a54813');
      },
    );

    test('官方本体写的是 commitHash=unknown：当没有，好让调用方按 tag 查', () async {
      final jarPath = makeJar(properties: 'build=160.5\ncommitHash=unknown\n');

      expect(await BridgeLauncher.commitHashOfJar(jarPath), isNull);
    });

    test('读不存在的键返回 null（不炸）', () async {
      final jarPath = makeJar(properties: 'build=27898\n');

      expect(await BridgeLauncher.jarPropertyOf(jarPath, 'archash'), isNull);
    });

    test('没有 version.properties / 文件不是 zip：返回 null，不抛给启动流程', () async {
      expect(await BridgeLauncher.commitHashOfJar(makeJar()), isNull);

      final broken = p.join(root.path, 'broken.jar');
      File(broken).writeAsStringSync('这不是 zip');
      expect(await BridgeLauncher.commitHashOfJar(broken), isNull);
    });
  });
}
