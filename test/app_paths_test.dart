import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 数据根的**桌面侧不变量**（Android 那套取法要真机才算得出来：`Platform.isAndroid`
/// 在用例里改不了，而 `init()` 要 path_provider 插件）
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_app_paths');
    AppPaths.overrideForTesting(root.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('桌面端：桥载荷仍跟着数据根，没被「Android 固定内部目录」带跑', () {
    expect(
      p.normalize(AppPaths.bridge),
      p.normalize(p.join(root.path, 'bridge')),
    );
    expect(p.normalize(AppPaths.bridgeRoot), p.normalize(root.path));
  });

  test('数据根下的东西都挂在同一个根上', () {
    for (final path in [
      AppPaths.versions,
      AppPaths.mindustrys,
      AppPaths.copperLoader,
      AppPaths.logs,
      AppPaths.java,
      AppPaths.remoteData,
      AppPaths.configJson,
    ]) {
      expect(
        p.isWithin(p.normalize(root.path), p.normalize(path)),
        isTrue,
        reason: path,
      );
    }
  });
}
