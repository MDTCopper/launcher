import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/util/io/mindustry_save_file/settings_bin_codec.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart' as p;

import '../../models.dart';

part 'settings.g.dart';

/// Mindustry settings.bin 数据类
///
/// 提供对 settings.bin 文件的读写、键值对存取、
/// 以及常用设置项的成员变量直接访问
///
/// ```dart
///
/////使用 Patch 批量修改（null 保留原值）
/// settings.applyPatch(MindustrySettingsPatch()
///   ..uiScale = 150
///   ..fullscreen = true,
/// );
///
/// ```
class MindustrySettings {
  /// 内部存储所有键值对；键名为 Mindustry 原始格式
  final Map<String, dynamic> _data;

  /// 来源文件路径（用于 [save]）
  String? _filePath;

  /// 这份实例是不是从**能读的**文件来的
  ///
  /// 文件不存在（新版本第一次启动）→ true：空实例是正常的；
  /// **文件在、但解不开 → false**：这种实例**绝不能整份写回去**，那会把玩家
  /// 的键位 / 存档标题（游戏把标题记在 `save-<文件名>-name`）之类全清掉
  final bool readable;

  /// 读失败的原因（给启动任务写诊断日志用）；[readable] 为 true 时为 null
  final String? readError;

  // ─────────────────────────────────────────
  // 构造函数
  // ─────────────────────────────────────────

  /// 从 Map 构建
  MindustrySettings._(
    this._data, [
    this._filePath,
    this.readable = true,
    this.readError,
  ]);

  /// 从 settings.bin 文件路径加载
  ///
  /// 文件不存在 → 空实例（[readable] 为 true，新版本第一次启动就是这种）；
  /// **文件在但读不出来 → 空实例且 [readable] 为 false**，调用方据此避免把它写回去
  factory MindustrySettings.fromFile(String path) {
    try {
      final file = File(path);
      if (!file.existsSync()) {
        return MindustrySettings._({}, path);
      }
      final bytes = file.readAsBytesSync();
      return MindustrySettings.fromBytes(bytes, path);
    } catch (error) {
      return MindustrySettings._({}, path, false, '$error');
    }
  }

  /// 创建具有所有默认值的设置实例
  factory MindustrySettings.defaults() {
    return MindustrySettings._({
      // ── 游戏 ──
      'saveinterval': 60,
      'autotarget': true,
      'keyboard': false,
      'crashreport': true,
      'communityservers': true,
      'savecreate': true,
      'blockreplace': true,
      'conveyorpathfinding': true,
      'hints': true,
      'logichints': true,
      'backgroundpause': true,
      'buildautopause': false,
      'distinctcontrolgroups': true,
      'doubletapmine': false,
      'commandmodehold': true,
      'modcrashdisable': true,
      'playerlimit': 16,
      'steampublichost': false,
      'console': false,

      // ── 图形 ──
      'uiscale': 100,
      'uiscalechanged': false,
      'screenshake': 4,
      'bloomintensity': 6,
      'bloomblur': 2,
      'fpscap': 240,
      'chatopacity': 100,
      'lasersopacity': 100,
      'preferredlaseropacity': 100,
      'unitlaseropacity': 100,
      'bridgeopacity': 100,
      'maxmagnificationmultiplierpercent': 100,
      'maxzoomingamemultiplier': 1.0,
      'minmagnificationmultiplierpercent': 100,
      'minzoomingamemultiplier': 1.0,
      'vsync': true,
      'fullscreen': false,
      'borderlesswindow': false,
      'landscape': false,
      'effects': true,
      'atmosphere': true,
      'drawlight': true,
      'destroyedblocks': true,
      'blockstatus': false,
      'playerchat': true,
      'coreitems': true,
      'minimap': true,
      'smoothcamera': true,
      'detach-camera': false,
      'position': false,
      'mouseposition': false,
      'fps': false,
      'playerindicators': true,
      'indicators': true,
      'showweather': true,
      'animatedwater': true,
      'animatedshields': true,
      'bloom': true,
      'pixelate': false,
      'linear': true,
      'skipcoreanimation': false,
      'hidedisplays': false,
      'macnotch': false,
      'swapdiagonal': false,
      'drawhitboxes': false,
      'showperformance': false,
      'showotherbuildplans': true,
      'showpings': true,
      'uiEdgePadding': 0,
      'logiclocalization': true,
      'touchscreen': false,

      // ── 音频 ──
      'alwaysmusic': false,
      'musicvol': 100,
      'sfxvol': 100,
      'ambientvol': 100,

      // ── 系统 ──
      'locale': 'default',
      'blocksync': true,
      'lastBuild': 0,
      'lastBuildString': '',
    });
  }

  // ─────────────────────────────────────────
  // 原始数据访问
  // ─────────────────────────────────────────

  /// 内部 Map；键名为 Mindustry 原始格式
  Map<String, dynamic> get data => _data;

  Iterable<String> get keys => _data.keys;
  dynamic operator [](String key) => _data[key];
  void operator []=(String key, dynamic value) => _data[key] = value;

  bool containsKey(String key) => _data.containsKey(key);

  void remove(String key) => _data.remove(key);

  // ─────────────────────────────────────────
  // 持久化
  // ─────────────────────────────────────────

  /// 保存到原始来源路径；未设置路径（非文件加载）时抛出 [StateError]
  void save() {
    if (_filePath == null) {
      throw StateError('未设置文件路径，请使用 saveTo(path)');
    }
    saveTo(_filePath!);
  }

  /// 写回文件前先确认这份实例**是从能读的文件来的**
  ///
  /// [readable] 为 false 说明文件在、但我们解不开 ⇒ 整份写回等于拿空实例把玩家的
  /// 键位 / 存档标题（游戏记在 `save-<文件名>-name`）全清掉 ⇒ **一律拒绝写**。
  /// 这是所有写回路径的唯一出口，调用方不必各自记得检查
  void _ensureWritable() {
    if (!readable) {
      throw StateError('settings.bin 读不出来，拒绝整份写回（那会清掉玩家的键位与存档标题）');
    }
  }

  void saveTo(String path) {
    _ensureWritable();
    _backupBeforeWrite(path);
    _filePath = path;
    final bytes = SettingsBinCodec.encode(_data);
    _writeBytesAtomicallySync(path, bytes);
  }

  Future<void> saveAsync() async {
    if (_filePath == null) {
      throw StateError('未设置文件路径，请使用 saveToAsync(path)');
    }
    await saveToAsync(_filePath!);
  }

  Future<void> saveToAsync(String path) async {
    _ensureWritable();
    _backupBeforeWrite(path);
    _filePath = path;
    final bytes = SettingsBinCodec.encode(_data);
    await _writeBytesAtomically(path, bytes);
  }

  /// 同进程并发写同一路径时，用来区分临时文件的自增序号
  static int _temporarySequence = 0;

  /// 旧临时文件超过这个时间才清：别的进程可能正往自己的临时文件里写
  static const Duration _staleTemporaryFileAge = Duration(minutes: 5);

  /// 改名替换失败时最多重试几次（Windows 上目标被读句柄 / 杀软短暂占着会「拒绝访问」）
  static const int _replaceAttempts = 3;

  /// 重试退避：第 n 次等 n × 10ms，合计最多 ~30ms
  static const Duration _replaceRetryDelay = Duration(milliseconds: 10);

