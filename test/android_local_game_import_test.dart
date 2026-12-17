import 'dart:io';

import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('parseMindustryVersionTag 解析常见 Android APK 与日志版本格式', () {
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('8-official-154.3'),
      'v154.3',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('7-official-146'),
      'v146',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('release build 146.1'),
      'v146.1',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('v146'),
      'v146',
    );
    expect(
      AndroidLocalGameImport.parseMindustryVersionTag('146.1'),
      'v146.1',
    );
    expect(AndroidLocalGameImport.parseMindustryVersionTag('unknown'), isNull);
    expect(AndroidLocalGameImport.parseMindustryVersionTag(''), isNull);
  });

  test('resolveVersionTag 优先使用 APK versionName，缺失时回落崩溃日志 Version 行', () async {
    final temp = await Directory.systemTemp.createTemp('android_local_import_');
    addTearDown(() => temp.delete(recursive: true));

    final crashes = Directory(p.join(temp.path, 'crashes'));
    await crashes.create(recursive: true);
    await File(
      p.join(crashes.path, 'crash_1.txt'),
    ).writeAsString('Mindustry has crashed.\nVersion: release build 146.1\n');

    expect(
      AndroidLocalGameImport.resolveVersionTag(
        installed: const AndroidInstalledMindustry(
          packageName: 'io.anuke.mindustry',
          dataDir: '/storage/emulated/0/Android/data/io.anuke.mindustry/files',
          versionName: '8-official-154.3',
        ),
        sourceDataPath: temp.path,
      ),
      'v154.3',
    );

    expect(
      AndroidLocalGameImport.resolveVersionTag(
        installed: null,
        sourceDataPath: temp.path,
      ),
      'v146.1',
    );
  });
}
