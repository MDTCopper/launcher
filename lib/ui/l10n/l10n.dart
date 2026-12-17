import 'dart:async';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// 在 Widget 树里快捷读取本地化文案
extension AppLocalizationsContext on BuildContext {
  /// 当前界面的本地化实例；要求祖先树已挂载 [AppLocalizations]
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// 找不到 [AppLocalizations] 时返回 null，供脱离顶层壳运行的局部组件与测试兜底
  AppLocalizations? get maybeL10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations);
}

/// 无 BuildContext 场景（托盘 / 后台通知）使用的只读本地化桥接
///
/// 由 `MaterialApp.builder` 同步刷新，只用于界面文本展示，禁止参与业务逻辑判断
abstract final class AppL10n {
  static AppLocalizations? _current;

  /// 当前生效的本地化实例；首帧挂载前兜底默认中文
  static AppLocalizations get current =>
      _current ?? lookupAppLocalizations(AppLocalePolicy.defaultLocale);

  /// 当前生效的显示语言
  static ui.Locale get currentLocale => ui.Locale(current.localeName);

  /// 同步当前本地化实例与 `Intl.defaultLocale`
  static void sync(AppLocalizations localizations) {
    _current = localizations;
    Intl.defaultLocale = localizations.localeName;
  }

  /// 测试用：清理缓存，避免跨用例污染
  @visibleForTesting
  static void debugReset() {
    _current = null;
    Intl.defaultLocale = null;
  }
}

/// 切换应用界面语言并持久化，实时刷新主题、字体与托盘菜单
///
/// [localeCode] 为空串表示跟随系统，支持 `'zh'` / `'en'`
void localeSwitchTo(String localeCode) {
  final normalized = AppLocalePolicy.normalizeStoredCode(localeCode);
  final setting = config.setting.personalizationOptions;
  setting.localeCode = normalized;
  final resolved = AppLocalePolicy.resolveDisplayLocale(
    storedLocaleCode: normalized,
    systemLocales: AppLocalePolicy.currentSystemLocales(),
  );
  AppL10n.sync(lookupAppLocalizations(resolved));
  PageKeyProvider.themeKey.currentState?.updateLocale();
  config.save();
  unawaited(LauncherTray.instance.refreshMenu());
  final display = normalized.isEmpty ? 'system' : normalized;
  addLog(.info, '切换界面语言：$display', tag: 'Setting');
}

/// 将未改过名的默认版本目录 / 分类名称按当前界面语言展示；用户自定义重命名后的名称原样返回
String localizedVersionFoldName(BuildContext context, String rawTag) {
  final l10n = context.maybeL10n ?? AppL10n.current;
  return switch (rawTag) {
    '默认文件夹' || 'Default Folder' => l10n.defaultVersionFolderName,
    '默认分类' || 'Default Category' => l10n.defaultVersionCategoryName,
    _ => rawTag,
  };
}
