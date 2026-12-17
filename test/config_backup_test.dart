import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/config_backups.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 启动器配置的备份：一次运行一份、只留最近 5 份、回退取最新那份能解析的
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('config_backups');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  List<String> names() {
    final directory = Directory(ConfigBackups.dirOf(root.path));
    if (!directory.existsSync()) return const [];
    return [
      for (final entity in directory.listSync())
        if (entity is File) p.basename(entity.path),
    ]..sort();
  }

  /// 第 [index] 份备份（时刻递增，方便断言保留顺序）
  File? writeIndexed(int index) => ConfigBackups.write(
    rootPath: root.path,
    json: {'version': 'v$index'},
    now: DateTime(2026, 10, 5, 12, 0, index),
  );

  test('写一份：名字带时刻、内容是能解析回来的 JSON', () {
    final file = ConfigBackups.write(
      rootPath: root.path,
      json: {
        'version': 'v0.3.0 alpha 1',
        'nested': {'a': 1},
      },
      now: DateTime(2026, 10, 5, 9, 8, 7),
    );

    expect(file, isNotNull);
    expect(p.basename(file!.path), 'config-20261005-090807.json');
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(decoded['version'], 'v0.3.0 alpha 1');
    expect((decoded['nested'] as Map)['a'], 1);
  });

  test('只留最近 5 份，最旧的被删掉', () {
    for (var index = 0; index < 7; index++) {
      writeIndexed(index);
    }

    expect(names(), [
      'config-20261005-120002.json',
      'config-20261005-120003.json',
      'config-20261005-120004.json',
      'config-20261005-120005.json',
      'config-20261005-120006.json',
    ]);
  });

  test('回退取最新的那份能解析的：坏文件自动跳过', () {
    writeIndexed(0);
    // 最新那份是坏文件（比如写到一半断电）
    File(
      p.join(ConfigBackups.dirOf(root.path), 'config-20261005-120009.json'),
    ).writeAsStringSync('{ 这不是 JSON');

    final found = ConfigBackups.newestReadable(root.path);

    expect(found, isNotNull);
    expect(p.basename(found!.file.path), 'config-20261005-120000.json');
    expect(found.json['version'], 'v0');
  });

  test('一份都没有 / 全都解不开：返回 null，不抛', () {
    expect(ConfigBackups.newestReadable(root.path), isNull);

    final directory = Directory(ConfigBackups.dirOf(root.path))
      ..createSync(recursive: true);
    File(
      p.join(directory.path, 'config-20261005-120000.json'),
    ).writeAsStringSync('坏');
    expect(ConfigBackups.newestReadable(root.path), isNull);
  });

  test('备份目录建不出来（比如数据根那层是个文件）：返回 null 不抛', () {
    final blocker = File(p.join(root.path, 'blocker'))..writeAsStringSync('x');

    final file = ConfigBackups.write(
      rootPath: blocker.path,
      json: {'version': 'v0'},
    );

    expect(file, isNull, reason: '备份失败只记日志，绝不能让启动挂掉');
  });

  test('目录里的无关文件不参与（只认 config-*.json）', () {
    final directory = Directory(ConfigBackups.dirOf(root.path))
      ..createSync(recursive: true);
    final readme = File(p.join(directory.path, 'README.txt'))
      ..writeAsStringSync('note');
    final other = File(p.join(directory.path, 'other.json'))
      ..writeAsStringSync('{}');
    writeIndexed(0);

    expect(ConfigBackups.newestReadable(root.path)?.json['version'], 'v0');
    for (var index = 1; index < 8; index++) {
      writeIndexed(index);
    }

    expect(names().where((name) => name.startsWith('config-')), hasLength(5));
    expect(readme.existsSync(), isTrue, reason: '无关文件一个都不该被删');
    expect(other.existsSync(), isTrue);
  });

  group('启动时救回来', () {
    setUp(() {
      AppPaths.overrideForTesting(root.path);
      // 那个标记是进程级的全局（一次启动只会写一次），用例之间要自己清掉
      configRecoveredFromBackup = null;
    });
    tearDown(() => AppPaths.overrideForTesting(null));

    test('配置坏了：用最新备份继续启动，并把好的那份落回去', () async {
      ConfigBackups.write(
        rootPath: root.path,
        json: {'version': 'v0.0.0 旧版本'},
        now: DateTime(2026, 10, 4, 20, 0, 0),
      );
      // 当前这份已经写坏（比如写到一半断电 / 被人手改）
      File(AppPaths.configJson).writeAsStringSync('{ 这不是 JSON');

      await initAppConfig();

      expect(configRecoveredFromBackup, 'config-20261004-200000.json');
      expect(config.version, appVersion, reason: '救回来的配置也要跟上当前构建');
      final written =
          jsonDecode(File(AppPaths.configJson).readAsStringSync())
              as Map<String, dynamic>;
      expect(written['version'], appVersion, reason: '好配置要落回原位');
    });

    test('配置 JSON 合法但字段类型不对：不能抛，照样用备份恢复', () async {
      ConfigBackups.write(
        rootPath: root.path,
        json: {'version': 'v0.0.0 旧版本'},
        now: DateTime(2026, 10, 4, 20, 0, 0),
      );
      // JSON 本身能解，但 version 不是字符串：fromJson 会抛
      File(AppPaths.configJson).writeAsStringSync('{"version": 5}');

      await initAppConfig();

      expect(configRecoveredFromBackup, 'config-20261004-200000.json');
      expect(config.version, appVersion, reason: '救回来的配置也要跟上当前构建');
    });

    test('配置坏了又没有备份：按默认配置启动，不抛异常', () async {
      File(AppPaths.configJson).writeAsStringSync('{ 也不是 JSON');

      await initAppConfig();

      expect(configRecoveredFromBackup, isNull);
      expect(config.version, appVersion);
      expect(config.setting, isNotNull, reason: '默认配置也得是完整可用的');
    });

    test('配置正常：不动备份里的旧份，自己再留一份底', () async {
      final old = ConfigBackups.write(
        rootPath: root.path,
        json: {'version': 'v0.0.0 旧版本'},
        now: DateTime(2026, 10, 4, 20, 0, 0),
      );
      File(
        AppPaths.configJson,
      ).writeAsStringSync(jsonEncode({'version': 'v0'}));

      await initAppConfig();

      expect(configRecoveredFromBackup, isNull);
      expect(old!.existsSync(), isTrue);
      expect(names(), hasLength(2), reason: '启动时自己也留一份底');
    });
  });
}
