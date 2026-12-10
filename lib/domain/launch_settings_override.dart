import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// 启动前把启动器的覆盖项写进游戏 `settings.bin` 的一次结果
///
/// 给启动任务写「这次为什么写了 / 为什么没写」的诊断日志用；所有判断依据都在
/// 这里，启动任务不要自己再拼一遍
class LaunchSettingsOverrideResult {
  const LaunchSettingsOverrideResult({
    required this.supported,
    required this.overrideEnabled,
    this.fileExisted = false,
    this.readable = true,
    this.unreadableReason,
    this.keyCount = 0,
    this.readMillis = 0,
    this.changedKeys = const [],
    this.wrote = false,
    this.writeAttempts = 0,
    this.writeMillis = 0,
    this.writeError,
    this.verified = false,
    this.verifyFailedKeys = const [],
    this.fidelityDiffKeys = const [],
    this.writtenValues = const {},
  });

  /// 这个版本是否支持 settings 覆写（v7 起）
  final bool supported;

  /// 玩家开着「启动时覆盖游戏内部设置」吗
  final bool overrideEnabled;

  /// 读到文件之前文件在不在；不在 = 新版本第一次启动，会新建
  final bool fileExisted;

  /// 文件存在时能不能解开（文件不存在也算可写：空实例是正常的）
  final bool readable;

  /// 读不出来的原因（`fromFile` 捕获到的异常文本）
  final String? unreadableReason;

  /// 读取时的键数
  final int keyCount;

  /// 读取（含重试）耗时
  final int readMillis;

  /// 相对读取后的文件内容，这次真正改动的键名（即写入前后 diff）
  final List<String> changedKeys;

  /// 这次有没有真的写盘
  final bool wrote;

  /// 实际写盘次数（校验失败会重试一次，最多 2）
  final int writeAttempts;

  /// 写盘总耗时
  final int writeMillis;

  /// 写盘抛出的错误（有值表示写入失败）
  final String? writeError;

  /// 写后重读校验是否通过
  final bool verified;

  /// 校验不通过、且重试后仍不一致的键（这些键才是「覆写没生效」的直接证据）
  final List<String> verifyFailedKeys;

  /// 校验时发现的、并非本次写入目标却变了的键：编解码不保真的信号，不重试
  final List<String> fidelityDiffKeys;

  /// 这次写进去的键与期望值（起进程后再核一次「有没有被别的写者改回去」用）
  final Map<String, dynamic> writtenValues;

  /// 写后诊断用的单行摘要（进任务日志 / 运行日志）
  String get summary {
    if (!supported) return '该版本不支持（需要 v7 及以上）';
    final buffer = StringBuffer();
    if (!fileExisted) {
      buffer.write('文件不存在（首次启动，新建）');
    } else if (readable) {
      buffer.write('可读（$keyCount 键，$readMillis ms）');
    } else {
      buffer.write('读不出来：${unreadableReason ?? '未知原因'}');
      buffer.write('；本次未写入');
      return buffer.toString();
    }
    if (writeError != null) {
      buffer.write('；写入失败：$writeError');
      return buffer.toString();
    }
    if (changedKeys.isEmpty) {
      buffer.write('；写入：跳过（与现有文件一致）');
      return buffer.toString();
    }
    buffer.write(
      '；写入 ${changedKeys.length} 键（${_shortKeys(changedKeys)}），'
      '$writeMillis ms${writeAttempts > 1 ? '，校验失败重试 1 次' : ''}',
    );
    buffer.write(
      '；校验：${verified ? '通过' : '不一致（${_shortKeys(verifyFailedKeys)}）'}',
    );
    if (fidelityDiffKeys.isNotEmpty) {
      buffer.write('；另发现编解码保真差异键（${_shortKeys(fidelityDiffKeys)}）');
    }
    return buffer.toString();
  }

  static String _shortKeys(List<String> keys) {
    const maxShown = 8;
    if (keys.length <= maxShown) return keys.join(',');
    return '${keys.take(maxShown).join(',')}…共 ${keys.length} 个';
  }
}

/// 启动任务侧该把这次覆写结果当成哪种情况
///
/// 单独抽出来是为了钉住一个容易复发的分支错误：「盘上已一致、无需写入」的返回
/// `wrote=false, verified=false`，只是「还没写」，**不是校验失败**；
/// 只有真的写过（`wrote=true`）且校验没过才算失败
enum LaunchSettingsOverrideIssue {
  /// 正常：没写（已一致）或写了且校验通过
  none,