  /// 下一次写盘用的临时文件与「挪开旧文件」用的备份文件（同一序号，成对出现）
  static ({File temporary, File backup}) _temporaryFilesFor(String path) {
    final sequence = ++_temporarySequence;
    return (
      temporary: File('$path.$pid.$sequence.tmp'),
      backup: File('$path.$pid.$sequence.old'),
    );
  }

  /// 清掉同目录里按我们命名规则留下的**旧**临时 / 备份文件
  ///
  /// 规则：`<文件名>.<pid>[.<序号>].(tmp|old)`；只清超过 [_staleTemporaryFileAge] 的
  /// （崩溃留下的都在这个时间之外），避免删掉另一个进程正在写的那份
  static void _cleanupStaleTemporaryFiles(String path) {
    try {
      final directory = File(path).parent;
      if (!directory.existsSync()) return;
      final pattern = RegExp(
        '^${RegExp.escape(p.basename(path))}\\.\\d+(\\.\\d+)*\\.(tmp|old)\$',
      );
      final now = DateTime.now();
      for (final entity in directory.listSync()) {
        if (entity is! File) continue;
        if (!pattern.hasMatch(p.basename(entity.path))) continue;
        try {
          if (now.difference(entity.lastModifiedSync()) <
              _staleTemporaryFileAge) {
            continue;
          }
          entity.deleteSync();
        } catch (_) {
          // 单个删不掉不影响这次写盘
        }
      }
    } catch (_) {
      // 扫目录失败不拦写盘
    }
  }

