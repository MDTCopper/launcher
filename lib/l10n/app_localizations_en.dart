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

  @override
  String get commonSave => 'Save';

  @override
  String get commonOpen => 'Open';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonDefault => 'Default';

  @override
  String get commonOn => 'On';

  @override
  String get commonOff => 'Off';

  @override
  String get commonAll => 'All';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonComingSoon => 'Coming soon';

  @override
  String get logCopiedSingle => 'Log copied';

  @override
  String logCopiedCount(int count) {
    return 'Copied $count log entries';
  }

  @override
  String get logExportFileType => 'Text files';

  @override
  String get logExported => 'Logs exported';

  @override
  String get logSearchHint => 'Search logs...';

  @override
  String get logCopyHint => 'Copy logs';

  @override
  String get logExportHint => 'Export logs';

  @override
  String get logClearHint => 'Clear logs';

  @override
  String get logLevelInfo => 'Info';

  @override
  String get logLevelSuccess => 'Success';

  @override
  String get logLevelWarning => 'Warn';

  @override
  String get logLevelError => 'Error';

  @override
  String get logEmptyTitle => 'No runtime logs yet';

  @override
  String get logEmptyMessage =>
      'Logs appear here when launching, downloading, or running tasks';

  @override
  String get logNoMatchTitle => 'No matching logs';

  @override
  String get logNoMatchMessage =>
      'Try adjusting your search query or log level filter';

  @override
  String get logResetFilters => 'Reset filters';

  @override
  String get launcherSettingNoLogs => 'No logs written yet';

  @override
  String get launcherSettingExportHere => 'Export here';

  @override
  String get launcherSettingLogsExportedTitle => 'Logs exported';

  @override
  String launcherSettingLogsExportedContent(int count, String path) {
    return '$count log files → $path';
  }

  @override
  String get launcherSettingExportFailedTitle => 'Export failed';

  @override
  String get launcherSettingExportCopyFailed => 'Failed to copy log files';

  @override
  String get launcherSettingExportPackFailed => 'Failed to archive log files';

  @override
  String get launcherSettingShareLogTitle => 'Copper Launcher Logs';

  @override
  String get launcherSettingShareLogText => 'Multiplayer diagnostic log';

  @override
  String get launcherSettingShareNotSentTitle => 'Not shared';

  @override
  String launcherSettingShareNotSentContent(String path) {
    return 'Log kept at $path';
  }

  @override
  String get launcherSettingShareFailedTitle => 'Share failed';

  @override
  String get launcherSettingBehaviorTitle => 'Launcher Behavior';

  @override
  String get launcherSettingBehaviorSubtitle =>
      'Window close, game launch, and exit actions';

  @override
  String get launcherSettingOnCloseTitle => 'On Window Close';

  @override
  String get launcherSettingOnCloseDesc =>
      'Action when closing the window while no game is running';

  @override
  String get launcherSettingCloseExit => 'Quit launcher';

  @override
  String get launcherSettingMinimizeTray => 'Minimize to tray';

  @override
  String get launcherSettingCloseRunningTitle => 'Close While Playing';

  @override
  String get launcherSettingCloseRunningDesc =>
      'Hands off active games to cloud sync before closing or minimizing';

  @override
  String get launcherSettingCloseKeepCloud => 'Quit (keep cloud sync)';

  @override
  String get launcherSettingAfterLaunchTitle => 'After Game Launches';

  @override
  String get launcherSettingAfterLaunchDesc =>
      'Action once the game starts; tray mode restores when the game exits';

  @override
  String get launcherSettingNoAction => 'Do nothing';

  @override
  String get launcherSettingMenuFollowTitle => 'Follow-Move Menus';

  @override
  String get launcherSettingMenuFollowDesc =>
      'Smoothly slides open menus when switching sibling triggers';

  @override
  String get launcherSettingRendererTitle => 'Render Backend';

  @override
  String get launcherSettingRendererDesc =>
      'Skia is smoother on large desktop windows; restart required';

  @override
  String get launcherSettingRendererSkia => 'Skia (Default)';

  @override
  String get launcherSettingRendererImpeller => 'Impeller (Experimental)';

  @override
  String launcherSettingRendererSwitched(String label) {
    return 'Switched to $label; restart to apply';
  }

  @override
  String get launcherSettingShortcutTitle => 'Shortcut Launch';

  @override
  String get launcherSettingShortcutSubtitle =>
      'Where to go after exiting a shortcut-launched game';

  @override
  String get launcherSettingShortcutExitTitle => 'After Game Exits';

  @override
  String get launcherSettingShortcutExitDescAndroid =>
      'Destination when exiting a game launched via shortcut';

  @override
  String get launcherSettingShortcutExitDescDesktop =>
      'Destination after exit (waits for cloud upload before quitting)';

  @override
  String get launcherSettingShortcutExitHome => 'Return to home screen';

  @override
  String get launcherSettingShortcutExitQuit => 'Quit directly';

  @override
  String get launcherSettingShortcutReturnApp => 'Return to launcher';

  @override
  String get launcherSettingShortcutBringApp => 'Show launcher';

  @override
  String get launcherSettingShortcutCloudSyncTitle => 'Quick-Launch Cloud Sync';

  @override
  String get launcherSettingShortcutCloudSyncDesc =>
      'Wait for cloud sync before launch and auto-upload on exit';

  @override
  String get launcherSettingSpecialThemeTitle => 'Special Themes';

  @override
  String get launcherSettingSpecialThemeDesc =>
      'Placeholder for upcoming themes';

  @override
  String get launcherSettingDisplayTitle => 'Display';

  @override
  String get launcherSettingDisplaySubtitle =>
      'Refresh rate, system bars, and orientation';

  @override
  String get launcherSettingRefreshRateTitle => 'Refresh Rate';

  @override
  String get launcherSettingRefreshRateLoading =>
      'Reading supported display modes...';

  @override
  String get launcherSettingRefreshRateDesc =>
      'System-supported display modes applied directly';

  @override
  String get launcherSettingFullscreenTitle => 'Fullscreen (Hide Bars)';

  @override
  String get launcherSettingFullscreenDesc =>
      'Hide status and navigation bars in the launcher';

  @override
  String get launcherSettingLandscapeTitle => 'Lock Landscape';

  @override
  String get launcherSettingLandscapeDesc =>
      'Locks launcher and game to landscape; off follows system rotation';

  @override
  String get launcherSettingBackgroundTitle => 'Background';

  @override
  String get launcherSettingBackgroundSubtitle =>
      'Background image presets and custom wallpaper';

  @override
  String get launcherSettingLayoutTitle => 'Layout';

  @override
  String get launcherSettingLayoutSubtitle =>
      'UI visibility and home widget layout';

  @override
  String get launchSettingSearchingJava => 'Searching for Java...';

  @override
  String get launchSettingSearchJavaTitle => 'Java Search';

  @override
  String get launchSettingSearchJavaEmpty =>
      'No usable Java found; add one manually';

  @override
  String launchSettingSearchJavaFound(int count) {
    return 'Found $count Java runtime(s)';
  }

  @override
  String get launchSettingAddJavaFailTitle => 'Add Failed';

  @override
  String get launchSettingAddJavaNotJava =>
      'Selected file is not a valid Java executable';

  @override
  String launchSettingAddJavaSuccess(String version) {
    return 'Added Java $version';
  }

  @override
  String get launchSettingOptionsTitle => 'Launch Options';

  @override
  String get launchSettingOptionsSubtitle =>
      'Default isolation, window size, and Java runtime';

  @override
  String get launchSettingIsolationTitle => 'Default Data Isolation';

  @override
  String get launchSettingIsolationDesc =>
      'Applied to newly downloaded or imported games; empty means shared';

  @override
  String get launchSettingIsolationNone => 'None';

  @override
  String get launchSettingEditionBe => 'Bleeding Edge';

  @override
  String get launchSettingEditionRelease => 'Release';

  @override
  String get launchSettingWindowDefault => 'Default';

  @override
  String get launchSettingWindowMaximized => 'Maximized';

  @override
  String get launchSettingWindowFullscreen => 'Fullscreen';

  @override
  String get launchSettingWindowCustom => 'Custom';

  @override
  String get launchSettingWindowSizeTitle => 'Game Window Size';

  @override
  String get launchSettingWindowSizeDesc =>
      'Initial window layout; choose Custom to set exact dimensions';

  @override
  String get launchSettingCustomWindowTitle => 'Custom Window Size';

  @override
  String get launchSettingCustomWindowDesc =>
      'Width × Height (px), minimum 320 × 160';

  @override
  String get launchSettingWidthHint => 'Width';

  @override
  String get launchSettingHeightHint => 'Height';

  @override
  String get launchSettingJavaTitle => 'Game Java';

  @override
  String get launchSettingJavaDesc =>
      'Global Java runtime; can be overridden per version';

  @override
  String get launchSettingJavaAuto => 'Auto-select best Java';

  @override
  String get launchSettingJavaUnknown => 'Unknown version';

  @override
  String get launchSettingJavaDownload => 'Download Java';

  @override
  String get launchSettingJavaAddManual => 'Add Manually';

  @override
  String get launchSettingJavaAutoSearch => 'Auto Search';

  @override
  String get launchSettingMemoryTitle => 'Game Memory';

  @override
  String get launchSettingMemorySubtitle =>
      'Auto-allocates from free RAM and mod size, or set a manual cap';

  @override
  String get launchSettingMemoryAutoTitle => 'Auto Memory Allocation';

  @override
  String get launchSettingMemoryAutoDesc =>
      'Estimates an optimal heap limit from free RAM and enabled mods';

  @override
  String get launchSettingMemoryLimitTitle => 'Memory Limit';

  @override
  String launchSettingMemoryExceedWarning(String freeGb) {
    return 'Only $freeGb GB RAM free; allocation exceeds available memory';
  }

  @override
  String get launchSettingGpuTitle => 'Prefer Dedicated GPU';

  @override
  String get launchSettingGpuDesc =>
      'Ask the OS to run the game on the discrete GPU';

  @override
  String get launchSettingSteamTitle => 'Auto-Launch Steam';

  @override
  String get launchSettingSteamDesc =>
      'Start Steam before launching so the game can access Steam API';

  @override
  String get launchSettingMultiInstanceTitle => 'Multiple Instances';

  @override
  String get launchSettingMultiInstanceDesc =>
      'Allow running multiple versions with separate data directories';

  @override
  String get launchSettingJvmArgsTitle => 'JVM Arguments';

  @override
  String get launchSettingJvmArgsDesc =>
      'Extra flags passed to the JVM; leave blank for defaults';

  @override
  String get launchSettingJvmArgsHint => 'Leave blank for defaults';

  @override
  String get launchSettingAdvancedTitle => 'Advanced';

  @override
  String get launchSettingAdvancedSubtitle =>
      'GPU, Steam wake-up, and JVM flags';

  @override
  String get launchSettingMobileRuntimeTitle => 'Mobile Runtime';

  @override
  String get launchSettingMobileRuntimeChecking => 'Checking...';

  @override
  String launchSettingMobileRuntimeReady(String size) {
    return 'Ready · $size';
  }

  @override
  String get launchSettingMobileRuntimeIncomplete =>
      'Incomplete — tap to install';

  @override
  String get launchSettingPerVersionTitle => 'Per-Version Settings';

  @override
  String get launchSettingPerVersionSubtitle =>
      'Global defaults; individual versions can override them';

  @override
  String get launchSettingOpenVersionSettingTitle => 'Open Version Settings';

  @override
  String get launchSettingOpenVersionSettingDesc =>
      'Configure launch flags, memory, mods, and cloud saves per version';

  @override
  String get gameSettingOverrideTitle => 'Override In-Game Settings';

  @override
  String get gameSettingOverrideDesc =>
      'Write these settings into the game on launch; off keeps game defaults';

  @override
  String get gameSettingTargetVersionTitle => 'Target Version';

  @override
  String get gameSettingTargetVersionDesc =>
      'Saved per version; defaults to the currently selected version';

  @override
  String get gameSettingFollowSelected => 'Follow selected version';

  @override
  String get gameSettingSectionVersion => 'Version';

  @override
  String get gameSettingSectionOverride => 'Override';

  @override
  String get gameSettingSectionVersionSub =>
      'Keybinds write directly to this version\'s settings.bin';

  @override
  String get gameSettingSectionOverrideSub =>
      'Managed by the launcher and saved per version';

  @override
  String get gameSettingKeybindTitle => 'Keybinds';

  @override
  String get gameSettingKeybindSubtitle =>
      'Writes directly to settings.bin; takes effect on next launch';

  @override
  String get gameSettingKeybindUnsupported =>
      'Keybind editing is not supported for this version';

  @override
  String get gameSettingCategoryEmptySub =>
      'No configurable items in this category';

  @override
  String get gameSettingCategoryEmptyBody =>
      'Try another category or select a supported game version';

  @override
  String gameSettingCategoryCountSub(int count) {
    return '$count settings; applied on next game launch';
  }

  @override
  String get gameSettingGameDefault => 'Game Default';

  @override
  String get gameSettingKeepGame => 'Keep';

  @override
  String get gameSettingDoOverride => 'Override';

  @override
  String get keybindSaveFailedTitle => 'Failed to Save Keybind';

  @override
  String get keybindSaveFailedContent =>
      'Could not write settings.bin; keybinds unchanged';

  @override
  String get keybindCaptureHint =>
      'Press any key, mouse button, or scroll; click Cancel below to abort';

  @override
  String get keybindAxisPositive => '+';

  @override
  String get keybindAxisNegative => '-';

  @override
  String keybindCodeFallback(int code) {
    return 'Key $code';
  }

  @override
  String get keybindMobileNotice => 'Most keybinds are unavailable on mobile';

  @override
  String get keybindNewFileNotice =>
      'settings.bin not found yet; editing creates a new file';

  @override
  String get keybindUnreadableError =>
      'Cannot read settings.bin; keybind editing disabled';

  @override
  String get keybindResetAll => 'Reset All';

  @override
  String keybindResetAllHint(int count) {
    return 'Reset all $count keybinds to game defaults in settings.bin';
  }

  @override
  String get keybindResetAllConfirm => 'Confirm Reset';

  @override
  String get keybindResetSingleHint => 'Reset to default';

  @override
  String get keyCaptureInvalidKey => 'This key cannot be bound; try another';

  @override
  String get keyCaptureTitle => 'Rebind Key';

  @override
  String get keyCapturePrompt => 'Press any key';

  @override
  String get keyCaptureDefaultHint => 'Keyboard, mouse button, or scroll wheel';

  @override
  String get downloadSettingNodesFetched =>
      'Community mirrors fetched and checked';

  @override
  String get downloadSettingInvalidNode => 'Enter a valid mirror URL prefix';

  @override
  String get downloadSettingDuplicateNode => 'This mirror already exists';

  @override
  String downloadSettingNodeAdded(String node) {
    return 'Added mirror: $node';
  }

  @override
  String get downloadSettingTesting => 'Testing...';

  @override
  String get downloadSettingUnavailable => 'Unavailable';

  @override
  String get downloadSettingTapToTest => 'Test';

  @override
  String get downloadSettingUnlimited => 'Unlimited';

  @override
  String get downloadSettingSectionTitle => 'Downloads';

  @override
  String get downloadSettingSectionSubtitle =>
      'Speed limit, threads, and game download source';

  @override
  String get downloadSettingSpeedLimitTitle => 'Speed Limit';

  @override
  String get downloadSettingThreadsTitle => 'Download Threads';

  @override
  String downloadSettingThreadsValue(int count) {
    return '$count threads';
  }

  @override
  String get downloadSettingGameSourceTitle => 'Game Download Source';

  @override
  String get downloadSettingGameSourceDesc =>
      'CN mirror supports chunking & SHA-256; \'Only\' modes filter the version list';

  @override
  String get downloadSettingSourceCnFirst => 'CN Mirror First';

  @override
  String get downloadSettingSourceOfficialFirst => 'Official First';

  @override
  String get downloadSettingSourceCnOnly => 'CN Mirror Only';

  @override
  String get downloadSettingSourceOfficialOnly => 'Official Only';

  @override
  String get downloadSettingGithubTokenTitle => 'GitHub Access Token';

  @override
  String get downloadSettingGithubTokenDesc =>
      'Optional; raises GitHub API rate limits';

  @override
  String get downloadSettingGithubTokenHint =>
      'Leave blank for anonymous requests';

  @override
  String get downloadSettingProxySectionTitle => 'HTTP Proxy';

  @override
  String get downloadSettingProxySectionSubtitle =>
      'Proxy used for downloads and GitHub API';

  @override
  String get downloadSettingProxyModeTitle => 'Proxy Mode';

  @override
  String get downloadSettingProxyModeDesc =>
      'Set host and port for Custom; blank falls back to system';

  @override
  String get downloadSettingProxySystem => 'System';

  @override
  String get downloadSettingProxyCustom => 'Custom';

  @override
  String get downloadSettingProxyOff => 'Off';

  @override
  String get downloadSettingProxyHostTitle => 'Proxy Host';

  @override
  String get downloadSettingProxyHostDesc => 'Hostname or IP address';

  @override
  String get downloadSettingProxyPortTitle => 'Port';

  @override
  String get downloadSettingProxyPortDesc => 'Proxy port number';

  @override
  String get downloadSettingProxyUserTitle => 'Username';

  @override
  String get downloadSettingProxyUserDesc =>
      'Optional proxy authentication username';

  @override
  String get downloadSettingProxyPassTitle => 'Password';

  @override
  String get downloadSettingProxyPassDesc =>
      'Optional proxy authentication password';

  @override
  String get downloadSettingMirrorSectionTitle => 'GitHub Mirror Acceleration';

  @override
  String get downloadSettingMirrorSectionSubtitle =>
      'Routing policy for GitHub requests';

  @override
  String get downloadSettingMirrorEnableTitle => 'Enable Mirrors';

  @override
  String get downloadSettingMirrorEnableDesc =>
      'When off, all GitHub requests connect directly';

  @override
  String get downloadSettingMirrorStrategyTitle => 'Mirror Strategy';

  @override
  String get downloadSettingMirrorStrategyDesc =>
      'Mirror First tries mirrors and falls back to GitHub';

  @override
  String get downloadSettingMirrorFirst => 'Mirror First';

  @override
  String downloadSettingNodeStats(int preset, int custom) {
    return '$preset preset mirrors, $custom custom';
  }

  @override
  String get downloadSettingFetching => 'Fetching...';

  @override
  String get downloadSettingFetchNodes => 'Fetch Mirrors';

  @override
  String get downloadSettingTestAll => 'Test All';

  @override
  String get downloadSettingNodePrefixLabel => 'Mirror URL prefix';

  @override
  String get downloadSettingAddCustomNode => 'Add Custom';

  @override
  String get downloadSettingNoNodesTitle => 'No mirrors yet';

  @override
  String get downloadSettingNoNodesMessage =>
      'Click Fetch Mirrors or add a custom mirror';

  @override
  String get downloadSettingRemoveNodeHint => 'Remove mirror';

  @override
  String get aboutSectionTitle => 'About Launcher';

  @override
  String get aboutSectionSubtitle => 'Version and authors';

  @override
  String aboutVersionLine(String version, String build) {
    return 'Version $version (Build $build)';
  }

  @override
  String get aboutAuthorLauncher => 'Copper Launcher Developer';

  @override
  String get aboutAuthorLoader => 'Copper Loader Developer';

  @override
  String get aboutCheckUpdate => 'Check Updates';

  @override
  String get aboutRepository => 'Repository';

  @override
  String get aboutViewLicenses => 'Open Source Licenses';

  @override
  String get aboutCreditsTitle => 'Credits';

  @override
  String get aboutCreditsSubtitle => 'Third-party projects and services';

  @override
  String get aboutCreditGame => 'Base Game';

  @override
  String get aboutCreditMaps => 'Community Maps';

  @override
  String get aboutCreditMirrorsTitle => 'GitHub Mirror Providers';

  @override
  String get aboutCreditMirrorsSub => 'Download acceleration';

  @override
  String get aboutCreditMdtbbsTitle => 'MDTBBS Community';

  @override
  String get aboutCreditMdtbbsSub => 'CN download mirror';

  @override
  String get aboutSponsorsTitle => 'Sponsors';

  @override
  String get aboutSponsorsEmpty => 'No sponsors listed yet';

  @override
  String get aboutJoinUsTitle => 'Join Us';

  @override
  String get aboutLicenseTitle => 'License';

  @override
  String get aboutLicenseSubtitle => 'Open source license';

  @override
  String get aboutLicenseMit => 'Open-sourced under the MIT License';

  @override
  String get helpTitle => 'Help';

  @override
  String get licenseUnattributed => '(Unattributed)';

  @override
  String get licenseLoading => 'Loading open source licenses...';

  @override
  String get licenseThisProjectTitle => 'This Project';

  @override
  String get licenseThisProjectSub => 'Copper Launcher open source license';

  @override
  String get licenseThisProjectMit => 'Copper Launcher is licensed under MIT';

  @override
  String get licenseViewFile => 'View LICENSE';

  @override
  String get licenseThirdPartyTitle => 'Third-Party Licenses';

  @override
  String licensePackageCount(int count) {
    return '$count packages';
  }

  @override
  String get licenseMergeNotice =>
      'Expand an item to read license text; identical licenses are grouped';

  @override
  String get licenseEmptyTitle => 'No licenses found';

  @override
  String get licenseEmptyMessage =>
      'No license texts were registered in this build';

  @override
  String licenseEntryCount(int count) {
    return '$count licenses';
  }

  @override
  String get commonDone => 'Done';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonDownload => 'Download';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonLater => 'Later';

  @override
  String get commonCustom => 'Custom';

  @override
  String get commonCurrent => 'Current';

  @override
  String get commonLatest => 'Latest';

  @override
  String get commonOpenFolder => 'Open Folder';

  @override
  String get commonClearFilters => 'Clear Filters';

  @override
  String get homeBoardRecentPlay => 'Recent Play';

  @override
  String get homeBoardOnlineStatus => 'Online Status';

  @override
  String get homeBoardQuickSwitch => 'Quick Switch';

  @override
  String get homeBoardInstanceDigest => 'Instance Info';

  @override
  String get homeBoardCloudSync => 'Cloud Saves';

  @override
  String get homeBoardUnitMinutes => 'min';

  @override
  String get homeBoardUnitHours => 'hr';

  @override
  String get homeBoardJustNow => 'Just now';

  @override
  String homeBoardMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String homeBoardHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String homeBoardDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String get homeBoardEditHint => 'Edit Board · Drag to reorder / resize';

  @override
  String get homeBoardAddCard => 'Add Card';

  @override
  String get homeBoardEmptyMessage =>
      'No board cards enabled. Click Add Card above to add one.';

  @override
  String get homeBoardSwitchNarrowHint => 'Switch to compact (1×1)';

  @override
  String get homeBoardSwitchWideHint => 'Switch to wide (2×1)';

  @override
  String get homeBoardRemoveCardHint => 'Remove card';

  @override
  String get homeBoardNoPlayRecord => 'Launch a game to start tracking';

  @override
  String get homeBoardTotalLabel => 'Total';

  @override
  String get homeBoardPreviewChip => 'Preview';

  @override
  String get homeBoardOnlinePending => 'Online status coming soon';

  @override
  String get homeBoardOnlineFooter => 'Will show online friends & active rooms';

  @override
  String homeBoardVersionCount(int count) {
    return '$count versions';
  }

  @override
  String get homeBoardSelectOrDownload => 'Select or download a game version';

  @override
  String get homeBoardNoVersionSelected => 'No version selected';

  @override
  String get homeBoardSteamInstance => 'Steam Instance';

  @override
  String get homeBoardIsolatedDir => 'Isolated Data Dir';

  @override
  String get homeBoardSharedDir => 'Shared Default Dir';

  @override
  String get homeBoardCloudPending => 'Cloud sync summary coming soon';

  @override
  String get homeBoardCloudFooter => 'Will show latest sync & backup status';

  @override
  String get homeGuideInstallTitle => 'Install Your First Version';

  @override
  String get homeGuideInstallSub => 'Download or import Mindustry in Versions';

  @override
  String get homeGuideCloudTitle => 'Sign In for Cloud Saves';

  @override
  String get homeGuideCloudSub => 'Sync saves and settings across devices';

  @override
  String get homeGuideBoardTitle => 'Customize Home Board';

  @override
  String get homeGuideBoardSub => 'Drag cards to reorder or toggle card width';

  @override
  String get homeGuideTitle => 'Quick Start';

  @override
  String get homeGuideCollapseAll => 'Dismiss All';

  @override
  String homeGuideTitleProgress(int current, int total) {
    return 'Quick Start ($current/$total)';
  }

  @override
  String get homeGuideNextHint => 'Next tip';

  @override
  String get homeGuideDismissHint => 'Dismiss all tips';

  @override
  String get versionSelectFolderList => 'Folders';

  @override
  String get versionSelectCategoryList => 'Categories';

  @override
  String get versionSelectAddFolder => 'Add Folder';

  @override
  String get versionSelectAddCategory => 'New Category';

  @override
  String get versionSelectImportLocal => 'Import Local';

  @override
  String get versionSelectScanSteam => 'Scan Steam';

  @override
  String versionSelectFolderTooltip(String tag, int count, int liked) {
    return 'Folder $tag: $count versions, $liked starred — click to switch';
  }

  @override
  String versionSelectLikedCount(int count) {
    return '$count starred';
  }

  @override
  String get versionSelectRefreshFolder => 'Refresh folder';

  @override
  String get versionSelectFolderActions => 'Folder actions';

  @override
  String get versionSelectRenameFolder => 'Rename Folder';

  @override
  String get versionSelectDeleteFolder => 'Delete Folder';

  @override
  String get versionSelectFilterVanilla => 'Vanilla';

  @override
  String get versionSelectFilterCopper => 'Copper';

  @override
  String get versionSelectFilterBeta => 'BE';

  @override
  String get versionSelectSearchHint =>
      'Search version name, build, or path...';

  @override
  String versionSelectStarredOnlyHint(int count) {
    return 'Starred only ($count)';
  }

  @override
  String versionSelectStarredChip(int count) {
    return 'Starred $count';
  }

  @override
  String get versionSelectNeverLaunched => 'Never launched';

  @override
  String get versionSelectUnstarHint => 'Unstar';

  @override
  String get versionSelectStarHint => 'Star version';

  @override
  String get versionSelectLoadingList => 'Loading versions...';

  @override
  String versionSelectEmptySearchTitle(String query) {
    return 'No versions matching \"$query\"';
  }

  @override
  String get versionSelectEmptyStarredTitle => 'No starred versions yet';

  @override
  String get versionSelectEmptyCategoryTitle => 'No versions in this category';

  @override
  String get versionSelectEmptySearchMsg =>
      'Try another keyword or clear filters';

  @override
  String get versionSelectEmptyStarredMsg =>
      'Click the star on any version card to favorite it';

  @override
  String get versionSelectEmptyCategoryMsg =>
      'Import a local game or add an existing game folder';

  @override
  String get mindustryDlCategories => 'Categories';

  @override
  String get mindustryDlRefreshList => 'Refresh version list';

  @override
  String mindustryDlAllTooltip(int count) {
    return 'All versions ($count)';
  }

  @override
  String get mindustryDlByBuild => 'Download by Build';

  @override
  String get mindustryDlHeroTitle => 'Mindustry Game';

  @override
  String get mindustryDlHeroSubtitle =>
      'Pick a version to download; set name and loader when installing';

  @override
  String get mindustryDlLatestTitle => 'Latest Releases';

  @override
  String get mindustryDlLatestSub =>
      'One-click download for latest Release and BE';

  @override
  String get mindustryDlLatestRelease => 'Latest Release';

  @override
  String get mindustryDlLatestBe => 'Latest BE';

  @override
  String mindustryDlAllCount(int count) {
    return 'All ($count)';
  }

  @override
  String get mindustryDlSearchHint => 'Search version name or build...';

  @override
  String get mindustryDlErrorTitle => 'Failed to Load Versions';

  @override
  String get mindustryDlErrorMsg =>
      'Network error — check your connection and retry';

  @override
  String get mindustryDlEmptyCategoryMsg =>
      'Try another category or refresh the list';

  @override
  String get mindustryDlBadgeBe => 'BE';

  @override
  String mindustryDlReleasedOn(String date) {
    return 'Released $date';
  }

  @override
  String get mindustryDlDownloadThis => 'Download';

  @override
  String get mindustryDlCopyVersion => 'Copy Version';

  @override
  String get mindustryDlNoAsset => 'No game jar in this release';

  @override
  String get mindustryDlNoSource => 'No download source available';

  @override
  String get mindustryDlSourceCn => 'CN Mirror';

  @override
  String get mindustryDlSourceOfficial => 'Official';

  @override
  String get mindustryDlNameExists => 'Name already exists';

  @override
  String get mindustryDlGameName => 'Instance Name';

  @override
  String get mindustryDlLoaderMode => 'Loader';

  @override
  String get mindustryDlVanillaJar => 'Vanilla Jar';

  @override
  String mindustryDlSourceLabel(String source) {
    return 'Source: $source';
  }

  @override
  String get mindustryDlStart => 'Download';

  @override
  String get mindustryDlEnterBuild => 'Enter a build number';

  @override
  String mindustryDlBuildNotFound(String build) {
    return 'Build $build not found';
  }

  @override
  String mindustryDlFetchFailed(String reason) {
    return 'Fetch failed: $reason';
  }

  @override
  String get mindustryDlBuildLabel => 'Build Number';

  @override
  String get mindustryDlBuildHint => 'MindustryBuilds release tag, e.g. 27793';

  @override
  String get mindustryDlQuerying => 'Querying...';

  @override
  String get mindustryDlQueryVersion => 'Look Up';

  @override
  String updateDialogCurrentVersion(String version, String build) {
    return 'Current: $version (Build $build)';
  }

  @override
  String get updateDialogChecking => 'Checking for updates...';

  @override
  String get updateDialogCheckFailed =>
      'Check failed — verify your connection and retry';

  @override
  String get updateDialogUpToDate => 'You\'re up to date';

  @override
  String get updateDialogConfirmTitle => 'Update Now?';

  @override
  String updateDialogConfirmInstaller(String name) {
    return 'Downloads and runs installer ($name). The launcher will close during setup.\n\nDo not force-quit while updating.';
  }

  @override
  String updateDialogConfirmPackage(String name) {
    return 'Downloads update package ($name). The launcher will restart and apply automatically; your data stays intact.\n\nDo not force-quit while updating.';
  }

  @override
  String get updateDialogNow => 'Update Now';

  @override
  String get updateDialogOpenPage => 'Download Page';

  @override
  String get updateDialogDownloadInstall => 'Download & Install';

  @override
  String get updateDialogDownloadPkg => 'Download Update';

  @override
  String get gameLogDialogTitle => 'Log File';

  @override
  String get gameLogCrashTitle => 'Crash Logs';

  @override
  String gameLogReadNotFound(String name) {
    return 'Failed to read crash log: file not found ($name)';
  }

  @override
  String gameLogReadFailed(String error) {
    return 'Failed to read crash log: $error';
  }

  @override
  String get gameLogCopied => 'Crash log copied';

  @override
  String get gameLogNoCrashLogs => 'No crash logs';

  @override
  String get gameLogEmptyFile => '(Empty file)';

  @override
  String get javaMissingTitle => 'Java Required';

  @override
  String javaMissingBody(String version) {
    return 'No usable Java runtime found on this device.\nDownload one now (Java $version recommended; added automatically), or add an existing Java in Settings → Launch.';
  }

  @override
  String get variantCopySuffix => 'Copy';

  @override
  String get variantDialogTitle => 'New Variant';

  @override
  String variantSharedJarNotice(String tag) {
    return 'Shares game jar with [$tag]; save isolation is enabled by default';
  }

  @override
  String get variantNewTagLabel => 'New Variant Name';

  @override
  String get variantInheritData => 'Data to Inherit';
}
