import 'dart:io';

import 'package:copper_launcher/util/share_out.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 「分享出去」这条路的 Dart 半：给面板的参数、以及不该弹面板的几种情形
void main() {
  late Directory temp;
  late String jarPath;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('share_out_test');
    jarPath = p.join(temp.path, 'test-mod.jar');
    File(jarPath).writeAsStringSync('jar');
  });

  tearDown(() => temp.deleteSync(recursive: true));

  test('面板参数带上这些文件与标题', () {
    final params = ShareOut.buildShareParams(
      [jarPath],
      title: '分享模组',
      text: '介绍',
    );

    expect(params.files!.map((file) => file.path), [jarPath]);
    expect(params.title, '分享模组');
    expect(params.text, '介绍');
  });

  test('已经不存在的路径先滤掉，不往面板里塞点不动的文件', () {
    final missing = p.join(temp.path, 'gone.jar');

    expect(ShareOut.existingFiles([jarPath, missing]), [jarPath]);
  });

  test('一份文件都没有时不弹面板', () async {
    expect(await ShareOut.shareFiles([p.join(temp.path, 'gone.jar')]), isFalse);
  });

  test('桌面端不走系统分享（share_plus 在那边会退化成 mailto）', () async {
    // 用例跑在 Windows / Linux 上，正好覆盖「非安卓」这条
    if (Platform.isAndroid) return;
    expect(await ShareOut.shareFiles([jarPath]), isFalse);
  });
}
