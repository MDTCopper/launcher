import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:json_annotation/json_annotation.dart';

import 'app_paths.dart';
import '../util/io/config_backups.dart';
import '../util/io/token_encryptor.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';

import 'package:path/path.dart' as p;

part 'app_config.g.dart';

/// 应用的全局配置；改完调 [AppConfig.save]，写盘带延迟合并
late AppConfig config;

/// 这次启动是不是从备份里救回来的；非 null 时值是那份备份的文件名
///
/// 给界面用（可以据此提示用户「配置坏过、已用备份恢复」），启动阶段自己没法弹通知
String? configRecoveredFromBackup;

Future<void> initAppConfig() async {
  final loaded = await _readConfigFile();

  AppConfig? loadedConfig;
  if (loaded != null) {
    try {
      loadedConfig = AppConfig.fromJson(loaded);
    } catch (error) {
      // JSON 本身能解、字段类型对不上时 fromJson 会抛：不能让它把启动流程带走
      addLogAndPrint(
        .error,
        '配置内容解析失败：${removeNewlines('$error')}',
        tag: 'Config',
      );
    }
  }

  if (loadedConfig != null) {
    config = loadedConfig;
  } else {
    // 配置读不出来（写坏了 / 被手改坏）：先用备份顶上，一份可用备份都没有才用默认配置
    final backup = ConfigBackups.newestReadable(AppPaths.copperLauncher);
    final recovered = _restoreFromBackup(backup);
    if (recovered != null) {
      configRecoveredFromBackup = p.basename(backup!.file.path);
      addLogAndPrint(
        .warning,
        '配置读不出来，已用备份 $configRecoveredFromBackup 恢复',
        tag: 'Config',
      );
      config = recovered;
    } else {
      addLogAndPrint(.error, '配置读不出来且没有可用备份，按默认配置启动', tag: 'Config');
      config = AppConfig(version: appVersion);
    }
  }

  //配置里记的启动器版本要跟上当前构建（文件里存的是建配置那一刻的版本）
  config.version = appVersion;
  // 老配置里数据根内的路径可能是绝对形态，这里统一洗成记录形态（幂等）
  if (config.normalizeStoredPaths()) {
    addLogAndPrint(.info, '配置里的路径已归一化为记录形态', tag: 'Path');
  }
  // 无界面服务不写 config / 备份：UI 会负责持久化；这里省掉一次 60KB 写盘
  if (AppRuntime.headless) return;
  // 拿到一份能用的配置之后再留底：一次运行最多一份，与 config.save 的调用频率无关
  ConfigBackups.write(rootPath: AppPaths.copperLauncher, json: config.toJson());
  await config.save();
}

/// 从备份里还原配置；备份内容解析失败当这份备份不能用，返回 null
AppConfig? _restoreFromBackup(
  ({File file, Map<String, dynamic> json})? backup,
) {
  if (backup == null) return null;
  try {
    return AppConfig.fromJson(backup.json);
  } catch (error) {
    addLogAndPrint(
      .error,
      '备份配置解析失败：${p.basename(backup.file.path)}，${removeNewlines('$error')}',
      tag: 'Config',
    );
    return null;
  }
}

/// 读当前形态的配置文件（debug 是 json、release 是 bin），读不出来给 null
///
/// 文件不存在时就地创建一份默认的
Future<Map<String, dynamic>?> _readConfigFile() async {
  try {
    if (kDebugMode) {
      final file = File(AppPaths.configJson);
      if (!await file.exists()) await createAppConfig();
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    }
    final file = File(AppPaths.configBin);
    if (!await file.exists()) await createAppConfig();
    return jsonDecode(utf8.decode(base64Decode(await file.readAsString())))
        as Map<String, dynamic>;
  } catch (error) {
    addLogAndPrint(
      .error,
      '配置文件读不出来：${removeNewlines('$error')}',
      tag: 'Config',
    );
    return null;
  }
}

Future<void> checkGameVersionExists() async {
  //todo 启动时，检查版本文件是否存在，若不存在，删除版本配置文件，并在软件启动完成后给用户反馈说明
}

Future<void> createAppConfig() async {
  final config = AppConfig(
    version: appVersion, // 默认版本号
  );
  await config.save();
  debugPrint('已创建默认配置文件');
}

/// 应用配置类；存储的对象设置用 late final 然后在构造函数中进行默认赋值
@JsonSerializable()
class AppConfig {
  String version = appVersion;

  late final Setting setting;
  late final VersionOptions versionOptions;

  AppConfig({
    required this.version,
    Setting? setting,
    VersionOptions? versionOptions,
  }) {
    this.setting = setting ?? Setting.fromJson({});
    this.versionOptions = versionOptions ?? VersionOptions.fromJson({});
  }

  factory AppConfig.fromJson(Map<String, dynamic> json) =>
      _$AppConfigFromJson(json);

  Map<String, dynamic> toJson() => _$AppConfigToJson(this);

  @override
  String toString() => jsonEncode(toJson());

  Timer? _saveTimer;

  Future<void> save() async {
    //计时器还活跃说明刚存过：这次不立即写，交给到点的定时器统一落盘
    if (_saveTimer == null || !_saveTimer!.isActive) {
      if (kDebugMode) await saveAsJson();
      await saveAsBin();
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () async {
      if (kDebugMode) await saveAsJson();
      await saveAsBin();
    });
  }

