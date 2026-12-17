import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:flutter/foundation.dart';

/// 桌面图标跟随 App 内主题：安卓上切到对应 activity-alias，其他平台没有这层。
///
/// 只有 release 构建里有这 4 个 alias：debug / profile 的清单（android/app/src/debug|
/// profile/AndroidManifest.xml）把 alias 换成了 `MainActivity` 的固定 MAIN/LAUNCHER 入口，
/// 因此不调用原生切换 —— 否则会对已经不存在的组件调用 setComponentEnabledSetting。
Future<void> applyLauncherIcon(ThemeColor color) async {
  if (!kReleaseMode) return;
  if (!Platform.isAndroid) return;
  await AndroidCall.setLauncherIcon(
    color == ThemeColor.system ? ThemeColor.copper.name : color.name,
  );
}
