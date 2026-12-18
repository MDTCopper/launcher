import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// 云包（zip 容器）：`copper-save.json` 清单 + 勾选的资源（+ 可选的模组字节）
///
/// 目录约定 —— 既是打包时的落点，也是解包时的**白名单**，清单一律说了算：
/// ```
/// copper-save.json          清单（唯一真相来源）
/// settings.bin              整份设置（键位 / UI / 存档标题），当普通文件逐字节同步
/// saves/<名字>.msav         存档（不含游戏自己写的 *-backup.msav）
/// maps/<名字>.msav          地图
/// schematics/<名字>.msch    蓝图
/// previews/<名字>.png       预览图（勾了才带）
/// settings/progress.json    只带模组启用状态，是 settings.bin 的白名单投影
/// mods/manifest.json        模组清单的独立投影，方便单独看
/// mods/files/<sha256>.jar   只有「随包带字节」的模组才有（私有 / 已下架的那种）
/// ```
///
/// 存档 / 地图 / 蓝图本身已经是 zlib 压缩过的，zip 里**原样存**（不二次压缩）；
/// 模组 jar 是普通 zip，用 deflate 再压一次还有收益
class CloudArchive {
  CloudArchive._();

  /// 清单文件名（包里的身份）
  static const manifestName = 'copper-save.json';

  /// 模组启用状态（settings.bin 的白名单投影）
  static const progressName = 'settings/progress.json';

  /// 模组清单的独立投影
  static const modsManifestName = 'mods/manifest.json';

  /// 模组字节在包里的位置（内容寻址：同一个模组只存一份）
  static String modBytesName(String sha256) => 'mods/files/$sha256.jar';

  /// 打包：扫一遍版本的数据目录，按清单勾选落成 zip
  ///
  /// [outputPath] 先写 `<outputPath>.<pid>.importing` 再改名（中途出错不留半个包，
  /// 已有同名包也不会被写坏）；
  /// **别把云包存进游戏数据目录** —— Steam 云对 `saves/`、`maps`、`mods` 等的规则是
  /// `*`，临时文件也会被传上去占配额
  /// 扫完到打包之间文件被改过（哈希对不上）就**宁可不打包**，记进
  /// [CloudArchiveExport.dropped]
  static Future<CloudArchiveExport> export({
    required Mindustry version,
    required String outputPath,
    required String deviceName,
    String? account,
    String? cloudSignature,
    String? boundTag,
    String profileKind = 'instance',
    bool includePreviews = false,
    bool includeModBytes = false,
    bool Function(CloudModEntry mod)? includeBytesWhen,
    void Function(String status)? onStatus,
    CloudHashCache? cache,
  }) async {
    final manifest = await CloudManifest.scan(
      version: version,
      deviceName: deviceName,
      account: account,
      cloudSignature: cloudSignature,
      boundTag: boundTag,
      profileKind: profileKind,
      includePreviews: includePreviews,
      includeModBytes: includeModBytes,
      includeBytesWhen: includeBytesWhen,
      cache: cache,
    );
    final dataPath = version.dataPath;
    final dropped = <String>[];
    final archive = Archive();

    // 清单放最前面：包读不动时也能先看出这是哪个版本的存档
    archive.add(_jsonFile(manifestName, manifest.toJson()));
    archive.add(
      _jsonFile(progressName, {
        'formatVersion': CloudManifest.formatVersion,
        'modStates': manifest.modStates,
      }),
    );
    archive.add(
      _jsonFile(modsManifestName, {
        'formatVersion': CloudManifest.formatVersion,
        'game': manifest.game.toJson(),
        'mods': [for (final mod in manifest.mods) mod.toJson()],
      }),
    );

    for (final entry in manifest.includedFiles) {
      onStatus?.call('打包 ${entry.entryPath}');
      final source = File(p.join(dataPath, entry.entryPath));
      final bytes = source.existsSync() ? source.readAsBytesSync() : null;
      if (bytes == null || sha256OfBytes(bytes) != entry.sha256) {
        entry.included = false;
        dropped.add(entry.entryPath);
        continue;
      }
      archive.add(
        ArchiveFile.bytes(entry.entryPath, bytes)
          ..compression = CompressionType.none,
      );
    }

    if (includeBytesWhen != null) {
      addLog(
        .info,
        '云包带上 ${manifest.includedModBytes.length} 个模组的字节（官方列表里没有的）',
        tag: 'Cloud',
      );
    }

    for (final mod in manifest.includedModBytes) {
      onStatus?.call('打包 ${mod.fileName}');
      final source = File(
        p.join(modsDirPathIn(dataPath, copper: mod.isCopper), mod.fileName),
      );
      final bytes = source.existsSync() ? source.readAsBytesSync() : null;
      if (bytes == null || sha256OfBytes(bytes) != mod.sha256) {
        mod.includeBytes = false;
        dropped.add('模组 ${mod.fileName}');
        continue;
      }
      archive.add(ArchiveFile.bytes(modBytesName(mod.sha256), bytes));
    }

    onStatus?.call('压缩云包');
    final zipBytes = ZipEncoder().encodeBytes(
      archive,
      level: DeflateLevel.defaultCompression,
    );
    await _writeAtomically(File(outputPath), zipBytes);

    return CloudArchiveExport(
      manifest: manifest,
      path: outputPath,
      bytes: zipBytes.length,
      includedFiles: manifest.includedFiles
          .map((file) => file.entryPath)
          .toList(),
      includedModBytes: manifest.includedModBytes
          .map((mod) => mod.fileName)
          .toList(),
      dropped: dropped,
    );
  }

