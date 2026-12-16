// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonClose => 'Close';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonAuto => 'Auto';

  @override
  String get commonFollowSystem => 'System';

  @override
  String get navSectionOverview => 'Overview';

  @override
  String get navSectionDiscover => 'Discover';

  @override
  String get navHome => 'Home';

  @override
  String get navOnline => 'Online';

  @override
  String get navMindustry => 'Mindustry';

  @override
  String get navResources => 'Resources';

  @override
  String get navSettings => 'Settings';

  @override
  String get navTools => 'Tools';

  @override
  String get navTestPage => 'Lab';

  @override
  String get routeVersionSelect => 'Versions';

  @override
  String get routeVersionSetting => 'Version Settings';

  @override
  String get routeAccount => 'Account';

  @override
  String get routeFriends => 'Friends';

  @override
  String get routeNotifications => 'Notifications';

  @override
  String get routeCloudSave => 'Cloud Saves';

  @override
  String get routeModDownload => 'Mod Download';

  @override
  String get routeLicense => 'Licenses';

  @override
  String get routeMobileRuntime => 'Mobile Runtime';

  @override
  String get drawerTabTasks => 'Tasks';

  @override
  String drawerTabTasksWithCount(int count) {
    return 'Tasks ($count)';
  }

  @override
  String get drawerTabLogs => 'Logs';

  @override
  String get drawerCloseHint => 'Close drawer';

  @override
  String get taskStatusRunning => 'Running';

  @override
  String get taskStatusCompleted => 'Done';

  @override
  String get taskStatusFailed => 'Failed';

  @override
  String get taskStatusCancelled => 'Cancelled';

  @override
  String get taskStatusPaused => 'Paused';

  @override
  String get taskStatusPending => 'Pending';

  @override
  String get taskActionLogs => 'Logs';

  @override
  String taskActionLogsCount(int count) {
    return 'Logs $count';
  }

  @override
  String get taskActionOpenOnline => 'Online';

  @override
  String taskToolbarCount(int count) {
    return '$count tasks';
  }

  @override
  String get taskClearFinished => 'Clear finished';

  @override
  String get taskEmptyTitle => 'No active tasks';

  @override
  String get taskEmptyMessage =>
      'Downloads, mod updates, and launch progress will appear here';

  @override
  String taskBatchRunningMeta(int count) {
    return '$count active';
  }

  @override
  String taskBatchTotalMeta(int count) {
    return '$count items';
  }

  @override
  String taskBatchExpandMore(int count) {
    return 'Show $count more…';
  }

  @override
  String get taskBatchCollapse => 'Collapse';

  @override
  String get taskSubCancelHint => 'Cancel item';

  @override
  String get taskCloudUploadTitle => 'Cloud Upload';

  @override
  String get taskCloudRestoreTitle => 'Cloud Restore';

  @override
  String get taskCloudPullTitle => 'Cloud Pull';

  @override
  String taskCloudQueueMeta(int count) {
    return '$count queued';
  }

  @override
  String get taskMpTitle => 'Multiplayer';

  @override
  String get taskMpLiveMeta => 'Stays active';

  @override
  String get taskMpEndedMeta => 'Ended';

  @override
  String get taskMpConnecting => 'Connecting to session…';

  @override
  String get taskMpResuming => 'Resuming session…';

  @override
  String get taskMpExited => 'Left room';

  @override
  String taskMpActiveSummary(
    int current,
    int max,
    String heartbeat,
    String proxy,
  ) {
    return '$current/$max players · $heartbeat · $proxy';
  }

  @override
  String get taskMpHeartbeatOk => 'Heartbeat OK';

  @override
  String taskMpHeartbeatWarn(int count) {
    return 'Heartbeat missed ($count)';
  }

  @override
  String taskMpProxyRunning(String address) {
    return 'Relay $address';
  }

  @override
  String get taskMpProxyStopped => 'Relay stopped';

  @override
  String taskDiagDialogTitle(String title) {
    return '$title · Diagnostics';
  }

  @override
  String taskDiagCreatedAt(String time) {
    return 'Started $time';
  }

  @override
  String taskDiagProgress(int percent) {
    return '$percent%';
  }

  @override
  String taskDiagRecordCount(int count) {
    return '$count entries';
  }

  @override
  String get taskDiagEmptyTitle => 'No diagnostic steps yet';

  @override
  String get taskDiagEmptyMessage =>
      'This task has not recorded detailed step logs yet';

  @override
  String get taskDiagCopyButton => 'Copy Report';

  @override
  String get taskDiagCopiedToast =>
      'Diagnostic report copied for developer feedback';

  @override
  String get taskDiagGlobalLogs => 'All Logs';

  @override
  String get settingSectionLaunch => 'Launch';

  @override
  String get settingSectionLaunchSub => 'Java runtime and default launch flags';

  @override
  String get settingSectionGame => 'In-Game';

  @override
  String get settingSectionGameSub => 'Keybinds and game preferences';

  @override
  String get settingSectionLauncher => 'Launcher';

  @override
  String get settingSectionLauncherSub =>
      'Language, theme, and window behavior';

  @override
  String get settingSectionDownload => 'Downloads';

  @override
  String get settingSectionDownloadSub => 'Mirrors, concurrency, and proxy';

  @override
  String get settingSectionHelp => 'Help';

  @override
  String get settingSectionHelpSub => 'FAQ and guides';

  @override
  String get settingSectionAbout => 'About';

  @override
  String get settingSectionAboutSub => 'Version info and open-source licenses';

  @override
  String get settingLanguageTitle => 'Language';

  @override
  String get settingLanguageDesc =>
      'Applies immediately without restarting the launcher';

  @override
  String get settingLanguageSystem => 'System';

  @override
  String get settingThemeTitle => 'Appearance & Language';

  @override
  String get settingThemeSubtitle =>
      'Interface language, accent color, theme mode, and background';

  @override
  String get settingThemeColorTitle => 'Accent Color';

  @override
  String get settingThemeColorDesc =>
      'Updates highlights and surface tints across the launcher';

  @override
  String get settingColorCopper => 'Copper';

  @override
  String get settingColorTitanium => 'Titanium';

  @override
  String get settingColorThorium => 'Thorium';

  @override
  String get settingColorPlastanium => 'Plastanium';

  @override
  String get settingThemeModeTitle => 'Theme Mode';

  @override
  String get settingThemeModeDesc =>
      'Follows your OS dark/light preference when set to System';

  @override
  String get settingThemeModeDark => 'Dark';

  @override
  String get settingThemeModeSystem => 'System';

  @override
  String get settingThemeModeLight => 'Light';

  @override
  String get settingColorfulBgTitle => 'Ambient Background';

  @override
  String get settingColorfulBgDesc =>
      'Disable animated gradient backdrop for lower GPU usage';

  @override
  String get settingLogTitle => 'Logs';

  @override
  String get settingLogSubtitleDesktop =>
      'Logs are kept for 7 days; attach exported logs when reporting issues';

  @override
  String get settingLogSubtitleAndroid =>
      'Logs are kept for 7 days; share the latest log when reporting issues';

  @override
  String get settingLogView => 'View Log';

  @override
  String get settingLogExport => 'Export Logs';

  @override
  String get settingLogShare => 'Share Log';

  @override
  String get settingLogEmptyToast => 'No launcher logs found yet';

  @override
  String get settingDisplayTitle => 'Display';

  @override
  String get settingDisplaySubtitle =>
      'Refresh rate, system bars, and orientation; Auto follows system default';

  @override
  String get settingRefreshRateTitle => 'Refresh Rate';

  @override
  String get settingRefreshRateLoading => 'Reading supported display modes…';

  @override
  String get settingRefreshRateDesc =>
      'Other entries map directly to system display modes';

  @override
  String get settingFullscreenTitle => 'Fullscreen';

  @override
  String get settingFullscreenDesc => 'Hide system status and navigation bars';

  @override
  String get settingLandscapeLockTitle => 'Lock Landscape';

  @override
  String get settingLandscapeLockDesc =>
      'Keep both launcher and game locked to landscape orientation';

  @override
  String get resourceTabMods => 'Mods';

  @override
  String get resourceTabPackages => 'Modpacks';

  @override
  String get resourceTabBlueprints => 'Schematics';

  @override
  String get resourceTabMaps => 'Maps';

  @override
  String get homeDockStyleIsland => 'Floating Island';

  @override
  String get homeDockStyleCornerPod => 'Corner Pod';

  @override
  String get homeDockStyleSplitAnchors => 'Split Anchors';

  @override
  String get homeLaunchIdle => 'Launch';

  @override
  String get homeLaunchSyncing => 'Syncing...';

  @override
  String get homeLaunchLaunching => 'Launching...';

  @override
  String get homeLaunchSuccess => 'Launched';

  @override
  String get homeLaunchRunning => 'Running...';

  @override
  String get homeLaunchError => 'Launch Error';

  @override
  String get homeSelectVersion => 'Select Version';

  @override
  String get homeNoVersionInstalled => 'No game version installed';

  @override
  String get homeTapToDownload => 'Tap to download Mindustry';

  @override
  String get trayShowWindow => 'Show Window';

  @override
  String get trayQuickLaunch => 'Launch Recent';

  @override
  String get trayStopGame => 'Stop Game';

  @override
  String get trayConfirmStopGame => 'Click Again to Stop';

  @override
  String get trayQuit => 'Quit';
}
