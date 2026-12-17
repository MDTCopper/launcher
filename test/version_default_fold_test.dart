import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/local_game_importer.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 默认版本文件夹：配置里一个分类都没有时（启动时把缺失目录的记录删光了）
/// 不能 `folds.first` 抛 StateError
void main() {
  late Directory root;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('default_fold');
    AppPaths.overrideForTesting(root.path);
    await initAppConfig();
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('配置里有默认那份：按解析后的路径找回来，不新建', () {
    final fold = defaultVersionFold();

    expect(p.normalize(fold.resolvedPath), p.normalize(AppPaths.versions));
    expect(config.versionOptions.versionFolds, hasLength(1));
  });

  test('分类被清空：补一个默认的，不抛；再调一次认得出它', () {
    config.versionOptions.versionFolds.clear();

    final fold = defaultVersionFold();

    expect(config.versionOptions.versionFolds, hasLength(1));
    expect(p.normalize(fold.resolvedPath), p.normalize(AppPaths.versions));
    expect(fold.versions, isEmpty);
    expect(identical(defaultVersionFold(), fold), isTrue);
  });
}