  /// 只读清单，不解包（列表 / 冲突提示用）
  static Future<CloudManifest> readManifest(String archivePath) async =>
      (await CloudArchiveReader.open(archivePath)).manifest;

  static ArchiveFile _jsonFile(String name, Map<String, dynamic> content) =>
      ArchiveFile.string(name, jsonEncode(content));
}

/// 一次打包的结果
class CloudArchiveExport {
  CloudArchiveExport({
    required this.manifest,
    required this.path,
    required this.bytes,
    required this.includedFiles,
    required this.includedModBytes,
    required this.dropped,
  });

  final CloudManifest manifest;

  /// 包落在哪
  final String path;

  /// 包多大（zip 之后的体积，比 [CloudManifest.totalIncludedBytes] 小）
  final int bytes;

  final List<String> includedFiles;
  final List<String> includedModBytes;

  /// 扫完之后又变了的文件（没进包），要跟用户说一声
  final List<String> dropped;
}

/// 打开的云包：清单 + 里面的内容，按需解到本机
class CloudArchiveReader {
  CloudArchiveReader._(this.manifest, this._archive, this.bytes);

  final CloudManifest manifest;
  final Archive _archive;

  /// zip 里能认出来的资源条目（名字 + 大小），清单等三个元数据文件不算
  final Map<String, int> entries = {};
  final List<int> bytes;

  /// 随包带了字节的模组（私有模组才有可能）
  final List<CloudModEntry> carriedMods = [];

  /// 包里没有字节、得靠重新下载的模组（社区侧没有模组管理，所以只是提示）
  final List<CloudModEntry> missingMods = [];

  static Future<CloudArchiveReader> open(String archivePath) async {
    final file = File(archivePath);
    if (!file.existsSync()) throw CloudArchiveException('云包不存在：$archivePath');

    final List<int> raw;
    try {
      raw = file.readAsBytesSync();
    } catch (error) {
      throw CloudArchiveException('云包读不出来：$error');
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(raw);
    } catch (error) {
      throw CloudArchiveException('不是能认的 zip：$error');
    }

    final manifestJson = _readJson(archive, CloudArchive.manifestName);
    if (manifestJson == null) {
      throw CloudArchiveException('包里没有 ${CloudArchive.manifestName}');
    }

    final manifest = CloudManifest.fromJson(manifestJson);
    // 清单里的模组启用状态是准的；万一包是别的工具写的，就从投影里补
    if (manifest.modStates.isEmpty) {
      final progress = _readJson(archive, CloudArchive.progressName);
      final states = progress?['modStates'];
      if (states is Map) {
        manifest.modStates.addAll(
          states.map((key, value) => MapEntry('$key', value == true)),
        );
      }
    }

    final reader = CloudArchiveReader._(manifest, archive, raw);
    reader._index();
    return reader;
  }