  /// 退出或关键节点前立即冲刷尚未落盘的防抖保存
  Future<void> flushSave() async {
    final pending = _saveTimer?.isActive ?? false;
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!pending) return;
    if (kDebugMode) await saveAsJson();
    await saveAsBin();
  }

  /// 保存配置为 JSON 文件，debug 用
  Future<void> saveAsJson() async {
    try {
      final file = File(AppPaths.configJson);

      await file.parent.create(recursive: true);

      final formattedJson = JsonEncoder.withIndent(
        '  ',
      ).convert(toJson()); //格式化
      await file.writeAsString(formattedJson, flush: true);
    } catch (e) {
      debugPrint('配置保存失败：$e');
      addLog(.error, '配置保存失败：${removeNewlines('$e')}', tag: 'Version');
    }
  }

  /// 保存配置为二进制文件，防止被意外修改
  Future<void> saveAsBin() async {
    try {
      final file = File(AppPaths.configBin);

      await file.parent.create(recursive: true);

      String encodedData = base64Encode(utf8.encode(toString()));

      await file.writeAsString(encodedData, flush: true);
    } catch (e) {
      debugPrint('配置保存失败：$e');
      addLog(.error, '配置保存失败：${removeNewlines('$e')}', tag: 'Version');
    }
  }

  /// 把配置里「数据根内却记成绝对」的路径统一洗成记录形态，返回是否改动了什么
  ///
  /// 相对记录规则之前建的配置里，数据根内的路径存的是绝对路径；数据根一搬家这些路径就
  /// 全失效，还会跟新写的相对路径混在一起（`fold.path` 绝对、版本 `path` 相对 → 比较全
  /// 对不上）。启动时幂等地洗一遍即可：洗完配置里只剩一种形态，之后再建新记录本来就走
  /// [AppPaths.toStoredPath]。库外路径（用户自己的本体、系统 JDK）原样保留 ——
  /// [AppPaths.toStoredPath] 自己会判
  bool normalizeStoredPaths() {
    var changed = false;

    String sweep(String path) {
      // 空串是「没设置」（如 downloadPath 的默认值）：解析它会得到数据根本身，
      // 再写回去就变成一条莫名其妙的绝对路径
      if (path.isEmpty) return path;
      final stored = AppPaths.toStoredPath(AppPaths.resolveStoredPath(path));
      if (stored == path) return path;
      changed = true;
      return stored;
    }

    for (final fold in versionOptions.versionFolds) {
      fold.path = sweep(fold.path);
      for (final version in fold.versions) {
        version.path = sweep(version.path);
        version.jarPath = sweep(version.jarPath);
        final launcherPath = version.launcherPath;
        if (launcherPath != null) version.launcherPath = sweep(launcherPath);
      }
    }

    for (final java in setting.launchOptions.javaOptions.javas) {
      java.path = sweep(java.path);
    }
    setting.downloadOptions.downloadPath = sweep(
      setting.downloadOptions.downloadPath,
    );

    return changed;
  }
}

/// 启动器管理的游戏内用户，对应 Mindustry settings 中的玩家身份信息
///
/// 启动游戏时，选中的用户会覆盖 settings 的 `name` / `uuid` / `color-0`
@JsonSerializable()
class GameUser {
  /// 用户唯一标识（启动器本地生成，用于选中与区分用户）
  @JsonKey(defaultValue: '')
  final String id;

  /// 游戏内玩家名（对应 settings `name`）
  @JsonKey(defaultValue: '')
  String name;

  /// 玩家身份 UUID（对应 settings `uuid`）；界面不展示也不提供编辑
  @JsonKey(defaultValue: '')
  String uuid;

  /// 玩家名字颜色（对应 settings `color-0`，arc `rgba8888` 编码 0xRRGGBBAA）
  @JsonKey(defaultValue: 0)
  int color;

  GameUser({
    required this.id,
    required this.name,
    required this.uuid,
    this.color = 0,
  });

  factory GameUser.fromJson(Map<String, dynamic> json) =>
      _$GameUserFromJson(json);

  Map<String, dynamic> toJson() => _$GameUserToJson(this);
}

@JsonSerializable()
class Setting {
  late final LaunchOptions launchOptions;

  late final MindustrySettingsPatch mindustrySettings;
  @JsonKey(defaultValue: false)
  bool mindustrySettingsOverride;

  ///加密存储
  @JsonKey(defaultValue: '')
  late String githubToken;

  @JsonKey(defaultValue: {})
  final Map<String, dynamic> customSetting; //存一些不太用得着的置变量，如某些提示的开关记忆

  /// 老配置里主页的稳态设置存在 [customSetting] 键，读配置时迁进 [personalizationOptions]
  static const _legacyHomeGridKey = 'home_grid_enabled';
  static const _legacyHomeDockStyleKey = 'home_dock_style';
  static const _legacyHomeBoardCardsKey = 'home_board_cards';

  ///已保存的游戏内用户列表（JSON 键沿用 `accounts`，避免老配置丢数据）
  @JsonKey(name: 'accounts')
  late final List<GameUser> gameUsers;

  ///当前选中的用户 id，对应 [currentGameUser]（JSON 键沿用 `currentAccountId`）
  @JsonKey(name: 'currentAccountId', defaultValue: '')
  String currentGameUserId;

  late final PersonalizationOptions personalizationOptions;

  late final DownloadOptions downloadOptions;

  late final ProxyOptions proxyOptions;

  late final MirrorOptions mirrorOptions;

