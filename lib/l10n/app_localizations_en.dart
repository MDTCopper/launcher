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
  String get routeMobileRuntime => 'Backend Components & Versions';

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
  String get settingLanguageSystem => 'Follow System';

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
  String get settingColorSystem => 'System Palette';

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
      'Keep the launcher locked to landscape; off follows system rotation without affecting in-game orientation';

  @override
  String get resourceTabMods => 'Mods';

  @override
  String get resourceTabPackages => 'Modpacks';

  @override
  String get resourceTabBlueprints => 'Schematics';

  @override
  String get resourceTabMaps => 'Maps';

  @override
  String get resourceTabModsSub =>
      'Browse community mods and multi-source indexes';

  @override
  String get resourceTabPackagesSub => 'Discover curated modpacks and presets';

  @override
  String get resourceTabBlueprintsSub => 'Find and import factory schematics';

  @override
  String get resourceTabMapsSub => 'Explore community maps and custom worlds';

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
  String get launcherSettingFullscreenTitle => 'Hide Status Bar in Landscape';

  @override
  String get launcherSettingFullscreenDesc =>
      'Hide status and navigation bars in landscape; locked in portrait';

  @override
  String get launcherSettingLandscapeTitle => 'Lock Landscape';

  @override
  String get launcherSettingLandscapeDesc =>
      'Locks launcher to landscape only; off follows system rotation';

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
  String get launchSettingWindowMaximized => 'Max';

  @override
  String get launchSettingWindowFullscreen => 'Full';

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
    return 'Ready ($size)';
  }

  @override
  String get launchSettingMobileRuntimeIncomplete =>
      'Incomplete — tap to install';

  @override
  String get launchSettingMobileRuntimeCardSub =>
      'Manage ART / JVM backends, loaders, and native libs';

  @override
  String get mrJvmArgsCardSubtitle => 'Extra flags passed to the built-in JVM';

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
      'When off, each version keeps its own settings; when on, overridden items below apply on launch';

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
      'When enabled, overridden items below are applied to every launched version';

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
  String get gameSettingPreviewVersionTitle => 'Reference Version';

  @override
  String get gameSettingPreviewVersionDesc =>
      'Reads current settings from this version for reference and import; overrides apply to all versions';

  @override
  String gameSettingImportFromVersion(String version) {
    return 'Import from $version';
  }

  @override
  String gameSettingClearAllOverrides(int count) {
    return 'Reset All ($count)';
  }

  @override
  String gameSettingImportedToast(String version, int count) {
    return 'Imported $count settings from $version';
  }

  @override
  String gameSettingImportEmptyToast(String version) {
    return 'No importable custom settings found in $version';
  }

  @override
  String gameSettingClearedToast(int count) {
    return 'Reset $count overrides back to game defaults';
  }

  @override
  String get gameSettingOverrideOffNotice =>
      'Override is off — values below are read-only previews. Turn it on to edit and apply on launch';

  @override
  String gameSettingOverrideOffSavedNotice(int count) {
    return '$count overrides are saved but inactive while override is off';
  }

  @override
  String get gameSettingEnableNow => 'Enable Now';

  @override
  String get gameSettingSearchHint => 'Search settings by name or description…';

  @override
  String get gameSettingOnlyOverridden => 'Modified only';

  @override
  String gameSettingOnlyOverriddenCount(int count) {
    return 'Modified only ($count)';
  }

  @override
  String get gameSettingOverriddenSectionTitle => 'Modified Settings';

  @override
  String get gameSettingFilteredSectionTitle => 'Search Results';

  @override
  String gameSettingFilteredCountSub(int count) {
    return '$count matching settings across all categories';
  }

  @override
  String get gameSettingNoOverridesTitle => 'No modified settings yet';

  @override
  String get gameSettingNoOverridesDesc =>
      'Enable override above to edit any setting, or import from the current version';

  @override
  String get gameSettingNoMatchTitle => 'No matching settings';

  @override
  String get gameSettingNoMatchDesc =>
      'Try a different keyword or clear the filter to view all categories';

  @override
  String get gameSettingClearFilter => 'Clear Filter';

  @override
  String get gameSettingOverriddenBadge => 'Overridden';

  @override
  String get gameSettingResetToGame => 'Reset to follow game';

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
  String get aboutCreditMdtbbsSub =>
      'Chinese Mindustry player community and forum providing domestic download mirrors, mod/map sharing, and multiplayer help';

  @override
  String get aboutCreditAndroidBridgeTitle => 'mindustry-oxygen-core';

  @override
  String get aboutCreditAndroidBridgeSub =>
      'Primary reference repository for the Android runtime bridge (EmmmM9O/mindustry-oxygen-core)';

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
  String get aboutChannelRelease => 'Release';

  @override
  String get aboutChannelBeta => 'Beta';

  @override
  String get aboutChannelAlpha => 'Alpha';

  @override
  String get aboutUpdateChannelTitle => 'Update Channel';

  @override
  String get aboutUpdateChannelSubtitle =>
      'Choose which release channel to receive updates from';

  @override
  String get aboutUpdateChannelCurrentInstalled => 'Installed';

  @override
  String get aboutUpdateChannelReleaseDesc =>
      'Thoroughly tested stable builds with lower update frequency; recommended for everyday use';

  @override
  String get aboutUpdateChannelBetaDesc =>
      'Preview upcoming features and fixes with occasional minor issues; also receives Release updates';

  @override
  String get aboutUpdateChannelAlphaDesc =>
      'Earliest access to new features and experimental changes; updates frequently and may be unstable; receives all channels';

  @override
  String updateDialogChannelLine(String channel) {
    return 'Update channel: $channel';
  }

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
  String get commonDownloaded => 'Downloaded';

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
      'No board cards enabled. Use Add Card above to add one.';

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
  String get versionSelectImportAndroidLocal => 'Import Phone Saves';

  @override
  String get verSelAndroidNotInstalledTitle => 'Mindustry Not Installed';

  @override
  String get verSelAndroidNotInstalledMsg =>
      'No installed phone version of Mindustry (io.anuke.mindustry) was found on this device. If you already exported a save archive from the game, download a version first and import it in version settings.';

  @override
  String get verSelAndroidImportAuthTitle => 'Storage Permission Required';

  @override
  String get verSelAndroidImportAuthMsg =>
      'Could not read the phone Mindustry save directory directly. Grant storage access or pick the save folder manually next.';

  @override
  String get verSelAndroidImportAuthBtn => 'Authorize';

  @override
  String get verSelAndroidManualPickWarnTitle =>
      'Manual Folder Selection Not Recommended';

  @override
  String get verSelAndroidManualPickWarnMsg =>
      'Still unable to read the phone Mindustry save directory automatically. If you are not familiar with Android system folders, manual selection is not recommended.\n\nRecommended approach: open Mindustry on your phone, go to Settings → Game Data → Export Data to export a save archive, then import that archive in the launcher.\n\nIf you still want to pick manually, select Android/data/io.anuke.mindustry/files (which contains saves, maps, mods, etc.).';

  @override
  String get verSelAndroidManualPickContinueBtn => 'Pick Manually Anyway';

  @override
  String get verSelAndroidImportSourceTitle => 'Choose Save Import Method';

  @override
  String verSelAndroidImportSourceMsg(String packageName) {
    return 'Android Scoped Storage blocks direct access to other apps\' Android/data folders.\n\nRecommended: open Mindustry on your phone, go to Settings → Game Data → Export Data to export a .zip archive, then select that .zip file below (works on all Android versions).\n\nYou can also try \'Authorize Folder\' to jump directly to Android/data/$packageName/files via SAF (some Android 13/14+ devices still block it).';
  }

  @override
  String get verSelAndroidPickZipBtn => 'Pick Exported .zip';

  @override
  String get verSelAndroidPickSafBtn => 'Authorize Folder';

  @override
  String get verSelAndroidNotInstalledZipMsg =>
      'No installed phone version of Mindustry (io.anuke.mindustry) was found. If you already exported a save archive via Settings → Game Data → Export Data, you can select that .zip file directly.';

  @override
  String get verSelAndroidExtractingZip =>
      'Reading and extracting save archive...';

  @override
  String get verSelAndroidSafReadFailed =>
      'Could not read save data from the selected folder. If Android blocked Android/data access, use an exported .zip archive instead.';

  @override
  String get verSelAndroidZipReadFailed =>
      'Failed to extract the save archive. Make sure you selected a valid .zip exported by Mindustry.';

  @override
  String get verSelAndroidVersionPromptTitle => 'Enter Mindustry Version';

  @override
  String get verSelAndroidVersionPromptLabel =>
      'Could not detect the version automatically. Enter it (e.g. v146, v154.3).';

  @override
  String get verSelAndroidVersionInvalid =>
      'Enter a valid version such as v146 or 154.3';

  @override
  String verSelAndroidFetchingRelease(String version) {
    return 'Matching and downloading $version...';
  }

  @override
  String verSelAndroidReleaseNotFound(String version) {
    return 'Could not find an official release matching $version';
  }

  @override
  String get verSelAndroidDownloadFailed =>
      'Game jar download did not complete; import cancelled';

  @override
  String get verSelAndroidImportFailedTitle => 'Phone Save Import Failed';

  @override
  String verSelAndroidImportDoneTitle(String tag) {
    return 'Created [$tag] and imported phone saves';
  }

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
      'Select the star on any version card to favorite it';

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
  String get mindustryDlCreateNewVersion => 'Create New Version';

  @override
  String get mindustryDlReuseBodyNotice =>
      'This game version is already in your local library. A new instance will be created reusing the existing jar without re-downloading.';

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

  @override
  String get commonView => 'View';

  @override
  String get commonSelect => 'Select';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonAccept => 'Accept';

  @override
  String get commonDecline => 'Decline';

  @override
  String get commonIgnore => 'Ignore';

  @override
  String get commonRestore => 'Restore';

  @override
  String get commonGotIt => 'Got it';

  @override
  String get commonOpenSettings => 'Open Settings';

  @override
  String get commonFirstPage => 'First page';

  @override
  String get commonPrevPage => 'Previous page';

  @override
  String get commonNextPage => 'Next page';

  @override
  String get commonLastPage => 'Last page';

  @override
  String commonPageOf(int current, int total) {
    return 'Page $current / $total';
  }

  @override
  String commonUpdatedAgo(String time) {
    return 'Updated $time';
  }

  @override
  String get commonLoadMore => 'Load More';

  @override
  String get commonEndOfList => 'End of list';

  @override
  String get commonLoading => 'Loading...';

  @override
  String get modSortHeat => 'Trending';

  @override
  String get modSortExplore => 'Explore';

  @override
  String get modSortUpdated => 'Updated';

  @override
  String get modSortDownloads => 'Downloads';

  @override
  String get modSortStars => 'Stars';

  @override
  String get modSortNewest => 'Newest';

  @override
  String get modIndexEmptyError => 'Mod index is empty or invalid';

  @override
  String get modListHeroTitle => 'Mindustry Mods';

  @override
  String get modListSourceCompact =>
      'MDTCopper/mindustry-data-index · Public Index';

  @override
  String get modListSourceFull =>
      'MDTCopper/mindustry-data-index · Public Index · Click title for source';

  @override
  String modListStatsBar(int total, int visible, int page) {
    return '$total mods · Showing $visible · Page $page';
  }

  @override
  String get modListClickHint => 'Click a mod to view releases & download';

  @override
  String get modListRefreshHint => 'Refresh mod list';

  @override
  String get modListSourceMenuHeader =>
      'Source · MDTCopper/mindustry-data-index';

  @override
  String get modListAdjustMirror => 'Configure GitHub Mirrors in Settings';

  @override
  String get modListVersionHint => 'Game version';

  @override
  String get modListVersionAny => 'Any version';

  @override
  String modListVersionCurrent(String release) {
    return 'Current $release';
  }

  @override
  String get modListVersionV154 => 'v154+';

  @override
  String get modListVersionV147 => 'v147+';

  @override
  String get modListSearchCompact => 'Search mods...';

  @override
  String get modListSearchFull => 'Search mod name, author, or description...';

  @override
  String get modListSortHint => 'Sort by';

  @override
  String get modListOrderDescHint => 'Descending — click for ascending';

  @override
  String get modListOrderAscHint => 'Ascending — click for descending';

  @override
  String get modListOrderDesc => 'Descending';

  @override
  String get modListOrderAsc => 'Ascending';

  @override
  String get modListSearchBtnHint => 'Search mods';

  @override
  String get modListAllTypes => 'All Types';

  @override
  String get modListMirrorNotice =>
      'If GitHub is slow or blocked, adjust GitHub mirror policy in Settings';

  @override
  String get modListCachedFallback =>
      'Refresh failed — showing cached mod list';

  @override
  String get modListEmptyTitle => 'No Mods Found';

  @override
  String get modListEmptyMsg =>
      'Try another keyword or adjust version / type filters';

  @override
  String get modListFetchFailedTitle => 'Failed to Load Mods';

  @override
  String get modListFetchFailedMsg =>
      'Check your network or proxy and retry, or configure GitHub mirrors in Settings';

  @override
  String get modListSectionTitle => 'Mods';

  @override
  String modListSectionStats(int total) {
    return '$total total';
  }

  @override
  String get modDlMissingTitle => 'Missing Mod Info';

  @override
  String get modDlMissingMsg => 'Please open this page from the Mod list';

  @override
  String get modDlTagScripts => 'Scripts';

  @override
  String get modDlNoVersion => 'No release';

  @override
  String modDlLatestTag(String tag) {
    return 'Latest $tag';
  }

  @override
  String get modDlDownloadSource => 'Download Source';

  @override
  String get modDlDownloadLatest => 'Download Latest';

  @override
  String get modDlDetails => 'Details';

  @override
  String get modDlLinksHeader => 'Mod Links';

  @override
  String get modDlRepoLink => 'Repository';

  @override
  String get modDlAuthorLink => 'Author Profile';

  @override
  String get modDlGithubReleases => 'View Releases on GitHub';

  @override
  String get modDlIndexNotice =>
      'Release data is loaded from the public GitHub index; adjust mirror policy in Settings if needed';

  @override
  String get modDlFetchFailedTitle => 'Failed to Load Releases';

  @override
  String get modDlFetchFailedMsg =>
      'Could not fetch release metadata from the index. Check network/proxy and retry.';

  @override
  String get modDlNoReleaseTitle => 'No Available Releases';

  @override
  String get modDlNotIndexedTitle => 'No Indexed Release Data';

  @override
  String get modDlNotIndexedMsg =>
      'This mod\'s releases aren\'t indexed yet. Try again later or check GitHub.';

  @override
  String get modDlJavaNoJarMsg =>
      'Only archived entries found; Java mods require a compiled .jar to load.';

  @override
  String get modDlSourceFallbackMsg =>
      'You can download the repository source; in-development mods may not load cleanly.';

  @override
  String get modDlReleasesTitle => 'Releases';

  @override
  String get modDlReleasesHint => 'Click to pick file · Right-click for more';

  @override
  String modDlDownloadCount(int count) {
    return '$count';
  }

  @override
  String get modDlReleaseDetails => 'Release Notes';

  @override
  String get modDlMetaVersionRange => 'Game Version';

  @override
  String get modDlMetaTotalDownloads => 'Downloads';

  @override
  String get modDlMetaType => 'Type';

  @override
  String get modDlMetaLatest => 'Latest';

  @override
  String get modDlMetaNotIndexed => 'Not indexed';

  @override
  String get modDlMetaNoRelease => 'No releases';

  @override
  String get modDlMetaFetchErr => 'Fetch failed';

  @override
  String get modDlDescription => 'Description';

  @override
  String get modDlWarningTitle => 'Warning';

  @override
  String modDlSheetTitle(String name, String tag) {
    return 'Download: $name $tag';
  }

  @override
  String modDlSheetTitleSource(String name, String tag) {
    return 'Download Source: $name $tag';
  }

  @override
  String get modDlPickOtherPath => 'Choose Custom Path';

  @override
  String get modDlJavaSourceWarn =>
      'Note: Uncompiled Java source cannot be loaded directly';

  @override
  String get modDlNoAssetWarn =>
      'This release has no assets — try another release';

  @override
  String get modDlNoAssetAutoSource =>
      'No release assets attached; downloading source archive instead';

  @override
  String get modDlPickFileHint =>
      'Select a file to download (the largest is usually the mod)';

  @override
  String get modDlUnknownSize => 'Unknown size';

  @override
  String get modDlNoVersionSelected =>
      'No game version selected — pick a version or custom save path';

  @override
  String get modDlSavePath => 'Save Path';

  @override
  String get modDlTargetCurrentVersion =>
      'Will install to the currently selected version';

  @override
  String get modDlUnisolatedWarn =>
      'Current version is not isolated; saving to default directory';

  @override
  String get mapModeSurvival => 'Survival';

  @override
  String get mapModeSandbox => 'Sandbox';

  @override
  String get mapModeAttack => 'Attack';

  @override
  String get mapModeUnknown => 'Unknown';

  @override
  String get mapFetchFailedMsg =>
      'Failed to load maps — check network/proxy and retry';

  @override
  String get mapHeroTitle => 'mindustry.top Maps';

  @override
  String get mapSourceBadge => 'Community';

  @override
  String get mapSourceCompact => 'Community maps · Sorted by newest';

  @override
  String get mapSourceFull =>
      'Community maps · Sorted by newest · Click title for source';

  @override
  String mapStatsLine(int loaded, int visible) {
    return 'Loaded $loaded · Showing $visible';
  }

  @override
  String get mapStatsNoTarget => ' · No target version';

  @override
  String mapStatsTarget(String tag) {
    return ' · Target: $tag';
  }

  @override
  String get mapRefreshHint => 'Refresh maps';

  @override
  String get mapSourceMenuHeader => 'Source · mindustry.top Community Maps';

  @override
  String get mapClearAndRefresh => 'Clear Filters & Refresh';

  @override
  String get mapSearchCompact => 'Search maps...';

  @override
  String get mapSearchFull => 'Search map name or description...';

  @override
  String get mapAllVersions => 'All Versions';

  @override
  String get mapSearchBtnHint => 'Search maps';

  @override
  String get mapFetchFailedTitle => 'Failed to Load Maps';

  @override
  String get mapEmptyNoneTitle => 'No Maps Loaded';

  @override
  String get mapEmptyNoMatchTitle => 'No Matching Maps';

  @override
  String get mapEmptyNoneMsg => 'Click Refresh above to fetch community maps';

  @override
  String get mapEmptyNoMatchMsg =>
      'Try another keyword or clear mode / version filters';

  @override
  String get mapSectionTitle => 'Maps';

  @override
  String get mapViewDetails => 'Map details';

  @override
  String mapSectionStats(int loaded, int visible) {
    return 'Loaded $loaded, showing $visible';
  }

  @override
  String get mapSectionHint => 'Click for details · Download on the right';

  @override
  String get mapNoDescription => 'No description';

  @override
  String get mapDownloadToCurrent => 'Download to Current';

  @override
  String get mapPickVersionTitle => 'Select a Version First';

  @override
  String get mapPickVersionContent =>
      'Select a game version on Home first so the map knows where to install';

  @override
  String get mapUnsupportedTitle => 'Unsupported Version';

  @override
  String mapUnsupportedContent(String tag) {
    return '[$tag] is older than v126 and cannot use a custom data directory';
  }

  @override
  String get mapDetailFailed =>
      'Failed to load details — check network/proxy and retry';

  @override
  String get mapDetailLoading => 'Loading details...';

  @override
  String mapMetaAuthor(String author) {
    return 'Author: $author';
  }

  @override
  String mapMetaInternalName(String name) {
    return 'Internal name: $name';
  }

  @override
  String mapMetaBuild(String build) {
    return 'Saved build: $build';
  }

  @override
  String mapMetaSavedAt(String time) {
    return 'Saved at: $time';
  }

  @override
  String mapMetaWave(String wave) {
    return 'Wave: $wave';
  }

  @override
  String mapMetaMods(String mods) {
    return 'Required mods: $mods';
  }

  @override
  String get blueprintComingSoon => 'Schematics hub is coming soon';

  @override
  String get accountNameEmptyError => 'In-game name cannot be empty';

  @override
  String accountIdentitySaved(String name) {
    return 'Saved in-game identity: $name';
  }

  @override
  String get accountNameColorTitle => 'Name Color';

  @override
  String get accountBbsLoggedIn => 'Signed in to BBS';

  @override
  String get accountLoginFailedTitle => 'Sign-In Failed';

  @override
  String get accountLoginLinkCopied => 'Sign-in link copied';

  @override
  String get accountLogoutTitle => 'Sign Out of BBS?';

  @override
  String get accountLogoutMsg =>
      'Revokes this launcher\'s session and clears local account info. Cloud saves stay safe.';

  @override
  String get accountLogoutBtn => 'Sign Out';

  @override
  String get accountCommunityTitle => 'Community Account';

  @override
  String get accountNotSignedIn => 'Not signed in';

  @override
  String get accountSignedIn => 'Signed in';

  @override
  String get accountSigningIn => 'Signing in...';

  @override
  String get accountSignInBbs => 'Sign In to BBS';

  @override
  String get accountCommunityUnconfigured => 'Community not configured';

  @override
  String get accountOverrideOffSub => 'Off: uses in-game settings';

  @override
  String get accountOverrideOnBbsSub =>
      'Writes settings.bin on launch (defaults to BBS username)';

  @override
  String get accountOverrideOnSub => 'Writes settings.bin on launch';

  @override
  String get accountIdentityTitle => 'In-Game Identity';

  @override
  String get accountPlayerName => 'Player Name';

  @override
  String accountPlayerNameBbsHint(String name) {
    return 'Defaults to BBS username ($name)';
  }

  @override
  String get accountOverrideOnLaunch => 'Override on Launch';

  @override
  String get accountNoClientIdHint =>
      'This build has no BBS client_id; community features unavailable';

  @override
  String get accountLoginMethod => 'Sign-In Method';

  @override
  String get accountLoginBrowser => 'System Browser OAuth';

  @override
  String get accountLoginLink => 'Sign-In Link';

  @override
  String get accountPhoneLabel => 'Phone';

  @override
  String get accountVerified => 'Verified';

  @override
  String get accountUnverified => 'Unverified';

  @override
  String get accountProfileLabel => 'Profile';

  @override
  String get accountPhoneUnverifiedWarn =>
      'Cloud uploads require a verified phone number on BBS';

  @override
  String get accountCommunitySubIn =>
      'Used for Cloud Saves, Multiplayer, and Friends';

  @override
  String get accountCommunitySubOut =>
      'Sign in to sync Cloud Saves, play Online, and add Friends';

  @override
  String friendsUserFallback(String id) {
    return 'User $id';
  }

  @override
  String get friendsDeleteTitle => 'Remove Friend';

  @override
  String friendsDeleteMsg(String name) {
    return 'Remove $name from your friends list?';
  }

  @override
  String get friendsSearchHint => 'Search friends';

  @override
  String get friendsAddHint => 'Add friend';

  @override
  String get friendsTitle => 'Friends';

  @override
  String get friendsSignInTitle => 'Sign In to View Friends';

  @override
  String get friendsSignInMsg =>
      'Sign in to your community account to add friends and see who\'s online';

  @override
  String get friendsGoSignIn => 'Sign In';

  @override
  String get friendsRequestsTitle => 'Friend Requests';

  @override
  String friendsRequestsPending(int count) {
    return '$count pending';
  }

  @override
  String friendsOnlineSummary(int online, int total) {
    return '$online online / $total total';
  }

  @override
  String get friendsRefreshing => 'Refreshing...';

  @override
  String get friendsLoading => 'Loading friends...';

  @override
  String get friendsEmptyTitle => 'No Friends Yet';

  @override
  String get friendsEmptyNoMatch => 'No Matching Friends';

  @override
  String get friendsEmptyMsg =>
      'Tap Add Friend above to search by username or numeric ID';

  @override
  String get friendsEmptyNoMatchMsg => 'Try another keyword';

  @override
  String get friendsAddTip =>
      'Search by username, or enter a numeric user ID directly';

  @override
  String get friendsSomeone => 'A player';

  @override
  String friendsWantsToAdd(String name) {
    return '$name wants to add you as a friend';
  }

  @override
  String get friendsOnline => 'Online';

  @override
  String friendsPlaying(String activity) {
    return 'Playing $activity';
  }

  @override
  String get friendsOffline => 'Offline';

  @override
  String get friendsInRoom => 'In Room';

  @override
  String get friendsInvited => 'Invited';

  @override
  String friendsCooldown(int sec) {
    return 'Wait ${sec}s';
  }

  @override
  String get friendsInvite => 'Invite';

  @override
  String get friendsJoin => 'Join';

  @override
  String get friendsRequestJoin => 'Request';

  @override
  String get friendsCannotJoin => 'Closed';

  @override
  String get friendsAddDialogMsg =>
      'Search by username, or enter a numeric user ID directly';

  @override
  String get friendsEnterUsernameErr => 'Enter a username to search';

  @override
  String get friendsNotLoggedInErr => 'Not signed in or cannot reach server';

  @override
  String get friendsNoSearchResult =>
      'No users found (excludes yourself and existing friends)';

  @override
  String get friendsUsernameOrIdHint => 'Username / User ID';

  @override
  String get friendsSearching => 'Searching...';

  @override
  String friendsAddById(int id) {
    return 'Add user #$id by ID';
  }

  @override
  String get notifyTitle => 'Notifications';

  @override
  String notifyUnreadCount(int count) {
    return '$count unread';
  }

  @override
  String get notifyMarkAllRead => 'Mark All Read';

  @override
  String get notifyEmptyTitle => 'No Notifications';

  @override
  String get notifyEmptyMsg =>
      'Friend requests and multiplayer invites appear here';

  @override
  String get notifyUnreadBadge => 'Unread';

  @override
  String get notifyProcessing => 'Processing...';

  @override
  String get notifyAcceptInvite => 'Join Room';

  @override
  String get notifyNotLoggedIn => 'Not signed in';

  @override
  String get notifyFriendAccepted => 'Friend request accepted';

  @override
  String get notifyFriendDeclined => 'Friend request declined';

  @override
  String get notifyJoinFailed => 'Could not join room — see notice';

  @override
  String get notifyJoinedRoom => 'Joined room';

  @override
  String get notifyIgnoreFailed => 'Could not ignore invite — see notice';

  @override
  String get notifyIgnoredInvite => 'Invite ignored';

  @override
  String get notifyActionFailedTitle => 'Action Failed';

  @override
  String get loaderJarLabel => 'Copper Mod Loader';

  @override
  String get loaderPickerTitle => 'Select Copper Mod Loader';

  @override
  String get loaderPickLocal => 'Pick local .jar...';

  @override
  String get loaderCopyFailed => 'Could not copy loader into library';

  @override
  String get loaderRecommendedTag => '  ·  Recommended';

  @override
  String get loaderUnsupportedTag => '  ·  Incompatible with this version';

  @override
  String get loaderNoneVanilla => 'No Loader (Vanilla)';

  @override
  String get loaderDownloaded => ' (Installed)';

  @override
  String get loaderDownloadedCurrent => ' (Installed, Active)';

  @override
  String loaderDownloadTag(String tag) {
    return '$tag (Download)';
  }

  @override
  String loaderMinCompatDesc(String ver) {
    return 'Requires Mindustry v$ver+; cached loaders are reused automatically';
  }

  @override
  String loaderGameCompatDesc(String ver) {
    return 'Target version $ver; cached loaders are reused automatically';
  }

  @override
  String loaderNoCompatWarn(String ver) {
    return 'No loader marked compatible with $ver; launching may fail';
  }

  @override
  String get loaderSelectHint => 'Select a loader';

  @override
  String get loaderQueryingRemote => 'Fetching remote releases...';

  @override
  String get missingModsTitle => 'Some Mods Could Not Be Restored';

  @override
  String get cloudBackupTargetFallback => 'This version';

  @override
  String get cloudBackupTitle => 'Local Auto-Backups';

  @override
  String cloudBackupDesc(String target, int keep) {
    return 'Before cloud saves overwrite $target, a local copy is saved here (keeps last $keep). Restoring also saves a new backup first, so it\'s always reversible.';
  }

  @override
  String get cloudBackupEmpty =>
      'No backups yet. A copy is saved automatically before each cloud restore.';

  @override
  String get onlinePresetInviteOnly => 'Invite Only';

  @override
  String get onlinePresetFriends => 'Friends';

  @override
  String get onlinePresetPublic => 'Public';

  @override
  String get onlineNeedAccountTitle => 'Account Required';

  @override
  String get onlineNeedAccountText =>
      'Sign in to create or join rooms; LanLink rooms work without signing in';

  @override
  String get onlineServiceDownTitle => 'Online Unavailable';

  @override
  String get onlineRelayDownText => 'Relay server is currently unavailable';

  @override
  String get onlineFeatureClosedText => 'Multiplayer is currently unavailable';

  @override
  String get onlineReconnectingTitle => 'Disconnected — Reconnecting';

  @override
  String onlineReconnectAttempt(int attempt, String suffix) {
    return 'Attempt $attempt/3$suffix';
  }

  @override
  String get onlineChannelErrorTitle => 'Relay Channel Error';

  @override
  String onlineRetryAfterSec(int sec) {
    return 'Retry in ${sec}s';
  }

  @override
  String get onlineNetworkUnstableTitle => 'Unstable Network';

  @override
  String onlineHeartbeatFailText(int count) {
    return '$count missed heartbeats — gameplay may lag';
  }

  @override
  String get onlineRoomClosingTitle => 'Room Closing';

  @override
  String get onlineRoomExpiredTitle => 'Room Expired';

  @override
  String get onlineRoomClosedHint =>
      'Once closed, the room code expires and a new room is required';

  @override
  String get onlineLanLinkJoinedTitle => 'LanLink Connected';

  @override
  String get onlineLanLinkLeave => 'Leave LanLink';

  @override
  String get onlineLanLinkRoomFallback => 'LanLink Room';

  @override
  String onlineLanLinkLocalBridge(String code, String name, String addr) {
    return '$code  $name · Local relay $addr; find it under LAN Games';
  }

  @override
  String get onlineStatusSubtitle =>
      'Host rooms, join by code, and monitor active sessions';

  @override
  String get onlineRestoringRoom => 'Restoring room...';

  @override
  String get onlineCreatingRoom => 'Creating room...';

  @override
  String get onlineJoiningRoom => 'Joining room...';

  @override
  String get onlineRefreshRoomHint => 'Refresh room status';

  @override
  String get onlineRoleHost => 'Host';

  @override
  String get onlineRoleMember => 'Member';

  @override
  String get onlineStatusActive => 'Active';

  @override
  String get onlineStatusClosing => 'Closing';

  @override
  String get onlineStatusExpired => 'Expired';

  @override
  String get onlineSignedOutPrompt =>
      'Sign in to host or join rooms. LanLink room codes work without signing in.';

  @override
  String get onlineLanLinkJoin => 'Join LanLink';

  @override
  String get onlineTabCreate => 'Host';

  @override
  String get onlineTabJoin => 'Join';

  @override
  String get onlineRoomNameLabel => 'Room Name';

  @override
  String get onlineRoomNameHint => 'Visible to friends in invites';

  @override
  String get onlineMaxPlayersTitle => 'Players';

  @override
  String get onlineMaxPlayersDesc => 'Maximum players allowed in this room';

  @override
  String onlinePlayerCountOption(int count) {
    return '$count players';
  }

  @override
  String get onlineApprovalTitle => 'Require Approval';

  @override
  String get onlineApprovalOnDesc =>
      'Eligible players must wait for your approval to join';

  @override
  String get onlineApprovalOffDesc =>
      'Eligible players with the room code can join directly';

  @override
  String get onlineApprovalUnsupported =>
      'Approval mode is not supported by the server yet';

  @override
  String get onlineJoinPresetLabel => 'Access Preset';

  @override
  String get onlineReloadCaps => 'Reload Capabilities';

  @override
  String get onlineRoomCodeLabel => 'Room Code';

  @override
  String get onlineRoomCodeHint =>
      '6–12 char room code, or paste full invite text';

  @override
  String get onlineJoinHint =>
      'Ask the host for the room code. Once joined, launch the game and find the room under LAN Games.';

  @override
  String get onlinePasteCode => 'Paste Code';

  @override
  String get onlineLanLinkDesc =>
      'Join community LanLink rooms (MDT-XXXXXX). Uses local port 6567 (cannot run alongside official multiplayer).';

  @override
  String get onlineCollapseAdvanced => 'Hide Advanced';

  @override
  String get onlineExpandAdvanced => 'Advanced Options';

  @override
  String get onlineLoadingCaps => 'Loading server capabilities...';

  @override
  String get onlineVisibilityTitle => 'Visibility';

  @override
  String get onlineVisibilityDesc =>
      'Controls whether the room appears in public/friend lists';

  @override
  String get onlineJoinPolicyTitle => 'Join Policy';

  @override
  String get onlineJoinPolicyDesc =>
      'Controls who is allowed to join this room';

  @override
  String get onlineOrthoHint =>
      'Visibility and Join Policy are independent; Approval is a separate toggle.';

  @override
  String get onlineApprovalBadge => 'Approval';

  @override
  String get onlineLaunchCurrentGame => 'Launch Game';

  @override
  String get onlineInviteFriends => 'Invite Friends';

  @override
  String get onlineShareRoom => 'Share Room';

  @override
  String get onlineShareRoomLabel => 'Room info';

  @override
  String get onlineCopyDiag => 'Copy Diagnostics';

  @override
  String get onlineDiagLabel => 'Diagnostics';

  @override
  String get onlineRebuildRoom => 'Recreate Room';

  @override
  String get onlineClosingRoom => 'Closing...';

  @override
  String get onlineCloseRoom => 'Close Room';

  @override
  String get onlineLeavingRoom => 'Leaving...';

  @override
  String get onlineLeaveRoom => 'Leave Room';

  @override
  String get onlineNoCodeVisibility =>
      'No room code for this visibility — invite only';

  @override
  String get onlineCodeAfterStart => 'Room code appears once hosted';

  @override
  String get onlineMembersInvitesTitle => 'Members & Invites';

  @override
  String get onlineReceivedInvitesTitle => 'Invites';

  @override
  String get onlineMembersInvitesSub =>
      'Members, join requests, and room invites';

  @override
  String get onlineReceivedInvitesSub =>
      'Friend invites expire after 5 minutes';

  @override
  String get onlineRefreshListHint => 'Refresh list';

  @override
  String get onlineInvitesSignInTitle => 'Sign In to View Invites';

  @override
  String get onlineInvitesSignInMsg =>
      'Rooms friends invite you to will appear here';

  @override
  String get onlineNoMembersTitle => 'No Members Yet';

  @override
  String get onlineNoMembersMsg =>
      'Share the room code or click Invite Friends above';

  @override
  String get onlineNoRequestsTitle => 'No Pending Requests';

  @override
  String get onlineNoRequestsMsg => 'Incoming join requests will appear here';

  @override
  String get onlineNoInvitesTitle => 'No Invites Yet';

  @override
  String get onlineNoInvitesMsg =>
      'Ask friends to invite you or share a room code directly';

  @override
  String get onlineSelfLabel => 'You';

  @override
  String get onlineRequestSent => 'Sent';

  @override
  String get onlineAddFriend => 'Add Friend';

  @override
  String get onlineAppliedDefault => 'Requested to join';

  @override
  String onlineAppliedAgo(String time) {
    return 'Requested $time';
  }

  @override
  String get onlineRoomFallback => 'room';

  @override
  String onlineInvitedYouTo(String id, String room) {
    return 'User $id invited you to $room';
  }

  @override
  String get onlineInviteValidity =>
      'Valid for 5 minutes; joining reserves a slot';

  @override
  String get onlineRulesTitle => 'Multiplayer Guide';

  @override
  String get onlineRulesSub => 'Room codes, visibility, and local port usage';

  @override
  String get onlineCollapseRules => 'Hide Guide';

  @override
  String get onlineExpandRules => 'Show Guide';

  @override
  String get onlineRule1 =>
      'Only share room codes with people you trust. Access still follows the room\'s join policy.';

  @override
  String get onlineRule2 =>
      'Visibility controls discovery; Join Policy controls who can enter.';

  @override
  String get onlineRule3 =>
      'Traffic routes through the community relay. Find the room under LAN Games, or direct-connect to the local address shown.';

  @override
  String get onlineRule4 =>
      'Room settings are locked once hosted. Close and recreate the room to change them.';

  @override
  String get onlineRule5 =>
      'LanLink (MDT-XXXXXX) and official multiplayer both use local port 6567 and cannot run together.';

  @override
  String get onlineMyRoom => 'My Room';

  @override
  String onlineNamedRoom(String name) {
    return '$name\'s Room';
  }

  @override
  String get onlineNeedAccountContent =>
      'Sign in to your community account first';

  @override
  String onlineCopiedLabel(String label) {
    return 'Copied $label';
  }

  @override
  String get onlineServerClosedTitle => 'Service Unavailable';

  @override
  String get onlineEmptyCodeErr =>
      'Enter a 6-character room code from the host';

  @override
  String get onlineInvalidCodeErr =>
      'Invalid format — enter 6–12 hex characters';

  @override
  String get onlineLeaveOfficialFirstTitle => 'Leave Official Room First';

  @override
  String get onlineLeaveOfficialFirstContent =>
      'LanLink and official rooms both use port 6567';

  @override
  String get onlineLanLinkJoinedNoticeTitle => 'Joined LanLink Room';

  @override
  String onlineLanLinkJoinedNoticeContent(String code, String name) {
    return '$code $name · Find it under LAN Games';
  }

  @override
  String get onlineLanLinkLeftToast => 'Left LanLink room';

  @override
  String get onlineSelectVersionFirst => 'Select a game version on Home first';

  @override
  String get onlineLeaveRoomTitle => 'Leave Room?';

  @override
  String get onlineLeaveRoomMsg =>
      'You will need a room code or invite to rejoin.';

  @override
  String get onlineCloseRoomTitle => 'Close Room?';

  @override
  String get onlineCloseRoomMsg =>
      'Closing invalidates the room code and disconnects all members.';

  @override
  String get onlineOnlyHostRebuildTitle => 'Host Only';

  @override
  String get onlineOnlyHostRebuildContent =>
      'Only the host can recreate the room';

  @override
  String get onlineCloseFailedTitle => 'Could Not Close Room';

  @override
  String get onlineTryAgainShortly => 'Please try again shortly';

  @override
  String get onlineStartRoomFirstTitle => 'Host a Room First';

  @override
  String get onlineStartRoomFirstContent =>
      'Create a room before inviting friends';

  @override
  String onlineShareTemplate(String name, String code) {
    return '[Copper Online] $name\nRoom Code: $code\nOpen Copper Launcher → Online → Join and enter this code';
  }

  @override
  String get onlineRoomGeneric => 'Multiplayer Room';

  @override
  String get onlineStageSignedOutTitle => 'Not Signed In';

  @override
  String get onlineStageIdleTitle => 'No Active Room';

  @override
  String get onlineStageSignedOutSub =>
      'Sign in to host rooms or join friends by code';

  @override
  String get onlineStageIdleSub =>
      'Host a room and share the code, or join an existing one';

  @override
  String get onlineStageCreatingSub =>
      'Requesting room from community relay...';

  @override
  String get onlineStageJoiningSub => 'Verifying room code and connecting...';

  @override
  String get onlineStageHostingSub =>
      'Room live — share the code or invite friends';

  @override
  String get onlineStageGuestingSub =>
      'Joined as member — launch game and check LAN Games';

  @override
  String onlinePhaseReconnecting(int attempt, String retry) {
    return 'Reconnecting ($attempt/3)...$retry';
  }

  @override
  String get onlinePhasePreparing => 'Preparing relay...';

  @override
  String get onlinePhaseReady => 'Ready to play';

  @override
  String onlinePhaseFailed(String retry) {
    return 'Cannot reach relay server$retry';
  }

  @override
  String get onlinePhaseIdle => 'Room open — waiting for relay';

  @override
  String get onlineProxyErrorHint =>
      'Relay failed to start — click Retry above';

  @override
  String get onlineProxyPreparingHint => 'Starting local relay bridge...';

  @override
  String get onlineProxyHostHint =>
      'Launch game and host a map so friends can join';

  @override
  String onlineProxyGuestHint(String addr) {
    return 'In game: Join Game → LAN Games (or direct connect to $addr)';
  }

  @override
  String get onlineRetryNowSuffix => ' (retrying...)';

  @override
  String onlineRetryInSuffix(int sec) {
    return ' (auto-retry in ${sec}s)';
  }

  @override
  String get onlineVisPrivate => 'Unlisted';

  @override
  String get onlineVisFriends => 'Friends only';

  @override
  String get onlineVisPublic => 'Public';

  @override
  String get onlinePolicyInviteOnly => 'Invite only';

  @override
  String get onlinePolicyPublic => 'Anyone';

  @override
  String get onlinePolicyOpen => 'Anyone with code';

  @override
  String get onlinePeerJoining => 'Joining';

  @override
  String get onlinePeerDisconnected => 'Disconnected';

  @override
  String onlineOnlineRatio(String online, String max) {
    return '$online / $max';
  }

  @override
  String onlineTabMembers(int count) {
    return 'Members $count';
  }

  @override
  String onlineTabRequests(int count) {
    return 'Requests $count';
  }

  @override
  String onlineTabInvites(int count) {
    return 'Invites $count';
  }

  @override
  String onlineCurrentPolicy(String vis, String policy) {
    return 'Current: $vis · $policy';
  }

  @override
  String get onlineSignInOrCheckNet => 'Sign in or check your network';

  @override
  String get onlineFriendRequestSent => 'Friend request sent';

  @override
  String get onlineAddFriendFailed => 'Failed to add friend';

  @override
  String get onlineInviteDialogTitle => 'Invite Friends';

  @override
  String get onlineInviteIdErr => 'Enter a numeric user ID';

  @override
  String get onlineInviteNoFriendsHint =>
      'No friends yet — share the room code or enter a user ID below';

  @override
  String get onlineInviteFriendsHint =>
      'Click Invite next to a friend (valid for 5 minutes)';

  @override
  String get onlineInviteUserIdLabel => 'Friend User ID (numeric)';

  @override
  String get onlineInviting => 'Inviting...';

  @override
  String get onlineCopyRoomCode => 'Copy Code';

  @override
  String get onlineSendingInvite => 'Sending...';

  @override
  String get onlineSendInvite => 'Send Invite';

  @override
  String get onlineLanLinkDialogMsg =>
      'Enter the host\'s MDT-XXXXXX code, then find the room under LAN Games';

  @override
  String get onlineLanLinkCodeFormatErr =>
      'Format: MDT- followed by 6 chars, e.g. MDT-8FB633';

  @override
  String get onlineLanLinkNotFoundErr => 'Room not found or closed';

  @override
  String onlineJoinFailedCode(String code) {
    return 'Join failed ($code)';
  }

  @override
  String get onlineJoinFailedGeneric => 'Join failed';

  @override
  String onlineJoinFailedErr(String err) {
    return 'Join failed: $err';
  }

  @override
  String get onlineLanLinkCodeLabel => 'Room Code (MDT-XXXXXX)';

  @override
  String get commonUnknown => 'Unknown';

  @override
  String get commonMoreActions => 'More actions';

  @override
  String get cloudSignInOrCheckNet => 'Please sign in or check your network';

  @override
  String get cloudDefaultSave => 'Default Save';

  @override
  String get cloudSignInPrompt => 'Please sign in to your community account';

  @override
  String get cloudDownloadDoneTitle => 'Cloud Download Complete';

  @override
  String get cloudDownloadFailedTitle => 'Cloud Download Failed';

  @override
  String get cloudNoLocalVersions =>
      'No game versions installed on this device';

  @override
  String get cloudBindExistingTitle => 'Bind to Existing Version';

  @override
  String cloudBindPickPrompt(String slot) {
    return 'Choose a local version to bind to [$slot]:';
  }

  @override
  String get cloudTagProcessFailed => 'Failed to process version tag';

  @override
  String get cloudUnisolatedTitle => 'Data Isolation Disabled';

  @override
  String get cloudUnisolatedContent =>
      'Unisolated versions share the default data directory. Enable isolation first for an independent save slot.';

  @override
  String cloudVersionAlreadyBound(String tag, String slot) {
    return '[$tag] is currently bound to [$slot]';
  }

  @override
  String cloudSlotAlreadyBound(String profile) {
    return 'This cloud slot is currently bound to $profile';
  }

  @override
  String get cloudOverwriteBindTitle => 'Replace Existing Binding?';

  @override
  String get cloudOverwriteBindNote =>
      'Creates a new binding and unbinds the old one. No cloud or local saves are deleted.';

  @override
  String get cloudConfirmOverwrite => 'Replace';

  @override
  String cloudBoundToast(String tag) {
    return 'Bound to [$tag]';
  }

  @override
  String get cloudBindFailedTitle => 'Binding Failed';

  @override
  String get cloudUnbindTitle => 'Unbind Local Version?';

  @override
  String get cloudUnbindMsg =>
      'Unbinds this device only; both cloud slot and local saves stay intact.';

  @override
  String get cloudUnbindBtn => 'Unbind';

  @override
  String get cloudUnboundToast => 'Unbound';

  @override
  String get cloudUnbindFailedTitle => 'Unbind Failed';

  @override
  String get cloudDeleteSlotTitle => 'Delete Cloud Save?';

  @override
  String cloudDeleteSlotMsg(String slot) {
    return 'Permanently deletes [$slot] and all its snapshots. Local saves are unaffected.';
  }

  @override
  String get cloudDeletedToast => 'Cloud save deleted';

  @override
  String get cloudDeleteFailedTitle => 'Delete Failed';

  @override
  String get cloudMasterControlTitle => 'Cloud Sync';

  @override
  String get cloudEnableTitle => 'Enable Cloud Saves';

  @override
  String get cloudEnableOnDesc =>
      'On: enabled versions pull before launch and upload after exit';

  @override
  String get cloudEnableOffDesc => 'Off: cloud sync is paused for all versions';

  @override
  String get cloudQuotaTitle => 'Cloud Storage Quota';

  @override
  String get cloudQuotaSignInHint =>
      'Sign in to view cloud storage and slot limits';

  @override
  String get cloudQuotaLoading => 'Loading cloud quota...';

  @override
  String get cloudQuotaUnavailable => 'Quota unavailable';

  @override
  String cloudQuotaUsed(String used, String limit) {
    return 'Used $used / $limit';
  }

  @override
  String cloudQuotaSnapshots(String size) {
    return ' · Snapshots $size';
  }

  @override
  String cloudQuotaSlots(int used, int limit, String maxFile) {
    return 'Slots $used/$limit · Max package $maxFile';
  }

  @override
  String get cloudSlotsTitle => 'Cloud Saves';

  @override
  String get cloudSlotsSub =>
      'Manage cloud save slots and local version bindings';

  @override
  String get cloudRefreshSlotsHint => 'Refresh cloud saves';

  @override
  String get cloudSignInEmptyTitle => 'Not Signed In';

  @override
  String get cloudSignInEmptyMsg => 'Sign in to load your cloud save slots';

  @override
  String get cloudLoadingSlots => 'Loading cloud saves...';

  @override
  String get cloudLoadSlotsFailedTitle => 'Failed to Load Cloud Saves';

  @override
  String get cloudNoOtherSlots => 'No other standalone cloud save slots';

  @override
  String get cloudBadgeInCloud => 'Synced';

  @override
  String get cloudBadgeRecorded => 'Recorded';

  @override
  String get cloudBadgeNotUploaded => 'Not Uploaded';

  @override
  String cloudDefaultBoundUnisolated(String tag) {
    return 'Bound to unisolated [$tag]';
  }

  @override
  String get cloudDefaultSharedHint =>
      'Unisolated versions share the single Default Save';

  @override
  String get cloudPullToDefault => 'Pull to Default';

  @override
  String get cloudOpenCloudSettings => 'Cloud Settings';

  @override
  String get cloudDeleteSlotBtn => 'Delete Cloud Save';

  @override
  String get cloudOpenSettingsShort => 'Settings';

  @override
  String get cloudPullSaveShort => 'Pull';

  @override
  String get cloudBadgeBound => 'Bound';

  @override
  String cloudBoundToTag(String tag) {
    return 'Bound to [$tag]';
  }

  @override
  String get cloudBadgeMissingLocal => 'Missing Local';

  @override
  String get cloudMissingLocalHint =>
      'Previously bound version is no longer on this device';

  @override
  String get cloudBadgeUnbound => 'Unbound';

  @override
  String get cloudUnboundHint => 'Not bound to any local version';

  @override
  String get cloudDownloadAsNew => 'Download as New';

  @override
  String get cloudBindExistingMenu => 'Bind to Existing...';

  @override
  String get cloudRebindMenu => 'Change Binding...';

  @override
  String cloudDownloadOverwriteTag(String tag) {
    return 'Overwrite [$tag]';
  }

  @override
  String get cloudDirIsolated => 'Isolated';

  @override
  String get cloudDirDefault => 'Default';

  @override
  String get cloudWizardLoading => 'Loading cloud save slots...';

  @override
  String get cloudWizardEmptyTitle => 'No Cloud Saves to Bind';

  @override
  String get cloudWizardEmptyMsg =>
      'No standalone cloud slots yet. Click Create & Upload to start one.';

  @override
  String cloudWizardNameDiff(String local, String cloud) {
    return 'Name mismatch: Local [$local] vs Cloud [$cloud]';
  }

  @override
  String get cloudWizardFollowCloud => 'Rename to Cloud (Recommended)';

  @override
  String get cloudWizardSyncLocal => 'Use Local Name';

  @override
  String get cloudWizardCurrentBound => 'Currently bound';

  @override
  String get cloudWizardBoundOtherDir => 'Bound to another dir';

  @override
  String get cloudWizardNotBound => 'Unbound';

  @override
  String cloudRevisionLabel(String rev) {
    return 'Rev #$rev';
  }

  @override
  String cloudWizardVersionDiff(String release) {
    return '$release · Different version';
  }

  @override
  String get cloudWizardBindOnly => 'Bind Only';

  @override
  String get cloudWizardBindUpload => 'Bind & Upload';

  @override
  String get cloudWizardBindDownload => 'Bind & Download';

  @override
  String get cloudConflictTitle => 'Cloud Save Conflict';

  @override
  String cloudConflictMsg(String target) {
    return 'Both local and cloud saves for $target have changes. Pick which to keep (a local backup is saved first), or skip sync and launch.';
  }

  @override
  String get cloudConflictSkipLaunch => 'Skip Sync & Launch';

  @override
  String get cloudConflictSkipShort => 'Skip';

  @override
  String get cloudConflictCancelNoLaunch => 'Cancel (Don\'t Launch)';

  @override
  String get cloudConflictUseLocal => 'Keep Local (Overwrite Cloud)';

  @override
  String get cloudConflictUseLocalShort => 'Local';

  @override
  String get cloudConflictUseCloud => 'Keep Cloud (Overwrite Local)';

  @override
  String get cloudConflictUseCloudShort => 'Cloud';

  @override
  String get cloudTimeoutTitle => 'Cloud Sync Timed Out';

  @override
  String cloudTimeoutMsg(String target) {
    return 'Cloud sync for $target hasn\'t finished. Launch anyway to use local saves; it will upload again on exit.';
  }

  @override
  String get cloudLaunchAnyway => 'Launch Anyway';

  @override
  String get cloudCardLocalTitle => 'Local Save';

  @override
  String cloudCardChangedCount(int count) {
    return '$count changed';
  }

  @override
  String get cloudCardLocalChanged => 'Modified';

  @override
  String get cloudCardLatestMap => 'Latest Map';

  @override
  String get cloudCardSavedAt => 'Saved';

  @override
  String get cloudCardDevice => 'Device';

  @override
  String get cloudCardThisDevice => 'This device';

  @override
  String get cloudCardSize => 'Size';

  @override
  String cloudCardSizeDetail(String size, int files) {
    return '$size · $files files';
  }

  @override
  String get cloudCardCloudTitle => 'Cloud Save';

  @override
  String get cloudCardCloudSnapshot => 'Snapshot';

  @override
  String get cloudCardUploadedAt => 'Uploaded';

  @override
  String get cloudCardUnknownDevice => 'Unknown device';

  @override
  String get cloudCardNoBaseline =>
      'No previous file baseline to diff individual files';

  @override
  String cloudCardChangedPrefix(int count) {
    return '$count local file(s) changed';
  }

  @override
  String get cloudCardEtcSuffix => ', etc.';

  @override
  String get cloudCardNoMap => 'No map recorded';

  @override
  String cloudCardMapWave(String map, int wave) {
    return '$map · Wave $wave';
  }

  @override
  String get cloudGapTitle => 'Restore Complete — Missing Items';

  @override
  String cloudGapMsg(String target, String path) {
    return 'Saves for $target extracted to $path, but some mods or game version are missing locally.';
  }

  @override
  String get cloudGapLater => 'Later';

  @override
  String cloudGapFillMods(int count) {
    return 'Install Mods ($count)';
  }

  @override
  String cloudGapFillModsShort(int count) {
    return 'Mods ($count)';
  }

  @override
  String get cloudGapInstallGame => 'Install Game';

  @override
  String get cloudGapInstallGameShort => 'Game';

  @override
  String cloudGapMissingModsTitle(int count) {
    return '$count Missing Mod(s)';
  }

  @override
  String cloudGapCanFillTitle(String names) {
    return 'Auto-installable: $names';
  }

  @override
  String get cloudGapCanFillHint =>
      '(Downloaded from recorded source or official mod index)';

  @override
  String cloudGapManualTitle(String names) {
    return 'Manual install needed: $names';
  }

  @override
  String get cloudGapManualHint =>
      '(No recorded source and no exact internal-name match in official index)';

  @override
  String cloudGapRedownloadTitle(String names) {
    return 'Re-download snapshot needed: $names';
  }

  @override
  String get cloudGapRedownloadHint =>
      '(Bundled in snapshot but failed to extract)';

  @override
  String get cloudGapMissingGameTitle => 'Game Version Not Installed';

  @override
  String get cloudGapMissingGameHint =>
      'Click Install Game to download it directly, or pick a version in Mindustry Downloads';

  @override
  String get cloudTagConflictTitle => 'Cloud & Local Name Mismatch';

  @override
  String get cloudTagConflictMsg =>
      'Cloud identity is tied to the slot; either choice only updates the display name.';

  @override
  String get cloudTagUseLocal => 'Use Local Name';

  @override
  String get cloudTagUseLocalShort => 'Local';

  @override
  String get cloudTagUseCloud => 'Use Cloud Name';

  @override
  String get cloudTagUseCloudShort => 'Cloud';

  @override
  String get cloudTagLocalInstance => 'Local Instance';

  @override
  String get cloudTagCloudBinding => 'Cloud Slot';

  @override
  String get cloudNoSelectedVersionTitle => 'No Version Selected';

  @override
  String get cloudNoSelectedVersionMsg =>
      'Select a game version on the Home page first to manage its cloud saves.';

  @override
  String cloudVersionPageTitle(String release) {
    return '$release · Cloud Saves';
  }

  @override
  String get cloudNeedBbsTitle => 'BBS Account Required';

  @override
  String get cloudNeedBbsText =>
      'Cloud saves are tied to your account. Sign in to BBS from the top bar to upload and restore.';

  @override
  String get cloudLoadStateFailedTitle => 'Failed to Load Cloud Status';

  @override
  String get cloudSyncingTitle => 'Sync in Progress';

  @override
  String get cloudAutoSyncGlobalOffDesc =>
      'Global switch is off; enabling this will also turn on global cloud sync.';

  @override
  String cloudAutoSyncSharedDesc(int count) {
    return 'Shares Default Save with $count other unisolated version(s); run only one at a time.';
  }

  @override
  String get cloudAutoSyncOnDesc =>
      'Pulls from cloud before launch and uploads automatically on exit.';

  @override
  String get cloudAutoSyncOffDesc =>
      'Excluded from auto-sync; manual upload and rollback still work.';

  @override
  String get cloudAutoSyncTitle => 'Auto Cloud Sync';

  @override
  String get cloudGlobalOffNoticeTitle => 'Global Cloud Sync Is Off';

  @override
  String get cloudGlobalOffNoticeText =>
      'Toggle this version on or click the button to enable global cloud sync as well.';

  @override
  String get cloudEnableWithGlobalBtn => 'Enable Cloud Sync (+ Global)';

  @override
  String get cloudSyncStatusTitle => 'Cloud Sync Status';

  @override
  String get cloudSyncStatusSub =>
      'When auto-sync is on, saves pull before launch and upload on exit.';

  @override
  String cloudSharedWithOthersPrefix(int count) {
    return 'Shares one cloud save with $count other unisolated version(s); ';
  }

  @override
  String get cloudSharedDefaultPrefix =>
      'All unisolated versions share the default data directory; ';

  @override
  String cloudDormantSlotRestoreHint(String prefix, String tag) {
    return '${prefix}your previous isolated cloud save$tag is still intact — enable isolation to reconnect.';
  }

  @override
  String cloudEnableIsolationHint(String prefix, String tag) {
    return '${prefix}enable save isolation to keep progress and cloud saves separate for \"$tag\".';
  }

  @override
  String get cloudEnableIsolationBtn => 'Enable Save Isolation';

  @override
  String get cloudUsingDefaultNoticeTitle =>
      'Using \"Default Save\" (Isolation Off)';

  @override
  String get cloudStatusSyncedBadge => 'Synced';

  @override
  String get cloudStatusSyncedTitle => 'Local and Cloud In Sync';

  @override
  String get cloudUploadNowBtn => 'Upload Now';

  @override
  String get cloudCheckingStatus => 'Checking cloud and local save status...';

  @override
  String get cloudSyncedFallbackSub => 'This version is synced with the cloud.';

  @override
  String get cloudRefreshCheckHint => 'Refresh Status';

  @override
  String get cloudCheckingBtn => 'Checking...';

  @override
  String cloudWaveLabel(int wave) {
    return 'Wave $wave';
  }

  @override
  String cloudLocalLatestPrefix(String detail) {
    return 'Local: $detail';
  }

  @override
  String cloudRemoteAtPrefix(String detail) {
    return 'Cloud: $detail';
  }

  @override
  String get cloudStatusPendingUploadBadge => 'Pending Upload';

  @override
  String cloudPendingUploadCountTitle(int count) {
    return '$count Local Change(s) Ready to Upload';
  }

  @override
  String get cloudPendingUploadTitle => 'Local Progress Ready to Upload';

  @override
  String get cloudPendingUploadSub =>
      'Local save updated. Upload to sync with the cloud.';

  @override
  String get cloudUploadToCloudBtn => 'Upload to Cloud';

  @override
  String cloudFromDevice(String device) {
    return 'from $device';
  }

  @override
  String get cloudAutoBackupBeforeDownload =>
      'A local auto-backup is saved before downloading.';

  @override
  String get cloudStatusCloudNewerBadge => 'Cloud Newer';

  @override
  String get cloudNewerTitle => 'Newer Progress in Cloud';

  @override
  String cloudNewerDetailTitle(String detail) {
    return 'Newer Progress in Cloud ($detail)';
  }

  @override
  String get cloudDownloadOverwriteBtn => 'Download & Overwrite Local';

  @override
  String get cloudConflictBannerTitle =>
      'Both Local and Cloud Changed (Conflict)';

  @override
  String get cloudConflictBannerText =>
      'Auto-sync is paused to protect your data. A local backup is created before overwriting.';

  @override
  String get cloudKeepLocalBtn => 'Keep Local';

  @override
  String get cloudUseCloudBtn => 'Use Cloud';

  @override
  String cloudBoundFirstSyncTitle(String slot) {
    return 'Linked to \"$slot\" — Choose Initial Sync Direction';
  }

  @override
  String get cloudBoundFirstSyncText =>
      'Sets the initial sync baseline. A local backup is saved before overwriting local files.';

  @override
  String get cloudCancelBindBtn => 'Unlink';

  @override
  String get cloudLocalShort => 'Local';

  @override
  String get cloudUploadLocalBtn => 'Upload Local';

  @override
  String get cloudDownloadCloudBtn => 'Download Cloud';

  @override
  String get cloudUploadSourceLabel => 'Uploaded From';

  @override
  String get cloudNewSlotTitle => 'New Cloud Save';

  @override
  String get cloudNewSlotDesc =>
      'Upload this device\'s current save as a new cloud slot for future auto-sync.';

  @override
  String get cloudNewSlotBtn => 'Create & Upload';

  @override
  String get cloudBindExistingCardTitle => 'Link Existing Cloud Save';

  @override
  String get cloudBindExistingCardDesc =>
      'Connect an existing cloud save slot to this version after reinstalling or switching PCs.';

  @override
  String get cloudSelectSlotBtn => 'Select Cloud Save...';

  @override
  String get cloudOwnerLockedBadge => 'Owner Locked';

  @override
  String cloudOwnerLockedTitle(String owner) {
    return 'Data directory belongs to account $owner';
  }

  @override
  String get cloudOwnerOtherAccount => 'another account';

  @override
  String get cloudOwnerLockedSub =>
      'Local play still works. Taking ownership lets your current account sync without deleting their cloud data.';

  @override
  String get cloudTakeOwnershipBtn => 'Take Ownership';

  @override
  String get cloudBrokenLinkTitle => 'Linked Cloud Save No Longer Exists';

  @override
  String get cloudBrokenLinkBadge => 'Link Broken';

  @override
  String get cloudBrokenLinkDesc =>
      'The cloud slot may have been deleted or become inaccessible. Create a new one or link another slot.';

  @override
  String get cloudRecreateUploadBtn => 'Create New & Upload';

  @override
  String get cloudBindOtherSlotBtn => 'Link Another Slot...';

  @override
  String get cloudClearBrokenLinkBtn => 'Clear Broken Link';

  @override
  String cloudQuotaRemaining(String size) {
    return '$size remaining in cloud';
  }

  @override
  String cloudEstimateUpload(String size, int files, String mods) {
    return 'Est. $size ($files files$mods)';
  }

  @override
  String cloudEstimateModsSuffix(int count) {
    return ' · $count mods';
  }

  @override
  String cloudQuotaUsedFull(String used, String limit) {
    return 'Cloud used $used / $limit';
  }

  @override
  String get cloudQuotaUsedShort => 'Cloud Used';

  @override
  String get cloudEstimateShort => 'Est. Upload';

  @override
  String cloudQuotaOverflowWarn(String remaining) {
    return 'Uncompressed estimate exceeds $remaining left; oldest unpinned snapshots will be pruned before upload.';
  }

  @override
  String cloudAssocLinkedTo(String slot) {
    return 'Linked to cloud save \"$slot\"';
  }

  @override
  String get cloudAssocBroken => 'Current link is broken';

  @override
  String get cloudChangeBindBtn => 'Change Link';

  @override
  String get cloudUnbindHint =>
      'Removes local link only; cloud slot and local saves stay intact.';

  @override
  String get cloudConfirmUnbindBtn => 'Confirm Unlink';

  @override
  String get cloudUnbindShortBtn => 'Unlink';

  @override
  String get cloudFillMissingModsBtn => 'Install Missing Mods';

  @override
  String cloudTabHistory(int count) {
    return 'Cloud ($count)';
  }

  @override
  String cloudTabBackups(int count) {
    return 'Backups ($count)';
  }

  @override
  String get cloudLoadingHistory => 'Loading cloud history...';

  @override
  String get cloudNoSlotYetTitle => 'No Cloud Save Yet';

  @override
  String get cloudNoSnapshotsTitle => 'No Snapshots in This Slot';

  @override
  String get cloudNoSlotYetMsg =>
      'Upload once above and historical snapshots will appear here chronologically.';

  @override
  String get cloudNoSnapshotsMsg =>
      'Historical snapshots will appear here in chronological order after your first upload.';

  @override
  String get cloudNoBackupsTitle => 'No Local Auto-Backups Yet';

  @override
  String get cloudNoBackupsMsg =>
      'Before every cloud overwrite, a local auto-backup is saved here (up to 5 kept).';

  @override
  String get cloudHistorySectionTitle => 'History & Rollback';

  @override
  String get cloudHistorySectionSub =>
      'A local auto-backup is always saved before rolling back.';

  @override
  String get cloudMoreSectionTitle => 'More & Advanced';

  @override
  String get cloudMoreSectionSub =>
      'Inspect data directory, delete cloud slot, or read retention rules.';

  @override
  String get cloudMoreCollapse => 'Hide Advanced & Retention Rules';

  @override
  String get cloudMoreExpand => 'Show Data Path, Delete Slot & Rules';

  @override
  String get cloudDataDirTitle => 'Data Directory';

  @override
  String get cloudSteamNoticeTitle => 'Steam Cloud Sync Notice';

  @override
  String get cloudDebugTitle => 'Debug Tools';

  @override
  String get cloudDebugSub =>
      'Debug builds only; simulate upload, pre-launch pull, and conflicts. Do not click while game is running.';

  @override
  String get cloudDebugActionsTitle => 'Sync Debug Actions';

  @override
  String get cloudDebugActionsDesc =>
      'Write a fake save to the data directory or trigger sync checks manually.';

  @override
  String get cloudDebugFakeSaveBtn => 'Write Fake Save';

  @override
  String get cloudDebugFakeSaveDone => 'Fake Save Written';

  @override
  String get cloudDebugPreLaunchBtn => 'Pre-Launch Check';

  @override
  String get cloudDebugPostExitBtn => 'Post-Exit Upload';

  @override
  String get cloudDebugClearStateBtn => 'Clear Sync State';

  @override
  String get cloudDebugClearedTitle => 'Local Sync Baseline Cleared';

  @override
  String get cloudDebugClearedMsg =>
      'Modify the local save once more to trigger a two-sided conflict.';

  @override
  String cloudMapWaveSpace(String map, int wave) {
    return '$map Wave $wave';
  }

  @override
  String get cloudBadgeHead => 'Latest';

  @override
  String get cloudBadgePinned => 'Pinned';

  @override
  String get cloudRollbackBtn => 'Restore';

  @override
  String get cloudUnpinSnapshot => 'Unpin';

  @override
  String get cloudPinSnapshot => 'Pin Snapshot';

  @override
  String get cloudDeleteSnapshot => 'Delete Snapshot';

  @override
  String get cloudDeleteSnapshotHint =>
      'Deletes only this cloud snapshot; local save and other snapshots stay intact. Cannot be undone.';

  @override
  String get cloudConfirmDeleteBtn => 'Confirm Delete';

  @override
  String cloudBackupAtTitle(String time) {
    return 'Auto-backup · $time';
  }

  @override
  String get cloudAuthExpiredOrNetErr =>
      'Session expired or network error. Retry later or sign in again.';

  @override
  String cloudEnabledWithGlobalToast(String tag) {
    return 'Enabled cloud saves for \"$tag\" and turned on global sync';
  }

  @override
  String cloudEnabledToast(String tag) {
    return 'Enabled cloud saves for \"$tag\"';
  }

  @override
  String cloudDisabledToast(String tag) {
    return 'Disabled cloud saves for \"$tag\"';
  }

  @override
  String cloudIsolationEnabledToast(String tag) {
    return 'Enabled save isolation for \"$tag\"';
  }

  @override
  String get cloudOwnershipTakenToast =>
      'Ownership transferred to current account';

  @override
  String get cloudOwnershipFailedTitle => 'Failed to Take Ownership';

  @override
  String get cloudUploadConfirmTitle => 'Upload to Cloud?';

  @override
  String cloudUploadConfirmMsg(String tag) {
    return 'Packages \"$tag\" data directory into a new cloud snapshot.\nLocal files are read-only and will not be modified.';
  }

  @override
  String get cloudUploadBtn => 'Upload';

  @override
  String get cloudBusyPrepareUpload => 'Preparing upload...';

  @override
  String get cloudPhaseCheckOfficialMods => 'Checking official mod list';

  @override
  String cloudArchiveSizeLabel(String size) {
    return 'Archive $size';
  }

  @override
  String get cloudBusyUploading => 'Uploading (cancellable in Tasks)';

  @override
  String get cloudUploadCancelled => 'Upload cancelled';

  @override
  String get cloudConflictNewerTitle => 'Newer Version in Cloud';

  @override
  String get cloudConflictNoRevMsg =>
      'Could not read current cloud revision. Refresh and try again.';

  @override
  String get cloudUploadFailedTitle => 'Upload Failed';

  @override
  String cloudDroppedChangedFiles(int count) {
    return '$count file(s) changed during packaging and were skipped';
  }

  @override
  String cloudPrunedOldSnapshots(int count, String freed) {
    return 'Cloud space low: pruned $count old snapshot(s), freed $freed';
  }

  @override
  String get cloudUploadedTitle => 'Uploaded to Cloud';

  @override
  String get cloudOverwriteRemoteMsg =>
      'The cloud version differs from your last upload (possibly uploaded from another device).\nContinuing overwrites the current head; the old version stays in history.';

  @override
  String get cloudOverwriteBtn => 'Overwrite';

  @override
  String get cloudGameRunningTitle => 'Game Is Running';

  @override
  String get cloudRestoreConfirmTitle => 'Overwrite Local with Cloud Save?';

  @override
  String cloudRestoreManifestMsg(String rev, String path) {
    return 'Applies cloud rev $rev by manifest to local data directory: only listed files are overwritten; auto-backed up first.\nsettings.bin, keybinds, and UI update if listed; in-game ID restores on launch.\n\n$path';
  }

  @override
  String cloudRestoreFullMsg(String rev, String path) {
    return 'Overwrites local data directory with cloud rev $rev; auto-backed up first for easy rollback.\nsettings.bin, keybinds, UI, and identity apply from cloud; in-game ID restores on launch.\n\n$path';
  }

  @override
  String get cloudBusyPrepareRestore => 'Preparing restore...';

  @override
  String get cloudTaskRestoreTitle => 'Restore Cloud Save';

  @override
  String get cloudPhaseDownloadSnapshot => 'Downloading cloud snapshot';

  @override
  String get cloudBusyRestoring => 'Restoring (cancellable in Tasks)';

  @override
  String get cloudRestoreCancelled => 'Restore cancelled';

  @override
  String get cloudRestoreFailedTitle => 'Restore Failed';

  @override
  String get cloudRestoredTitle => 'Restored from Cloud';

  @override
  String get cloudBusyReadManifest => 'Reading cloud manifest...';

  @override
  String get cloudManifestUnavailableTitle => 'Snapshot Manifest Unavailable';

  @override
  String get cloudFullArchiveNoticeTitle => 'Full Archive Snapshot';

  @override
  String get cloudManifestUnavailableMsg =>
      'The snapshot may have been deleted. Refresh and retry.';

  @override
  String get cloudFullArchiveNoticeMsg =>
      'Missing items in a full archive are filled automatically during Restore.';

  @override
  String get cloudNothingMissingToast => 'Nothing missing locally';

  @override
  String get cloudBusyFillMods => 'Installing mods (cancellable in Tasks)';

  @override
  String get cloudFillCancelled => 'Install cancelled';

  @override
  String get cloudFillFailedTitle => 'Install Failed';

  @override
  String get cloudFillDoneTitle => 'Install Complete';

  @override
  String cloudTaskGameBaseTitle(String release) {
    return 'Mindustry $release';
  }

  @override
  String get cloudPhaseWaitGameChoice => 'Waiting for game version choice';

  @override
  String get cloudPhaseFindGame => 'Finding game version';

  @override
  String get cloudInstallGameFailed => 'Failed to install game version';

  @override
  String cloudPhaseDownloadGame(String release) {
    return 'Downloading Mindustry $release';
  }

  @override
  String get cloudGameNotInstalledPrefix => 'Game version not installed: ';

  @override
  String cloudGameInstalledNote(String release) {
    return 'Installed Mindustry $release';
  }

  @override
  String get cloudTaskFillModsTitle => 'Install Mods (loading list...)';

  @override
  String get cloudPhaseFillMods => 'Installing mods...';

  @override
  String cloudRestoreWrittenCount(int count) {
    return '$count written';
  }

  @override
  String cloudRestoreUnchangedCount(int count) {
    return '$count unchanged';
  }

  @override
  String cloudRestoreRejectedCount(int count) {
    return '$count skipped';
  }

  @override
  String get cloudRollbackConfirmTitle => 'Restore This Auto-Backup?';

  @override
  String cloudRollbackConfirmMsg(String when, String path) {
    return 'Overwrites current save with the local auto-backup from $when. Another backup is saved first so you can undo.\n\n$path';
  }

  @override
  String get cloudBusyRollback => 'Restoring local backup...';

  @override
  String get cloudRollbackDoneTitle => 'Restored Local Auto-Backup';

  @override
  String cloudRollbackDoneDetail(String summary, String backup) {
    return '$summary; previous save backed up to $backup';
  }

  @override
  String get cloudRollbackFailedTitle => 'Restore Failed';

  @override
  String get cloudSnapshotDeletedToast => 'Cloud snapshot deleted';

  @override
  String get cloudDeleteSnapshotTitle => 'Delete This Snapshot?';

  @override
  String cloudDeleteSnapshotMsg(String rev) {
    return 'Deletes only cloud rev $rev. Local save and other snapshots stay intact. Cannot be undone.';
  }

  @override
  String get cloudLoginBbsFirstTitle => 'Sign In to BBS First';

  @override
  String get cloudPinNeedsLoginMsg => 'Sign in to pin or unpin snapshots.';

  @override
  String get cloudPinFailedTitle => 'Failed to Update Pin';

  @override
  String get cloudDeleteEntireSlotTitle => 'Delete Entire Cloud Save?';

  @override
  String cloudDeleteEntireSlotMsg(String slot) {
    return 'Deletes cloud slot \"$slot\" and all its snapshots. Local saves are unaffected.';
  }

  @override
  String get cloudUnboundCloudToast => 'Cloud save unlinked';

  @override
  String get cloudUnlinkFailedTitle => 'Unlink Failed';

  @override
  String get cloudBindNeedsLoginMsg =>
      'Sign in to your BBS account to link a cloud save.';

  @override
  String cloudBindDialogTitle(String tag) {
    return 'Link Cloud Save to \"$tag\"';
  }

  @override
  String get cloudBindDialogMsg =>
      'Pick a cloud save and choose the initial sync direction. Local files are backed up before overwriting.';

  @override
  String get cloudBusyBinding => 'Linking cloud save...';

  @override
  String get cloudBoundDoneTitle => 'Cloud Save Linked';

  @override
  String get cloudBoundEmptySlotMsg =>
      'This slot has no snapshots yet; you can upload your local save now.';

  @override
  String cloudBoundNamedTitle(String slot) {
    return 'Linked to Cloud Save \"$slot\"';
  }

  @override
  String get cloudBoundLaterHint =>
      'You can download to local or upload to cloud anytime.';

  @override
  String vsNoFolderToast(String folder) {
    return 'This version has no $folder folder yet';
  }

  @override
  String get vsExportBtn => 'Export';

  @override
  String get vsExportSuccessTitle => 'Export Complete';

  @override
  String vsExportSuccessContent(String target) {
    return 'Exported to $target';
  }

  @override
  String get vsExportFailedTitle => 'Export Failed';

  @override
  String vsExportFolderError(String folder) {
    return 'Failed to copy $folder';
  }

  @override
  String get vsSecStartup => 'Launch Settings';

  @override
  String get vsSecMods => 'Mods';

  @override
  String get vsSecCloud => 'Cloud Saves';

  @override
  String get vsSecDiag => 'Tools & Diagnostics';

  @override
  String get vsSecStartupShort => 'Launch';

  @override
  String get vsSecModsShort => 'Mods';

  @override
  String get vsSecCloudShort => 'Cloud';

  @override
  String get vsSecDiagShort => 'Tools';

  @override
  String vsSelectedCountBadge(int count) {
    return '$count selected';
  }

  @override
  String get vsActionUpdate => 'Update';

  @override
  String get vsActionEnable => 'Enable';

  @override
  String get vsActionDisable => 'Disable';

  @override
  String get vsActionShare => 'Share';

  @override
  String get vsActionDeselectAll => 'Deselect All';

  @override
  String get vsActionSelectAll => 'Select All';

  @override
  String get vsSectionsTitle => 'Sections';

  @override
  String vsModCountLabel(int count) {
    return '$count mods';
  }

  @override
  String vsSummaryNeverLaunched(String release, String played) {
    return '$release · Played $played · Never launched';
  }

  @override
  String vsSummaryLastLaunchShort(String release, String played, String last) {
    return '$release · Played $played · Launched $last';
  }

  @override
  String vsSummaryLastLaunch(String release, String played, String last) {
    return '$release · Played $played · Last played $last';
  }

  @override
  String get vsPlayedNever => '0m';

  @override
  String get vsPlayedLessThanMin => '< 1m';

  @override
  String vsPlayedMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String vsPlayedHours(String hours) {
    return '${hours}h';
  }

  @override
  String get vsLastLaunchNone => 'Never';

  @override
  String get vsLastLaunchJustNow => 'just now';

  @override
  String vsLastLaunchMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String vsLastLaunchHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String vsLastLaunchDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get vsHintOpenCurrentDir => 'Open Data Folder';

  @override
  String get vsHintExportResourceDir => 'Export Resource Folder';

  @override
  String get vsHintUnfavorite => 'Remove Favorite';

  @override
  String get vsHintFavorite => 'Favorite This Version';

  @override
  String get vsHintVersionActions => 'Version Actions';

  @override
  String get vsDebugPackResource => 'Pack Resources (Debug)';

  @override
  String get vsIsolationTitle => 'Save Directory Isolation';

  @override
  String get vsIsolationSteamDesc =>
      'Steam edition save locations are managed by Steam.';

  @override
  String get vsManagedBySteam => 'Managed by Steam';

  @override
  String get vsIsolationDesc =>
      'Keeps saves, configs, and mods separate from other versions.';

  @override
  String get vsJavaTitle => 'Game Java';

  @override
  String get vsJavaSteamDesc =>
      'Vanilla Steam edition uses Steam\'s bundled Java.';

  @override
  String get vsSteamBundled => 'Steam Bundled';

  @override
  String get vsJavaDesc =>
      'Choose the Java runtime used to launch this version.';

  @override
  String get vsMemTitle => 'Memory Allocation';

  @override
  String get vsMemDesc =>
      'Auto estimates based on system RAM and version needs.';

  @override
  String get vsFollowGlobal => 'Global';

  @override
  String get vsAutoAlloc => 'Auto';

  @override
  String get vsCustomMemLimit => 'Custom Memory Limit';

  @override
  String vsFreeMemHint(String gb) {
    return 'Only $gb GB RAM currently available';
  }

  @override
  String get vsHighPerfGpuTitle => 'High-Performance GPU';

  @override
  String get vsHighPerfGpuDesc =>
      'Prefer dedicated GPU when launching the game.';

  @override
  String get vsJvmArgsTitle => 'JVM Arguments';

  @override
  String get vsJvmArgsDesc => 'Extra startup flags passed to the JVM.';

  @override
  String get vsLeaveEmptyGlobal => 'Leave empty to use global parameters';

  @override
  String get vsLeaveEmptyDefault => 'Leave empty for defaults';

  @override
  String get vsLoaderArgsTitle => 'Copper Loader Arguments';

  @override
  String get vsLoaderArgsDesc => 'Extra arguments passed to Copper Loader.';

  @override
  String get vsLoaderVanillaModeTitle => 'Vanilla Mode';

  @override
  String get vsLoaderVanillaModeDesc =>
      'Pass --vanilla to skip non-hidden Copper content mods and disable extended network packets for vanilla multiplayer compatibility; keeps vanilla mods, core mod, and hidden Copper plugins (hidden: true).';

  @override
  String get vsBridgeArgsTitle => 'Android Bridge Arguments';

  @override
  String get vsBridgeArgsDialogMsg =>
      'Options are saved per version inside the bridge directory.';

  @override
  String get vsBridgeArgsDesc =>
      'Renderer backend, logcat, and extra bridge arguments.';

  @override
  String get vsSafetyTipTitle => 'Safety Notice';

  @override
  String get vsSafetyTipText =>
      'If you\'re unsure what these do, leave them empty.';

  @override
  String get vsPerfCardTitle => 'Performance';

  @override
  String get vsPerfCardSub => 'Performance settings used at launch.';

  @override
  String get vsLaunchCardTitle => 'Launch Options';

  @override
  String get vsLaunchCardSub => 'Save isolation and Java runtime.';

  @override
  String get vsAdvancedCardTitle => 'Advanced Options';

  @override
  String get vsAdvancedCardSub => 'Custom launch arguments.';

  @override
  String get vsBridgeRenderer => 'Renderer Backend';

  @override
  String get vsBridgeLogcat => 'logcat Logging';

  @override
  String get vsBridgeExtraArgs => 'Extra Arguments';

  @override
  String get vsBridgeExtraArgsHint => 'Extra bridge flags';

  @override
  String vsModsTabUpdatableCount(int count) {
    return 'Updates ($count)';
  }

  @override
  String get vsModsTabUpdatable => 'Updates';

  @override
  String vsModsTabUpdatableCompactCount(int count) {
    return 'Upd($count)';
  }

  @override
  String vsModsTabAllCount(int count) {
    return 'All ($count)';
  }

  @override
  String vsModsTabEnabledCount(int count) {
    return 'On ($count)';
  }

  @override
  String vsModsTabDisabledCount(int count) {
    return 'Off ($count)';
  }

  @override
  String get vsModsRefreshHint => 'Refresh Mod List';

  @override
  String get vsModsSearchCompact => 'Search mods...';

  @override
  String get vsModsSearchFull =>
      'Search name, author, dependencies, or conflicts...';

  @override
  String get vsModsImportBtn => 'Import Mods';

  @override
  String get vsModsOpenFolderBtn => 'Open Mods Folder';

  @override
  String get vsModsRefreshBtn => 'Refresh List';

  @override
  String get vsModsExitMultiSelect => 'Done';

  @override
  String get vsModsMultiSelect => 'Select';

  @override
  String get vsModsVanillaBanner =>
      'Vanilla Mode (--vanilla) is active with extended network packets disabled for vanilla multiplayer; only vanilla mods, core mod, and hidden Copper plugins (hidden: true) will load.';

  @override
  String vsModsVanillaBannerSkipped(int count) {
    return 'Vanilla Mode (--vanilla) is active; $count enabled non-hidden Copper content mod(s) will be skipped on launch (vanilla mods and hidden plugins still load).';
  }

  @override
  String get vsModsDisableVanillaBtn => 'Disable Vanilla Mode';

  @override
  String get vsModsVanillaDisabledToast =>
      'Disabled Vanilla Mode for this instance';

  @override
  String vsModsIssueBanner(int count) {
    return '$count mod(s) have compatibility issues or conflicts';
  }

  @override
  String get vsModsShowIssuesOnly => 'Issues Only';

  @override
  String get vsModsHintSelectedDrag =>
      'Drag selected to share · Drop files to import · Esc to exit';

  @override
  String get vsModsHintSelected =>
      'Shift+click for range · Drop files to import · Esc to exit';

  @override
  String get vsModsHintNormalDrag =>
      'Click to select · Right-click menu · Drag in/out';

  @override
  String get vsModsHintNormal =>
      'Click to select · Right-click for more · Drop to import';

  @override
  String get vsModsInstalledTitle => 'Installed Mods';

  @override
  String get vsModsReading => 'Loading...';

  @override
  String vsModsEnabledRatio(int enabled, int total) {
    return '$enabled / $total enabled';
  }

  @override
  String get vsModsEmptyFilteredTitle => 'No Matching Mods';

  @override
  String get vsModsEmptyTitle => 'No Mods Installed';

  @override
  String get vsModsEmptyFilteredMsg => 'Try adjusting your search or filters.';

  @override
  String get vsModsEmptyMsg =>
      'Supports importing .jar and .zip Mindustry mods.';

  @override
  String vsModsUpdateTo(String ver) {
    return 'Update to $ver';
  }

  @override
  String vsModsDepsPrefix(String deps) {
    return 'Deps: $deps';
  }

  @override
  String get vsModsBadgeCore => 'Core';

  @override
  String get vsModsBadgePlugin => 'Plugin';

  @override
  String get vsModsBadgeVanillaSkipped => 'Skipped (Vanilla)';

  @override
  String get vsModsBadgeIncompatible => 'Incompatible';

  @override
  String vsModsBadgeConflict(String mods) {
    return 'Conflicts: $mods';
  }

  @override
  String get vsModsBadgeUpdatable => 'Update';

  @override
  String vsModsBadgeUpdatableVer(String ver) {
    return 'Update $ver';
  }

  @override
  String get vsModsDisableMod => 'Disable Mod';

  @override
  String get vsModsEnableMod => 'Enable Mod';

  @override
  String get vsModsRevealFile => 'Reveal File';

  @override
  String get vsModsExportMod => 'Export Mod';

  @override
  String get vsModsShareMod => 'Share Mod';

  @override
  String get vsModsDeleteMod => 'Delete Mod';

  @override
  String vsModsSelectedHeader(int count) {
    return '$count mods selected';
  }

  @override
  String get vsModsUpdateSelected => 'Update Selected';

  @override
  String get vsModsEnableSelected => 'Enable Selected';

  @override
  String get vsModsDisableSelected => 'Disable Selected';

  @override
  String get vsModsShareSelected => 'Share Selected';

  @override
  String get vsModsExportSelected => 'Export Selected';

  @override
  String get vsModsDeleteSelected => 'Delete Selected';

  @override
  String get vsModsClearSelection => 'Clear Selection';

  @override
  String get vsModsCoreCannotDisable =>
      'copper-core is managed by the loader and cannot be disabled';

  @override
  String get vsModsToggleFailedTitle => 'Toggle Failed';

  @override
  String get vsModsRenameFailedContent => 'Could not rename mod file';

  @override
  String get vsModsCoreCannotDelete =>
      'copper-core is managed by the loader and cannot be deleted';

  @override
  String vsModsDeleteConfirmTitle(String name) {
    return 'Delete mod [$name]?';
  }

  @override
  String get vsModsDeleteConfirmMsg =>
      'Deletes the mod file and its enabled state record.';

  @override
  String get vsModsDeleteFailedTitle => 'Delete Failed';

  @override
  String get vsModsDeleteFailedContent => 'Could not delete mod file';

  @override
  String vsModsBatchDeleteTitle(int count) {
    return 'Delete $count selected mod(s)?';
  }

  @override
  String get vsModsBatchDeleteMsg =>
      'Deletes these mod files and their enabled state records.';

  @override
  String vsModsExportCountContent(int count, String dir) {
    return 'Exported $count mod(s) to $dir';
  }

  @override
  String get vsModsExportCopyError => 'Failed to copy mod files';

  @override
  String get vsModsShareMissingToast => 'Mod file not found; cannot share';

  @override
  String vsModsShareText(int count) {
    return 'Share $count mod(s)';
  }

  @override
  String get vsModsShareFailedTitle => 'Share Failed';

  @override
  String get vsModsShareFailedContent => 'Failed to prepare mod files';

  @override
  String get vsModsFileTypeLabel => 'Mindustry Mods';

  @override
  String get vsModsFileMovedToast => 'Mod file was moved or deleted';

  @override
  String get vsModsRevealFailedTitle => 'Reveal Failed';

  @override
  String get vsModsRevealFailedContent => 'Could not open mod file location';

  @override
  String get vsVanilla => 'Vanilla';

  @override
  String get vsLoaderMissing => 'Copper Loader (Missing)';

  @override
  String vsLoaderInstalledFile(String file) {
    return 'Loader installed: $file';
  }

  @override
  String vsLoaderInstalledVer(String ver) {
    return 'Loader installed: Copper Loader $ver';
  }

  @override
  String get vsShortcutRequestedTitle => 'Home Screen Shortcut Requested';

  @override
  String vsShortcutRequestedContent(String tag) {
    return 'Tap \"$tag\" once it appears on your home screen to launch directly.';
  }

  @override
  String get vsShortcutFailedTitle => 'Failed to Add Shortcut';

  @override
  String get vsShortcutUnsupported =>
      'Device launcher does not support pinned shortcuts.';

  @override
  String get vsShortcutCreatedTitle => 'Desktop Shortcut Created';

  @override
  String get vsShortcutCreateFailedTitle => 'Failed to Create Shortcut';

  @override
  String get vsPickIconConfirm => 'Use Image';

  @override
  String get vsFileTypeImage => 'Images';

  @override
  String get vsChangeIconFailedTitle => 'Failed to Change Icon';

  @override
  String get vsChangeIconReadError =>
      'Could not read this image. Try another one.';

  @override
  String get vsIconUpdatedToast => 'Version icon updated';

  @override
  String get vsIconRestoredToast => 'Default icon restored';

  @override
  String get vsNewWithOtherLauncher => 'Clone with Other Launcher';

  @override
  String get vsFileTypeSupported => 'Supported Files';

  @override
  String vsDeleteVersionTitle(String tag) {
    return 'Delete [$tag]?';
  }

  @override
  String vsDeleteVersionMsg(String tag) {
    return 'All game files, saves, mods, packs, schematics, and maps for [$tag] will be permanently deleted.';
  }

  @override
  String get vsDeleteGameFailedContent => 'Could not delete game files';

  @override
  String get vsNoCrashLogs => 'No crash logs found';

  @override
  String get vsExportHere => 'Export Here';

  @override
  String get vsExportCrashError => 'Failed to copy crash logs';

  @override
  String get vsInstallLoaderBtn => 'Install Loader';

  @override
  String vsVersionNameTitle(String tag) {
    return 'Version Name: $tag';
  }

  @override
  String get vsVersionNameDesc =>
      'Changes the display name in the launcher and renames its folder.';

  @override
  String get vsRenameBtn => 'Rename';

  @override
  String get vsVersionIconTitle => 'Version Icon';

  @override
  String get vsVersionIconDesc =>
      'Used inside the launcher and for new desktop shortcuts.';

  @override
  String get vsChangeIconBtn => 'Change Icon';

  @override
  String get vsRestoreDefaultBtn => 'Reset';

  @override
  String get vsAddedTimeTitle => 'Added';

  @override
  String get vsModLoaderTitle => 'Mod Loader';

  @override
  String get vsLoaderMissingDesc =>
      'Loader file is missing so this version cannot start. Use the button on the right to install one.';

  @override
  String get vsLoaderDesc =>
      'Loads Copper Loader at startup; Vanilla launches without it.';

  @override
  String get vsFavoriteTitle => 'Favorite';

  @override
  String get vsDeleteVersionRowTitle => 'Delete Version';

  @override
  String get vsDeleteVersionRowDesc =>
      'Permanently deletes game files, saves, mods, packs, schematics, and maps.';

  @override
  String get vsFolderSaves => 'Saves';

  @override
  String get vsFolderMaps => 'Maps';

  @override
  String get vsFolderSchematics => 'Schematics';

  @override
  String get vsDataFoldersTitle => 'Data Folders';

  @override
  String get vsDataFoldersDesc =>
      'Click to open saves, maps, schematics, or mods folder directly.';

  @override
  String get vsCreateShortcutTitle => 'Create Desktop Shortcut';

  @override
  String get vsImportLocalSavesTitle => 'Import Local Saves';

  @override
  String get vsImportLocalSavesDesc =>
      'Copies saves, maps, schematics, and mods from the shared data folder into this isolated version.';

  @override
  String get vsImportBtn => 'Import';

  @override
  String get vsCrashLogsTitle => 'Crash Logs';

  @override
  String get vsCrashLogsDesc =>
      'Stored in the crashes folder of the game data directory.';

  @override
  String get vsLocateBtn => 'Reveal';

  @override
  String get vsNewVariantTitle => 'New Variant';

  @override
  String get vsNewVariantDesc =>
      'Duplicate this version entry to create a new variant.';

  @override
  String get vsOtherLauncherDesc =>
      'Create a new entry using the other launcher mode.';

  @override
  String get vsImportResTitle => 'Import Resources';

  @override
  String get vsImportResDesc =>
      'Auto-detects file types and imports them to the right folder.';

  @override
  String get vsPickFileBtn => 'Select File';

  @override
  String get vsBatchImportBtn => 'Batch Import';

  @override
  String get vsExportResTitle => 'Export Resources';

  @override
  String get vsExportResDesc =>
      'Copies into matching subfolders inside the chosen directory.';

  @override
  String get vsImportFailedTitle => 'Import Failed';

  @override
  String get vsSharedDirNotFound =>
      'Could not locate shared local data directory';

  @override
  String vsImportLocalConfirmTitle(String tag) {
    return 'Import local saves into [$tag]?';
  }

  @override
  String vsImportLocalConfirmMsg(String src, String dst, String kinds) {
    return 'From: $src\nTo: $dst\n\nImports $kinds and overwrites files with the same name; other existing files remain untouched.';
  }

  @override
  String get vsCannotImportLocal =>
      'This version does not support importing local saves';

  @override
  String get vsNothingToImportTitle => 'Nothing to Import';

  @override
  String get vsImportedLocalTitle => 'Local Saves Imported';

  @override
  String get vsRenameDialogTitle => 'Rename Version';

  @override
  String get vsRenameFieldLabel => 'Version Tag';

  @override
  String get vsRenameDuplicateErr => 'A version with this name already exists';

  @override
  String get vsRenameFailedTitle => 'Rename Failed';

  @override
  String get vsRenameTargetExists => 'Target folder already exists';

  @override
  String get vsRenameFolderError => 'Could not rename version folder';

  @override
  String get vsShortcutsCardTitle => 'Shortcuts';

  @override
  String get vsShortcutsCardSub => 'Quickly open this version\'s data folders.';

  @override
  String get vsResIoCardTitle => 'Import & Export';

  @override
  String get vsResIoCardSubDesktop =>
      'Import maps, schematics, and mods — or drag files straight into the window.';

  @override
  String get vsResIoCardSubMobile => 'Import game maps, schematics, and mods.';

  @override
  String get vsResIoUnsupported =>
      'Resource import is not supported for this version.';

  @override
  String get vsVariantCardSub =>
      'Shares game JAR; new variants enable save isolation by default.';

  @override
  String get vsDiagCardTitle => 'Diagnostics';

  @override
  String get vsDiagCardSub => 'View, locate, and export crash logs.';

  @override
  String get vsInfoCardTitle => 'Version Info';

  @override
  String get vsSelectLauncherHeader => 'Select Launcher';

  @override
  String get vsLoaderIncompatibleTitle => 'Possible Version Incompatibility';

  @override
  String vsLoaderIncompatibleMsg(String minVer, String curVer) {
    return 'Copper Loader requires Mindustry v$minVer or newer; this version is $curVer.';
  }

  @override
  String mrTaskQueued(String label) {
    return 'Queued task: $label';
  }

  @override
  String get mrCleanConfirmTitle => 'Clean Mobile Runtime?';

  @override
  String mrCleanConfirmMsg(String size) {
    return 'Removes JRE, android-bridge, and android-wrapper ($size). Installed loaders and native libs are kept; missing files re-download on next launch.';
  }

  @override
  String get mrCleanBtn => 'Clean';

  @override
  String get mrCleanedToast =>
      'Runtime cleaned; it will re-download on next launch';

  @override
  String get mrNotInstalled => 'Not Installed';

  @override
  String mrJavaNotInstalled(String ver) {
    return 'Java $ver · Not Installed';
  }

  @override
  String mrJavaInstalled(String ver) {
    return 'Java $ver (Installed)';
  }

  @override
  String mrJavaDownloadable(String ver) {
    return 'Java $ver (Available)';
  }

  @override
  String mrJavaNotInstalledParen(String ver) {
    return 'Java $ver (Not Installed)';
  }

  @override
  String mrJavaUnavailable(String ver) {
    return 'Java $ver (Unavailable upstream)';
  }

  @override
  String get mrNotAndroidTitle => 'Not Needed on This Platform';

  @override
  String get mrNotAndroidPrefix =>
      'This runtime is only used on Android. Current platform: ';

  @override
  String get mrWhatIsThisTitle => 'Backends';

  @override
  String get mrWhatIsThisSub => 'Mobile supports ART and JVM backends';

  @override
  String get mrWhatIsThisDesc =>
      'ART backend: android-wrapper → Game APK\nJVM backend: JRE + android-bridge → Optional Loader (Copper Loader) → Game JAR + Android Native Libs';

  @override
  String get mrFaqJarQ => 'ART Backend (Game APK)';

  @override
  String get mrFaqJarA =>
      'Runs the game APK via android-wrapper. Uses less battery and handles mods with reflection or dynamic class loading well; does not support Copper mods.';

  @override
  String get mrFaqJavaQ =>
      'JVM Backend (Optional Loader + Game JAR + Android Native Libs)';

  @override
  String get mrFaqJavaA =>
      'Higher performance; runs Copper mods, vanilla, and normal vanilla mods. Only mods relying on reflection or dynamic class loading need a Copper adapter mod.';

  @override
  String get mrFaqBridgeQ => 'Optional Custom Loader & Android Native Libs';

  @override
  String get mrFaqBridgeA =>
      'Copper Loader (with built-in Android wrapper support) is only needed for Copper mods; vanilla JAR skips it. Android native libs (Arc / GDX) download automatically on first launch.';

  @override
  String get mrOneClickTitle => 'Runtime Status';

  @override
  String get mrOneClickSub =>
      'Mobile supports ART (runs APK directly, lower battery & better reflection mod compatibility) and JVM (runs desktop JAR, higher performance & Copper mods)';

  @override
  String get mrOneClickCaption =>
      'Install or update JVM backend (JRE, android-bridge) and ART backend (android-wrapper) according to your selected version or update strategy.';

  @override
  String get mrInstallAllBtn => 'Update / Install Runtime';

  @override
  String get mrJavaTitle => 'Java Runtime';

  @override
  String get mrJavaSub =>
      'Required for the JVM backend to run desktop game JARs; supports multiple versions and custom-named variants';

  @override
  String get mrVersionTitle => 'Global Default Version';

  @override
  String get mrLoadingVersions => 'Loading available versions...';

  @override
  String get mrJavaVersionDesc =>
      'Follow latest or pin a specific major version.';

  @override
  String mrFollowLatestJava(String ver) {
    return 'Follow Latest (Java $ver)';
  }

  @override
  String get mrFollowLatest => 'Follow Latest';

  @override
  String mrJavaCaption(String abi) {
    return 'Follow Latest uses the newest upstream version; you can also import local JREs (e.g. JBR, OpenJDK) with custom names. Device ABI: $abi';
  }

  @override
  String get mrInstallSelectedJavaBtn => 'Install / Reinstall Selected';

  @override
  String get mrBridgeTitle => 'Android Bridge';

  @override
  String get mrBridgeSub =>
      'Core JVM backend component handling graphics, input, and window events on Android';

  @override
  String get mrBridgeVersionDesc => 'Follow latest or pin a specific tag.';

  @override
  String get mrBridgeCaption =>
      'Bridge jar for the JVM backend. Keeping Follow Latest is usually fine.';

  @override
  String get mrReinstallBridgeBtn => 'Install / Reinstall android-bridge';

  @override
  String get mrWrapperTitle => 'Loader Wrapper';

  @override
  String get mrWrapperSub =>
      'Optional JVM component, only needed when using Copper Loader mods';

  @override
  String mrWrapperCaption(String ver) {
    return 'Loaded only when Copper Loader is enabled (default $ver).';
  }

  @override
  String get mrReinstallWrapperBtn => 'Install / Reinstall loader-wrapper';

  @override
  String get mrAndroidWrapperTitle => 'ART Runtime Wrapper';

  @override
  String get mrAndroidWrapperSub =>
      'ART backend component for launching game APKs directly; lower battery usage and better reflection/dynamic-class mod compatibility, without Copper mod support';

  @override
  String get mrAndroidWrapperVersionDesc =>
      'Follow latest or pin a specific tag.';

  @override
  String get mrAndroidWrapperCaption =>
      'Uses less battery and works well with reflection/dynamic-class-loading mods; does not support Copper mods.';

  @override
  String get mrReinstallAndroidWrapperBtn =>
      'Install / Reinstall android-wrapper';

  @override
  String get mrImportAndroidWrapperBtn => 'Import Local wrapper.jar';

  @override
  String mrImportAndroidWrapperSuccess(String tag) {
    return 'Imported Android Wrapper: $tag';
  }

  @override
  String get mrImportAndroidWrapperFailed => 'Failed to import Android Wrapper';

  @override
  String get mrCleanSectionTitle => 'Clean Runtime';

  @override
  String get mrCleanSectionSub =>
      'Remove JRE, android-bridge, and android-wrapper';

  @override
  String mrCleanCaption(String size) {
    return 'Deletes these runtime files ($size). Loaders and native libs are kept; missing parts re-download on next launch.';
  }

  @override
  String get mrStatusTitle => 'Status';

  @override
  String get mrStatusReady => 'Ready';

  @override
  String get mrStatusIncomplete => 'Incomplete';

  @override
  String get mrCleanRuntimeBtn => 'Clean Runtime';

  @override
  String get impNothingTitle => 'No Importable Resources';

  @override
  String get impUnsupportedTitle => 'Resource Import Not Supported';

  @override
  String impUnsupportedPre126(String tag) {
    return '[$tag] is older than v126 and cannot use a custom data directory, so imported resources would not be loaded.';
  }

  @override
  String get impDialogTitle => 'Import Local Resources';

  @override
  String impMoreFiles(int count) {
    return ' and $count files total';
  }

  @override
  String impUnrecognized(String shown, String more) {
    return 'Unrecognized files ($shown$more): supports game JARs, mods, maps, and schematics.';
  }

  @override
  String get impCopperModNoVersion =>
      'No target version selected: Copper mods only work on versions using Copper Loader.';

  @override
  String impCopperModVanillaWarn(String tag, int count) {
    return '[$tag] does not use Copper Loader, so these $count Copper mod(s) will not load.';
  }

  @override
  String get impImportGameTitle => 'Import Game';

  @override
  String impGameImportedMore(String tag, int remaining) {
    return '[$tag] imported; $remaining more game JAR(s) were skipped.';
  }

  @override
  String impGameImportedDone(String tag) {
    return '[$tag] imported';
  }

  @override
  String impExtraResTitle(int count) {
    return '$count More Resource(s)';
  }

  @override
  String impExtraResMsg(String tag) {
    return 'Import them into the newly added [$tag] as well?';
  }

  @override
  String get impImportTogetherBtn => 'Import All';

  @override
  String impCopyFailed(String err) {
    return 'Copy failed: $err';
  }

  @override
  String get impNoDataDir => 'Game data directory not found';

  @override
  String get impGameUseImportGame =>
      'Use \"Import Game\" or drag game JARs into the launcher';

  @override
  String get impSettingsUnsupported =>
      'Importing settings files is not supported yet';

  @override
  String get impUnrecognizedResource => 'Unrecognized resource';

  @override
  String get impDoneTitle => 'Resource Import';

  @override
  String impDoneAllOk(int ok) {
    return 'Imported $ok resource(s)';
  }

  @override
  String impDonePartial(int ok, int fail, String detail) {
    return '$ok imported, $fail failed: $detail';
  }

  @override
  String impTargetDir(String path) {
    return 'Target folder: $path';
  }

  @override
  String get impTargetSelectLabel => 'Import target';

  @override
  String get impTargetDefaultDir => 'Default data directory';

  @override
  String get impTargetUnisolated => 'Shared';

  @override
  String get impUnisolatedWarn =>
      'This version is not isolated; files will go into the default data directory. Consider enabling isolation in settings.';

  @override
  String get impTypeCopperMod => 'Copper Mod';

  @override
  String get impTypeMod => 'Mod';

  @override
  String impItemModMeta(String kind, String name, String author) {
    return '$kind  $name  |  Author  $author';
  }

  @override
  String impItemModVersion(String ver, String minVer) {
    return 'Version  $ver   |   minGameVersion $minVer';
  }

  @override
  String impItemMapMeta(String name, String author) {
    return 'Map  $name  |  Author  $author';
  }

  @override
  String impItemSchematicMeta(String name, String author) {
    return 'Schematic  $name  |  Author  $author';
  }

  @override
  String get impSettingsItemTitle => 'Settings File (Unsupported)';

  @override
  String impSelectedCount(int selected, int total) {
    return 'Selected $selected / $total';
  }

  @override
  String get impImportingBtn => 'Importing...';

  @override
  String impImportSelectedBtn(int count) {
    return 'Import ($count)';
  }

  @override
  String get homeCanvasBoard => 'Canvas Board';

  @override
  String get homeToolbarBoard => 'Board';

  @override
  String get homeToolbarLayout => 'Layout';

  @override
  String get homeToolbarBackground => 'Backdrop';

  @override
  String get homeMenuAddCard => 'Add Board Card';

  @override
  String get homeMenuSelectVersion => 'Select Version';

  @override
  String get homeMenuNoRecentVersions => 'No other recently played versions';

  @override
  String get homeMenuDockLayout => 'Dock Layout';

  @override
  String get homeMenuBoardCards => 'Home Board Cards';

  @override
  String get homeMenuEditBoard => 'Edit Home Board';

  @override
  String get homeMenuFinishEditBoard => 'Done Editing';

  @override
  String get homeMenuBackground => 'Home Background';

  @override
  String get homeMenuCustomBgSoon => 'Custom Image (Coming Soon)';

  @override
  String get homeDockUnknownVersion => 'Unknown';

  @override
  String get homeDockIsolatedDir => 'Isolated';

  @override
  String get homeDockOfficialCore => 'Official Core';

  @override
  String get homeDockSwitchHintDesktop =>
      'Click to choose · Right-click for recent';

  @override
  String get homeDockSwitchHintTouch => 'Tap to choose · Hold for recent';

  @override
  String get homeDockVersionSettingsHint => 'Version Settings';

  @override
  String get homeDockConfirmForceLaunch =>
      'Cloud save is syncing. Force launch and cancel sync?';

  @override
  String get homeDockConfirmStopGame => 'Stop the running game?';

  @override
  String get homeDockActionForceLaunch => 'Force Launch';

  @override
  String get homeDockActionStopGame => 'Stop Game';

  @override
  String get homeDockEmptyTitle => 'No Game Version Selected';

  @override
  String get homeDockEmptySubtitle => 'Choose an existing version';

  @override
  String get homeDockEmptySubtitleDesktop =>
      'Choose a version, or right-click to switch';

  @override
  String get homeDockEmptySubtitleTouch =>
      'Choose a version, or hold to switch';

  @override
  String get homeLaunchAborted => 'Stopped the running game';

  @override
  String get homeLaunchAbortRequested =>
      'Requested to stop the running game session';

  @override
  String get homeLaunchErrorFallbackTitle => 'Game Launch Issue';

  @override
  String get homeLaunchErrorFallbackDetail =>
      'Launch failed. Check the run log for details.';

  @override
  String get homeLaunchActionOpenSettings => 'Settings';

  @override
  String get homeLaunchActionManageMods => 'Manage Mods';

  @override
  String get homeLaunchActionViewDiagnostics => 'Diagnostics';

  @override
  String get homeLaunchActionRelaunch => 'Relaunch';

  @override
  String get homeCloudCardTitle => 'Cloud Save';

  @override
  String get homeCloudLoginFirst => 'Sign in to your community account first';

  @override
  String homeCloudUploadRev(int rev) {
    return 'Rev $rev';
  }

  @override
  String get homeCloudUploadLatestSnap => 'latest snapshot';

  @override
  String homeCloudUploadResult(String rev, String size) {
    return 'Uploaded $rev ($size)';
  }

  @override
  String get homeCloudUploadDoneTitle => 'Cloud Save Uploaded';

  @override
  String get homeCloudUploadFailedTitle => 'Cloud Save Upload Failed';

  @override
  String get homeCloudStatusNoVersion => 'No Version';

  @override
  String get homeCloudSummaryNoVersion =>
      'Select a version to view cloud save status';

  @override
  String get homeCloudStatusLoggedOut => 'Signed Out';

  @override
  String homeCloudSummaryLoggedOut(String tag) {
    return 'Sign in to auto-sync \"$tag\" saves';
  }

  @override
  String get homeCloudStatusOtherOwner => 'Other Account';

  @override
  String get homeCloudTrailingLocked => 'Locked';

  @override
  String get homeCloudSummaryOtherOwner =>
      'Data directory belongs to another account; claim ownership first';

  @override
  String get homeCloudStatusDisabled => 'Off';

  @override
  String get homeCloudSummaryGlobalDisabled =>
      'Global cloud save switch is off';

  @override
  String get homeCloudSummaryVersionDisabled =>
      'Cloud save is off for this version';

  @override
  String get homeCloudStatusConflict => 'Conflict';

  @override
  String get homeCloudSummaryConflict =>
      'Both local and cloud have new progress; compare to resolve';

  @override
  String get homeCloudActionResolve => 'Resolve';

  @override
  String get homeCloudStatusPendingUpload => 'Pending Upload';

  @override
  String homeCloudSummaryPendingUploadCount(int count) {
    return '$count local change(s) ready to upload';
  }

  @override
  String get homeCloudSummaryPendingUpload => 'Local progress ready to upload';

  @override
  String get homeCloudActionUploadNow => 'Upload';

  @override
  String get homeCloudStatusPendingDownload => 'Cloud Newer';

  @override
  String homeCloudSummaryPendingDownloadRev(int rev) {
    return 'Cloud has newer rev $rev';
  }

  @override
  String get homeCloudSummaryPendingDownload =>
      'Newer cloud progress available';

  @override
  String get homeCloudActionManage => 'Manage';

  @override
  String get homeCloudStatusSynced => 'Synced';

  @override
  String get homeCloudSummarySynced => 'Local and cloud are in sync';

  @override
  String get homeCloudStatusBoundUnsynced => 'Initial Sync';

  @override
  String get homeCloudTrailingBound => 'Linked';

  @override
  String get homeCloudSummaryBoundUnsynced =>
      'Cloud slot linked; choose initial sync direction';

  @override
  String get homeCloudSummaryBoundUnsyncedShort =>
      'Linked; awaiting first sync';

  @override
  String get homeCloudStatusDefaultSave => 'Default Save';

  @override
  String get homeCloudStatusUnbound => 'Unlinked';

  @override
  String get homeCloudSummaryDefaultUnsynced =>
      'Using shared default save, not uploaded yet';

  @override
  String get homeCloudSummaryDefaultSave => 'Using shared default save';

  @override
  String get homeCloudSummaryUnbound => 'Not linked to a cloud save slot';

  @override
  String get homeCloudSummaryUnboundShort => 'Not linked to cloud save';

  @override
  String get homeCloudStatusStale => 'Link Invalid';

  @override
  String get homeCloudSummaryStale => 'Linked cloud save no longer exists';

  @override
  String get homeCloudStatusChecking => 'Checking';

  @override
  String get homeCloudTrailingSyncing => 'Syncing';

  @override
  String get homeCloudSummaryLinkedSlot => 'Linked to cloud save';

  @override
  String get homeCloudActionGoSettings => 'Settings';

  @override
  String verSelDeleteVersionTitle(String tag) {
    return 'Delete [$tag]?';
  }

  @override
  String verSelDeleteVersionMsg(String tag) {
    return 'All game files, saves, mods, packs, schematics, and maps for [$tag] will be deleted.';
  }

  @override
  String get verSelRenameFolderTitle => 'Rename Folder';

  @override
  String get verSelFolderNameLabel => 'Folder Name';

  @override
  String get verSelNameExists => 'Name already exists';

  @override
  String verSelDeleteFolderTitle(String tag) {
    return 'Delete folder [$tag]?';
  }

  @override
  String get verSelDeleteFolderMsg =>
      'All version entries in this folder will be removed.';

  @override
  String get verSelAddFolderFailedTitle => 'Add Failed';

  @override
  String get verSelAddFolderNotExists =>
      'The selected path is not an existing folder.';

  @override
  String get verSelAddFolderTitle => 'Add Folder';

  @override
  String verSelAddFolderFoundToast(int count) {
    return 'Folder added; found $count version(s)';
  }

  @override
  String get verSelAddFolderEmptyToast => 'Folder added';

  @override
  String get verSelNewCategoryTitle => 'New Category';

  @override
  String get verSelCategoryNameLabel => 'Category Name';

  @override
  String get verSelCategoryDefaultName => 'New Category';

  @override
  String get verSelNewCategoryFailedTitle => 'Creation Failed';

  @override
  String get verSelNewCategoryFailedMsg =>
      'Unable to create category folder in the app directory.';

  @override
  String get verSelSteamNotFoundTitle => 'No Steam Edition Found';

  @override
  String get verSelSteamNotFoundMsg =>
      'Make sure Mindustry is installed in Steam, or use \"Add Folder\" to point to its install directory.';

  @override
  String verSelSteamFoundTitle(int count) {
    return 'Found $count Steam Edition(s)';
  }

  @override
  String verSelSteamAdded(String names) {
    return 'Added: $names';
  }

  @override
  String verSelSteamRefreshed(String names) {
    return 'Refreshed: $names';
  }

  @override
  String get verSelPlayTimeNever => 'Never played';

  @override
  String get verSelPlayTimeLessMin => '<1 min';

  @override
  String verSelPlayTimeMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String verSelPlayTimeHours(String hours) {
    return '$hours hr';
  }

  @override
  String get verSelLastLaunchNever => 'Never launched';

  @override
  String get verSelLastLaunchJustNow => 'Just now';

  @override
  String verSelLastLaunchMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String verSelLastLaunchHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String verSelLastLaunchDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get verSelIsolationExternal => 'External Data';

  @override
  String get verSelIsolationIsolated => 'Isolated';

  @override
  String get verSelIsolationShared => 'Shared Data';

  @override
  String get verSelActionSettings => 'Version Settings';

  @override
  String get verSelActionCreateVariant => 'New Variant';

  @override
  String get verSelActionDeleteVersion => 'Delete Version';

  @override
  String get verRowSourceVanilla => 'Vanilla';

  @override
  String get verRowSourceBe => 'BE';

  @override
  String get verRowSourceLocal => 'Local';

  @override
  String get verRowBadgeIsolated => 'Isolated';

  @override
  String get verRowBadgeCloudSave => 'Cloud';

  @override
  String get verRowUnfavoriteHint => 'Remove Favorite';

  @override
  String get verRowFavoriteHint => 'Favorite Version';

  @override
  String get shellBackAgainToBackground => 'Press back again to minimize';

  @override
  String get shellWinFormNarrow => 'Narrow Window';

  @override
  String get shellWinFormStandard => 'Standard Window';

  @override
  String get shellWinFormWide => 'Wide Window';

  @override
  String get shellWinMinimize => 'Minimize';

  @override
  String get shellWinHideToTray => 'Hide to Tray';

  @override
  String get shellWinCloseCopper => 'Close Copper Launcher';

  @override
  String get shellAccountSignedIn => 'Signed In';

  @override
  String get shellAccountSignedOut => 'Signed Out';

  @override
  String get shellAccountDrawerCloseHint => 'Close Drawer / Back';

  @override
  String get shellAccountDrawerTitle => 'Account & Community';

  @override
  String get shellAccountTabAccount => 'Account';

  @override
  String get shellAccountTabFriends => 'Friends';

  @override
  String get shellAccountTabCloud => 'Cloud';

  @override
  String get shellAccountTabNotices => 'Alerts';

  @override
  String get shellPageNotFound => 'Page Not Found';

  @override
  String get dlActDateUnknown => 'Unknown date';

  @override
  String get dlActBeTag => 'BE';

  @override
  String get dlActSourceDomesticFirst => 'Source: Domestic first';

  @override
  String get dlActSourceGithubFirst => 'Source: Official first';

  @override
  String get dlActSourceDomesticOnly => 'Source: Domestic only';

  @override
  String get dlActSourceGithubOnly => 'Source: Official only';

  @override
  String dlActStatsTotal(int total) {
    return '$total versions';
  }

  @override
  String dlActStatsTotalLatest(int total, String latest) {
    return '$total versions · Latest $latest';
  }

  @override
  String dlActStatsCategory(String major, int count, String range) {
    return '$major · $count versions · $range';
  }

  @override
  String dlActCopiedTag(String tag) {
    return 'Copied $tag';
  }

  @override
  String dlActDownloadTitle(String name) {
    return 'Download $name';
  }

  @override
  String dlActCreateVersionTitle(String name) {
    return 'Create New Version · $name';
  }

  @override
  String get dlActDownloadBeTitle => 'Download Specific BE Build';

  @override
  String get bridgeInstChecking => 'Checking runtime environment…';

  @override
  String get bridgeInstDetecting => 'Detecting device…';

  @override
  String get bridgeInstUnknownAbi =>
      'Unable to detect device ABI to select a matching Java runtime.';

  @override
  String get bridgeInstIncomplete =>
      'Installation finished, but runtime files are incomplete. Please retry.';

  @override
  String get bridgeInstTitle => 'Preparing Runtime';

  @override
  String get bridgeInstDesc =>
      'Running desktop Mindustry on Android requires a Java runtime and Copper Bridge. This downloads once on first launch and opens the launcher automatically.';

  @override
  String get bridgeInstFailed => 'Installation failed';

  @override
  String get bridgeInstConfirmStart => 'Confirm & Start Setup';

  @override
  String get bridgeInstAdvancedOptions => 'Advanced Options';

  @override
  String get bridgeInstAdvancedHint =>
      'Customize Java, Copper Bridge versions, and network';

  @override
  String get bridgeInstSkip => 'Skip (Not Recommended)';

  @override
  String get bridgeInstSkipBack => 'Return to Launcher';

  @override
  String get bridgeInstSkipDialogTitle => 'Skip Runtime Setup?';

  @override
  String get bridgeInstSkipDialogMsg =>
      'Skipping is not recommended: games cannot launch without a Java runtime and Copper Bridge. You can still browse the launcher, but you must complete setup before launching a game.';

  @override
  String get bridgeInstSkipConfirm => 'Skip Anyway';

  @override
  String get bridgeInstContinueSetup => 'Continue Setup';

  @override
  String get bridgeInstRequiredForLaunch =>
      'Runtime setup (Java runtime and Copper Bridge) must be completed before launching a game.';

  @override
  String get bridgeInstRefreshVersions => 'Refresh';

  @override
  String get bridgeInstStepDevice => 'Detect device ABI';

  @override
  String get bridgeInstStepJava => 'Java runtime';

  @override
  String get bridgeInstStepBridge => 'Copper Bridge';

  @override
  String get bridgeInstAdjustOptions => 'Adjust Options';

  @override
  String get bridgeInstCancelInstall => 'Cancel & Edit Options';

  @override
  String get bridgeInstErrorCopied => 'Error copied';

  @override
  String get bridgeInstNetworkSummary => 'Network & Mirror';

  @override
  String get syncProxyWindowTitle => 'Cloud Sync';

  @override
  String get syncProxyHeaderTitle => 'Cloud Sync Proxy';

  @override
  String get syncProxyDefaultVersion => 'Cloud Save';

  @override
  String get syncProxyPreparing => 'Preparing to check cloud saves';

  @override
  String get syncProxyCancel => 'Cancel Sync';

  @override
  String get syncProxyFinishing => 'Finishing…';

  @override
  String get syncProxyCancelling => 'Cancelling…';

  @override
  String syncProxyElapsedSec(int seconds) {
    return '${seconds}s';
  }

  @override
  String syncProxyElapsedMinSec(int minutes, int seconds) {
    return '${minutes}m ${seconds}s';
  }

  @override
  String syncProxyElapsedPrefix(String elapsed) {
    return 'Elapsed $elapsed';
  }

  @override
  String get syncProxyPhaseChecking => 'Checking Cloud';

  @override
  String get syncProxyPhaseDownloading => 'Downloading Save';

  @override
  String get syncProxyPhaseRestoring => 'Restoring Save';

  @override
  String get syncProxyPhaseFinishing => 'Finishing';

  @override
  String get syncProxyPhaseLaunching => 'Launching Game';

  @override
  String get syncProxyPhaseNeedsUi => 'Action Required';

  @override
  String get syncProxyPhaseFinished => 'Sync Complete';

  @override
  String get guideTipTitle => 'Tip';

  @override
  String get guideCloseHint => 'Close Guide';

  @override
  String get guideSkip => 'Skip';

  @override
  String get guidePrev => 'Back';

  @override
  String get guideNext => 'Next';

  @override
  String get shellBack => 'Back';

  @override
  String get shellSwitchSection => 'Switch section';

  @override
  String shellSwitchSectionA11y(String pageTitle) {
    return '$pageTitle, switch section';
  }

  @override
  String shellNavMenuA11y(String label) {
    return 'Navigation menu, current page $label';
  }

  @override
  String get shellRailDragHint => 'Drag to resize sidebar';

  @override
  String get shellRailFoldHint => 'Release to collapse sidebar';

  @override
  String get shellTasksAndLogs => 'Tasks & Logs';

  @override
  String get taskOpenerBackground => 'Tasks ';

  @override
  String get taskOpenerError => 'Issue';

  @override
  String get taskOpenerOpenHint => 'Open tasks';

  @override
  String get commonPleaseSelect => 'Select...';

  @override
  String get commonSearchEllipsis => 'Search...';

  @override
  String get commonNoMatches => 'No matching items';

  @override
  String get commonUnlimited => 'Any';

  @override
  String get commonExpand => 'Expand';

  @override
  String get commonCollapse => 'Collapse';

  @override
  String get viewModeCards => 'Cards';

  @override
  String get viewModeList => 'List';

  @override
  String pagerPageOf(int current, int total) {
    return 'Page $current / $total';
  }

  @override
  String pagerPage(int current) {
    return 'Page $current';
  }

  @override
  String get colorPickerTitle => 'Choose Color';

  @override
  String get readmeNotFound => 'No README found';

  @override
  String get dragImportTitle => 'Import Local Resources';

  @override
  String get dragImportSubtitle => 'Drop files to import';

  @override
  String get dragImportHint =>
      'Supports game JARs\nMods (.zip/.jar)  Maps (.msav)  Schematics (.msch)  Saves (.zip)\nYou can also drop folders directly';

  @override
  String get memoryUsedLabel => 'In use';

  @override
  String get memoryAllocatedLabel => 'Allocated to game';

  @override
  String memoryUsedSummary(String used, String total, String percent) {
    return 'In use $used / $total GB ($percent%)';
  }

  @override
  String memoryAllocatedSummary(String allocated) {
    return 'Allocating $allocated GB to game';
  }

  @override
  String get javaDownloadFetching => 'Fetching available Java versions...';

  @override
  String javaDownloadRecommendedBadge(int version) {
    return 'Recommended Java $version';
  }

  @override
  String get javaDownloadRecommendedHint => 'Recommended for this version';

  @override
  String get javaDownloadStartBtn => 'Download';

  @override
  String get javaFollowGlobal => 'Follow Global';

  @override
  String get javaAutoSelect => 'Auto Select';

  @override
  String get localGameImportTagLabel => 'Version Name';

  @override
  String vsModsDropHint(String tag) {
    return 'Release to import mods into \"$tag\"';
  }

  @override
  String get settingDynamicBgStyleTitle => 'Dynamic Background';

  @override
  String get settingDynamicBgStyleDesc =>
      'Choose the global dynamic background pattern; turn off for a plain backdrop with zero redraws';

  @override
  String get settingDynamicBgStyleNone => 'Off';

  @override
  String get settingDynamicBgStyleDriftingGrid => 'Drifting Grid';

  @override
  String get settingDynamicBgStyleHexLattice => 'Hex Lattice';

  @override
  String get settingDynamicBgStyleContourField => 'Topo Contours';

  @override
  String get settingDynamicBgStyleStarfieldDrift => 'Orbit Dust';

  @override
  String get settingDynamicBgMotionTitle => 'Background Motion';

  @override
  String get settingDynamicBgMotionDesc =>
      'Choose when the background animates; On Switch stays idle with zero redraws and syncs with page transitions';

  @override
  String get settingDynamicBgMotionContinuous => 'Continuous';

  @override
  String get settingDynamicBgMotionTransition => 'On Switch';

  @override
  String get settingDynamicBgMotionStill => 'Static';

  @override
  String get homeMenuBgMotion => 'Motion Mode';

  @override
  String get defaultVersionFolderName => 'Default Folder';

  @override
  String get defaultVersionCategoryName => 'Default Category';

  @override
  String get versionSortRecentAdded => 'Recently Added';

  @override
  String get versionSortRecentPlayed => 'Recently Played';

  @override
  String get versionSortName => 'Version Name';

  @override
  String get mindustrySortLatest => 'Latest Release';

  @override
  String get mindustrySortBuildAsc => 'Build Number';

  @override
  String get mindustrySortName => 'Name';

  @override
  String get launchSettingWindowTooSmall =>
      'Window size must be at least 320×160';

  @override
  String get loaderBadgeRecommended => 'Recommended';

  @override
  String get loaderBadgeCurrent => 'Active';

  @override
  String get loaderBadgeInstalled => 'Installed';

  @override
  String get loaderBadgeDownload => 'Download';

  @override
  String get loaderBadgeIncompatible => 'Incompatible';

  @override
  String get loaderBadgeLocal => 'Local';

  @override
  String get loaderUseSelected => 'Use Selected';

  @override
  String get loaderDownloadAndUse => 'Download & Use';

  @override
  String get loaderRemoteEmpty =>
      'No remote releases found; retry or pick a local .jar';

  @override
  String get loaderSectionInstalled => 'Installed';

  @override
  String get loaderSectionRemote => 'Available Online';

  @override
  String get loaderModeVanilla => 'Vanilla';

  @override
  String get loaderModeCopper => 'Copper Mod Loader';

  @override
  String get loaderLocalJar => 'Local .jar';

  @override
  String get vsShortcutsCardSubDesktop =>
      'Open this version\'s data folders with one click';

  @override
  String get vsShortcutsCardSubAndroid =>
      'Pin this version to your home screen to launch it directly';

  @override
  String get vsCreateShortcutTitleDesktop => 'Create Desktop Shortcut';

  @override
  String get vsCreateShortcutTitleAndroid => 'Create Home Screen Shortcut';

  @override
  String get vsVersionIconDescDesktop =>
      'Used in the launcher and for new desktop shortcuts.';

  @override
  String get vsVersionIconDescAndroid =>
      'Used in the launcher and for new home screen shortcuts.';

  @override
  String get versionSelectEmptyCategoryMsgDesktop =>
      'Import a local game or add an existing game folder.';

  @override
  String get versionSelectEmptyCategoryMsgMobile =>
      'Download a game version or create a new category.';

  @override
  String get versionSelectRefreshCategory => 'Refresh category';

  @override
  String get versionSelectCategoryActions => 'Category actions';

  @override
  String get versionSelectRenameCategory => 'Rename category';

  @override
  String get versionSelectDeleteCategory => 'Delete category';

  @override
  String versionSelectCategoryTooltip(String tag, int count, int liked) {
    return 'Current category $tag, $count versions, $liked starred; tap to switch';
  }

  @override
  String get verSelRenameCategoryTitle => 'Rename category';

  @override
  String verSelDeleteCategoryTitle(String tag) {
    return 'Delete category [$tag]?';
  }

  @override
  String get verSelDeleteCategoryMsg =>
      'All version entries in this category will be removed.';

  @override
  String get launchSettingOptionsSubtitleDesktop =>
      'Default isolation, window size, and Java runtime for downloads and imports';

  @override
  String get launchSettingOptionsSubtitleAndroid =>
      'Default isolation setting for downloads and imports';

  @override
  String get launchSettingAdvancedSubtitleDesktop =>
      'GPU preference, Steam startup, and launch arguments';

  @override
  String get launchSettingAdvancedSubtitleAndroid =>
      'Global runtime options for JVM and ART backends';

  @override
  String get settingSectionLaunchSubDesktop =>
      'Java runtime and default launch arguments';

  @override
  String get settingSectionLaunchSubAndroid =>
      'Isolation, game memory, and backend options';

  @override
  String get settingSectionLauncherSubDesktop =>
      'Theme, language, and window behavior';

  @override
  String get settingSectionLauncherSubAndroid => 'Theme, language, and display';

  @override
  String get keyCaptureDefaultHintDesktop =>
      'Keyboard keys, mouse buttons, and scroll wheel are supported';

  @override
  String get keyCaptureDefaultHintAndroid =>
      'Only limited external keyboard keys are supported on mobile';

  @override
  String get keybindCaptureHintDesktop =>
      'Keyboard keys, mouse buttons, or scroll wheel; click Cancel below to stop';

  @override
  String get keybindCaptureHintAndroid =>
      'Only limited external keyboard keys are supported on mobile; tap Cancel below to stop';

  @override
  String get modDlReleasesHintDesktop =>
      'Click to choose download · Right-click for more actions';

  @override
  String get modDlReleasesHintTouch =>
      'Tap to choose download · Long-press for more actions';

  @override
  String get mapSectionHintDesktop =>
      'Click for details · Download from row end';

  @override
  String get mapSectionHintTouch => 'Tap for details · Download from row end';

  @override
  String get modListClickHintDesktop => 'Click to view versions and download';

  @override
  String get modListClickHintTouch => 'Tap to view versions and download';

  @override
  String get impGameUseImportGameDesktop =>
      'Use \"Import Game\" or drag the game file into the launcher';

  @override
  String get impGameUseImportGameMobile =>
      'Use \"Import Game\" to import the game';

  @override
  String cloudGapMsgDesktop(String target, String path) {
    return '$target\'s save has been extracted to $path, but this cloud package includes items missing locally.';
  }

  @override
  String cloudGapMsgMobile(String target) {
    return '$target\'s save has been extracted, but this cloud package includes items missing locally.';
  }

  @override
  String get vsWrapperModeNoticeTitle => 'ART Backend (Game APK)';

  @override
  String get vsWrapperModeNoticeText =>
      'Runs the game APK on the ART backend (android-wrapper). Lower battery use and better compatibility with reflection/dynamic-class-loading mods; does not support Copper Loader.';

  @override
  String get vsAndroidJarNoticeTitle => 'JVM Backend (Game JAR)';

  @override
  String get vsAndroidJarNoticeText =>
      'Runs the game JAR on the JVM backend (JRE + android-bridge) with higher performance, vanilla mod compatibility, and Copper Loader support. Only mods using reflection or dynamic class loading need a Copper adapter mod.';

  @override
  String get verSelAndroidPickAppTitle => 'Select Installed Game';

  @override
  String get verSelAndroidPickAppSub =>
      'Multiple Mindustry clients were found. Choose one to import, or pick a local APK file.';

  @override
  String get verSelAndroidImportApkModeTitle => 'Choose Import Mode';

  @override
  String verSelAndroidImportApkModeMsg(String name, String pkg) {
    return 'Detected \"$name\" ($pkg).\n• Import APK directly (Recommended): Copy the installed APK into an isolated ART instance with no extra download (supports official & third-party clients).\n• Saves only (Built-in JVM): Download matching desktop .jar for Android Bridge (supports CopperLoader).';
  }

  @override
  String get verSelAndroidImportApkBtn => 'Import APK (Recommended)';

  @override
  String get verSelAndroidImportBridgeBtn => 'Download Desktop & Import Saves';

  @override
  String get verSelAndroidPickLocalApkBtn => 'Pick Local APK File';

  @override
  String get verSelAndroidSplitApkHint =>
      'This install uses Split APKs, so extracting base.apk may miss native libraries. Pick a full APK file or download desktop .jar instead.';

  @override
  String get verSelAndroidExtractingApk => 'Extracting installed APK…';

  @override
  String get verSelAndroidExtractFailed =>
      'Failed to extract installed APK. Confirm the app is still installed or pick a local APK file.';

  @override
  String verSelAndroidMigrateSavePromptTitle(String tag) {
    return 'Imported $tag';
  }

  @override
  String get verSelAndroidMigrateSavePromptMsg =>
      'The APK has been imported as an isolated version. Would you also like to migrate saves from this app?';

  @override
  String get verSelAndroidMigrateSaveBtn => 'Import Saves';

  @override
  String get verSelAndroidSkipBtn => 'Skip';

  @override
  String get vsBodyFormatTitle => 'Game Body Format';

  @override
  String get vsBodyFormatApkValue => 'ART Backend (APK)';

  @override
  String get vsBodyFormatJarValue => 'JVM Backend (JAR)';

  @override
  String get vsBodyFormatApkDesc =>
      'Runs APK via android-wrapper; lower battery use and reflection mod friendly';

  @override
  String get vsBodyFormatJarDesc =>
      'Runs desktop JAR via android-bridge; supports Copper mods and ANGLE';

  @override
  String get vsConvertFormatBtn => 'Convert Format';

  @override
  String get vsBackendRuntimeCardTitle => 'Backend Runtime';

  @override
  String get vsBackendRuntimeCardSub =>
      'Backend runtime and body format for this instance; switch in place without losing saves or cloud links';

  @override
  String get vsSwitchBackendRuntimeBtn => 'Switch Runtime';

  @override
  String get vsConvertToApkTitle => 'Convert to APK (ART Direct)';

  @override
  String get vsConvertToApkMsg =>
      'APK (ART Direct) is recommended on Android; saves, settings, and cloud bindings stay intact.\nNo online APK download source is available yet — extract from an installed game or pick a local APK file.';

  @override
  String get vsConvertToApkCopperWarn =>
      'This version uses CopperLoader. Converting to APK switches it back to vanilla (CopperLoader requires Bridge + JAR).';

  @override
  String get vsConvertReuseLibraryApkBtn => 'Reuse Library APK';

  @override
  String get vsConvertExtractInstalledApkBtn => 'Extract Installed APK';

  @override
  String get vsConvertPickLocalApkBtn => 'Pick Local APK';

  @override
  String get vsConvertToJarTitle => 'Convert to JAR (Android Bridge)';

  @override
  String get vsConvertToJarMsg =>
      'Converting to desktop .jar enables Android Bridge and CopperLoader while keeping this version\'s saves, settings, and cloud bindings.';

  @override
  String get vsConvertReuseLibraryJarBtn => 'Reuse Library JAR';

  @override
  String get vsConvertDownloadJarBtn => 'Download Matching JAR';

  @override
  String get vsConvertPickLocalJarBtn => 'Pick Local JAR';

  @override
  String get vsConvertSuccessApkToast => 'Converted to APK (ART Direct)';

  @override
  String get vsConvertSuccessJarToast => 'Converted to JAR (Android Bridge)';

  @override
  String get vsConvertFailedTitle => 'Format Conversion Failed';

  @override
  String get vsConvertNoInstalledApkToast =>
      'No installed Mindustry app detected; please pick a local APK file';

  @override
  String get vsLoaderRequiresBridgeMsg =>
      'This version uses APK (ART backend), which does not support Copper Loader. Convert it to JAR (JVM backend) under Version Info → Game Body Format first.';

  @override
  String cloudBodyFormatTagged(String format) {
    return 'Cloud tag: $format';
  }

  @override
  String get cloudBodyFormatUntagged => 'Cloud save has no format tag';

  @override
  String get cloudPullFormatTitle => 'Choose Sync Body Format';

  @override
  String get cloudPullFormatRecommendApk =>
      'Sync defaults to the cloud save\'s tagged format and can be converted here. APK (ART Direct) is recommended on mobile; CopperLoader requires JAR (Android Bridge).';

  @override
  String get cloudPullFormatRequiresBridge =>
      'This cloud save uses CopperLoader, which requires Android Bridge (JAR) on mobile. Defaulting to JAR.';

  @override
  String get cloudPullFormatApkNoSourceHint =>
      'Note: No online APK download source yet. If no matching APK is in your library, you can extract an installed app, pick a local APK, or switch to JAR download.';

  @override
  String get cloudPullFormatApkLibraryReady =>
      'A matching APK is already in your library and will be reused.';

  @override
  String get cloudPullFormatOptionApk => 'APK (ART)';

  @override
  String get cloudPullFormatOptionJar => 'JAR (Bridge)';

  @override
  String get cloudPullApkSourceTitle => 'Choose APK Source';

  @override
  String cloudPullApkSourceMsg(String release) {
    return 'No online APK download source yet and no cached APK for $release. Extract from an installed game, pick a local APK, or convert to JAR (Bridge) to download automatically.';
  }

  @override
  String get cloudPullSwitchToJarBtn => 'Switch to JAR Download';

  @override
  String get cloudGapMobileApkHint =>
      'APK (ART Direct) is recommended on Android. Online APK sources are not available yet — tap Install Game to download JAR (Bridge), or import a local/installed APK on the Versions page.';

  @override
  String get cloudGapMobileCopperHint =>
      'This cloud save uses CopperLoader and requires JAR (Android Bridge) on mobile. Tap Install Game to download the matching desktop .jar.';

  @override
  String get cloudPullFormatDesktopOrigin =>
      'This cloud save was uploaded from desktop (vanilla JAR). APK (ART Direct) is recommended by default on mobile, or you can switch to JAR (Android Bridge).';

  @override
  String get cloudApkCopperMismatchTitle => 'Cloud Save Uses CopperLoader';

  @override
  String get cloudApkCopperMismatchText =>
      'This local version runs APK (ART Direct), which cannot load CopperLoader or Copper mods. Convert it to JAR (Android Bridge) under Diagnostics → Game Body Format; saves and cloud bindings stay intact.';

  @override
  String get cloudBodyFormatDesktopJar => 'Desktop JAR';

  @override
  String get launchLegacyUnisolatedTitle =>
      'Isolation unavailable on this platform';

  @override
  String launchLegacyUnisolatedContent(String tag) {
    return '[$tag] cannot use an isolated data directory on this platform, so it cannot be separated from your default saves. Launching it will read and write the shared default saves directly, which may corrupt existing saves or cause version conflicts. Back up your saves before continuing.';
  }

  @override
  String get launchLegacyUnisolatedConfirm => 'Launch anyway';

  @override
  String get launchLegacySharedSavesTitle => 'Shared saves risk';

  @override
  String launchLegacySharedSavesContent(String tag) {
    return '[$tag] is an older version with version isolation turned off. Launching it will read and write the shared default saves directly, which may corrupt existing saves or cause version conflicts. Enable version isolation or back up your saves before continuing.';
  }

  @override
  String get vsIsolationForced => 'Forced isolated';

  @override
  String get vsIsolationForcedDesc =>
      'BE and Copper versions always use an isolated data directory to avoid polluting vanilla shared saves.';

  @override
  String get launchSharedUpgradeTitle => 'Upgrade shared saves?';

  @override
  String launchSharedUpgradeContent(
    String recordedMajor,
    String tag,
    String currentMajor,
  ) {
    return 'The shared default data directory is currently used by $recordedMajor. Launching [$tag] ($currentMajor) without isolation will migrate campaign sectors and upgrade save formats, which older versions may no longer read. If you just want to try the new version, launching isolated is recommended.';
  }

  @override
  String get launchSharedUpgradeContinue => 'Upgrade shared & launch';

  @override
  String get launchSharedIsolateAndLaunch => 'Isolate & launch';

  @override
  String launchLegacySharedSavesWithMaxContent(
    String recordedMajor,
    String tag,
  ) {
    return 'The shared default data directory has been used by a newer version ($recordedMajor), and [$tag] is not isolated. Launching it directly may corrupt existing saves or cause version conflicts. Enable version isolation before launching.';
  }

  @override
  String get aboutAutoUpdateTitle => 'Auto-Check for Updates';

  @override
  String get aboutAutoUpdateSubtitle =>
      'Check for new versions at startup on the selected channel and more stable channels';

  @override
  String get aboutAutoUpdateModeEvery => 'Every update';

  @override
  String get aboutAutoUpdateModeEveryDesc =>
      'Notify whenever any newer version is published on the selected or a more stable channel';

  @override
  String get aboutAutoUpdateModeMajor => 'Major updates';

  @override
  String get aboutAutoUpdateModeMajorDesc =>
      'Notify for major updates marked in release notes or with substantial changelogs (including critical fixes)';

  @override
  String get aboutAutoUpdateModeCritical => 'Critical bug fixes only';

  @override
  String get aboutAutoUpdateModeCriticalDesc =>
      'Notify only when release notes explicitly mark a critical bug fix, security fix, or hotfix';

  @override
  String get aboutAutoUpdateModeOff => 'Off';

  @override
  String get aboutAutoUpdateModeOffDesc =>
      'Disable automatic startup checks; check manually when needed';

  @override
  String aboutAutoUpdateSnoozedNotice(String date) {
    return 'Auto-update reminders paused until $date (newer versions will not prompt during this period)';
  }

  @override
  String get aboutAutoUpdateResumeNow => 'Resume now';

  @override
  String get updateAutoPromptTitle => 'Update Available';

  @override
  String get updateBadgeMajor => 'Major Update';

  @override
  String get updateBadgeCritical => 'Critical Fix';

  @override
  String get updateAutoNextTime => 'Skip this version';

  @override
  String get updateAutoUpdateNow => 'Update';

  @override
  String get updateAutoSnoozeMenu => 'Remind later';

  @override
  String updateAutoSnoozeDays(int days) {
    return 'Don\'t remind for $days days';
  }

  @override
  String get updateAutoSnoozeNever => 'Never (turn off auto-check)';

  @override
  String get updateAutoBackgroundStarted =>
      'Downloading update in the background. Check Tasks for progress.';

  @override
  String updateAutoSnoozedToast(int days) {
    return 'Update reminders paused for $days days';
  }

  @override
  String get updateAutoDisabledToast =>
      'Auto-check for updates turned off. You can re-enable it in Launcher Settings.';

  @override
  String get launchSettingMemorySubtitleAndroid =>
      'Applies to the JVM backend (JAR) only; auto-allocates from free RAM and mod size';

  @override
  String get launchSettingBridgeRendererTitle => 'Renderer Mode';

  @override
  String get launchSettingBridgeRendererDesc =>
      'Choose the OpenGL ES version (Auto / GL3 / GL2); Auto lets the system decide based on device support';

  @override
  String get launchSettingBridgeLogcatTitle => 'Write to System Log';

  @override
  String get launchSettingBridgeLogcatDesc =>
      'Also write runtime and game logs to Android system logcat; off by default';

  @override
  String get launchSettingBridgeExtraArgsTitle => 'Additional Launch Arguments';

  @override
  String get launchSettingBridgeExtraArgsDesc =>
      'For advanced troubleshooting only; leave blank for none';

  @override
  String get launchSettingArtDebugTitle => 'APK Debug Logging';

  @override
  String get launchSettingArtDebugDesc =>
      'Output more detailed diagnostic logs when launching game APKs';

  @override
  String launchSettingMobileRuntimeSummary(
    String artState,
    String jvmState,
    String size,
  ) {
    return 'ART: $artState · JVM: $jvmState ($size)';
  }

  @override
  String get mrArtBackendStatus => 'ART Backend Status';

  @override
  String get mrJvmBackendStatus => 'JVM Backend Status';

  @override
  String get mrInstallArtBtn => 'Install ART Backend';

  @override
  String get mrInstalledVersionsTitle => 'Installed';

  @override
  String mrDeleteVersionConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get mrDeleteVersionConfirmMsg =>
      'You can re-download or import it again anytime.';

  @override
  String mrDeletedVersionToast(String name) {
    return 'Deleted $name';
  }

  @override
  String get mrImportJreBtn => 'Import JRE archive';

  @override
  String mrImportJreSuccess(String ver) {
    return 'Imported JRE: $ver';
  }

  @override
  String get mrImportJreFailed => 'Failed to import JRE';

  @override
  String get mrImportBridgeBtn => 'Import Local bridge.jar';

  @override
  String mrImportBridgeSuccess(String tag) {
    return 'Imported android-bridge: $tag';
  }

  @override
  String get mrImportBridgeFailed => 'Failed to import android-bridge';

  @override
  String get mrWrapperVersionDesc => 'Follow latest or pin a specific version';

  @override
  String get mrImportWrapperBtn => 'Import Local loader-wrapper.jar';

  @override
  String mrImportWrapperSuccess(String ver) {
    return 'Imported loader-wrapper: $ver';
  }

  @override
  String get mrImportWrapperFailed => 'Failed to import loader-wrapper';

  @override
  String get mrLoaderTitle => 'Copper Mod Loader';

  @override
  String get mrLoaderSub =>
      'Mod loader for Copper mods; not required unless you use Copper mods';

  @override
  String get mrLoaderCaption =>
      'Shared across game instances; not needed for vanilla JAR.';

  @override
  String mrLoaderCount(int count) {
    return '$count installed';
  }

  @override
  String get mrLoaderRemoteTitle => 'Available Versions';

  @override
  String get mrLoaderRemoteDesc =>
      'Download from MDTCopper/loader into the local loader library';

  @override
  String get mrLoaderDownloadBtn => 'Download Version';

  @override
  String get mrLoaderImportBtn => 'Import Local Copper Mod Loader JAR';

  @override
  String mrLoaderImportSuccess(String ver) {
    return 'Imported Copper Mod Loader: $ver';
  }

  @override
  String get mrLoaderImportFailed =>
      'Failed to import local Copper Mod Loader JAR';

  @override
  String get mrNativeLibsTitle => 'Android Native Libs';

  @override
  String get mrNativeLibsSub =>
      'Android native libraries required when running desktop JARs on JVM; downloaded and cached automatically on first launch';

  @override
  String mrNativeLibsStatus(int count, String size) {
    return '$count cached · $size';
  }

  @override
  String get mrNativeLibsEmpty =>
      'None cached yet; downloaded automatically on first JAR launch';

  @override
  String get mrNativeLibsCaption =>
      'Each Mindustry version uses its own Arc / GDX native libs. Clear to re-download if native graphics or audio fail.';

  @override
  String get mrClearNativeLibsBtn => 'Clear Native Libs Cache';

  @override
  String get mrClearNativeLibsConfirmTitle =>
      'Clear Android Native Libs Cache?';

  @override
  String mrClearNativeLibsConfirmMsg(String size) {
    return 'Deletes cached Arc / GDX native libraries ($size total). They will be fetched again automatically on next JAR launch.';
  }

  @override
  String get mrClearNativeLibsToast => 'Cleared Android native libs cache';

  @override
  String get vsBridgeRendererDesc =>
      'Choose the OpenGL ES version (Auto / GL3 / GL2); follows global setting by default';

  @override
  String get vsBridgeLogcatDesc =>
      'Control Android logcat output for this version';

  @override
  String get vsBridgeExtraArgsDesc =>
      'For advanced troubleshooting only; leave blank to follow global setting';

  @override
  String get vsAndroidJreDesc =>
      'Choose a JRE (including custom variants) for this version; follows global by default';

  @override
  String get vsArtCardTitle => 'ART Backend Options';

  @override
  String get vsArtCardSub => 'Debug logging and instance cache';

  @override
  String get vsArtDebugTitle => 'Debug Logging';

  @override
  String get vsArtDebugDesc =>
      'Control detailed diagnostic logging when launching this APK; follows global by default';

  @override
  String get vsArtCacheTitle => 'ART Runtime Cache';

  @override
  String vsArtCacheDesc(String size) {
    return 'Unpacked APK and dex cache ($size); clearing keeps saves and mods intact.';
  }

  @override
  String get vsArtClearCacheBtn => 'Clear Cache';

  @override
  String get vsArtClearCacheToast => 'Cleared ART runtime cache';

  @override
  String get bridgeGlModeAuto => 'Auto';

  @override
  String get launchSettingBridgeAngleTitle => 'Use ANGLE Rendering';

  @override
  String get launchSettingBridgeAngleDesc =>
      'Translate OpenGL ES calls through ANGLE to work around graphics driver issues on some devices';

  @override
  String get launchSettingBridgeAnglePathTitle => 'Custom ANGLE Directory';

  @override
  String get launchSettingBridgeAnglePathDesc =>
      'Path to a custom ANGLE library folder; leave blank for none';

  @override
  String get launchSettingBridgeAnglePathHint => 'Leave blank for none';

  @override
  String get launchSettingBridgeNoJvmArgsTitle => 'Disable Default JVM Tuning';

  @override
  String get launchSettingBridgeNoJvmArgsDesc =>
      'Skip built-in garbage collection and memory tuning defaults, keeping only custom JVM arguments';

  @override
  String get launchSettingBridgeLogLevelTitle => 'JVM Backend Log Level';

  @override
  String get launchSettingBridgeLogLevelDesc =>
      'Normal logs standard info; Debug includes game debug logs; Verbose logs full runtime details';

  @override
  String get bridgeLogLevelNormal => 'Normal';

  @override
  String get bridgeLogLevelDebug => 'Debug';

  @override
  String get bridgeLogLevelVerbose => 'Verbose';

  @override
  String get vsBridgeAngleDesc =>
      'Choose the ANGLE library for this version; follows global by default';

  @override
  String get vsBridgeAnglePathDesc =>
      'Path to a custom ANGLE library folder; leave blank to follow global setting';

  @override
  String get vsBridgeNoJvmArgsDesc =>
      'Control skipping built-in JVM tuning defaults for this version; follows global by default';

  @override
  String get vsBridgeLogLevelDesc =>
      'Log verbosity for this version; follows global setting by default';

  @override
  String get commonRename => 'Rename';

  @override
  String get mrImportJreDirBtn => 'Import JRE directory';

  @override
  String get mrJreNameDialogTitle => 'Name JRE';

  @override
  String get mrJreNameDialogMsg =>
      'Give it a name to tell variants apart, e.g. jbr-21 or openjdk-21.';

  @override
  String get mrJreNameDialogHint => 'e.g. jbr-21, openjdk-21';

  @override
  String get mrRenameJreTitle => 'Rename JRE';

  @override
  String mrRenameJreSuccess(String name) {
    return 'Renamed to $name';
  }

  @override
  String get mrRenameJreFailed => 'Rename failed: invalid or duplicate name';

  @override
  String get mrAngleTitle => 'ANGLE Libraries';

  @override
  String get mrAngleSub =>
      'Optional JVM graphics library (containing libEGL and libGLESv2); enable it in Advanced Options or Version Settings after importing';

  @override
  String get mrAngleEmpty => 'No custom libraries imported';

  @override
  String mrAngleSummary(String count, String size) {
    return '$count imported · $size total';
  }

  @override
  String mrAngleEntrySub(String count, String size) {
    return '$count .so files · $size';
  }

  @override
  String get mrAngleCaption =>
      'Supports zip / apk / tar.xz / tar.gz or extracted folders with libEGL and libGLESv2. Select imported libraries in Advanced or version settings.';

  @override
  String get mrImportAngleArchiveBtn => 'Import ANGLE archive';

  @override
  String get mrImportAngleDirBtn => 'Import ANGLE directory';

  @override
  String get mrAngleNameDialogTitle => 'Name ANGLE library';

  @override
  String get mrAngleNameDialogMsg =>
      'Give it a name to tell builds apart, e.g. angle-arm64 or angle-vk.';

  @override
  String get mrAngleNameDialogHint => 'e.g. angle-arm64, angle-vk';

  @override
  String get mrRenameAngleTitle => 'Rename ANGLE library';

  @override
  String mrImportAngleSuccess(String name) {
    return 'Imported ANGLE library: $name';
  }

  @override
  String get mrImportAngleFailed =>
      'Import failed: libEGL and libGLESv2 not found';

  @override
  String get angleModeOff => 'Off (native GLES)';

  @override
  String get angleModeSystem => 'System ANGLE';

  @override
  String get angleModeCustomPath => 'Custom directory path';

  @override
  String angleModeManaged(String name) {
    return 'Imported: $name';
  }

  @override
  String get launchSettingBridgeAngleSourceTitle => 'ANGLE library';

  @override
  String get launchSettingBridgeAngleSourceDesc =>
      'Use ANGLE instead of device native GLES when rendering issues occur';

  @override
  String mrRenameAngleSuccess(String name) {
    return 'Renamed to \"$name\"';
  }

  @override
  String get mrRenameAngleFailed => 'Failed to rename ANGLE library';

  @override
  String get backendTooltipBoth =>
      'ART backend (android-wrapper): runs official or third-party Android APKs directly without JRE — fast startup, no Copper mod support.\nJVM backend (android-bridge + JRE): runs desktop JARs in a bundled JVM with Copper Loader and ANGLE rendering support.';

  @override
  String get backendTooltipArt =>
      'The ART backend loads Android APKs directly via android-wrapper without JRE or native lib caches — ideal for vanilla or modified APKs.';

  @override
  String get backendTooltipJvm =>
      'The JVM backend runs desktop Mindustry JARs via bundled JRE and android-bridge, supporting Copper Loader mods, custom memory limits, and ANGLE rendering.';

  @override
  String get mrManageComponentsTitle => 'Backend Components & Versions';

  @override
  String get mrManageComponentsSub =>
      'Download, select, or import ART/JVM backend components and Java Runtime';

  @override
  String get mrOneClickCheckingToast =>
      'Checking selected versions and update strategy…';

  @override
  String get mrOneClickUpToDateTitle => 'Runtime Already Up to Date';

  @override
  String get mrOneClickUpToDateMsg =>
      'Installed ART and JVM runtime components already match your selected version or update strategy. Re-download and reinstall anyway?';

  @override
  String get mrOneClickReinstallBtn => 'Reinstall';

  @override
  String get launchSettingJvmBackendTitle => 'JVM Backend Options';

  @override
  String get launchSettingJvmBackendSubtitle =>
      'Applies to desktop JAR instances; can be overridden per instance';

  @override
  String get launchSettingArtBackendTitle => 'ART Backend Options';

  @override
  String get launchSettingArtBackendSubtitle =>
      'Applies to Android APK instances; can be overridden per instance';

  @override
  String get vsBridgeVersionTitle => 'JVM Bridge Version';

  @override
  String get vsBridgeVersionDesc =>
      'Override the android-bridge version for this instance; Follow Global uses the launch setting';

  @override
  String get vsArtWrapperVersionTitle => 'ART Wrapper Version';

  @override
  String get vsArtWrapperVersionDesc =>
      'Override the android-wrapper version for this instance; Follow Global uses the launch setting';

  @override
  String get vsCopperLoaderVersionTitle => 'Copper Mod Loader Version';

  @override
  String get vsCopperLoaderVersionDesc =>
      'Choose the Copper Mod Loader version for this instance; Follow Latest uses the newest local version';

  @override
  String get mrDownloadVersionBtn => 'Download Version';

  @override
  String mrDownloadDialogTitle(String name) {
    return 'Download $name';
  }

  @override
  String get mrDownloadDialogEmpty =>
      'No available versions found. Check your network and try again.';

  @override
  String mrDownloadDialogInstalledTag(String ver) {
    return '$ver (installed)';
  }

  @override
  String mrFollowLatestWithVer(String ver) {
    return 'Follow latest ($ver)';
  }

  @override
  String get launcherSettingUpdateTitle => 'Updates';

  @override
  String get launcherSettingUpdateSubtitle =>
      'Release channel and automatic startup update checks';

  @override
  String get routeVersionConvert => 'Update or Convert Game Version';

  @override
  String get homeLaunchUpdating => 'Updating...';

  @override
  String get vsConvertVersionTitle => 'Update or Convert Game Version';

  @override
  String get vsConvertVersionDesc =>
      'Change this instance\'s game version in place with full loader, mod, and save compatibility checks (upgrading is generally recommended)';

  @override
  String get vsConvertVersionBtn => 'Update / Convert';

  @override
  String get vsLockedBannerTitle => 'This instance is updating or converting';

  @override
  String get vsLockedBannerBody =>
      'Until all replacements finish, this instance is read-only and cannot be launched, edited, or deleted. It will unlock automatically once the task completes.';

  @override
  String get vcNoVersionTitle => 'No game instance selected';

  @override
  String get vcNoVersionMsg =>
      'Open Update or Convert Game Version from the version list or version settings.';

  @override
  String get vcUpgradeRecommendedTitle =>
      'Upgrading to a newer version is generally recommended';

  @override
  String get vcUpgradeRecommendedBody =>
      'Upgrading to a newer release usually offers the best compatibility. Downgrading or switching branches (Release ↔ BE) risks save corruption and broken mods. To keep the old version alongside, use Create Variant in Quick Actions & Diagnostics.';

  @override
  String get vcLockedTitle => 'This instance is updating or converting';

  @override
  String get vcLockedBody =>
      'A conversion task is already running in the background. This instance stays read-only and locked until the task finishes.';

  @override
  String vcCurrentReleaseLabel(String release) {
    return 'Current version: $release';
  }

  @override
  String vcTargetReleaseBadge(String tag) {
    return 'Target: $tag';
  }

  @override
  String get vcBranchRelease => 'Release';

  @override
  String get vcBranchBe => 'BE Preview';

  @override
  String get vcSelectTargetTitle => 'Select Target Game Version';

  @override
  String get vcSelectTargetSubtitle =>
      'Switch in place to any Release or BE Preview build; upgrading is recommended';

  @override
  String get vcRefreshList => 'Refresh';

  @override
  String get vcSearchHint => 'Search target version (e.g. v159, 146)';

  @override
  String get vcLoadingReleases => 'Loading available game versions…';

  @override
  String get vcLoadReleasesFailedTitle => 'Failed to load versions';

  @override
  String get vcLoadReleasesFailedMsg =>
      'Unable to fetch the remote game version list. Check your network and try again.';

  @override
  String get vcEmptyReleasesTitle => 'No matching versions';

  @override
  String get vcEmptyReleasesMsg =>
      'Try clearing the search query or switching between Release and BE Preview.';

  @override
  String get vcBadgeCached => 'Cached';

  @override
  String get vcBadgeUpgrade => 'Recommended';

  @override
  String get vcBadgeDowngrade => 'Downgrade';

  @override
  String get vcBadgeCrossFamily => 'Cross-branch';

  @override
  String get vcBadgeCurrent => 'Current';

  @override
  String get vcChecksTitle => 'Compatibility & Pre-flight Checks';

  @override
  String get vcChecksSubtitle =>
      'Verifies loader support, installed mods, save compatibility, and instance status';

  @override
  String vcSummaryBlockers(int count) {
    return '$count blocker';
  }

  @override
  String vcSummaryDangers(int count) {
    return '$count high-risk';
  }

  @override
  String vcSummaryWarnings(int count) {
    return '$count warning';
  }

  @override
  String vcSummaryAutoActions(int count) {
    return '$count auto';
  }

  @override
  String get vcSelectTargetFirstTitle => 'No target version selected';

  @override
  String get vcSelectTargetFirstMsg =>
      'Select a target game version above to inspect loader, mod, and save compatibility limits.';

  @override
  String get vcAnalyzing =>
      'Checking loader compatibility, mod index, and save safety…';

  @override
  String get vcSeverityBlocker => 'Blocker';

  @override
  String get vcSeverityDanger => 'High Risk';

  @override
  String get vcSeverityWarning => 'Warning';

  @override
  String get vcSeverityAutoAction => 'Auto';

  @override
  String get vcSeverityOk => 'Pass';

  @override
  String get vcSeverityInfo => 'Info';

  @override
  String get vcDropLoaderTitle => 'Switch to Vanilla (remove Copper Loader)';

  @override
  String get vcDropLoaderDescRequired =>
      'The target version does not support Copper Loader; enable this to proceed.';

  @override
  String get vcDropLoaderDescSuggested =>
      'No matching loader found. Recommended to switch to vanilla, or keep current loader at your own risk.';

  @override
  String vcModDetailsTitle(int count) {
    return 'Installed Mod Compatibility ($count)';
  }

  @override
  String get vcModDetailsSubtitle =>
      'Inspect replacement or disable actions for each installed mod';

  @override
  String get vcModStatusCompatible => 'Compatible';

  @override
  String get vcModStatusAutoReplace => 'Auto-replace';

  @override
  String get vcModStatusNoRelease => 'No match';

  @override
  String get vcModStatusLocalIncompatible => 'Incompatible';

  @override
  String get vcModStatusLocalUnknown => 'Unverified';

  @override
  String get vcModStatusCopperDropped => 'Not loaded';

  @override
  String get vcOptionsTitle => 'Conversion & Safety Options';

  @override
  String get vcOptionsSubtitle =>
      'The instance stays read-only and locked until all resources finish downloading and verifying';

  @override
  String vcOptAutoReplaceTitle(int count) {
    return 'Auto-replace compatible mods ($count)';
  }

  @override
  String get vcOptAutoReplaceDesc =>
      'Downloads and verifies matching mod builds in staging before replacing files.';

  @override
  String vcOptDisableIncompatTitle(int count) {
    return 'Auto-disable incompatible mods ($count)';
  }

  @override
  String get vcOptDisableIncompatDesc =>
      'Appends .disable to incompatible mods to prevent startup crashes.';

  @override
  String get vcOptBackupTitle => 'Back up saves & settings before applying';

  @override
  String get vcOptBackupDesc =>
      'Backs up saves/ and settings.bin inside the instance folder; strongly recommended for downgrades or branch switches.';

  @override
  String get vcConfirmRiskCheckbox =>
      'I understand the compatibility limits and save corruption risks, and confirm converting this instance in place';

  @override
  String vcStartUpgradeBtn(String tag) {
    return 'Update to $tag';
  }

  @override
  String vcStartConvertBtn(String tag) {
    return 'Convert to $tag';
  }

  @override
  String vcToastUpgradeStarted(String source, String target) {
    return 'Started updating $source → $target; instance is locked until completion';
  }

  @override
  String vcToastConvertStarted(String source, String target) {
    return 'Started converting $source → $target; instance is locked until completion';
  }
}
