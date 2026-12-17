import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 启动时 `initAppConfig()` 会把「数据根内却记成绝对」的路径洗成记录形态
/// （见 `AppConfig.normalizeStoredPaths`）。用例里数据根是临时目录，
/// 所以 `AppPaths.resolveStoredPath('versions')` 是「数据根内」的绝对形态
void main() {
  late Directory pathsRoot;
  late String inRootVersions;
  late String inRootBody;

  setUpAll(() {
    pathsRoot = Directory.systemTemp.createTempSync('config_normalize_paths');
    AppPaths.overrideForTesting(pathsRoot.path);
    inRootVersions = AppPaths.resolveStoredPath('versions');
    inRootBody = AppPaths.resolveStoredPath(p.join('mindustrys', 'x.jar'));
  });

  tearDownAll(() {
    AppPaths.overrideForTesting(null);
    if (pathsRoot.existsSync()) pathsRoot.deleteSync(recursive: true);
  });

  Mindustry makeVersion({
    required String path,
    required String jarPath,
    String? launcherPath,
  }) => Mindustry(
    id: 'v1',
    tag: 'v1',
    release: 'v1',
    path: path,
    jarPath: jarPath,
    launcher: launcherPath == null
        ? LauncherType.mindustry
        : LauncherType.copper,
    launcherPath: launcherPath,
    isBe: false,
    isolation: true,
    addTime: DateTime(2026, 9, 21),
  );

  AppConfig makeConfig({
    required VersionFold fold,
    List<JavaInfo> javas = const [],
    String downloadPath = '',
  }) => AppConfig(
    version: 'test',
    versionOptions: VersionOptions(
      selectedVersionId: null,
      versionFolds: [fold],
    ),
    setting: Setting.fromJson({
      'launchOptions': {
        'javaOptions': {
          'javas': [for (final java in javas) java.toJson()],
        },
      },
      'downloadOptions': {'downloadPath': downloadPath},
    }),
  );

  test('数据根内的老绝对路径被洗成记录形态（fold / 版本 / 本体 / 加载器 / Java）', () {
    final version = makeVersion(
      path: inRootVersions,
      jarPath: inRootBody,
      launcherPath: AppPaths.resolveStoredPath(
        p.join('copper_loader', 'desktop-0.1.2.jar'),
      ),
    );
    final fold = VersionFold(
      tag: '默认文件夹',
      path: inRootVersions,
      versions: [version],
    );
    final config = makeConfig(
      fold: fold,
      javas: [
        JavaInfo(path: AppPaths.resolveStoredPath('java/jdk-17/bin/java.exe')),
      ],
    );

    expect(config.normalizeStoredPaths(), isTrue);

    expect(fold.path, 'versions');
    expect(version.path, 'versions');
    expect(version.jarPath, p.join('mindustrys', 'x.jar'));
    expect(version.launcherPath, p.join('copper_loader', 'desktop-0.1.2.jar'));
    expect(
      config.setting.launchOptions.javaOptions.javas.single.path,
      p.join('java', 'jdk-17', 'bin', 'java.exe'),
    );
  });

  test('库外路径原样保留（用户自己的本体 / 系统 JDK）', () {
    final version = makeVersion(
      path: r'D:\用户自己的目录\versions',
      jarPath: r'D:\用户自己的目录\mindustry.jar',
    );
    final fold = VersionFold(
      tag: '库外',
      path: r'D:\用户自己的目录\versions',
      versions: [version],
    );
    final config = makeConfig(
      fold: fold,
      javas: [JavaInfo(path: r'C:\Program Files\Java\jdk-17\bin\java.exe')],
    );

    expect(config.normalizeStoredPaths(), isFalse, reason: '没有数据根内的绝对路径，不用改');

    expect(fold.path, r'D:\用户自己的目录\versions');
    expect(version.jarPath, r'D:\用户自己的目录\mindustry.jar');
    expect(
      config.setting.launchOptions.javaOptions.javas.single.path,
      r'C:\Program Files\Java\jdk-17\bin\java.exe',
    );
  });

  test('幂等：洗过一次再调用就没有改动了', () {
    final fold = VersionFold(
      tag: '默认文件夹',
      path: inRootVersions,
      versions: [makeVersion(path: inRootVersions, jarPath: inRootBody)],
    );
    final config = makeConfig(fold: fold);

    expect(config.normalizeStoredPaths(), isTrue);
    expect(config.normalizeStoredPaths(), isFalse);
  });

  test('下载目录也在数据根里时一并洗（搬家才跟着走）', () {
    final fold = VersionFold(tag: 'f', path: 'versions', versions: []);
    final config = makeConfig(
      fold: fold,
      downloadPath: AppPaths.resolveStoredPath('downloads'),
    );

    expect(config.normalizeStoredPaths(), isTrue);
    expect(config.setting.downloadOptions.downloadPath, 'downloads');
  });

  group('JavaInfo 相等：比解析后的路径', () {
    test('记录形态不同（相对 / 绝对）但指向同一个 java → 相等', () {
      final stored = JavaInfo(
        path: p.join('java', 'jdk-17', 'bin', 'java.exe'),
        version: 17,
      );
      final absolute = JavaInfo(
        path: AppPaths.resolveStoredPath(
          p.join('java', 'jdk-17', 'bin', 'java.exe'),
        ),
        version: 21,
      );

      expect(
        stored == absolute,
        isTrue,
        reason: '版本号不同时才会走到路径比较，这正是老写法会误判不等的地方',
      );
    });

    test('不同 java 不相等', () {
      expect(
        JavaInfo(path: r'C:\a\java.exe', version: 17) ==
            JavaInfo(path: r'C:\b\java.exe', version: 21),
        isFalse,
      );
    });
  });
}