  Setting({
    required this.githubToken,
    required this.customSetting,
    required this.mindustrySettingsOverride,
    LaunchOptions? launchOptions,
    MindustrySettingsPatch? mindustrySettings,
    PersonalizationOptions? personalizationOptions,
    DownloadOptions? downloadOptions,
    ProxyOptions? proxyOptions,
    MirrorOptions? mirrorOptions,
    List<GameUser>? gameUsers,
    this.currentGameUserId = '',
  }) {
    this.launchOptions = launchOptions ?? LaunchOptions.fromJson({});
    this.mindustrySettings = mindustrySettings ?? MindustrySettingsPatch();
    this.personalizationOptions =
        personalizationOptions ?? PersonalizationOptions.fromJson({});
    this.downloadOptions = downloadOptions ?? DownloadOptions.fromJson({});
    this.proxyOptions = proxyOptions ?? ProxyOptions.fromJson({});
    this.mirrorOptions = mirrorOptions ?? MirrorOptions.fromJson({});
    this.gameUsers = gameUsers ?? [];
  }

  ///当前选中的游戏内用户；未选择或用户不存在时返回 null
  GameUser? get currentGameUser {
    for (final user in gameUsers) {
      if (user.id == currentGameUserId) return user;
    }
    return null;
  }

  ///选中 [user] 为当前游戏内用户
  void selectGameUser(GameUser user) {
    currentGameUserId = user.id;
  }

  dynamic getCustomSetting(String key, dynamic defaultSetting) {
    final setting = customSetting[key] ??= defaultSetting;
    return setting;
  }

  factory Setting.fromJson(Map<String, dynamic> json) {
    var token = json['githubToken'];
    if (token is String && token.isNotEmpty) {
      token = TokenEncryptor.decryptIfNeeded(token);
      json['githubToken'] = token;
    }
    final setting = _$SettingFromJson(json);
    setting._migrateHomeSettings();
    return setting;
  }

  /// 主页三件稳态设置从 [customSetting] 迁进 [personalizationOptions]
  ///
  /// 迁完即删旧键，所以只在老配置上生效一次；旧值类型对不上时保留字段的当前值
  /// （JSON 里没有新字段时就是默认值），不抛异常
  void _migrateHomeSettings() {
    final options = personalizationOptions;

    final gridEnabled = customSetting.remove(_legacyHomeGridKey);
    if (gridEnabled == false) {
      options.dynamicBackgroundStyle = DynamicBackgroundStyle.none;
    }

    final dockStyle = customSetting.remove(_legacyHomeDockStyleKey);
    if (dockStyle is String && dockStyle.isNotEmpty) {
      options.homeDockStyle = dockStyle;
    }

    final boardCards = customSetting.remove(_legacyHomeBoardCardsKey);
    if (boardCards is List && boardCards.every((item) => item is String)) {
      options.homeBoardCards = List<String>.from(boardCards);
    }
  }

  Map<String, dynamic> toJson() {
    final json = _$SettingToJson(this);
    json['githubToken'] = TokenEncryptor.encryptIfNeeded(json['githubToken']);
    return json;
  }
}

enum VersionIsolation { be, copper, mindustry }

enum GameWindowSizeSet { gameDefault, maximize, custom, fullScreen }

@JsonSerializable()
class WindowSize {
  @JsonKey(defaultValue: 1920)
  final int width;
  @JsonKey(defaultValue: 1080)
  final int height;

  WindowSize(this.width, this.height);

  factory WindowSize.fromJson(Map<String, dynamic> json) =>
      _$WindowSizeFromJson(json);

  Map<String, dynamic> toJson() => _$WindowSizeToJson(this);
}

class Memory implements Comparable<Memory> {
  final int memory;

  int get bytes => memory;

  int get kb => memory ~/ KB;

  double get inKB => memory / KB;

  int get mb => memory ~/ MB;

  double get inMB => memory / MB;

  int get gb => memory ~/ GB;

  double get inGB => memory / GB;

  Memory operator +(Memory other) => Memory(bytes: memory + other.memory);

  Memory operator -(Memory other) => Memory(bytes: memory - other.memory);

  Memory operator *(num other) => Memory(bytes: (memory * other).toInt());

  Memory operator /(num other) => Memory(bytes: (memory / other).toInt());

  Memory operator ~/(num other) => Memory(bytes: memory ~/ other);

  const Memory({int? bytes, int? kb, int? mb, int? gb})
    : memory = (bytes ?? 0) + (kb ?? 0) * KB + (mb ?? 0) * MB + (gb ?? 0) * GB;

  bool operator >(Memory o) => memory > o.memory;

  bool operator >=(Memory o) => memory >= o.memory;

  bool operator <(Memory o) => memory < o.memory;

  bool operator <=(Memory o) => memory <= o.memory;

  @override
  String toString() {
    String addtion = '';
    if (memory > 1 * 1024 * 1024 * 1024) {
      addtion = '(${(memory / 1024 / 1024 / 1024).toStringAsFixed(1)}GB)';
    } else if (memory > 1 * 1024 * 1024) {
      addtion = '(${(memory / 1024 / 1024).toStringAsFixed(1)}MB)';
    } else if (memory > 1 * 1024) {
      addtion = '(${(memory / 1024).toStringAsFixed(1)}KB)';
    }
    return 'Memory: $memory B $addtion';
  }

  @override
  int compareTo(Memory o) => o.memory - memory;
}

@JsonSerializable()
class LaunchOptions {
  late WindowSize customWindowSize;

  late final JavaOptions javaOptions;

  @JsonKey(defaultValue: {})
  final Set<VersionIsolation> versionIsolationSet;

  @JsonKey(defaultValue: GameWindowSizeSet.gameDefault)
  GameWindowSizeSet gameWindowSizeSet;

  @JsonKey(includeToJson: false, includeFromJson: false)
  Memory get memory => Memory(bytes: memorySize);

  set memory(Memory value) => memorySize = value.bytes;

  @JsonKey(defaultValue: 1 * GB)
  int memorySize;

  @JsonKey(defaultValue: true)
  bool autoMemory;

