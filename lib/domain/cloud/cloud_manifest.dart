import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/mindustry_save_file/settings_bin_codec.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// 云存档里的一类小文件
enum CloudCategory {
  save('saves', '存档'),
  map('maps', '地图'),
  schematic('schematics', '蓝图'),
  preview('previews', '预览图'),

  /// `settings.bin` 整份同步（folder 为空 = 数据目录根下）
  ///
  /// **绝不自己改这个文件**：键位 / UI / 存档标题（游戏把标题记在 `save-<文件名>-name`）
  /// 都在里面，我们的编解码器一旦有出入就会把玩家设置改坏 —— 当普通文件逐字节同步
  settings('', '设置');

  const CloudCategory(this.folder, this.label);

  /// 数据目录下的目录名，也是云包里的目录名（[settings] 为空 = 根下）
  final String folder;
  final String label;

  /// 云包里的条目名（根下的条目不带前缀）
  static String entryNameOf(CloudCategory category, String name) =>
      category.folder.isEmpty ? name : '${category.folder}/$name';
}

/// 服务端 manifest 快照的文件项（数据目录内相对路径）
class CloudSaveManifestFile {
  const CloudSaveManifestFile({
    required this.path,
    required this.size,
    required this.sha256,
  });

  final String path;
  final int size;
  final String sha256;

  Map<String, dynamic> toJson() => {
    'path': path,
    'size': size,
    'sha256': sha256,
  };

  factory CloudSaveManifestFile.fromJson(Map<String, dynamic> json) =>
      CloudSaveManifestFile(
        path: '${json['path'] ?? ''}',
        size: json['size'] is int ? json['size'] as int : 0,
        sha256: '${json['sha256'] ?? ''}',
      );
}

/// 文件级快照的清单；与整包 zip 的 `CloudManifest` 分开，字段按服务端契约来
class CloudSaveManifestPayload {
  const CloudSaveManifestPayload({
    this.format = 'copper-save-manifest-v1',
    required this.files,
    this.game,
    this.save,
    this.mods = const [],
    this.snapshotId,
    this.revision,
    this.size,
    this.sha256,
    this.createdAt,
  });

  static const formatName = 'copper-save-manifest-v1';

  final String format;
  final List<CloudSaveManifestFile> files;
  final Map<String, dynamic>? game;
  final Map<String, dynamic>? save;
  final List<Map<String, dynamic>> mods;
  final String? snapshotId;
  final int? revision;
  final int? size;
  final String? sha256;
  final DateTime? createdAt;

  int get totalBytes => files.fold(0, (sum, file) => sum + file.size);

  Map<String, dynamic> toJson() => {
    'format': format,
    'files': [for (final file in files) file.toJson()],
    if (game != null) 'game': game,
    if (save != null) 'save': save,
    if (mods.isNotEmpty) 'mods': mods,
  };

  factory CloudSaveManifestPayload.fromJson(Map<String, dynamic> json) {
    return CloudSaveManifestPayload(
      format: '${json['format'] ?? formatName}',
      files: [
        for (final item in (json['files'] as List? ?? const []))
          if (item is Map)
            CloudSaveManifestFile.fromJson(item.cast<String, dynamic>()),
      ],
      game: (json['game'] as Map?)?.cast<String, dynamic>(),
      save: (json['save'] as Map?)?.cast<String, dynamic>(),
      mods: [
        for (final item in (json['mods'] as List? ?? const []))
          if (item is Map) item.cast<String, dynamic>(),
      ],
      snapshotId: json['snapshot_id'] as String?,
      revision: json['revision'] is int ? json['revision'] as int : null,
      size: json['size'] is int ? json['size'] as int : null,
      sha256: json['sha256'] as String?,
      createdAt: DateTime.tryParse('${json['created_at']}'),
    );
  }
}