  void _index() {
    final available = <String>{};
    for (final entity in _archive) {
      if (!entity.isFile) continue;
      final name = _safeEntryName(entity.name);
      if (name == null) continue;
      available.add(name);
      if (!_metadataNames.contains(name)) {
        entries[name] = entity.size;
      }
    }

    for (final mod in manifest.mods) {
      final carried =
          mod.includeBytes &&
          available.contains(CloudArchive.modBytesName(mod.sha256));
      if (carried) {
        carriedMods.add(mod);
      } else {
        missingMods.add(mod);
      }
    }
  }

  /// 解到本机数据目录
  ///
  /// - 逐份校验 sha256，对不上的一律不落地（记进 [CloudImportReport.rejected]）
  /// - 只写清单里点过名的东西，包里多出来的条目当没看见（也会记一笔）
  /// - 同名文件按 [mode] 处理，默认 [CloudImportMode.overwrite]；恢复 / 拉取由调用方
  ///   先做整目录备份，[CloudImportMode.keepBoth] 只给底层测试用
  /// - 战役关键文件（settings.bin + sector-*.msav）必须成对落地，keepBoth 下也覆盖，
  ///   避免出现「区块存档在、SectorInfo 没在」的假重置
  /// - 模组字节按 `isCopper` 落回 `mods/` 或 `copper/mods/`，不认识的模组不代装
  Future<CloudImportReport> extractTo({
    required String dataPath,
    CloudImportMode mode = CloudImportMode.overwrite,
    String? backupDirPath,
  }) async {
    final report = CloudImportReport(manifest: manifest);

    // 包里**确实带到**的目的地：留两份 / 冲突跳过时，报告里记的是改名后的路径，
    // 不能拿它去判断「包里有没有这一份」（那是两个问题）
    final landed = <String>{};

    // 清单点名的路径 → 该落哪儿、该是什么哈希
    final planned = <String, _PlannedFile>{};
    for (final entry in manifest.includedFiles) {
      final name = _safeEntryName(entry.entryPath);
      if (name == null) {
        report.rejected.add(
          CloudRejection(entry.entryPath, '名字不合法'),
        );
        continue;
      }
      planned[name] = _PlannedFile(
        sha256: entry.sha256,
        destination: p.joinAll([dataPath, ...p.posix.split(name)]),
        campaignCritical: _isCampaignCriticalPath(name),
      );
    }
    for (final mod in carriedMods) {
      final name = _safeName(mod.fileName);
      if (name == null) {
        report.rejected.add(CloudRejection('模组 ${mod.fileName}', '名字不合法'));
        continue;
      }
      planned[CloudArchive.modBytesName(mod.sha256)] = _PlannedFile(
        sha256: mod.sha256,
        destination: p.join(modsDirPathIn(dataPath, copper: mod.isCopper), name),
        modInternalName: mod.internalName,
      );
    }

    for (final entity in _archive) {
      if (!entity.isFile) continue;
      final name = _safeEntryName(entity.name);
      if (name == null) {
        report.rejected.add(CloudRejection(entity.name, '包里有个不安全的路径'));
        continue;
      }
      if (_metadataNames.contains(name)) continue;

      final target = planned[name];
      if (target == null) {
        report.rejected.add(CloudRejection(name, '不在清单里'));
        continue;
      }

      final Uint8List content;
      try {
        content = entity.content;
      } catch (error) {
        report.rejected.add(CloudRejection(name, '解压失败：$error'));
        continue;
      }
      if (sha256OfBytes(content) != target.sha256) {
        report.rejected.add(CloudRejection(name, '内容和清单对不上'));
        continue;
      }

      // 目的地（清单定的）与「按默认策略实际该落哪儿」；目标已有同名不同内容时两者不同
      final destination = target.destination;
      landed.add(destination);
      final settled = _settleDestination(destination, target.sha256, content);
      if (settled == null) {
        report.unchanged.add(destination);
        //内容一样没写盘，但本机可能还有同一个 mod 的另一个版本文件，覆盖语义下也要收掉
        if (mode == CloudImportMode.overwrite) {
          await _dedupeCarriedMod(
            target: target,
            keepPath: destination,
            dataPath: dataPath,
          );
        }
        continue;
      }

      // 战役关键文件要成对覆盖：settings.bin 装 SectorInfo / 解锁，sector-*.msav 是
      // 区块本体，留成 -cloud- 副本会让游戏读到半套
      final campaignOverwrite =
          target.campaignCritical &&
          settled != destination &&
          mode != CloudImportMode.skip;
      if (settled != destination) {
        if (campaignOverwrite) {
          final backup = _backupLocalFile(
            destination: destination,
            dataPath: dataPath,
            backupDirPath: backupDirPath,
          );
          if (backup != null) {
            report.campaignBackups.add(backup);
          }
          report.campaignOverwritten.add(destination);
          report.overwritten.add(destination);
        } else {
          switch (mode) {
            case CloudImportMode.keepBoth:
              report.keptBoth.add(settled);
            case CloudImportMode.skip:
              report.conflicts.add(destination);
              continue;
            case CloudImportMode.overwrite:
              report.overwritten.add(destination);
          }
        }
      } else {
        report.written.add(destination);
      }
      report.writtenBytes += content.length;
      // 临时文件放数据目录的 `tmp/` —— **不能放在目标旁边**：Steam 云对
      // `saves/`、`maps`、`mods`、`schematics` 的规则是 `*`，会把半个 `.importing`
      // 也传上去、还占配额（`tmp/` 不在规则里）
      final writeTo = campaignOverwrite || mode == CloudImportMode.overwrite
          ? destination
          : settled;
      // 覆盖也是落地：界面上的「写入 N 份」按 written 数，纯覆盖时不能记成 0
      if (writeTo == destination) report.written.add(destination);
      _writeAtomicallySync(
        File(writeTo),
        content,
        tempDirPath: p.join(dataPath, 'tmp'),
      );

      //恢复是覆盖语义：这份模组落地后清掉本机同一个 mod 的旧版本文件，
      //只留包里这一份；留两份 / 跳过的分支不动本机文件
      if (mode == CloudImportMode.overwrite) {
        await _dedupeCarriedMod(
          target: target,
          keepPath: writeTo,
          dataPath: dataPath,
          rescueDir: backupDirPath == null
              ? null
              : p.join(backupDirPath, 'mods-old'),
        );
      }
    }

    // 清单里有、包里没有的（导出时被丢掉的那种）
    for (final entry in planned.entries) {
      if (report.rejected.any((item) => item.path == entry.key)) continue;
      if (!landed.contains(entry.value.destination)) {
        report.rejected.add(CloudRejection(entry.key, '包里没带这一份'));
      }
    }

    report.missingMods.addAll(missingMods);
    return report;
  }

