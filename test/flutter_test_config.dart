import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';

/// 全量用例的默认数据根
///
/// `AppPaths` 的路径只在 `init()` / `overrideForTesting()` 时赋值，未 init 就读取会抛
/// `LateInitializationError`；而 `flutter test` 里没有 path_provider，起不了 `init()`。
/// 所以每个测试文件启动前把数据根指到一个临时目录：
/// - 没自己 override 的用例也能读到合法路径
/// - 万一有用例写盘，落在这个临时目录而不是真实的仓库根 / 数据根
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final testRoot = Directory.systemTemp.createTempSync('copper_test_paths');
  AppPaths.overrideForTesting(testRoot.path);
  try {
    await testMain();
  } finally {
    AppPaths.overrideForTesting(null);
    try {
      if (testRoot.existsSync()) testRoot.deleteSync(recursive: true);
    } catch (_) {
      // 临时目录删不掉不影响用例结果
    }
  }
}
