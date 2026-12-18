import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// 按游戏版本导出的蓝图预览资产包
///
/// 目录：`content.json` + `classes.json` + `icons/` + `parts/`
/// 图标来自对应版本 `.jar` 的 atlas；`parts` 是绘制规则需要的原始 region
class BlueprintAssetPack {
  BlueprintAssetPack._({
    required this.packDirPath,
    required this.versionLabel,
    required this.blocks,
    required this.blockIconPaths,
    required this.itemIconPaths,
    required this.liquidIconPaths,
    required this.itemNamesById,
    required this.liquidNamesById,
    required this.itemColorsById,
    required this.liquidColorsById,
    required this.centerIconPath,
    required this.crossIconPath,
    required this.partsDirPath,
    required this.canvases,
  });

  final String packDirPath;

  /// 版本标识，仅用于缓存键与调试
  final String versionLabel;

  final Map<String, BlueprintBlockInfo> blocks;
  final Map<String, String> blockIconPaths;
  final Map<String, String> itemIconPaths;
  final Map<String, String> liquidIconPaths;
  final Map<int, String> itemNamesById;
  final Map<int, String> liquidNamesById;
  final Map<int, int> itemColorsById;
  final Map<int, int> liquidColorsById;
  final String? centerIconPath;
  final String? crossIconPath;
  final String partsDirPath;

  /// canvas / large-canvas 的调色板与几何（导出文件 canvas.json）
  final Map<String, BlueprintCanvasInfo> canvases;

  final Map<String, ui.Image?> _regionImages = {};
  final Map<String, ui.Size?> _regionSizes = {};
  final Map<String, ui.Image?> _blockIconImages = {};

  static Future<BlueprintAssetPack> load(String packDirPath) async {
    final contentDecoded = jsonDecode(
      await File('$packDirPath/content.json').readAsString(),
    );
    if (contentDecoded is! Map<String, dynamic>) {
      throw const FormatException('Blueprint content.json must be a JSON object');
    }
    final content = contentDecoded;
    final metaFile = File('$packDirPath/meta.json');
    final metaDecoded = metaFile.existsSync()
        ? jsonDecode(await metaFile.readAsString())
        : null;
    final meta = metaDecoded is Map<String, dynamic>
        ? metaDecoded
        : const <String, dynamic>{};

    final classes = <String, Map<String, dynamic>>{};
    final classesFile = File('$packDirPath/classes.json');
    if (classesFile.existsSync()) {
      final raw = jsonDecode(await classesFile.readAsString());
      final classList = raw is Map<String, dynamic> ? raw['classes'] : null;
      if (classList is List) {
        for (final entry in classList) {
          if (entry is! Map<String, dynamic>) continue;
          final name = entry['name'];
          if (name is String) classes[name] = entry;
        }
      }
    }

    final canvases = <String, BlueprintCanvasInfo>{};
    final canvasFile = File('$packDirPath/canvas.json');
    if (canvasFile.existsSync()) {
      final raw = jsonDecode(await canvasFile.readAsString());
      final canvasList = raw is Map<String, dynamic> ? raw['canvases'] : null;
      if (canvasList is List) {
        for (final entry in canvasList) {
          if (entry is! Map<String, dynamic>) continue;
          final name = entry['name'];
          final size = entry['size'];
          final canvasSize = entry['canvasSize'];
          final bitsPerPixel = entry['bitsPerPixel'];
          final padding = entry['padding'];
          final palette = entry['palette'];
          if (name is! String ||
              size is! num ||
              canvasSize is! num ||
              bitsPerPixel is! num ||
              padding is! num ||
              palette is! List) {
            continue;
          }
          canvases[name] = BlueprintCanvasInfo(
            name: name,
            size: size.toInt(),
            canvasSize: canvasSize.toInt(),
            bitsPerPixel: bitsPerPixel.toInt(),
            padding: padding.toDouble(),
            palette: palette.whereType<num>().map((v) => v.toInt()).toList(),
          );
        }
      }
    }

    final blocks = <String, BlueprintBlockInfo>{};
    final blockList = content['blocks'];
    if (blockList is! List) {
      throw const FormatException('Blueprint content.json missing blocks list');
    }
    for (final entry in blockList) {
      if (entry is! Map<String, dynamic>) continue;
      final name = entry['name'];
      if (name is! String) continue;
      final block = entry;
      final draw = classes[name];
      blocks[name] = BlueprintBlockInfo(
        name: name,
        size: (block['size'] as num?)?.toInt() ?? 1,
        type: block['type'] as String? ?? '',
        rotate: block['rotate'] as bool? ?? false,
        rotateDraw: block['rotateDraw'] as bool? ?? false,
        mapColor: _parseColor(block['mapColor'] as String?),
        regionRuleClass: (draw?['drawPlanRegion'] as String?) ?? '',
        configRuleClass: (draw?['drawPlanConfig'] as String?) ?? '',
        configTopRuleClass: (draw?['drawPlanConfigTop'] as String?) ?? '',
        classChain: (draw?['chain'] as List<dynamic>? ?? const [])
            .cast<String>(),
        hasItems: block['hasItems'] as bool? ?? false,
        hasLiquids: block['hasLiquids'] as bool? ?? false,
        outputsLiquid: block['outputsLiquid'] as bool? ?? false,
        acceptsItems: block['acceptsItems'] as bool? ?? false,
        noSideBlend: block['noSideBlend'] as bool? ?? false,
        isDuct: block['isDuct'] as bool? ?? false,
        squareSprite: block['squareSprite'] as bool? ?? false,
      );
    }

    return BlueprintAssetPack._(
      packDirPath: packDirPath,
      versionLabel: (meta['version'] as String?) ?? 'unknown',
      blocks: blocks,
      blockIconPaths: _indexIcons('$packDirPath/icons/block'),
      itemIconPaths: _indexIcons('$packDirPath/icons/item'),
      liquidIconPaths: _indexIcons('$packDirPath/icons/liquid'),
      itemNamesById: _indexContentNames(content['items'] as List<dynamic>),
      liquidNamesById: _indexContentNames(content['liquids'] as List<dynamic>),
      itemColorsById: _indexContentColors(content['items'] as List<dynamic>),
      liquidColorsById: _indexContentColors(
        content['liquids'] as List<dynamic>,
      ),
      centerIconPath: _iconPath(packDirPath, 'generic', 'center'),
      crossIconPath: _iconPath(packDirPath, 'generic', 'cross'),
      partsDirPath: '$packDirPath/parts',
      canvases: canvases,
    );
  }

