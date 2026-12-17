// settings.bin 编解码的保真用例：改回写盘时要保住游戏原来存的值与类型
//
// 游戏侧读取（arc `Settings.loadValues`）按类型字节取值：int32 = Integer、
// long = Long、float = Float、string = UTF、binary = byte[]；类型错了游戏会读错 / 抛错，
// 值被截断则是静默数据损坏（如 `lastplayedfork` 的毫秒时间戳）。
import 'dart:convert';
import 'dart:typed_data';

import 'package:copper_launcher/util/io/mindustry_save_file/settings_bin_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('值类型保真', () {
    test('int64 值按 long 写回，值不被截断', () {
      const bigLong = 1792836747425; // 超过 int32，真实文件 lastplayedfork 里的值
      final encoded = SettingsBinCodec.encode({'lastplayedfork': bigLong});

      final types = _rawTypes(encoded);
      expect(types['lastplayedfork'], 2, reason: '超过 int32 的整型必须按 long 写');

      final decoded = SettingsBinCodec.decode(encoded);
      expect(decoded['lastplayedfork'], bigLong);
    });

    test('颜色这类无符号 int32 值仍按 int 写回（游戏按 Integer 读）', () {
      const color = 4288743679; // 0xFF7C00FF，Java int 的负数形态在 Dart 里是无符号正数
      final encoded = SettingsBinCodec.encode({
        'color-0': color,
        'uiscale': 130,
      });

      final types = _rawTypes(encoded);
      expect(types['color-0'], 1, reason: 'int32 区间必须保持 int 类型，不能变成 long');
      expect(types['uiscale'], 1);

      final decoded = SettingsBinCodec.decode(encoded);
      expect(decoded['color-0'], color);
      expect(decoded['uiscale'], 130);
    });

    test('bool / float / string / binary 往返内容不变', () {
      final binary = Uint8List.fromList(
        List<int>.generate(256, (i) => 255 - i),
      );
      final data = <String, dynamic>{
        'vsync': true,
        'musicvol': 0,
        'maxzoomingamemultiplier': 1.5,
        'locale': 'zh_CN',
        'save-0-name': '我的存档',
        'serpulo-campaign-stats': binary,
        'empty-blob': Uint8List(0),
      };
      final decoded = SettingsBinCodec.decode(SettingsBinCodec.encode(data));

      expect(decoded['vsync'], true);
      expect(decoded['musicvol'], 0);
      expect(decoded['maxzoomingamemultiplier'], 1.5);
      expect(decoded['locale'], 'zh_CN');
      expect(decoded['save-0-name'], '我的存档');
      expect(
        (decoded['serpulo-campaign-stats'] as Uint8List).toList(),
        binary.toList(),
      );
      expect((decoded['empty-blob'] as Uint8List), isEmpty);
    });

    test('Java modified UTF-8 的键与值（中文 / 代理对）能往返', () {
      // 键理论上都是 ASCII，值里可能出现玩家起的任意名字
      final data = <String, dynamic>{
        'name': '玩家 𝓬𝓸𝓸𝓹𝓮𝓻 🚀',
        'save-0-name': '',
      };
      final decoded = SettingsBinCodec.decode(SettingsBinCodec.encode(data));
      expect(decoded['name'], data['name']);
      expect(decoded['save-0-name'], '');
    });
  });

  group('损坏文件拒绝（对齐游戏侧 Settings.loadValues）', () {
    test('4 字节全零（条目数 0）：拒读，不能当空设置继续写回', () {
      expect(
        () => SettingsBinCodec.decode(Uint8List(4)),
        throwsA(isA<FormatException>()),
        reason: '游戏侧拒绝 amount<=0（损坏常见表现就是一串 0）',
      );
    });

    test('条目数解析成负数（0xFFFFFFFF）：同样拒读', () {
      final bytes = Uint8List.fromList([0xFF, 0xFF, 0xFF, 0xFF]);
      expect(
        () => SettingsBinCodec.decode(bytes),
        throwsA(isA<FormatException>()),
      );
    });

    test('条目读完还有尾部多余字节：拒读（trailing data）', () {
      final valid = SettingsBinCodec.encode({'uiscale': 100});
      final trailing = Uint8List(valid.length + 3)
        ..setAll(0, valid)
        ..[valid.length] = 0x7f;
      expect(
        () => SettingsBinCodec.decode(trailing),
        throwsA(isA<FormatException>()),
        reason: '游戏侧读到末尾还有数据也会拒读并回退 backup',
      );
    });

    test('4 字节以内（连头都不够）：拒读', () {
      expect(
        () => SettingsBinCodec.decode(Uint8List.fromList([0, 0, 1])),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => SettingsBinCodec.decode(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });

    test('合法文件不受影响', () {
      final decoded = SettingsBinCodec.decode(
        SettingsBinCodec.encode({'uiscale': 100, 'vsync': true}),
      );
      expect(decoded['uiscale'], 100);
      expect(decoded['vsync'], true);
    });
  });
}

/// 极简读取器：只取每个键的「值类型字节」，用来断言编码类型
Map<String, int> _rawTypes(Uint8List bytes) {
  var position = 0;
  int byte() => bytes[position++];
  int int32() {
    final value = (byte() << 24) | (byte() << 16) | (byte() << 8) | byte();
    return value;
  }

  String utf() {
    final length = (byte() << 8) | byte();
    final raw = bytes.sublist(position, position + length);
    position += length;
    return utf8.decode(raw, allowMalformed: true);
  }

  final count = int32();
  final types = <String, int>{};
  for (var index = 0; index < count; index++) {
    final key = utf();
    final type = byte();
    types[key] = type;
    switch (type) {
      case 0:
        byte();
      case 1:
        int32();
      case 2:
        int32();
        int32();
      case 3:
        position += 4;
      case 4:
        utf();
      case 5:
        final length = int32();
        position += length;
      default:
        throw FormatException('未知类型 $type');
    }
  }
  expect(position, bytes.length, reason: '整个文件应恰好读完');
  return types;
}