  static void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // 临时文件清不掉不影响本次结果
    }
  }

  /// 改名替换目标文件；成功返回 true
  ///
  /// Windows 上目标偶尔被读句柄 / 杀软短暂占着，`rename` 会报「拒绝访问」；
  /// 先试直接替换，不行就「挪开旧的再换」，仍失败就退避重试；
  /// 全部失败返回 false，由调用方退回直接覆盖（老行为，至少把值写进去）
  static bool _replaceByRenameSync(File temporary, File backup, String path) {
    for (var attempt = 0; attempt < _replaceAttempts; attempt++) {
      if (attempt > 0) sleep(_replaceRetryDelay * attempt);
      try {
        temporary.renameSync(path);
        return true;
      } on FileSystemException {
        // 接着试「挪开旧的再换」
      }
      final target = File(path);
      final hadOldFile = target.existsSync();
      try {
        if (hadOldFile) target.renameSync(backup.path);
        temporary.renameSync(path);
        if (hadOldFile) _deleteQuietly(backup);
        return true;
      } on FileSystemException {
        if (hadOldFile && backup.existsSync() && !target.existsSync()) {
          try {
            backup.renameSync(path);
          } on FileSystemException {
            // 还原不了就把旧文件留在备份名下，下次清理时还能看到
          }
        }
      }
    }
    return false;
  }

  static Future<bool> _replaceByRename(
    File temporary,
    File backup,
    String path,
  ) async {
    for (var attempt = 0; attempt < _replaceAttempts; attempt++) {
      // 退避用 sleep 而不是 Future.delayed：写盘发生在按键 / 启动这类
      // 交互路径上，测试里的假时钟不会替我们推定时器；最多也就几十毫秒
      if (attempt > 0) sleep(_replaceRetryDelay * attempt);
      try {
        await temporary.rename(path);
        return true;
      } on FileSystemException {
        // 接着试「挪开旧的再换」
      }
      final target = File(path);
      final hadOldFile = await target.exists();
      try {
        if (hadOldFile) await target.rename(backup.path);
        await temporary.rename(path);
        if (hadOldFile) _deleteQuietly(backup);
        return true;
      } on FileSystemException {
        if (hadOldFile && await backup.exists() && !await target.exists()) {
          try {
            await backup.rename(path);
          } on FileSystemException {
            // 还原不了就把旧文件留在备份名下，下次清理时还能看到
          }
        }
      }
    }
    return false;
  }

  /// 先写同目录临时文件再替换：写到一半被打断（崩溃 / 强杀 / 断电）时
  /// 盘上仍是上一份完整的 settings.bin，不会留下解不开的半截文件
  ///
  /// 临时文件带进程号与序号，两个进程、或同进程两个写者同时写也不会互相踩；
  /// 连改名替换都被占用挡着时退回直接覆盖，保证设置还能写进去
  static void _writeBytesAtomicallySync(String path, Uint8List bytes) {
    _cleanupStaleTemporaryFiles(path);
    final files = _temporaryFilesFor(path);
    var replaced = false;
    try {
      files.temporary.parent.createSync(recursive: true);
      files.temporary.writeAsBytesSync(bytes, flush: true);
      replaced = _replaceByRenameSync(files.temporary, files.backup, path);
    } finally {
      _deleteQuietly(files.temporary);
    }
    if (replaced) return;
    debugPrint('settings.bin 改名替换被占用挡着，退回直接覆盖：$path');
    File(path).writeAsBytesSync(bytes, flush: true);
  }

  static Future<void> _writeBytesAtomically(
    String path,
    Uint8List bytes,
  ) async {
    _cleanupStaleTemporaryFiles(path);
    final files = _temporaryFilesFor(path);
    var replaced = false;
    try {
      await files.temporary.parent.create(recursive: true);
      await files.temporary.writeAsBytes(bytes, flush: true);
      replaced = await _replaceByRename(files.temporary, files.backup, path);
    } finally {
      try {
        if (await files.temporary.exists()) await files.temporary.delete();
      } catch (_) {
        // 临时文件清不掉不影响本次结果
      }
    }
    if (replaced) return;
    debugPrint('settings.bin 改名替换被占用挡着，退回直接覆盖：$path');
    await File(path).writeAsBytes(bytes, flush: true);
  }

  /// 写回前先留一份底：`<path>.copper-backup`（只留一份，下次写覆盖它）
  ///
  /// 我们这套 `decode → encode` 万一不保真（或以后有人改坏），玩家的键位与存档标题
  /// （游戏记在 `save-<文件名>-name`）还能从这份找回来。放在数据根 ——
  /// **不在 Steam 云会扫的目录里，也不会进我们的云包**（云包只收清单点名的文件）
  ///
  /// 留底失败不拦写入（它本来就是"更保险"那一步）
  void _backupBeforeWrite(String path) {
    try {
      final file = File(path);
      if (!file.existsSync()) return;
      File('$path.copper-backup').writeAsBytesSync(file.readAsBytesSync());
    } catch (_) {}
  }

  // ─────────────────────────────────────────
  // 便捷工厂
  // ─────────────────────────────────────────

  /// 从 Uint8List 字节加载
  factory MindustrySettings.fromBytes(Uint8List bytes, [String? path]) {
    final decoded = SettingsBinCodec.decode(bytes);
    return MindustrySettings._(decoded, path);
  }

  MindustrySettings copy() {
    return MindustrySettings._(Map<String, dynamic>.from(_data), _filePath);
  }

  /// 使用 [patch] 覆盖设置；仅替换 patch 中非 null 的字段
  ///
  /// ```dart
  /// settings.applyPatch(MindustrySettingsPatch()
  ///   ..fullscreen = true
  ///   ..uiScale = 150,
  /// );
  /// ```
  void applyPatch(MindustrySettingsPatch patch) {
    patch._applyTo(this);
  }

  // ═══════════════════════════════════════════
  // 常用设置成员变量
  // ═══════════════════════════════════════════

  // ── 游戏设置 ──

  /// 自动保存间隔
  int get saveInterval => _data['saveinterval'] as int? ?? 60;

  set saveInterval(int v) => _data['saveinterval'] = v;

  /// 移动端：自动瞄准
  bool get autoTarget => _data['autotarget'] as bool? ?? true;

  set autoTarget(bool v) => _data['autotarget'] = v;

  /// 移动端：键盘模式
  bool get keyboard => _data['keyboard'] as bool? ?? false;

  set keyboard(bool v) => _data['keyboard'] = v;

  /// 崩溃报告
  bool get crashReport => _data['crashreport'] as bool? ?? true;

  set crashReport(bool v) => _data['crashreport'] = v;

  /// 社区服务器列表
  bool get communityServers => _data['communityservers'] as bool? ?? true;

  set communityServers(bool v) => _data['communityservers'] = v;

  /// 自动创建存档
  bool get saveCreate => _data['savecreate'] as bool? ?? true;

  set saveCreate(bool v) => _data['savecreate'] = v;

  /// 方块替换
  bool get blockReplace => _data['blockreplace'] as bool? ?? true;

  set blockReplace(bool v) => _data['blockreplace'] = v;

  /// 传送带寻路
  bool get conveyorPathfinding => _data['conveyorpathfinding'] as bool? ?? true;

  set conveyorPathfinding(bool v) => _data['conveyorpathfinding'] = v;

  /// 提示
  bool get hints => _data['hints'] as bool? ?? true;

  set hints(bool v) => _data['hints'] = v;

  /// 逻辑提示
  bool get logicHints => _data['logichints'] as bool? ?? true;

  set logicHints(bool v) => _data['logichints'] = v;

  /// 后台暂停
  bool get backgroundPause => _data['backgroundpause'] as bool? ?? true;

  set backgroundPause(bool v) => _data['backgroundpause'] = v;

  /// 建造自动暂停
  bool get buildAutoPause => _data['buildautopause'] as bool? ?? false;

  set buildAutoPause(bool v) => _data['buildautopause'] = v;

  /// 分离控制组
  bool get distinctControlGroups =>
      _data['distinctcontrolgroups'] as bool? ?? true;

  set distinctControlGroups(bool v) => _data['distinctcontrolgroups'] = v;

  /// 双击挖矿
  bool get doubleTapMine => _data['doubletapmine'] as bool? ?? false;

  set doubleTapMine(bool v) => _data['doubletapmine'] = v;

  /// 长按指挥模式
  bool get commandModeHold => _data['commandmodehold'] as bool? ?? true;

  set commandModeHold(bool v) => _data['commandmodehold'] = v;

  /// Mod 崩溃时禁用
  bool get modCrashDisable => _data['modcrashdisable'] as bool? ?? true;

  set modCrashDisable(bool v) => _data['modcrashdisable'] = v;

  /// Steam：玩家上限 (2-32)
  int get playerLimit => _data['playerlimit'] as int? ?? 16;

  set playerLimit(int v) => _data['playerlimit'] = v;

  /// Steam：公开主机
  bool get steamPublicHost => _data['steampublichost'] as bool? ?? false;

  set steamPublicHost(bool v) => _data['steampublichost'] = v;

  /// 控制台
  bool get console => _data['console'] as bool? ?? false;

  set console(bool v) => _data['console'] = v;

  // ── 图形设置 ──

  /// UI 缩放百分比 (25-300)
  int get uiScale => _data['uiscale'] as int? ?? 100;

  set uiScale(int v) => _data['uiscale'] = v;

  /// UI 缩放是否被手动改变
  bool get uiScaleChanged => _data['uiscalechanged'] as bool? ?? false;

  set uiScaleChanged(bool v) => _data['uiscalechanged'] = v;

  /// 屏幕震动 (0-8) x 0.25 %
  int get screenShake => _data['screenshake'] as int? ?? 4;

  set screenShake(int v) => _data['screenshake'] = v;

  /// 泛光强度 (0-16) x 25%
  int get bloomIntensity => _data['bloomintensity'] as int? ?? 6;

  set bloomIntensity(int v) => _data['bloomintensity'] = v;

  /// 泛光模糊 (1-16)
  int get bloomBlur => _data['bloomblur'] as int? ?? 2;

  set bloomBlur(int v) => _data['bloomblur'] = v;

  /// FPS 上限 (10-245, >240=无限制)
  int get fpsCap => _data['fpscap'] as int? ?? 240;

  set fpsCap(int v) => _data['fpscap'] = v;

  /// 聊天不透明度 (0-100)
  int get chatOpacity => _data['chatopacity'] as int? ?? 100;

  set chatOpacity(int v) => _data['chatopacity'] = v;

  /// 激光不透明度 (0-100)
  int get lasersOpacity => _data['lasersopacity'] as int? ?? 100;

  set lasersOpacity(int v) => _data['lasersopacity'] = v;

  /// 用户偏好激光不透明度
  int get preferredLaserOpacity =>
      _data['preferredlaseropacity'] as int? ?? 100;

  set preferredLaserOpacity(int v) => _data['preferredlaseropacity'] = v;

  /// 单位激光不透明度 (0-100)
  int get unitLaserOpacity => _data['unitlaseropacity'] as int? ?? 100;

  set unitLaserOpacity(int v) => _data['unitlaseropacity'] = v;

  /// 桥梁不透明度 (0-100)
  int get bridgeOpacity => _data['bridgeopacity'] as int? ?? 100;

  set bridgeOpacity(int v) => _data['bridgeopacity'] = v;

  /// 最大缩放倍数百分比 (100-200)
  int get maxMagnificationMultiplierPercent =>
      _data['maxmagnificationmultiplierpercent'] as int? ?? 100;

  set maxMagnificationMultiplierPercent(int v) =>
      _data['maxmagnificationmultiplierpercent'] = v;

  /// 最大缩放倍数
  double get maxZoomInGameMultiplier =>
      (_data['maxzoomingamemultiplier'] as num?)?.toDouble() ?? 1.0;

  set maxZoomInGameMultiplier(double v) => _data['maxzoomingamemultiplier'] = v;

  /// 最小缩放倍数百分比 (100-300)
  int get minMagnificationMultiplierPercent =>
      _data['minmagnificationmultiplierpercent'] as int? ?? 100;

  set minMagnificationMultiplierPercent(int v) =>
      _data['minmagnificationmultiplierpercent'] = v;

  /// 最小缩放倍数
  double get minZoomInGameMultiplier =>
      (_data['minzoomingamemultiplier'] as num?)?.toDouble() ?? 1.0;

  set minZoomInGameMultiplier(double v) => _data['minzoomingamemultiplier'] = v;

  /// 垂直同步
  bool get vsync => _data['vsync'] as bool? ?? true;

  set vsync(bool v) => _data['vsync'] = v;

  /// 全屏
  bool get fullscreen => _data['fullscreen'] as bool? ?? false;

  set fullscreen(bool v) => _data['fullscreen'] = v;

  /// 无边框窗口
  bool get borderlessWindow => _data['borderlesswindow'] as bool? ?? false;

  set borderlessWindow(bool v) => _data['borderlesswindow'] = v;

  /// 强制横屏（移动端）
  bool get landscape => _data['landscape'] as bool? ?? false;

  set landscape(bool v) => _data['landscape'] = v;

  /// 特效
  bool get effects => _data['effects'] as bool? ?? true;

  set effects(bool v) => _data['effects'] = v;

  /// 大气效果
  bool get atmosphere => _data['atmosphere'] as bool? ?? true;

  set atmosphere(bool v) => _data['atmosphere'] = v;

  /// 光照渲染
  bool get drawLight => _data['drawlight'] as bool? ?? true;

  set drawLight(bool v) => _data['drawlight'] = v;

  /// 方块残骸
  bool get destroyedBlocks => _data['destroyedblocks'] as bool? ?? true;

  set destroyedBlocks(bool v) => _data['destroyedblocks'] = v;

  /// 方块状态显示
  bool get blockStatus => _data['blockstatus'] as bool? ?? false;

  set blockStatus(bool v) => _data['blockstatus'] = v;

  /// 玩家聊天
  bool get playerChat => _data['playerchat'] as bool? ?? true;

  set playerChat(bool v) => _data['playerchat'] = v;

  /// 核心物品显示
  bool get coreItems => _data['coreitems'] as bool? ?? true;

  set coreItems(bool v) => _data['coreitems'] = v;

  /// 小地图
  bool get minimap => _data['minimap'] as bool? ?? true;

  set minimap(bool v) => _data['minimap'] = v;

  /// 平滑镜头
  bool get smoothCamera => _data['smoothcamera'] as bool? ?? true;

  set smoothCamera(bool v) => _data['smoothcamera'] = v;

  /// 分离镜头
  bool get detachCamera => _data['detach-camera'] as bool? ?? false;

  set detachCamera(bool v) => _data['detach-camera'] = v;

  /// 坐标显示
  bool get position => _data['position'] as bool? ?? false;

  set position(bool v) => _data['position'] = v;

  /// 鼠标坐标
  bool get mousePosition => _data['mouseposition'] as bool? ?? false;

  set mousePosition(bool v) => _data['mouseposition'] = v;

  /// FPS 显示
  bool get fps => _data['fps'] as bool? ?? false;

  set fps(bool v) => _data['fps'] = v;

  /// 玩家指示器
  bool get playerIndicators => _data['playerindicators'] as bool? ?? true;

  set playerIndicators(bool v) => _data['playerindicators'] = v;

  /// 指示器
  bool get indicators => _data['indicators'] as bool? ?? true;

  set indicators(bool v) => _data['indicators'] = v;

  /// 天气效果
  bool get showWeather => _data['showweather'] as bool? ?? true;

  set showWeather(bool v) => _data['showweather'] = v;

  /// 动态水面
  bool get animatedWater => _data['animatedwater'] as bool? ?? true;

  set animatedWater(bool v) => _data['animatedwater'] = v;

  /// 动态护盾
  bool get animatedShields => _data['animatedshields'] as bool? ?? true;

  set animatedShields(bool v) => _data['animatedshields'] = v;

  /// 泛光效果
  bool get bloom => _data['bloom'] as bool? ?? true;

  set bloom(bool v) => _data['bloom'] = v;

  /// 像素化
  bool get pixelate => _data['pixelate'] as bool? ?? false;

  set pixelate(bool v) => _data['pixelate'] = v;

  /// 线性过滤
  bool get linear => _data['linear'] as bool? ?? true;

  set linear(bool v) => _data['linear'] = v;

  /// 跳过核心动画
  bool get skipCoreAnimation => _data['skipcoreanimation'] as bool? ?? false;

  set skipCoreAnimation(bool v) => _data['skipcoreanimation'] = v;

  /// 隐藏显示屏
  bool get hideDisplays => _data['hidedisplays'] as bool? ?? false;

  set hideDisplays(bool v) => _data['hidedisplays'] = v;

  /// Mac 刘海屏适配
  bool get macNotch => _data['macnotch'] as bool? ?? false;

  set macNotch(bool v) => _data['macnotch'] = v;

  /// 对角交换
  bool get swapDiagonal => _data['swapdiagonal'] as bool? ?? false;

  set swapDiagonal(bool v) => _data['swapdiagonal'] = v;

  /// 显示碰撞箱（开发者）
  bool get drawHitBoxes => _data['drawhitboxes'] as bool? ?? false;

  set drawHitBoxes(bool v) => _data['drawhitboxes'] = v;

  /// 显示性能表现（开发者）
  bool get showPerformance => _data['showperformance'] as bool? ?? false;

  set showPerformance(bool v) => _data['showperformance'] = v;

  /// 显示其他玩家的建筑规划
  bool get showOtherBuildPlans => _data['showotherbuildplans'] as bool? ?? true;

  set showOtherBuildPlans(bool v) => _data['showotherbuildplans'] = v;

  /// 显示标记
  bool get showPings => _data['showpings'] as bool? ?? true;

  set showPings(bool v) => _data['showpings'] = v;

  /// UI 内边距 (0-100)
  int get uiEdgePadding => _data['uiEdgePadding'] as int? ?? 0;

  set uiEdgePadding(int v) => _data['uiEdgePadding'] = v;

  /// 逻辑本地化
  bool get logicLocalization => _data['logiclocalization'] as bool? ?? true;

  set logicLocalization(bool v) => _data['logiclocalization'] = v;

  /// 触屏模式（移动端）
  bool get touchscreen => _data['touchscreen'] as bool? ?? false;

  set touchscreen(bool v) => _data['touchscreen'] = v;

  // ── 音频设置 ──

  /// 始终播放音乐
  bool get alwaysMusic => _data['alwaysmusic'] as bool? ?? false;

  set alwaysMusic(bool v) => _data['alwaysmusic'] = v;

  /// 音乐音量 (0-100)
  int get musicVol => _data['musicvol'] as int? ?? 100;

  set musicVol(int v) => _data['musicvol'] = v;

  /// 音效音量 (0-100)
  int get sfxVol => _data['sfxvol'] as int? ?? 100;

  set sfxVol(int v) => _data['sfxvol'] = v;

  /// 环境音量 (0-100)
  int get ambientVol => _data['ambientvol'] as int? ?? 100;

  set ambientVol(int v) => _data['ambientvol'] = v;

  // ── 系统设置 ──

  /// 玩家昵称（显示名，联机加入/开房时使用）
  String get name => _data['name'] as String? ?? '';

  set name(String v) => _data['name'] = v;

  /// 玩家 UUID（全局身份 ID，Mindustry 首次启动时自动生成，用于服务器端
  /// 识别玩家：封禁、白名单、管理员等）
  String get uuid => _data['uuid'] as String? ?? '';

  set uuid(String v) => _data['uuid'] = v;

  /// 玩家名字颜色（settings 键 `color-0`，arc `rgba8888` 编码：0xRRGGBBAA）
  int get color0 => _data['color-0'] as int? ?? 0;

  set color0(int v) => _data['color-0'] = v;

  /// 语言
  String get locale => _data['locale'] as String? ?? 'default';

  set locale(String v) => _data['locale'] = v;

  /// 方块同步
  bool get blockSync => _data['blocksync'] as bool? ?? true;

  set blockSync(bool v) => _data['blocksync'] = v;

  /// 上次构建号
  int get lastBuild => _data['lastBuild'] as int? ?? 0;

  set lastBuild(int v) => _data['lastBuild'] = v;

  /// 上次构建版本字符串
  String get lastBuildString => _data['lastBuildString'] as String? ?? '';

  set lastBuildString(String v) => _data['lastBuildString'] = v;

  /// 解锁数据（可能为 UBJson Map）
  dynamic get unlocks => _data['unlocks'];

  set unlocks(dynamic v) => _data['unlocks'] = v;

  //
  // /// 用户服务 ID
  // String? get usid => _data['usid'] as String?;
  // set usid(String? v) => _data['usid'] = v;
  //
  // /// 用户 UUID
  // String? get uuid => _data['uuid'] as String?;
  // set uuid(String? v) => _data['uuid'] = v;

  // ─────────────────────────────────────────
  // Mod 状态
  // ─────────────────────────────────────────

  /// 获取所有 mod 的启用状态列表
  ///
  /// 键为 mod 内部名（Mindustry 中 `meta.name` 小写化、空格转 `-`），
  /// 值为是否启用；对应 settings.bin 中的 `mod-<name>-enabled` 键，
  /// `mod-<name>-repo` 等其它键会被忽略
  ///
  /// 未出现在列表中的 mod 视为启用（Mindustry 侧默认值为 true）；settings.bin 只持久化
  /// 「是否启用」这一种标记，内容错误、依赖缺失、循环依赖等其余 [ModState] 是游戏加载时的
  /// 运行时状态，需结合 [Mod.applyModStates] 与依赖解析结果判断
  Map<String, bool> get modStates {
    final result = <String, bool>{};
    _data.forEach((key, value) {
      // 前后缀共 12 个字符：键名不比它长时取不出内部名（如键名恰好是 `mod-enabled`）
      if (key.length > 12 &&
          key.startsWith('mod-') &&
          key.endsWith('-enabled') &&
          value is bool) {
        result[key.substring(4, key.length - 8)] = value;
      }
    });
    return result;
  }

  /// 设置某个 mod 的启用状态
  ///
  /// [modName] 为 mod 内部名（小写、空格转 `-`）；传入 [enabled] 为 null 时移除记录，
  /// 游戏将恢复默认（启用）
  void setModEnabled(String modName, bool? enabled) {
    final key = 'mod-$modName-enabled';
    if (enabled == null) {
      _data.remove(key);
    } else {
      _data[key] = enabled;
    }
  }

  // ─────────────────────────────────────────
  // 辅助方法
  // ─────────────────────────────────────────

  /// 获取布尔设置
  bool getBool(String key, [bool orDefault = false]) =>
      _data[key] as bool? ?? orDefault;

  /// 获取整数设置
  int getInt(String key, [int orDefault = 0]) =>
      _data[key] as int? ?? orDefault;

  /// 获取浮点设置
  double getDouble(String key, [double orDefault = 0.0]) {
    final v = _data[key];
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return orDefault;
  }

  /// 获取字符串设置
  String getString(String key, [String orDefault = '']) =>
      _data[key] as String? ?? orDefault;

  /// 设置值
  void set(String key, dynamic value) => _data[key] = value;

  /// 将未知键保留但同步默认值到已知键
  ///
  /// 这对加载旧版或损坏的 settings.bin 很有用：保留用户数据中未知键不变，
  /// 同时为缺失的已知键填充默认值
  void ensureDefaults() {
    final defaults = MindustrySettings.defaults()._data;
    for (final entry in defaults.entries) {
      _data.putIfAbsent(entry.key, () => entry.value);
    }
  }

  @override
  String toString() {
    final sb = StringBuffer('MindustrySettings(${_data.length} keys)');
    if (_filePath != null) {
      sb.write(' [$_filePath]');
    }
    return sb.toString();
  }
}

