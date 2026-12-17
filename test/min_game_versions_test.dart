import 'dart:io';

import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// 与 remote/mmgvm.hjson 同源的合法内容
const validContent = '''
update_time: 2026-09-11
rules: [
    { min: 97, max: 105, mod: 97, java: 97 }
    { min: 105, max: 136, mod: 105, java: 105 }
    { min: 136, max: 147, mod: 136, java: 136 }
    { min: 147, max: 154.2, mod: 136, java: 147 }
    { min: 154.2, mod: 136, java: 154 }
]
''';

void main() {
  group('parse', () {
    test('合法内容解析出规则', () {
      final parsed = ModVersionGate.parse(validContent);
      expect(parsed, isNotNull);
      expect(parsed!.mod.resultOf(160), 136);
      expect(parsed.java.resultOf(160), 154);
    });

    test('区间边界：左闭右开', () {
      final parsed = ModVersionGate.parse(validContent)!;
      expect(parsed.mod.resultOf(105), 105, reason: '区间下限含');
      expect(parsed.mod.resultOf(135.9), 105);
      expect(parsed.mod.resultOf(136), 136, reason: '上一条的上限不含');
      expect(parsed.java.resultOf(147), 147);
      expect(parsed.java.resultOf(154.1), 147, reason: 'v154.1 仍是 147');
      expect(parsed.java.resultOf(154.2), 154, reason: 'v154.2 起 154');
    });

    test('低于最低区间：回退默认值 0（那个年代尚无版本校验）', () {
      final parsed = ModVersionGate.parse(validContent)!;
      expect(parsed.mod.resultOf(88), 0);
    });

    test('内容缺失 / 非法 / 规则不合法：返回 null', () {
      expect(ModVersionGate.parse(null), isNull);
      expect(ModVersionGate.parse(''), isNull);
      expect(ModVersionGate.parse('不是 hjson {{{'), isNull);
      expect(
        ModVersionGate.parse('update_time: 2026-09-11'),
        isNull,
        reason: '没有 rules',
      );
      expect(ModVersionGate.parse('rules: []'), isNull, reason: '空规则');
      expect(
        ModVersionGate.parse('rules: [ { min: 136, max: 147, java: 147 } ]'),
        isNull,
        reason: '缺 mod 字段',
      );
      expect(
        ModVersionGate.parse(
          'rules: [ { min: 147, max: 136, mod: 136, java: 147 } ]',
        ),
        isNull,
        reason: 'min >= max',
      );
    });

    test('仓库里的 remote/mmgvm.hjson 能解析且与考古记录一致', () async {
      final content = await File('remote/mmgvm.hjson').readAsString();
      final parsed = ModVersionGate.parse(content);
      expect(parsed, isNotNull);
      expect(parsed!.mod.resultOf(136), 136);
      expect(parsed.mod.resultOf(160), 136);
      expect(parsed.java.resultOf(147), 147);
      expect(parsed.java.resultOf(154.2), 154);
    });
  });

  group('applyRemote', () {
    test('应用合法内容后语义生效', () {
      final mmgvm = ModVersionGate.instance;
      mmgvm.applyRemote(validContent);

      expect(mmgvm.mod.resultOf(136), 136);
      expect(mmgvm.java.resultOf(154.2), 154);
    });

    test('非法内容保持现状', () {
      final mmgvm = ModVersionGate.instance;
      mmgvm.applyRemote(validContent);
      final before = mmgvm.java.resultOf(160);

      mmgvm.applyRemote(null);
      expect(mmgvm.java.resultOf(160), before, reason: 'null 不改变现状');

      mmgvm.applyRemote('垃圾内容 {{{');
      expect(mmgvm.java.resultOf(160), before, reason: '解析失败不改变现状');
    });
  });
}
