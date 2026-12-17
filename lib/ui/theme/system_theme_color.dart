import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 手机系统动态主题色缓存（Android 12+ Material You / Monet 色板）。
///
/// 通过原生通道 `io.github.copper.launcher/dynamic_color` 读取 `system_accent1_500`，
/// 不依赖第三方插件；低版本 Android 或桌面端始终返回 `null` 并回退到默认黄铜主题。
class SystemThemeColor {
  SystemThemeColor._();

  static const MethodChannel _channel = MethodChannel(
    'io.github.copper.launcher/dynamic_color',
  );

  static Color? _cachedAccent;

  /// 最近一次从系统读到的动态强调色；不支持或尚未拉取时为 `null`。
  static Color? get accent => _cachedAccent;

  /// 当前设备是否已成功拿到系统动态色板。
  static bool get isSupported => _cachedAccent != null;

  /// 重新拉取系统动态色板；返回值表示是否与缓存不同（用于决定是否触发重建）。
  static Future<bool> refresh() async {
    if (!Platform.isAndroid) return false;
    Color? next;
    try {
      final raw = await _channel.invokeMethod<int>('getAccentColor');
      if (raw != null) {
        next = Color(raw);
      }
    } on MissingPluginException {
      next = null;
    } on PlatformException {
      next = null;
    }
    if (next == _cachedAccent) return false;
    _cachedAccent = next;
    return true;
  }

  /// 仅供单元测试注入或清空模拟系统色板。
  @visibleForTesting
  static void setAccentForTesting(Color? color) {
    _cachedAccent = color;
  }
}