// ═══════════════════════════════════════════
// 设置补丁类
// ═══════════════════════════════════════════

/// 用于批量修改 [MindustrySettings] 的补丁
///
/// 所有字段可为 null，null 表示"不修改"，仅非 null 字段会被应用到目标
/// [MindustrySettings]
///
/// 支持通过 [MindustrySettingsPatch.fromJson] 从 JSON 反序列化，
/// 也支持 [toJson] 序列化回 JSON（仅序列化非 null 字段）
///
/// 用法：
/// ```dart
/// // 链式调用覆盖显示设置
/// settings.applyPatch(MindustrySettingsPatch()
///   ..fullscreen = true
///   ..fpsCap = 144
///   ..uiScale = 125
///   ..musicVol = 0,
/// );
///
/// // 从 JSON 反序列化
/// final patch = MindustrySettingsPatch.fromJson({
///   'fullscreen': true,
///   'fpsCap': 144,
/// });
/// ```
@JsonSerializable()
class MindustrySettingsPatch {
  // ── 游戏 ──

  /// 自动保存间隔（秒）
  @JsonKey(name: 'saveInterval')
  int? saveInterval;

  /// 移动端：自动瞄准
  @JsonKey(name: 'autoTarget')
  bool? autoTarget;

  /// 移动端：键盘模式
  @JsonKey(name: 'keyboard')
  bool? keyboard;

