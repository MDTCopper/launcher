import 'dart:io';

import 'package:copper_launcher/generated/android_call.g.dart';

/// 横屏锁定：只有 Android 有系统方向可锁，其他平台直接返回。
///
/// 原生侧写 SharedPreferences 并立即改当前 Activity 的方向
/// （见 `android/app/src/main/kotlin/io/github/copper/launcher/system/ScreenOrientation.kt`）；
/// 关掉时恢复 `user` —— 有系统旋转锁就遵循锁，没锁时跟随传感器。
Future<void> applyLandscapeLock(bool locked) async {
  if (!Platform.isAndroid) return;
  await AndroidCall.setLandscapeLock(locked);
}
