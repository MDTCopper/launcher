import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/version_body_converter.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'mdtbbs_fixtures.dart';

void main() {
  setUpAll(setUpMdtbbsEnvironment);

  group('GameBodyFormat 与 MindustryBody 类型区分', () {
    test('tryParse / fromPath 兼容大小写与旧空值', () {
      expect(GameBodyFormat.tryParse('jar'), GameBodyFormat.jar);
      expect(GameBodyFormat.tryParse('APK'), GameBodyFormat.apk);
      expect(GameBodyFormat.tryParse(null), isNull);
      expect(GameBodyFormat.tryParse('unknown'), isNull);
      expect(GameBodyFormat.fromPath('/a/b/Mindustry.APK'), GameBodyFormat.apk);
      expect(GameBodyFormat.fromPath('/a/b/Mindustry.jar'), GameBodyFormat.jar);
    });

    test('findUsableLibraryBody 按 bodyFormat 精确过滤 jar 与 apk', () async {
      final root = Directory.systemTemp.createTempSync('body_format_lib');
      AppPaths.overrideForTesting(root.path);
      addTearDown(() {
        AppPaths.overrideForTesting(null);
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      await initAppConfig();
      final jarFile = File(p.join(AppPaths.mindustrys, 'mindustry-v155.4-11111111.jar'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(const [1, 2, 3]);
      final apkFile = File(p.join(AppPaths.wrapperApks, 'mindustry-v155.4-22222222.apk'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(const [4, 5, 6]);

      final jarVersion = Mindustry(
        id: 'ver-jar',
        tag: 'v155.4 JAR',
        release: 'v155.4',
        path: AppPaths.toStoredPath(AppPaths.versions),
        jarPath: AppPaths.toStoredPath(jarFile.path),
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026),
      );
      final apkVersion = Mindustry(
        id: 'ver-apk',
        tag: 'v155.4 APK',
        release: 'v155.4',
        path: AppPaths.toStoredPath(AppPaths.versions),
        jarPath: AppPaths.toStoredPath(apkFile.path),
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026),
      );
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认',
            path: AppPaths.toStoredPath(AppPaths.versions),
            versions: [apkVersion, jarVersion],
          ),
        );

      expect(
        MindustryBody.findUsableLibraryBody(
          isBe: false,
          release: 'v155.4',
          bodyFormat: GameBodyFormat.jar,
        )?.id,
        'ver-jar',
      );
      expect(
        MindustryBody.findUsableLibraryBody(
          isBe: false,
          release: 'v155.4',
          bodyFormat: GameBodyFormat.apk,
        )?.id,
        'ver-apk',
      );
    });
  });

  group('云存档文件类型标记与槽位名解析', () {
    test('CloudGameInfo 序列化与旧版 JSON 兼容', () {
      const info = CloudGameInfo(
        tag: 'v155.4',
        release: 'v155.4',
        build: 155,
        bodyFormat: GameBodyFormat.apk,
      );
      final encoded = info.toJson();
      expect(encoded['bodyFormat'], 'apk');
      final decoded = CloudGameInfo.fromJson(encoded);
      expect(decoded.bodyFormat, GameBodyFormat.apk);
      expect(decoded.requiresCopperLoader, isFalse);

      final legacy = CloudGameInfo.fromJson(const {
        'release': 'v155.4',
        'build': 155,
        'isBe': false,
      });
      expect(legacy.bodyFormat, isNull);
      expect(legacy.requiresCopperLoader, isFalse);

      final copper = CloudGameInfo.fromJson(const {
        'release': 'v155.4',
        'bodyFormat': 'jar',
        'usesCopperLoader': true,
      });
      expect(copper.bodyFormat, GameBodyFormat.jar);
      expect(copper.requiresCopperLoader, isTrue);
    });

    test('slotNameFor 写入 [jar] / [apk] / [jar+copper]，且兼容所有既有解析函数', () {
      final apkName = CloudSaveService.slotNameFor(
        deviceName: 'android',
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.apk,
        ),
        boundTag: '主线',
        signatureShort: 'abcd1234',
      );
      expect(apkName, 'android · v155.4 · 主线 [apk] #abcd1234');
      expect(CloudSaveService.bodyFormatOfSlotName(apkName), GameBodyFormat.apk);
      expect(CloudSaveService.usesCopperLoaderOfSlotName(apkName), isFalse);
      expect(CloudSaveService.releaseFromSlotName(apkName), 'v155.4');
      expect(CloudSaveService.boundTagOfSlotName(apkName), '主线');
      expect(CloudSaveService.isDefaultSlotName(apkName), isFalse);

      final copperName = CloudSaveService.slotNameFor(
        deviceName: 'DESKTOP-1',
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.jar,
          usesCopperLoader: true,
        ),
        boundTag: '模组服',
        signatureShort: 'ef012345',
      );
      expect(copperName, 'DESKTOP-1 · v155.4 · 模组服 [jar+copper] #ef012345');
      expect(
        CloudSaveService.bodyFormatOfSlotName(copperName),
        GameBodyFormat.jar,
      );
      expect(CloudSaveService.usesCopperLoaderOfSlotName(copperName), isTrue);
      expect(CloudSaveService.releaseFromSlotName(copperName), 'v155.4');
      expect(CloudSaveService.boundTagOfSlotName(copperName), '模组服');

      final defaultApk = CloudSaveService.slotNameFor(
        deviceName: 'android',
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.apk,
        ),
        isDefault: true,
        signatureShort: '3836bc2e',
      );
      expect(defaultApk, 'android · 默认存档 [apk] #3836bc2e');
      expect(CloudSaveService.isDefaultSlotName(defaultApk), isTrue);
      expect(CloudSaveService.boundTagOfSlotName(defaultApk), isNull);
      expect(
        CloudSaveService.bodyFormatOfSlotName(defaultApk),
        GameBodyFormat.apk,
      );

      // 超长名称裁剪时必须保留格式标记与短码
      final longName = CloudSaveService.slotNameFor(
        deviceName: 'D' * 120,
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.apk,
        ),
        boundTag: '长标签',
        signatureShort: '11223344',
      );
      expect(longName.length, 100);
      expect(CloudSaveService.bodyFormatOfSlotName(longName), GameBodyFormat.apk);

      // bodyFormatOfSlot 优先快照元数据、回落槽位名
      final slotFromName = CloudSaveSlot(id: 's1', name: apkName);
      expect(CloudSaveService.bodyFormatOfSlot(slotFromName), GameBodyFormat.apk);

      // 桌面端原版上传写 [pc·jar]，与移动端主动选择的 [jar] 明确区分
      final pcJarName = CloudSaveService.slotNameFor(
        deviceName: 'DESKTOP-1',
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.jar,
          isDesktopOrigin: true,
        ),
        boundTag: '主线',
        signatureShort: 'cafe1234',
      );
      expect(pcJarName, 'DESKTOP-1 · v155.4 · 主线 [pc·jar] #cafe1234');
      expect(CloudSaveService.bodyFormatOfSlotName(pcJarName), GameBodyFormat.jar);
      expect(CloudSaveService.isDesktopOriginOfSlotName(pcJarName), isTrue);
      expect(CloudSaveService.usesCopperLoaderOfSlotName(pcJarName), isFalse);
      expect(CloudSaveService.releaseFromSlotName(pcJarName), 'v155.4');
      expect(CloudSaveService.boundTagOfSlotName(pcJarName), '主线');
      expect(CloudSaveService.isDefaultSlotName(pcJarName), isFalse);
    });

    test('跨设备上传防翻牌：桌面不覆盖移动偏好，CopperLoader 强约束双向同步', () {
      const apkSlot = 'android · v155.4 · 主线 [apk] #abcd1234';
      const mobileJarSlot = 'android · v155.4 · 主线 [jar] #abcd1234';
      const pcJarSlot = 'DESKTOP-1 · v155.4 · 主线 [pc·jar] #abcd1234';
      const legacySlot = 'DESKTOP-1 · v155.4 · 主线 #abcd1234';

      // PC 原版上传不覆盖移动 [apk] 或 [jar]（零 ping-pong）
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: apkSlot,
          localFormat: GameBodyFormat.jar,
          localUsesCopperLoader: false,
          isAndroid: false,
        ),
        isFalse,
      );
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: mobileJarSlot,
          localFormat: GameBodyFormat.jar,
          localUsesCopperLoader: false,
          isAndroid: false,
        ),
        isFalse,
      );

      // 手机 APK 首次同步桌面原版 [pc·jar] → 写入一次移动偏好 [apk]
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: pcJarSlot,
          localFormat: GameBodyFormat.apk,
          localUsesCopperLoader: false,
          isAndroid: true,
        ),
        isTrue,
      );

      // 手机已是 [apk] 再次上传 → 不改名
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: apkSlot,
          localFormat: GameBodyFormat.apk,
          localUsesCopperLoader: false,
          isAndroid: true,
        ),
        isFalse,
      );

      // 手机主动转换为 JAR 后上传 → 更新为 [jar]
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: apkSlot,
          localFormat: GameBodyFormat.jar,
          localUsesCopperLoader: false,
          isAndroid: true,
        ),
        isTrue,
      );

      // 任意端启用 CopperLoader → 必须升级为 [jar+copper]
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: apkSlot,
          localFormat: GameBodyFormat.jar,
          localUsesCopperLoader: true,
          isAndroid: false,
        ),
        isTrue,
      );

      // 旧未标记槽位不触发改名
      expect(
        CloudSaveService.shouldUpdateSlotFormatTag(
          existingSlotName: legacySlot,
          localFormat: GameBodyFormat.apk,
          localUsesCopperLoader: false,
          isAndroid: true,
        ),
        isFalse,
      );
    });

    test('CloudSyncState 持久化 bodyFormat 并兼容旧记录', () {
      const state = CloudSyncState(
        slotId: 'slot-1',
        bodyFormat: GameBodyFormat.apk,
      );
      final encoded = state.toJson();
      expect(encoded['body_format'], 'apk');
      final decoded = CloudSyncState.fromJson(encoded);
      expect(decoded?.bodyFormat, GameBodyFormat.apk);

      final legacy = CloudSyncState.fromJson(const {'slot_id': 'slot-old'});
      expect(legacy?.bodyFormat, isNull);
    });
  });

  group('云同步默认文件类型与转换决策', () {
    test('桌面端始终默认 JAR（含云端 APK 标记自动转换）', () {
      final plan = resolveCloudBodyFormatPlan(
        taggedFormat: GameBodyFormat.apk,
        requiresCopperLoader: false,
        isAndroid: false,
      );
      expect(plan.defaultFormat, GameBodyFormat.jar);
      expect(plan.canUseApk, isFalse);
      expect(plan.recommendsApkOnAndroid, isFalse);
    });

    test('手机端：移动端标记默认沿用，桌面原版 [pc·jar] 默认推荐 APK', () {
      // 手机端主动标记的 JAR → 另一台手机默认沿用 JAR
      final mobileTaggedJar = resolveCloudBodyFormatPlan(
        taggedFormat: GameBodyFormat.jar,
        requiresCopperLoader: false,
        isAndroid: true,
        isDesktopOrigin: false,
      );
      expect(mobileTaggedJar.defaultFormat, GameBodyFormat.jar);
      expect(mobileTaggedJar.recommendsApkOnAndroid, isTrue);
      expect(mobileTaggedJar.canUseApk, isTrue);

      // 桌面端上传的原版 [pc·jar] → 手机端默认推荐 APK（不强行跟桌面走桥）
      final desktopOriginJar = resolveCloudBodyFormatPlan(
        taggedFormat: GameBodyFormat.jar,
        requiresCopperLoader: false,
        isAndroid: true,
        isDesktopOrigin: true,
      );
      expect(desktopOriginJar.defaultFormat, GameBodyFormat.apk);
      expect(desktopOriginJar.isDesktopOriginTag, isTrue);
      expect(desktopOriginJar.recommendsApkOnAndroid, isTrue);
      expect(desktopOriginJar.canUseApk, isTrue);

      final taggedApk = resolveCloudBodyFormatPlan(
        taggedFormat: GameBodyFormat.apk,
        requiresCopperLoader: false,
        isAndroid: true,
      );
      expect(taggedApk.defaultFormat, GameBodyFormat.apk);
      expect(taggedApk.recommendsApkOnAndroid, isTrue);
      expect(taggedApk.canUseApk, isTrue);

      final untagged = resolveCloudBodyFormatPlan(
        taggedFormat: null,
        requiresCopperLoader: false,
        isAndroid: true,
      );
      expect(untagged.defaultFormat, GameBodyFormat.apk);
      expect(untagged.recommendsApkOnAndroid, isTrue);
    });

    test('手机端使用 CopperLoader 时必须走 JAR（安卓桥）', () {
      final plan = resolveCloudBodyFormatPlan(
        taggedFormat: GameBodyFormat.apk,
        requiresCopperLoader: true,
        isAndroid: true,
      );
      expect(plan.defaultFormat, GameBodyFormat.jar);
      expect(plan.requiresBridgeForLoader, isTrue);
      expect(plan.canUseApk, isFalse);
      expect(plan.recommendsApkOnAndroid, isFalse);
    });

    test('prepareGameVersion 显式请求 APK 时明确报告缺少在线 APK 获取源', () async {
      final prep = await prepareGameVersion(
        game: const CloudGameInfo(
          tag: 'v155.4',
          release: 'v155.4',
          bodyFormat: GameBodyFormat.apk,
        ),
        targetFormat: GameBodyFormat.apk,
      );
      expect(prep.task, isNull);
      expect(prep.missingApkSource, isTrue);
      expect(prep.failure, contains('APK'));
    });
  });

  group('VersionBodyConverter 本体类型原地转换', () {
    test('JAR ↔ APK 转换保留版本身份、存档目录与云绑定，并清理 wrapper 缓存与 CopperLoader', () async {
      final root = Directory.systemTemp.createTempSync('body_convert');
      AppPaths.overrideForTesting(root.path);
      CloudSaveService.directoryOverride = root.path;
      CloudSaveService.accountOverride = 'acct-1';
      addTearDown(() {
        CloudSaveService.directoryOverride = null;
        CloudSaveService.accountOverride = null;
        AppPaths.overrideForTesting(null);
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      await initAppConfig();
      final srcJar = File(p.join(root.path, 'input', 'Mindustry.jar'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(const [0x50, 0x4b, 0x03, 0x04, 1, 2, 3]);
      final srcApk = File(p.join(root.path, 'input', 'Mindustry.apk'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(const [0x50, 0x4b, 0x03, 0x04, 4, 5, 6]);

      final version = Mindustry(
        id: 'ver-convert-1',
        tag: '我的主线',
        release: 'v155.4',
        path: AppPaths.toStoredPath(AppPaths.versions),
        jarPath: AppPaths.toStoredPath(srcJar.path),
        launcher: LauncherType.copper,
        launcherPath: 'copper_loader/loader.jar',
        isBe: false,
        isolation: true,
        addTime: DateTime(2026),
      );
      final originalDataPath = version.dataPath;
      File(p.join(originalDataPath, 'saves', '0.msav'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(const [9, 8, 7]);
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认',
            path: AppPaths.toStoredPath(AppPaths.versions),
            versions: [version],
          ),
        );
      await CloudSaveService.bindSlot(version, 'slot-conv');
      expect(CloudSaveService.localState(version)?.bodyFormat, GameBodyFormat.jar);

      // JAR (Copper) -> APK (ART)
      final toApk = await VersionBodyConverter.convertToApk(
        version,
        apkPath: srcApk.path,
      );
      expect(toApk, isTrue);
      expect(version.id, 'ver-convert-1');
      expect(version.tag, '我的主线');
      expect(version.dataPath, originalDataPath);
      expect(version.isApk, isTrue);
      expect(version.bodyFormat, GameBodyFormat.apk);
      expect(version.launcher, LauncherType.mindustry);
      expect(version.launcherPath, isNull);
      expect(CloudSaveService.localState(version)?.bodyFormat, GameBodyFormat.apk);
      expect(
        File(p.join(originalDataPath, 'saves', '0.msav')).existsSync(),
        isTrue,
      );

      // 模拟 wrapper 运行后生成的缓存目录
      final cacheDir = Directory(WrapperLauncher.cacheDirPathFor(version))
        ..createSync(recursive: true);
      File(p.join(cacheDir.path, 'dex.opt')).writeAsStringSync('cached');

      // APK -> JAR
      final toJar = await VersionBodyConverter.convertToJar(
        version,
        jarPath: srcJar.path,
      );
      expect(toJar, isTrue);
      expect(version.id, 'ver-convert-1');
      expect(version.dataPath, originalDataPath);
      expect(version.isApk, isFalse);
      expect(version.bodyFormat, GameBodyFormat.jar);
      expect(cacheDir.existsSync(), isFalse);
      expect(CloudSaveService.localState(version)?.bodyFormat, GameBodyFormat.jar);
      // 等待 config.save 防抖定时器收尾，避免 tearDown 删目录冲突
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    });
  });

  group('手机版 JAR 标签 UI 回归', () {
    Widget wrapRow(Mindustry version) {
      return MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.dark().copyWith(extensions: [AppColors.dark]),
        home: Scaffold(
          body: VersionRow(
            version: version,
            current: false,
            selected: false,
            showPath: false,
          ),
        ),
      );
    }

    Mindustry makeVersion(String jarPath) => Mindustry(
      id: 'ui-1',
      tag: 'v155.4',
      release: 'v155.4',
      path: 'versions',
      jarPath: jarPath,
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026),
    );

    testWidgets(
      'Android 上 .jar 版本展示 JAR 标签，.apk 版本不展示 JAR 标签',
      (tester) async {
        await tester.pumpWidget(wrapRow(makeVersion('mindustrys/v155.4.jar')));
        expect(find.text('JAR'), findsOneWidget);

        await tester.pumpWidget(wrapRow(makeVersion('bridge/apks/v155.4.apk')));
        expect(find.text('JAR'), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      '桌面端（Windows）不给 .jar 版本额外打 JAR 标签',
      (tester) async {
        await tester.pumpWidget(wrapRow(makeVersion('mindustrys/v155.4.jar')));
        expect(find.text('JAR'), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  });
}
