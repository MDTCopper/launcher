import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  // 通知挂在全局 Overlay 上：没有 binding 时 NotificationManager 会抛「binding 未初始化」
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() {
    config = AppConfig(version: 'test');
    root = Directory.systemTemp.createTempSync('game_instance_test');
  });

  tearDown(() {
    GameInstance.debugManagedOverride = null;
    GameInstance.debugLaunchOverride = null;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// 用外部数据目录表达「存档在哪」：不走 AppPaths，用例不依赖数据根初始化
  Mindustry makeVersion(String tag, {required String dataDir}) => Mindustry(
    id: tag,
    tag: tag,
    release: 'v160.7',
    path: root.path,
    jarPath: p.join(root.path, 'mindustry-$tag.jar'),
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: true,
    addTime: DateTime(2026, 10, 30),
    versionNumber: 8,
    externalDataPath: dataDir,
  );

  group('设置项', () {
    test('「多游戏运行」默认关，能进配置 JSON', () {
      expect(LaunchOptions.fromJson({}).multiGame, isFalse);

      final options = LaunchOptions.fromJson({'multiGame': true});
      expect(options.multiGame, isTrue);
      expect(options.toJson()['multiGame'], isTrue);
    });
  });

  group('两个游戏能不能同时跑', () {
    test('开关关着：一律不能', () {
      final running = makeVersion('a', dataDir: p.join(root.path, 'a'));
      final next = makeVersion('b', dataDir: p.join(root.path, 'b'));

      expect(GameInstance.canRunTogether(running, next), isFalse);
    });

    test('开关打开 + 数据目录不同：可以', () {
      config.setting.launchOptions.multiGame = true;
      final running = makeVersion('a', dataDir: p.join(root.path, 'a'));
      final next = makeVersion('b', dataDir: p.join(root.path, 'b'));

      expect(GameInstance.canRunTogether(running, next), isTrue);
    });

    test('开关打开但共用数据目录：不行（大小写 / 分隔符不同也算同一份）', () {
      config.setting.launchOptions.multiGame = true;
      final running = makeVersion('a', dataDir: p.join(root.path, 'shared'));
      final next = makeVersion(
        'b',
        dataDir: p.join(root.path, 'SHARED').replaceAll('\\', '/'),
      );

      expect(GameInstance.canRunTogether(running, next), isFalse);
    });
  });

  group('启动闸门', () {
    late List<Mindustry> running;
    late List<Mindustry> launched;

    setUp(() {
      running = [];
      launched = [];
      GameInstance.debugManagedOverride = () => running;
      GameInstance.debugLaunchOverride = launched.add;
    });

    test('没有游戏在跑：正常启动', () async {
      await GameInstance.launch(
        makeVersion('a', dataDir: p.join(root.path, 'a')),
      );

      expect(launched, hasLength(1));
    });

    test('有游戏在跑、多游戏关着：拦下并提示', () async {
      running = [makeVersion('a', dataDir: p.join(root.path, 'a'))];

      await GameInstance.launch(
        makeVersion('b', dataDir: p.join(root.path, 'b')),
      );

      expect(
        GameInstance.blockReason(
          makeVersion('b', dataDir: p.join(root.path, 'b')),
        ),
        GameLaunchBlock.anotherGameRunning,
      );
      expect(launched, isEmpty);
    });

    test('多游戏开着 + 数据目录不同：放行', () async {
      config.setting.launchOptions.multiGame = true;
      running = [makeVersion('a', dataDir: p.join(root.path, 'a'))];

      await GameInstance.launch(
        makeVersion('b', dataDir: p.join(root.path, 'b')),
      );

      expect(launched, hasLength(1));
    });

    test('多游戏开着但共用数据目录：拦下并说明', () async {
      config.setting.launchOptions.multiGame = true;
      final sharedPath = p.join(root.path, 'shared');
      running = [makeVersion('a', dataDir: sharedPath)];

      final next = makeVersion('b', dataDir: sharedPath);
      await GameInstance.launch(next);

      expect(GameInstance.blockReason(next), GameLaunchBlock.sameDataPath);
      expect(launched, isEmpty);
    });
  });
}
