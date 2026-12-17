import 'package:copper_launcher/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// 官方列表新增的 `hasIcon` 与图标地址规则：旧列表没有该字段时要能区分出来
void main() {
  Map<String, dynamic> entry({bool? hasIcon}) => {
    'repo': 'owner/mod-name',
    'name': 'Mod',
    'author': 'author',
    'lastUpdated': '2026-10-18T00:00:00Z',
    'stars': 1,
    'minGameVersion': '146',
    'hasScripts': false,
    'hasJava': false,
    'description': '',
    'hasIcon': ?hasIcon,
  };

  test('官方图标地址：repo 的斜杠换成下划线，文件不带扩展名', () {
    final mod = ModOfficialListEntry.fromJson(entry());

    expect(
      mod.officialIconUrl,
      'https://raw.githubusercontent.com/Anuken/MindustryMods/master/icons/owner_mod-name',
    );
  });

  test('hasIcon 三态：有 / 没有 / 旧列表缺字段', () {
    expect(ModOfficialListEntry.fromJson(entry(hasIcon: true)).hasIcon, isTrue);
    expect(
      ModOfficialListEntry.fromJson(entry(hasIcon: false)).hasIcon,
      isFalse,
    );
    expect(ModOfficialListEntry.fromJson(entry()).hasIcon, isNull);
  });
}
