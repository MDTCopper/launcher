import 'dart:io';
import 'package:copper_launcher/data/mindustry/settings/adapter.dart';
import 'package:copper_launcher/data/mindustry/settings/setting_metadata.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('applyDeltas：基准 + 差量', () {
    const content = '''
{
  "min_build": 136,
  "max_build": 999999,
  "base_build": 136,
  "base": [
    { "key": "hints", "title": "游戏提示", "categories": ["game"], "type": "bool" },
    { "key": "screenshake", "title": "屏幕抖动", "categories": ["game", "graphics"], "type": "int", "min": 0, "max": 8, "unit": "x" },
    { "key": "publichost", "title": "公开主机", "categories": ["game"], "type": "bool" }
  ],
  "changes": [
    { "build": 143, "add": [ { "key": "steampublichost", "title": "公开主机", "categories": ["game"], "type": "bool" } ], "remove": ["publichost"] },
    { "build": 145, "add": [ { "key": "macnotch", "title": "Mac 刘海屏适配", "categories": ["graphics"], "type": "bool" } ] },
    { "build": 157, "remove": ["hints"] }
  ]
}
''';

    test('build=136：只有基准，不含任何差量', () {
      final specs = SettingAdapter.applyDeltas(content, 136)!;
      expect(
        specs.map((s) => s.key),
        containsAll(['hints', 'screenshake', 'publichost']),
      );
      expect(specs.any((s) => s.key == 'macnotch'), isFalse, reason: '145 才加入');
      expect(
        specs.any((s) => s.key == 'steampublichost'),
        isFalse,
        reason: '143 才加入',
      );
    });

    test('build=143：加 steampublichost、移除 publichost', () {
      final specs = SettingAdapter.applyDeltas(content, 143)!;
      expect(specs.any((s) => s.key == 'steampublichost'), isTrue);
      expect(specs.any((s) => s.key == 'publichost'), isFalse);
      expect(specs.any((s) => s.key == 'macnotch'), isFalse, reason: '145 才加入');
    });

    test('build=200：全量应用，被移除的不再出现', () {
      final specs = SettingAdapter.applyDeltas(content, 200)!;
      expect(
        specs.map((s) => s.key),
        containsAll(['macnotch', 'steampublichost']),
      );
      expect(specs.any((s) => s.key == 'publichost'), isFalse);
      expect(specs.any((s) => s.key == 'hints'), isFalse, reason: '157 被移除');
    });

    test('多分类：screenshake 同时属于游戏与图像', () {
      final specs = SettingAdapter.applyDeltas(content, 136)!;
      final screenshake = specs.singleWhere((s) => s.key == 'screenshake');
      expect(
        screenshake.categories,
        containsAll([SettingCategory.game, SettingCategory.graphics]),
      );
    });

    test('旧平铺格式被拒绝：回退内置目录而不是混入旧数据', () {
      const legacy = '''
{
  "settings": [
    { "key": "fullscreen", "title": "全屏", "category": "graphics", "type": "bool" }
  ]
}
''';
      expect(
        SettingAdapter.applyDeltas(legacy, 200),
        isNull,
        reason: '旧缓存 / 旧远端里的平铺数据会让「常用」复活、缺新增键，必须拒绝',
      );
    });

    test('格式非法返回 null', () {
      expect(SettingAdapter.applyDeltas('不是 json', 200), isNull);
      expect(SettingAdapter.applyDeltas('{"other": 1}', 200), isNull);
    });
  });

  group('minBuildOf：索引覆盖的最小 build', () {
    test('取规则里最小的 min_build', () {
      const index = '''
{
  "rules": [
    { "min_build": 147, "max_build": 999999, "file": "147-999999.json" },
    { "min_build": 136, "max_build": 146, "file": "136-146.json" }
  ]
}
''';
      expect(SettingAdapter.minBuildOf(index), 136);
    });

    test('无规则返回 null', () {
      expect(SettingAdapter.minBuildOf('{"rules": []}'), isNull);
    });
  });

  group('applyTable：数据索引最新版完整表', () {
    test('解析 name/description 译文，中文优先；无范围限制', () {
      const content = '''
{
  "formatVersion": 1,
  "version": "v160.7",
  "build": 160,
  "settings": [
    {
      "key": "uiscale",
      "name": { "en": "UI Scale", "zh_CN": "界面缩放比例" },
      "description": { "en": "Changes UI size.", "zh_CN": "调整界面大小。" },
      "type": "int",
      "categories": ["graphics"],
      "min": 25,
      "max": 300,
      "step": 5,
      "unit": "%"
    },
    {
      "key": "hints",
      "name": { "en": "Hints", "zh_CN": "提示" },
      "description": { "en": "", "zh_CN": "" },
      "type": "bool",
      "categories": ["game"]
    }
  ]
}
''';
      final specs = SettingAdapter.applyTable(content)!;
      expect(specs, hasLength(2));
      final slider = specs.firstWhere((spec) => spec.key == 'uiscale');
      expect(slider.title, '界面缩放比例');
      expect(slider.description, '调整界面大小。');
      expect(slider.min, 25);
      expect(slider.max, 300);
      expect(slider.step, 5);
      expect(slider.unit, '%');
    });

    test('非法内容返回 null', () {
      expect(SettingAdapter.applyTable('不是 json'), isNull);
      expect(SettingAdapter.applyTable('{"settings": []}'), isNull);
    });
  });

  group('mergeWithCatalog：数据表 + 人工元数据', () {
    const content = '''
{
  "settings": [
    {
      "key": "screenshake",
      "name": { "en": "Screen Shake", "zh_CN": "屏幕抖动（数据表）" },
      "description": { "zh_CN": "数据表描述" },
      "type": "int",
      "categories": ["graphics"],
      "min": 0,
      "max": 8,
      "step": 1
    },
    { "key": "fps", "title": "显示帧数", "type": "bool", "categories": ["graphics"] },
    { "key": "autotarget", "title": "自动瞄准", "type": "bool", "categories": ["game"] },
    { "key": "vsync", "title": "垂直同步", "type": "bool", "categories": ["graphics"] },
    { "key": "fullscreen", "title": "全屏", "type": "bool", "categories": ["graphics"] }
  ]
}
''';

    List<SettingSpec> merged() =>
        SettingAdapter.mergeWithCatalog(SettingAdapter.applyTable(content)!);

    test('表里有 key 且人工有元数据：人工字段覆盖，表里的标题与描述保留', () {
      final spec = merged().firstWhere((s) => s.key == 'screenshake');
      expect(
        spec.categories,
        containsAll([
          SettingCategory.game,
          SettingCategory.graphics,
          SettingCategory.common,
        ]),
      );
      expect(spec.unit, 'x');
      expect(spec.displayRatio, 0.25);
      expect(spec.title, '屏幕抖动（数据表）');
      expect(spec.description, '数据表描述');
    });

    test('人工没有的 key：表值不变', () {
      final spec = merged().firstWhere((s) => s.key == 'fullscreen');
      expect(spec.categories, [SettingCategory.graphics]);
      expect(spec.platforms, isEmpty);
      expect(spec.type, SettingType.bool);
    });

    test('common / info 分类从人工目录恢复', () {
      final byKey = {for (final spec in merged()) spec.key: spec};
      expect(
        byKey['fps']!.categories,
        containsAll([SettingCategory.info, SettingCategory.common]),
      );
      expect(
        byKey['screenshake']!.categories,
        contains(SettingCategory.common),
      );
    });

    test('platforms 从人工目录恢复', () {
      final byKey = {for (final spec in merged()) spec.key: spec};
      expect(byKey['autotarget']!.platforms, [SettingPlatform.android]);
      expect(byKey['vsync']!.platforms, [SettingPlatform.desktop]);
    });

    test('数据表缺的 locale 从人工目录补回选项', () {
      final locale = merged().firstWhere((s) => s.key == 'locale');
      expect(locale.type, SettingType.options);
      expect(locale.categories, [SettingCategory.system]);
      expect(locale.options, containsAll(['default', 'zh_CN']));
    });
  });

  group('按版本水位按需拉取与同步缓存', () {
    late Directory tempDir;

    setUp(() async {
      SettingAdapter.resetCacheForTesting();
      tempDir = await Directory.systemTemp.createTemp('setting_adapter_test_');
      AppPaths.overrideForTesting(tempDir.path);
    });

    tearDown(() async {
      SettingAdapter.resetCacheForTesting();
      AppPaths.overrideForTesting(null);
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    File cacheFile() => File(
      '${AppPaths.dataIndexCache}/${SettingAdapter.dataIndexTablePath}',
    );

    const table160 = '''
{
  "formatVersion": 1,
  "version": "v160",
  "build": 160,
  "settings": [
    {
      "key": "uiscale",
      "name": { "en": "UI Scale", "zh_CN": "界面缩放" },
      "description": { "en": "", "zh_CN": "" },
      "type": "int",
      "categories": ["graphics"],
      "min": 25,
      "max": 300
    }
  ]
}
''';

    const table165 = '''
{
  "formatVersion": 1,
  "version": "v165",
  "build": 165,
  "settings": [
    {
      "key": "uiscale",
      "name": { "en": "UI Scale", "zh_CN": "界面缩放" },
      "description": { "en": "", "zh_CN": "" },
      "type": "int",
      "categories": ["graphics"],
      "min": 25,
      "max": 300
    }
  ]
}
''';

    test('本地磁盘缓存 build >= 目标 build 时直接命中，不发网络请求', () async {
      cacheFile().parent.createSync(recursive: true);
      cacheFile().writeAsStringSync(table160);

      var fetchCount = 0;
      SettingAdapter.debugFetchOverride = (_) async {
        fetchCount++;
        return table165;
      };

      final specs = await SettingAdapter.loadForBuild(155);
      expect(specs, isNotNull);
      expect(fetchCount, 0);
      expect(SettingAdapter.cachedSupportedBuild, 160);
      expect(SettingAdapter.isCoveredByCache(160), isTrue);
      expect(SettingAdapter.isCoveredByCache(161), isFalse);

      // 再次请求 <= 160 直接走内存，不发请求
      await SettingAdapter.loadForBuild(160);
      expect(fetchCount, 0);
    });

    test('本地版本超过适配器 build 时才拉取一次，未发布新版也不重复刷请求', () async {
      cacheFile().parent.createSync(recursive: true);
      cacheFile().writeAsStringSync(table160);

      var fetchCount = 0;
      SettingAdapter.debugFetchOverride = (_) async {
        fetchCount++;
        // 模拟远端还没发布 166，仅更新到 165
        return table165;
      };

      // 先从磁盘载入 160
      await SettingAdapter.loadForBuild(160);
      expect(fetchCount, 0);

      // 本地升级到 166 > 160 -> 触发 1 次网络拉取
      await SettingAdapter.loadForBuild(166);
      expect(fetchCount, 1);
      expect(SettingAdapter.cachedSupportedBuild, 165);
      expect(SettingAdapter.isCoveredByCache(166), isTrue);

      // 再次进入 166：同进程已尝试过 166，不再重复请求
      await SettingAdapter.loadForBuild(166);
      expect(fetchCount, 1);

      // 如果又装了更新的 167 -> 允许再拉一次
      await SettingAdapter.loadForBuild(167);
      expect(fetchCount, 2);
    });
  });
}