  /// Steam 版启动前先确保客户端在跑并已登录（见 `SteamClient`）
  ///
  /// 默认开：没登录时游戏拿不到 Steam API（云存档 / 时长 / 联机）
  @JsonKey(defaultValue: true)
  bool autoWakeSteam;

  /// 允许同时开多个游戏；只允许**数据目录不同**的版本并存（见 `GameInstance`）
  @JsonKey(defaultValue: false)
  bool multiGame;

  LaunchOptions({
    required this.versionIsolationSet,
    required this.gameWindowSizeSet,
    WindowSize? customWindowSize,
    JavaOptions? javaOptions,
    required this.memorySize,
    required this.autoMemory,
    required this.autoWakeSteam,
    required this.multiGame,
  }) {
    this.customWindowSize = customWindowSize ?? WindowSize.fromJson({});
    this.javaOptions = javaOptions ?? JavaOptions.fromJson({});
  }

  /// 「游戏默认隔离设置」是否命中该版本——下载 / 导入创建版本时用它定 [Mindustry.isolation]
  ///
  /// 预览版对应 [VersionIsolation.be]、Copper 版本对应 [VersionIsolation.copper]、
  /// 其余正式版对应 [VersionIsolation.mindustry]；三项都不勾就是一律不隔离
  bool isIsolatedByDefault({
    required bool isBe,
    required LauncherType launcher,
  }) {
    // BE 与 Copper 版本不可共享默认数据目录，始终强制隔离
    if (isBe || launcher == LauncherType.copper) return true;
    return versionIsolationSet.contains(VersionIsolation.mindustry);
  }

  factory LaunchOptions.fromJson(Map<String, dynamic> json) {
    final instance = _$LaunchOptionsFromJson(json);
    return instance;
  }

  Map<String, dynamic> toJson() => _$LaunchOptionsToJson(this);
}

/// Java 运行时信息，存储 JavaFinder 查找到的 Java 安装信息
@JsonSerializable()
class JavaInfo {
  /// Java 可执行文件的完整路径（记录形态：数据根内记相对，读/比较请用 [resolvedPath]）
  ///
  /// 非 final：启动时的路径归一化要把老的绝对路径洗成记录形态（见 [AppConfig.normalizeStoredPaths]）
  String path;

  /// Java 主版本号（如 8, 11, 17, 21），无法获取时为 null
  final int? version;

  /// 是否为有效的 Java 可执行文件
  @JsonKey(defaultValue: true)
  final bool isValid;

  JavaInfo({required this.path, this.version, this.isValid = true});

  ///java 可执行文件的可用形态（[path] 是记录形态：数据根内记相对，见 [AppPaths]）
  String get resolvedPath => AppPaths.resolveStoredPath(path);
  factory JavaInfo.fromJson(Map<String, dynamic> json) =>
      _$JavaInfoFromJson(json);

  Map<String, dynamic> toJson() => _$JavaInfoToJson(this);

  @override
  bool operator ==(Object other) {
    if (other is JavaInfo) {
      // 比**解析后**的路径：记录形态可能是相对（启动器自己下的 JDK 在数据根里）也可能
      // 绝对（系统 JDK），同一个 java 不该因为形态不同被当成两个
      return other.version == version || other.resolvedPath == resolvedPath;
    }
    return false;
  }

  @override
  int get hashCode => version.hashCode + path.hashCode;

  @override
  String toString() => 'Java[$version , Path $path]';
}

@JsonSerializable()
class JavaOptions {
  ///可用的 java 列表（`selectedJava` 为 `auto` 时自动挑，否则按路径选）
  @JsonKey(defaultValue: [])
  List<JavaInfo> javas;

  @JsonKey(defaultValue: 'auto')
  String selectedJava;

  @JsonKey(defaultValue: '')
  String jvmParameter;

  @JsonKey(defaultValue: true)
  bool useBetterGPU;

  JavaOptions({
    required this.javas,
    required this.selectedJava,
    required this.jvmParameter,
    required this.useBetterGPU,
  });

  factory JavaOptions.fromJson(Map<String, dynamic> json) =>
      _$JavaOptionsFromJson(json);

  Map<String, dynamic> toJson() => _$JavaOptionsToJson(this);
}

enum ThemeColor { copper, titanium, thorium, plastanium, system }

/// 全局动态背景样式
enum DynamicBackgroundStyle {
  /// 关闭动态背景（仅留底色，零重绘开销）
  none,

  /// 漂移网格：对角缓慢漂移的坐标网格与稀疏呼吸微光点
  driftingGrid,

  /// 蜂窝六边：工业六边形蜂巢格阵与稀疏脉冲节点
  hexLattice,

  /// 等高地形：多层平滑等高波纹与战术坐标刻度
  contourField,

  /// 轨道星尘：双层视差微粒与短轨尾迹缓慢漂移
  starfieldDrift,
}

/// 动态背景的动态方式
enum DynamicBackgroundMotion {
  /// 持续动态：常驻缓慢流动/漂移，切页时叠加与舞台同步的转场推进
  continuous,

  /// 仅切页动：平时静止零后台重绘，仅在页面切换时随舞台时长推进一次
  transitionOnly,

  /// 静止：仅渲染静态画面，不播放动画也不随切页推进
  still,
}

///游戏启动后 Launcher 的行为（桌面端）
enum LauncherPostLaunchBehavior {
  ///无行为：启动器保持现状
  none,

  ///关闭启动器，运行中的游戏交接给云服务
  closeKeepService,

  ///收进系统托盘，游戏退出后恢复窗口
  minimizeToTray,
}