  /// 发送崩溃报告
  @JsonKey(name: 'crashReport')
  bool? crashReport;

  /// 显示社区服务器列表
  @JsonKey(name: 'communityServers')
  bool? communityServers;

  /// 自动创建存档
  @JsonKey(name: 'saveCreate')
  bool? saveCreate;

  /// 方块替换
  @JsonKey(name: 'blockReplace')
  bool? blockReplace;

  /// 传送带寻路
  @JsonKey(name: 'conveyorPathfinding')
  bool? conveyorPathfinding;

  /// 游戏内提示
  @JsonKey(name: 'hints')
  bool? hints;

  /// 逻辑处理器提示
  @JsonKey(name: 'logicHints')
  bool? logicHints;

  /// 窗口失焦时暂停游戏
  @JsonKey(name: 'backgroundPause')
  bool? backgroundPause;

  /// 进入建造模式时自动暂停
  @JsonKey(name: 'buildAutoPause')
  bool? buildAutoPause;

  /// 分离控制组（移动端）
  @JsonKey(name: 'distinctControlGroups')
  bool? distinctControlGroups;

  /// 双击挖矿（移动端）
  @JsonKey(name: 'doubleTapMine')
  bool? doubleTapMine;

  /// 长按进入指挥模式
  @JsonKey(name: 'commandModeHold')
  bool? commandModeHold;

  /// Mod 引发崩溃时自动禁用
  @JsonKey(name: 'modCrashDisable')
  bool? modCrashDisable;

  /// Steam：联机玩家上限 (2-32)
  @JsonKey(name: 'playerLimit')
  int? playerLimit;

  /// Steam：公开主机
  @JsonKey(name: 'steamPublicHost')
  bool? steamPublicHost;

  /// 开启内置控制台
  @JsonKey(name: 'console')
  bool? console;

  // ── 图形 ──

  /// UI 缩放百分比 (25-300)
  @JsonKey(name: 'uiScale')
  int? uiScale;

  /// UI 缩放是否被手动改变过
  @JsonKey(name: 'uiScaleChanged')
  bool? uiScaleChanged;

  /// 屏幕震动强度 (0-8)
  @JsonKey(name: 'screenShake')
  int? screenShake;

  /// 泛光强度 (0-16)
  @JsonKey(name: 'bloomIntensity')
  int? bloomIntensity;

