import 'dart:typed_data';

import 'package:copper_launcher/domain/desktop_shortcut.dart';
import 'package:flutter_test/flutter_test.dart';

/// 最小 PNG：8 字节签名 + 一个 IHDR chunk（宽高按大端写，够 [_pngSize] 读）
Uint8List _minimalPng(int width, int height) {
  final bytes = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final ihdr = ByteData(25);
  ihdr.setUint32(0, 13); // chunk 数据长度
  ihdr.setUint8(4, 0x49); // 'I'
  ihdr.setUint8(5, 0x48); // 'H'
  ihdr.setUint8(6, 0x44); // 'D'
  ihdr.setUint8(7, 0x52); // 'R'
  ihdr.setUint32(8, width);
  ihdr.setUint32(12, height);
  ihdr.setUint8(16, 8); // 位深
  ihdr.setUint8(17, 6); // RGBA
  bytes.add(ihdr.buffer.asUint8List());
  return bytes.toBytes();
}

void main() {
  group('shortcutFileName', () {
    test('Windows 非法字符替换成下划线', () {
      expect(
        shortcutFileName(r'v146\a/b:c*d?e"f<g>h|i'),
        'v146_a_b_c_d_e_f_g_h_i.lnk',
      );
    });

    test('中文 tag 原样保留', () {
      expect(shortcutFileName('我的 v146 版本'), '我的 v146 版本.lnk');
    });

    test('空串 / 全非法字符回退 Mindustry', () {
      expect(shortcutFileName(''), 'Mindustry.lnk');
      expect(shortcutFileName('   '), 'Mindustry.lnk');
      expect(shortcutFileName('...'), 'Mindustry.lnk');
    });

    test('去掉首尾空格与点', () {
      expect(shortcutFileName(' v146. '), 'v146.lnk');
      expect(shortcutFileName('...v146...'), 'v146.lnk');
    });

    test('标签中间的点和空格保留', () {
      expect(shortcutFileName('v146.7 Steam'), 'v146.7 Steam.lnk');
    });
  });

  group('wrapPngAsIco', () {
    test('ICO 头与目录项字段正确，PNG 原样跟在偏移 22 后', () {
      final png = _minimalPng(300, 200);
      final ico = wrapPngAsIco(png);
      final data = ByteData.sublistView(ico);

      expect(data.getUint16(0, Endian.little), 0); // 保留
      expect(data.getUint16(2, Endian.little), 1); // 类型：图标
      expect(data.getUint16(4, Endian.little), 1); // 数量
      expect(data.getUint8(6), 0); // 宽 300 → 记 0（256）
      expect(data.getUint8(7), 200); // 高 200 → 记 200
      expect(data.getUint8(8), 0); // 调色板
      expect(data.getUint8(9), 0); // 保留
      expect(data.getUint16(10, Endian.little), 1); // planes
      expect(data.getUint16(12, Endian.little), 32); // bitCount
      expect(data.getUint32(14, Endian.little), png.length); // PNG 长度
      expect(data.getUint32(18, Endian.little), 22); // PNG 偏移
      expect(ico.length, 22 + png.length);
      expect(ico.sublist(22), png);
    });

    test('读 IHDR 得到小尺寸宽高', () {
      final ico = wrapPngAsIco(_minimalPng(32, 16));
      expect(ico[6], 32);
      expect(ico[7], 16);
    });

    test('读不出 IHDR 时宽高按 256 记 0', () {
      final ico = wrapPngAsIco(Uint8List.fromList([1, 2, 3]));
      expect(ico[6], 0);
      expect(ico[7], 0);
      expect(ico.length, 25);
      expect(ico.sublist(22), [1, 2, 3]);
    });
  });

  group('buildCreateShortcutScript', () {
    test('含空格与单引号的路径被正确转义', () {
      final script = buildCreateShortcutScript(
        shortcutPath: r"C:\Users\A B\it's.lnk",
        targetPath: r"C:\Program Files\Copper Launcher\copper_launcher.exe",
        arguments: '--launch-version 123e4567-e89b-12d3-a456-426614174000',
        workingDirectory: r"C:\Program Files\Copper Launcher",
        description: "Bob's v146",
        iconPath: r"C:\Data\shortcut_icons\it's.ico",
      );

      expect(script, contains(r"CreateShortcut('C:\Users\A B\it''s.lnk')"));
      expect(
        script,
        contains(
          r"$shortcut.TargetPath = 'C:\Program Files\Copper Launcher\copper_launcher.exe'",
        ),
      );
      expect(
        script,
        contains(
          r"$shortcut.Arguments = '--launch-version 123e4567-e89b-12d3-a456-426614174000'",
        ),
      );
      expect(
        script,
        contains(
          r"$shortcut.WorkingDirectory = 'C:\Program Files\Copper Launcher'",
        ),
      );
      expect(script, contains(r"$shortcut.Description = 'Bob''s v146'"));
      expect(
        script,
        contains(
          r"$shortcut.IconLocation = 'C:\Data\shortcut_icons\it''s.ico,0'",
        ),
      );
      expect(script, contains(r'$shortcut.Save()'));
      // 单引号没有被裸写进脚本（会截断字符串）
      expect(script, isNot(contains("Bob's v146")));
    });

    test('没有图标时不写 IconLocation（回退 exe 图标）', () {
      final script = buildCreateShortcutScript(
        shortcutPath: r'C:\Users\A\Desktop\v146.lnk',
        targetPath: r'C:\Copper\copper_launcher.exe',
        arguments: '--launch-version 1',
        workingDirectory: r'C:\Copper',
        iconPath: null,
      );
      expect(script, isNot(contains('IconLocation')));
    });
  });

  group('buildResizeIconScript', () {
    test('源 / 目标路径的引号被正确转义', () {
      final script = buildResizeIconScript(
        sourcePath: r"C:\Users\A B\it's.png",
        targetPath: r"C:\Temp\it's.png",
      );
      expect(script, contains(r"FromFile('C:\Users\A B\it''s.png')"));
      expect(script, contains(r"Save('C:\Temp\it''s.png'"));
      expect(script, contains('256, 256'));
    });
  });
}
