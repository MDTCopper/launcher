import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/io/mindustry_save_file/save_file_codec.dart';
import 'package:copper_launcher/util/io/mindustry_save_file/settings_bin_codec.dart';
import 'package:hjson_dart/hjson_dart.dart';
import 'package:path/path.dart' as p;
import 'package:properties/properties.dart';

/// 可识别的资源类型
enum ResourceType {
  /// Mindustry 游戏 jar/apk
  mindustry,

  /// Mod (jar/zip 内含 mod.json 或 mod.hjson)
  mod,

  /// 地图存档 (.msav)
  mapSave,

  /// 蓝图 (.msch)
  schematic,

  /// 设置文件 (settings.bin)
  settings,
}

/// 底层文件格式
enum FileFormat {
  /// ZIP/JAR 压缩包
  zip,

  /// zlib 压缩的 MSAV 地图存档
  msav,

  /// msch 蓝图文件
  msch,

  /// 二进制文件 (settings.bin 等)
  bin,

  /// 未知格式
  other,
}

/// 统一文件读取器 — 通过文件头字节识别类型，解析元数据，支持导入
///
/// ```dart
/// final reader = await FileReader.fromPath(path);
/// print(reader.type);   // ResourceType.mod
/// print(reader.meta);   // {displayName: ..., version: ...}
/// await reader.importTo('/dest/dir');
/// ```
class FileReader {
  /// 源文件路径
  final String path;

  /// 文件名（含扩展名）
  final String fileName;

  /// 识别出的资源类型，无法识别时为 null
  final ResourceType? type;

  /// 底层文件格式
  final FileFormat fileFormat;

  /// 解析出的元数据
  final Map<String, dynamic>? meta;

  /// Mod 的 icon.png 图片字节
  final Uint8List? modIcon;

  FileReader._({
    required this.path,
    required this.fileName,
    required this.type,
    required this.fileFormat,
    required this.meta,
    this.modIcon,
  }) {
    meta?['path'] = path;
  }

  // ── 工厂：从路径创建 ──

  /// 读取并解析文件，返回带元数据的 [FileReader]；
  /// 若文件不存在或无法读取，返回 `type=null, meta=null` 的空实例
  static Future<FileReader> fromPath(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      return FileReader._(
        path: path,
        fileName: p.basename(path),
        type: null,
        fileFormat: FileFormat.other,
        meta: null,
      );
    }

