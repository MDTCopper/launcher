import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:path/path.dart' as p;

/// 云存档用例的假数据：真 `.msav`（zlib + MSAV + meta 区）、真模组 jar、真 `settings.bin`
///
/// 造的都是**游戏那套读法能认**的字节，所以扫描 / 解析链路是真的在跑，
/// 不是拿假对象骗过断言。
Mindustry fixtureVersion(
  Directory root, {
  String tag = 'v8 Build 160.5',
  String release = 'v160.5',
  bool isolation = true,
  int? versionNumber = 8,
}) => Mindustry(
  id: tag,
  tag: tag,
  release: release,
  path: root.path,
  jarPath: p.join(root.path, 'mindustry-$release.jar'),
  launcher: LauncherType.mindustry,
  isBe: false,
  isolation: isolation,
  addTime: DateTime(2026, 10, 1),
  versionNumber: versionNumber,
);

/// 造一份能被 [FileReader] 认出来的 `.msav`
Uint8List buildMsav(Map<String, String> meta) {
  final metaBytes = BytesBuilder();
  void u16(BytesBuilder builder, int value) =>
      builder.add([(value >> 8) & 0xFF, value & 0xFF]);
  void utf(BytesBuilder builder, String text) {
    final bytes = utf8.encode(text);
    u16(builder, bytes.length);
    builder.add(bytes);
  }

  u16(metaBytes, meta.length);
  meta.forEach((key, value) {
    utf(metaBytes, key);
    utf(metaBytes, value);
  });

  final raw = BytesBuilder();
  void i32(BytesBuilder builder, int value) => builder.add([
    (value >> 24) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  ]);
  raw.add(utf8.encode('MSAV'));
  i32(raw, 13);
  i32(raw, metaBytes.length);
  raw.add(metaBytes.takeBytes());

  return ZLibEncoder().encodeBytes(raw.takeBytes());
}

void writeMsavFile(String path, Map<String, String> meta) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(buildMsav(meta));
}

/// 一份常见存档 meta（地图名 / 波次 / 存盘时刻）
Map<String, String> msavMeta({
  String mapname = 'Ancient Caldera',
  int wave = 42,
  int saved = 1759000000000,
  String? mods,
}) => {
  'mapname': mapname,
  'wave': '$wave',
  'build': '160',
  'saved': '$saved',
  'playtime': '7993185',
  'mods': ?mods,
};

/// 造一个只带 `mod.json` 的模组 jar；[repo] 就是模组自己的来源仓库
void writeModFile(
  String path,
  String name,
  String version, {
  String? repo,
}) {
  final archive = Archive()
    ..add(
      ArchiveFile.string(
        'mod.json',
        jsonEncode({
          'name': name,
          'version': version,
          'repo': ?repo,
        }),
      ),
    );
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
}

/// 造一份 `settings.bin`（Arc Settings 那套：int32 条数 + UTF key + 类型字节 + 值）
void writeSettingsBin(String path, Map<String, Object?> values) {
  final builder = BytesBuilder();
  void int32(int value) => builder.add([
    (value >> 24) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  ]);
  void utf(String text) {
    final bytes = utf8.encode(text);
    builder.add([(bytes.length >> 8) & 0xFF, bytes.length & 0xFF]);
    builder.add(bytes);
  }

  int32(values.length);
  values.forEach((key, value) {
    utf(key);
    switch (value) {
      case final bool boolValue:
        builder.add([0]);
        builder.add([boolValue ? 1 : 0]);
      case final int intValue:
        builder.add([1]);
        int32(intValue);
      case final String text:
        builder.add([4]);
        utf(text);
      default:
        throw ArgumentError('用例只造 bool / int / string，收到 $value');
    }
  });

  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(builder.takeBytes());
}