/// 云端包对应的游戏版本：一个 tag 一个包
///
/// 恢复时靠它判断「本机有没有这个版本」、并做兼容性提示（配合包里的 mod 清单）
class CloudGameInfo {
  const CloudGameInfo({
    required this.tag,
    required this.release,
    this.build,
    this.isBe = false,
    this.loaderVersion,
    this.bodyFormat,
    this.usesCopperLoader = false,
    this.isDesktopOrigin = false,
  });

  /// 启动器内部的 tag（`v8 Build 160.5`）；判版本以 [release] 为准
  final String tag;

  /// 官方发布号（`v160.5`）或 BE 的构建号（`27898`）
  final String release;

  /// 写这份存档的游戏 build
  final int? build;
  final bool isBe;

  /// 走 Copper 加载器时的 loader 版本（跟包里的 mod 一起决定能不能开）
  final String? loaderVersion;

  /// 上传该云存档时的本体文件类型（`jar` / `apk`）；旧包缺失时为 null
  final GameBodyFormat? bodyFormat;

  /// 是否通过 CopperLoader 启动（移动端需走安卓桥 + `.jar`）
  final bool usesCopperLoader;

  /// 该标记是否来自桌面端上传（桌面端只有 `.jar`，不代表移动端必须走桥）
  final bool isDesktopOrigin;

  /// 是否依赖 CopperLoader（显式标记或带有 loaderVersion）
  bool get requiresCopperLoader =>
      usesCopperLoader || (loaderVersion?.trim().isNotEmpty ?? false);

  factory CloudGameInfo.fromVersion(
    Mindustry version, {
    bool? isDesktopOrigin,
  }) => CloudGameInfo(
    tag: version.tag,
    release: version.release,
    build: version.versionNumber ?? version.releaseInt,
    isBe: version.isBe,
    loaderVersion: LoaderLibraryVersion.of(version),
    bodyFormat: version.bodyFormat,
    usesCopperLoader: version.isViaLoader,
    isDesktopOrigin:
        isDesktopOrigin ?? (!Platform.isAndroid && !Platform.isIOS),
  );

  Map<String, dynamic> toJson() => {
    'release': release,
    if (build != null) 'build': build,
    'isBe': isBe,
    if (loaderVersion != null) 'loaderVersion': loaderVersion,
    if (bodyFormat != null) 'bodyFormat': bodyFormat!.wire,
    if (usesCopperLoader) 'usesCopperLoader': true,
    if (isDesktopOrigin) 'isDesktopOrigin': true,
  };

  factory CloudGameInfo.fromJson(Map<String, dynamic> json) {
    final loaderVersion = json['loaderVersion'] as String?;
    return CloudGameInfo(
      tag: '${json['tag'] ?? ''}',
      release: '${json['release'] ?? ''}',
      build: json['build'] is int ? json['build'] as int : null,
      isBe: json['isBe'] == true,
      loaderVersion: loaderVersion,
      bodyFormat: GameBodyFormat.tryParse(
        json['bodyFormat'] ?? json['body_format'],
      ),
      usesCopperLoader:
          json['usesCopperLoader'] == true ||
          (loaderVersion?.trim().isNotEmpty ?? false),
      isDesktopOrigin: json['isDesktopOrigin'] == true,
    );
  }
}

/// 包里的一个文件（存档 / 地图 / 蓝图 / 预览图）
class CloudFileEntry {
  CloudFileEntry({
    required this.category,
    required this.name,
    required this.size,
    required this.sha256,
    this.relativePath,
    this.meta,
    this.included = true,
  });

  final CloudCategory category;

  /// 文件名（含扩展名）—— 游戏侧就是拿名字当身份，没有 UUID
  ///
  /// 普通文件是分类目录内的相对路径（递归后可能是 `sectors/0.msav`）；
  /// 嵌套数据根（如 `finalCampaign/`）用 [relativePath] 覆盖完整路径
  final String name;

  /// 数据目录内的完整相对路径；为 null 时等价于 `分类目录/name`
  final String? relativePath;

  final int size;
  final String sha256;