    final bytes = await file.readAsBytes();
    return _fromBytes(bytes, path);
  }

  /// 从字节数组解析
  ///
  /// 命中类型后**再尝试用对应 meta 构建**（如 [MindustryMeta.fromJson]），
  /// 构建失败则判定「不是该类型」，落到下一候选 / 最终 type=null——
  /// 避免"能匹配文件但内容不符"被误分类后在调用处抛错
  static FileReader _fromBytes(Uint8List bytes, String path) {
    final fileName = p.basename(path);
    final header = bytes.length >= 8 ? bytes.sublist(0, 8) : bytes;

    // 优先检查 MSAV（zlib 头）
    final mapMeta = _tryMapMeta(bytes, header);
    if (mapMeta != null && _tryBuild(() => MapSave.fromJson(mapMeta)) != null) {
      return FileReader._(
        path: path,
        fileName: fileName,
        type: ResourceType.mapSave,
        fileFormat: FileFormat.msav,
        meta: mapMeta,
      );
    }

    // 检查 msch 蓝图
    final schemMeta = _trySchematicMeta(bytes, header);
    if (schemMeta != null &&
        _tryBuild(() => Schematic.fromJson(schemMeta)) != null) {
      return FileReader._(
        path: path,
        fileName: fileName,
        type: ResourceType.schematic,
        fileFormat: FileFormat.msch,
        meta: schemMeta,
      );
    }

    // 检查 settings.bin
    final settingsMeta = _trySettingsMeta(bytes, header);
    if (settingsMeta != null) {
      return FileReader._(
        path: path,
        fileName: fileName,
        type: ResourceType.settings,
        fileFormat: FileFormat.bin,
        meta: settingsMeta,
      );
    }

    // 检查 ZIP/JAR
    if (_isZip(header)) {
      final modResult = _tryModMeta(bytes);
      if (modResult != null &&
          _tryBuild(() => Mod.fromJson(modResult.meta, icon: modResult.icon)) !=
              null) {
        return FileReader._(
          path: path,
          fileName: fileName,
          type: ResourceType.mod,
          fileFormat: FileFormat.zip,
          meta: modResult.meta,
          modIcon: modResult.icon,
        );
      }

      final gameMeta = _tryGameMeta(bytes, path: path);
      if (gameMeta != null &&
          _tryBuild(() => MindustryFileMeta.fromJson(gameMeta)) != null) {
        return FileReader._(
          path: path,
          fileName: fileName,
          type: ResourceType.mindustry,
          fileFormat: FileFormat.zip,
          meta: gameMeta,
        );
      }
    }

    // 无法识别
    return FileReader._(
      path: path,
      fileName: fileName,
      type: null,
      fileFormat: FileFormat.other,
      meta: null,
    );
  }

  /// 尝试执行构建，失败返回 null（用于"命中但内容不符"的容错）
  static T? _tryBuild<T>(T Function() build) {
    try {
      return build();
    } catch (e) {
      return null;
    }
  }

  // ── 导入操作 ──

  /// 将文件复制到目标目录；
  /// [destDirPath] 目标目录路径；
  /// [overwrite] 是否覆盖同名文件，默认 false；
  /// 返回复制后的完整路径，若不成功返回 null
  Future<String?> importTo(String destDirPath, {bool overwrite = false}) async {
    try {
      final dir = Directory(destDirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final destPath = p.join(destDirPath, fileName);
      final destFile = File(destPath);

      if (await destFile.exists()) {
        if (!overwrite) return null;
        await destFile.delete();
      }

      await File(path).copy(destPath);
      return destPath;
    } catch (_) {
      return null;
    }
  }

  // ═══════════════════════════════════════════
  // 头部检测
  // ═══════════════════════════════════════════

  static bool _isZip(Uint8List header) {
    // PK\x03\x04
    return header.length >= 4 &&
        header[0] == 0x50 &&
        header[1] == 0x4B &&
        header[2] == 0x03 &&
        header[3] == 0x04;
  }

  static bool _isZlib(Uint8List header) {
    // 78 01 / 78 5E / 78 9C / 78 DA
    return header.length >= 2 &&
        header[0] == 0x78 &&
        (header[1] == 0x01 ||
            header[1] == 0x5E ||
            header[1] == 0x9C ||
            header[1] == 0xDA);
  }

  static bool _isMsch(Uint8List header) {
    // 'msch' = 6D 73 63 68
    return header.length >= 4 &&
        header[0] == 0x6D &&
        header[1] == 0x73 &&
        header[2] == 0x63 &&
        header[3] == 0x68;
  }

  // ═══════════════════════════════════════════
  // 各类型解析
  // ═══════════════════════════════════════════

  /// 尝试解析为 .msav 地图存档
  static Map<String, dynamic>? _tryMapMeta(Uint8List bytes, Uint8List header) {
    if (!_isZlib(header)) return null;
    try {
      return SaveFileCodec.decodeMapMeta(bytes);
    } catch (_) {
      return null;
    }
  }

  /// 尝试解析为 .msch 蓝图
  static Map<String, dynamic>? _trySchematicMeta(
    Uint8List bytes,
    Uint8List header,
  ) {
    if (!_isMsch(header)) return null;
    try {
      return SaveFileCodec.decodeSchematic(bytes);
    } catch (_) {
      return null;
    }
  }

  /// 尝试解析为 settings.bin
  static Map<String, dynamic>? _trySettingsMeta(
    Uint8List bytes,
    Uint8List header,
  ) {
    // settings.bin 前 2 字节可能是 00 00 或 zlib 头 (78 xx)；
    // 不足 2 字节（空文件 / 中断的下载残留）认不出来，直接判不是
    final looksLikeSettings =
        _isZlib(header) ||
        (header.length >= 2 && header[0] == 0x00 && header[1] == 0x00);
    if (!looksLikeSettings) {
      return null;
    }
    try {
      final data = SettingsBinCodec.decode(bytes);
      // 只提取常见的用户可读设置项作为元数据
      return {
        'locale': data['locale'] ?? 'default',
        'uiscale': data['uiscale'] ?? 100,
        'fpscap': data['fpscap'] ?? 240,
        'lastBuild': data['lastBuild'] ?? 0,
      };
    } catch (_) {
      return null;
    }
  }

  /// 返回 `(meta, icon)` —— meta 为 mod 元数据，icon 为 icon.png 原始字节
  ///
  /// 原版模组的元数据是 `mod.json` / `mod.hjson`（字段平铺）；
  /// Copper 原生模组是 `copper.mod.json` / `copper.mod.hjson`，结构为
  /// `{ "version": 1, "meta": { … } }` —— 这里把 `meta` 摊平，让上层的 [Mod]
  /// 用同一套字段读，并打上 `copper` 标记
  static ({Map<String, dynamic> meta, Uint8List? icon})? _tryModMeta(
    Uint8List bytes,
  ) {
    try {
      const mindustryMetaNames = ['mod.json', 'mod.hjson'];
      const copperMetaNames = ['copper.mod.json', 'copper.mod.hjson'];

      final archive = ZipDecoder().decodeBytes(bytes);
      final archiveFiles = archive.files.cast<ArchiveFile?>();
      final modFile = archiveFiles.firstWhere((f) {
        if (f == null) return false;
        final parts = f.name.split('/');
        if (parts.length > 2) return false;
        final name = parts.last;
        return mindustryMetaNames.contains(name) ||
            copperMetaNames.contains(name);
      }, orElse: () => null);

      if (modFile == null) return null;

      final content = utf8.decode(
        modFile.content as List<int>,
        allowMalformed: true,
      );
      final decoded =
          hjsonDecode(content, strict: false) as Map<String, dynamic>;
      final isCopper = copperMetaNames.contains(modFile.name.split('/').last);
      final Map<String, dynamic> map;
      if (isCopper) {
        final copperMeta =
            (decoded['meta'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
        map = {
          ...copperMeta,
          'copper': true,
          //Copper 模组必须有 Java 主类，不用再探测
          'java': true,
        };
      } else {
        map = decoded;
      }
      map['type'] = 'mod';

      // 依赖：Copper 那边是「id → 版本过滤」的对象，原版是数组；统一成 id 列表；
      // Copper 的 mindustry / loader 是保留 id（游戏本体、加载器版本要求），
      // 不是模组依赖，取出来单独放
      final dependencies = map['dependencies'];
      if (dependencies is Map) {
        final modIds = <String>[];
        for (final entry in dependencies.entries) {
          final id = '${entry.key}';
          if (id == 'mindustry') {
            map['gameVersionFilter'] = entry.value;
          } else if (id != 'loader') {
            modIds.add(id);
          }
        }
        map['dependencies'] = modIds;
      } else if (dependencies == null) {
        map['dependencies'] = const <String>[];
      }

      // 冲突：Copper 独有的「id → 版本过滤」对象，摊平成 id 列表
      // （加载器把它和依赖一起解析，区别是命中即拒绝加载）
      final conflicts = map['conflicts'];
      if (conflicts is Map) {
        map['conflicts'] = conflicts.keys
            .map((id) => '$id')
            .where((id) => id != 'mindustry' && id != 'loader')
            .toList();
      } else if (conflicts == null) {
        map['conflicts'] = const <String>[];
      }

      // 提取 icon.png 图片字节
      Uint8List? iconBytes;
      final iconFile = archiveFiles.firstWhere(
        (f) =>
            f != null &&
            f.name.split('/').last == 'icon.png' &&
            f.name.split('/').length <= 2,
        orElse: () => null,
      );
      if (iconFile != null) {
        iconBytes = Uint8List.fromList(iconFile.content as List<int>);
      }

      // 检测 Java mod（原版）：有 META-INF/ 目录、有 .class 文件、或 mod.json 里有 main
      if (!isCopper) {
        final isJava =
            archiveFiles.any((f) {
              if (f == null) return false;
              final name = f.name;
              return name.startsWith('META-INF/') || name.endsWith('.class');
            }) ||
            map.containsKey('main');
        if (isJava) map['java'] = true;
      }

      return (meta: map, icon: iconBytes);
    } catch (e) {
      return null;
    }
  }

  /// 从 ZIP/JAR/APK 中解析游戏版本元数据（查找 version.properties）
  ///
  /// 不写死官方包名或签名：对于不含标准 `version.properties` 的第三方/魔改安卓客户端 APK
  ///（如 MindustryX 等），只要包内含 `AndroidManifest.xml` 与 `classes*.dex`，也按有效
  /// APK 识别并补默认元数据字段，交给 `android-wrapper` 运行。
  static Map<String, dynamic>? _tryGameMeta(
    Uint8List bytes, {
    required String path,
  }) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);

      // 先找根目录的 version.properties
      var file = archive.findFile('version.properties');
      // 再找 assets/version.properties（安卓 APK 常见落点）
      file ??= archive.findFile('assets/version.properties');

      final isApk = path.trim().toLowerCase().endsWith('.apk');
      if (file != null) {
        final props = Properties.fromString(
          utf8.decode(file.content as List<int>, allowMalformed: true),
        );
        final meta = jsonDecode(props.toJSON()) as Map<String, dynamic>;
        meta['type'] = 'mindustry';
        if (isApk) {
          meta['number'] ??= '';
          meta['build'] ??= '';
          meta['modifier'] ??= 'release';
        }
        return meta;
      }

      if (isApk) {
        final hasManifest = archive.findFile('AndroidManifest.xml') != null;
        final hasDex = archive.files.any(
          (entry) =>
              entry.name.startsWith('classes') && entry.name.endsWith('.dex'),
        );
        if (hasManifest && hasDex) {
          return <String, dynamic>{
            'type': 'mindustry',
            'number': '',
            'build': '',
            'modifier': 'apk',
          };
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── 类型化 getter ──

  MapSave? get mapSave => type == ResourceType.mapSave && meta != null
      ? _tryBuild(() => MapSave.fromJson(meta!))
      : null;

  Schematic? get schematic => type == ResourceType.schematic && meta != null
      ? _tryBuild(() => Schematic.fromJson(meta!))
      : null;

  Mod? get mod => type == ResourceType.mod && meta != null
      ? _tryBuild(() => Mod.fromJson(meta!, icon: modIcon))
      : null;

  MindustryFileMeta? get mindustry =>
      type == ResourceType.mindustry && meta != null
      ? _tryBuild(() => MindustryFileMeta.fromJson(meta!))
      : null;

  @override
  String toString() =>
      'FileReader($fileName, type=$type, meta=${meta?.keys.join(',')})';
}