///通过桌面快捷方式启动的游戏，退出后去哪
enum ShortcutExitAction {
  ///回到启动器（能看到任务列表 / 云存档收尾）
  backToLauncher,

  ///直接回桌面（更像普通 App）
  backToHome,
}

///游戏运行时点击主窗口关闭按钮的行为（桌面端）
enum GameRunningCloseAction {
  ///关闭启动器，运行中的游戏交接给云服务
  closeKeepService,

  ///点击关闭 → 隐藏主窗口收进托盘
  minimizeToTray,
}

@JsonSerializable()
class PersonalizationOptions {
  @JsonKey(defaultValue: false)
  bool navigationCollapse;
  @JsonKey(defaultValue: ThemeMode.system)
  ThemeMode themeMode;

  @JsonKey(defaultValue: ThemeColor.copper)
  ThemeColor themeColor;

  ///游戏启动后 Launcher 的行为：无行为 / 关闭并保留云服务 / 收进系统托盘
  @JsonKey(defaultValue: LauncherPostLaunchBehavior.none)
  LauncherPostLaunchBehavior launcherPostLaunchBehavior;

  ///托盘模式下，游戏退出后是否自动恢复主窗口
  ///
  ///恢复窗口已并入 [LauncherPostLaunchBehavior.minimizeToTray]；字段只为读老配置保留
  @JsonKey(defaultValue: true)
  bool restoreWindowOnGameExit;

  ///游戏运行时点击主窗口关闭按钮的行为：关闭并保留云服务 / 收进系统托盘
  @JsonKey(defaultValue: GameRunningCloseAction.closeKeepService)
  GameRunningCloseAction gameRunningCloseAction;

  ///全局动态背景样式：关闭 / 漂移网格 / 蜂窝六边 / 等高地形 / 轨道星尘
  @JsonKey(defaultValue: DynamicBackgroundStyle.driftingGrid)
  DynamicBackgroundStyle dynamicBackgroundStyle;

  ///动态背景的动态方式：持续动态 / 仅切页动 / 静止
  @JsonKey(defaultValue: DynamicBackgroundMotion.continuous)
  DynamicBackgroundMotion dynamicBackgroundMotion;

  ///同级菜单出现时，原菜单是否平移到新位置并换内容（关闭则改为关掉重开）
  @JsonKey(defaultValue: true)
  bool menuRelocate;

  ///主窗口关闭按钮的行为：直接退出 / 收进托盘
  @JsonKey(defaultValue: WindowCloseAction.exit)
  WindowCloseAction windowCloseAction;

  ///通过桌面快捷方式启动的游戏，退出后回启动器还是直接回桌面
  @JsonKey(defaultValue: ShortcutExitAction.backToLauncher)
  ShortcutExitAction shortcutExitAction;

  ///快速启动是否启用云同步：关闭后不等启动前同步，退出后也不自动上传
  @JsonKey(defaultValue: true)
  bool quickLaunchCloudSync;

  ///启动器界面的显示模式（仅 Android），空串表示「自动」
  ///
  /// 存的是 `flutter_displaymode` 的 `DisplayMode.toString()`（形如 `#1 1260x2800 @ 120Hz`），
  /// 和 Kazumi 的「屏幕帧率」设置同一套做法：启动时用同一段 `toString()` 在支持列表里找回，
  /// 找不到就按自动处理。
  @JsonKey(defaultValue: '')
  String displayModeKey;

  ///全屏（隐藏状态栏与导航栏）
  ///
  /// 关掉后状态栏常显：既方便看时间/通知，也能避开部分厂商把「横屏 + 全屏无系统栏」
  /// 当成游戏来套帧率策略（实测这类策略会让启动器被压在 90fps 那条线上）。
  @JsonKey(defaultValue: true)
  bool fullscreen;

  /// 横屏锁定（仅 Android）：开启后仅启动器固定横屏，不影响游戏内横竖屏设置
  ///
  /// 关闭时方向是 `user` —— 有系统旋转锁就遵循系统锁，没锁时跟随传感器；
  /// 原生侧把同一个开关存在 SharedPreferences 里，启动早期就能生效
  /// （契约见 `android/.../system/ScreenOrientation.kt`，游戏侧也读同一份）。
  @JsonKey(defaultValue: false)
  bool landscapeLock;

  ///主页底部启动区的布局样式；存 [HomeDockStyle] 的 storageKey 字符串
  ///
  /// 枚举定义在 UI 层（`home_launch_dock.dart`），core 不能依赖 UI，所以这里只存字符串，
  /// 由调用点用 `HomeDockStyle.fromStorageKey` / `.storageKey` 转换
  @JsonKey(defaultValue: 'island')
  String homeDockStyle;

  ///界面语言；空串表示跟随系统，支持 'zh' / 'en'
  @JsonKey(defaultValue: '')
  String localeCode;

  ///主页看板启用的卡片；存 [HomeBoardCardId] 的 storageKey 字符串，理由同 [homeDockStyle]
  @JsonKey(defaultValue: ['recent_play', 'online_status'])
  List<String> homeBoardCards;

  PersonalizationOptions({
    this.windowCloseAction = WindowCloseAction.exit,
    this.gameRunningCloseAction = GameRunningCloseAction.closeKeepService,
    required this.themeMode,
    required this.themeColor,
    required this.navigationCollapse,
    required this.launcherPostLaunchBehavior,
    required this.restoreWindowOnGameExit,
    this.dynamicBackgroundStyle = DynamicBackgroundStyle.driftingGrid,
    this.dynamicBackgroundMotion = DynamicBackgroundMotion.continuous,
    this.menuRelocate = true,
    this.shortcutExitAction = ShortcutExitAction.backToLauncher,
    this.quickLaunchCloudSync = true,
    this.displayModeKey = '',
    this.fullscreen = true,
    this.landscapeLock = false,
    this.homeDockStyle = 'island',
    this.localeCode = '',
    this.homeBoardCards = const ['recent_play', 'online_status'],
  });