  /// 覆盖语义下，随包带的模组落地后清掉本机同一个 mod 的旧版本文件
  ///
  /// 只对带内部名的模组生效；`keepBoth` / `skip` 分支不调用，避免删本机文件
  Future<void> _dedupeCarriedMod({
    required _PlannedFile target,
    required String keepPath,
    required String dataPath,
    String? rescueDir,
  }) async {
    final internalName = target.modInternalName;
    if (internalName == null) return;
    await removeOtherModFiles(
      internalName: internalName,
      modsDirs: allModsDirPathsIn(dataPath),
      keepPath: keepPath,
      rescueDir: rescueDir,
    );
  }

  /// 目的地已经有东西了怎么办：内容一样就跳过，不一样就**留两份**（返回新路径）；
  /// 返回 null 表示「不用动」
  static String? _settleDestination(
    String destination,
    String sha256,
    List<int> content,
  ) {
    final existing = File(destination);
    if (!existing.existsSync()) return destination;
    if (sha256OfBytes(existing.readAsBytesSync()) == sha256) return null;

    final directory = p.dirname(destination);
    final extension = p.extension(destination);
    final base = p.basenameWithoutExtension(destination);
    final short = sha256.length >= 8 ? sha256.substring(0, 8) : sha256;

    var candidate = p.join(directory, '$base-cloud-$short$extension');
    var index = 2;
    while (File(candidate).existsSync()) {
      final same = sha256OfBytes(File(candidate).readAsBytesSync()) == sha256;
      if (same) return null;
      candidate = p.join(directory, '$base-cloud-$short-$index$extension');
      index++;
    }
    return candidate;
  }