  /// 泛光模糊程度 (1-16)
  @JsonKey(name: 'bloomBlur')
  int? bloomBlur;

  /// FPS 上限 (10-245, >=246 无限制)
  @JsonKey(name: 'fpsCap')
  int? fpsCap;

  /// 聊天框不透明度 (0-100)
  @JsonKey(name: 'chatOpacity')
  int? chatOpacity;

  /// 激光不透明度 (0-100)
  @JsonKey(name: 'lasersOpacity')
  int? lasersOpacity;

  /// 用户设定的激光不透明度偏好
  @JsonKey(name: 'preferredLaserOpacity')
  int? preferredLaserOpacity;

  /// 单位激光不透明度 (0-100)
  @JsonKey(name: 'unitLaserOpacity')
  int? unitLaserOpacity;

  /// 桥梁不透明度 (0-100)
  @JsonKey(name: 'bridgeOpacity')
  int? bridgeOpacity;

  /// 最大缩放倍数百分比 (100-200)
  @JsonKey(name: 'maxMagnificationMultiplierPercent')
  int? maxMagnificationMultiplierPercent;

  /// 游戏内最大缩放倍数
  @JsonKey(name: 'maxZoomInGameMultiplier')
  double? maxZoomInGameMultiplier;

  /// 最小缩放倍数百分比 (100-300)
  @JsonKey(name: 'minMagnificationMultiplierPercent')
  int? minMagnificationMultiplierPercent;

  /// 游戏内最小缩放倍数
  @JsonKey(name: 'minZoomInGameMultiplier')
  double? minZoomInGameMultiplier;

  /// 垂直同步
  @JsonKey(name: 'vsync')
  bool? vsync;

  /// 全屏模式
  @JsonKey(name: 'fullscreen')
  bool? fullscreen;

  /// 无边框窗口模式
  @JsonKey(name: 'borderlessWindow')
  bool? borderlessWindow;

  /// 强制横屏（移动端）
  @JsonKey(name: 'landscape')
  bool? landscape;

  /// 显示粒子特效
  @JsonKey(name: 'effects')
  bool? effects;

  /// 显示大气效果
  @JsonKey(name: 'atmosphere')
  bool? atmosphere;

  /// 光照渲染
  @JsonKey(name: 'drawLight')
  bool? drawLight;

  /// 显示被摧毁方块的残骸
  @JsonKey(name: 'destroyedBlocks')
  bool? destroyedBlocks;

  /// 方块状态覆盖层
  @JsonKey(name: 'blockStatus')
  bool? blockStatus;

  /// 显示玩家聊天消息
  @JsonKey(name: 'playerChat')
  bool? playerChat;

  /// 显示核心物品数量
  @JsonKey(name: 'coreItems')
  bool? coreItems;

  /// 显示小地图
  @JsonKey(name: 'minimap')
  bool? minimap;

  /// 平滑镜头移动
  @JsonKey(name: 'smoothCamera')
  bool? smoothCamera;

  /// 分离镜头（调试用）
  @JsonKey(name: 'detachCamera')
  bool? detachCamera;

  /// 显示玩家坐标
  @JsonKey(name: 'position')
  bool? position;

  /// 显示鼠标坐标
  @JsonKey(name: 'mousePosition')
  bool? mousePosition;

  /// 显示帧率
  @JsonKey(name: 'fps')
  bool? fps;

  /// 显示玩家指示器
  @JsonKey(name: 'playerIndicators')
  bool? playerIndicators;

  /// 显示各类指示器
  @JsonKey(name: 'indicators')
  bool? indicators;

  /// 显示天气效果
  @JsonKey(name: 'showWeather')
  bool? showWeather;

  /// 动态水面效果
  @JsonKey(name: 'animatedWater')
  bool? animatedWater;

  /// 动态护盾效果
  @JsonKey(name: 'animatedShields')
  bool? animatedShields;

  /// 泛光后期效果
  @JsonKey(name: 'bloom')
  bool? bloom;

  /// 像素化渲染
  @JsonKey(name: 'pixelate')
  bool? pixelate;

  /// 线性纹理过滤（关闭则为邻近过滤）
  @JsonKey(name: 'linear')
  bool? linear;

  /// 跳过核心动画
  @JsonKey(name: 'skipCoreAnimation')
  bool? skipCoreAnimation;

  /// 隐藏逻辑显示屏
  @JsonKey(name: 'hideDisplays')
  bool? hideDisplays;

  /// Mac 刘海屏区域适配
  @JsonKey(name: 'macNotch')
  bool? macNotch;

  /// 对角交换（移动端）
  @JsonKey(name: 'swapDiagonal')
  bool? swapDiagonal;

  /// 显示碰撞箱（开发者）
  @JsonKey(name: 'drawHitBoxes')
  bool? drawHitBoxes;

  /// 显示性能表现（开发者）
  @JsonKey(name: 'showPerformance')
  bool? showPerformance;

  /// 显示其他玩家的建筑规划
  @JsonKey(name: 'showOtherBuildPlans')
  bool? showOtherBuildPlans;

  /// 显示标记
  @JsonKey(name: 'showPings')
  bool? showPings;

  /// UI 内边距 (0-100)
  @JsonKey(name: 'uiEdgePadding')
  int? uiEdgePadding;

  /// 逻辑本地化
  @JsonKey(name: 'logicLocalization')
  bool? logicLocalization;

  /// 触屏模式（移动端）
  @JsonKey(name: 'touchscreen')
  bool? touchscreen;

  // ── 音频 ──

  /// 始终播放背景音乐（即使窗口失焦）
  @JsonKey(name: 'alwaysMusic')
  bool? alwaysMusic;

  /// 音乐音量 (0-100)
  @JsonKey(name: 'musicVol')
  int? musicVol;

  /// 音效音量 (0-100)
  @JsonKey(name: 'sfxVol')
  int? sfxVol;

  /// 环境音效音量 (0-100)
  @JsonKey(name: 'ambientVol')
  int? ambientVol;

  // ── 系统 ──

  /// 玩家昵称
  @JsonKey(name: 'name')
  String? name;

  /// 玩家 UUID
  @JsonKey(name: 'uuid')
  String? uuid;

  /// 玩家名字颜色（settings 键 `color-0`）
  @JsonKey(name: 'color0')
  int? color0;

  /// 语言代码（如 `"zh_CN"`, `"en"`, `"default"`）
  @JsonKey(name: 'locale')
  String? locale;

  /// 方块同步
  @JsonKey(name: 'blockSync')
  bool? blockSync;

  /// 游戏构建号
  @JsonKey(name: 'lastBuild')
  int? lastBuild;

  /// 游戏构建版本字符串
  @JsonKey(name: 'lastBuildString')
  String? lastBuildString;

  /// 创建一个所有字段均为 null 的空补丁
  MindustrySettingsPatch();

  /// 从 JSON Map 反序列化（由 `json_serializable` 生成）
  factory MindustrySettingsPatch.fromJson(Map<String, dynamic> json) =>
      _$MindustrySettingsPatchFromJson(json);

  /// 序列化为 JSON Map；仅包含非 null 字段
  Map<String, dynamic> toJson() {
    final json = _$MindustrySettingsPatchToJson(this);
    json.removeWhere((_, v) => v == null);
    return json;
  }