  factory PersonalizationOptions.fromJson(Map<String, dynamic> json) {
    // 认不出的枚举值回退默认；老配置里的 `tray` 按「最小化到托盘」处理
    final normalized = Map<String, dynamic>.of(json);
    normalized['launcherPostLaunchBehavior'] = _decodePostLaunchBehavior(
      json['launcherPostLaunchBehavior'],
    ).name;
    normalized['gameRunningCloseAction'] = _decodeGameRunningCloseAction(
      json['gameRunningCloseAction'],
    ).name;
    normalized['dynamicBackgroundStyle'] = _decodeDynamicBackgroundStyle(
      json['dynamicBackgroundStyle'],
      legacyHomeDriftingGrid: json['homeDriftingGrid'],
    ).name;
    normalized['dynamicBackgroundMotion'] = _decodeDynamicBackgroundMotion(
      json['dynamicBackgroundMotion'],
    ).name;
    return _$PersonalizationOptionsFromJson(normalized);
  }

  static DynamicBackgroundStyle _decodeDynamicBackgroundStyle(
    Object? raw, {
    Object? legacyHomeDriftingGrid,
  }) {
    if (raw == null && legacyHomeDriftingGrid == false) {
      return DynamicBackgroundStyle.none;
    }
    return DynamicBackgroundStyle.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => DynamicBackgroundStyle.driftingGrid,
    );
  }

  static DynamicBackgroundMotion _decodeDynamicBackgroundMotion(Object? raw) {
    return DynamicBackgroundMotion.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => DynamicBackgroundMotion.continuous,
    );
  }

  static LauncherPostLaunchBehavior _decodePostLaunchBehavior(Object? raw) {
    if (raw == 'tray') return LauncherPostLaunchBehavior.minimizeToTray;
    return LauncherPostLaunchBehavior.values.firstWhere(
      (behavior) => behavior.name == raw,
      orElse: () => LauncherPostLaunchBehavior.none,
    );
  }

  static GameRunningCloseAction _decodeGameRunningCloseAction(Object? raw) =>
      GameRunningCloseAction.values.firstWhere(
        (action) => action.name == raw,
        orElse: () => GameRunningCloseAction.closeKeepService,
      );

  Map<String, dynamic> toJson() => _$PersonalizationOptionsToJson(this);
}

@JsonSerializable()
class DownloadOptions {
  DownloadOptions({
    required this.downloadPath,
    required this.speedLimitBytes,
    required this.maxTread,
    required this.bodySource,
  });

  @JsonKey(defaultValue: '')
  String downloadPath;

  ///下载限速（字节/秒）；<=0 表示不限速（默认）
  @JsonKey(defaultValue: 0)
  int speedLimitBytes;

  ///分块并发数上限
  @JsonKey(defaultValue: 8)
  int maxTread;

  ///游戏本体的下载来源策略（国内论坛源 / 官方 GitHub）
  @JsonKey(defaultValue: BodySourceStrategy.domesticFirst)
  BodySourceStrategy bodySource;

  Memory get speedLimit => Memory(bytes: speedLimitBytes);

  factory DownloadOptions.fromJson(Map<String, dynamic> json) =>
      _$DownloadOptionsFromJson(json);

  Map<String, dynamic> toJson() => _$DownloadOptionsToJson(this);
}

///游戏本体的下载来源策略
///
/// 国内源（论坛的 MDTBBS）支持 Range、有 sha256，通常更快；官方源是 GitHub；
/// 「优先」的那档失败了会换另一边再试一次，「只用」的那档不会
enum BodySourceStrategy {
  ///优先国内源，失败回退官方（默认）
  domesticFirst,

  ///优先官方源，失败回退国内
  githubFirst,

  ///只用国内源
  domesticOnly,

  ///只用官方源
  githubOnly,
}

///代理方式
enum ProxyMode { system, custom, off }

@JsonSerializable()
class ProxyOptions {
  ProxyOptions({
    required this.mode,
    required this.host,
    required this.port,
    required this.username,
    required this.password,
  });

  @JsonKey(defaultValue: ProxyMode.system)
  ProxyMode mode;

  @JsonKey(defaultValue: '')
  String host;

  @JsonKey(defaultValue: 0)
  int port;

  @JsonKey(defaultValue: '')
  String username;

  @JsonKey(defaultValue: '')
  String password;

  factory ProxyOptions.fromJson(Map<String, dynamic> json) =>
      _$ProxyOptionsFromJson(json);

  Map<String, dynamic> toJson() => _$ProxyOptionsToJson(this);
}

///主窗口关闭按钮的行为（没有游戏运行时）
enum WindowCloseAction {
  ///直接退出应用
  exit,

  ///点击关闭 → 隐藏主窗口收进托盘
  minimizeToTray,
}

///镜像使用策略
enum MirrorStrategy {
  ///优先官方源：直连 GitHub，失败（连接类错误）才回退镜像（默认，最省流量）
  githubFirst,

  ///优先镜像：GitHub 地址先走镜像，失败再回退官方源（校园网 / 直连不通时更快）
  mirrorFirst,

  ///只用官方源，完全不碰镜像
  githubOnly,
}

///预设节点（官方仓库 `remote/github_mirrors.hjson` + 从 github.akams.cn 拉取的节点）
///单独管理，不落 config；只有用户手动添加的 [customNodes] 存在这里，与预设节点分开
@JsonSerializable()
class MirrorOptions {
  MirrorOptions({
    required this.enabled,
    required this.customNodes,
    required this.strategy,
  });

