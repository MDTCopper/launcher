import 'dart:convert';

import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_meta.dart';
import 'package:flutter_test/flutter_test.dart';

/// 与实测接口（2026-09）同构的响应片段
const metaJson = '''
{
  "id": 25650,
  "name": "聚合前线[自动装填版]",
  "desc": "一张为新材料而生的PVP地图。\\n[gray]描述含[sky]颜色标签",
  "latest": "25650",
  "preview": "https://ipfs.mindustry.top/ipfs/bafkrei-test",
  "tags": ["25650", "Pvp§warning", "CP§warning", "v160", "510x510"],
  "width": 510,
  "height": 510,
  "mode": "Pvp"
}
''';

const metaWithoutModeJson = '''
{
  "id": 25625,
  "name": "沙盒图-160-dp测试",
  "desc": "",
  "latest": 25625,
  "preview": "https://ipfs.mindustry.top/ipfs/bafkrei-test-2",
  "tags": ["25625", "CP§warning", "v160", "1500x1500"],
  "width": 1500,
  "height": 1500,
  "mode": "Unknown"
}
''';

const detailJson = '''
{
  "hash": "25636",
  "name": "聚合前线",
  "thread": 25636,
  "user": {"name": "abc", "gid": "43084f86-4efc-4e65-b811-5b92683a479b"},
  "mode": "Pvp",
  "preview": "https://ipfs.mindustry.top/ipfs/bafkrei-detail-test",
  "tags": {
    "mods": ["new-materials"],
    "name": "聚合前线",
    "mapname": "Editor Playtesting",
    "author": "胡文华粗活杜宏伟请获悉就死",
    "description": "地图描述原文",
    "tick": 792.03,
    "wave": 1,
    "build": 160,
    "saved": 1789295871196,
    "width": 510,
    "height": 510,
    "saveVersion": 13,
    "rules": {"teams": {"0": {}}}
  }
}
''';

void main() {
  group('MindustryTopMapTag', () {
    test('带配色后缀的标签拆出配色名', () {
      final tag = MindustryTopMapTag.fromRaw('Pvp§warning');
      expect(tag.label, 'Pvp');
      expect(tag.colorHint, 'warning');
    });

    test('无配色后缀的标签 colorHint 为 null', () {
      final tag = MindustryTopMapTag.fromRaw('v160');
      expect(tag.label, 'v160');
      expect(tag.colorHint, isNull);
    });

    test('toString 还原原始形态', () {
      expect(MindustryTopMapTag.fromRaw('CP§warning').toString(), 'CP§warning');
      expect(MindustryTopMapTag.fromRaw('510x510').toString(), '510x510');
    });
  });

  group('MindustryTopMapMode', () {
    test('四种玩法模式都能解析', () {
      expect(MindustryTopMapMode.parse('Survive'), MindustryTopMapMode.survive);
      expect(MindustryTopMapMode.parse('Pvp'), MindustryTopMapMode.pvp);
      expect(MindustryTopMapMode.parse('Sandbox'), MindustryTopMapMode.sandbox);
      expect(MindustryTopMapMode.parse('Attack'), MindustryTopMapMode.attack);
    });

    test('未知模式归入 unknown，null 也不炸', () {
      expect(MindustryTopMapMode.parse('Unknown'), MindustryTopMapMode.unknown);
      expect(MindustryTopMapMode.parse('随便什么'), MindustryTopMapMode.unknown);
      expect(MindustryTopMapMode.parse(null), MindustryTopMapMode.unknown);
    });
  });

  group('MindustryTopMapMeta', () {
    late MindustryTopMapMeta meta;

    setUp(() {
      meta = MindustryTopMapMeta.fromJson(
        jsonDecode(metaJson) as Map<String, dynamic>,
      );
    });

    test('基础字段解析', () {
      expect(meta.id, 25650);
      expect(meta.name, '聚合前线[自动装填版]');
      expect(meta.latestThreadId, 25650);
      expect(meta.previewUrl, isNotEmpty);
      expect(meta.width, 510);
      expect(meta.height, 510);
      expect(meta.mode, MindustryTopMapMode.pvp);
    });

    test('简介保留颜色标签原文，由展示侧清洗', () {
      expect(meta.description, contains('[gray]'));
      expect(meta.description, contains('[sky]'));
    });

    test('标签逐条解析出配色', () {
      final labels = [for (final tag in meta.tags) tag.label];
      expect(labels, ['25650', 'Pvp', 'CP', 'v160', '510x510']);
      expect(meta.tags[1].colorHint, 'warning');
      expect(meta.tags[3].colorHint, isNull);
    });

    test('游戏版本标签识别', () {
      expect(meta.gameVersionTag?.label, 'v160');
    });

    test('尺寸文本', () {
      expect(meta.sizeText, '510×510');
    });

    test('latest 数字形态与字符串形态都能解析', () {
      final withoutMode = MindustryTopMapMeta.fromJson(
        jsonDecode(metaWithoutModeJson) as Map<String, dynamic>,
      );
      expect(withoutMode.latestThreadId, 25625);
      expect(withoutMode.mode, MindustryTopMapMode.unknown);
    });
  });

  group('MindustryTopMapDetail', () {
    late MindustryTopMapDetail detail;

    setUp(() {
      detail = MindustryTopMapDetail.fromJson(
        jsonDecode(detailJson) as Map<String, dynamic>,
      );
    });

    test('hash / thread / user 解析', () {
      expect(detail.id, 25636);
      expect(detail.threadId, 25636);
      expect(detail.user?.name, 'abc');
      expect(detail.user?.gid, '43084f86-4efc-4e65-b811-5b92683a479b');
      expect(detail.mode, MindustryTopMapMode.pvp);
    });

    test('地图元数据块类型化读取', () {
      final info = detail.mapInfo;
      expect(info.mapName, 'Editor Playtesting');
      expect(info.author, '胡文华粗活杜宏伟请获悉就死');
      expect(info.width, 510);
      expect(info.height, 510);
      expect(info.gameBuild, 160);
      expect(info.wave, 1);
      expect(info.mods, ['new-materials']);
      expect(info.savedAt, DateTime.fromMillisecondsSinceEpoch(1789295871196));
    });

    test('缺失字段返回 null / 空集合不炸', () {
      const emptyInfo = <String, dynamic>{};
      expect(emptyInfo.mapName, isNull);
      expect(emptyInfo.width, isNull);
      expect(emptyInfo.savedAt, isNull);
      expect(emptyInfo.mods, isEmpty);
    });
  });

  group('parseMapMetaList', () {
    test('数组原文逐条解析', () {
      final body = '[$metaJson, $metaWithoutModeJson]';
      final metas = parseMapMetaList(body);
      expect(metas.length, 2);
      expect(metas[0].id, 25650);
      expect(metas[1].id, 25625);
    });

    test('非数组原文与脏条目不炸整页', () {
      expect(parseMapMetaList('{"id": 1}'), isEmpty);
      expect(parseMapMetaList(''), isEmpty);
      // 第二条混入非法类型（name 是数字、id 缺失）→ 跳过，只留第一条
      final body = '[$metaJson, {"name": 123}, null]';
      final metas = parseMapMetaList(body);
      expect(metas.length, 1);
    });
  });
}