  /// 包内 / 数据目录内的实际相对路径
  String get entryPath =>
      relativePath ?? CloudCategory.entryNameOf(category, name);

  /// 能解析出来的元数据（存档/地图给 `MapSave.fromJson`，蓝图尽力而为）
  final Map<String, dynamic>? meta;

  /// 用户勾选：这次要不要进云
  bool included;

  /// 存档/地图的元数据；读不出来返回 null
  MapSave? get mapSave {
    final values = meta;
    if (values == null) return null;
    try {
      return MapSave.fromJson(values);
    } catch (_) {
      return null;
    }
  }

  /// 游戏自己写的存档时刻（判新旧用这个，别看文件 mtime）
  DateTime? get savedAt {
    final millis = mapSave?.saved ?? 0;
    if (millis <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Map<String, dynamic> toJson() => {
    'category': category.name,
    'name': name,
    if (relativePath != null) 'relativePath': relativePath,
    'size': size,
    'sha256': sha256,
    if (meta != null) 'meta': meta,
    if (!included) 'included': false,
  };

  factory CloudFileEntry.fromJson(Map<String, dynamic> json) => CloudFileEntry(
    category: CloudCategory.values.firstWhere(
      (value) => value.name == json['category'],
      orElse: () => CloudCategory.save,
    ),
    name: '${json['name'] ?? ''}',
    relativePath: json['relativePath'] as String?,
    size: json['size'] is int ? json['size'] as int : 0,
    sha256: '${json['sha256'] ?? ''}',
    meta: (json['meta'] as Map?)?.cast<String, dynamic>(),
    included: json['included'] != false,
  );
}

/// 包里的一个模组
///
/// **默认只记清单不传字节**：能从启动器现有下载链路（官方仓库 / 作者仓库）拿回来的，
/// 记 `{内部名, 版本, 文件名, sha256}` 就够；拿不回来的（私有 / 已下架）才需要
/// [includeBytes] 随包带字节
class CloudModEntry {
  CloudModEntry({
    required this.fileName,
    required this.size,
    required this.sha256,
    required this.isCopper,
    this.internalName,
    this.displayName,
    this.version,
    this.enabled,
    this.source,
    this.includeBytes = false,
  });

  final String fileName;
  final int size;
  final String sha256;

  /// Copper 原生模组（`copper/mods/`）还是原版模组（`mods/`）
  final bool isCopper;

  /// 与 Mindustry settings 键 `mod-<内部名>-enabled` 对齐
  final String? internalName;
  final String? displayName;
  final String? version;

  /// 打包时它在本地是不是启用着（要跟着云包走，否则恢复出来「装了但没生效」）
  final bool? enabled;

  /// 模组自己的来源（jar 内 `mod.hjson` 的 `repo` 字段，形如 `作者/仓库`）
  ///
  /// 恢复后「一键补全缺的模组」要靠它才知道去哪儿下 —— 光有显示名对不上：
  /// 官方列表里同名不同仓库的有 6 对；模组没写 `repo` 时是 null，
  /// 那种只能提示用户自己装（或按名字去官方列表里碰运气）
  final String? source;

  /// 是否随包带字节（私有模组只能这样备份）
  bool includeBytes;

  /// 带来源链接的模组恢复时能按链接重新装上，字节不必随包带
  bool get hasSourceLink => (source ?? '').trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'fileName': fileName,
    'size': size,
    'sha256': sha256,
    'isCopper': isCopper,
    if (internalName != null) 'internalName': internalName,
    if (displayName != null) 'displayName': displayName,
    if (version != null) 'version': version,
    if (enabled != null) 'enabled': enabled,
    if (source != null && source!.isNotEmpty) 'source': source,
    if (includeBytes) 'includeBytes': true,
  };

  factory CloudModEntry.fromJson(Map<String, dynamic> json) => CloudModEntry(
    fileName: '${json['fileName'] ?? ''}',
    size: json['size'] is int ? json['size'] as int : 0,
    sha256: '${json['sha256'] ?? ''}',
    isCopper: json['isCopper'] == true,
    internalName: json['internalName'] as String?,
    displayName: json['displayName'] as String?,
    version: json['version'] as String?,
    enabled: json['enabled'] is bool ? json['enabled'] as bool : null,
    source: json['source'] as String?,
    includeBytes: json['includeBytes'] == true,
  );
}

/// 一份可同步的清单：**一个游戏版本 tag + 它的资源（存档 / 地图 / 蓝图 / 模组）**
///
/// 只描述「有什么、多大、什么哈希、谁的版本」，不含字节 —— 打包/上传按它来，
/// 恢复也按它落地（文件按 [CloudFileEntry.sha256] 校验，模组按 [CloudModEntry] 补齐）
class CloudManifest {
  CloudManifest({
    required this.game,
    required this.exportedAt,
    required this.deviceName,
    this.account,
    this.cloudSignature,
    this.boundTag,
    this.profileKind = 'instance',
    this.isIsolated = true,
    List<CloudFileEntry>? files,
    List<CloudModEntry>? mods,
    Map<String, bool>? modStates,
  }) : files = files ?? [],
       mods = mods ?? [],
       modStates = modStates ?? {};

