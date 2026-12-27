import 'dart:io' show Platform;
import 'package:copper_launcher/core/app_config.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../util/mindustry_version_era.dart';
import '../resource/mod.dart';

part 'mindustry.g.dart';

enum LauncherType { mindustry, copper }

/// 游戏本体文件类型：桌面版 `.jar`（桌面 JVM / Android 桥）或原生 `.apk`（Android ART `android-wrapper`）
enum GameBodyFormat {
  jar('jar', 'JAR', '.jar'),
  apk('apk', 'APK', '.apk');

  const GameBodyFormat(this.wire, this.label, this.extension);

  /// 持久化 / 云存档清单里使用的稳定键
  final String wire;

  /// UI 徽标使用的简短标签
  final String label;

  /// 本体文件扩展名
  final String extension;

  /// 解析持久化值；未知或空值返回 null（兼容旧清单 / 旧配置）
  static GameBodyFormat? tryParse(Object? raw) {
    if (raw is! String) return null;
    return switch (raw.trim().toLowerCase()) {
      'jar' => GameBodyFormat.jar,
      'apk' => GameBodyFormat.apk,
      _ => null,
    };
  }

  /// 按本体路径后缀判定文件类型
  static GameBodyFormat fromPath(String path) =>
      path.trim().toLowerCase().endsWith('.apk')
      ? GameBodyFormat.apk
      : GameBodyFormat.jar;
}

///按 Copper 的 `GameVersionFilter` 规则算游戏版本的可比形式
///
/// - 正式版：`<构建号>[.<修订号>]`（`v159.7` → `159.7`、`v146` → `146`，`< 4000`）
/// - BE：`<构建号>`（`24369` → `24369`，`> 4000`）
///
/// 解析不出数字时返回 null（未知，按「不判断」处理）
String? gameVersionOf({required String release, required bool isBe}) {
  final digits = release.trim().replaceFirst(RegExp(r'^[vV]'), '');
  if (digits.isEmpty || double.tryParse(digits) == null) return null;
  return digits;
}

///配置文件存储游戏信息的数据类
///游戏版本以文件夹形式存储，文件夹内是版本数据、可能包含游戏本体；不含本体的版本
///从其它文件目录下载本体，省掉不必要的下载
@JsonSerializable()
class Mindustry {
  final String id;

  ///正式版 形如 v146
  ///
  /// be版 形如 28888
  ///
  /// 非 final：**Steam 版会被 Steam 就地更新**（jar 被换掉、版本号跟着变），
  /// 启动前的版本检查要把新版本号写回来（见 [SteamVersion.refresh]）
  String release;

  ///存储路径（记录形态：数据根内记相对、根外记绝对，见 [AppPaths.toStoredPath]）
  ///
  /// 非 final：启动时的路径归一化要把老的绝对路径洗成记录形态
  String path;

  ///游戏启动路径（记录形态，读文件请用 [resolvedJarPath]）
  String jarPath;

  ///用哪个加载器启动（官方 Jar / Copper 加载器）：可在版本设置里切换
  LauncherType launcher;
  /// 是否为 BE 预览版（转换游戏版本跨分支时可原地更新）
  bool isBe;

  final DateTime addTime;

  /// 累计游玩时长；游戏退出时由启动任务累加本次时长
  Duration? playTime;

  /// 最近一次启动时间；游戏退出时由启动任务回写
  DateTime? lastLaunchTime;

  /// 玩家给游戏版本的标签
  String tag;
  bool like = false;

  /// 版本隔离
  bool _isolation;

  /// 是否允许使用默认共享数据目录：仅纯官方正式版允许；
  /// BE 预览版与 Copper 加载器版本（及后续同类改版）强制隔离
  bool get allowsSharedDataDir => !isBe && !isViaLoader;

  /// 存档隔离状态：不可共享的版本始终强制为 true
  bool get isolation => _isolation || !allowsSharedDataDir;
  set isolation(bool value) => _isolation = value;

  /// 启动选用java路径
  String? java;

  ///大版本号（version.properties 的 number，如 v8→8、v88→4）
  ///
  /// github tag 只有 build 号，大版本需读 jar 内的 version.properties；下载时由 FileReader
  /// 解析填入，老配置缺失时启动会自动补读
  int? versionNumber;

