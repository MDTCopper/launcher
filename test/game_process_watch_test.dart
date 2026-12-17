import 'dart:io';

import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:flutter_test/flutter_test.dart';

/// 自更新重启后的进程工具：解析（纯函数）与真实进程的存活 / 结束
void main() {
  test('parsePidLines：一行一个 PID，脏行跳过', () {
    expect(GameProcessWatch.parsePidLines('123\r\n456\n\nabc\n'), [123, 456]);
    expect(GameProcessWatch.parsePidLines(''), isEmpty);
  });

  test('parsePsCommandLines：命令行里带标记的那行才算', () {
    const output = '''
    1 /sbin/init
    200 java -Dbecopy=/home/u/mindustry-Build 27898-x.jar -jar /tmp/client-be-28063.jar
    201 java -jar /tmp/other.jar
    ''';
    expect(
      GameProcessWatch.parsePsCommandLines(
        output,
        'mindustry-build 27898-x.jar',
      ),
      200,
    );
    expect(GameProcessWatch.parsePsCommandLines(output, 'nope'), isNull);
    expect(GameProcessWatch.parsePsCommandLines('', 'x'), isNull);
  });

  test('isAlive / kill：起一个进程能认到，结束之后认不到', () async {
    final Process process;
    if (Platform.isWindows) {
      // ping 要跑一阵，拿它当「还活着的进程」
      process = await Process.start('cmd', [
        '/c',
        'ping',
        '-n',
        '30',
        '127.0.0.1',
      ]);
    } else {
      process = await Process.start('sleep', ['30']);
    }

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(GameProcessWatch.isAlive(process.pid), isTrue);

    expect(GameProcessWatch.kill(process.pid), isTrue);
    await process.exitCode.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(GameProcessWatch.isAlive(process.pid), isFalse);
  });
}