  /// 按 settings.bin 键名读取覆盖值；未覆盖（null）返回 null
  dynamic getValue(String key) {
    switch (key) {
      case 'saveinterval':
        return saveInterval;
      case 'autotarget':
        return autoTarget;
      case 'keyboard':
        return keyboard;
      case 'crashreport':
        return crashReport;
      case 'communityservers':
        return communityServers;
      case 'savecreate':
        return saveCreate;
      case 'blockreplace':
        return blockReplace;
      case 'conveyorpathfinding':
        return conveyorPathfinding;
      case 'hints':
        return hints;
      case 'logichints':
        return logicHints;
      case 'backgroundpause':
        return backgroundPause;
      case 'buildautopause':
        return buildAutoPause;
      case 'distinctcontrolgroups':
        return distinctControlGroups;
      case 'doubletapmine':
        return doubleTapMine;
      case 'commandmodehold':
        return commandModeHold;
      case 'modcrashdisable':
        return modCrashDisable;
      case 'playerlimit':
        return playerLimit;
      case 'steampublichost':
        return steamPublicHost;
      case 'console':
        return console;
      case 'uiscale':
        return uiScale;
      case 'screenshake':
        return screenShake;
      case 'bloomintensity':
        return bloomIntensity;
      case 'bloomblur':
        return bloomBlur;
      case 'fpscap':
        return fpsCap;
      case 'chatopacity':
        return chatOpacity;
      case 'lasersopacity':
        return lasersOpacity;
      case 'unitlaseropacity':
        return unitLaserOpacity;
      case 'bridgeopacity':
        return bridgeOpacity;
      case 'maxmagnificationmultiplierpercent':
        return maxMagnificationMultiplierPercent;
      case 'minmagnificationmultiplierpercent':
        return minMagnificationMultiplierPercent;
      case 'vsync':
        return vsync;
      case 'fullscreen':
        return fullscreen;
      case 'borderlesswindow':
        return borderlessWindow;
      case 'landscape':
        return landscape;
      case 'effects':
        return effects;
      case 'atmosphere':
        return atmosphere;
      case 'drawlight':
        return drawLight;
      case 'destroyedblocks':
        return destroyedBlocks;
      case 'blockstatus':
        return blockStatus;
      case 'playerchat':
        return playerChat;
      case 'coreitems':
        return coreItems;
      case 'minimap':
        return minimap;
      case 'smoothcamera':
        return smoothCamera;
      case 'detach-camera':
        return detachCamera;
      case 'position':
        return position;
      case 'mouseposition':
        return mousePosition;
      case 'fps':
        return fps;
      case 'playerindicators':
        return playerIndicators;
      case 'indicators':
        return indicators;
      case 'showweather':
        return showWeather;
      case 'animatedwater':
        return animatedWater;
      case 'animatedshields':
        return animatedShields;
      case 'bloom':
        return bloom;
      case 'pixelate':
        return pixelate;
      case 'linear':
        return linear;
      case 'skipcoreanimation':
        return skipCoreAnimation;
      case 'hidedisplays':
        return hideDisplays;
      case 'macnotch':
        return macNotch;
      case 'swapdiagonal':
        return swapDiagonal;
      case 'drawhitboxes':
        return drawHitBoxes;
      case 'showperformance':
        return showPerformance;
      case 'showotherbuildplans':
        return showOtherBuildPlans;
      case 'showpings':
        return showPings;
      case 'uiEdgePadding':
        return uiEdgePadding;
      case 'logiclocalization':
        return logicLocalization;
      case 'touchscreen':
        return touchscreen;
      case 'alwaysmusic':
        return alwaysMusic;
      case 'musicvol':
        return musicVol;
      case 'sfxvol':
        return sfxVol;
      case 'ambientvol':
        return ambientVol;
      case 'locale':
        return locale;
      case 'blocksync':
        return blockSync;
      default:
        return null;
    }
  }

  /// 按 settings.bin 键名写入覆盖值；[value] 为 null 表示清除覆盖
  void setValue(String key, dynamic value) {
    switch (key) {
      case 'saveinterval':
        saveInterval = value as int?;
      case 'autotarget':
        autoTarget = value as bool?;
      case 'keyboard':
        keyboard = value as bool?;
      case 'crashreport':
        crashReport = value as bool?;
      case 'communityservers':
        communityServers = value as bool?;
      case 'savecreate':
        saveCreate = value as bool?;
      case 'blockreplace':
        blockReplace = value as bool?;
      case 'conveyorpathfinding':
        conveyorPathfinding = value as bool?;
      case 'hints':
        hints = value as bool?;
      case 'logichints':
        logicHints = value as bool?;
      case 'backgroundpause':
        backgroundPause = value as bool?;
      case 'buildautopause':
        buildAutoPause = value as bool?;
      case 'distinctcontrolgroups':
        distinctControlGroups = value as bool?;
      case 'doubletapmine':
        doubleTapMine = value as bool?;
      case 'commandmodehold':
        commandModeHold = value as bool?;
      case 'modcrashdisable':
        modCrashDisable = value as bool?;
      case 'playerlimit':
        playerLimit = value as int?;
      case 'steampublichost':
        steamPublicHost = value as bool?;
      case 'console':
        console = value as bool?;
      case 'uiscale':
        uiScale = value as int?;
      case 'screenshake':
        screenShake = value as int?;
      case 'bloomintensity':
        bloomIntensity = value as int?;
      case 'bloomblur':
        bloomBlur = value as int?;
      case 'fpscap':
        fpsCap = value as int?;
      case 'chatopacity':
        chatOpacity = value as int?;
      case 'lasersopacity':
        lasersOpacity = value as int?;
      case 'unitlaseropacity':
        unitLaserOpacity = value as int?;
      case 'bridgeopacity':
        bridgeOpacity = value as int?;
      case 'maxmagnificationmultiplierpercent':
        maxMagnificationMultiplierPercent = value as int?;
      case 'minmagnificationmultiplierpercent':
        minMagnificationMultiplierPercent = value as int?;
      case 'vsync':
        vsync = value as bool?;
      case 'fullscreen':
        fullscreen = value as bool?;
      case 'borderlesswindow':
        borderlessWindow = value as bool?;
      case 'landscape':
        landscape = value as bool?;
      case 'effects':
        effects = value as bool?;
      case 'atmosphere':
        atmosphere = value as bool?;
      case 'drawlight':
        drawLight = value as bool?;
      case 'destroyedblocks':
        destroyedBlocks = value as bool?;
      case 'blockstatus':
        blockStatus = value as bool?;
      case 'playerchat':
        playerChat = value as bool?;
      case 'coreitems':
        coreItems = value as bool?;
      case 'minimap':
        minimap = value as bool?;
      case 'smoothcamera':
        smoothCamera = value as bool?;
      case 'detach-camera':
        detachCamera = value as bool?;
      case 'position':
        position = value as bool?;
      case 'mouseposition':
        mousePosition = value as bool?;
      case 'fps':
        fps = value as bool?;
      case 'playerindicators':
        playerIndicators = value as bool?;
      case 'indicators':
        indicators = value as bool?;
      case 'showweather':
        showWeather = value as bool?;
      case 'animatedwater':
        animatedWater = value as bool?;
      case 'animatedshields':
        animatedShields = value as bool?;
      case 'bloom':
        bloom = value as bool?;
      case 'pixelate':
        pixelate = value as bool?;
      case 'linear':
        linear = value as bool?;
      case 'skipcoreanimation':
        skipCoreAnimation = value as bool?;
      case 'hidedisplays':
        hideDisplays = value as bool?;
      case 'macnotch':
        macNotch = value as bool?;
      case 'swapdiagonal':
        swapDiagonal = value as bool?;
      case 'drawhitboxes':
        drawHitBoxes = value as bool?;
      case 'showperformance':
        showPerformance = value as bool?;
      case 'showotherbuildplans':
        showOtherBuildPlans = value as bool?;
      case 'showpings':
        showPings = value as bool?;
      case 'uiEdgePadding':
        uiEdgePadding = value as int?;
      case 'logiclocalization':
        logicLocalization = value as bool?;
      case 'touchscreen':
        touchscreen = value as bool?;
      case 'alwaysmusic':
        alwaysMusic = value as bool?;
      case 'musicvol':
        musicVol = value as int?;
      case 'sfxvol':
        sfxVol = value as int?;
      case 'ambientvol':
        ambientVol = value as int?;
      case 'locale':
        locale = value as String?;
      case 'blocksync':
        blockSync = value as bool?;
    }
  }