  String? itemNameOfId(int id) => itemNamesById[id];

  String? liquidNameOfId(int id) => liquidNamesById[id];

  int? itemColorOfId(int id) => itemColorsById[id];

  int? liquidColorOfId(int id) => liquidColorsById[id];

  Uint8List? centerIconBytes() => _readBytes(centerIconPath);

  Uint8List? crossIconBytes() => _readBytes(crossIconPath);

  BlueprintBlockInfo? block(String name) => blocks[name];

  BlueprintCanvasInfo? canvas(String name) => canvases[name];

  /// 按需解码绘制规则用到的 region
  Future<void> ensureRegions(Iterable<String> names) async {
    for (final name in names) {
      if (_regionImages.containsKey(name)) continue;
      if (name.startsWith('block-icon:')) {
        final blockName = name.substring('block-icon:'.length);
        if (!_blockIconImages.containsKey(blockName)) {
          final bytes = blockIconBytes(blockName);
          _blockIconImages[blockName] = bytes == null
              ? null
              : await _decode(bytes);
        }
        continue;
      }
      final file = File('$partsDirPath/$name.png');
      _regionImages[name] = file.existsSync()
          ? await _decode(file.readAsBytesSync())
          : null;
    }
  }

  ui.Image? decodedRegion(String name) => _regionImages[name];

  ui.Image? decodedBlockIcon(String name) => _blockIconImages[name];

  /// 释放已解码的 region 与方块图标
  ///
  /// 包按需缓存解码结果，换版本或退出预览时由持有者调一次
  void dispose() {
    for (final image in _regionImages.values) {
      image?.dispose();
    }
    for (final image in _blockIconImages.values) {
      image?.dispose();
    }
    _regionImages.clear();
    _blockIconImages.clear();
  }

  /// region 原始像素尺寸，从 PNG 头读，不需要完整解码
  ui.Size? regionSize(String name) {
    if (_regionSizes.containsKey(name)) return _regionSizes[name];
    final file = File('$partsDirPath/$name.png');
    if (!file.existsSync()) {
      _regionSizes[name] = null;
      return null;
    }
    final bytes = file.readAsBytesSync();
    final size = _pngSize(bytes);
    _regionSizes[name] = size;
    return size;
  }