  /// 版本不支持 settings 覆写
  unsupported,

  /// settings.bin 读不出来，本次未写
  unreadable,

  /// 写盘失败
  writeFailed,

  /// 写了但写后校验不一致（重试后仍不一致）
  verifyMismatch,
}

/// 按覆写结果判定任务侧分支；`requested` = 玩家是否开了覆写 / 身份覆写
LaunchSettingsOverrideIssue launchSettingsOverrideIssue(
  LaunchSettingsOverrideResult result, {
  required bool requested,
}) {
  if (!result.supported) {
    return requested
        ? LaunchSettingsOverrideIssue.unsupported
        : LaunchSettingsOverrideIssue.none;
  }
  if (!result.readable) return LaunchSettingsOverrideIssue.unreadable;
  if (result.writeError != null) return LaunchSettingsOverrideIssue.writeFailed;
  if (result.wrote && !result.verified) {
    return LaunchSettingsOverrideIssue.verifyMismatch;
  }
  return LaunchSettingsOverrideIssue.none;
}

/// 读失败原因的可展示版本：通知 / 任务日志里不出现绝对路径与 Windows 用户名，
/// 原始异常文本只进运行日志
String settingsReadFailureHint(String? reason) {
  final text = reason ?? '';
  if (text.isEmpty) return '未知原因';
  if (text.contains('FormatException')) return '内容格式不认识';
  if (text.contains('FileSystemException') ||
      text.contains('PathNotFoundException') ||
      text.contains('OS Error')) {
    return '文件读不了（可能被其它程序占用）';
  }
  return '读取失败';
}