  ///是否启用镜像加速
  @JsonKey(defaultValue: true)
  bool enabled;

  ///用户自定义节点（完整前缀，如 `https://ghfast.top/`）
  @JsonKey(defaultValue: [])
  List<String> customNodes;

  ///镜像使用策略：优先官方源 / 优先镜像 / 只用官方源
  @JsonKey(defaultValue: MirrorStrategy.githubFirst)
  MirrorStrategy strategy;

  factory MirrorOptions.fromJson(Map<String, dynamic> json) =>
      _$MirrorOptionsFromJson(json);

  Map<String, dynamic> toJson() => _$MirrorOptionsToJson(this);
}

@JsonSerializable()
class VersionOptions {
  String? selectedVersionId;

  late final List<VersionFold> versionFolds;

  @JsonKey(includeFromJson: false)
  Mindustry? _selectedVersion; //选中版本,直接引用

  @JsonKey(includeFromJson: false, includeToJson: false)
  final ValueNotifier<Mindustry?> selectedVersionNotifier = ValueNotifier(null);

  VersionOptions({
    required this.selectedVersionId,
    required List<VersionFold>? versionFolds,
  }) {
    this.versionFolds =
        versionFolds ??
        [
          VersionFold(
            tag: isDesktop ? '默认文件夹' : '默认分类',
            path: AppPaths.toStoredPath(AppPaths.versions),
            versions: [],
          ),
        ];
  }

  set selectedVersion(Mindustry? mindustry) {
    if (mindustry == null) {
      _selectedVersion = null;
      selectedVersionId = null;
    } else {
      _selectedVersion = findVersion(mindustry);
      selectedVersionId = _selectedVersion?.id;
    }
    selectedVersionNotifier.value = _selectedVersion;
  }

  /// 在配置里找 [mindustry] 对应的**当前**记录（同一个版本可能已经换了实例）
  ///
  /// 比较必须用**解析后**的路径：记录形态可能是相对也可能还是绝对（老配置没迁移），
  /// 直接比字符串会让「绝对路径的 fold + 相对路径的新版本」永远对不上 →
  /// 选中被清成 null，界面上退回「选择版本」
  Mindustry? findVersion(Mindustry mindustry) {
    // 先收窄到同一个目录：老记录里有非 UUID 的 id（如 `146`），跨 fold 可能重号
    final versionPath = AppPaths.resolveStoredPath(mindustry.path);
    for (final versionFold in versionFolds) {
      if (versionPath != AppPaths.resolveStoredPath(versionFold.path)) continue;
      for (final version in versionFold.versions) {
        if (version.id == mindustry.id) return version;
      }
    }

    // 路径对不上（数据根搬过、fold 记的还是老绝对路径）时退一步只按 id 找
    for (final versionFold in versionFolds) {
      for (final version in versionFold.versions) {
        if (version.id == mindustry.id) return version;
      }
    }
    return null;
  }

  /// 按版本 id 找记录：快捷启动只带 id，找不到返回 null
  ///
  /// 与 [findVersion] 的区别是不用传整个对象，跨进程请求（快捷方式 / 后台服务）只认 id
  Mindustry? findVersionById(String id) {
    for (final versionFold in versionFolds) {
      for (final version in versionFold.versions) {
        if (version.id == id) return version;
      }
    }
    return null;
  }

  /// 统一删除版本：退出所有折叠中该版本的记录，并把 jarPath 引用数≥2
  /// （同一 jar 被多个版本共享）时保留 jar 本体
  ///
  /// 本体删不删看**来源**（`Mindustry.bodyIsUserFile`）：「添加目录」扫描来的是用户自己的
  /// 文件，只删记录、不碰文件与目录；下载 / 导入 / 变体建的归启动器管，再按位置确认一下
  /// （在本体库里或版本目录里）才动文件——老布局与扫描到的目录形态可以长得一样，
  /// 光看路径会猜错
  ///
  /// 版本自己的目录（隔离的 mods / saves / 地图 / 蓝图等就在里面）跟着删，
  /// 与确认弹窗的承诺一致
  ///
  /// 共享检查基于当前配置中的全部版本（跨 fold 统计）；返回 `true` 表示配置删除成功，
  /// 若唯一引用且 jar 删除失败返回 `false`（记录已移除，调用方提示）
  Future<bool> deleteVersion(Mindustry version) async {
    if (VersionConversionLock.instance.isLocked(version.id)) {
      return false;
    }
    // 1. 移除所有折叠中的该版本记录
    for (final fold in versionFolds) {
      fold.versions.removeWhere((v) => v.id == version.id);
    }

    // 2. 若被删版本正是当前选中：清空选中（含 notifier 同步）
    if (selectedVersionId == version.id) {
      selectedVersionId = null;
      _selectedVersion = null;
      selectedVersionNotifier.value = null;
    }

    // 2.5 清理该实例独享的 android-wrapper 运行缓存（无论是否共享 APK，-C 都是按实例隔离的）
    await WrapperLauncher.deleteCacheFor(version);

    // 2.6 若被删版本使用 Copper 加载器，且其引用的 loader 引用数归零，自动清理所有无引用 loader
    if (version.isViaLoader) {
      final remaining = versionFolds.expand((fold) => fold.versions).toList();
      await LoaderLibrary.cleanupIfDroppedToZero(
        previousLauncherPath: version.resolvedLauncherPath,
        wasImplicitFallback: version.resolvedLauncherPath == null,
        versions: remaining,
      );
    }

    // 3. jar 仍被其它版本引用（共享本体，变体常见）→ 只删记录，本体留着；
    //    版本目录照删（里面是它自己的隔离数据），但本体就躺在里面时不动目录
    final stillReferenced = versionFolds
        .expand((fold) => fold.versions)
        .any(
          (v) =>
              AppPaths.resolveStoredPath(v.jarPath) ==
              AppPaths.resolveStoredPath(version.jarPath),
        );
    if (stillReferenced) {
      addLog(
        .info,
        '删除版本 [${version.tag}]：游戏本体仍被其它版本引用，保留 ${version.resolvedJarPath}',
        tag: 'Version',
      );
      await _deleteVersionFolder(version, isBodyStillReferenced: true);
      return true;
    }

    // 4. 本体：扫来的是用户自己的文件，一律不动；启动器放的再按位置确认
    final canDeleteBody =
        !version.bodyIsUserFile &&
        (version.isBodyInLibrary || version.isBodyInOwnFolder);
    if (canDeleteBody) {
      final jar = File(version.resolvedJarPath);
      if (!await jar.exists()) {
        addLog(.info, '删除版本 [${version.tag}]：游戏本体已不存在，只删记录', tag: 'Version');
      } else {
        try {
          await jar.delete();
          addLog(
            .info,
            '删除版本 [${version.tag}]：已删除游戏本体 ${version.resolvedJarPath}',
            tag: 'Version',
          );
        } catch (error) {
          addLog(
            .error,
            '删除版本 [${version.tag}]：游戏本体删除失败 ${version.resolvedJarPath}，${removeNewlines('$error')}',
            tag: 'Version',
          );
          return false;
        }
      }
    } else {
      addLog(
        .info,
        '删除版本 [${version.tag}]：游戏本体是用户文件，只删记录（${version.resolvedJarPath}）',
        tag: 'Version',
      );
    }

    // 5. 版本自己的目录跟着删（隔离数据在 `<fold>/<tag>/data` 下）
    await _deleteVersionFolder(version, isBodyStillReferenced: false);
    return true;
  }

