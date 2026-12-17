import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:system_info2/system_info2.dart' as s;
import 'package:win32/win32.dart';

import 'cgroup_memory.dart';

/// 系统信息查询
///
/// 各平台取内存的方式：
/// - Windows：[GlobalMemoryStatusEx] 原生 API，一次取总 / 可用内存
/// - Android：宿主通道 `getMemoryInfo`（ActivityManager 语义，应用可用内存）；
///   失败回退 `/proc/meminfo`（物理内存全局值）
/// - Linux：直接读 `/proc/meminfo`
/// - macOS：system_info2（`vm_stat` / `sysctl`，轻量，用 isolate 防阻塞）
///
/// **Linux / Android 的 `/proc/meminfo` 报的是宿主内核的内存**，在容器 / 受限环境里
/// 比应用实际能用的大得多（WSL2、docker、Android 的 app cgroup 都这样）⇒
/// 一律再与 cgroup 限额取 min，见 [CgroupMemory]
typedef MemoryReadings = ({int totalBytes, int freeBytes, int usableBytes});

/// 单次解析 `/proc/meminfo` 并只读一次 cgroup 限额（在 isolate 内调用，避免阻塞 UI 线程）
({int totalKiloBytes, int freeKiloBytes, int availableKiloBytes})
_readProcMeminfoSnapshot(void _) {
  int totalKb = 0;
  int freeKb = 0;
  int availableKb = 0;
  try {
    for (final line in File('/proc/meminfo').readAsLinesSync()) {
      if (line.startsWith('MemTotal:')) {
        totalKb = _parseMeminfoKb(line);
      } else if (line.startsWith('MemFree:')) {
        freeKb = _parseMeminfoKb(line);
      } else if (line.startsWith('MemAvailable:')) {
        availableKb = _parseMeminfoKb(line);
      }
      if (totalKb > 0 && freeKb > 0 && availableKb > 0) break;
    }
  } on Object {
    return (totalKiloBytes: 0, freeKiloBytes: 0, availableKiloBytes: 0);
  }

  final limit = CgroupMemory.limitBytes();
  int capKb(int kb) {
    if (limit == null) return kb;
    final bytes = kb * 1024;
    return (limit < bytes ? limit : bytes) ~/ 1024;
  }

  return (
    totalKiloBytes: capKb(totalKb),
    freeKiloBytes: capKb(freeKb),
    availableKiloBytes: capKb(availableKb),
  );
}

int _parseMeminfoKb(String line) {
  final parts = line.split(RegExp(r'\s+'));
  return parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
}

class SysInfo {
  /// Windows / Android 总物理内存缓存（运行期间物理内存总量不变）
  static int? _totalMemoryCache;

  /// 一次获取总 / 空闲 / 可用物理内存，避免进入启动设置页时在 UI 线程多次同步读文件或跨端调用
  static Future<MemoryReadings> getMemorySnapshot() async {
    if (Platform.isWindows) {
      final info = _windowsMemory();
      _totalMemoryCache ??= info.totalBytes;
      return (
        totalBytes: info.totalBytes,
        freeBytes: info.availableBytes,
        usableBytes: info.availableBytes,
      );
    }
    if (Platform.isAndroid) {
      final androidInfo = await _androidMemoryInfo();
      if (androidInfo != null) {
        final total = _totalMemoryCache ??= CgroupMemory.cap(androidInfo.totalMem);
        final avail = androidInfo.availMem;
        return (totalBytes: total, freeBytes: avail, usableBytes: avail);
      }
      final info = await compute(_readProcMeminfoSnapshot, null);
      final total = _totalMemoryCache ??= info.totalKiloBytes * 1024;
      return (
        totalBytes: total,
        freeBytes: info.freeKiloBytes * 1024,
        usableBytes: info.availableKiloBytes * 1024,
      );
    }
    if (Platform.isLinux) {
      final info = await compute(_readProcMeminfoSnapshot, null);
      return (
        totalBytes: info.totalKiloBytes * 1024,
        freeBytes: info.freeKiloBytes * 1024,
        usableBytes: info.availableKiloBytes * 1024,
      );
    }
    return _systemInfo2InIsolate(() {
      final total = s.SysInfo.getTotalPhysicalMemory();
      final free = s.SysInfo.getFreePhysicalMemory();
      final avail = s.SysInfo.getAvailablePhysicalMemory();
      return (totalBytes: total, freeBytes: free, usableBytes: avail);
    });
  }

