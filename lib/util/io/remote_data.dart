import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:hjson_dart/hjson_dart.dart' as hjson;
import 'package:path/path.dart' as p;
import 'package:copper_launcher/util/format/string_cleaner.dart';

/// remote 数据源（不随 copper launcher 版本更新的数据，如各版本 settings 适配表）
///
/// - 数据源仓库：`MDTCopper/launcher` main 分支的 `remote/` 目录
/// - 本地：内置一份在 assets（打包），启动时每次尝试拉取仓库 raw 覆盖缓存
///   （`AppPaths.remoteData`），拉取失败/离线回落缓存或内置
/// - 请求走统一网络入口 [cio]（自带 github 镜像回退与系统代理）；
///   github_mirrors / mmgvm / 版本快照 / 设置适配表均已接入
/// - **debug 模式优先本地数据**：跳过拉取、内置 assets 优先于缓存——
///   改 `remote/` 下的文件重启即生效，不被旧缓存 / 远端遮蔽
class RemoteData {
  /// 每次启动异步拉取 remote 数据到本地缓存
  ///
  /// 先拉索引，再拉 github_mirrors / mmgvm / 版本快照，最后按索引的 `file` 字段
  /// 拉 `setting_adapter/<file>` 各版本配置；失败静默（保持旧缓存），不阻塞启动流程
  /// debug 模式直接跳过（本地 `remote/` 优先，见 [load]）
  static Future<void> refresh() async {
    if (kDebugMode) {
      printOnDebug('debug 模式跳过 remote 拉取，优先使用本地数据');
      return;
    }
    try {
      final index = await _fetch(remoteRawBase + settingAdapterIndexFile);
      if (index != null) {
        await _saveCache(settingAdapterIndexFile, index);
      } else {
        addLog(
          .warning,
          '拉取 $settingAdapterIndexFile 失败，跳过 setting_adapter 子文件更新',
          tag: 'RemoteData',
        );
      }

      // 拉取 github 镜像预设节点
      final mirrorContent = await _fetch(remoteRawBase + githubMirrorsFile);
      if (mirrorContent != null) {
        await _saveCache(githubMirrorsFile, mirrorContent);
      }

      // 拉取模组版本门禁（mmgvm）
      final mmgvmContent = await _fetch(remoteRawBase + mmgvmFile);
      if (mmgvmContent != null) {
        await _saveCache(mmgvmFile, mmgvmContent);
      }

      // 拉取官方版本列表快照（历史版本，改动少）
      final versionsContent = await _fetch(
        remoteRawBase + mindustryVersionsFile,
      );
      if (versionsContent != null) {
        await _saveCache(mindustryVersionsFile, versionsContent);
        addLog(.info, '已更新快照缓存：$mindustryVersionsFile', tag: 'RemoteData');
      }

      if (index == null) return;

      // 按索引拉取各版本设置 json
      try {
        final parsed = hjson.hjsonDecode(index) as Map<String, dynamic>;
        final rules = parsed['rules'] as List<dynamic>? ?? const [];
        for (final rule in rules) {
          final file = (rule as Map<String, dynamic>)['file'] as String?;
          if (file == null) continue;
          final safeRel = DataIndexClient.safeRelativePath('setting_adapter/$file');
          if (safeRel == null || !safeRel.startsWith('setting_adapter/')) {
            addLog(.warning, '跳过非法 remote 文件路径：$file', tag: 'RemoteData');
            continue;
          }
          final content = await _fetch('$remoteRawBase$safeRel');
          if (content != null) {
            await _saveCache(safeRel, content);
          }
        }
      } catch (e) {
        addLogAndPrint(
          .warning,
          '解析 remote setting_adapter 索引失败：${removeNewlines('$e')}',
          tag: 'RemoteData',
        );
      }
    } catch (e) {
      addLogAndPrint(
        .info,
        'remote 数据拉取失败，使用本地数据：${removeNewlines('$e')}',
        tag: 'RemoteData',
      );
    }
  }

  /// 读取 remote 文件内容
  ///
  /// [relativePath] 相对 remote/ 目录，如 `setting_adapter_index.hjson`、
  /// `setting_adapter/136-999999.json`
  ///
  /// - **debug**：内置 `remote/`（assets）优先——改本地文件重启即生效，
  ///   不被缓存 / 远端遮蔽；assets 缺失时回退缓存
  /// - **release**：缓存（AppPaths.remoteData）优先，assets 兜底
  static Future<String?> load(String relativePath) async {
    final safePath = DataIndexClient.safeRelativePath(relativePath);
    if (safePath == null) {
      addLog(.warning, '拒绝非法 remote 路径：$relativePath', tag: 'RemoteData');
      return null;
    }
    if (kDebugMode) {
      final bundled = await _loadAsset(safePath);
      if (bundled != null) {
        if (safePath == mindustryVersionsFile) {
          addLog(.info, '读取快照 $safePath：命中内置 assets（debug 优先）', tag: 'RemoteData');
        }
        return bundled;
      }
    }
    final cacheFile = _resolveCacheFile(safePath);
    if (cacheFile == null) {
      addLog(.warning, '拒绝越界 remote 缓存路径：$safePath', tag: 'RemoteData');
      return null;
    }
    if (await cacheFile.exists()) {
      if (relativePath == mindustryVersionsFile) {
        try {
          final modified = (await cacheFile.stat()).modified;
          final ageMinutes = DateTime.now().difference(modified).inMinutes;
          addLog(
            .info,
            '读取快照 $relativePath：命中磁盘缓存（mtime=$modified，距今 ${ageMinutes}m）',
            tag: 'RemoteData',
          );
        } catch (_) {
          addLog(.info, '读取快照 $relativePath：命中磁盘缓存', tag: 'RemoteData');
        }
      }
      return cacheFile.readAsString();
    }
    final bundled = await _loadAsset(relativePath);
    if (relativePath == mindustryVersionsFile) {
      addLog(
        .info,
        bundled != null
            ? '读取快照 $relativePath：无磁盘缓存，回退内置 assets'
            : '读取快照 $relativePath：未找到缓存与内置 assets',
        tag: 'RemoteData',
      );
    }
    return bundled;
  }

  static Future<String?> _loadAsset(String relativePath) async {
    try {
      return await rootBundle.loadString('remote/$relativePath');
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _fetch(String url) async {
    final res = await cio.get<String>(url, responseType: ResponseType.plain);
    return res.statusCode == 200 ? res.data : null;
  }

  static File? _resolveCacheFile(String safePath) {
    final rootPath = p.normalize(p.absolute(AppPaths.remoteData));
    final targetPath = p.normalize(
      p.joinAll([rootPath, ...safePath.split('/')]),
    );
    if (!p.isWithin(rootPath, targetPath)) return null;
    return File(targetPath);
  }

  static Future<void> _saveCache(String relativePath, String content) async {
    final safePath = DataIndexClient.safeRelativePath(relativePath);
    final file = safePath == null ? null : _resolveCacheFile(safePath);
    if (file == null) {
      addLog(.warning, '拒绝写入非法 remote 缓存路径：$relativePath', tag: 'RemoteData');
      return;
    }
    final tempFile = File('${file.path}.$pid.tmp');
    await file.parent.create(recursive: true);
    try {
      await tempFile.writeAsString(content, flush: true);
      await tempFile.rename(file.path);
    } catch (_) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }
}

/// 便捷解码：hjson / json 混用（remote 文件是 hjson）
dynamic decodeRemote(String content) {
  try {
    return hjson.hjsonDecode(content);
  } catch (_) {
    return jsonDecode(content);
  }
}