  ///本体是不是**用户自己的文件**：「添加目录」扫描来的版本为 true
  ///
  ///下载 / 导入 / 变体建的版本都是 false（本体由启动器收进本体库）；删版本靠它决定动不动
  ///文件——光看路径会猜错：老布局（启动器早期下载的）与「添加目录」扫到的目录形态可以长得
  ///一模一样（`<fold>/<tag>/xxx.jar`）
  @JsonKey(defaultValue: false)
  bool bodyIsUserFile;

  ///走模组加载器时用的 loader jar（[launcher] 为 copper 时才有意义）
  ///
  ///记录形态：loader 收在 `<数据根>/copper_loader/` 里，多版本复用同一份
  String? launcherPath;

  ///走加载器时额外传给 loader 的命令行参数，空格分隔
  String? loaderArgs;

  ///走加载器时是否启用原版模式（`--vanilla`）：true = 开启，false / null = 关闭
  bool? loaderVanillaMode;

  ///是不是 **Steam 版**（本体里有 `version.properties: modifier=steam`）
  ///
  ///Steam 版要特化：本体原地引用、数据目录绑安装目录下的 `saves/`（见 [externalDataPath]）、
  ///启动前查 Steam 有没有把它更新掉
  @JsonKey(defaultValue: false)
  bool steam;

  ///**外部数据目录**：不按「隔离 / 官方默认」两条口径走，固定用这份
  ///
  ///Steam 版专用，记录形态是绝对路径（在数据根外）；Steam 版的数据目录**由工作目录决定**
  ///（见 [launchWorkingDirectory]），`-Dmindustry.data.dir` 会被游戏盖掉
  String? externalDataPath;

  @JsonKey(includeToJson: false, includeFromJson: false)
  Memory? get memory {
    if (memorySize == null) return null;
    return Memory(bytes: memorySize);
  }

  set memory(Memory? value) => memorySize = value?.bytes;

  int? memorySize;

  bool? autoMemory;

  bool? useBetterGPU;

  String? jvmParameter;

  ///返回游戏版本号 (double)
  ///
  ///`release` 来自配置文件与网络，可能是空串或非数字（手改过的配置、异常的 tag）；
  ///一律 [double.tryParse]，读不出数字按 0（未知 / 过旧）处理，不让脏数据升级成异常
  double get releaseDouble => double.tryParse(_releaseDigits) ?? 0;

  ///返回游戏版本号 (int)；读不出数字时同样给 0
  int get releaseInt => int.tryParse(_releaseDigits.split('.').first) ?? 0;

  /// `release` 里的纯数字部分：正式版去掉前缀 `v`（`v159.7` → `159.7`），BE 本来就是数字
  String get _releaseDigits => isBe ? release : release.replaceFirst(RegExp(r'^[vV]'), '');

  ///游戏目录路径（[path] 的可用形态）
  String get resolvedPath => AppPaths.resolveStoredPath(path);

  ///游戏本体路径（[jarPath] 的可用形态）：读文件 / 起进程都用它
  String get resolvedJarPath => AppPaths.resolveStoredPath(jarPath);

  ///loader jar 的可用形态（没指定时为 null）
  String? get resolvedLauncherPath =>
      launcherPath == null ? null : AppPaths.resolveStoredPath(launcherPath!);

  ///玩家给这个版本换的图标（记录形态）；没换过为 null
  ///
  ///桌面快捷方式 / 小组件与启动器内显示都用这张图，没换过时回落到品牌图
  String? iconPath;

  ///版本图标的可用形态（没换过时为 null）
  String? get resolvedIconPath =>
      iconPath == null ? null : AppPaths.resolveStoredPath(iconPath!);

  ///是否通过模组加载器启动
  bool get isViaLoader => launcher == LauncherType.copper;

  ///本体是否为 Android APK（Android 上走 `android-wrapper` ART 直跑路径，不走真 JVM 桥）
  bool get isApk => jarPath.trim().toLowerCase().endsWith('.apk');

  ///游戏本体文件类型（`.apk` 或 `.jar`）
  GameBodyFormat get bodyFormat =>
      isApk ? GameBodyFormat.apk : GameBodyFormat.jar;