  /// 总物理内存
  static Future<int> getTotalPhysicalMemory() async {
    if (Platform.isWindows) {
      return _totalMemoryCache ??= _windowsMemory().totalBytes;
    }
    if (Platform.isAndroid) {
      if (_totalMemoryCache != null) return _totalMemoryCache!;
      final total = (await _androidMemoryInfo())?.totalMem;
      if (total != null) return _totalMemoryCache = CgroupMemory.cap(total);
    }
    if (Platform.isLinux || Platform.isAndroid) {
      final info = await compute(_readProcMeminfoSnapshot, null);
      return info.totalKiloBytes * 1024;
    }
    return _systemInfo2InIsolate(() => s.SysInfo.getTotalPhysicalMemory());
  }

  /// 可用物理内存（字节）：实时查询
  static Future<int> getFreePhysicalMemory() async {
    if (Platform.isWindows) {
      return _windowsMemory().availableBytes;
    }
    if (Platform.isAndroid) {
      final available = (await _androidMemoryInfo())?.availMem;
      if (available != null) return available;
    }
    if (Platform.isLinux || Platform.isAndroid) {
      final info = _readProcMeminfo();
      return info.freeKiloBytes * 1024;
    }
    return _systemInfo2InIsolate(() => s.SysInfo.getFreePhysicalMemory());
  }

  /// 可用物理内存
  static Future<int> getAvailablePhysicalMemory() async {
    if (Platform.isLinux || Platform.isAndroid) {
      final info = _readProcMeminfo();
      return info.availableKiloBytes * 1024;
    }
    return _systemInfo2InIsolate(() => s.SysInfo.getAvailablePhysicalMemory());
  }

  /// 「可用」口径物理内存：供自动分配内存估算使用
  ///
  /// 各平台归一化（与 getFreePhysicalMemory / getAvailablePhysicalMemory 不同，
  /// 这里统一给「可被新增分配」的值）：
  /// - Windows：原生 [GlobalMemoryStatusEx] 的 `ullAvailPhys`（即可用物理）
  /// - Linux / Android：/proc/meminfo 的 `MemAvailable`（含可回收缓存）
  /// - macOS 及其它：system_info2 的 available（isolate 执行）
  static Future<int> getUsablePhysicalMemory() async {
    if (Platform.isWindows) {
      return _windowsMemory().availableBytes;
    }
    if (Platform.isLinux || Platform.isAndroid) {
      final info = _readProcMeminfo();
      return info.availableKiloBytes * 1024;
    }
    return _systemInfo2InIsolate(() => s.SysInfo.getAvailablePhysicalMemory());
  }

  /// 刷新率快照：只读，给运行日志用
  ///
  /// 帧率控制走 `flutter_displaymode` 插件，这里只回答「现在是哪档、面板最高多少」。
  /// 宿主查询失败时返回 null（非 Android 平台没有这个通道）。
  static Future<DisplayFrameRateInfo?> getDisplayFrameRate() async {
    if (!Platform.isAndroid) return null;
    try {
      return await AndroidCall.getDisplayFrameRateInfo();
    } on Object {
      return null;
    }
  }

  /// Android：ActivityManager 口径的内存信息；宿主异常时返回 null，
  /// 让调用方回退 `/proc/meminfo`
  static Future<MemorySnapshot?> _androidMemoryInfo() async {
    try {
      return await AndroidCall.getMemoryInfo();
    } on Object {
      return null;
    }
  }

  /// Linux / Android：读取 /proc/meminfo，一次解析总 / 可用 / 空闲内存
  ///
  /// 内容形如 `MemTotal:       32768508 kB`；[availableKiloBytes] 是
  /// MemAvailable（含可回收缓存），[freeKiloBytes] 是 MemFree（严格空闲）
  ///
  /// 三个值都先与 cgroup 限额取 min —— meminfo 报的是**宿主内核**的内存，
  /// 容器 / 受限环境里比应用实际能用的大
  static ({int totalKiloBytes, int freeKiloBytes, int availableKiloBytes})
  _readProcMeminfo() => _readProcMeminfoSnapshot(null);

  /// macOS 及其它平台：system_info2 通过进程查询，
  /// 放 isolate 执行避免阻塞 UI 线程
  static Future<R> _systemInfo2InIsolate<R>(R Function() callback) async {
    return compute<void, R>((_) => callback(), null);
  }

  /// Windows：调用 [GlobalMemoryStatusEx] 原生 API，一次拿到内存状态
  ///
  /// 原生结构体在 finally 里就归还了；必须在 free 前把字段读成 Dart 数值，
  /// 不能把结构体引用带出去，否则调用方拿到的是已释放内存
  static ({int totalBytes, int availableBytes}) _windowsMemory() {
    final status = calloc<MEMORYSTATUSEX>();
    try {
      status.ref.dwLength = sizeOf<MEMORYSTATUSEX>();
      GlobalMemoryStatusEx(status);
      return (
        totalBytes: status.ref.ullTotalPhys,
        availableBytes: status.ref.ullAvailPhys,
      );
    } finally {
      calloc.free(status);
    }
  }
}
