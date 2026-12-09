import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:path/path.dart' as p;

/// 桌面端界面渲染后端；修改后在下一次启动进程时生效
enum DesktopRendererBackend {
  skia('skia', 'Skia（默认）'),
  impeller('impeller', 'Impeller（实验）');

  const DesktopRendererBackend(this.id, this.label);

  final String id;
  final String label;

  static DesktopRendererBackend fromId(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == impeller.id) return impeller;
    return skia;
  }
}

/// 桌面端渲染后端持久化：写入配置的同时在数据根同步一份纯文本标记文件，
/// 供原生 C++ runner 在 Flutter 引擎初始化前零依赖读取
abstract final class DesktopRendererStore {
  static const String _configKey = 'desktopRenderer';
  static const String markerFileName = 'renderer.txt';

  static String get markerFilePath =>
      p.join(AppPaths.copperLauncher, markerFileName);

  /// 读取当前配置的渲染后端；未配置时默认返回 [DesktopRendererBackend.skia]
  static DesktopRendererBackend read() {
    final stored = config.setting.customSetting[_configKey];
    if (stored is String && stored.isNotEmpty) {
      return DesktopRendererBackend.fromId(stored);
    }
    try {
      final file = File(markerFilePath);
      if (file.existsSync()) {
        return DesktopRendererBackend.fromId(file.readAsStringSync());
      }
    } on Object {
      // 读取失败时回退默认 Skia
    }
    return DesktopRendererBackend.skia;
  }

  /// 保存渲染后端选择并立即落盘标记文件
  static void write(DesktopRendererBackend backend) {
    config.setting.customSetting[_configKey] = backend.id;
    config.save();
    _writeMarkerFile(backend);
  }

  static void _writeMarkerFile(DesktopRendererBackend backend) {
    try {
      final file = File(markerFilePath);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(backend.id, flush: true);
    } on Object {
      // 写标记失败不阻断设置页交互
    }
  }
}