  Uint8List? blockIconBytes(String blockName) {
    final path = blockIconPaths[blockName];
    if (path == null) return null;
    return File(path).readAsBytesSync();
  }

  Uint8List? itemIconBytes(String itemName) {
    final path = itemIconPaths[itemName];
    if (path == null) return null;
    return File(path).readAsBytesSync();
  }

  Uint8List? liquidIconBytes(String liquidName) {
    final path = liquidIconPaths[liquidName];
    if (path == null) return null;
    return File(path).readAsBytesSync();
  }

  /// 解码一张 PNG；编解码器用完即还，图像由包缓存持有
  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  static ui.Size? _pngSize(Uint8List bytes) {
    if (bytes.length < 24) return null;
    final data = ByteData.sublistView(bytes, 16, 24);
    return ui.Size(data.getUint32(0).toDouble(), data.getUint32(4).toDouble());
  }

  static Map<String, String> _indexIcons(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return const {};
    final icons = <String, String>{};
    for (final entity in dir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.png')) continue;
      final name = entity.uri.pathSegments.last.replaceAll('.png', '');
      icons[name] = entity.path;
    }
    return icons;
  }

  static int? _parseColor(String? hex) {
    if (hex == null || hex.length < 6) return null;
    final value = int.tryParse(hex.substring(0, 6), radix: 16);
    return value == null ? null : 0xFF000000 | value;
  }

  static Uint8List? _readBytes(String? path) {
    if (path == null) return null;
    final file = File(path);
    return file.existsSync() ? file.readAsBytesSync() : null;
  }

  static String? _iconPath(String packDirPath, String kind, String name) {
    final file = File('$packDirPath/icons/$kind/$name.png');
    return file.existsSync() ? file.path : null;
  }

  static Map<int, int> _indexContentColors(List<dynamic> entries) {
    final colors = <int, int>{};
    for (final entry in entries) {
      final content = entry as Map<String, dynamic>;
      final id = (content['id'] as num?)?.toInt();
      final color = _parseColor(content['color'] as String?);
      if (id != null && color != null) colors[id] = color;
    }
    return colors;
  }

  static Map<int, String> _indexContentNames(List<dynamic> entries) {
    final names = <int, String>{};
    for (final entry in entries) {
      final content = entry as Map<String, dynamic>;
      final id = (content['id'] as num?)?.toInt();
      final name = content['name'] as String?;
      if (id != null && name != null) names[id] = name;
    }
    return names;
  }
}

class BlueprintBlockInfo {
  const BlueprintBlockInfo({
    required this.name,
    required this.size,
    required this.type,
    required this.rotate,
    required this.rotateDraw,
    required this.mapColor,
    required this.regionRuleClass,
    required this.configRuleClass,
    required this.configTopRuleClass,
    required this.classChain,
    required this.hasItems,
    required this.hasLiquids,
    required this.outputsLiquid,
    required this.acceptsItems,
    required this.noSideBlend,
    required this.isDuct,
    required this.squareSprite,
  });

  final String name;
  final int size;

  /// 类 simpleName；匿名子类为空
  final String type;
  final bool rotate;
  final bool rotateDraw;
  final int? mapColor;

  /// 官方 `drawPlanRegion` 的声明类全名
  final String regionRuleClass;

  /// 官方 `drawPlanConfig` 的声明类全名
  final String configRuleClass;

  /// 官方 `drawPlanConfigTop` 的声明类全名
  final String configTopRuleClass;

  /// 类继承链（自身 → Block）
  final List<String> classChain;

  /// 连接/自动拼接判定用的方块标记
  final bool hasItems;
  final bool hasLiquids;
  final bool outputsLiquid;
  final bool acceptsItems;
  final bool noSideBlend;
  final bool isDuct;
  final bool squareSprite;
}

/// CanvasBlock 的调色板与像素网格参数
class BlueprintCanvasInfo {
  const BlueprintCanvasInfo({
    required this.name,
    required this.size,
    required this.canvasSize,
    required this.bitsPerPixel,
    required this.padding,
    required this.palette,
  });

  final String name;
  final int size;
  final int canvasSize;
  final int bitsPerPixel;
  final double padding;

  /// ARGB 颜色，索引即像素值
  final List<int> palette;
}