/// 启动前把覆盖项落到 `settings.bin`
///
/// 调用时机要求：**启动前云同步（[CloudAutoSync.beforeLaunch]）之后**——云恢复会把
/// `settings.bin` 整份换掉，先读再写会用旧快照判断「有没有变化」，导致刚恢复的差异
/// 被跳过、或者恢复内容被旧快照盖掉
///
/// 覆盖顺序与旧实现一致：窗口模式（fullscreen）→ 玩家覆盖补丁 → 游戏内身份 →
/// 联机时关闭失焦暂停（后者优先）
///
/// [landscape] 是「横竖屏行为与启动器同步」的专用通道，与上面的「启动时覆盖游戏内部
/// 设置」开关解耦：只要非 null 就写进 `settings.landscape`（Mindustry 移动端「锁定横屏」），
/// 不受 [overrideEnabled] 影响 —— 否则玩家关掉设置覆写时横竖屏就不同步了
///
/// 任何一步失败都不抛异常：设置覆写失败不该挡住启动，返回结果让调用方记日志 / 提示
Future<LaunchSettingsOverrideResult> applyLaunchSettingsOverride({
  required String settingPath,
  required bool supportsOverride,
  required bool overrideEnabled,
  required MindustrySettingsPatch settingsPatch,
  required bool fullscreen,
  required bool? landscape,
  required String? identityName,
  required int? identityColor,
  required bool forceBackgroundPauseOff,
  int readAttempts = 3,
  Duration readRetryDelay = const Duration(milliseconds: 120),
  @visibleForTesting void Function()? debugAfterWrite,
}) async {
  if (!supportsOverride) {
    return LaunchSettingsOverrideResult(
      supported: false,
      overrideEnabled: overrideEnabled,
    );
  }

  try {
    final fileExisted = File(settingPath).existsSync();
    final readStopwatch = Stopwatch()..start();
    var settings = MindustrySettings.fromFile(settingPath);
    // 文件在但暂时解不开（另一个写者刚截断 / Windows 共享冲突）时退避重读；
    // 真坏了重试也没用，几次之后就按「读不出来」跳过，绝不对空实例写回
    var attempt = 0;
    while (!settings.readable && attempt + 1 < readAttempts) {
      attempt++;
      await Future<void>.delayed(readRetryDelay * attempt);
      settings = MindustrySettings.fromFile(settingPath);
    }
    final readMillis = readStopwatch.elapsedMilliseconds;

    if (!settings.readable) {
      return LaunchSettingsOverrideResult(
        supported: true,
        overrideEnabled: overrideEnabled,
        fileExisted: fileExisted,
        readable: false,
        unreadableReason: settings.readError,
        readMillis: readMillis,
      );
    }

    final keyCount = settings.data.length;
    var changedKeys = _applyOverrides(
      settings,
      overrideEnabled: overrideEnabled,
      settingsPatch: settingsPatch,
      fullscreen: fullscreen,
      landscape: landscape,
      identityName: identityName,
      identityColor: identityColor,
      forceBackgroundPauseOff: forceBackgroundPauseOff,
    );
    if (changedKeys.isEmpty) {
      return LaunchSettingsOverrideResult(
        supported: true,
        overrideEnabled: overrideEnabled,
        fileExisted: fileExisted,
        keyCount: keyCount,
        readMillis: readMillis,
      );
    }

    final writeStopwatch = Stopwatch()..start();
    try {
      await settings.saveAsync();
    } catch (error) {
      return LaunchSettingsOverrideResult(
        supported: true,
        overrideEnabled: overrideEnabled,
        fileExisted: fileExisted,
        keyCount: keyCount,
        readMillis: readMillis,
        changedKeys: changedKeys,
        writeAttempts: 1,
        writeMillis: writeStopwatch.elapsedMilliseconds,
        writeError: '$error',
      );
    }
    var writeMillis = writeStopwatch.elapsedMilliseconds;
    debugAfterWrite?.call();

    var checked = _verifyWrite(settingPath, settings.data, changedKeys);
    // 只有「本次该改的键没落盘 / 整份键数对不上」才重试；
    // 非目标键的差异是编解码保真问题，重写一次也不会变，直接作为警告报出去
    if (checked.failedKeys.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      // 重试前重读当前文件再改再写：如果刚才是被别的写者盖掉，
      // 直接在旧内存上重写会把它刚写的内容一起盖掉
      final retrySettings = MindustrySettings.fromFile(settingPath);
      if (!retrySettings.readable) {
        return LaunchSettingsOverrideResult(
          supported: true,
          overrideEnabled: overrideEnabled,
          fileExisted: fileExisted,
          keyCount: keyCount,
          readMillis: readMillis,
          changedKeys: changedKeys,
          wrote: true,
          writeAttempts: 1,
          writeMillis: writeMillis,
          verified: false,
          verifyFailedKeys: checked.failedKeys,
          fidelityDiffKeys: checked.fidelityDiffKeys,
          writtenValues: _writtenValuesOf(settings, changedKeys),
        );
      }
      changedKeys = _applyOverrides(
        retrySettings,
        overrideEnabled: overrideEnabled,
        settingsPatch: settingsPatch,
        fullscreen: fullscreen,
        landscape: landscape,
        identityName: identityName,
        identityColor: identityColor,
        forceBackgroundPauseOff: forceBackgroundPauseOff,
      );
      if (changedKeys.isEmpty) {
        // 第二次看已经一致（第一次写其实落到别的视图 / 外部写者写进了同样的值）
        return LaunchSettingsOverrideResult(
          supported: true,
          overrideEnabled: overrideEnabled,
          fileExisted: fileExisted,
          keyCount: keyCount,
          readMillis: readMillis,
          wrote: true,
          writeAttempts: 1,
          writeMillis: writeMillis,
          verified: true,
        );
      }
      final retryStopwatch = Stopwatch()..start();
      try {
        await retrySettings.saveAsync();
      } catch (error) {
        return LaunchSettingsOverrideResult(
          supported: true,
          overrideEnabled: overrideEnabled,
          fileExisted: fileExisted,
          keyCount: keyCount,
          readMillis: readMillis,
          changedKeys: changedKeys,
          wrote: true,
          writeAttempts: 1,
          writeMillis: writeMillis,
          writeError: '$error',
        );
      }
      writeMillis += retryStopwatch.elapsedMilliseconds;
      debugAfterWrite?.call();
      checked = _verifyWrite(settingPath, retrySettings.data, changedKeys);
      return LaunchSettingsOverrideResult(
        supported: true,
        overrideEnabled: overrideEnabled,
        fileExisted: fileExisted,
        keyCount: keyCount,
        readMillis: readMillis,
        changedKeys: changedKeys,
        wrote: true,
        writeAttempts: 2,
        writeMillis: writeMillis,
        verified: checked.failedKeys.isEmpty,
        verifyFailedKeys: checked.failedKeys,
        fidelityDiffKeys: checked.fidelityDiffKeys,
        writtenValues: _writtenValuesOf(retrySettings, changedKeys),
      );
    }

    return LaunchSettingsOverrideResult(
      supported: true,
      overrideEnabled: overrideEnabled,
      fileExisted: fileExisted,
      keyCount: keyCount,
      readMillis: readMillis,
      changedKeys: changedKeys,
      wrote: true,
      writeAttempts: 1,
      writeMillis: writeMillis,
      verified: true,
      fidelityDiffKeys: checked.fidelityDiffKeys,
      writtenValues: _writtenValuesOf(settings, changedKeys),
    );
  } catch (error) {
    // 兜底：路径慌、权限怪这些都不该让游戏起不来
    return LaunchSettingsOverrideResult(
      supported: true,
      overrideEnabled: overrideEnabled,
      writeError: '$error',
    );
  }
}

