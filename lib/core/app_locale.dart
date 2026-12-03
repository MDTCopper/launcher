import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// 应用本地化与区域策略：支持语言、系统语言与按地区回落规则
abstract final class AppLocalePolicy {
  /// 默认基准语言（同时为 ARB 编译期漏翻兜底语言）
  static const ui.Locale defaultLocale = ui.Locale('zh');

  /// 当前支持的显示语言
  static const List<ui.Locale> supportedLocales = <ui.Locale>[
    ui.Locale('zh'),
    ui.Locale('en'),
  ];

  /// 中文社区功能开放地区
  static const Set<String> chineseCommunityRegions = <String>{
    'CN',
    'HK',
    'MO',
    'TW',
  };

  /// 系统语言不在支持列表时，按地区回落到中文的地区集合
  static const Set<String> chineseFallbackRegions = <String>{
    'CN',
    'HK',
    'MO',
    'TW',
    'SG',
  };

  /// 测试用：覆盖中文社区地区判定，null 表示按系统地区判定
  @visibleForTesting
  static bool? debugOverrideChineseRegion;

  /// 归一化配置里保存的语言码：只保留 ''（跟随系统）/ 'zh' / 'en'
  static String normalizeStoredCode(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty) return '';
    final primary = normalized.split(RegExp(r'[-_]')).first;
    for (final locale in supportedLocales) {
      if (locale.languageCode == primary) return locale.languageCode;
    }
    return '';
  }

  /// 解析配置里保存的语言码，空串或不支持值返回 null（按跟随系统处理）
  static ui.Locale? parseStoredLocale(String localeCode) {
    final normalized = normalizeStoredCode(localeCode);
    if (normalized.isEmpty) return null;
    return ui.Locale(normalized);
  }

  /// 解析实际生效的显示语言
  ///
  /// 显式配置优先；跟随系统时先按系统首选语言列表匹配支持语种，
  /// 都不命中则按地区码回落（中文地区回落中文、其他地区回落英文），
  /// 拿不到地区码时兜底默认语言
  static ui.Locale resolveDisplayLocale({
    required String storedLocaleCode,
    required List<ui.Locale> systemLocales,
  }) {
    final explicit = parseStoredLocale(storedLocaleCode);
    if (explicit != null) return explicit;

    for (final systemLocale in systemLocales) {
      final languageCode = systemLocale.languageCode.toLowerCase();
      for (final supported in supportedLocales) {
        if (supported.languageCode == languageCode) return supported;
      }
    }

    final regionCode = _firstRegionCode(systemLocales);
    if (regionCode == null) return defaultLocale;
    if (chineseFallbackRegions.contains(regionCode)) {
      return const ui.Locale('zh');
    }
    return const ui.Locale('en');
  }

  /// 判断系统地区是否属于中文社区服务范围
  ///
  /// 与界面显示语言解耦：按系统地区码判定，拿不到地区码时退回看系统首选语言
  static bool isChineseCommunityRegion({
    required List<ui.Locale> systemLocales,
  }) {
    final override = debugOverrideChineseRegion;
    if (override != null) return override;

    final regionCode = _firstRegionCode(systemLocales);
    if (regionCode != null) {
      return chineseCommunityRegions.contains(regionCode);
    }
    if (systemLocales.isEmpty) return true;
    return systemLocales.first.languageCode.toLowerCase() == 'zh';
  }

  /// 当前运行环境的系统首选语言列表
  static List<ui.Locale> currentSystemLocales() {
    final locales = ui.PlatformDispatcher.instance.locales;
    if (locales.isNotEmpty) return locales;
    return <ui.Locale>[ui.PlatformDispatcher.instance.locale];
  }

  static String? _firstRegionCode(List<ui.Locale> locales) {
    for (final locale in locales) {
      final region = locale.countryCode?.trim().toUpperCase();
      if (region != null && region.isNotEmpty) return region;
    }
    return null;
  }
}

/// 区域能力统一开关：中文社区入口的单一真源
abstract final class AppRegionPolicy {
  /// 当前设备地区是否提供中文社区功能（MDTBBS 账号 / 好友 / 云存档 / 通知 / 联机）
  static bool get chineseCommunityEnabled =>
      AppLocalePolicy.isChineseCommunityRegion(
        systemLocales: AppLocalePolicy.currentSystemLocales(),
      );
}
