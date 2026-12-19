import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:path/path.dart' as p;

/// `android-wrapper`（ART 直跑 APK）的载荷地址与文件名约定
///
/// 与 [BridgePayload] 保持一致的命名形态，存放在应用内部私有目录 [AppPaths.bridge] 下，
/// 以满足 Android 14+ 动态代码加载（DCL）的只读与内部路径要求。
class WrapperPayload {
  WrapperPayload._();

  /// `android-wrapper` 仓库
  static const wrapperRepo = 'MDTCopper/android-wrapper';

  /// 快照 release tag：资产固定名为 `wrapper-snapshot.jar`
  static const wrapperSnapshot = 'snapshot';

  /// 开发/手工放置的裸文件名（`wrapper.jar`）的内部标识 tag
  static const wrapperLocalTag = 'local';

  /// `wrapper.jar` 下载地址；不传 [tag] 时指向 snapshot
  static String wrapperJarUrl({String? tag}) {
    final name = tag ?? wrapperSnapshot;
    return 'https://github.com/$wrapperRepo/releases/download/$name/wrapper-$name.jar';
  }

  /// 库内文件名：`wrapper-<tag>.jar`（`local` 对应裸 `wrapper.jar`）
  static String wrapperJarFileName(String tag) =>
      tag == wrapperLocalTag ? 'wrapper.jar' : 'wrapper-$tag.jar';

  /// 库内绝对路径（位于应用内部私有目录 [AppPaths.bridge]）
  static String wrapperJarFilePath(String tag) =>
      AppPaths.bridgeJarFile(wrapperJarFileName(tag));

  /// 从文件名提取 tag：`wrapper-0.1.0.jar` → `0.1.0`、`wrapper-snapshot.jar` → `snapshot`、
  /// `wrapper.jar` → `local`；不匹配（如 `loader-wrapper-0.1.0.jar`）返回 null
  static String? wrapperTagOf(String jarPath) {
    final base = p.basename(jarPath);
    if (base == 'wrapper.jar') return wrapperLocalTag;
    return _wrapperJarPattern.firstMatch(base)?.group(1);
  }

  static final RegExp _wrapperJarPattern = RegExp(
    r'^wrapper-(\d+(?:\.\d+)*|snapshot)\.jar$',
  );

  /// 从 tag 列表里挑最新版本号 tag（不含 snapshot）
  static String? newestVersionTag(List<String> tags) =>
      BridgePayload.newestVersionTag(tags);

  /// 比较两个 tag 优先级：正式版本号 > `snapshot` > `local`
  static int compareTags(String a, String b) {
    final rankA = _tagRank(a);
    final rankB = _tagRank(b);
    if (rankA != rankB) return rankA.compareTo(rankB);
    return BridgePayload.compareVersionTags(a, b);
  }

  static int _tagRank(String tag) => switch (tag) {
    wrapperLocalTag => 0,
    wrapperSnapshot => 1,
    _ => 2,
  };

  /// 已装好的 `wrapper.jar`；未安装返回 null
  static File? installedWrapperJar({String? directory}) =>
      WrapperLibrary.selectedWrapperJar(bridgeDirPath: directory);
}