  ///在 Android 上是否应走 `android-wrapper`（`.apk` 走 wrapper，`.jar` 走 bridge）
  bool get usesAndroidWrapper => isApk;

  ///Copper 加载器最低兼容的游戏版本（v146，对应过滤器里的 `>=146`）；
  ///拿不到适配表时用它兜底提醒
  static const int loaderMinRelease = 146;

  ///这个游戏版本能不能走 Copper 加载器（APK 走 ART 路径，不支持 Mixin / CopperLoader）
  bool get supportsLoader => !isApk && (isBe || releaseDouble >= loaderMinRelease);

  ///游戏版本的可比形式，按 Copper 的规则拼（见 [gameVersionOf]）
  String? get gameVersionString => gameVersionOf(release: release, isBe: isBe);

  ///游戏目录路径
  String get foldPath => p.join(resolvedPath, tag);

  ///本体是否在启动器本体库（[AppPaths.mindustrys] 或 [AppPaths.wrapperApks]）里
  ///
  ///库外的本体是**用户自己的文件**——「添加目录」扫描到的 jar、以及早期落在各自版本目录里
  ///的那份：启动器不复制，删版本时也不碰（只删记录）
  bool get isBodyInLibrary =>
      _isPathWithin(AppPaths.mindustrys, resolvedJarPath) ||
      _isPathWithin(AppPaths.wrapperApks, resolvedJarPath);

  ///本体就在版本自己的目录 `[foldPath]` 里：老布局的下载 / 导入落点，
  ///以及「添加目录」扫到的 `<目录>/<tag>/xxx.jar` 形态
  ///
  ///都算**库外**；删版本时动不动文件由 [bodyIsUserFile] 决定（扫来的是用户自己的，只删记录）
  bool get isBodyInOwnFolder => _isPathWithin(foldPath, resolvedJarPath);

  ///游戏数据路径mods,saves,maps,schematics
  ///
  ///三种口径，优先外部绑定（Steam 版）：
  ///① [externalDataPath] 有值 → 就用它（Steam 版绑 Steam 安装目录下的 `saves/`）
  ///② 开了隔离 → `<版本目录>/data`；只有明确读得出是 v126 之前的版本才套一层
  ///`Mindustry`（游戏只认隐式覆盖，见 [dataDirOverridePath]）；release 读不出
  ///build 时不动口径，仍按 `<版本目录>/data`
  ///③ 否则共享官方默认数据目录（`%APPDATA%\Mindustry` 那类）
  String get dataPath {
    if (hasExternalDataDir) {
      return AppPaths.resolveStoredPath(externalDataPath!);
    }
    if (!isolation) return AppPaths.defaultGameData!; //默认存储位置
    final basePath = _isolationDataBasePath;
    final isOldBuild =
        releaseDouble > 0 &&
        !MindustryVersionEra.supportsDataDirOverride(releaseDouble);
    return isOldBuild ? p.join(basePath, 'Mindustry') : basePath;
  }

  ///交给游戏 / 加载器**覆盖**用的数据目录
  ///
  ///v126 之前的游戏会在它后面再套一层 `Mindustry`（见 [dataPath]）；其余口径与
  ///[dataPath] 相同，调用方不用分情况
  String get dataDirOverridePath =>
      isolation && !hasExternalDataDir ? _isolationDataBasePath : dataPath;

  ///隔离开启时数据目录的外层：v126 之前的游戏会在它后面再套一层 `Mindustry`
  String get _isolationDataBasePath => p.join(foldPath, 'data');

  /// 数据目录绑在启动器外面（Steam 版那份），不按「隔离 / 官方默认」走
  bool get hasExternalDataDir =>
      externalDataPath != null && externalDataPath!.trim().isNotEmpty;

  /// 启动时的工作目录
  ///
  /// **Steam 版必须是 Steam 安装目录**：游戏对 steam 版写死
  /// `setDataDirectory(Core.files.local("saves/"))`，`local` 相对工作目录解析
  /// ⇒ 用本体所在目录 `jre/` 起，数据目录会变成 `jre/saves`。其余版本照旧用本体目录
  String get launchWorkingDirectory => steam && hasExternalDataDir
      ? p.dirname(AppPaths.resolveStoredPath(externalDataPath!))
      : p.dirname(resolvedJarPath);

