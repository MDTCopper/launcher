// 启动前 settings.bin 覆写的链路用例
//
// 背景：用户报「偶尔 setting.bin 的游戏设置覆盖不生效」。现场（data/logs 11-25）是
// 启动任务**先读** settings.bin、启动前云同步**后**把整份文件恢复下来，于是补丁打在
// 旧快照上：差异被判成「无需写入」→ 恢复后的文件没有覆写值；或者反过来用旧快照把
// 刚恢复的云端内容盖掉。现在读文件挪到云同步之后，并由 working set 自己带
// 「退避重读 / 写后校验一次重试 / 失败可感知」。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:copper_launcher/domain/launch_settings_override.dart';
import 'package:copper_launcher/util/io/mindustry_save_file/settings_bin_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('launch_settings_override');
    path = '${dir.path}/settings.bin';
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// 造一份 settings.bin（不存在就新建；save 走同一条写回路径）
  void writeSettings(Map<String, Object?> data) {
    final settings = MindustrySettings.fromFile(path);
    for (final entry in data.entries) {
      settings[entry.key] = entry.value;
    }
    settings.save();
  }

  Map<String, dynamic> readSettings() =>
      SettingsBinCodec.decode(File(path).readAsBytesSync());

  MindustrySettingsPatch patchOf({int? uiScale, int? fpsCap, bool? hints}) {
    final patch = MindustrySettingsPatch();
    if (uiScale != null) patch.uiScale = uiScale;
    if (fpsCap != null) patch.fpsCap = fpsCap;
    if (hints != null) patch.hints = hints;
    return patch;
  }

  Future<LaunchSettingsOverrideResult> run({
    required MindustrySettingsPatch patch,
    bool overrideEnabled = true,
    bool supportsOverride = true,
    bool fullscreen = false,
    bool? landscape,
    String? identityName,
    int? identityColor,
    bool backgroundPauseOff = false,
    int readAttempts = 3,
    Duration readRetryDelay = const Duration(milliseconds: 20),
    void Function()? debugAfterWrite,
  }) => applyLaunchSettingsOverride(
    settingPath: path,
    supportsOverride: supportsOverride,
    overrideEnabled: overrideEnabled,
    settingsPatch: patch,
    fullscreen: fullscreen,
    landscape: landscape,
    identityName: identityName,
    identityColor: identityColor,
    forceBackgroundPauseOff: backgroundPauseOff,
    readAttempts: readAttempts,
    readRetryDelay: readRetryDelay,
    debugAfterWrite: debugAfterWrite,
  );

  group('读取时机（根因）', () {
    test('云恢复发生在旧读取之后会漏写；helper 在恢复后读 ⇒ 补丁落盘且恢复内容保留', () async {
      writeSettings({
        'uiscale': 130,
        'fpscap': 120,
        'hints': false,
        'save-0-name': '我的存档',
      });
      final patch = patchOf(uiScale: 130, fpsCap: 120, hints: false);

      // 旧顺序：先读快照
      final stale = MindustrySettings.fromFile(path);
      final snapshot = jsonEncode(stale.data);

      // 启动前云同步把 settings.bin 换成云端那份（值更旧、还带云端独有键）
      writeSettings({
        'uiscale': 100,
        'fpscap': 240,
        'hints': true,
        'save-0-name': '我的存档',
        'serpulo-s-170-info': 'cloud-only',
      });

      // 旧逻辑：补丁打在旧快照上 → 与快照一致 → 「无需写入」→ 覆写丢失
      stale.applyPatch(patch);
      expect(jsonEncode(stale.data), snapshot, reason: '旧快照上补丁本来就是满足的');

      // 新链路：云同步之后读 → 差异写盘，且恢复内容不被旧快照盖掉
      final result = await run(patch: patch);
      expect(result.readable, isTrue);
      expect(result.wrote, isTrue);
      expect(result.verified, isTrue);
      expect(
        result.changedKeys,
        containsAll(['uiscale', 'fpscap', 'hints']),
        reason: '写入前后 diff 要能报出这三个键',
      );

      final onDisk = readSettings();
      expect(onDisk['uiscale'], 130);
      expect(onDisk['fpscap'], 120);
      expect(onDisk['hints'], false);
      expect(
        onDisk['serpulo-s-170-info'],
        'cloud-only',
        reason: '恢复进来的键不能被旧快照盖掉',
      );
      expect(onDisk['save-0-name'], '我的存档');
    });

    test('文件不存在：新建 settings.bin，窗口模式（fullscreen）能写进去', () async {
      final result = await run(patch: patchOf(), fullscreen: true);

      expect(result.fileExisted, isFalse);
      expect(result.wrote, isTrue);
      expect(result.verified, isTrue);
      expect(readSettings()['fullscreen'], true);
    });

    test('不支持覆写的版本：不读也不写，结果标 supported=false', () async {
      final result = await run(
        patch: patchOf(uiScale: 130),
        supportsOverride: false,
      );

      expect(result.supported, isFalse);
      expect(result.wrote, isFalse);
      expect(File(path).existsSync(), isFalse);
      expect(result.summary, contains('不支持'));
    });
  });

  group('去重', () {
    test('盘上已经一致：不写盘（一个字节都不动）', () async {
      writeSettings({
        'uiscale': 130,
        'fpscap': 120,
        'hints': false,
        'fullscreen': false,
        'save-0-name': '我的存档',
      });
      final before = File(path).readAsBytesSync();

      final result = await run(
        patch: patchOf(uiScale: 130, fpsCap: 120, hints: false),
      );

      expect(result.wrote, isFalse);
      expect(result.changedKeys, isEmpty);
      expect(result.summary, contains('跳过'));
      expect(File(path).readAsBytesSync(), before);
    });

    test('只有窗口模式变化时也只写 fullscreen，不整份重写别的键', () async {
      writeSettings({'uiscale': 100, 'fpscap': 120});
      final result = await run(patch: patchOf(), fullscreen: true);

      expect(result.wrote, isTrue);
      expect(result.changedKeys, ['fullscreen']);
      final onDisk = readSettings();
      expect(onDisk['fullscreen'], true);
      expect(onDisk['uiscale'], 100);
    });
  });

  group('读不出来', () {
    test('文件在但解不开：不写一个字节、返回原因、摘要写明未写入', () async {
      final broken = Uint8List.fromList([
        0, 0, 0, 1, // 条目数 = 1
        0, 3, 0x6d, 0x6f, 0x64, // 键长 3 + "mod"
        9, // 不认识的类型
      ]);
      File(path).writeAsBytesSync(broken);

      final result = await run(patch: patchOf(uiScale: 130));

      expect(result.readable, isFalse);
      expect(result.unreadableReason, isNotNull);
      expect(result.wrote, isFalse);
      expect(result.summary, contains('读不出来'));
      expect(result.summary, contains('未写入'));
      expect(
        File(path).readAsBytesSync(),
        broken,
        reason: '拿不准时一个字节都不能写，写回空实例会清掉键位与存档标题',
      );
    });

    test('瞬时不可读（写者刚截断）会退避重读，修好后照常覆写', () async {
      writeSettings({'uiscale': 100, 'fpscap': 240});
      final validBytes = File(path).readAsBytesSync();
      File(path).writeAsBytesSync(validBytes.sublist(0, 20));

      // 第一次读失败后、重试间隔内文件被修好
      final repair = Future<void>.delayed(const Duration(milliseconds: 20), () {
        File(path).writeAsBytesSync(validBytes);
      });

      final result = await run(
        patch: patchOf(uiScale: 130),
        readRetryDelay: const Duration(milliseconds: 80),
      );
      await repair;

      expect(result.readable, isTrue);
      expect(result.wrote, isTrue);
      expect(result.verified, isTrue);
      expect(readSettings()['uiscale'], 130);
    });
  });

  group('身份与联机', () {
    test('身份覆写 name / color-0，联机时关闭失焦暂停', () async {
      writeSettings({
        'name': '旧名字',
        'color-0': 0,
        'backgroundpause': true,
        'uiscale': 100,
      });

      final result = await run(
        patch: patchOf(),
        identityName: 'rainfall',
        identityColor: 4288743679,
        backgroundPauseOff: true,
      );

      expect(result.wrote, isTrue);
      final onDisk = readSettings();
      expect(onDisk['name'], 'rainfall');
      expect(onDisk['color-0'], 4288743679);
      expect(onDisk['backgroundpause'], false);
    });
  });

  group('横竖屏同步（settings.bin landscape）', () {
    test('landscape=true：写入并重读校验通过', () async {
      writeSettings({'fullscreen': false, 'landscape': false, 'uiscale': 100});

      final result = await run(patch: patchOf(), landscape: true);

      expect(result.readable, isTrue);
      expect(result.wrote, isTrue);
      expect(result.verified, isTrue);
      expect(result.changedKeys, contains('landscape'));
      expect(result.writtenValues['landscape'], isTrue);
      expect(readSettings()['landscape'], true);
      expect(readSettings()['uiscale'], 100, reason: '只动 landscape，不碰别的键');
    });

    test('landscape=false：从 true 改回 false 也写入并校验通过', () async {
      writeSettings({'fullscreen': false, 'landscape': true});

      final result = await run(patch: patchOf(), landscape: false);

      expect(result.wrote, isTrue);
      expect(result.verified, isTrue);
      expect(result.changedKeys, ['landscape']);
      expect(result.writtenValues['landscape'], isFalse);
      expect(readSettings()['landscape'], false);
    });

    test('overrideEnabled=false（关掉设置覆写）时 landscape 仍写入，其它覆盖项不写', () async {
      writeSettings({
        'fullscreen': false,
        'landscape': true,
        'uiscale': 100,
        'fpscap': 240,
        'hints': true,
      });

      final result = await run(
        patch: patchOf(uiScale: 130, fpsCap: 60, hints: false),
        overrideEnabled: false,
        landscape: false,
      );

      expect(result.wrote, isTrue);
      expect(result.changedKeys, ['landscape'], reason: '横竖屏同步与覆写开关解耦');
      expect(result.writtenValues['landscape'], isFalse);
      final onDisk = readSettings();
      expect(onDisk['landscape'], false);
      expect(onDisk['uiscale'], 100, reason: '没开覆写，patch 一项都不能落盘');
      expect(onDisk['fpscap'], 240);
      expect(onDisk['hints'], true);
    });

    test('文件读不出来：跳过 landscape 写入、不崩、一个字节都不动', () async {
      final broken = Uint8List.fromList([
        0, 0, 0, 1, // 条目数 = 1
        0, 3, 0x6d, 0x6f, 0x64, // 键长 3 + "mod"
        9, // 不认识的类型
      ]);
      File(path).writeAsBytesSync(broken);

      final result = await run(patch: patchOf(), landscape: true);

      expect(result.readable, isFalse);
      expect(result.wrote, isFalse);
      expect(result.changedKeys, isEmpty);
      expect(result.writtenValues, isEmpty);
      expect(result.summary, contains('未写入'));
      expect(File(path).readAsBytesSync(), broken);
    });

    test('writtenValues 只含本次写入的 landscape，起进程后复核可用', () async {
      writeSettings({'fullscreen': false, 'landscape': false});

      final result = await run(patch: patchOf(), landscape: true);

      expect(result.changedKeys, ['landscape']);
      expect(result.writtenValues, {'landscape': true});
      expect(
        settingsOverrideKeysLostAfterStart(result, path),
        isEmpty,
        reason: '刚写完，landscape 还在盘上',
      );
    });

    test('landscape 为 null（桌面）时不碰 settings.bin 的 landscape 键', () async {
      writeSettings({'fullscreen': false, 'landscape': true});
      final before = File(path).readAsBytesSync();

      final result = await run(patch: patchOf());

      expect(result.wrote, isFalse);
      expect(result.changedKeys, isEmpty);
      expect(File(path).readAsBytesSync(), before);
    });
  });

  group('写入后校验', () {
    test('写后被别的写者改回：重读+重写一次后校验通过', () async {
      final base = {'uiscale': 100, 'fpscap': 240, 'save-0-name': '我的存档'};
      writeSettings(base);
      var clobbered = false;

      final result = await run(
        patch: patchOf(uiScale: 130),
        debugAfterWrite: () {
          if (clobbered) return;
          clobbered = true;
          writeSettings(base); // 模拟 Steam 云 / 游戏进程把文件写回去
        },
      );

      expect(result.wrote, isTrue);
      expect(result.writeAttempts, 2, reason: '校验不一致要重试一次');
      expect(result.verified, isTrue);
      expect(readSettings()['uiscale'], 130);
    });

    test('写后一直被改回：不抛异常，返回校验失败的键（调用方据此提示用户）', () async {
      final base = {'uiscale': 100, 'fpscap': 240};
      writeSettings(base);

      final result = await run(
        patch: patchOf(uiScale: 130),
        debugAfterWrite: () => writeSettings(base),
      );

      expect(result.writeAttempts, 2, reason: '最多重试一次，不反复重写');
      expect(result.verified, isFalse);
      expect(result.verifyFailedKeys, contains('uiscale'));
      expect(result.summary, contains('校验'));
    });

    test('整份校验通过：binary / float / int64 等其它键原样保留', () async {
      final binary = Uint8List.fromList(
        List<int>.generate(64, (i) => i * 3 % 251),
      );
      final bigLong = 1792836747425; // lastplayedfork 这类 int64（超过 int32）
      writeSettings({
        'uiscale': 100,
        'serpulo-s-170-info': binary,
        'nh-gravity-trap-alpha': 0.25,
        'lastplayedfork': bigLong,
        'save-0-name': '我的存档',
        'locale': 'zh_CN',
      });

      final result = await run(patch: patchOf(uiScale: 130));

      expect(result.verified, isTrue);
      expect(result.fidelityDiffKeys, isEmpty);
      final onDisk = readSettings();
      expect(onDisk['uiscale'], 130);
      expect(onDisk['nh-gravity-trap-alpha'], 0.25);
      expect(onDisk['lastplayedfork'], bigLong, reason: 'int64 值不能被截断');
      expect(onDisk['serpulo-s-170-info'], isA<Uint8List>());
      expect(
        (onDisk['serpulo-s-170-info'] as Uint8List).toList(),
        binary.toList(),
        reason: 'binary 值逐字节保留',
      );
      expect(onDisk['save-0-name'], '我的存档');
      expect(onDisk['locale'], 'zh_CN');
    });
    test('起进程后复核：文件被外部写回时能报出丢失的键', () async {
      writeSettings({'uiscale': 100, 'fullscreen': false});
      final result = await run(patch: patchOf(uiScale: 130));
      expect(result.wrote, isTrue);
      expect(
        settingsOverrideKeysLostAfterStart(result, path),
        isEmpty,
        reason: '刚写完，覆写值还在盘上',
      );

      // 模拟 Steam 云在游戏启动时把旧 settings.bin 下回来
      writeSettings({'uiscale': 100, 'fullscreen': false});
      expect(settingsOverrideKeysLostAfterStart(result, path), ['uiscale']);
    });
  });

  group('写盘失败', () {
    test('目标位置不可写：不抛异常，返回 writeError（游戏照常启动）', () async {
      // 目录占住 settings.bin 这个位置：读不到文件 → 新建时改名会失败
      final blocked = '${dir.path}/settings.bin';
      Directory(blocked).createSync(recursive: true);

      final result = await applyLaunchSettingsOverride(
        settingPath: blocked,
        supportsOverride: true,
        overrideEnabled: true,
        settingsPatch: patchOf(uiScale: 130),
        fullscreen: true,
        landscape: null,
        identityName: null,
        identityColor: null,
        forceBackgroundPauseOff: false,
        readRetryDelay: const Duration(milliseconds: 20),
      );

      expect(result.writeError, isNotNull, reason: '写不进去要把原因带回来，而不是抛异常');
      expect(result.wrote, isFalse);
      expect(result.summary, contains('写入失败'));
    });
  });

  group('任务侧结果分类（不用写入 ≠ 校验失败）', () {
    LaunchSettingsOverrideResult resultOf({
      bool supported = true,
      bool readable = true,
      String? unreadableReason,
      bool wrote = false,
      bool verified = false,
      String? writeError,
      List<String> verifyFailedKeys = const [],
      int writeAttempts = 0,
    }) => LaunchSettingsOverrideResult(
      supported: supported,
      overrideEnabled: true,
      readable: readable,
      unreadableReason: unreadableReason,
      wrote: wrote,
      verified: verified,
      writeAttempts: writeAttempts,
      writeError: writeError,
      verifyFailedKeys: verifyFailedKeys,
    );

    test('无需写入（wrote=false 且 verified=false）不是校验失败', () {
      final result = resultOf();
      // 旧任务侧分支只看 !verified，会把每次正常启动都误报成校验不一致
      expect(!result.verified, isTrue, reason: '旧分支条件确实会命中');
      expect(
        launchSettingsOverrideIssue(result, requested: true),
        LaunchSettingsOverrideIssue.none,
      );
      expect(
        launchSettingsOverrideIssue(result, requested: false),
        LaunchSettingsOverrideIssue.none,
      );
    });

    test('真的写了但校验不一致（重试后仍失败）才归为 verifyMismatch', () {
      final result = resultOf(
        wrote: true,
        verified: false,
        writeAttempts: 2,
        verifyFailedKeys: ['uiscale'],
      );
      expect(
        launchSettingsOverrideIssue(result, requested: true),
        LaunchSettingsOverrideIssue.verifyMismatch,
      );
    });

    test('写了且校验通过算正常', () {
      final result = resultOf(wrote: true, verified: true, writeAttempts: 1);
      expect(
        launchSettingsOverrideIssue(result, requested: true),
        LaunchSettingsOverrideIssue.none,
      );
    });

    test('读不出来 / 写盘失败 / 版本不支持（且用户开了覆写）各自归类', () {
      expect(
        launchSettingsOverrideIssue(
          resultOf(readable: false, unreadableReason: 'FormatException: x'),
          requested: true,
        ),
        LaunchSettingsOverrideIssue.unreadable,
      );
      expect(
        launchSettingsOverrideIssue(
          resultOf(writeError: 'FileSystemException: x'),
          requested: true,
        ),
        LaunchSettingsOverrideIssue.writeFailed,
      );
      expect(
        launchSettingsOverrideIssue(
          resultOf(supported: false),
          requested: true,
        ),
        LaunchSettingsOverrideIssue.unsupported,
      );
      expect(
        launchSettingsOverrideIssue(
          resultOf(supported: false),
          requested: false,
        ),
        LaunchSettingsOverrideIssue.none,
        reason: '没开覆写时版本不支持不该打扰用户',
      );
    });

    test('读失败原因进通知前脱敏：不带路径与 Windows 用户名', () {
      const raw =
          "FileSystemException: Cannot open file, path = "
          "'C:\\Users\\ASUS\\Desktop\\copper\\settings.bin' "
          '(OS Error: 另一个程序正在使用此文件, errno = 32)';
      final hint = settingsReadFailureHint(raw);
      expect(hint, '文件读不了（可能被其它程序占用）');
      expect(hint, isNot(contains('Users')));
      expect(hint, isNot(contains('ASUS')));
      expect(hint, isNot(contains('settings.bin')));
      expect(
        settingsReadFailureHint('FormatException: SettingsBin: file too short'),
        '内容格式不认识',
      );
      expect(settingsReadFailureHint(null), '未知原因');
    });

    test('真实链路：盘上已一致 → 不写盘且归类正常；写后被改回 → 才归为校验失败', () async {
      writeSettings({'uiscale': 100, 'fullscreen': false});
      final consistent = await run(patch: patchOf(uiScale: 100));
      expect(consistent.wrote, isFalse);
      expect(
        launchSettingsOverrideIssue(consistent, requested: true),
        LaunchSettingsOverrideIssue.none,
      );

      final base = {'uiscale': 100, 'fullscreen': false};
      final clobbered = await run(
        patch: patchOf(uiScale: 130),
        debugAfterWrite: () => writeSettings(base),
      );
      expect(clobbered.wrote, isTrue);
      expect(clobbered.verified, isFalse);
      expect(
        launchSettingsOverrideIssue(clobbered, requested: true),
        LaunchSettingsOverrideIssue.verifyMismatch,
      );
    });
  });
}