  /// 容器格式版本：以后改结构就靠它做兼容
  static const formatVersion = 2;

  final CloudGameInfo game;
  final DateTime exportedAt;

  /// 导出这台设备的名字（冲突提示里说「另一台设备 X 传的」）
  final String deviceName;
  final String? account;

  /// 云签名；旧包 / 本地备份可能缺
  final String? cloudSignature;

  /// 非默认存档的绑定 tag；默认存档为 null
  final String? boundTag;

  /// `default` / `instance` / `external`
  final String profileKind;

  /// 数据目录是否独占（未开版本隔离时多个 tag 共用一份，云端包语义会乱 ⇒ 建议要求隔离）
  final bool isIsolated;

  final List<CloudFileEntry> files;
  final List<CloudModEntry> mods;

  /// 模组启用状态（内部名 → 是否启用），来自 `settings.bin`
  final Map<String, bool> modStates;

  List<CloudFileEntry> get includedFiles => [
    for (final file in files)
      if (file.included) file,
  ];

  int get includedBytes =>
      includedFiles.fold(0, (sum, file) => sum + file.size);

  /// 各文件的 sha256，键是数据目录内的**相对路径**（`saves/0.msav`、`mods/x.jar`）
  ///
  /// 用来判断「本机与上次同步相比改没改」—— 与云端比不了逐文件（服务端一个快照只有一个
  /// 整包 sha256），所以这份投影只跟**本机自己记的上次同步**比
  Map<String, String> get fileHashes => {
    for (final file in includedFiles)
      file.entryPath: file.sha256,
    for (final mod in mods)
      '${mod.isCopper ? 'copper/mods' : 'mods'}/${mod.fileName}': mod.sha256,
  };

  /// 这次要随包带字节的模组（私有模组），它们的体积也要算进配额
  List<CloudModEntry> get includedModBytes => [
    for (final mod in mods)
      if (mod.includeBytes) mod,
  ];

  int get totalIncludedBytes =>
      includedBytes + includedModBytes.fold(0, (sum, mod) => sum + mod.size);

  Map<String, dynamic> toJson() => {
    'formatVersion': formatVersion,
    'game': game.toJson(),
    'exportedAt': exportedAt.toIso8601String(),
    'deviceName': deviceName,
    if (account != null) 'account': account,
    if (cloudSignature != null) 'cloudSignature': cloudSignature,
    if (boundTag != null) 'boundTag': boundTag,
    'profileKind': profileKind,
    'isIsolated': isIsolated,
    'files': [for (final file in files) file.toJson()],
    'mods': [for (final mod in mods) mod.toJson()],
    if (modStates.isNotEmpty) 'modStates': modStates,
  };