  /// 启动时要不要把数据目录**告诉游戏**（`-Dmindustry.data.dir`）
  ///
  /// 隔离版与绑了外置目录的非 Steam 版要；**Steam 版不要**（它靠工作目录，
  /// 这条参数传了也会被盖掉，见 [launchWorkingDirectory]）
  bool get needsDataDirArg =>
      !isViaLoader && !steam && (isolation || hasExternalDataDir);

  ///显示用的版本号：Steam 版显示 `steam v160.5`，其余与 [release] 一致
  ///
  ///**只有显示层用它** —— [release] 必须保持 `v160.5` 这种纯数字形态，
  ///[releaseDouble] / [releaseInt] / [gameVersionOf] 与 loader 兼容门禁都靠它解析
  String get displayRelease => steam ? 'steam $release' : release;

  ///能否把资源导入到该版本：APK 经 wrapper 固定收 `-D` 数据目录；jar 端 v126 起靠官方数据目录参数，
  ///更早的版本在 Windows / Linux 上只能隐式顶走系统目录（数据落在 `<外层目录>/Mindustry`，见 [dataPath]），
  ///Android / macOS 的老版本两样都没有，导入的文件游戏读不到
  ///
  ///jar 版 release 读不出 build 时一律不放行：分不清新老版本，导入可能落错目录
  bool get supportsResourceImport =>
      isApk ||
      (releaseDouble > 0 &&
          (MindustryVersionEra.supportsDataDirOverride(releaseDouble) ||
              MindustryVersionEra.supportsImplicitDataDirOverride(
                releaseDouble,
              )));

  String get modsPath => p.join(dataPath, 'mods');

  /// 某类模组该放哪个目录（Copper 原生的进 `<数据目录>/copper/mods`）
  String modsPathFor({required bool copper}) =>
      modsDirPathIn(dataPath, copper: copper);

  /// 模组目录（可能不止一个）：走加载器时 Copper 原生模组在
  /// `<数据目录>/copper/mods`，原版模组仍在 `<数据目录>/mods`，加载器两个目录都扫；
  /// 统计 / 扫描模组都要按这个列表来
  List<String> get modsPaths =>
      isViaLoader ? [modsPathFor(copper: true), modsPath] : [modsPath];

  String get savesPath => p.join(dataPath, 'saves');

  String get schematicsPath => p.join(dataPath, 'schematics');

  String get mapsPath => p.join(dataPath, 'maps');

  /// 桌面端游戏崩溃日志固定落在默认数据目录下的 `crashes`；
  /// Android 上（含 `android-wrapper` 跑 APK 与桥跑 JAR）落在实例自己的 `dataPath/crashes`
  String get crashesPath => Platform.isAndroid
      ? p.join(dataPath, 'crashes')
      : p.join(AppPaths.defaultGameData ?? dataPath, 'crashes');

  String get settingPath => p.join(dataPath, 'settings.bin');

  Mindustry({
    required this.id,
    required this.tag,
    required this.release,
    required this.path,
    required this.jarPath,
    required this.launcher,
    required this.isBe,
    required bool isolation,
    required this.addTime,
    this.playTime,
    this.lastLaunchTime,
    this.java,
    this.jvmParameter,
    this.useBetterGPU,
    this.memorySize,
    this.versionNumber,
    this.bodyIsUserFile = false,
    this.launcherPath,
    this.loaderArgs,
    this.loaderVanillaMode,
    this.steam = false,
    this.externalDataPath,
    this.iconPath,
  }) : _isolation = isolation;

  factory Mindustry.fromJson(Map<String, dynamic> json) =>
      _$MindustryFromJson(json);

  Map<String, dynamic> toJson() => _$MindustryToJson(this);

  @override
  String toString() {
    return 'Mindustry{ id:$id , tag:$tag , build:$release }';
  }
}

///[childPath] 是否落在 [rootPath] 目录内（Windows 路径大小写不敏感，统一小写后再比）
bool _isPathWithin(String rootPath, String childPath) => p.isWithin(
  p.normalize(rootPath).toLowerCase(),
  p.normalize(childPath).toLowerCase(),
);
