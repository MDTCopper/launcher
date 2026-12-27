import 'package:flutter/foundation.dart';

/// 实例版本更新 / 转换期间的全局只读锁
///
/// 当 [GameVersionConvertTask] 运行时，锁定目标实例：
/// - 实例仍在列表 / 主页正常显示，但不可游玩、不可修改或删除；
/// - 图标组件监听此锁，自动覆盖「更新中」视觉层；
/// - 任务完成、失败或取消后统一释放锁。
class VersionConversionLock extends ChangeNotifier {
  VersionConversionLock._();

  static final VersionConversionLock instance = VersionConversionLock._();

  final Map<String, String> _locks = <String, String>{};

  /// 该实例是否正处于更新 / 转换锁定中
  bool isLocked(String versionId) => _locks.containsKey(versionId);

  /// 锁定该实例的活动任务 ID（未锁定时为 null）
  String? activeTaskIdOf(String versionId) => _locks[versionId];

  /// 当前所有处于锁定状态的实例 ID
  Set<String> get lockedVersionIds => Set<String>.unmodifiable(_locks.keys);

  /// 锁定实例；若已由其他任务锁定返回 false
  bool lock(String versionId, String taskId) {
    final existing = _locks[versionId];
    if (existing != null && existing != taskId) return false;
    if (existing == taskId) return true;
    _locks[versionId] = taskId;
    notifyListeners();
    return true;
  }

  /// 释放实例锁；传 [taskId] 时仅在持有者匹配时释放
  void unlock(String versionId, {String? taskId}) {
    final existing = _locks[versionId];
    if (existing == null) return;
    if (taskId != null && existing != taskId) return;
    _locks.remove(versionId);
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    if (_locks.isEmpty) return;
    _locks.clear();
    notifyListeners();
  }
}