/// 起进程后再核一次这次覆写的键还在不在
///
/// 启动前写完、进程起来之前还有一个空档：Steam 云可能在游戏启动时把 `saves/`
/// 里的旧 `settings.bin` 下回来，或者别的写者把文件换掉。这里只**读**不重写，
/// 返回被改掉的键名（空 = 覆写值仍在盘上）；调用方据此记一条用户可见日志
List<String> settingsOverrideKeysLostAfterStart(
  LaunchSettingsOverrideResult result,
  String settingPath,
) {
  if (!result.wrote || result.writtenValues.isEmpty) return const [];
  final reread = MindustrySettings.fromFile(settingPath);
  // 读不出来时判不了（可能正被别的进程写）：不在这里误报「被改回」
  if (!reread.readable) return const [];
  return [
    for (final entry in result.writtenValues.entries)
      if (!_sameValue(entry.value, reread.data[entry.key])) entry.key,
  ];
}

/// 取本次写入的键在内存里的期望值（写后校验 / 起进程后复核用）
Map<String, dynamic> _writtenValuesOf(
  MindustrySettings settings,
  List<String> changedKeys,
) => {for (final key in changedKeys) key: settings.data[key]};

/// 按旧实现的顺序把覆盖项应用到 [settings]，返回相对应用前改动的键名
List<String> _applyOverrides(
  MindustrySettings settings, {
  required bool overrideEnabled,
  required MindustrySettingsPatch settingsPatch,
  required bool fullscreen,
  required bool? landscape,
  required String? identityName,
  required int? identityColor,
  required bool forceBackgroundPauseOff,
}) {
  final before = Map<String, dynamic>.of(settings.data);

  settings.fullscreen = fullscreen;
  if (overrideEnabled) settings.applyPatch(settingsPatch);
  // 横竖屏同步是独立通道：不受 overrideEnabled 影响，放在补丁之后 —— 玩家在启动器
  // 明确选了「横屏锁定 / 跟随系统」，就该覆盖掉游戏内设置覆写里可能带的旧 landscape
  if (landscape != null) settings.landscape = landscape;
  if (identityName != null) {
    settings.name = identityName;
    if (identityColor != null) settings.color0 = identityColor;
  }
  if (forceBackgroundPauseOff) settings.backgroundPause = false;

  return [
    for (final entry in settings.data.entries)
      if (!before.containsKey(entry.key) ||
          !_sameValue(before[entry.key], entry.value))
        entry.key,
  ];
}

({List<String> failedKeys, List<String> fidelityDiffKeys}) _verifyWrite(
  String settingPath,
  Map<String, dynamic> expected,
  List<String> changedKeys,
) {
  final reread = MindustrySettings.fromFile(settingPath);
  if (!reread.readable) {
    return (
      failedKeys: List<String>.from(changedKeys),
      fidelityDiffKeys: const <String>[],
    );
  }
  final failed = <String>[];
  final fidelity = <String>[];
  final changed = changedKeys.toSet();
  // 键数变化是「整份被别的写者换掉」的强信号
  if (reread.data.length != expected.length) {
    failed.add('keys(${reread.data.length}/${expected.length})');
  }
  for (final entry in expected.entries) {
    if (_sameValue(entry.value, reread.data[entry.key])) continue;
    (changed.contains(entry.key) ? failed : fidelity).add(entry.key);
  }
  for (final key in reread.data.keys) {
    if (!expected.containsKey(key)) fidelity.add(key);
  }
  return (failedKeys: failed, fidelityDiffKeys: fidelity);
}

/// 值相等判断：binary 值（`Uint8List` / `List<int>`）比内容，其它直接比；
/// NaN 视为相等（否则一个 NaN 浮点值会让每次启动都判「有变化」）
bool _sameValue(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Uint8List || b is Uint8List) {
    if (a is! Uint8List || b is! Uint8List) return false;
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }
  if (a is double && b is double && a.isNaN && b.isNaN) return true;
  return a == b;
}
