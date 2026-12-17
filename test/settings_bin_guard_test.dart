import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// settings.bin 的写回闸门：**读不出来就不许整份写回**
///
/// 背景（见 `pitfalls.md`）：解不开时 `fromFile` 给的是空实例，谁拿它写回去就会把
/// 玩家的键位与存档标题（游戏记在 `save-<文件名>-name`）全清掉
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('settings_guard');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// 一份我们解不动的文件：条目里给个不认识的类型字节 9
  Uint8List brokenBytes() => Uint8List.fromList([
    0, 0, 0, 1, // 条目数 = 1
    0, 3, 0x6d, 0x6f, 0x64, // 键长 3 + "mod"
    9, // 不认识的类型
  ]);

  test('文件在但解不开：readable=false，save / saveTo 都拒绝写', () {
    final path = p.join(dir.path, 'settings.bin');
    final broken = brokenBytes();
    File(path).writeAsBytesSync(broken);

    final settings = MindustrySettings.fromFile(path);
    expect(settings.readable, isFalse);
    expect(settings.data, isEmpty);
    expect(() => settings.save(), throwsStateError);
    expect(() => settings.saveTo(path), throwsStateError);
    expect(File(path).readAsBytesSync(), broken, reason: '拒绝写 ⇒ 文件一个字节都不该变');
  });

  test('4 字节全零（游戏侧拒读的损坏形态）：readable=false，一个字节都不写', () {
    final path = p.join(dir.path, 'settings.bin');
    final zeroBytes = Uint8List(4);
    File(path).writeAsBytesSync(zeroBytes);

    final settings = MindustrySettings.fromFile(path);
    expect(settings.readable, isFalse);
    expect(settings.readError, isNotNull);
    expect(() => settings.save(), throwsStateError);
    expect(
      File(path).readAsBytesSync(),
      zeroBytes,
      reason: '这种文件游戏会拒读并回退 settings_backup.bin，我们不能拿空实例整份重写',
    );
  });

  test('条目读完有多余尾部字节（游戏侧也拒读）：readable=false，一个字节都不写', () {
    final path = p.join(dir.path, 'settings.bin');
    // 先造一份合法文件，再在末尾加垃圾字节
    MindustrySettings.fromFile(path)['uiscale'] = 120;
    MindustrySettings.fromFile(path).save();
    final valid = File(path).readAsBytesSync();
    final corrupted = Uint8List(valid.length + 3)
      ..setAll(0, valid)
      ..[valid.length] = 0x7f;
    File(path).writeAsBytesSync(corrupted);

    final settings = MindustrySettings.fromFile(path);
    expect(settings.readable, isFalse);
    expect(settings.readError, isNotNull);
    expect(() => settings.save(), throwsStateError);
    expect(File(path).readAsBytesSync(), corrupted, reason: '读不出来就不许写回');
  });

  test('文件不存在（新版本第一次启动）：可写，空实例是正常的', () {
    final path = p.join(dir.path, 'settings.bin');
    final settings = MindustrySettings.fromFile(path);
    expect(settings.readable, isTrue);

    settings['uiscale'] = 120;
    settings.save();
    expect(File(path).existsSync(), isTrue);
    expect(MindustrySettings.fromFile(path)['uiscale'], 120);
  });

  test('正常文件：改一个键再写回，别的键原样保留', () {
    final path = p.join(dir.path, 'settings.bin');
    final settings = MindustrySettings.fromFile(path);
    settings['uiscale'] = 100;
    settings['save-0-name'] = '我的存档';
    settings.save();

    final again = MindustrySettings.fromFile(path);
    again['uiscale'] = 150;
    again.save();

    final landed = MindustrySettings.fromFile(path);
    expect(landed['uiscale'], 150);
    expect(landed['save-0-name'], '我的存档', reason: '别的键不能被顺手丢掉');
  });

  test('写回前留底：`settings.bin.copper-backup` 存的是写之前那份', () {
    final path = p.join(dir.path, 'settings.bin');
    final first = MindustrySettings.fromFile(path);
    first['uiscale'] = 100;
    first['save-0-name'] = '我的存档';
    first.save();
    final beforeBytes = File(path).readAsBytesSync();

    final again = MindustrySettings.fromFile(path);
    again['uiscale'] = 150;
    again.save();

    final backup = File('$path.copper-backup');
    expect(backup.existsSync(), isTrue);
    expect(backup.readAsBytesSync(), beforeBytes, reason: '留底 = 写之前那份');
    expect(MindustrySettings.fromFile(backup.path)['uiscale'], 100);
    expect(MindustrySettings.fromFile(path)['uiscale'], 150);
  });

  test('写盘走临时文件替换：写完不留临时文件，内容完整', () async {
    final path = p.join(dir.path, 'settings.bin');
    final first = MindustrySettings.fromFile(path);
    first['uiscale'] = 100;
    first['save-0-name'] = '我的存档';
    first.save();

    final again = MindustrySettings.fromFile(path);
    again['uiscale'] = 150;
    await again.saveAsync();

    final leftovers = dir
        .listSync()
        .map((entity) => p.basename(entity.path))
        .where((name) => name.contains('.tmp'))
        .toList();
    expect(leftovers, isEmpty, reason: '临时文件用完要清掉，不能留在数据目录里');

    final landed = MindustrySettings.fromFile(path);
    expect(landed.readable, isTrue);
    expect(landed['uiscale'], 150);
    expect(landed['save-0-name'], '我的存档');
  });

  test('同进程两个写者并发写同一路径：临时文件不互踩，结果可读', () async {
    final path = p.join(dir.path, 'settings.bin');
    final seed = MindustrySettings.fromFile(path);
    seed['uiscale'] = 100;
    seed.save();

    final first = MindustrySettings.fromFile(path);
    first['uiscale'] = 100;
    first['save-0-name'] = '写者一';
    final second = MindustrySettings.fromFile(path);
    second['uiscale'] = 200;
    second['save-0-name'] = '写者二';

    await Future.wait([first.saveAsync(), second.saveAsync()]);

    final landed = MindustrySettings.fromFile(path);
    expect(landed.readable, isTrue, reason: '两个临时文件不能互相覆盖出半截文件');
    expect([100, 200], contains(landed['uiscale']));
    expect(landed['save-0-name'], isNotNull);
    final leftovers = dir
        .listSync()
        .map((entity) => p.basename(entity.path))
        .where((name) => name.endsWith('.tmp'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('写盘前清掉旧临时文件，但不动别的写者正在写的（新的）临时文件', () {
    final path = p.join(dir.path, 'settings.bin');
    final seed = MindustrySettings.fromFile(path);
    seed['uiscale'] = 100;
    seed.save();

    final stale = File('$path.$pid.900.tmp')
      ..writeAsStringSync('crash-leftover');
    stale.setLastModifiedSync(
      DateTime.now().subtract(const Duration(hours: 1)),
    );
    final fresh = File('$path.$pid.901.tmp')..writeAsStringSync('另一个写者的半成品');

    final settings = MindustrySettings.fromFile(path);
    settings['uiscale'] = 150;
    settings.save();

    expect(stale.existsSync(), isFalse, reason: '崩溃留下的旧临时文件要清掉');
    expect(fresh.existsSync(), isTrue, reason: '刚创建的可能正在被另一个写者使用，不能删');
    expect(MindustrySettings.fromFile(path)['uiscale'], 150);
  });
}
