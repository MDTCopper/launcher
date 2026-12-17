import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';

/// 常用页面视图模式键名，与 [PageViewModeStore] 配合使用
abstract final class PageViewModeKeys {
  static const String versionSelect = 'version_select';
  static const String versionMods = 'version_mods';
  static const String resourceMods = 'resource_mods';
}

/// 按页面键独立记忆的视图模式持久化工具
///
/// 底层复用 `config.setting.customSetting`，不修改 `AppConfig` schema
abstract final class PageViewModeStore {
  static const String _keyPrefix = 'page_view_mode.';

  /// 生成写入 `customSetting` 的完整键名
  static String storageKey(String pageKey) => '$_keyPrefix$pageKey';

  /// 读取页面记忆的视图模式；未存或值非法时回退 [defaultMode] 且不落盘
  static CuCollectionViewMode read(
    String pageKey, {
    CuCollectionViewMode defaultMode = CuCollectionViewMode.list,
  }) {
    final raw = config.setting.customSetting[storageKey(pageKey)];
    if (raw is! String) return defaultMode;
    for (final mode in CuCollectionViewMode.values) {
      if (mode.name == raw) return mode;
    }
    return defaultMode;
  }

  /// 写入页面视图模式到 `customSetting`；[persist] 为 true 时触发配置落盘
  static Future<void> write(
    String pageKey,
    CuCollectionViewMode mode, {
    bool persist = true,
  }) async {
    config.setting.customSetting[storageKey(pageKey)] = mode.name;
    if (persist) {
      await config.save();
    }
  }
}
