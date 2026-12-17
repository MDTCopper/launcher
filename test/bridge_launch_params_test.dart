// 安卓桥参数：版本设置页按版本落盘 → 启动时读出来映射成桥参数
//
// 页面写入（以 `version_setting.dart` 的 `_BridgeParams` 为准）：
//   `<版本 fold>/bridge/launch-params.json`
//   { "gl3": bool, "logcat": bool, "extraArgs": String }
// 消费侧：BridgeLaunchParams.loadFor → BridgeLauncher.buildArguments 的
// gl3 / logcat / extraBridgeArgs。桌面不读文件、不吃这些参数。
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late Mindustry version;

  setUpAll(() async {
    // 默认游戏数据目录只在非隔离版本里用得到；初始化一次，免得别的路径 getter 抛
    await AppPaths.initDefaultDataPath();
  });

  setUp(() {
    root = Directory.systemTemp.createTempSync('bridge_launch_params');
    AppPaths.overrideForTesting(root.path);
    version = Mindustry(
      id: 'v8 Build 160.5',
      tag: 'v8 Build 160.5',
      release: 'v160.5',
      path: AppPaths.toStoredPath(root.path),
      jarPath: AppPaths.toStoredPath(
        p.join(root.path, 'v8 Build 160.5', 'game.jar'),
      ),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 11, 28),
    );
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String paramsPath() => BridgeLaunchParams.filePathFor(version);

  void writeParams(Object? json) {
    final file = File(paramsPath());
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(json));
  }

  void writeRawParams(String content) {
    final file = File(paramsPath());
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  /// 按桥启动侧实际口径把参数搬进 buildArguments
  List<String> buildArgs(
    BridgeLaunchParams params, {
    bool highPerformanceFallback = true,
    List<String> gameArgs = const [],
  }) => BridgeLauncher.buildArguments(
    gameJar: '/data/mindustrys/mindustry.jar',
    dataPath: '/data/versions/v8 Build 160.5/data',
    cacheDirPath: '/data/versions/v8 Build 160.5/bridge/cache',
    jreDirPath: '/data/bridge/jre',
    arcDirPath: '/data/bridge/arc/93033a05/arm64-v8a',
    gl3: params.resolveGl3(highPerformanceFallback: highPerformanceFallback),
    logcat: params.logcat,
    extraBridgeArgs: params.extraArguments,
    gameArgs: gameArgs,
  );

  group('页面键 → 桥参数映射', () {
    test('正常 JSON：gl3/logcat/extraArgs 全部生效', () {
      writeParams({
        'gl3': false,
        'logcat': false,
        'extraArgs': '--angle-path /sdcard/angle --verbose',
      });

      final params = BridgeLaunchParams.loadFor(version, android: true);
      expect(params.fromFile, isTrue);
      expect(params.sourcePath, paramsPath());
      expect(params.gl3, isFalse);
      expect(params.logcat, isFalse);
      expect(params.extraArgs, '--angle-path /sdcard/angle --verbose');
      expect(params.extraArguments, [
        '--angle-path',
        '/sdcard/angle',
        '--verbose',
      ]);

      final args = buildArgs(params);
      expect(args, contains('--gl2'));
      expect(args, isNot(contains('--gl3')));
      expect(args, isNot(contains('--logcat')));
      expect(
        args,
        containsAllInOrder(['--angle-path', '/sdcard/angle', '--verbose']),
      );
    });

    test('页面配置优先于「使用高性能显卡」兜底', () {
      writeParams({'gl3': false});
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(
        params.resolveGl3(highPerformanceFallback: true),
        isFalse,
        reason: '页面上选了 GL2，就不能被高性能显卡开关翻回 GL3',
      );
    });

    test('附加参数放在第一个 -- 之前（是桥选项，不是游戏参数）', () {
      writeParams({'extraArgs': '--verbose'});
      final params = BridgeLaunchParams.loadFor(version, android: true);

      final args = buildArgs(params, gameArgs: const ['-width', '800']);
      final dashDash = args.indexOf('--');
      expect(dashDash, greaterThan(0));
      expect(args.indexOf('--verbose'), lessThan(dashDash));
      expect(args.sublist(dashDash), ['--', '-width', '800']);
    });

    test('默认渲染后端沿用「使用高性能显卡」开关', () {
      // 没有参数文件
      final params = BridgeLaunchParams.loadFor(version, android: true);
      expect(params.fromFile, isFalse);
      expect(params.resolveGl3(highPerformanceFallback: true), isTrue);
      expect(params.resolveGl3(highPerformanceFallback: false), isFalse);
      expect(buildArgs(params).contains('--gl3'), isTrue);
      expect(buildArgs(params).contains('--logcat'), isTrue);
    });
  });

  group('缺字段 / 类型不对', () {
    test('只给 gl3：logcat 与附加参数用默认', () {
      writeParams({'gl3': false});
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(params.fromFile, isTrue);
      expect(params.gl3, isFalse);
      expect(params.logcat, isTrue);
      expect(params.extraArgs, '');
      expect(params.extraArguments, isEmpty);
    });

    test('字段类型不对：按默认（布尔要真 bool、附加参数要字符串）', () {
      writeRawParams('{"gl3": "yes", "logcat": 0, "extraArgs": 42}');
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(params.fromFile, isTrue);
      expect(params.gl3, isTrue);
      expect(params.logcat, isTrue);
      expect(params.extraArgs, '');
    });

    test('空对象：全默认且算「读到了文件」', () {
      writeParams(<String, Object?>{});
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(params.fromFile, isTrue);
      expect(params.gl3, isTrue);
      expect(params.logcat, isTrue);
      expect(params.extraArguments, isEmpty);
    });
  });

  group('读不出来安全回退', () {
    test('非法 JSON：不抛、回退默认值、日志能看出是默认', () {
      writeRawParams('{ 这不是 JSON');

      late BridgeLaunchParams params;
      expect(
        () => params = BridgeLaunchParams.loadFor(version, android: true),
        returnsNormally,
      );
      expect(params.fromFile, isFalse);
      expect(params.readError, isNotNull);
      expect(params.gl3, isTrue);
      expect(params.logcat, isTrue);
      expect(params.extraArguments, isEmpty);
      expect(params.describeForLaunch(), contains('默认（读取失败'));
    });

    test('JSON 不是对象：回退默认值', () {
      writeRawParams('[1, 2, 3]');
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(params.fromFile, isFalse);
      expect(params.readError, isNotNull);
      expect(params.gl3, isTrue);
    });

    test('读盘抛异常（非法字节）：不抛、回退默认值', () {
      final file = File(paramsPath());
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync([0xFF, 0xFE, 0x00, 0x41]);

      late BridgeLaunchParams params;
      expect(
        () => params = BridgeLaunchParams.loadFor(version, android: true),
        returnsNormally,
      );
      expect(params.fromFile, isFalse);
      expect(params.readError, isNotNull);
      expect(params.logcat, isTrue);
    });

    test('文件不存在：默认值、无 readError、日志写「未配置」', () {
      final params = BridgeLaunchParams.loadFor(version, android: true);

      expect(params.fromFile, isFalse);
      expect(params.readError, isNull);
      expect(params.sourcePath, paramsPath());
      expect(params.describeForLaunch(), contains('默认（未配置）'));
    });
  });

  group('附加参数拆分与透传', () {
    test('空白分隔；单 / 双引号保留中间的空白', () {
      expect(BridgeLaunchParams.splitExtraArgs('--a 1 --b 2'), [
        '--a',
        '1',
        '--b',
        '2',
      ]);
      expect(
        BridgeLaunchParams.splitExtraArgs('--angle-path "/sdcard/my dir"'),
        ['--angle-path', '/sdcard/my dir'],
      );
      expect(BridgeLaunchParams.splitExtraArgs("--title 'Level one'"), [
        '--title',
        'Level one',
      ]);
      expect(BridgeLaunchParams.splitExtraArgs('   '), isEmpty);
    });

    test('引号转义：反斜杠转义双引号 / 空格 / 反斜杠本身', () {
      expect(BridgeLaunchParams.splitExtraArgs(r'--title "Level \"Omega\""'), [
        '--title',
        'Level "Omega"',
      ]);
      expect(BridgeLaunchParams.splitExtraArgs(r'a\ b c'), ['a b', 'c']);
      expect(BridgeLaunchParams.splitExtraArgs(r'--path "C:\\temp\\x"'), [
        '--path',
        r'C:\temp\x',
      ]);
    });

    test('Windows 反斜杠路径原样保留（只把引号 / 空白前的反斜杠当转义）', () {
      expect(BridgeLaunchParams.splitExtraArgs(r'C:\Games\foo /sdcard/a'), [
        r'C:\Games\foo',
        '/sdcard/a',
      ]);
    });

    test('JSON 里的附加参数原样进桥参数（含空格与引号）', () {
      writeParams({'extraArgs': '--angle-path "/sdcard/my dir" --tag "a b"'});
      final params = BridgeLaunchParams.loadFor(version, android: true);
      final args = buildArgs(params);

      expect(
        args,
        containsAllInOrder(['--angle-path', '/sdcard/my dir', '--tag', 'a b']),
      );
    });
  });

  group('日志一行', () {
    test('读自文件：带路径 + 生效渲染后端 + logcat + 附加参数', () {
      writeParams({'gl3': false, 'logcat': true, 'extraArgs': '--verbose'});
      final params = BridgeLaunchParams.loadFor(version, android: true);

      final line = params.describeForLaunch(renderGl3: false);
      expect(line, startsWith('桥参数：读自 ${paramsPath()}；'));
      expect(line, contains('渲染后端=GL2'));
      expect(line, contains('logcat=开'));
      expect(line, contains('附加参数=--verbose'));
    });

    test('默认：写「未配置」，附加参数写「无」', () {
      final params = BridgeLaunchParams.loadFor(version, android: true);
      final line = params.describeForLaunch(renderGl3: true);
      expect(line, contains('默认（未配置）'));
      expect(line, contains('渲染后端=GL3'));
      expect(line, contains('附加参数=无'));
    });
  });

  group('非 Android：不读文件、不注入', () {
    test('桌面上连坏文件都不读：返回默认值且没有 readError', () {
      writeRawParams('{ 坏文件');

      final params = BridgeLaunchParams.loadFor(version, android: false);
      expect(params.fromFile, isFalse);
      expect(params.readError, isNull, reason: '非 Android 不该去碰这个文件');
      expect(params.sourcePath, isNull);
      expect(params.gl3, isTrue);
      expect(params.logcat, isTrue);
      expect(params.extraArguments, isEmpty);
    });

    test('桌面启动参数不受影响：默认 GL3/logcat，且没有附加参数', () {
      writeParams({'gl3': false, 'logcat': false, 'extraArgs': '--verbose'});
      final params = BridgeLaunchParams.loadFor(version, android: false);
      final args = buildArgs(params);

      expect(args, contains('--gl3'));
      expect(args, contains('--logcat'));
      expect(args, isNot(contains('--verbose')));
      expect(args, isNot(contains(paramsPath())));
    });
  });
}
