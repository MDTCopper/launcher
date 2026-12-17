import 'dart:io';

import 'package:copper_launcher/util/cgroup_memory.dart';
import 'package:flutter_test/flutter_test.dart';

/// cgroup 限额：`/proc/meminfo` 报的是宿主内核的内存，读出来的值要按限额收口才不会偏大
/// （Linux 容器 / WSL2 / Android 的 app cgroup 都是这种环境）
void main() {
  group('parseLimit', () {
    test('v2 的正常限额', () {
      expect(CgroupMemory.parseLimit('1073741824\n'), 1073741824);
      expect(CgroupMemory.parseLimit(' 2147483648 '), 2147483648);
    });

    test('v2 的 `max` 与 v1 的天文数字都算没有限额', () {
      expect(CgroupMemory.parseLimit('max'), isNull);
      expect(CgroupMemory.parseLimit(' max\n'), isNull);
      expect(CgroupMemory.parseLimit('9223372036854771712'), isNull);
      expect(CgroupMemory.parseLimit('${1 << 62}'), isNull);
    });

    test('空 / 0 / 负数 / 非数字都当没有限额', () {
      for (final content in ['', '   ', '0', '-1', 'abc', 'maxx', '1e9']) {
        expect(
          CgroupMemory.parseLimit(content),
          isNull,
          reason: 'content=[$content]',
        );
      }
    });

    test('阈值边界：刚好小于阈值的算限额', () {
      expect(CgroupMemory.parseLimit('${(1 << 62) - 1}'), (1 << 62) - 1);
    });
  });

  test('读不到限额就原样返回（Windows / macOS 没有 cgroup）', () {
    if (!Platform.isWindows && !Platform.isMacOS) return;
    const bytes = 16 * 1024 * 1024 * 1024;
    expect(CgroupMemory.limitBytes(), isNull);
    expect(CgroupMemory.cap(bytes), bytes);
  });
}
