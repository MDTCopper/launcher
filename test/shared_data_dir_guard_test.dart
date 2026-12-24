import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/domain/shared_data_dir_guard.dart';
import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('shared_dir_guard_test_');
    final defaultDir = p.join(tempDir.path, 'default_mindustry');
    SharedDataDirGuard.resetForTesting();
    SharedDataDirGuard.debugStateFileOverride = File(
      p.join(tempDir.path, 'shared_data_dir_state.json'),
    );
    SharedDataDirGuard.debugDefaultGameDataOverride = defaultDir;
  });

  tearDown(() {
    SharedDataDirGuard.resetForTesting();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Mindustry makeVersion({
    required String id,
    required String release,
    bool isolation = false,
    bool isBe = false,
    LauncherType launcher = LauncherType.mindustry,
  }) => Mindustry(
    id: id,
    tag: id,
    release: release,
    path: p.join(tempDir.path, 'versions', id),
    jarPath: p.join(tempDir.path, 'versions', id, 'Mindustry.jar'),
    launcher: launcher,
    isBe: isBe,
    isolation: isolation,
    addTime: DateTime(2026),
  );

  void writeMsavHeader(String name, int saveVersion) {
    final savesDir = Directory(p.join(SharedDataDirGuard.debugDefaultGameDataOverride!, 'saves'))
      ..createSync(recursive: true);
    final payload = Uint8List(8);
    payload[0] = 0x4D; // M
    payload[1] = 0x53; // S
    payload[2] = 0x41; // A
    payload[3] = 0x56; // V
    ByteData.sublistView(payload, 4, 8).setInt32(0, saveVersion, Endian.big);
    File(p.join(savesDir.path, name)).writeAsBytesSync(
      ZLibEncoder().convert(payload),
    );
  }

  test('BE 与 Copper 强制隔离：不允许共享目录，也不触发共享提示', () {
    final be = makeVersion(id: 'be', release: '28888', isBe: true, isolation: false);
    final copper = makeVersion(
      id: 'copper',
      release: 'v146',
      launcher: LauncherType.copper,
      isolation: false,
    );

    expect(be.allowsSharedDataDir, isFalse);
    expect(be.isolation, isTrue);
    expect(copper.allowsSharedDataDir, isFalse);
    expect(copper.isolation, isTrue);

    expect(SharedDataDirGuard.evaluate(be), isNull);
    expect(SharedDataDirGuard.evaluate(copper), isNull);

    SharedDataDirGuard.recordSharedLaunch(be);
    SharedDataDirGuard.recordSharedLaunch(copper);
    expect(SharedDataDirGuard.readMaxBuild(), isNull);
  });

  test('动态水位线：未隔离 v7 -> 隔离 v8 不影响水位 -> 未隔离 v8 触发升级 -> 升后未隔离 v7 触发降级', () {
    final v7 = makeVersion(id: 'v146', release: 'v146', isolation: false);
    final v8Isolated = makeVersion(id: 'v154-iso', release: 'v154', isolation: true);
    final v8Shared = makeVersion(id: 'v154-shared', release: 'v154', isolation: false);

    // 首次启动 v7：无记录直接放行并记录水位线
    expect(SharedDataDirGuard.evaluate(v7), isNull);
    SharedDataDirGuard.recordSharedLaunch(v7);
    expect(SharedDataDirGuard.readMaxBuild(), 146.0);

    // 隔离启动 v8：不触发提示，也不抬高共享水位线
    expect(SharedDataDirGuard.evaluate(v8Isolated), isNull);
    SharedDataDirGuard.recordSharedLaunch(v8Isolated);
    expect(SharedDataDirGuard.readMaxBuild(), 146.0);

    // 尝试未隔离启动 v8：触发跨大版本升级确认
    final upgrade = SharedDataDirGuard.evaluate(v8Shared);
    expect(upgrade, isNotNull);
    expect(upgrade!.kind, SharedDataDirPromptKind.upgradeSharedDir);
    expect(upgrade.recordedMajor, MindustryMajorVersion.v7);
    expect(upgrade.currentMajor, MindustryMajorVersion.v8Plus);

    // 确认升级后记录水位线到 154，再启动未隔离 v7 触发降级警告
    SharedDataDirGuard.recordSharedLaunch(v8Shared);
    expect(SharedDataDirGuard.readMaxBuild(), 154.0);

    final downgrade = SharedDataDirGuard.evaluate(v7);
    expect(downgrade, isNotNull);
    expect(downgrade!.kind, SharedDataDirPromptKind.downgradeOrLegacySharedSaves);
    expect(downgrade.recordedMajor, MindustryMajorVersion.v8Plus);
    expect(downgrade.currentMajor, MindustryMajorVersion.v7);
  });

  test('首次无记录时，能从共享 saves/*.msav 嗅探 SaveVersion 对应大版本', () {
    writeMsavHeader('sector-serpulo-15.msav', 7); // v7 save
    final v8Shared = makeVersion(id: 'v154', release: 'v154', isolation: false);

    final upgrade = SharedDataDirGuard.evaluate(v8Shared);
    expect(upgrade, isNotNull);
    expect(upgrade!.kind, SharedDataDirPromptKind.upgradeSharedDir);
    expect(upgrade.recordedMajor, MindustryMajorVersion.v7);

    // 加入一个 v8 存档后，嗅探最高版本升为 v8+，启动未隔离 v7 应触发降级提示
    writeMsavHeader('slot-1.msav', 11); // v8 save
    final v7Shared = makeVersion(id: 'v146', release: 'v146', isolation: false);
    final downgrade = SharedDataDirGuard.evaluate(v7Shared);
    expect(downgrade, isNotNull);
    expect(downgrade!.kind, SharedDataDirPromptKind.downgradeOrLegacySharedSaves);
    expect(downgrade.recordedMajor, MindustryMajorVersion.v8Plus);
  });

  test('无记录且无存档时，v6 及更早老版本仍有保底共享存档风险提示', () {
    final v6Shared = makeVersion(id: 'v126', release: 'v126', isolation: false);
    final decision = SharedDataDirGuard.evaluate(v6Shared);
    expect(decision, isNotNull);
    expect(decision!.kind, SharedDataDirPromptKind.downgradeOrLegacySharedSaves);
    expect(decision.recordedMajor, isNull);
  });

  test('存档嗅探仅跳过 -backup.msav 后缀，且流式读取大存档头不崩溃', () {
    // -backup.msav 应被忽略，含 -backup 中缀的普通存档应正常识别
    writeMsavHeader('sector-1-backup.msav', 11);
    writeMsavHeader('my-backup-world.msav', 7);

    final v8Shared = makeVersion(id: 'v154', release: 'V154', isolation: false);
    expect(v8Shared.releaseInt, 154);
    final upgrade = SharedDataDirGuard.evaluate(v8Shared);
    expect(upgrade, isNotNull);
    expect(upgrade!.recordedMajor, MindustryMajorVersion.v7);

    // 写入带大负载的 v8 存档（>128KB 原始负载）验证流式只解头部 8 字节
    final savesDir = Directory(p.join(SharedDataDirGuard.debugDefaultGameDataOverride!, 'saves'))
      ..createSync(recursive: true);
    final header = ByteData(8)
      ..setUint8(0, 0x4D)
      ..setUint8(1, 0x53)
      ..setUint8(2, 0x41)
      ..setUint8(3, 0x56)
      ..setInt32(4, 11, Endian.big);
    final payload = BytesBuilder()
      ..add(header.buffer.asUint8List())
      ..add(List<int>.generate(160 * 1024, (i) => i & 0xFF));
    File(p.join(savesDir.path, 'large-v8.msav'))
        .writeAsBytesSync(zlib.encode(payload.takeBytes()));

    final v7Shared = makeVersion(id: 'v146', release: 'v146', isolation: false);
    final downgrade = SharedDataDirGuard.evaluate(v7Shared);
    expect(downgrade, isNotNull);
    expect(downgrade!.recordedMajor, MindustryMajorVersion.v8Plus);
  });
}
