// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppConfig _$AppConfigFromJson(Map<String, dynamic> json) => AppConfig(
  version: json['version'] as String,
  setting: json['setting'] == null
      ? null
      : Setting.fromJson(json['setting'] as Map<String, dynamic>),
  versionOptions: json['versionOptions'] == null
      ? null
      : VersionOptions.fromJson(json['versionOptions'] as Map<String, dynamic>),
);

Map<String, dynamic> _$AppConfigToJson(AppConfig instance) => <String, dynamic>{
  'version': instance.version,
  'setting': instance.setting,
  'versionOptions': instance.versionOptions,
};

GameUser _$GameUserFromJson(Map<String, dynamic> json) => GameUser(
  id: json['id'] as String? ?? '',
  name: json['name'] as String? ?? '',
  uuid: json['uuid'] as String? ?? '',
  color: (json['color'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$GameUserToJson(GameUser instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'uuid': instance.uuid,
  'color': instance.color,
};

Setting _$SettingFromJson(Map<String, dynamic> json) => Setting(
  githubToken: json['githubToken'] as String? ?? '',
  customSetting: json['customSetting'] as Map<String, dynamic>? ?? {},
  mindustrySettingsOverride:
      json['mindustrySettingsOverride'] as bool? ?? false,
  launchOptions: json['launchOptions'] == null
      ? null
      : LaunchOptions.fromJson(json['launchOptions'] as Map<String, dynamic>),
  mindustrySettings: json['mindustrySettings'] == null
      ? null
      : MindustrySettingsPatch.fromJson(
          json['mindustrySettings'] as Map<String, dynamic>,
        ),
  personalizationOptions: json['personalizationOptions'] == null
      ? null
      : PersonalizationOptions.fromJson(
          json['personalizationOptions'] as Map<String, dynamic>,
        ),
  downloadOptions: json['downloadOptions'] == null
      ? null
      : DownloadOptions.fromJson(
          json['downloadOptions'] as Map<String, dynamic>,
        ),
  proxyOptions: json['proxyOptions'] == null
      ? null
      : ProxyOptions.fromJson(json['proxyOptions'] as Map<String, dynamic>),
  mirrorOptions: json['mirrorOptions'] == null
      ? null
      : MirrorOptions.fromJson(json['mirrorOptions'] as Map<String, dynamic>),
  gameUsers: (json['accounts'] as List<dynamic>?)
      ?.map((e) => GameUser.fromJson(e as Map<String, dynamic>))
      .toList(),
  currentGameUserId: json['currentAccountId'] as String? ?? '',
);

Map<String, dynamic> _$SettingToJson(Setting instance) => <String, dynamic>{
  'launchOptions': instance.launchOptions,
  'mindustrySettings': instance.mindustrySettings,
  'mindustrySettingsOverride': instance.mindustrySettingsOverride,
  'githubToken': instance.githubToken,
  'customSetting': instance.customSetting,
  'accounts': instance.gameUsers,
  'currentAccountId': instance.currentGameUserId,
  'personalizationOptions': instance.personalizationOptions,
  'downloadOptions': instance.downloadOptions,
  'proxyOptions': instance.proxyOptions,
  'mirrorOptions': instance.mirrorOptions,
};

WindowSize _$WindowSizeFromJson(Map<String, dynamic> json) => WindowSize(
  (json['width'] as num?)?.toInt() ?? 1920,
  (json['height'] as num?)?.toInt() ?? 1080,
);

Map<String, dynamic> _$WindowSizeToJson(WindowSize instance) =>
    <String, dynamic>{'width': instance.width, 'height': instance.height};

LaunchOptions _$LaunchOptionsFromJson(Map<String, dynamic> json) =>
    LaunchOptions(
      versionIsolationSet:
          (json['versionIsolationSet'] as List<dynamic>?)
              ?.map((e) => $enumDecode(_$VersionIsolationEnumMap, e))
              .toSet() ??
          {},
      gameWindowSizeSet:
          $enumDecodeNullable(
            _$GameWindowSizeSetEnumMap,
            json['gameWindowSizeSet'],
          ) ??
          GameWindowSizeSet.gameDefault,
      customWindowSize: json['customWindowSize'] == null
          ? null
          : WindowSize.fromJson(
              json['customWindowSize'] as Map<String, dynamic>,
            ),
      javaOptions: json['javaOptions'] == null
          ? null
          : JavaOptions.fromJson(json['javaOptions'] as Map<String, dynamic>),
      memorySize: (json['memorySize'] as num?)?.toInt() ?? 1073741824,
      autoMemory: json['autoMemory'] as bool? ?? true,
      autoWakeSteam: json['autoWakeSteam'] as bool? ?? true,
      multiGame: json['multiGame'] as bool? ?? false,
    );

Map<String, dynamic> _$LaunchOptionsToJson(
  LaunchOptions instance,
) => <String, dynamic>{
  'customWindowSize': instance.customWindowSize,
  'javaOptions': instance.javaOptions,
  'versionIsolationSet': instance.versionIsolationSet
      .map((e) => _$VersionIsolationEnumMap[e]!)
      .toList(),
  'gameWindowSizeSet': _$GameWindowSizeSetEnumMap[instance.gameWindowSizeSet]!,
  'memorySize': instance.memorySize,
  'autoMemory': instance.autoMemory,
  'autoWakeSteam': instance.autoWakeSteam,
  'multiGame': instance.multiGame,
};

const _$VersionIsolationEnumMap = {
  VersionIsolation.be: 'be',
  VersionIsolation.copper: 'copper',
  VersionIsolation.mindustry: 'mindustry',
};

const _$GameWindowSizeSetEnumMap = {
  GameWindowSizeSet.gameDefault: 'gameDefault',
  GameWindowSizeSet.maximize: 'maximize',
  GameWindowSizeSet.custom: 'custom',
  GameWindowSizeSet.fullScreen: 'fullScreen',
};

JavaInfo _$JavaInfoFromJson(Map<String, dynamic> json) => JavaInfo(
  path: json['path'] as String,
  version: (json['version'] as num?)?.toInt(),
  isValid: json['isValid'] as bool? ?? true,
);

Map<String, dynamic> _$JavaInfoToJson(JavaInfo instance) => <String, dynamic>{
  'path': instance.path,
  'version': instance.version,
  'isValid': instance.isValid,
};

JavaOptions _$JavaOptionsFromJson(Map<String, dynamic> json) => JavaOptions(
  javas:
      (json['javas'] as List<dynamic>?)
          ?.map((e) => JavaInfo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  selectedJava: json['selectedJava'] as String? ?? 'auto',
  jvmParameter: json['jvmParameter'] as String? ?? '',
  useBetterGPU: json['useBetterGPU'] as bool? ?? true,
);

Map<String, dynamic> _$JavaOptionsToJson(JavaOptions instance) =>
    <String, dynamic>{
      'javas': instance.javas,
      'selectedJava': instance.selectedJava,
      'jvmParameter': instance.jvmParameter,
      'useBetterGPU': instance.useBetterGPU,
    };

PersonalizationOptions _$PersonalizationOptionsFromJson(
  Map<String, dynamic> json,
) => PersonalizationOptions(
  windowCloseAction:
      $enumDecodeNullable(
        _$WindowCloseActionEnumMap,
        json['windowCloseAction'],
      ) ??
      WindowCloseAction.exit,
  gameRunningCloseAction:
      $enumDecodeNullable(
        _$GameRunningCloseActionEnumMap,
        json['gameRunningCloseAction'],
      ) ??
      GameRunningCloseAction.closeKeepService,
  themeMode:
      $enumDecodeNullable(_$ThemeModeEnumMap, json['themeMode']) ??
      ThemeMode.system,
  themeColor:
      $enumDecodeNullable(_$ThemeColorEnumMap, json['themeColor']) ??
      ThemeColor.copper,
  navigationCollapse: json['navigationCollapse'] as bool? ?? false,
  launcherPostLaunchBehavior:
      $enumDecodeNullable(
        _$LauncherPostLaunchBehaviorEnumMap,
        json['launcherPostLaunchBehavior'],
      ) ??
      LauncherPostLaunchBehavior.none,
  restoreWindowOnGameExit: json['restoreWindowOnGameExit'] as bool? ?? true,
  dynamicBackgroundStyle:
      $enumDecodeNullable(
        _$DynamicBackgroundStyleEnumMap,
        json['dynamicBackgroundStyle'],
      ) ??
      DynamicBackgroundStyle.driftingGrid,
  dynamicBackgroundMotion:
      $enumDecodeNullable(
        _$DynamicBackgroundMotionEnumMap,
        json['dynamicBackgroundMotion'],
      ) ??
      DynamicBackgroundMotion.continuous,
  menuRelocate: json['menuRelocate'] as bool? ?? true,
  shortcutExitAction:
      $enumDecodeNullable(
        _$ShortcutExitActionEnumMap,
        json['shortcutExitAction'],
      ) ??
      ShortcutExitAction.backToLauncher,
  quickLaunchCloudSync: json['quickLaunchCloudSync'] as bool? ?? true,
  displayModeKey: json['displayModeKey'] as String? ?? '',
  fullscreen: json['fullscreen'] as bool? ?? true,
  landscapeLock: json['landscapeLock'] as bool? ?? false,
  homeDockStyle: json['homeDockStyle'] as String? ?? 'island',
  localeCode: json['localeCode'] as String? ?? '',
  homeBoardCards:
      (json['homeBoardCards'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      ['recent_play', 'online_status'],
);

Map<String, dynamic> _$PersonalizationOptionsToJson(
  PersonalizationOptions instance,
) => <String, dynamic>{
  'navigationCollapse': instance.navigationCollapse,
  'themeMode': _$ThemeModeEnumMap[instance.themeMode]!,
  'themeColor': _$ThemeColorEnumMap[instance.themeColor]!,
  'launcherPostLaunchBehavior':
      _$LauncherPostLaunchBehaviorEnumMap[instance.launcherPostLaunchBehavior]!,
  'restoreWindowOnGameExit': instance.restoreWindowOnGameExit,
  'gameRunningCloseAction':
      _$GameRunningCloseActionEnumMap[instance.gameRunningCloseAction]!,
  'dynamicBackgroundStyle':
      _$DynamicBackgroundStyleEnumMap[instance.dynamicBackgroundStyle]!,
  'dynamicBackgroundMotion':
      _$DynamicBackgroundMotionEnumMap[instance.dynamicBackgroundMotion]!,
  'menuRelocate': instance.menuRelocate,
  'windowCloseAction': _$WindowCloseActionEnumMap[instance.windowCloseAction]!,
  'shortcutExitAction':
      _$ShortcutExitActionEnumMap[instance.shortcutExitAction]!,
  'quickLaunchCloudSync': instance.quickLaunchCloudSync,
  'displayModeKey': instance.displayModeKey,
  'fullscreen': instance.fullscreen,
  'landscapeLock': instance.landscapeLock,
  'homeDockStyle': instance.homeDockStyle,
  'localeCode': instance.localeCode,
  'homeBoardCards': instance.homeBoardCards,
};

const _$DynamicBackgroundStyleEnumMap = {
  DynamicBackgroundStyle.none: 'none',
  DynamicBackgroundStyle.driftingGrid: 'driftingGrid',
  DynamicBackgroundStyle.hexLattice: 'hexLattice',
  DynamicBackgroundStyle.contourField: 'contourField',
  DynamicBackgroundStyle.starfieldDrift: 'starfieldDrift',
};

const _$DynamicBackgroundMotionEnumMap = {
  DynamicBackgroundMotion.continuous: 'continuous',
  DynamicBackgroundMotion.transitionOnly: 'transitionOnly',
  DynamicBackgroundMotion.still: 'still',
};

const _$WindowCloseActionEnumMap = {
  WindowCloseAction.exit: 'exit',
  WindowCloseAction.minimizeToTray: 'minimizeToTray',
};

const _$GameRunningCloseActionEnumMap = {
  GameRunningCloseAction.closeKeepService: 'closeKeepService',
  GameRunningCloseAction.minimizeToTray: 'minimizeToTray',
};

const _$ThemeModeEnumMap = {
  ThemeMode.system: 'system',
  ThemeMode.light: 'light',
  ThemeMode.dark: 'dark',
};

const _$ThemeColorEnumMap = {
  ThemeColor.copper: 'copper',
  ThemeColor.titanium: 'titanium',
  ThemeColor.thorium: 'thorium',
  ThemeColor.plastanium: 'plastanium',
  ThemeColor.system: 'system',
};

const _$LauncherPostLaunchBehaviorEnumMap = {
  LauncherPostLaunchBehavior.none: 'none',
  LauncherPostLaunchBehavior.closeKeepService: 'closeKeepService',
  LauncherPostLaunchBehavior.minimizeToTray: 'minimizeToTray',
};

const _$ShortcutExitActionEnumMap = {
  ShortcutExitAction.backToLauncher: 'backToLauncher',
  ShortcutExitAction.backToHome: 'backToHome',
};

DownloadOptions _$DownloadOptionsFromJson(Map<String, dynamic> json) =>
    DownloadOptions(
      downloadPath: json['downloadPath'] as String? ?? '',
      speedLimitBytes: (json['speedLimitBytes'] as num?)?.toInt() ?? 0,
      maxTread: (json['maxTread'] as num?)?.toInt() ?? 8,
      bodySource:
          $enumDecodeNullable(
            _$BodySourceStrategyEnumMap,
            json['bodySource'],
          ) ??
          BodySourceStrategy.domesticFirst,
    );

Map<String, dynamic> _$DownloadOptionsToJson(DownloadOptions instance) =>
    <String, dynamic>{
      'downloadPath': instance.downloadPath,
      'speedLimitBytes': instance.speedLimitBytes,
      'maxTread': instance.maxTread,
      'bodySource': _$BodySourceStrategyEnumMap[instance.bodySource]!,
    };

const _$BodySourceStrategyEnumMap = {
  BodySourceStrategy.domesticFirst: 'domesticFirst',
  BodySourceStrategy.githubFirst: 'githubFirst',
  BodySourceStrategy.domesticOnly: 'domesticOnly',
  BodySourceStrategy.githubOnly: 'githubOnly',
};

ProxyOptions _$ProxyOptionsFromJson(Map<String, dynamic> json) => ProxyOptions(
  mode:
      $enumDecodeNullable(_$ProxyModeEnumMap, json['mode']) ?? ProxyMode.system,
  host: json['host'] as String? ?? '',
  port: (json['port'] as num?)?.toInt() ?? 0,
  username: json['username'] as String? ?? '',
  password: json['password'] as String? ?? '',
);

Map<String, dynamic> _$ProxyOptionsToJson(ProxyOptions instance) =>
    <String, dynamic>{
      'mode': _$ProxyModeEnumMap[instance.mode]!,
      'host': instance.host,
      'port': instance.port,
      'username': instance.username,
      'password': instance.password,
    };

const _$ProxyModeEnumMap = {
  ProxyMode.system: 'system',
  ProxyMode.custom: 'custom',
  ProxyMode.off: 'off',
};

MirrorOptions _$MirrorOptionsFromJson(Map<String, dynamic> json) =>
    MirrorOptions(
      enabled: json['enabled'] as bool? ?? true,
      customNodes:
          (json['customNodes'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      strategy:
          $enumDecodeNullable(_$MirrorStrategyEnumMap, json['strategy']) ??
          MirrorStrategy.githubFirst,
    );

Map<String, dynamic> _$MirrorOptionsToJson(MirrorOptions instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'customNodes': instance.customNodes,
      'strategy': _$MirrorStrategyEnumMap[instance.strategy]!,
    };

const _$MirrorStrategyEnumMap = {
  MirrorStrategy.githubFirst: 'githubFirst',
  MirrorStrategy.mirrorFirst: 'mirrorFirst',
  MirrorStrategy.githubOnly: 'githubOnly',
};

VersionOptions _$VersionOptionsFromJson(Map<String, dynamic> json) =>
    VersionOptions(
      selectedVersionId: json['selectedVersionId'] as String?,
      versionFolds: (json['versionFolds'] as List<dynamic>?)
          ?.map((e) => VersionFold.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$VersionOptionsToJson(VersionOptions instance) =>
    <String, dynamic>{
      'selectedVersionId': instance.selectedVersionId,
      'versionFolds': instance.versionFolds,
    };

VersionFold _$VersionFoldFromJson(Map<String, dynamic> json) => VersionFold(
  tag: json['tag'] as String,
  path: json['path'] as String,
  versions: (json['versions'] as List<dynamic>)
      .map((e) => Mindustry.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$VersionFoldToJson(VersionFold instance) =>
    <String, dynamic>{
      'tag': instance.tag,
      'path': instance.path,
      'versions': instance.versions,
    };