  /// 将非 null 字段应用到 [target]
  void _applyTo(MindustrySettings target) {
    // 游戏
    if (saveInterval != null) target.saveInterval = saveInterval!;
    if (autoTarget != null) target.autoTarget = autoTarget!;
    if (keyboard != null) target.keyboard = keyboard!;
    if (crashReport != null) target.crashReport = crashReport!;
    if (communityServers != null) target.communityServers = communityServers!;
    if (saveCreate != null) target.saveCreate = saveCreate!;
    if (blockReplace != null) target.blockReplace = blockReplace!;
    if (conveyorPathfinding != null) {
      target.conveyorPathfinding = conveyorPathfinding!;
    }
    if (hints != null) target.hints = hints!;
    if (logicHints != null) target.logicHints = logicHints!;
    if (backgroundPause != null) target.backgroundPause = backgroundPause!;
    if (buildAutoPause != null) target.buildAutoPause = buildAutoPause!;
    if (distinctControlGroups != null) {
      target.distinctControlGroups = distinctControlGroups!;
    }
    if (doubleTapMine != null) target.doubleTapMine = doubleTapMine!;
    if (commandModeHold != null) target.commandModeHold = commandModeHold!;
    if (modCrashDisable != null) target.modCrashDisable = modCrashDisable!;
    if (playerLimit != null) target.playerLimit = playerLimit!;
    if (steamPublicHost != null) target.steamPublicHost = steamPublicHost!;
    if (console != null) target.console = console!;

    // 图形
    if (uiScale != null) target.uiScale = uiScale!;
    if (uiScaleChanged != null) target.uiScaleChanged = uiScaleChanged!;
    if (screenShake != null) target.screenShake = screenShake!;
    if (bloomIntensity != null) target.bloomIntensity = bloomIntensity!;
    if (bloomBlur != null) target.bloomBlur = bloomBlur!;
    if (fpsCap != null) target.fpsCap = fpsCap!;
    if (chatOpacity != null) target.chatOpacity = chatOpacity!;
    if (lasersOpacity != null) target.lasersOpacity = lasersOpacity!;
    if (preferredLaserOpacity != null) {
      target.preferredLaserOpacity = preferredLaserOpacity!;
    }
    if (unitLaserOpacity != null) {
      target.unitLaserOpacity = unitLaserOpacity!;
    }
    if (bridgeOpacity != null) target.bridgeOpacity = bridgeOpacity!;
    if (maxMagnificationMultiplierPercent != null) {
      target.maxMagnificationMultiplierPercent =
          maxMagnificationMultiplierPercent!;
    }
    if (maxZoomInGameMultiplier != null) {
      target.maxZoomInGameMultiplier = maxZoomInGameMultiplier!;
    }
    if (minMagnificationMultiplierPercent != null) {
      target.minMagnificationMultiplierPercent =
          minMagnificationMultiplierPercent!;
    }
    if (minZoomInGameMultiplier != null) {
      target.minZoomInGameMultiplier = minZoomInGameMultiplier!;
    }
    if (vsync != null) target.vsync = vsync!;
    if (fullscreen != null) target.fullscreen = fullscreen!;
    if (borderlessWindow != null) target.borderlessWindow = borderlessWindow!;
    if (landscape != null) target.landscape = landscape!;
    if (effects != null) target.effects = effects!;
    if (atmosphere != null) target.atmosphere = atmosphere!;
    if (drawLight != null) target.drawLight = drawLight!;
    if (destroyedBlocks != null) target.destroyedBlocks = destroyedBlocks!;
    if (blockStatus != null) target.blockStatus = blockStatus!;
    if (playerChat != null) target.playerChat = playerChat!;
    if (coreItems != null) target.coreItems = coreItems!;
    if (minimap != null) target.minimap = minimap!;
    if (smoothCamera != null) target.smoothCamera = smoothCamera!;
    if (detachCamera != null) target.detachCamera = detachCamera!;
    if (position != null) target.position = position!;
    if (mousePosition != null) target.mousePosition = mousePosition!;
    if (fps != null) target.fps = fps!;
    if (playerIndicators != null) {
      target.playerIndicators = playerIndicators!;
    }
    if (indicators != null) target.indicators = indicators!;
    if (showWeather != null) target.showWeather = showWeather!;
    if (animatedWater != null) target.animatedWater = animatedWater!;
    if (animatedShields != null) target.animatedShields = animatedShields!;
    if (bloom != null) target.bloom = bloom!;
    if (pixelate != null) target.pixelate = pixelate!;
    if (linear != null) target.linear = linear!;
    if (skipCoreAnimation != null) {
      target.skipCoreAnimation = skipCoreAnimation!;
    }
    if (hideDisplays != null) target.hideDisplays = hideDisplays!;
    if (macNotch != null) target.macNotch = macNotch!;
    if (swapDiagonal != null) target.swapDiagonal = swapDiagonal!;
    if (drawHitBoxes != null) target.drawHitBoxes = drawHitBoxes!;
    if (showPerformance != null) target.showPerformance = showPerformance!;
    if (showOtherBuildPlans != null) {
      target.showOtherBuildPlans = showOtherBuildPlans!;
    }
    if (showPings != null) target.showPings = showPings!;
    if (uiEdgePadding != null) target.uiEdgePadding = uiEdgePadding!;
    if (logicLocalization != null) {
      target.logicLocalization = logicLocalization!;
    }
    if (touchscreen != null) target.touchscreen = touchscreen!;

    // 音频
    if (alwaysMusic != null) target.alwaysMusic = alwaysMusic!;
    if (musicVol != null) target.musicVol = musicVol!;
    if (sfxVol != null) target.sfxVol = sfxVol!;
    if (ambientVol != null) target.ambientVol = ambientVol!;

    // 系统
    if (name != null) target.name = name!;
    if (uuid != null) target.uuid = uuid!;
    if (color0 != null) target.color0 = color0!;
    if (locale != null) target.locale = locale!;
    if (blockSync != null) target.blockSync = blockSync!;
    if (lastBuild != null) target.lastBuild = lastBuild!;
    if (lastBuildString != null) target.lastBuildString = lastBuildString!;
  }

  @override
  String toString() => toJson().toString();
}