  static Map<String, dynamic>? _readJson(Archive archive, String name) {
    for (final entity in archive) {
      if (!entity.isFile || _safeEntryName(entity.name) != name) continue;
      try {
        return jsonDecode(utf8.decode(entity.content)) as Map<String, dynamic>;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static const _metadataNames = {
    CloudArchive.manifestName,
    CloudArchive.progressName,
    CloudArchive.modsManifestName,
  };
}

/// 同名但内容不同时怎么办（`extractTo` 的 [CloudImportMode]）
///
/// 恢复 / 拉取一律用 [overwrite]，覆盖前由调用方做整目录备份；
/// [keepBoth] 只给底层测试用
enum CloudImportMode {
  /// 另存一份 `<名字>-cloud-<哈希前 8 位>.<扩展名>`，本机那份不动
  keepBoth,

  /// 跳过，记进 [CloudImportReport.conflicts]
  skip,

  /// 直接覆盖本机那份
  overwrite,
}

/// 解包报告：谁落了地、谁被留下当第二份、谁没进来
class CloudImportReport {
  CloudImportReport({required this.manifest});

  final CloudManifest manifest;

  /// 落地的绝对路径
  final List<String> written = [];

  /// 内容一模一样，跳过没动的
  final List<String> unchanged = [];

  /// 同名但内容不同，留了第二份
  final List<String> keptBoth = [];

  /// 同名但内容不同，被覆盖掉的本机文件（[CloudImportMode.overwrite]）
  final List<String> overwritten = [];

  /// keepBoth 模式下仍被覆盖的战役关键文件（settings.bin / sector-*.msav）
  final List<String> campaignOverwritten = [];

  /// 战役关键文件覆盖前留下的本机副本
  final List<String> campaignBackups = [];

  /// 同名但内容不同，[CloudArchiveReader.extractTo] 传了 [CloudImportMode.skip]
  final List<String> conflicts = [];

  /// 没进来的（路径不安全 / 哈希不符 / 不在清单里 / 包里没带）
  final List<CloudRejection> rejected = [];

  /// 包里没有字节、要靠重新下载的模组
  final List<CloudModEntry> missingMods = [];

  int writtenBytes = 0;

  /// 合回本机 `settings.bin` 的模组启用状态条数
  int appliedModStates = 0;

  /// 一个文件都没落地、也没被拒 —— 说明本机已经是这个包的样子了
  bool get isNoop =>
      written.isEmpty &&
      keptBoth.isEmpty &&
      overwritten.isEmpty &&
      campaignOverwritten.isEmpty;
}

/// 被拒的条目与原因（给用户看的）
class CloudRejection {
  const CloudRejection(this.path, this.reason);

  final String path;
  final String reason;

  @override
  String toString() => '$path：$reason';
}

class CloudArchiveException implements Exception {
  const CloudArchiveException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _PlannedFile {
  const _PlannedFile({
    required this.sha256,
    required this.destination,
    this.campaignCritical = false,
    this.modInternalName,
  });

  final String sha256;
  final String destination;

  /// settings.bin 或 sector-*.msav：必须与配套文件一起覆盖
  final bool campaignCritical;

  /// 随包带的模组的内部名：覆盖落地后据此清掉本机同一个 mod 的旧版本
  final String? modInternalName;
}

/// settings.bin 装 SectorInfo / 解锁，sector-*.msav 是区块本体
bool _isCampaignCriticalPath(String path) {
  final normalized = p.posix.normalize(path);
  final name = p.posix.basename(normalized).toLowerCase();
  if (name == 'settings.bin') return true;
  final inSaves =
      normalized.toLowerCase() == 'saves' ||
      normalized.toLowerCase().startsWith('saves/') ||
      normalized.toLowerCase().contains('/saves/');
  return inSaves && name.startsWith('sector-');
}

/// 覆盖前把本机那份复制到 [backupDirPath]；没给目录 / 文件不存在时返回 null
String? _backupLocalFile({
  required String destination,
  required String dataPath,
  String? backupDirPath,
}) {
  if (backupDirPath == null || backupDirPath.isEmpty) return null;
  final source = File(destination);
  if (!source.existsSync()) return null;
  try {
    final relative = p.relative(destination, from: dataPath);
    final target = File(p.join(backupDirPath, relative));
    target.parent.createSync(recursive: true);
    source.copySync(target.path);
    return target.path;
  } catch (_) {
    // 备份失败不拦覆盖：调用方 restore 还有整目录备份，这里只当没留这一份
    return null;
  }
}

/// 包内条目名一律用 `/`，统一按 posix 规整
String? _safeEntryName(String name) {
  final normalized = p.posix.normalize(name.replaceAll('\\', '/'));
  if (normalized.isEmpty || normalized == '.') return null;
  if (p.posix.isAbsolute(normalized)) return null;
  if (normalized == '..' || normalized.startsWith('../')) return null;
  return normalized;
}

/// 文件自己的名字：不能带目录、不能是相对跳出去的（存档名是游戏侧的身份，只认裸名）
String? _safeName(String name) {
  if (name.isEmpty) return null;
  if (name.contains('/') || name.contains('\\')) return null;
  if (name == '.' || name == '..') return null;
  return name;
}

/// 覆盖写的临时文件路径：带进程号，两个实例同时写同一个目标不会撞在一起
String _stagingPathFor(String targetPath, String directoryPath) =>
    p.join(directoryPath, '${p.basename(targetPath)}.$pid.importing');

/// 清临时文件；清不掉也不影响目标
void _deleteQuietly(File file) {
  try {
    if (file.existsSync()) file.deleteSync();
  } on FileSystemException {
    // 临时文件留给下次清理
  }
}

/// 改名替换目标
///
/// 改名盖不住已有文件（Windows 上只读 / 被占用）时先把旧文件挪开再换，
/// 换成功才删旧文件；中途失败把旧文件还原，并清掉临时文件
void _replaceByRename(
  File stagingFile,
  String targetPath, {
  String? backupDirPath,
}) {
  try {
    stagingFile.renameSync(targetPath);
    return;
  } on FileSystemException {
    // 落到下面的「挪开旧的再改名」
  }

  final targetFile = File(targetPath);
  final backupFile = File(
    p.join(
      backupDirPath ?? targetFile.parent.path,
      '${p.basename(targetPath)}.$pid.old',
    ),
  );
  final hadOldFile = targetFile.existsSync();
  try {
    if (hadOldFile) targetFile.renameSync(backupFile.path);
    stagingFile.renameSync(targetPath);
  } catch (_) {
    if (hadOldFile && backupFile.existsSync() && !targetFile.existsSync()) {
      try {
        backupFile.renameSync(targetPath);
      } on FileSystemException {
        // 还原不了只能把旧文件留在备份名下
      }
    }
    _deleteQuietly(stagingFile);
    rethrow;
  }
  if (hadOldFile) _deleteQuietly(backupFile);
}

Future<void> _writeAtomically(File target, List<int> bytes) async {
  target.parent.createSync(recursive: true);
  final stagingFile = File(_stagingPathFor(target.path, target.parent.path));
  try {
    await stagingFile.writeAsBytes(bytes, flush: true);
  } catch (_) {
    _deleteQuietly(stagingFile);
    rethrow;
  }
  _replaceByRename(stagingFile, target.path);
}

void _writeAtomicallySync(File target, List<int> bytes, {String? tempDirPath}) {
  target.parent.createSync(recursive: true);
  final directoryPath = tempDirPath ?? target.parent.path;
  Directory(directoryPath).createSync(recursive: true);
  final stagingFile = File(_stagingPathFor(target.path, directoryPath));
  try {
    stagingFile.writeAsBytesSync(bytes, flush: true);
  } catch (_) {
    _deleteQuietly(stagingFile);
    rethrow;
  }
  _replaceByRename(stagingFile, target.path, backupDirPath: directoryPath);
}

/// 覆盖复制：先把 [sourceFile] 复制到临时文件（默认目标同目录），再改名替换
///
/// 复制或改名失败只清临时文件，目标保持原样
Future<void> copyFileReplacing(
  File sourceFile,
  String targetPath, {
  String? tempDirPath,
}) async {
  final targetFile = File(targetPath);
  await targetFile.parent.create(recursive: true);
  final directoryPath = tempDirPath ?? targetFile.parent.path;
  await Directory(directoryPath).create(recursive: true);
  final stagingFile = File(_stagingPathFor(targetPath, directoryPath));
  try {
    await sourceFile.copy(stagingFile.path);
  } catch (_) {
    _deleteQuietly(stagingFile);
    rethrow;
  }
  _replaceByRename(stagingFile, targetPath, backupDirPath: directoryPath);
}