  factory CloudManifest.fromJson(Map<String, dynamic> json) => CloudManifest(
    game: CloudGameInfo.fromJson(
      (json['game'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    exportedAt:
        DateTime.tryParse('${json['exportedAt']}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    deviceName: '${json['deviceName'] ?? ''}',
    account: json['account'] as String?,
    cloudSignature: json['cloudSignature'] as String?,
    boundTag: json['boundTag'] as String?,
    profileKind: '${json['profileKind'] ?? 'instance'}',
    isIsolated: json['isIsolated'] != false,
    files: [
      for (final item in (json['files'] as List? ?? const []))
        if (item is Map) CloudFileEntry.fromJson(item.cast<String, dynamic>()),
    ],
    mods: [
      for (final item in (json['mods'] as List? ?? const []))
        if (item is Map) CloudModEntry.fromJson(item.cast<String, dynamic>()),
    ],
    modStates: ((json['modStates'] as Map?) ?? const {}).map(
      (key, value) => MapEntry('$key', value == true),
    ),
  );

  /// 扫一遍这个版本的数据目录，生成清单（**纯本地，不联网**）
  ///
  /// [includeModBytes] 为 true 时把模组字节也算成「随包带」（私有模组没法重新下载）；
  /// [includeBytesWhen] 按模组逐条判，返回 true 的才带字节；
  /// [includePreviews] 为 true 时把游戏生成的预览图也带上；
  /// [cache] 传了就复用没变过的文件的哈希（见 [CloudHashCache]）
  static Future<CloudManifest> scan({
    required Mindustry version,
    required String deviceName,
    String? account,
    String? cloudSignature,
    String? boundTag,
    String profileKind = 'instance',
    bool includeModBytes = false,
    bool includePreviews = false,
    CloudHashCache? cache,
    bool Function(CloudModEntry mod)? includeBytesWhen,
  }) async {
    final dataPath = version.dataPath;
    final settings = _readModStates(dataPath);

    final files = <CloudFileEntry>[];
    for (final category in CloudCategory.values) {
      if (category == CloudCategory.preview && !includePreviews) continue;
      // settings 不在子目录里，单独处理（见下）
      if (category == CloudCategory.settings) continue;
      files.addAll(
        await _scanFolder(
          directory: p.join(dataPath, category.folder),
          category: category,
          cache: cache,
        ),
      );
    }

    // 设置文件：整份当文件同步（键位 / UI / 存档标题都在里面）
    final settingsFile = File(p.join(dataPath, 'settings.bin'));
    if (settingsFile.existsSync()) {
      files.add(
        CloudFileEntry(
          category: CloudCategory.settings,
          name: 'settings.bin',
          size: settingsFile.lengthSync(),
          sha256:
              cache?.hashOf(settingsFile.path) ??
              sha256OfFile(settingsFile.path),
        ),
      );
    }

    // 嵌套数据根：模组会自己再建一套 saves / settings，如 finalCampaign/；
    // 只认一层，避免把缓存目录扫进来
    files.addAll(
      await _scanNestedDataRoots(
        dataPath: dataPath,
        includePreviews: includePreviews,
        cache: cache,
      ),
    );

    final mods = <CloudModEntry>[];
    for (final isCopper in [false, true]) {
      mods.addAll(
        await _scanMods(
          directory: modsDirPathIn(dataPath, copper: isCopper),
          isCopper: isCopper,
          states: settings,
          includeBytes: includeModBytes,
          includeBytesWhen: includeBytesWhen,
          cache: cache,
        ),
      );
    }

    return CloudManifest(
      game: CloudGameInfo.fromVersion(version),
      exportedAt: DateTime.now(),
      deviceName: deviceName,
      account: account,
      cloudSignature: cloudSignature,
      boundTag: boundTag,
      profileKind: profileKind,
      isIsolated: version.isolation,
      files: files,
      mods: mods,
      modStates: settings,
    );
  }

  /// 扫一个分类目录：认得出的读 meta，认不出的也照样进清单（只带哈希与大小）
  static Future<List<CloudFileEntry>> _scanFolder({
    required String directory,
    required CloudCategory category,
    CloudHashCache? cache,
  }) async {
    final folder = Directory(directory);
    if (!folder.existsSync()) return const [];

    final entries = <CloudFileEntry>[];
    // 递归：战役 / mod 可能在 saves/ 下再建子目录；相对路径要原样保留
    for (final entity in folder.listSync(recursive: true)) {
      if (entity is! File) continue;
      final relative = p.relative(entity.path, from: directory);
      final name = p.posix.joinAll(p.split(relative));
      // 游戏自己生成的「上一代」备份不算第二份存档（它自己也从列表里跳过）
      if (p.posix.basename(name).contains('backup')) continue;

      Map<String, dynamic>? meta;
      try {
        final reader = await FileReader.fromPath(entity.path);
        meta = reader.meta;
      } catch (_) {
        meta = null;
      }

      entries.add(
        CloudFileEntry(
          category: category,
          name: name,
          size: entity.lengthSync(),
          sha256: cache?.hashOf(entity.path) ?? sha256OfFile(entity.path),
          meta: meta,
        ),
      );
    }
    return entries;
  }

  /// 扫数据根下嵌套的数据目录，如 finalCampaign/saves/
  ///
  /// 只认一层：子目录里有 `saves/` 或 `settings.bin` 才当数据根；
  /// `mods/` / `cache/` / `tmp/` 等跳过，避免把运行时缓存打进去
  static Future<List<CloudFileEntry>> _scanNestedDataRoots({
    required String dataPath,
    required bool includePreviews,
    CloudHashCache? cache,
  }) async {
    final root = Directory(dataPath);
    if (!root.existsSync()) return const [];
    const reserved = {
      'saves',
      'maps',
      'schematics',
      'previews',
      'mods',
      'copper',
      'tmp',
      'cache',
      'crashes',
      'logs',
    };
    final entries = <CloudFileEntry>[];
    for (final entity in root.listSync()) {
      if (entity is! Directory) continue;
      final base = p.basename(entity.path);
      if (base.startsWith('.') || reserved.contains(base.toLowerCase())) {
        continue;
      }
      final hasSaves = Directory(p.join(entity.path, 'saves')).existsSync();
      final hasSettings = File(p.join(entity.path, 'settings.bin')).existsSync();
      if (!hasSaves && !hasSettings) continue;

      for (final category in CloudCategory.values) {
        if (category == CloudCategory.settings) continue;
        if (category == CloudCategory.preview && !includePreviews) continue;
        final scanned = await _scanFolder(
          directory: p.join(entity.path, category.folder),
          category: category,
          cache: cache,
        );
        for (final file in scanned) {
          entries.add(
            CloudFileEntry(
              category: file.category,
              name: file.name,
              relativePath: p.posix.join(
                base,
                category.folder,
                file.name,
              ),
              size: file.size,
              sha256: file.sha256,
              meta: file.meta,
            ),
          );
        }
      }
      final settingsFile = File(p.join(entity.path, 'settings.bin'));
      if (settingsFile.existsSync()) {
        entries.add(
          CloudFileEntry(
            category: CloudCategory.settings,
            name: 'settings.bin',
            relativePath: p.posix.join(base, 'settings.bin'),
            size: settingsFile.lengthSync(),
            sha256:
                cache?.hashOf(settingsFile.path) ??
                sha256OfFile(settingsFile.path),
          ),
        );
      }
    }
    return entries;
  }

  /// 扫一个模组目录：能解析出元数据就带上内部名/版本，好跟 settings 与官方源对上
  static Future<List<CloudModEntry>> _scanMods({
    required String directory,
    required bool isCopper,
    required Map<String, bool> states,
    required bool includeBytes,
    CloudHashCache? cache,
    bool Function(CloudModEntry mod)? includeBytesWhen,
  }) async {
    final folder = Directory(directory);
    if (!folder.existsSync()) return const [];

    final entries = <CloudModEntry>[];
    for (final entity in folder.listSync()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      // loader 的核心模组是运行时的一部分，不进云
      if (name.startsWith('copper-core')) continue;
      final lowerName = name.toLowerCase();
      final disabledBySuffix =
          lowerName.endsWith('.disable') || lowerName.endsWith('.disabled');

      Mod? mod;
      // 模组自己的仓库：`mod.hjson` 里那个 `repo`（形如 `作者/仓库`）
      // 不往 `Mod` 上加字段 —— 那是 json_serializable 生成的类，加字段就要重跑
      // build_runner，这里直接从解析出来的原始 map 取
      var source = '';
      try {
        final reader = await FileReader.fromPath(entity.path);
        if (reader.type == ResourceType.mod && reader.meta != null) {
          mod = Mod.fromJson(reader.meta!);
          source = '${reader.meta!['repo'] ?? ''}'.trim();
        }
      } catch (_) {
        mod = null;
      }

      final entry = CloudModEntry(
        fileName: name,
        size: entity.lengthSync(),
        sha256: cache?.hashOf(entity.path) ?? sha256OfFile(entity.path),
        isCopper: isCopper,
        internalName: mod?.internalName,
        displayName: mod?.name,
        version: mod?.version,
        enabled: mod == null
            ? null
            : (disabledBySuffix ? false : (states[mod.internalName] ?? true)),
        source: source.isEmpty ? null : source,
        includeBytes: includeBytes,
      );
      if (!entry.includeBytes && (includeBytesWhen?.call(entry) ?? false)) {
        entry.includeBytes = true;
      }
      entries.add(entry);
    }
    return entries;
  }

  /// 从 `settings.bin` 读模组启用状态（`mod-<内部名>-enabled`）
  static Map<String, bool> _readModStates(String dataPath) {
    final file = File(p.join(dataPath, 'settings.bin'));
    if (!file.existsSync()) return {};
    try {
      final settings = SettingsBinCodec.decode(file.readAsBytesSync());
      const prefix = 'mod-';
      const suffix = '-enabled';
      final states = <String, bool>{};
      for (final entry in settings.entries) {
        final key = entry.key;
        // 前后缀共 12 个字符：键名不比它长时取不出内部名（如键名恰好是 `mod-enabled`），
        // 取不出来就跳过这一条，别让整份启用状态都读不出来
        if (key.length <= prefix.length + suffix.length) continue;
        if (!key.startsWith(prefix) || !key.endsWith(suffix)) continue;
        if (entry.value is! bool) continue;
        states[key.substring(prefix.length, key.length - suffix.length)] =
            entry.value as bool;
      }
      return states;
    } catch (_) {
      return {};
    }
  }
}

/// 文件的 sha256（清单的完整性凭据）
///
/// **逐块读着算**：模组 jar 动辄几十 MB（真数据 15 个共 248 MiB），
/// 整份读进内存既慢又白占内存
String sha256OfFile(String path) {
  late Digest digest;
  final sink = sha256.startChunkedConversion(
    _DigestSink((value) => digest = value),
  );
  final handle = File(path).openSync();
  try {
    const chunkSize = 64 * 1024;
    while (true) {
      final chunk = handle.readSync(chunkSize);
      if (chunk.isEmpty) break;
      sink.add(chunk);
    }
  } finally {
    handle.closeSync();
  }
  sink.close();
  return digest.toString();
}

/// `startChunkedConversion` 要的是 `Sink<Digest>`，这里收下最后那一个结果
class _DigestSink implements Sink<Digest> {
  _DigestSink(this._onDone);

  final void Function(Digest digest) _onDone;

  @override
  void add(Digest data) => _onDone(data);

  @override
  void close() {}
}

/// 一段字节的 sha256（打包 / 解包逐份校验都用它）
String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();

/// 文件哈希缓存：按 `(大小, 修改时间)` 判断上次算出来的 sha256 还能不能复用
///
/// 一次扫描要给真数据里 **248 MiB 的模组 jar** 逐份算指纹（清单必须记内容），
/// 而扫描在上传前、备份前、将来的自动同步判断里都会跑 ⇒ 没变过的文件只 `stat` 一次
///
/// 任何读 / 写失败都当**没有缓存**处理，绝不因为缓存把上传搞挂；
/// 「大小与修改时间都没变」是唯一判据 —— 同秒内改成长度相同的字节会拿到旧哈希，
/// 但那会在打包后的逐份复核里被判出来（`CloudArchiveExport.dropped`），不会进云包
class CloudHashCache {
  CloudHashCache._(this.path, this._entries);

  /// 缓存文件路径（通常放在数据根下）
  final String path;

  final Map<String, _HashEntry> _entries;

  /// 本次扫到过的路径：写回时只留这些，删掉的文件不会永远占着条目
  final Set<String> _seen = {};

  int hits = 0;
  int misses = 0;

  static CloudHashCache load(String path) {
    final file = File(path);
    if (!file.existsSync()) return CloudHashCache._(path, {});
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      final raw = decoded is Map ? decoded['entries'] : null;
      if (raw is! Map) return CloudHashCache._(path, {});

      final entries = <String, _HashEntry>{};
      raw.forEach((key, value) {
        if (value is! Map) return;
        final size = value['size'];
        final mtime = value['mtime'];
        final sha = value['sha256'];
        if (size is int && mtime is int && sha is String && sha.length == 64) {
          entries['$key'] = _HashEntry(size, mtime, sha);
        }
      });
      return CloudHashCache._(path, entries);
    } catch (error) {
      addLog(
        .warning,
        '哈希缓存读不出来，当没有缓存处理：${removeNewlines('$error')}',
        tag: 'Cloud',
      );
      return CloudHashCache._(path, {});
    }
  }

  /// 这个文件的 sha256：大小与修改时间都没变就复用上次那份
  String hashOf(String path) {
    final key = _key(path);
    _seen.add(key);

    final stat = File(path).statSync();
    final mtime = stat.modified.millisecondsSinceEpoch;
    final cached = _entries[key];
    if (cached != null && cached.size == stat.size && cached.mtime == mtime) {
      hits++;
      return cached.sha256;
    }

    final sha = sha256OfFile(path);
    misses++;
    _entries[key] = _HashEntry(stat.size, mtime, sha);
    return sha;
  }

  void save() {
    try {
      final directory = Directory(p.dirname(path));
      if (!directory.existsSync()) directory.createSync(recursive: true);
      File(path).writeAsStringSync(
        jsonEncode({
          'version': 1,
          'entries': {
            for (final entry in _entries.entries)
              if (_seen.contains(entry.key))
                entry.key: {
                  'size': entry.value.size,
                  'mtime': entry.value.mtime,
                  'sha256': entry.value.sha256,
                },
          },
        }),
      );
    } catch (error) {
      addLog(.warning, '哈希缓存写入失败：${removeNewlines('$error')}', tag: 'Cloud');
    }
  }

  /// 路径大小写不敏感的平台上要归一，否则同一个文件会记成两条
  static String _key(String path) {
    final normalized = p.normalize(path);
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
}

class _HashEntry {
  const _HashEntry(this.size, this.mtime, this.sha256);

  final int size;
  final int mtime;
  final String sha256;
}

/// 走加载器的版本才有 loader 版本号（就从记录里的 jar 文件名读，与库内复用同口径）
class LoaderLibraryVersion {
  LoaderLibraryVersion._();

  static String? of(Mindustry version) {
    final path = version.resolvedLauncherPath;
    if (path == null || path.isEmpty) return null;
    final matched = RegExp(
      r'(\d+(?:\.\d+)*)$',
    ).firstMatch(p.basenameWithoutExtension(path));
    return matched?.group(1);
  }
}