  /// 删掉版本自己的目录 `<fold>/<tag>`
  ///
  /// 两种情况不动目录：本体是用户自己的文件（扫来的版本，目录也在他的地盘里）、本体就
  /// 躺在目录里且还被别的版本引用（删了会连累那个版本的共享本体）；其余要「目录里放着
  /// 自己的本体」或「隔离且 `data` 真的存在」才删 —— 非隔离又没有本体在里面的目录不动，
  /// 可能是用户自己的同名文件夹
  Future<void> _deleteVersionFolder(
    Mindustry version, {
    required bool isBodyStillReferenced,
  }) async {
    if (version.bodyIsUserFile) {
      addLog(
        .info,
        '删除版本 [${version.tag}]：游戏本体是用户文件，版本目录不动（${version.foldPath}）',
        tag: 'Version',
      );
      return;
    }
    if (isBodyStillReferenced && version.isBodyInOwnFolder) {
      addLog(
        .info,
        '删除版本 [${version.tag}]：游戏本体在版本目录里且仍被引用，目录不动（${version.foldPath}）',
        tag: 'Version',
      );
      return;
    }
    // 目录里只有这个版本的本体（老布局）→ 本体刚清掉，空目录一起收；
    // 隔离版本则要隔离根真的存在（那是启动器 / 游戏写进去的）
    final isFolderOwned =
        version.isBodyInOwnFolder ||
        (version.isolation &&
            await Directory(version.dataDirOverridePath).exists());
    if (!isFolderOwned) return;

    final folder = Directory(version.foldPath);
    if (!await folder.exists()) return;

    try {
      await folder.delete(recursive: true);
      addLog(
        .info,
        '删除版本 [${version.tag}]：已删除版本目录 ${version.foldPath}',
        tag: 'Version',
      );
    } catch (error) {
      // 目录没删掉不算删除失败：记录与本体都已处理，这里只提示残留
      addLog(
        .warning,
        '删除版本 [${version.tag}]：版本目录删除失败 ${version.foldPath}，${removeNewlines('$error')}',
        tag: 'Version',
      );
    }
  }

  @JsonKey(includeFromJson: false)
  Mindustry? get selectedVersion => _selectedVersion;

  factory VersionOptions.fromJson(Map<String, dynamic> json) {
    final instance = _$VersionOptionsFromJson(json);
    Mindustry? mindustry;
    final versionFolds = instance.versionFolds;
    for (final versionFold in versionFolds) {
      for (final version in versionFold.versions) {
        if (version.id == instance.selectedVersionId) {
          mindustry = version;
          break;
        }
      }
      if (mindustry != null) break;
    }
    instance._selectedVersion = mindustry;
    instance.selectedVersionNotifier.value = mindustry;
    return instance;
  }
  Map<String, dynamic> toJson() => _$VersionOptionsToJson(this);
}

@JsonSerializable()
class VersionFold {
  late String tag;

  /// 分类目录（记录形态：数据根内记相对、根外记绝对，读目录请用 [resolvedPath]）
  ///
  /// 非 final：启动时的路径归一化要把老的绝对路径洗成记录形态（见 [AppConfig.normalizeStoredPaths]）
  late String path;
  final List<Mindustry> versions;

  VersionFold({required this.tag, required this.path, required this.versions});

  ///分类目录的可用形态
  String get resolvedPath => AppPaths.resolveStoredPath(path);

  factory VersionFold.fromJson(Map<String, dynamic> json) =>
      _$VersionFoldFromJson(json);
  Map<String, dynamic> toJson() => _$VersionFoldToJson(this);
}
