import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('zh'),
    Locale('en'),
  ];

  /// 通用关闭动作按钮或关闭图标提示
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get commonClose;

  /// 通用取消动作按钮
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get commonCancel;

  /// 通用确认动作按钮
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get commonConfirm;

  /// No description provided for @commonRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get commonRetry;

  /// No description provided for @commonClear.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get commonClear;

  /// No description provided for @commonCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get commonCopy;

  /// No description provided for @commonAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get commonAuto;

  /// No description provided for @commonFollowSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get commonFollowSystem;

  /// No description provided for @navSectionOverview.
  ///
  /// In zh, this message translates to:
  /// **'概览'**
  String get navSectionOverview;

  /// No description provided for @navSectionDiscover.
  ///
  /// In zh, this message translates to:
  /// **'发现'**
  String get navSectionDiscover;

  /// No description provided for @navHome.
  ///
  /// In zh, this message translates to:
  /// **'主页'**
  String get navHome;

  /// No description provided for @navOnline.
  ///
  /// In zh, this message translates to:
  /// **'联机'**
  String get navOnline;

  /// No description provided for @navMindustry.
  ///
  /// In zh, this message translates to:
  /// **'Mindustry'**
  String get navMindustry;

  /// No description provided for @navResources.
  ///
  /// In zh, this message translates to:
  /// **'社区资源'**
  String get navResources;

  /// No description provided for @navSettings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get navSettings;

  /// No description provided for @navTools.
  ///
  /// In zh, this message translates to:
  /// **'神秘小工具'**
  String get navTools;

  /// No description provided for @navTestPage.
  ///
  /// In zh, this message translates to:
  /// **'测试页面'**
  String get navTestPage;

  /// No description provided for @routeVersionSelect.
  ///
  /// In zh, this message translates to:
  /// **'版本选择'**
  String get routeVersionSelect;

  /// No description provided for @routeVersionSetting.
  ///
  /// In zh, this message translates to:
  /// **'版本设置'**
  String get routeVersionSetting;

  /// No description provided for @routeAccount.
  ///
  /// In zh, this message translates to:
  /// **'账户'**
  String get routeAccount;

  /// No description provided for @routeFriends.
  ///
  /// In zh, this message translates to:
  /// **'好友'**
  String get routeFriends;

  /// No description provided for @routeNotifications.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get routeNotifications;

  /// No description provided for @routeCloudSave.
  ///
  /// In zh, this message translates to:
  /// **'版本云存档'**
  String get routeCloudSave;

  /// No description provided for @routeModDownload.
  ///
  /// In zh, this message translates to:
  /// **'模组下载'**
  String get routeModDownload;

  /// No description provided for @routeLicense.
  ///
  /// In zh, this message translates to:
  /// **'开源许可'**
  String get routeLicense;

  /// No description provided for @routeMobileRuntime.
  ///
  /// In zh, this message translates to:
  /// **'后端组件与版本管理'**
  String get routeMobileRuntime;

  /// No description provided for @drawerTabTasks.
  ///
  /// In zh, this message translates to:
  /// **'任务'**
  String get drawerTabTasks;

  /// No description provided for @drawerTabTasksWithCount.
  ///
  /// In zh, this message translates to:
  /// **'任务 ({count})'**
  String drawerTabTasksWithCount(int count);

  /// No description provided for @drawerTabLogs.
  ///
  /// In zh, this message translates to:
  /// **'日志'**
  String get drawerTabLogs;

  /// No description provided for @drawerCloseHint.
  ///
  /// In zh, this message translates to:
  /// **'关闭抽屉 / 返回'**
  String get drawerCloseHint;

  /// No description provided for @taskStatusRunning.
  ///
  /// In zh, this message translates to:
  /// **'运行中'**
  String get taskStatusRunning;

  /// No description provided for @taskStatusCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get taskStatusCompleted;

  /// No description provided for @taskStatusFailed.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get taskStatusFailed;

  /// No description provided for @taskStatusCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get taskStatusCancelled;

  /// No description provided for @taskStatusPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get taskStatusPaused;

  /// No description provided for @taskStatusPending.
  ///
  /// In zh, this message translates to:
  /// **'待启动'**
  String get taskStatusPending;

  /// No description provided for @taskActionLogs.
  ///
  /// In zh, this message translates to:
  /// **'日志'**
  String get taskActionLogs;

  /// No description provided for @taskActionLogsCount.
  ///
  /// In zh, this message translates to:
  /// **'日志 {count}'**
  String taskActionLogsCount(int count);

  /// No description provided for @taskActionOpenOnline.
  ///
  /// In zh, this message translates to:
  /// **'前往联机页'**
  String get taskActionOpenOnline;

  /// No description provided for @taskToolbarCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 项任务'**
  String taskToolbarCount(int count);

  /// No description provided for @taskClearFinished.
  ///
  /// In zh, this message translates to:
  /// **'清理已完成'**
  String get taskClearFinished;

  /// No description provided for @taskEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无任务'**
  String get taskEmptyTitle;

  /// No description provided for @taskEmptyMessage.
  ///
  /// In zh, this message translates to:
  /// **'下载资源、更新模组或启动游戏时的进度会显示在这里'**
  String get taskEmptyMessage;

  /// No description provided for @taskBatchRunningMeta.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项并发'**
  String taskBatchRunningMeta(int count);

  /// No description provided for @taskBatchTotalMeta.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 项'**
  String taskBatchTotalMeta(int count);

  /// No description provided for @taskBatchExpandMore.
  ///
  /// In zh, this message translates to:
  /// **'展开其余 {count} 项…'**
  String taskBatchExpandMore(int count);

  /// No description provided for @taskBatchCollapse.
  ///
  /// In zh, this message translates to:
  /// **'收起子任务'**
  String get taskBatchCollapse;

  /// No description provided for @taskSubCancelHint.
  ///
  /// In zh, this message translates to:
  /// **'取消该子任务'**
  String get taskSubCancelHint;

  /// No description provided for @taskCloudUploadTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端上传'**
  String get taskCloudUploadTitle;

  /// No description provided for @taskCloudRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端恢复'**
  String get taskCloudRestoreTitle;

  /// No description provided for @taskCloudPullTitle.
  ///
  /// In zh, this message translates to:
  /// **'从云拉取'**
  String get taskCloudPullTitle;

  /// No description provided for @taskCloudQueueMeta.
  ///
  /// In zh, this message translates to:
  /// **'队列 {count} 项'**
  String taskCloudQueueMeta(int count);

  /// No description provided for @taskMpTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机'**
  String get taskMpTitle;

  /// No description provided for @taskMpLiveMeta.
  ///
  /// In zh, this message translates to:
  /// **'切页不中断'**
  String get taskMpLiveMeta;

  /// No description provided for @taskMpEndedMeta.
  ///
  /// In zh, this message translates to:
  /// **'已结束'**
  String get taskMpEndedMeta;

  /// No description provided for @taskMpConnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在建立会话…'**
  String get taskMpConnecting;

  /// No description provided for @taskMpResuming.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复会话…'**
  String get taskMpResuming;

  /// No description provided for @taskMpExited.
  ///
  /// In zh, this message translates to:
  /// **'已退出房间'**
  String get taskMpExited;

  /// No description provided for @taskMpActiveSummary.
  ///
  /// In zh, this message translates to:
  /// **'{current}/{max} 人 · {heartbeat} · {proxy}'**
  String taskMpActiveSummary(
    int current,
    int max,
    String heartbeat,
    String proxy,
  );

  /// No description provided for @taskMpHeartbeatOk.
  ///
  /// In zh, this message translates to:
  /// **'心跳正常'**
  String get taskMpHeartbeatOk;

  /// No description provided for @taskMpHeartbeatWarn.
  ///
  /// In zh, this message translates to:
  /// **'心跳异常 {count} 次'**
  String taskMpHeartbeatWarn(int count);

  /// No description provided for @taskMpProxyRunning.
  ///
  /// In zh, this message translates to:
  /// **'通道 {address}'**
  String taskMpProxyRunning(String address);

  /// No description provided for @taskMpProxyStopped.
  ///
  /// In zh, this message translates to:
  /// **'通道未启动'**
  String get taskMpProxyStopped;

  /// No description provided for @taskDiagDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'{title} · 诊断日志'**
  String taskDiagDialogTitle(String title);

  /// No description provided for @taskDiagCreatedAt.
  ///
  /// In zh, this message translates to:
  /// **'创建 {time}'**
  String taskDiagCreatedAt(String time);

  /// No description provided for @taskDiagProgress.
  ///
  /// In zh, this message translates to:
  /// **'进度 {percent}%'**
  String taskDiagProgress(int percent);

  /// No description provided for @taskDiagRecordCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 条记录'**
  String taskDiagRecordCount(int count);

  /// No description provided for @taskDiagEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无流程步骤'**
  String get taskDiagEmptyTitle;

  /// No description provided for @taskDiagEmptyMessage.
  ///
  /// In zh, this message translates to:
  /// **'该任务尚未记录细粒度流程日志'**
  String get taskDiagEmptyMessage;

  /// No description provided for @taskDiagCopyButton.
  ///
  /// In zh, this message translates to:
  /// **'复制诊断日志'**
  String get taskDiagCopyButton;

  /// No description provided for @taskDiagCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制完整诊断日志，可直接发给开发者'**
  String get taskDiagCopiedToast;

  /// No description provided for @taskDiagGlobalLogs.
  ///
  /// In zh, this message translates to:
  /// **'全局日志'**
  String get taskDiagGlobalLogs;

  /// No description provided for @settingSectionLaunch.
  ///
  /// In zh, this message translates to:
  /// **'启动项'**
  String get settingSectionLaunch;

  /// No description provided for @settingSectionLaunchSub.
  ///
  /// In zh, this message translates to:
  /// **'Java 运行时与默认启动参数'**
  String get settingSectionLaunchSub;

  /// No description provided for @settingSectionGame.
  ///
  /// In zh, this message translates to:
  /// **'游戏内设置'**
  String get settingSectionGame;

  /// No description provided for @settingSectionGameSub.
  ///
  /// In zh, this message translates to:
  /// **'键位绑定与游戏内偏好'**
  String get settingSectionGameSub;

  /// No description provided for @settingSectionLauncher.
  ///
  /// In zh, this message translates to:
  /// **'启动器设置'**
  String get settingSectionLauncher;

  /// No description provided for @settingSectionLauncherSub.
  ///
  /// In zh, this message translates to:
  /// **'主题外观、语言与窗口行为'**
  String get settingSectionLauncherSub;

  /// No description provided for @settingSectionDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载设置'**
  String get settingSectionDownload;

  /// No description provided for @settingSectionDownloadSub.
  ///
  /// In zh, this message translates to:
  /// **'镜像源、并发数与代理配置'**
  String get settingSectionDownloadSub;

  /// No description provided for @settingSectionHelp.
  ///
  /// In zh, this message translates to:
  /// **'帮助'**
  String get settingSectionHelp;

  /// No description provided for @settingSectionHelpSub.
  ///
  /// In zh, this message translates to:
  /// **'常见问题与使用指引'**
  String get settingSectionHelpSub;

  /// No description provided for @settingSectionAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get settingSectionAbout;

  /// No description provided for @settingSectionAboutSub.
  ///
  /// In zh, this message translates to:
  /// **'版本信息与开源许可'**
  String get settingSectionAboutSub;

  /// No description provided for @settingLanguageTitle.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get settingLanguageTitle;

  /// No description provided for @settingLanguageDesc.
  ///
  /// In zh, this message translates to:
  /// **'立即生效，无需重启启动器'**
  String get settingLanguageDesc;

  /// No description provided for @settingLanguageSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingLanguageSystem;

  /// No description provided for @settingThemeTitle.
  ///
  /// In zh, this message translates to:
  /// **'外观与语言'**
  String get settingThemeTitle;

  /// No description provided for @settingThemeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'界面语言、主题色、明暗模式与背景动效'**
  String get settingThemeSubtitle;

  /// No description provided for @settingThemeColorTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题色'**
  String get settingThemeColorTitle;

  /// No description provided for @settingThemeColorDesc.
  ///
  /// In zh, this message translates to:
  /// **'整套界面的强调色与卡片配色都跟着换'**
  String get settingThemeColorDesc;

  /// No description provided for @settingColorCopper.
  ///
  /// In zh, this message translates to:
  /// **'黄铜'**
  String get settingColorCopper;

  /// No description provided for @settingColorTitanium.
  ///
  /// In zh, this message translates to:
  /// **'钛蓝'**
  String get settingColorTitanium;

  /// No description provided for @settingColorThorium.
  ///
  /// In zh, this message translates to:
  /// **'钍粉'**
  String get settingColorThorium;

  /// No description provided for @settingColorPlastanium.
  ///
  /// In zh, this message translates to:
  /// **'塑钢绿'**
  String get settingColorPlastanium;

  /// No description provided for @settingColorSystem.
  ///
  /// In zh, this message translates to:
  /// **'手机主题色'**
  String get settingColorSystem;

  /// No description provided for @settingThemeModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'明暗模式'**
  String get settingThemeModeTitle;

  /// No description provided for @settingThemeModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统时随系统设置自动切换'**
  String get settingThemeModeDesc;

  /// No description provided for @settingThemeModeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get settingThemeModeDark;

  /// No description provided for @settingThemeModeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingThemeModeSystem;

  /// No description provided for @settingThemeModeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get settingThemeModeLight;

  /// No description provided for @settingLogTitle.
  ///
  /// In zh, this message translates to:
  /// **'日志'**
  String get settingLogTitle;

  /// No description provided for @settingLogSubtitleDesktop.
  ///
  /// In zh, this message translates to:
  /// **'运行日志保留最近 7 天，反馈问题时请附上导出的日志'**
  String get settingLogSubtitleDesktop;

  /// No description provided for @settingLogSubtitleAndroid.
  ///
  /// In zh, this message translates to:
  /// **'运行日志保留最近 7 天，反馈问题时直接分享当前日志'**
  String get settingLogSubtitleAndroid;

  /// No description provided for @settingLogView.
  ///
  /// In zh, this message translates to:
  /// **'查看日志'**
  String get settingLogView;

  /// No description provided for @settingLogExport.
  ///
  /// In zh, this message translates to:
  /// **'导出日志'**
  String get settingLogExport;

  /// No description provided for @settingLogShare.
  ///
  /// In zh, this message translates to:
  /// **'分享日志'**
  String get settingLogShare;

  /// No description provided for @settingLogEmptyToast.
  ///
  /// In zh, this message translates to:
  /// **'暂无日志，启动器还没有写过日志'**
  String get settingLogEmptyToast;

  /// No description provided for @settingDisplayTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示'**
  String get settingDisplayTitle;

  /// No description provided for @settingDisplaySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕帧率、系统栏与屏幕方向；自动 = 不向系统请求帧率（跟随系统）'**
  String get settingDisplaySubtitle;

  /// No description provided for @settingRefreshRateTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕帧率'**
  String get settingRefreshRateTitle;

  /// No description provided for @settingRefreshRateLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取系统支持的显示模式…'**
  String get settingRefreshRateLoading;

  /// No description provided for @settingRefreshRateDesc.
  ///
  /// In zh, this message translates to:
  /// **'其余档位是系统支持的显示模式，由 flutter_displaymode 直接设置'**
  String get settingRefreshRateDesc;

  /// No description provided for @settingFullscreenTitle.
  ///
  /// In zh, this message translates to:
  /// **'全屏（隐藏状态栏）'**
  String get settingFullscreenTitle;

  /// No description provided for @settingFullscreenDesc.
  ///
  /// In zh, this message translates to:
  /// **'全屏显示启动器，隐藏状态栏与导航栏'**
  String get settingFullscreenDesc;

  /// No description provided for @settingLandscapeLockTitle.
  ///
  /// In zh, this message translates to:
  /// **'横屏锁定'**
  String get settingLandscapeLockTitle;

  /// No description provided for @settingLandscapeLockDesc.
  ///
  /// In zh, this message translates to:
  /// **'开启后仅启动器固定横屏；关闭时跟随手机系统旋转锁（不影响游戏内横竖屏设置）'**
  String get settingLandscapeLockDesc;

  /// No description provided for @resourceTabMods.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get resourceTabMods;

  /// No description provided for @resourceTabPackages.
  ///
  /// In zh, this message translates to:
  /// **'整合包'**
  String get resourceTabPackages;

  /// No description provided for @resourceTabBlueprints.
  ///
  /// In zh, this message translates to:
  /// **'蓝图'**
  String get resourceTabBlueprints;

  /// No description provided for @resourceTabMaps.
  ///
  /// In zh, this message translates to:
  /// **'地图'**
  String get resourceTabMaps;

  /// No description provided for @resourceTabModsSub.
  ///
  /// In zh, this message translates to:
  /// **'浏览社区模组与多源索引'**
  String get resourceTabModsSub;

  /// No description provided for @resourceTabPackagesSub.
  ///
  /// In zh, this message translates to:
  /// **'获取社区整合包与预设配置'**
  String get resourceTabPackagesSub;

  /// No description provided for @resourceTabBlueprintsSub.
  ///
  /// In zh, this message translates to:
  /// **'查找并导入实用工厂蓝图'**
  String get resourceTabBlueprintsSub;

  /// No description provided for @resourceTabMapsSub.
  ///
  /// In zh, this message translates to:
  /// **'探索社区地图与自定义存档'**
  String get resourceTabMapsSub;

  /// No description provided for @homeDockStyleIsland.
  ///
  /// In zh, this message translates to:
  /// **'底部悬浮岛'**
  String get homeDockStyleIsland;

  /// No description provided for @homeDockStyleCornerPod.
  ///
  /// In zh, this message translates to:
  /// **'右下启动舱'**
  String get homeDockStyleCornerPod;

  /// No description provided for @homeDockStyleSplitAnchors.
  ///
  /// In zh, this message translates to:
  /// **'左右双锚点'**
  String get homeDockStyleSplitAnchors;

  /// No description provided for @homeLaunchIdle.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏'**
  String get homeLaunchIdle;

  /// No description provided for @homeLaunchSyncing.
  ///
  /// In zh, this message translates to:
  /// **'同步中...'**
  String get homeLaunchSyncing;

  /// No description provided for @homeLaunchLaunching.
  ///
  /// In zh, this message translates to:
  /// **'启动中...'**
  String get homeLaunchLaunching;

  /// No description provided for @homeLaunchSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已启动成功'**
  String get homeLaunchSuccess;

  /// No description provided for @homeLaunchRunning.
  ///
  /// In zh, this message translates to:
  /// **'运行中...'**
  String get homeLaunchRunning;

  /// No description provided for @homeLaunchError.
  ///
  /// In zh, this message translates to:
  /// **'出了点问题'**
  String get homeLaunchError;

  /// No description provided for @homeSelectVersion.
  ///
  /// In zh, this message translates to:
  /// **'选择版本'**
  String get homeSelectVersion;

  /// No description provided for @homeNoVersionInstalled.
  ///
  /// In zh, this message translates to:
  /// **'还没有安装游戏版本'**
  String get homeNoVersionInstalled;

  /// No description provided for @homeTapToDownload.
  ///
  /// In zh, this message translates to:
  /// **'点此下载 Mindustry'**
  String get homeTapToDownload;

  /// No description provided for @trayShowWindow.
  ///
  /// In zh, this message translates to:
  /// **'显示主窗口'**
  String get trayShowWindow;

  /// No description provided for @trayQuickLaunch.
  ///
  /// In zh, this message translates to:
  /// **'启动最近游玩'**
  String get trayQuickLaunch;

  /// No description provided for @trayStopGame.
  ///
  /// In zh, this message translates to:
  /// **'停止当前游戏'**
  String get trayStopGame;

  /// No description provided for @trayConfirmStopGame.
  ///
  /// In zh, this message translates to:
  /// **'再次点击确认停止游戏'**
  String get trayConfirmStopGame;

  /// No description provided for @trayQuit.
  ///
  /// In zh, this message translates to:
  /// **'退出'**
  String get trayQuit;

  /// No description provided for @commonSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get commonSave;

  /// No description provided for @commonOpen.
  ///
  /// In zh, this message translates to:
  /// **'打开'**
  String get commonOpen;

  /// No description provided for @commonAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get commonAdd;

  /// No description provided for @commonRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除'**
  String get commonRemove;

  /// No description provided for @commonDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get commonDefault;

  /// No description provided for @commonOn.
  ///
  /// In zh, this message translates to:
  /// **'开'**
  String get commonOn;

  /// No description provided for @commonOff.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get commonOff;

  /// No description provided for @commonAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get commonAll;

  /// No description provided for @commonReset.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get commonReset;

  /// No description provided for @commonComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'功能待实现'**
  String get commonComingSoon;

  /// No description provided for @logCopiedSingle.
  ///
  /// In zh, this message translates to:
  /// **'已复制日志'**
  String get logCopiedSingle;

  /// No description provided for @logCopiedCount.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {count} 条日志'**
  String logCopiedCount(int count);

  /// No description provided for @logExportFileType.
  ///
  /// In zh, this message translates to:
  /// **'文本文件'**
  String get logExportFileType;

  /// No description provided for @logExported.
  ///
  /// In zh, this message translates to:
  /// **'日志已导出'**
  String get logExported;

  /// No description provided for @logSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索日志...'**
  String get logSearchHint;

  /// No description provided for @logCopyHint.
  ///
  /// In zh, this message translates to:
  /// **'复制日志'**
  String get logCopyHint;

  /// No description provided for @logExportHint.
  ///
  /// In zh, this message translates to:
  /// **'导出日志'**
  String get logExportHint;

  /// No description provided for @logClearHint.
  ///
  /// In zh, this message translates to:
  /// **'清空日志'**
  String get logClearHint;

  /// No description provided for @logLevelInfo.
  ///
  /// In zh, this message translates to:
  /// **'信息'**
  String get logLevelInfo;

  /// No description provided for @logLevelSuccess.
  ///
  /// In zh, this message translates to:
  /// **'成功'**
  String get logLevelSuccess;

  /// No description provided for @logLevelWarning.
  ///
  /// In zh, this message translates to:
  /// **'警告'**
  String get logLevelWarning;

  /// No description provided for @logLevelError.
  ///
  /// In zh, this message translates to:
  /// **'错误'**
  String get logLevelError;

  /// No description provided for @logEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无运行日志'**
  String get logEmptyTitle;

  /// No description provided for @logEmptyMessage.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏、下载资源或执行任务时将在此记录日志'**
  String get logEmptyMessage;

  /// No description provided for @logNoMatchTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的日志'**
  String get logNoMatchTitle;

  /// No description provided for @logNoMatchMessage.
  ///
  /// In zh, this message translates to:
  /// **'尝试调整搜索关键词或日志级别筛选'**
  String get logNoMatchMessage;

  /// No description provided for @logResetFilters.
  ///
  /// In zh, this message translates to:
  /// **'重置筛选'**
  String get logResetFilters;

  /// No description provided for @launcherSettingNoLogs.
  ///
  /// In zh, this message translates to:
  /// **'暂无日志，启动器还没有写过日志'**
  String get launcherSettingNoLogs;

  /// No description provided for @launcherSettingExportHere.
  ///
  /// In zh, this message translates to:
  /// **'导出到此'**
  String get launcherSettingExportHere;

  /// No description provided for @launcherSettingLogsExportedTitle.
  ///
  /// In zh, this message translates to:
  /// **'日志已导出'**
  String get launcherSettingLogsExportedTitle;

  /// No description provided for @launcherSettingLogsExportedContent.
  ///
  /// In zh, this message translates to:
  /// **'{count} 份日志 → {path}'**
  String launcherSettingLogsExportedContent(int count, String path);

  /// No description provided for @launcherSettingExportFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出失败'**
  String get launcherSettingExportFailedTitle;

  /// No description provided for @launcherSettingExportCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制日志时出错'**
  String get launcherSettingExportCopyFailed;

  /// No description provided for @launcherSettingExportPackFailed.
  ///
  /// In zh, this message translates to:
  /// **'打包日志时出错'**
  String get launcherSettingExportPackFailed;

  /// No description provided for @launcherSettingShareLogTitle.
  ///
  /// In zh, this message translates to:
  /// **'Copper Launcher 日志'**
  String get launcherSettingShareLogTitle;

  /// No description provided for @launcherSettingShareLogText.
  ///
  /// In zh, this message translates to:
  /// **'联机问题日志'**
  String get launcherSettingShareLogText;

  /// No description provided for @launcherSettingShareNotSentTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有分享出去'**
  String get launcherSettingShareNotSentTitle;

  /// No description provided for @launcherSettingShareNotSentContent.
  ///
  /// In zh, this message translates to:
  /// **'日志仍在 {path}'**
  String launcherSettingShareNotSentContent(String path);

  /// No description provided for @launcherSettingShareFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'分享失败'**
  String get launcherSettingShareFailedTitle;

  /// No description provided for @launcherSettingBehaviorTitle.
  ///
  /// In zh, this message translates to:
  /// **'启动器行为'**
  String get launcherSettingBehaviorTitle;

  /// No description provided for @launcherSettingBehaviorSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭窗口、游戏启动与退出时启动器自己做什么'**
  String get launcherSettingBehaviorSubtitle;

  /// No description provided for @launcherSettingOnCloseTitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭窗口时'**
  String get launcherSettingOnCloseTitle;

  /// No description provided for @launcherSettingOnCloseDesc.
  ///
  /// In zh, this message translates to:
  /// **'没有游戏运行时，点击主窗口关闭按钮的行为'**
  String get launcherSettingOnCloseDesc;

  /// No description provided for @launcherSettingCloseExit.
  ///
  /// In zh, this message translates to:
  /// **'关闭启动器'**
  String get launcherSettingCloseExit;

  /// No description provided for @launcherSettingMinimizeTray.
  ///
  /// In zh, this message translates to:
  /// **'最小化到托盘'**
  String get launcherSettingMinimizeTray;

  /// No description provided for @launcherSettingCloseRunningTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏运行时关闭窗口'**
  String get launcherSettingCloseRunningTitle;

  /// No description provided for @launcherSettingCloseRunningDesc.
  ///
  /// In zh, this message translates to:
  /// **'运行中的游戏会先交接给云服务，再按这里的选择处理启动器'**
  String get launcherSettingCloseRunningDesc;

  /// No description provided for @launcherSettingCloseKeepCloud.
  ///
  /// In zh, this message translates to:
  /// **'关闭启动器（保留云服务）'**
  String get launcherSettingCloseKeepCloud;

  /// No description provided for @launcherSettingAfterLaunchTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏启动后'**
  String get launcherSettingAfterLaunchTitle;

  /// No description provided for @launcherSettingAfterLaunchDesc.
  ///
  /// In zh, this message translates to:
  /// **'游戏启动成功后，启动器自己做什么；最小化到托盘时游戏退出后恢复窗口'**
  String get launcherSettingAfterLaunchDesc;

  /// No description provided for @launcherSettingNoAction.
  ///
  /// In zh, this message translates to:
  /// **'无行为'**
  String get launcherSettingNoAction;

  /// No description provided for @launcherSettingMenuFollowTitle.
  ///
  /// In zh, this message translates to:
  /// **'菜单跟随移动'**
  String get launcherSettingMenuFollowTitle;

  /// No description provided for @launcherSettingMenuFollowDesc.
  ///
  /// In zh, this message translates to:
  /// **'同级菜单出现时，原菜单平移到新位置并换内容'**
  String get launcherSettingMenuFollowDesc;

  /// No description provided for @launcherSettingRendererTitle.
  ///
  /// In zh, this message translates to:
  /// **'渲染后端'**
  String get launcherSettingRendererTitle;

  /// No description provided for @launcherSettingRendererDesc.
  ///
  /// In zh, this message translates to:
  /// **'默认 Skia 在桌面大窗口下更流畅；修改后重启启动器生效'**
  String get launcherSettingRendererDesc;

  /// No description provided for @launcherSettingRendererSkia.
  ///
  /// In zh, this message translates to:
  /// **'Skia（默认）'**
  String get launcherSettingRendererSkia;

  /// No description provided for @launcherSettingRendererImpeller.
  ///
  /// In zh, this message translates to:
  /// **'Impeller（实验）'**
  String get launcherSettingRendererImpeller;

  /// No description provided for @launcherSettingRendererSwitched.
  ///
  /// In zh, this message translates to:
  /// **'已切换为 {label}，重启启动器后生效'**
  String launcherSettingRendererSwitched(String label);

  /// No description provided for @launcherSettingShortcutTitle.
  ///
  /// In zh, this message translates to:
  /// **'快捷方式启动'**
  String get launcherSettingShortcutTitle;

  /// No description provided for @launcherSettingShortcutSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'从桌面快捷方式启动的游戏，退出后回到哪里'**
  String get launcherSettingShortcutSubtitle;

  /// No description provided for @launcherSettingShortcutExitTitle.
  ///
  /// In zh, this message translates to:
  /// **'退出游戏后'**
  String get launcherSettingShortcutExitTitle;

  /// No description provided for @launcherSettingShortcutExitDescAndroid.
  ///
  /// In zh, this message translates to:
  /// **'从桌面快捷方式启动的游戏，退出时去哪'**
  String get launcherSettingShortcutExitDescAndroid;

  /// No description provided for @launcherSettingShortcutExitDescDesktop.
  ///
  /// In zh, this message translates to:
  /// **'从桌面快捷方式启动的游戏，退出时去哪（云存档上传完才退出）'**
  String get launcherSettingShortcutExitDescDesktop;

  /// No description provided for @launcherSettingShortcutExitHome.
  ///
  /// In zh, this message translates to:
  /// **'直接回桌面'**
  String get launcherSettingShortcutExitHome;

  /// No description provided for @launcherSettingShortcutExitQuit.
  ///
  /// In zh, this message translates to:
  /// **'直接退出'**
  String get launcherSettingShortcutExitQuit;

  /// No description provided for @launcherSettingShortcutReturnApp.
  ///
  /// In zh, this message translates to:
  /// **'回到启动器'**
  String get launcherSettingShortcutReturnApp;

  /// No description provided for @launcherSettingShortcutBringApp.
  ///
  /// In zh, this message translates to:
  /// **'唤起启动器'**
  String get launcherSettingShortcutBringApp;

  /// No description provided for @launcherSettingShortcutCloudSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'快速启动云同步'**
  String get launcherSettingShortcutCloudSyncTitle;

  /// No description provided for @launcherSettingShortcutCloudSyncDesc.
  ///
  /// In zh, this message translates to:
  /// **'快速启动时先等云同步完成，退出后也自动上传'**
  String get launcherSettingShortcutCloudSyncDesc;

  /// No description provided for @launcherSettingSpecialThemeTitle.
  ///
  /// In zh, this message translates to:
  /// **'特殊主题'**
  String get launcherSettingSpecialThemeTitle;

  /// No description provided for @launcherSettingSpecialThemeDesc.
  ///
  /// In zh, this message translates to:
  /// **'调试期占位，暂未接入'**
  String get launcherSettingSpecialThemeDesc;

  /// No description provided for @launcherSettingDisplayTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示'**
  String get launcherSettingDisplayTitle;

  /// No description provided for @launcherSettingDisplaySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕帧率、系统栏与屏幕方向；自动 = 不向系统请求帧率（跟随系统）'**
  String get launcherSettingDisplaySubtitle;

  /// No description provided for @launcherSettingRefreshRateTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕帧率'**
  String get launcherSettingRefreshRateTitle;

  /// No description provided for @launcherSettingRefreshRateLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取系统支持的显示模式…'**
  String get launcherSettingRefreshRateLoading;

  /// No description provided for @launcherSettingRefreshRateDesc.
  ///
  /// In zh, this message translates to:
  /// **'其余档位是系统支持的显示模式，由 flutter_displaymode 直接设置'**
  String get launcherSettingRefreshRateDesc;

  /// No description provided for @launcherSettingFullscreenTitle.
  ///
  /// In zh, this message translates to:
  /// **'横屏隐藏状态栏'**
  String get launcherSettingFullscreenTitle;

  /// No description provided for @launcherSettingFullscreenDesc.
  ///
  /// In zh, this message translates to:
  /// **'横屏时隐藏状态栏与导航栏；竖屏不可修改'**
  String get launcherSettingFullscreenDesc;

  /// No description provided for @launcherSettingLandscapeTitle.
  ///
  /// In zh, this message translates to:
  /// **'横屏锁定'**
  String get launcherSettingLandscapeTitle;

  /// No description provided for @launcherSettingLandscapeDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅固定启动器为横屏，关闭时跟随系统旋转'**
  String get launcherSettingLandscapeDesc;

  /// No description provided for @launcherSettingBackgroundTitle.
  ///
  /// In zh, this message translates to:
  /// **'背景'**
  String get launcherSettingBackgroundTitle;

  /// No description provided for @launcherSettingBackgroundSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'背景图片预设与自定义'**
  String get launcherSettingBackgroundSubtitle;

  /// No description provided for @launcherSettingLayoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'布局'**
  String get launcherSettingLayoutTitle;

  /// No description provided for @launcherSettingLayoutSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'软件 UI 显示与主页小工具布局设置'**
  String get launcherSettingLayoutSubtitle;

  /// No description provided for @launchSettingSearchingJava.
  ///
  /// In zh, this message translates to:
  /// **'正在搜索 Java…'**
  String get launchSettingSearchingJava;

  /// No description provided for @launchSettingSearchJavaTitle.
  ///
  /// In zh, this message translates to:
  /// **'搜索 Java'**
  String get launchSettingSearchJavaTitle;

  /// No description provided for @launchSettingSearchJavaEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有找到可用的 Java：可手动添加'**
  String get launchSettingSearchJavaEmpty;

  /// No description provided for @launchSettingSearchJavaFound.
  ///
  /// In zh, this message translates to:
  /// **'共找到可用 Java：{count} 个'**
  String launchSettingSearchJavaFound(int count);

  /// No description provided for @launchSettingAddJavaFailTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加失败'**
  String get launchSettingAddJavaFailTitle;

  /// No description provided for @launchSettingAddJavaNotJava.
  ///
  /// In zh, this message translates to:
  /// **'该文件不是 Java'**
  String get launchSettingAddJavaNotJava;

  /// No description provided for @launchSettingAddJavaSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已添加 Java {version}'**
  String launchSettingAddJavaSuccess(String version);

  /// No description provided for @launchSettingOptionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'启动选项'**
  String get launchSettingOptionsTitle;

  /// No description provided for @launchSettingOptionsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'下载与导入游戏时的默认隔离、窗口大小与 Java 运行时'**
  String get launchSettingOptionsSubtitle;

  /// No description provided for @launchSettingIsolationTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏默认隔离设置'**
  String get launchSettingIsolationTitle;

  /// No description provided for @launchSettingIsolationDesc.
  ///
  /// In zh, this message translates to:
  /// **'在下载或导入游戏时，给游戏的默认隔离设置；一项都不选就是不隔离'**
  String get launchSettingIsolationDesc;

  /// No description provided for @launchSettingIsolationNone.
  ///
  /// In zh, this message translates to:
  /// **'无隔离'**
  String get launchSettingIsolationNone;

  /// No description provided for @launchSettingEditionBe.
  ///
  /// In zh, this message translates to:
  /// **'预览版'**
  String get launchSettingEditionBe;

  /// No description provided for @launchSettingEditionRelease.
  ///
  /// In zh, this message translates to:
  /// **'正式版'**
  String get launchSettingEditionRelease;

  /// No description provided for @launchSettingWindowDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get launchSettingWindowDefault;

  /// No description provided for @launchSettingWindowMaximized.
  ///
  /// In zh, this message translates to:
  /// **'最大化'**
  String get launchSettingWindowMaximized;

  /// No description provided for @launchSettingWindowFullscreen.
  ///
  /// In zh, this message translates to:
  /// **'全屏'**
  String get launchSettingWindowFullscreen;

  /// No description provided for @launchSettingWindowCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get launchSettingWindowCustom;

  /// No description provided for @launchSettingWindowSizeTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏窗口大小'**
  String get launchSettingWindowSizeTitle;

  /// No description provided for @launchSettingWindowSizeDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏时窗口怎么摆放；默认用游戏自己的窗口，选自定义后可以填具体尺寸'**
  String get launchSettingWindowSizeDesc;

  /// No description provided for @launchSettingCustomWindowTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义窗口大小'**
  String get launchSettingCustomWindowTitle;

  /// No description provided for @launchSettingCustomWindowDesc.
  ///
  /// In zh, this message translates to:
  /// **'宽 × 高（像素），最小 320 × 160'**
  String get launchSettingCustomWindowDesc;

  /// No description provided for @launchSettingWidthHint.
  ///
  /// In zh, this message translates to:
  /// **'宽度'**
  String get launchSettingWidthHint;

  /// No description provided for @launchSettingHeightHint.
  ///
  /// In zh, this message translates to:
  /// **'高度'**
  String get launchSettingHeightHint;

  /// No description provided for @launchSettingJavaTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏 Java'**
  String get launchSettingJavaTitle;

  /// No description provided for @launchSettingJavaDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动器全局使用的 Java；版本设置里可以给单个版本单独指定'**
  String get launchSettingJavaDesc;

  /// No description provided for @launchSettingJavaAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动选择合适的 Java'**
  String get launchSettingJavaAuto;

  /// No description provided for @launchSettingJavaUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知版本'**
  String get launchSettingJavaUnknown;

  /// No description provided for @launchSettingJavaDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载 Java'**
  String get launchSettingJavaDownload;

  /// No description provided for @launchSettingJavaAddManual.
  ///
  /// In zh, this message translates to:
  /// **'手动添加'**
  String get launchSettingJavaAddManual;

  /// No description provided for @launchSettingJavaAutoSearch.
  ///
  /// In zh, this message translates to:
  /// **'自动搜索'**
  String get launchSettingJavaAutoSearch;

  /// No description provided for @launchSettingMemoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏内存'**
  String get launchSettingMemoryTitle;

  /// No description provided for @launchSettingMemorySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自动分配会按可用内存和模组体积估算，也可以手动指定上限'**
  String get launchSettingMemorySubtitle;

  /// No description provided for @launchSettingMemoryAutoTitle.
  ///
  /// In zh, this message translates to:
  /// **'内存自动分配'**
  String get launchSettingMemoryAutoTitle;

  /// No description provided for @launchSettingMemoryAutoDesc.
  ///
  /// In zh, this message translates to:
  /// **'按当前可用内存与已启用模组体积估算一个合适值'**
  String get launchSettingMemoryAutoDesc;

  /// No description provided for @launchSettingMemoryLimitTitle.
  ///
  /// In zh, this message translates to:
  /// **'内存上限'**
  String get launchSettingMemoryLimitTitle;

  /// No description provided for @launchSettingMemoryExceedWarning.
  ///
  /// In zh, this message translates to:
  /// **'当前可用内存仅 {freeGb} GB，分配值已超过可用内存'**
  String launchSettingMemoryExceedWarning(String freeGb);

  /// No description provided for @launchSettingGpuTitle.
  ///
  /// In zh, this message translates to:
  /// **'使用高性能显卡'**
  String get launchSettingGpuTitle;

  /// No description provided for @launchSettingGpuDesc.
  ///
  /// In zh, this message translates to:
  /// **'让系统优先用独立显卡跑游戏'**
  String get launchSettingGpuDesc;

  /// No description provided for @launchSettingSteamTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动唤醒 Steam'**
  String get launchSettingSteamTitle;

  /// No description provided for @launchSettingSteamDesc.
  ///
  /// In zh, this message translates to:
  /// **'Steam 没在跑时先启动并登录，否则游戏拿不到 Steam API'**
  String get launchSettingSteamDesc;

  /// No description provided for @launchSettingMultiInstanceTitle.
  ///
  /// In zh, this message translates to:
  /// **'多游戏运行'**
  String get launchSettingMultiInstanceTitle;

  /// No description provided for @launchSettingMultiInstanceDesc.
  ///
  /// In zh, this message translates to:
  /// **'允许同时运行多个数据目录不同的版本'**
  String get launchSettingMultiInstanceDesc;

  /// No description provided for @launchSettingJvmArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 虚拟机参数'**
  String get launchSettingJvmArgsTitle;

  /// No description provided for @launchSettingJvmArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'额外传给 Java 虚拟机的启动参数；留空使用默认参数'**
  String get launchSettingJvmArgsDesc;

  /// No description provided for @launchSettingJvmArgsHint.
  ///
  /// In zh, this message translates to:
  /// **'留空使用默认参数'**
  String get launchSettingJvmArgsHint;

  /// No description provided for @launchSettingAdvancedTitle.
  ///
  /// In zh, this message translates to:
  /// **'高级选项'**
  String get launchSettingAdvancedTitle;

  /// No description provided for @launchSettingAdvancedSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'显卡、Steam 唤醒与启动参数'**
  String get launchSettingAdvancedSubtitle;

  /// No description provided for @launchSettingMobileRuntimeTitle.
  ///
  /// In zh, this message translates to:
  /// **'移动端运行环境'**
  String get launchSettingMobileRuntimeTitle;

  /// No description provided for @launchSettingMobileRuntimeChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查…'**
  String get launchSettingMobileRuntimeChecking;

  /// No description provided for @launchSettingMobileRuntimeReady.
  ///
  /// In zh, this message translates to:
  /// **'已就绪（{size}）'**
  String launchSettingMobileRuntimeReady(String size);

  /// No description provided for @launchSettingMobileRuntimeIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'不齐，点开装齐'**
  String get launchSettingMobileRuntimeIncomplete;

  /// No description provided for @launchSettingMobileRuntimeCardSub.
  ///
  /// In zh, this message translates to:
  /// **'管理 ART / JVM 后端、加载器与原生库'**
  String get launchSettingMobileRuntimeCardSub;

  /// No description provided for @mrJvmArgsCardSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'传给内置 JVM 的附加启动参数'**
  String get mrJvmArgsCardSubtitle;

  /// No description provided for @launchSettingPerVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本专属设置'**
  String get launchSettingPerVersionTitle;

  /// No description provided for @launchSettingPerVersionSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'这些是全局默认值，单个版本可以单独覆盖'**
  String get launchSettingPerVersionSubtitle;

  /// No description provided for @launchSettingOpenVersionSettingTitle.
  ///
  /// In zh, this message translates to:
  /// **'转到单独版本设置'**
  String get launchSettingOpenVersionSettingTitle;

  /// No description provided for @launchSettingOpenVersionSettingDesc.
  ///
  /// In zh, this message translates to:
  /// **'按版本单独调整启动参数、内存、模组与云存档'**
  String get launchSettingOpenVersionSettingDesc;

  /// No description provided for @gameSettingOverrideTitle.
  ///
  /// In zh, this message translates to:
  /// **'启动时覆盖游戏内部设置'**
  String get gameSettingOverrideTitle;

  /// No description provided for @gameSettingOverrideDesc.
  ///
  /// In zh, this message translates to:
  /// **'关闭时保留各版本自己的游戏设置；开启后，下方修改过的内容会在启动时写入游戏'**
  String get gameSettingOverrideDesc;

  /// No description provided for @gameSettingTargetVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑版本'**
  String get gameSettingTargetVersionTitle;

  /// No description provided for @gameSettingTargetVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'设置按版本保存；默认跟随启动器当前选中的版本'**
  String get gameSettingTargetVersionDesc;

  /// No description provided for @gameSettingFollowSelected.
  ///
  /// In zh, this message translates to:
  /// **'跟随选中版本'**
  String get gameSettingFollowSelected;

  /// No description provided for @gameSettingSectionVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get gameSettingSectionVersion;

  /// No description provided for @gameSettingSectionOverride.
  ///
  /// In zh, this message translates to:
  /// **'覆盖'**
  String get gameSettingSectionOverride;

  /// No description provided for @gameSettingSectionVersionSub.
  ///
  /// In zh, this message translates to:
  /// **'键位直接写进这个版本的游戏设置文件'**
  String get gameSettingSectionVersionSub;

  /// No description provided for @gameSettingSectionOverrideSub.
  ///
  /// In zh, this message translates to:
  /// **'开启后，启动任意版本都会应用下方已覆盖的设置'**
  String get gameSettingSectionOverrideSub;

  /// No description provided for @gameSettingKeybindTitle.
  ///
  /// In zh, this message translates to:
  /// **'键位'**
  String get gameSettingKeybindTitle;

  /// No description provided for @gameSettingKeybindSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'改动直接写入这个数据目录的 settings.bin，游戏下次启动生效'**
  String get gameSettingKeybindSubtitle;

  /// No description provided for @gameSettingKeybindUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前版本不支持键位编辑'**
  String get gameSettingKeybindUnsupported;

  /// No description provided for @gameSettingCategoryEmptySub.
  ///
  /// In zh, this message translates to:
  /// **'这个分类下没有可设置的项'**
  String get gameSettingCategoryEmptySub;

  /// No description provided for @gameSettingCategoryEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'换个分类看看，或先选择一个支持适配数据的版本'**
  String get gameSettingCategoryEmptyBody;

  /// No description provided for @gameSettingCategoryCountSub.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项设置，改动会在游戏下次启动时生效'**
  String gameSettingCategoryCountSub(int count);

  /// No description provided for @gameSettingGameDefault.
  ///
  /// In zh, this message translates to:
  /// **'游戏默认'**
  String get gameSettingGameDefault;

  /// No description provided for @gameSettingKeepGame.
  ///
  /// In zh, this message translates to:
  /// **'不覆盖'**
  String get gameSettingKeepGame;

  /// No description provided for @gameSettingDoOverride.
  ///
  /// In zh, this message translates to:
  /// **'覆盖'**
  String get gameSettingDoOverride;

  /// No description provided for @gameSettingPreviewVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'参考版本'**
  String get gameSettingPreviewVersionTitle;

  /// No description provided for @gameSettingPreviewVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'读取该版本当前的游戏设置作为对照与导入来源；下方覆盖项对所有版本生效'**
  String get gameSettingPreviewVersionDesc;

  /// No description provided for @gameSettingImportFromVersion.
  ///
  /// In zh, this message translates to:
  /// **'从 {version} 导入当前设置'**
  String gameSettingImportFromVersion(String version);

  /// No description provided for @gameSettingClearAllOverrides.
  ///
  /// In zh, this message translates to:
  /// **'恢复全部默认 ({count})'**
  String gameSettingClearAllOverrides(int count);

  /// No description provided for @gameSettingImportedToast.
  ///
  /// In zh, this message translates to:
  /// **'已从 {version} 导入 {count} 项设置'**
  String gameSettingImportedToast(String version, int count);

  /// No description provided for @gameSettingImportEmptyToast.
  ///
  /// In zh, this message translates to:
  /// **'{version} 的游戏设置文件中暂无可导入项'**
  String gameSettingImportEmptyToast(String version);

  /// No description provided for @gameSettingClearedToast.
  ///
  /// In zh, this message translates to:
  /// **'已恢复 {count} 项为跟随游戏默认'**
  String gameSettingClearedToast(int count);

  /// No description provided for @gameSettingOverrideOffNotice.
  ///
  /// In zh, this message translates to:
  /// **'总开关未开启，下方仅预览游戏当前值；开启后即可编辑并在启动时生效'**
  String get gameSettingOverrideOffNotice;

  /// No description provided for @gameSettingOverrideOffSavedNotice.
  ///
  /// In zh, this message translates to:
  /// **'已暂存 {count} 项覆盖，但总开关未开启，启动游戏时不会写入'**
  String gameSettingOverrideOffSavedNotice(int count);

  /// No description provided for @gameSettingEnableNow.
  ///
  /// In zh, this message translates to:
  /// **'立即开启'**
  String get gameSettingEnableNow;

  /// No description provided for @gameSettingSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索设置名称或说明…'**
  String get gameSettingSearchHint;

  /// No description provided for @gameSettingOnlyOverridden.
  ///
  /// In zh, this message translates to:
  /// **'仅看已修改'**
  String get gameSettingOnlyOverridden;

  /// No description provided for @gameSettingOnlyOverriddenCount.
  ///
  /// In zh, this message translates to:
  /// **'仅看已修改 ({count})'**
  String gameSettingOnlyOverriddenCount(int count);

  /// No description provided for @gameSettingOverriddenSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'已修改的设置'**
  String get gameSettingOverriddenSectionTitle;

  /// No description provided for @gameSettingFilteredSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'筛选结果'**
  String get gameSettingFilteredSectionTitle;

  /// No description provided for @gameSettingFilteredCountSub.
  ///
  /// In zh, this message translates to:
  /// **'跨全部分类共找到 {count} 项'**
  String gameSettingFilteredCountSub(int count);

  /// No description provided for @gameSettingNoOverridesTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有修改过任何设置'**
  String get gameSettingNoOverridesTitle;

  /// No description provided for @gameSettingNoOverridesDesc.
  ///
  /// In zh, this message translates to:
  /// **'开启上方开关后直接调整任意项，或从当前版本一键导入'**
  String get gameSettingNoOverridesDesc;

  /// No description provided for @gameSettingNoMatchTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的设置项'**
  String get gameSettingNoMatchTitle;

  /// No description provided for @gameSettingNoMatchDesc.
  ///
  /// In zh, this message translates to:
  /// **'换个关键词试试，或清除筛选查看全部分类'**
  String get gameSettingNoMatchDesc;

  /// No description provided for @gameSettingClearFilter.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get gameSettingClearFilter;

  /// No description provided for @gameSettingOverriddenBadge.
  ///
  /// In zh, this message translates to:
  /// **'已覆盖'**
  String get gameSettingOverriddenBadge;

  /// No description provided for @gameSettingResetToGame.
  ///
  /// In zh, this message translates to:
  /// **'还原为跟随游戏'**
  String get gameSettingResetToGame;

  /// No description provided for @keybindSaveFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'保存键位失败'**
  String get keybindSaveFailedTitle;

  /// No description provided for @keybindSaveFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'写入 settings.bin 失败，键位没有改动'**
  String get keybindSaveFailedContent;

  /// No description provided for @keybindCaptureHint.
  ///
  /// In zh, this message translates to:
  /// **'键盘键、鼠标键、滚轮都可以；想取消请点下面的按钮'**
  String get keybindCaptureHint;

  /// No description provided for @keybindAxisPositive.
  ///
  /// In zh, this message translates to:
  /// **'正方向'**
  String get keybindAxisPositive;

  /// No description provided for @keybindAxisNegative.
  ///
  /// In zh, this message translates to:
  /// **'负方向'**
  String get keybindAxisNegative;

  /// No description provided for @keybindCodeFallback.
  ///
  /// In zh, this message translates to:
  /// **'键码 {code}'**
  String keybindCodeFallback(int code);

  /// No description provided for @keybindMobileNotice.
  ///
  /// In zh, this message translates to:
  /// **'移动端大多数键位无法使用'**
  String get keybindMobileNotice;

  /// No description provided for @keybindNewFileNotice.
  ///
  /// In zh, this message translates to:
  /// **'还没有这个文件，改键位会新建一份'**
  String get keybindNewFileNotice;

  /// No description provided for @keybindUnreadableError.
  ///
  /// In zh, this message translates to:
  /// **'settings.bin 读不出来，暂不能改键位'**
  String get keybindUnreadableError;

  /// No description provided for @keybindResetAll.
  ///
  /// In zh, this message translates to:
  /// **'全部恢复默认'**
  String get keybindResetAll;

  /// No description provided for @keybindResetAllHint.
  ///
  /// In zh, this message translates to:
  /// **'把 {count} 个键位都恢复成游戏默认值，改动会写进 settings.bin'**
  String keybindResetAllHint(int count);

  /// No description provided for @keybindResetAllConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认恢复默认'**
  String get keybindResetAllConfirm;

  /// No description provided for @keybindResetSingleHint.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get keybindResetSingleHint;

  /// No description provided for @keyCaptureInvalidKey.
  ///
  /// In zh, this message translates to:
  /// **'这个键不能绑定，换一个试试'**
  String get keyCaptureInvalidKey;

  /// No description provided for @keyCaptureTitle.
  ///
  /// In zh, this message translates to:
  /// **'重新绑定'**
  String get keyCaptureTitle;

  /// No description provided for @keyCapturePrompt.
  ///
  /// In zh, this message translates to:
  /// **'请按一个键'**
  String get keyCapturePrompt;

  /// No description provided for @keyCaptureDefaultHint.
  ///
  /// In zh, this message translates to:
  /// **'键盘键、鼠标键、滚轮都可以'**
  String get keyCaptureDefaultHint;

  /// No description provided for @downloadSettingNodesFetched.
  ///
  /// In zh, this message translates to:
  /// **'已拉取并预检社区节点'**
  String get downloadSettingNodesFetched;

  /// No description provided for @downloadSettingInvalidNode.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的镜像节点地址'**
  String get downloadSettingInvalidNode;

  /// No description provided for @downloadSettingDuplicateNode.
  ///
  /// In zh, this message translates to:
  /// **'该节点已存在'**
  String get downloadSettingDuplicateNode;

  /// No description provided for @downloadSettingNodeAdded.
  ///
  /// In zh, this message translates to:
  /// **'已添加节点：{node}'**
  String downloadSettingNodeAdded(String node);

  /// No description provided for @downloadSettingTesting.
  ///
  /// In zh, this message translates to:
  /// **'测速中...'**
  String get downloadSettingTesting;

  /// No description provided for @downloadSettingUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'不可用'**
  String get downloadSettingUnavailable;

  /// No description provided for @downloadSettingTapToTest.
  ///
  /// In zh, this message translates to:
  /// **'点击测速'**
  String get downloadSettingTapToTest;

  /// No description provided for @downloadSettingUnlimited.
  ///
  /// In zh, this message translates to:
  /// **'不限速'**
  String get downloadSettingUnlimited;

  /// No description provided for @downloadSettingSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get downloadSettingSectionTitle;

  /// No description provided for @downloadSettingSectionSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'速度、线程与本体下载来源'**
  String get downloadSettingSectionSubtitle;

  /// No description provided for @downloadSettingSpeedLimitTitle.
  ///
  /// In zh, this message translates to:
  /// **'限速'**
  String get downloadSettingSpeedLimitTitle;

  /// No description provided for @downloadSettingThreadsTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载线程数'**
  String get downloadSettingThreadsTitle;

  /// No description provided for @downloadSettingThreadsValue.
  ///
  /// In zh, this message translates to:
  /// **'{count} 线程'**
  String downloadSettingThreadsValue(int count);

  /// No description provided for @downloadSettingGameSourceTitle.
  ///
  /// In zh, this message translates to:
  /// **'本体下载来源'**
  String get downloadSettingGameSourceTitle;

  /// No description provided for @downloadSettingGameSourceDesc.
  ///
  /// In zh, this message translates to:
  /// **'国内源支持分块与 sha256 校验，通常更快；选「只用」时版本列表也只列那边有的版本'**
  String get downloadSettingGameSourceDesc;

  /// No description provided for @downloadSettingSourceCnFirst.
  ///
  /// In zh, this message translates to:
  /// **'优先国内源'**
  String get downloadSettingSourceCnFirst;

  /// No description provided for @downloadSettingSourceOfficialFirst.
  ///
  /// In zh, this message translates to:
  /// **'优先官方源'**
  String get downloadSettingSourceOfficialFirst;

  /// No description provided for @downloadSettingSourceCnOnly.
  ///
  /// In zh, this message translates to:
  /// **'只用国内源'**
  String get downloadSettingSourceCnOnly;

  /// No description provided for @downloadSettingSourceOfficialOnly.
  ///
  /// In zh, this message translates to:
  /// **'只用官方源'**
  String get downloadSettingSourceOfficialOnly;

  /// No description provided for @downloadSettingGithubTokenTitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 访问 Token'**
  String get downloadSettingGithubTokenTitle;

  /// No description provided for @downloadSettingGithubTokenDesc.
  ///
  /// In zh, this message translates to:
  /// **'可选；填了可以提高 GitHub API 的请求限额'**
  String get downloadSettingGithubTokenDesc;

  /// No description provided for @downloadSettingGithubTokenHint.
  ///
  /// In zh, this message translates to:
  /// **'不填则匿名请求'**
  String get downloadSettingGithubTokenHint;

  /// No description provided for @downloadSettingProxySectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'HTTP 代理'**
  String get downloadSettingProxySectionTitle;

  /// No description provided for @downloadSettingProxySectionSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'下载与 GitHub 请求走的代理'**
  String get downloadSettingProxySectionSubtitle;

  /// No description provided for @downloadSettingProxyModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'代理方式'**
  String get downloadSettingProxyModeTitle;

  /// No description provided for @downloadSettingProxyModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'自定义时填地址与端口，留空按系统代理处理'**
  String get downloadSettingProxyModeDesc;

  /// No description provided for @downloadSettingProxySystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get downloadSettingProxySystem;

  /// No description provided for @downloadSettingProxyCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get downloadSettingProxyCustom;

  /// No description provided for @downloadSettingProxyOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get downloadSettingProxyOff;

  /// No description provided for @downloadSettingProxyHostTitle.
  ///
  /// In zh, this message translates to:
  /// **'代理地址'**
  String get downloadSettingProxyHostTitle;

  /// No description provided for @downloadSettingProxyHostDesc.
  ///
  /// In zh, this message translates to:
  /// **'自定义代理的主机名或 IP'**
  String get downloadSettingProxyHostDesc;

  /// No description provided for @downloadSettingProxyPortTitle.
  ///
  /// In zh, this message translates to:
  /// **'端口'**
  String get downloadSettingProxyPortTitle;

  /// No description provided for @downloadSettingProxyPortDesc.
  ///
  /// In zh, this message translates to:
  /// **'自定义代理的端口号'**
  String get downloadSettingProxyPortDesc;

  /// No description provided for @downloadSettingProxyUserTitle.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get downloadSettingProxyUserTitle;

  /// No description provided for @downloadSettingProxyUserDesc.
  ///
  /// In zh, this message translates to:
  /// **'可选，代理需要认证时填'**
  String get downloadSettingProxyUserDesc;

  /// No description provided for @downloadSettingProxyPassTitle.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get downloadSettingProxyPassTitle;

  /// No description provided for @downloadSettingProxyPassDesc.
  ///
  /// In zh, this message translates to:
  /// **'可选，代理需要认证时填'**
  String get downloadSettingProxyPassDesc;

  /// No description provided for @downloadSettingMirrorSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 镜像加速'**
  String get downloadSettingMirrorSectionTitle;

  /// No description provided for @downloadSettingMirrorSectionSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 请求优先走哪条路'**
  String get downloadSettingMirrorSectionSubtitle;

  /// No description provided for @downloadSettingMirrorEnableTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用镜像加速'**
  String get downloadSettingMirrorEnableTitle;

  /// No description provided for @downloadSettingMirrorEnableDesc.
  ///
  /// In zh, this message translates to:
  /// **'关闭后所有 GitHub 请求直连官方源'**
  String get downloadSettingMirrorEnableDesc;

  /// No description provided for @downloadSettingMirrorStrategyTitle.
  ///
  /// In zh, this message translates to:
  /// **'镜像策略'**
  String get downloadSettingMirrorStrategyTitle;

  /// No description provided for @downloadSettingMirrorStrategyDesc.
  ///
  /// In zh, this message translates to:
  /// **'优先镜像时先试节点，失败回退官方源'**
  String get downloadSettingMirrorStrategyDesc;

  /// No description provided for @downloadSettingMirrorFirst.
  ///
  /// In zh, this message translates to:
  /// **'优先镜像'**
  String get downloadSettingMirrorFirst;

  /// No description provided for @downloadSettingNodeStats.
  ///
  /// In zh, this message translates to:
  /// **'预设节点 {preset} 个，自定义节点 {custom} 个'**
  String downloadSettingNodeStats(int preset, int custom);

  /// No description provided for @downloadSettingFetching.
  ///
  /// In zh, this message translates to:
  /// **'拉取中...'**
  String get downloadSettingFetching;

  /// No description provided for @downloadSettingFetchNodes.
  ///
  /// In zh, this message translates to:
  /// **'拉取节点'**
  String get downloadSettingFetchNodes;

  /// No description provided for @downloadSettingTestAll.
  ///
  /// In zh, this message translates to:
  /// **'全部测速'**
  String get downloadSettingTestAll;

  /// No description provided for @downloadSettingNodePrefixLabel.
  ///
  /// In zh, this message translates to:
  /// **'节点前缀'**
  String get downloadSettingNodePrefixLabel;

  /// No description provided for @downloadSettingAddCustomNode.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义'**
  String get downloadSettingAddCustomNode;

  /// No description provided for @downloadSettingNoNodesTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无节点'**
  String get downloadSettingNoNodesTitle;

  /// No description provided for @downloadSettingNoNodesMessage.
  ///
  /// In zh, this message translates to:
  /// **'可点击「拉取节点」或添加自定义节点'**
  String get downloadSettingNoNodesMessage;

  /// No description provided for @downloadSettingRemoveNodeHint.
  ///
  /// In zh, this message translates to:
  /// **'移除节点'**
  String get downloadSettingRemoveNodeHint;

  /// No description provided for @aboutSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'关于启动器'**
  String get aboutSectionTitle;

  /// No description provided for @aboutSectionSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'版本与作者'**
  String get aboutSectionSubtitle;

  /// No description provided for @aboutVersionLine.
  ///
  /// In zh, this message translates to:
  /// **'版本：{version} (Build {build})'**
  String aboutVersionLine(String version, String build);

  /// No description provided for @aboutAuthorLauncher.
  ///
  /// In zh, this message translates to:
  /// **'Copper Launcher 开发者'**
  String get aboutAuthorLauncher;

  /// No description provided for @aboutAuthorLoader.
  ///
  /// In zh, this message translates to:
  /// **'Copper Loader 开发者'**
  String get aboutAuthorLoader;

  /// No description provided for @aboutCheckUpdate.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get aboutCheckUpdate;

  /// No description provided for @aboutRepository.
  ///
  /// In zh, this message translates to:
  /// **'项目仓库'**
  String get aboutRepository;

  /// No description provided for @aboutViewLicenses.
  ///
  /// In zh, this message translates to:
  /// **'查看开源许可'**
  String get aboutViewLicenses;

  /// No description provided for @aboutCreditsTitle.
  ///
  /// In zh, this message translates to:
  /// **'鸣谢'**
  String get aboutCreditsTitle;

  /// No description provided for @aboutCreditsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'本项目依赖的第三方资源'**
  String get aboutCreditsSubtitle;

  /// No description provided for @aboutCreditGame.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体'**
  String get aboutCreditGame;

  /// No description provided for @aboutCreditMaps.
  ///
  /// In zh, this message translates to:
  /// **'地图站资源'**
  String get aboutCreditMaps;

  /// No description provided for @aboutCreditMirrorsTitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 镜像节点提供者'**
  String get aboutCreditMirrorsTitle;

  /// No description provided for @aboutCreditMirrorsSub.
  ///
  /// In zh, this message translates to:
  /// **'加速下载'**
  String get aboutCreditMirrorsSub;

  /// No description provided for @aboutCreditMdtbbsTitle.
  ///
  /// In zh, this message translates to:
  /// **'国内论坛 MDTBBS'**
  String get aboutCreditMdtbbsTitle;

  /// No description provided for @aboutCreditMdtbbsSub.
  ///
  /// In zh, this message translates to:
  /// **'Mindustry 中文玩家社区与讨论论坛，提供国内下载节点、模组与地图资源交流及联机互助'**
  String get aboutCreditMdtbbsSub;

  /// No description provided for @aboutCreditAndroidBridgeTitle.
  ///
  /// In zh, this message translates to:
  /// **'mindustry-oxygen-core'**
  String get aboutCreditAndroidBridgeTitle;

  /// No description provided for @aboutCreditAndroidBridgeSub.
  ///
  /// In zh, this message translates to:
  /// **'安卓运行桥核心实现的主要参考仓库（EmmmM9O/mindustry-oxygen-core）'**
  String get aboutCreditAndroidBridgeSub;

  /// No description provided for @aboutSponsorsTitle.
  ///
  /// In zh, this message translates to:
  /// **'赞助名单'**
  String get aboutSponsorsTitle;

  /// No description provided for @aboutSponsorsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无赞助名单'**
  String get aboutSponsorsEmpty;

  /// No description provided for @aboutJoinUsTitle.
  ///
  /// In zh, this message translates to:
  /// **'加入我们'**
  String get aboutJoinUsTitle;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In zh, this message translates to:
  /// **'许可证'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutLicenseSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开源协议'**
  String get aboutLicenseSubtitle;

  /// No description provided for @aboutLicenseMit.
  ///
  /// In zh, this message translates to:
  /// **'本项目基于 MIT 许可证开源'**
  String get aboutLicenseMit;

  /// No description provided for @aboutChannelRelease.
  ///
  /// In zh, this message translates to:
  /// **'正式'**
  String get aboutChannelRelease;

  /// No description provided for @aboutChannelBeta.
  ///
  /// In zh, this message translates to:
  /// **'公测'**
  String get aboutChannelBeta;

  /// No description provided for @aboutChannelAlpha.
  ///
  /// In zh, this message translates to:
  /// **'内测'**
  String get aboutChannelAlpha;

  /// No description provided for @aboutUpdateChannelTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新通道'**
  String get aboutUpdateChannelTitle;

  /// No description provided for @aboutUpdateChannelSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择检查更新时接收的版本通道'**
  String get aboutUpdateChannelSubtitle;

  /// No description provided for @aboutUpdateChannelCurrentInstalled.
  ///
  /// In zh, this message translates to:
  /// **'当前安装'**
  String get aboutUpdateChannelCurrentInstalled;

  /// No description provided for @aboutUpdateChannelReleaseDesc.
  ///
  /// In zh, this message translates to:
  /// **'经过完整测试的稳定版本，更新频率较低，适合日常长期使用'**
  String get aboutUpdateChannelReleaseDesc;

  /// No description provided for @aboutUpdateChannelBetaDesc.
  ///
  /// In zh, this message translates to:
  /// **'抢先体验即将发布的新特性与修复，整体较稳定，偶发小问题；可同时接收正式版更新'**
  String get aboutUpdateChannelBetaDesc;

  /// No description provided for @aboutUpdateChannelAlphaDesc.
  ///
  /// In zh, this message translates to:
  /// **'第一时间获取最新功能与实验改动，更新最频繁，可能不稳定；可接收全部通道更新'**
  String get aboutUpdateChannelAlphaDesc;

  /// No description provided for @updateDialogChannelLine.
  ///
  /// In zh, this message translates to:
  /// **'更新通道：{channel}'**
  String updateDialogChannelLine(String channel);

  /// No description provided for @helpTitle.
  ///
  /// In zh, this message translates to:
  /// **'帮助'**
  String get helpTitle;

  /// No description provided for @licenseUnattributed.
  ///
  /// In zh, this message translates to:
  /// **'（未标注）'**
  String get licenseUnattributed;

  /// No description provided for @licenseLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取开源许可…'**
  String get licenseLoading;

  /// No description provided for @licenseThisProjectTitle.
  ///
  /// In zh, this message translates to:
  /// **'本项目'**
  String get licenseThisProjectTitle;

  /// No description provided for @licenseThisProjectSub.
  ///
  /// In zh, this message translates to:
  /// **'Copper Launcher 的开源协议'**
  String get licenseThisProjectSub;

  /// No description provided for @licenseThisProjectMit.
  ///
  /// In zh, this message translates to:
  /// **'Copper Launcher 基于 MIT 许可证开源'**
  String get licenseThisProjectMit;

  /// No description provided for @licenseViewFile.
  ///
  /// In zh, this message translates to:
  /// **'查看 LICENSE'**
  String get licenseViewFile;

  /// No description provided for @licenseThirdPartyTitle.
  ///
  /// In zh, this message translates to:
  /// **'第三方开源许可'**
  String get licenseThirdPartyTitle;

  /// No description provided for @licensePackageCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个包'**
  String licensePackageCount(int count);

  /// No description provided for @licenseMergeNotice.
  ///
  /// In zh, this message translates to:
  /// **'展开条目查看各包的许可正文；同一份许可文本的多个包已合并成一行'**
  String get licenseMergeNotice;

  /// No description provided for @licenseEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有可展示的许可条目'**
  String get licenseEmptyTitle;

  /// No description provided for @licenseEmptyMessage.
  ///
  /// In zh, this message translates to:
  /// **'构建产物里没有注册任何许可文本'**
  String get licenseEmptyMessage;

  /// No description provided for @licenseEntryCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 份许可'**
  String licenseEntryCount(int count);

  /// No description provided for @commonDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get commonDone;

  /// No description provided for @commonRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get commonRefresh;

  /// No description provided for @commonDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get commonDownload;

  /// No description provided for @commonDownloaded.
  ///
  /// In zh, this message translates to:
  /// **'已下载'**
  String get commonDownloaded;

  /// No description provided for @commonCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建'**
  String get commonCreate;

  /// No description provided for @commonLater.
  ///
  /// In zh, this message translates to:
  /// **'稍后'**
  String get commonLater;

  /// No description provided for @commonCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get commonCustom;

  /// No description provided for @commonCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前'**
  String get commonCurrent;

  /// No description provided for @commonLatest.
  ///
  /// In zh, this message translates to:
  /// **'最新'**
  String get commonLatest;

  /// No description provided for @commonOpenFolder.
  ///
  /// In zh, this message translates to:
  /// **'打开目录'**
  String get commonOpenFolder;

  /// No description provided for @commonClearFilters.
  ///
  /// In zh, this message translates to:
  /// **'清空筛选'**
  String get commonClearFilters;

  /// No description provided for @homeBoardRecentPlay.
  ///
  /// In zh, this message translates to:
  /// **'最近游玩'**
  String get homeBoardRecentPlay;

  /// No description provided for @homeBoardOnlineStatus.
  ///
  /// In zh, this message translates to:
  /// **'联机状态'**
  String get homeBoardOnlineStatus;

  /// No description provided for @homeBoardQuickSwitch.
  ///
  /// In zh, this message translates to:
  /// **'快捷切换'**
  String get homeBoardQuickSwitch;

  /// No description provided for @homeBoardInstanceDigest.
  ///
  /// In zh, this message translates to:
  /// **'实例概览'**
  String get homeBoardInstanceDigest;

  /// No description provided for @homeBoardCloudSync.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get homeBoardCloudSync;

  /// No description provided for @homeBoardUnitMinutes.
  ///
  /// In zh, this message translates to:
  /// **'分钟'**
  String get homeBoardUnitMinutes;

  /// No description provided for @homeBoardUnitHours.
  ///
  /// In zh, this message translates to:
  /// **'小时'**
  String get homeBoardUnitHours;

  /// No description provided for @homeBoardJustNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get homeBoardJustNow;

  /// No description provided for @homeBoardMinutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 分钟前'**
  String homeBoardMinutesAgo(int count);

  /// No description provided for @homeBoardHoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 小时前'**
  String homeBoardHoursAgo(int count);

  /// No description provided for @homeBoardDaysAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天前'**
  String homeBoardDaysAgo(int count);

  /// No description provided for @homeBoardEditHint.
  ///
  /// In zh, this message translates to:
  /// **'编辑主页看板 · 拖动排序 / 切尺寸'**
  String get homeBoardEditHint;

  /// No description provided for @homeBoardAddCard.
  ///
  /// In zh, this message translates to:
  /// **'添加卡片'**
  String get homeBoardAddCard;

  /// No description provided for @homeBoardEmptyMessage.
  ///
  /// In zh, this message translates to:
  /// **'当前没有启用任何看板卡片，点击上方「添加卡片」加入主页。'**
  String get homeBoardEmptyMessage;

  /// No description provided for @homeBoardSwitchNarrowHint.
  ///
  /// In zh, this message translates to:
  /// **'切换为窄卡 (1×1)'**
  String get homeBoardSwitchNarrowHint;

  /// No description provided for @homeBoardSwitchWideHint.
  ///
  /// In zh, this message translates to:
  /// **'切换为宽卡 (2×1)'**
  String get homeBoardSwitchWideHint;

  /// No description provided for @homeBoardRemoveCardHint.
  ///
  /// In zh, this message translates to:
  /// **'移除卡片'**
  String get homeBoardRemoveCardHint;

  /// No description provided for @homeBoardNoPlayRecord.
  ///
  /// In zh, this message translates to:
  /// **'启动一次游戏后开始统计'**
  String get homeBoardNoPlayRecord;

  /// No description provided for @homeBoardTotalLabel.
  ///
  /// In zh, this message translates to:
  /// **'累计'**
  String get homeBoardTotalLabel;

  /// No description provided for @homeBoardPreviewChip.
  ///
  /// In zh, this message translates to:
  /// **'模板'**
  String get homeBoardPreviewChip;

  /// No description provided for @homeBoardOnlinePending.
  ///
  /// In zh, this message translates to:
  /// **'待接入联机状态'**
  String get homeBoardOnlinePending;

  /// No description provided for @homeBoardOnlineFooter.
  ///
  /// In zh, this message translates to:
  /// **'后续展示好友在线与联机房间'**
  String get homeBoardOnlineFooter;

  /// No description provided for @homeBoardVersionCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个版本'**
  String homeBoardVersionCount(int count);

  /// No description provided for @homeBoardSelectOrDownload.
  ///
  /// In zh, this message translates to:
  /// **'选择或下载一个游戏版本'**
  String get homeBoardSelectOrDownload;

  /// No description provided for @homeBoardNoVersionSelected.
  ///
  /// In zh, this message translates to:
  /// **'未选择版本'**
  String get homeBoardNoVersionSelected;

  /// No description provided for @homeBoardSteamInstance.
  ///
  /// In zh, this message translates to:
  /// **'Steam 实例'**
  String get homeBoardSteamInstance;

  /// No description provided for @homeBoardIsolatedDir.
  ///
  /// In zh, this message translates to:
  /// **'独立隔离目录'**
  String get homeBoardIsolatedDir;

  /// No description provided for @homeBoardSharedDir.
  ///
  /// In zh, this message translates to:
  /// **'共享默认目录'**
  String get homeBoardSharedDir;

  /// No description provided for @homeBoardCloudPending.
  ///
  /// In zh, this message translates to:
  /// **'待接入云同步'**
  String get homeBoardCloudPending;

  /// No description provided for @homeBoardCloudFooter.
  ///
  /// In zh, this message translates to:
  /// **'后续展示最近同步与备份状态'**
  String get homeBoardCloudFooter;

  /// No description provided for @homeGuideInstallTitle.
  ///
  /// In zh, this message translates to:
  /// **'安装第一个版本'**
  String get homeGuideInstallTitle;

  /// No description provided for @homeGuideInstallSub.
  ///
  /// In zh, this message translates to:
  /// **'前往版本选择下载或导入 Mindustry'**
  String get homeGuideInstallSub;

  /// No description provided for @homeGuideCloudTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录开启云存档'**
  String get homeGuideCloudTitle;

  /// No description provided for @homeGuideCloudSub.
  ///
  /// In zh, this message translates to:
  /// **'同步存档与跨设备配置'**
  String get homeGuideCloudSub;

  /// No description provided for @homeGuideBoardTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义主页看板'**
  String get homeGuideBoardTitle;

  /// No description provided for @homeGuideBoardSub.
  ///
  /// In zh, this message translates to:
  /// **'拖拽排布卡片，切换窄/宽尺寸'**
  String get homeGuideBoardSub;

  /// No description provided for @homeGuideTitle.
  ///
  /// In zh, this message translates to:
  /// **'快速上手'**
  String get homeGuideTitle;

  /// No description provided for @homeGuideCollapseAll.
  ///
  /// In zh, this message translates to:
  /// **'全部收起'**
  String get homeGuideCollapseAll;

  /// No description provided for @homeGuideTitleProgress.
  ///
  /// In zh, this message translates to:
  /// **'快速上手 ({current}/{total})'**
  String homeGuideTitleProgress(int current, int total);

  /// No description provided for @homeGuideNextHint.
  ///
  /// In zh, this message translates to:
  /// **'下一条引导'**
  String get homeGuideNextHint;

  /// No description provided for @homeGuideDismissHint.
  ///
  /// In zh, this message translates to:
  /// **'收起全部引导'**
  String get homeGuideDismissHint;

  /// No description provided for @versionSelectFolderList.
  ///
  /// In zh, this message translates to:
  /// **'目录列表'**
  String get versionSelectFolderList;

  /// No description provided for @versionSelectCategoryList.
  ///
  /// In zh, this message translates to:
  /// **'分类列表'**
  String get versionSelectCategoryList;

  /// No description provided for @versionSelectAddFolder.
  ///
  /// In zh, this message translates to:
  /// **'添加新目录'**
  String get versionSelectAddFolder;

  /// No description provided for @versionSelectAddCategory.
  ///
  /// In zh, this message translates to:
  /// **'新建分类'**
  String get versionSelectAddCategory;

  /// No description provided for @versionSelectImportLocal.
  ///
  /// In zh, this message translates to:
  /// **'导入本地游戏'**
  String get versionSelectImportLocal;

  /// No description provided for @versionSelectScanSteam.
  ///
  /// In zh, this message translates to:
  /// **'扫描 Steam 版'**
  String get versionSelectScanSteam;

  /// No description provided for @versionSelectImportAndroidLocal.
  ///
  /// In zh, this message translates to:
  /// **'导入手机版存档'**
  String get versionSelectImportAndroidLocal;

  /// No description provided for @verSelAndroidNotInstalledTitle.
  ///
  /// In zh, this message translates to:
  /// **'未检测到手机版 Mindustry'**
  String get verSelAndroidNotInstalledTitle;

  /// No description provided for @verSelAndroidNotInstalledMsg.
  ///
  /// In zh, this message translates to:
  /// **'当前设备未安装官方手机版 Mindustry（io.anuke.mindustry）。如果已有游戏内导出的存档压缩包，请先下载对应版本后再在版本设置中导入。'**
  String get verSelAndroidNotInstalledMsg;

  /// No description provided for @verSelAndroidImportAuthTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要授权读取手机存档'**
  String get verSelAndroidImportAuthTitle;

  /// No description provided for @verSelAndroidImportAuthMsg.
  ///
  /// In zh, this message translates to:
  /// **'未能直接读取手机版 Mindustry 的存档目录。请授予存储访问权限，或在接下来的目录选择器中手动指定存档目录。'**
  String get verSelAndroidImportAuthMsg;

  /// No description provided for @verSelAndroidImportAuthBtn.
  ///
  /// In zh, this message translates to:
  /// **'去授权'**
  String get verSelAndroidImportAuthBtn;

  /// No description provided for @verSelAndroidManualPickWarnTitle.
  ///
  /// In zh, this message translates to:
  /// **'不建议手动指定目录'**
  String get verSelAndroidManualPickWarnTitle;

  /// No description provided for @verSelAndroidManualPickWarnMsg.
  ///
  /// In zh, this message translates to:
  /// **'仍未能自动读取手机版 Mindustry 的存档目录。如果你不清楚系统目录结构，不建议继续手动选择。\n\n更推荐的做法：直接打开手机上的 Mindustry 游戏，进入「设置 → 游戏数据 → 导出数据」导出存档压缩包，再回到启动器中导入。\n\n如仍要手动指定，请在下一步选择 Android/data/io.anuke.mindustry/files 目录（内含 saves、maps、mods 等文件夹）。'**
  String get verSelAndroidManualPickWarnMsg;

  /// No description provided for @verSelAndroidManualPickContinueBtn.
  ///
  /// In zh, this message translates to:
  /// **'仍要手动选择'**
  String get verSelAndroidManualPickContinueBtn;

  /// No description provided for @verSelAndroidImportSourceTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择手机存档导入方式'**
  String get verSelAndroidImportSourceTitle;

  /// No description provided for @verSelAndroidImportSourceMsg.
  ///
  /// In zh, this message translates to:
  /// **'受 Android 分区存储限制，启动器无法直接读取其他应用的 Android/data 目录。\n\n推荐：在手机版 Mindustry 中进入「设置 → 游戏数据 → 导出数据」生成 .zip 压缩包，再直接选择该压缩包导入（所有 Android 版本通用）。\n\n也可以尝试「授权游戏目录」直达 Android/data/{packageName}/files 授权读取（部分 Android 13/14+ 系统仍会拦截此目录）。'**
  String verSelAndroidImportSourceMsg(String packageName);

  /// No description provided for @verSelAndroidPickZipBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择导出压缩包 (.zip)'**
  String get verSelAndroidPickZipBtn;

  /// No description provided for @verSelAndroidPickSafBtn.
  ///
  /// In zh, this message translates to:
  /// **'授权游戏目录'**
  String get verSelAndroidPickSafBtn;

  /// No description provided for @verSelAndroidNotInstalledZipMsg.
  ///
  /// In zh, this message translates to:
  /// **'当前设备未检测到官方手机版 Mindustry（io.anuke.mindustry）。如果你已通过游戏内「设置 → 游戏数据 → 导出数据」导出了存档压缩包，也可以直接选择 .zip 压缩包导入。'**
  String get verSelAndroidNotInstalledZipMsg;

  /// No description provided for @verSelAndroidExtractingZip.
  ///
  /// In zh, this message translates to:
  /// **'正在读取并解压存档压缩包...'**
  String get verSelAndroidExtractingZip;

  /// No description provided for @verSelAndroidSafReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能从所选目录读取到存档数据。若系统拦截了 Android/data 授权，请改用游戏内导出的 .zip 压缩包导入。'**
  String get verSelAndroidSafReadFailed;

  /// No description provided for @verSelAndroidZipReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'解压存档压缩包失败，请确认选择的是 Mindustry 导出的有效 .zip 文件。'**
  String get verSelAndroidZipReadFailed;

  /// No description provided for @verSelAndroidVersionPromptTitle.
  ///
  /// In zh, this message translates to:
  /// **'输入手机版 Mindustry 版本号'**
  String get verSelAndroidVersionPromptTitle;

  /// No description provided for @verSelAndroidVersionPromptLabel.
  ///
  /// In zh, this message translates to:
  /// **'未能自动识别版本，请输入版本号（如 v146、v154.3）'**
  String get verSelAndroidVersionPromptLabel;

  /// No description provided for @verSelAndroidVersionInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效版本号，例如 v146 或 154.3'**
  String get verSelAndroidVersionInvalid;

  /// No description provided for @verSelAndroidFetchingRelease.
  ///
  /// In zh, this message translates to:
  /// **'正在匹配并下载 {version} 游戏本体...'**
  String verSelAndroidFetchingRelease(String version);

  /// No description provided for @verSelAndroidReleaseNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未找到 {version} 对应的官方游戏本体'**
  String verSelAndroidReleaseNotFound(String version);

  /// No description provided for @verSelAndroidDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'对应游戏本体下载未完成，已取消导入'**
  String get verSelAndroidDownloadFailed;

  /// No description provided for @verSelAndroidImportFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入手机版存档失败'**
  String get verSelAndroidImportFailedTitle;

  /// No description provided for @verSelAndroidImportDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'已创建 [{tag}] 并导入手机存档'**
  String verSelAndroidImportDoneTitle(String tag);

  /// No description provided for @versionSelectFolderTooltip.
  ///
  /// In zh, this message translates to:
  /// **'当前目录 {tag}，{count} 个版本，{liked} 个收藏；点击切换目录'**
  String versionSelectFolderTooltip(String tag, int count, int liked);

  /// No description provided for @versionSelectLikedCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个收藏'**
  String versionSelectLikedCount(int count);

  /// No description provided for @versionSelectRefreshFolder.
  ///
  /// In zh, this message translates to:
  /// **'刷新目录'**
  String get versionSelectRefreshFolder;

  /// No description provided for @versionSelectFolderActions.
  ///
  /// In zh, this message translates to:
  /// **'目录操作'**
  String get versionSelectFolderActions;

  /// No description provided for @versionSelectRenameFolder.
  ///
  /// In zh, this message translates to:
  /// **'重命名目录'**
  String get versionSelectRenameFolder;

  /// No description provided for @versionSelectDeleteFolder.
  ///
  /// In zh, this message translates to:
  /// **'删除目录'**
  String get versionSelectDeleteFolder;

  /// No description provided for @versionSelectFilterVanilla.
  ///
  /// In zh, this message translates to:
  /// **'原版'**
  String get versionSelectFilterVanilla;

  /// No description provided for @versionSelectFilterCopper.
  ///
  /// In zh, this message translates to:
  /// **'Copper'**
  String get versionSelectFilterCopper;

  /// No description provided for @versionSelectFilterBeta.
  ///
  /// In zh, this message translates to:
  /// **'测试'**
  String get versionSelectFilterBeta;

  /// No description provided for @versionSelectSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索版本名称、发行号或路径…'**
  String get versionSelectSearchHint;

  /// No description provided for @versionSelectStarredOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'只看收藏（{count} 个）'**
  String versionSelectStarredOnlyHint(int count);

  /// No description provided for @versionSelectStarredChip.
  ///
  /// In zh, this message translates to:
  /// **'收藏 {count}'**
  String versionSelectStarredChip(int count);

  /// No description provided for @versionSelectNeverLaunched.
  ///
  /// In zh, this message translates to:
  /// **'尚未启动过'**
  String get versionSelectNeverLaunched;

  /// No description provided for @versionSelectUnstarHint.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get versionSelectUnstarHint;

  /// No description provided for @versionSelectStarHint.
  ///
  /// In zh, this message translates to:
  /// **'收藏版本'**
  String get versionSelectStarHint;

  /// No description provided for @versionSelectLoadingList.
  ///
  /// In zh, this message translates to:
  /// **'正在读取版本列表…'**
  String get versionSelectLoadingList;

  /// No description provided for @versionSelectEmptySearchTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配「{query}」的版本'**
  String versionSelectEmptySearchTitle(String query);

  /// No description provided for @versionSelectEmptyStarredTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有收藏的版本'**
  String get versionSelectEmptyStarredTitle;

  /// No description provided for @versionSelectEmptyCategoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'这个分类下还没有版本'**
  String get versionSelectEmptyCategoryTitle;

  /// No description provided for @versionSelectEmptySearchMsg.
  ///
  /// In zh, this message translates to:
  /// **'换个关键词试试，或清空筛选条件'**
  String get versionSelectEmptySearchMsg;

  /// No description provided for @versionSelectEmptyStarredMsg.
  ///
  /// In zh, this message translates to:
  /// **'点版本卡片右上角的星标即可收进收藏'**
  String get versionSelectEmptyStarredMsg;

  /// No description provided for @versionSelectEmptyCategoryMsg.
  ///
  /// In zh, this message translates to:
  /// **'导入本地游戏，或添加一个已有游戏目录'**
  String get versionSelectEmptyCategoryMsg;

  /// No description provided for @mindustryDlCategories.
  ///
  /// In zh, this message translates to:
  /// **'版本分类'**
  String get mindustryDlCategories;

  /// No description provided for @mindustryDlRefreshList.
  ///
  /// In zh, this message translates to:
  /// **'刷新版本列表'**
  String get mindustryDlRefreshList;

  /// No description provided for @mindustryDlAllTooltip.
  ///
  /// In zh, this message translates to:
  /// **'全部版本（{count}）'**
  String mindustryDlAllTooltip(int count);

  /// No description provided for @mindustryDlByBuild.
  ///
  /// In zh, this message translates to:
  /// **'下载指定 build'**
  String get mindustryDlByBuild;

  /// No description provided for @mindustryDlHeroTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mindustry 游戏本体'**
  String get mindustryDlHeroTitle;

  /// No description provided for @mindustryDlHeroSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选一个版本下载游戏本体，下载时再设置名称与启动方式'**
  String get mindustryDlHeroSubtitle;

  /// No description provided for @mindustryDlLatestTitle.
  ///
  /// In zh, this message translates to:
  /// **'最新版本'**
  String get mindustryDlLatestTitle;

  /// No description provided for @mindustryDlLatestSub.
  ///
  /// In zh, this message translates to:
  /// **'一键下载最新正式版与预览版'**
  String get mindustryDlLatestSub;

  /// No description provided for @mindustryDlLatestRelease.
  ///
  /// In zh, this message translates to:
  /// **'最新正式版'**
  String get mindustryDlLatestRelease;

  /// No description provided for @mindustryDlLatestBe.
  ///
  /// In zh, this message translates to:
  /// **'最新预览版'**
  String get mindustryDlLatestBe;

  /// No description provided for @mindustryDlAllCount.
  ///
  /// In zh, this message translates to:
  /// **'全部 ({count})'**
  String mindustryDlAllCount(int count);

  /// No description provided for @mindustryDlSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索版本名称或发行号…'**
  String get mindustryDlSearchHint;

  /// No description provided for @mindustryDlErrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'没能拿到版本列表'**
  String get mindustryDlErrorTitle;

  /// No description provided for @mindustryDlErrorMsg.
  ///
  /// In zh, this message translates to:
  /// **'网络错误，请检查网络环境后再重试'**
  String get mindustryDlErrorMsg;

  /// No description provided for @mindustryDlEmptyCategoryMsg.
  ///
  /// In zh, this message translates to:
  /// **'换个分类看看，或刷新版本列表'**
  String get mindustryDlEmptyCategoryMsg;

  /// No description provided for @mindustryDlBadgeBe.
  ///
  /// In zh, this message translates to:
  /// **'测试 BE'**
  String get mindustryDlBadgeBe;

  /// No description provided for @mindustryDlReleasedOn.
  ///
  /// In zh, this message translates to:
  /// **'发布于 {date}'**
  String mindustryDlReleasedOn(String date);

  /// No description provided for @mindustryDlDownloadThis.
  ///
  /// In zh, this message translates to:
  /// **'下载此版本'**
  String get mindustryDlDownloadThis;

  /// No description provided for @mindustryDlCreateNewVersion.
  ///
  /// In zh, this message translates to:
  /// **'创建新版本'**
  String get mindustryDlCreateNewVersion;

  /// No description provided for @mindustryDlReuseBodyNotice.
  ///
  /// In zh, this message translates to:
  /// **'本机本体库已有此版本的游戏文件，将直接复用并创建一个新版本，无需重新下载。'**
  String get mindustryDlReuseBodyNotice;

  /// No description provided for @mindustryDlCopyVersion.
  ///
  /// In zh, this message translates to:
  /// **'复制版本号'**
  String get mindustryDlCopyVersion;

  /// No description provided for @mindustryDlNoAsset.
  ///
  /// In zh, this message translates to:
  /// **'该版本没有本体'**
  String get mindustryDlNoAsset;

  /// No description provided for @mindustryDlNoSource.
  ///
  /// In zh, this message translates to:
  /// **'没有可用来源'**
  String get mindustryDlNoSource;

  /// No description provided for @mindustryDlSourceCn.
  ///
  /// In zh, this message translates to:
  /// **'国内源'**
  String get mindustryDlSourceCn;

  /// No description provided for @mindustryDlSourceOfficial.
  ///
  /// In zh, this message translates to:
  /// **'官方源'**
  String get mindustryDlSourceOfficial;

  /// No description provided for @mindustryDlNameExists.
  ///
  /// In zh, this message translates to:
  /// **'名称已存在'**
  String get mindustryDlNameExists;

  /// No description provided for @mindustryDlGameName.
  ///
  /// In zh, this message translates to:
  /// **'游戏名称'**
  String get mindustryDlGameName;

  /// No description provided for @mindustryDlLoaderMode.
  ///
  /// In zh, this message translates to:
  /// **'启动方式'**
  String get mindustryDlLoaderMode;

  /// No description provided for @mindustryDlVanillaJar.
  ///
  /// In zh, this message translates to:
  /// **'原版 Jar'**
  String get mindustryDlVanillaJar;

  /// No description provided for @mindustryDlSourceLabel.
  ///
  /// In zh, this message translates to:
  /// **'下载来源: {source}'**
  String mindustryDlSourceLabel(String source);

  /// No description provided for @mindustryDlStart.
  ///
  /// In zh, this message translates to:
  /// **'开始下载'**
  String get mindustryDlStart;

  /// No description provided for @mindustryDlEnterBuild.
  ///
  /// In zh, this message translates to:
  /// **'请输入 build 号'**
  String get mindustryDlEnterBuild;

  /// No description provided for @mindustryDlBuildNotFound.
  ///
  /// In zh, this message translates to:
  /// **'没有 build {build} 这个版本'**
  String mindustryDlBuildNotFound(String build);

  /// No description provided for @mindustryDlFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'获取失败：{reason}'**
  String mindustryDlFetchFailed(String reason);

  /// No description provided for @mindustryDlBuildLabel.
  ///
  /// In zh, this message translates to:
  /// **'build 号'**
  String get mindustryDlBuildLabel;

  /// No description provided for @mindustryDlBuildHint.
  ///
  /// In zh, this message translates to:
  /// **'MindustryBuilds 的 tag 即 build 号，例如 27793'**
  String get mindustryDlBuildHint;

  /// No description provided for @mindustryDlQuerying.
  ///
  /// In zh, this message translates to:
  /// **'查询中'**
  String get mindustryDlQuerying;

  /// No description provided for @mindustryDlQueryVersion.
  ///
  /// In zh, this message translates to:
  /// **'查询版本'**
  String get mindustryDlQueryVersion;

  /// No description provided for @updateDialogCurrentVersion.
  ///
  /// In zh, this message translates to:
  /// **'当前版本：{version} (Build {build})'**
  String updateDialogCurrentVersion(String version, String build);

  /// No description provided for @updateDialogChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在查询…'**
  String get updateDialogChecking;

  /// No description provided for @updateDialogCheckFailed.
  ///
  /// In zh, this message translates to:
  /// **'查询失败，检查网络后重试'**
  String get updateDialogCheckFailed;

  /// No description provided for @updateDialogUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'已经是最新版本'**
  String get updateDialogUpToDate;

  /// No description provided for @updateDialogConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'现在更新？'**
  String get updateDialogConfirmTitle;

  /// No description provided for @updateDialogConfirmInstaller.
  ///
  /// In zh, this message translates to:
  /// **'将下载并运行安装程序（{name}）。安装时启动器会退出，装完重新打开即可\n\n更新期间请不要强制关闭启动器'**
  String updateDialogConfirmInstaller(String name);

  /// No description provided for @updateDialogConfirmPackage.
  ///
  /// In zh, this message translates to:
  /// **'将下载更新包（{name}）。下载完启动器会退出、自动覆盖并重新打开，用户数据不受影响\n\n更新期间请不要强制关闭启动器'**
  String updateDialogConfirmPackage(String name);

  /// No description provided for @updateDialogNow.
  ///
  /// In zh, this message translates to:
  /// **'现在更新'**
  String get updateDialogNow;

  /// No description provided for @updateDialogOpenPage.
  ///
  /// In zh, this message translates to:
  /// **'前往下载页'**
  String get updateDialogOpenPage;

  /// No description provided for @updateDialogDownloadInstall.
  ///
  /// In zh, this message translates to:
  /// **'下载并安装'**
  String get updateDialogDownloadInstall;

  /// No description provided for @updateDialogDownloadPkg.
  ///
  /// In zh, this message translates to:
  /// **'下载更新包'**
  String get updateDialogDownloadPkg;

  /// No description provided for @gameLogDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'日志文件'**
  String get gameLogDialogTitle;

  /// No description provided for @gameLogCrashTitle.
  ///
  /// In zh, this message translates to:
  /// **'崩溃日志'**
  String get gameLogCrashTitle;

  /// No description provided for @gameLogReadNotFound.
  ///
  /// In zh, this message translates to:
  /// **'读取崩溃日志失败：文件不存在（{name}）'**
  String gameLogReadNotFound(String name);

  /// No description provided for @gameLogReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取崩溃日志失败：{error}'**
  String gameLogReadFailed(String error);

  /// No description provided for @gameLogCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制崩溃日志'**
  String get gameLogCopied;

  /// No description provided for @gameLogNoCrashLogs.
  ///
  /// In zh, this message translates to:
  /// **'暂无崩溃日志'**
  String get gameLogNoCrashLogs;

  /// No description provided for @gameLogEmptyFile.
  ///
  /// In zh, this message translates to:
  /// **'（文件为空）'**
  String get gameLogEmptyFile;

  /// No description provided for @javaMissingTitle.
  ///
  /// In zh, this message translates to:
  /// **'缺少 Java'**
  String get javaMissingTitle;

  /// No description provided for @javaMissingBody.
  ///
  /// In zh, this message translates to:
  /// **'本机没有找到可用的 Java，游戏无法启动。\n可以现在下载一个（推荐 Java {version}，装好会自动加入列表），也可以到「设置 - 启动」里手动添加已有的 Java。'**
  String javaMissingBody(String version);

  /// No description provided for @variantCopySuffix.
  ///
  /// In zh, this message translates to:
  /// **'副本'**
  String get variantCopySuffix;

  /// No description provided for @variantDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建变体'**
  String get variantDialogTitle;

  /// No description provided for @variantSharedJarNotice.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体与 [{tag}] 共用，新版本默认开启存档隔离'**
  String variantSharedJarNotice(String tag);

  /// No description provided for @variantNewTagLabel.
  ///
  /// In zh, this message translates to:
  /// **'新版本标签'**
  String get variantNewTagLabel;

  /// No description provided for @variantInheritData.
  ///
  /// In zh, this message translates to:
  /// **'要继承的数据'**
  String get variantInheritData;

  /// No description provided for @commonView.
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get commonView;

  /// No description provided for @commonSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择'**
  String get commonSelect;

  /// No description provided for @commonDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get commonDelete;

  /// No description provided for @commonSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get commonSearch;

  /// No description provided for @commonAccept.
  ///
  /// In zh, this message translates to:
  /// **'接受'**
  String get commonAccept;

  /// No description provided for @commonDecline.
  ///
  /// In zh, this message translates to:
  /// **'拒绝'**
  String get commonDecline;

  /// No description provided for @commonIgnore.
  ///
  /// In zh, this message translates to:
  /// **'忽略'**
  String get commonIgnore;

  /// No description provided for @commonRestore.
  ///
  /// In zh, this message translates to:
  /// **'还原'**
  String get commonRestore;

  /// No description provided for @commonGotIt.
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get commonGotIt;

  /// No description provided for @commonOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'前往设置'**
  String get commonOpenSettings;

  /// No description provided for @commonFirstPage.
  ///
  /// In zh, this message translates to:
  /// **'第一页'**
  String get commonFirstPage;

  /// No description provided for @commonPrevPage.
  ///
  /// In zh, this message translates to:
  /// **'上一页'**
  String get commonPrevPage;

  /// No description provided for @commonNextPage.
  ///
  /// In zh, this message translates to:
  /// **'下一页'**
  String get commonNextPage;

  /// No description provided for @commonLastPage.
  ///
  /// In zh, this message translates to:
  /// **'最后一页'**
  String get commonLastPage;

  /// No description provided for @commonPageOf.
  ///
  /// In zh, this message translates to:
  /// **'第 {current} / {total} 页'**
  String commonPageOf(int current, int total);

  /// No description provided for @commonUpdatedAgo.
  ///
  /// In zh, this message translates to:
  /// **'更新于 {time}'**
  String commonUpdatedAgo(String time);

  /// No description provided for @commonLoadMore.
  ///
  /// In zh, this message translates to:
  /// **'加载更多'**
  String get commonLoadMore;

  /// No description provided for @commonEndOfList.
  ///
  /// In zh, this message translates to:
  /// **'已经到底了'**
  String get commonEndOfList;

  /// No description provided for @commonLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载…'**
  String get commonLoading;

  /// No description provided for @modSortHeat.
  ///
  /// In zh, this message translates to:
  /// **'热度'**
  String get modSortHeat;

  /// No description provided for @modSortExplore.
  ///
  /// In zh, this message translates to:
  /// **'探索'**
  String get modSortExplore;

  /// No description provided for @modSortUpdated.
  ///
  /// In zh, this message translates to:
  /// **'最近更新'**
  String get modSortUpdated;

  /// No description provided for @modSortDownloads.
  ///
  /// In zh, this message translates to:
  /// **'下载量'**
  String get modSortDownloads;

  /// No description provided for @modSortStars.
  ///
  /// In zh, this message translates to:
  /// **'星标'**
  String get modSortStars;

  /// No description provided for @modSortNewest.
  ///
  /// In zh, this message translates to:
  /// **'最新发布'**
  String get modSortNewest;

  /// No description provided for @modIndexEmptyError.
  ///
  /// In zh, this message translates to:
  /// **'模组索引为空或无法解析'**
  String get modIndexEmptyError;

  /// No description provided for @modListHeroTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mindustry 模组列表'**
  String get modListHeroTitle;

  /// No description provided for @modListSourceCompact.
  ///
  /// In zh, this message translates to:
  /// **'MDTCopper/mindustry-data-index · 公共索引'**
  String get modListSourceCompact;

  /// No description provided for @modListSourceFull.
  ///
  /// In zh, this message translates to:
  /// **'MDTCopper/mindustry-data-index · 公共数据索引 · 点标题切换数据来源'**
  String get modListSourceFull;

  /// No description provided for @modListStatsBar.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 个模组 · 当前显示 {visible} 个 · 第 {page} 页'**
  String modListStatsBar(int total, int visible, int page);

  /// No description provided for @modListClickHint.
  ///
  /// In zh, this message translates to:
  /// **'单击查看版本与下载'**
  String get modListClickHint;

  /// No description provided for @modListRefreshHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新模组列表'**
  String get modListRefreshHint;

  /// No description provided for @modListSourceMenuHeader.
  ///
  /// In zh, this message translates to:
  /// **'数据来源 · MDTCopper/mindustry-data-index'**
  String get modListSourceMenuHeader;

  /// No description provided for @modListAdjustMirror.
  ///
  /// In zh, this message translates to:
  /// **'前往设置调整 GitHub 镜像'**
  String get modListAdjustMirror;

  /// No description provided for @modListVersionHint.
  ///
  /// In zh, this message translates to:
  /// **'游戏版本'**
  String get modListVersionHint;

  /// No description provided for @modListVersionAny.
  ///
  /// In zh, this message translates to:
  /// **'不限版本'**
  String get modListVersionAny;

  /// No description provided for @modListVersionCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前版本 {release}'**
  String modListVersionCurrent(String release);

  /// No description provided for @modListVersionV154.
  ///
  /// In zh, this message translates to:
  /// **'v154 及以上'**
  String get modListVersionV154;

  /// No description provided for @modListVersionV147.
  ///
  /// In zh, this message translates to:
  /// **'v147 及以上'**
  String get modListVersionV147;

  /// No description provided for @modListSearchCompact.
  ///
  /// In zh, this message translates to:
  /// **'搜索模组…'**
  String get modListSearchCompact;

  /// No description provided for @modListSearchFull.
  ///
  /// In zh, this message translates to:
  /// **'搜索模组名称、作者或简介…'**
  String get modListSearchFull;

  /// No description provided for @modListSortHint.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get modListSortHint;

  /// No description provided for @modListOrderDescHint.
  ///
  /// In zh, this message translates to:
  /// **'当前降序，点击升序'**
  String get modListOrderDescHint;

  /// No description provided for @modListOrderAscHint.
  ///
  /// In zh, this message translates to:
  /// **'当前升序，点击降序'**
  String get modListOrderAscHint;

  /// No description provided for @modListOrderDesc.
  ///
  /// In zh, this message translates to:
  /// **'降序'**
  String get modListOrderDesc;

  /// No description provided for @modListOrderAsc.
  ///
  /// In zh, this message translates to:
  /// **'升序'**
  String get modListOrderAsc;

  /// No description provided for @modListSearchBtnHint.
  ///
  /// In zh, this message translates to:
  /// **'按关键词搜索模组'**
  String get modListSearchBtnHint;

  /// No description provided for @modListAllTypes.
  ///
  /// In zh, this message translates to:
  /// **'全部类型'**
  String get modListAllTypes;

  /// No description provided for @modListMirrorNotice.
  ///
  /// In zh, this message translates to:
  /// **'国内访问github受限，可去设置调整github镜像策略'**
  String get modListMirrorNotice;

  /// No description provided for @modListCachedFallback.
  ///
  /// In zh, this message translates to:
  /// **'刷新失败，正在显示缓存的模组列表'**
  String get modListCachedFallback;

  /// No description provided for @modListEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有找到任何模组'**
  String get modListEmptyTitle;

  /// No description provided for @modListEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'换个关键词或调整版本 / 类型筛选试试'**
  String get modListEmptyMsg;

  /// No description provided for @modListFetchFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'模组列表获取失败'**
  String get modListFetchFailedTitle;

  /// No description provided for @modListFetchFailedMsg.
  ///
  /// In zh, this message translates to:
  /// **'检查网络或代理后重试；国内网络可到设置调整 GitHub 镜像策略'**
  String get modListFetchFailedMsg;

  /// No description provided for @modListSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'模组列表'**
  String get modListSectionTitle;

  /// No description provided for @modListSectionStats.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 个'**
  String modListSectionStats(int total);

  /// No description provided for @modDlMissingTitle.
  ///
  /// In zh, this message translates to:
  /// **'缺少模组信息'**
  String get modDlMissingTitle;

  /// No description provided for @modDlMissingMsg.
  ///
  /// In zh, this message translates to:
  /// **'请从模组列表重新进入该页面'**
  String get modDlMissingMsg;

  /// No description provided for @modDlTagScripts.
  ///
  /// In zh, this message translates to:
  /// **'脚本'**
  String get modDlTagScripts;

  /// No description provided for @modDlNoVersion.
  ///
  /// In zh, this message translates to:
  /// **'未获取版本'**
  String get modDlNoVersion;

  /// No description provided for @modDlLatestTag.
  ///
  /// In zh, this message translates to:
  /// **'最新 {tag}'**
  String modDlLatestTag(String tag);

  /// No description provided for @modDlDownloadSource.
  ///
  /// In zh, this message translates to:
  /// **'下载源码'**
  String get modDlDownloadSource;

  /// No description provided for @modDlDownloadLatest.
  ///
  /// In zh, this message translates to:
  /// **'下载最新版本'**
  String get modDlDownloadLatest;

  /// No description provided for @modDlDetails.
  ///
  /// In zh, this message translates to:
  /// **'模组详情'**
  String get modDlDetails;

  /// No description provided for @modDlLinksHeader.
  ///
  /// In zh, this message translates to:
  /// **'模组链接'**
  String get modDlLinksHeader;

  /// No description provided for @modDlRepoLink.
  ///
  /// In zh, this message translates to:
  /// **'源码仓库'**
  String get modDlRepoLink;

  /// No description provided for @modDlAuthorLink.
  ///
  /// In zh, this message translates to:
  /// **'作者主页'**
  String get modDlAuthorLink;

  /// No description provided for @modDlGithubReleases.
  ///
  /// In zh, this message translates to:
  /// **'在 GitHub 查看发布'**
  String get modDlGithubReleases;

  /// No description provided for @modDlIndexNotice.
  ///
  /// In zh, this message translates to:
  /// **'模组版本数据来自公共数据索引（GitHub raw），国内访问受限时可去设置调整 GitHub 镜像策略'**
  String get modDlIndexNotice;

  /// No description provided for @modDlFetchFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本数据获取失败'**
  String get modDlFetchFailedTitle;

  /// No description provided for @modDlFetchFailedMsg.
  ///
  /// In zh, this message translates to:
  /// **'没能从公共数据索引取到该模组的版本文件；检查网络 / 代理后点「重试」'**
  String get modDlFetchFailedMsg;

  /// No description provided for @modDlNoReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'该模组没有可用的发布版本'**
  String get modDlNoReleaseTitle;

  /// No description provided for @modDlNotIndexedTitle.
  ///
  /// In zh, this message translates to:
  /// **'索引里没有该模组的版本数据'**
  String get modDlNotIndexedTitle;

  /// No description provided for @modDlNotIndexedMsg.
  ///
  /// In zh, this message translates to:
  /// **'公共数据索引还没收录这个模组的版本，稍后再试或从 GitHub 查看'**
  String get modDlNotIndexedMsg;

  /// No description provided for @modDlJavaNoJarMsg.
  ///
  /// In zh, this message translates to:
  /// **'版本文件里只有已删除的留档版本；Java 模组需要编译后的 jar 才能载入'**
  String get modDlJavaNoJarMsg;

  /// No description provided for @modDlSourceFallbackMsg.
  ///
  /// In zh, this message translates to:
  /// **'可以点「下载最新版本」获取仓库源码；开发中的模组可能无法正常载入'**
  String get modDlSourceFallbackMsg;

  /// No description provided for @modDlReleasesTitle.
  ///
  /// In zh, this message translates to:
  /// **'发布版本'**
  String get modDlReleasesTitle;

  /// No description provided for @modDlReleasesHint.
  ///
  /// In zh, this message translates to:
  /// **'单击选择下载文件 · 右键更多操作'**
  String get modDlReleasesHint;

  /// No description provided for @modDlDownloadCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次'**
  String modDlDownloadCount(int count);

  /// No description provided for @modDlReleaseDetails.
  ///
  /// In zh, this message translates to:
  /// **'版本详情'**
  String get modDlReleaseDetails;

  /// No description provided for @modDlMetaVersionRange.
  ///
  /// In zh, this message translates to:
  /// **'版本范围'**
  String get modDlMetaVersionRange;

  /// No description provided for @modDlMetaTotalDownloads.
  ///
  /// In zh, this message translates to:
  /// **'总下载量'**
  String get modDlMetaTotalDownloads;

  /// No description provided for @modDlMetaType.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get modDlMetaType;

  /// No description provided for @modDlMetaLatest.
  ///
  /// In zh, this message translates to:
  /// **'最新版本'**
  String get modDlMetaLatest;

  /// No description provided for @modDlMetaNotIndexed.
  ///
  /// In zh, this message translates to:
  /// **'索引未收录版本数据'**
  String get modDlMetaNotIndexed;

  /// No description provided for @modDlMetaNoRelease.
  ///
  /// In zh, this message translates to:
  /// **'没有可用的发布版本'**
  String get modDlMetaNoRelease;

  /// No description provided for @modDlMetaFetchErr.
  ///
  /// In zh, this message translates to:
  /// **'获取失败（网络或数据索引问题）'**
  String get modDlMetaFetchErr;

  /// No description provided for @modDlDescription.
  ///
  /// In zh, this message translates to:
  /// **'描述'**
  String get modDlDescription;

  /// No description provided for @modDlWarningTitle.
  ///
  /// In zh, this message translates to:
  /// **'警告！'**
  String get modDlWarningTitle;

  /// No description provided for @modDlSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载 : {name} {tag}'**
  String modDlSheetTitle(String name, String tag);

  /// No description provided for @modDlSheetTitleSource.
  ///
  /// In zh, this message translates to:
  /// **'下载源码 : {name} {tag}'**
  String modDlSheetTitleSource(String name, String tag);

  /// No description provided for @modDlPickOtherPath.
  ///
  /// In zh, this message translates to:
  /// **'选择其他路径'**
  String get modDlPickOtherPath;

  /// No description provided for @modDlJavaSourceWarn.
  ///
  /// In zh, this message translates to:
  /// **'注意：未经编译的 java 源码无法直接载入'**
  String get modDlJavaSourceWarn;

  /// No description provided for @modDlNoAssetWarn.
  ///
  /// In zh, this message translates to:
  /// **'该版本未发布资源，请尝试下载其他版本'**
  String get modDlNoAssetWarn;

  /// No description provided for @modDlNoAssetAutoSource.
  ///
  /// In zh, this message translates to:
  /// **'该版本未发布资源，将自动下载该版本的源码'**
  String get modDlNoAssetAutoSource;

  /// No description provided for @modDlPickFileHint.
  ///
  /// In zh, this message translates to:
  /// **'选择要下载的文件，体积最大一般为 mod 本体'**
  String get modDlPickFileHint;

  /// No description provided for @modDlUnknownSize.
  ///
  /// In zh, this message translates to:
  /// **'大小未知'**
  String get modDlUnknownSize;

  /// No description provided for @modDlNoVersionSelected.
  ///
  /// In zh, this message translates to:
  /// **'未选中任何版本，请先选择版本或自定义存储路径'**
  String get modDlNoVersionSelected;

  /// No description provided for @modDlSavePath.
  ///
  /// In zh, this message translates to:
  /// **'存储路径'**
  String get modDlSavePath;

  /// No description provided for @modDlTargetCurrentVersion.
  ///
  /// In zh, this message translates to:
  /// **'将下载到当前选中的版本'**
  String get modDlTargetCurrentVersion;

  /// No description provided for @modDlUnisolatedWarn.
  ///
  /// In zh, this message translates to:
  /// **'当前版本未隔离，将下载至默认路径，建议到设置中开启隔离模式'**
  String get modDlUnisolatedWarn;

  /// No description provided for @mapModeSurvival.
  ///
  /// In zh, this message translates to:
  /// **'生存'**
  String get mapModeSurvival;

  /// No description provided for @mapModeSandbox.
  ///
  /// In zh, this message translates to:
  /// **'沙盒'**
  String get mapModeSandbox;

  /// No description provided for @mapModeAttack.
  ///
  /// In zh, this message translates to:
  /// **'进攻'**
  String get mapModeAttack;

  /// No description provided for @mapModeUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未标注'**
  String get mapModeUnknown;

  /// No description provided for @mapFetchFailedMsg.
  ///
  /// In zh, this message translates to:
  /// **'地图列表获取失败，检查网络或代理后重试'**
  String get mapFetchFailedMsg;

  /// No description provided for @mapHeroTitle.
  ///
  /// In zh, this message translates to:
  /// **'mindustry.top 地图站'**
  String get mapHeroTitle;

  /// No description provided for @mapSourceBadge.
  ///
  /// In zh, this message translates to:
  /// **'社区源'**
  String get mapSourceBadge;

  /// No description provided for @mapSourceCompact.
  ///
  /// In zh, this message translates to:
  /// **'社区地图 · 按发布时间排序'**
  String get mapSourceCompact;

  /// No description provided for @mapSourceFull.
  ///
  /// In zh, this message translates to:
  /// **'社区地图 · 按最新发布排序 · 点标题切换数据来源'**
  String get mapSourceFull;

  /// No description provided for @mapStatsLine.
  ///
  /// In zh, this message translates to:
  /// **'已加载 {loaded} 张 · 显示 {visible} 张'**
  String mapStatsLine(int loaded, int visible);

  /// No description provided for @mapStatsNoTarget.
  ///
  /// In zh, this message translates to:
  /// **' · 未选下载版本'**
  String get mapStatsNoTarget;

  /// No description provided for @mapStatsTarget.
  ///
  /// In zh, this message translates to:
  /// **' · 下载至 {tag}'**
  String mapStatsTarget(String tag);

  /// No description provided for @mapRefreshHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新地图列表'**
  String get mapRefreshHint;

  /// No description provided for @mapSourceMenuHeader.
  ///
  /// In zh, this message translates to:
  /// **'数据来源 · mindustry.top 社区地图站'**
  String get mapSourceMenuHeader;

  /// No description provided for @mapClearAndRefresh.
  ///
  /// In zh, this message translates to:
  /// **'清空筛选并刷新'**
  String get mapClearAndRefresh;

  /// No description provided for @mapSearchCompact.
  ///
  /// In zh, this message translates to:
  /// **'搜索地图…'**
  String get mapSearchCompact;

  /// No description provided for @mapSearchFull.
  ///
  /// In zh, this message translates to:
  /// **'搜索地图名称或简介…'**
  String get mapSearchFull;

  /// No description provided for @mapAllVersions.
  ///
  /// In zh, this message translates to:
  /// **'全部版本'**
  String get mapAllVersions;

  /// No description provided for @mapSearchBtnHint.
  ///
  /// In zh, this message translates to:
  /// **'按关键词搜索地图'**
  String get mapSearchBtnHint;

  /// No description provided for @mapFetchFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'地图列表获取失败'**
  String get mapFetchFailedTitle;

  /// No description provided for @mapEmptyNoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有加载到地图'**
  String get mapEmptyNoneTitle;

  /// No description provided for @mapEmptyNoMatchTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的地图'**
  String get mapEmptyNoMatchTitle;

  /// No description provided for @mapEmptyNoneMsg.
  ///
  /// In zh, this message translates to:
  /// **'点上方「刷新」重新拉取社区地图列表'**
  String get mapEmptyNoneMsg;

  /// No description provided for @mapEmptyNoMatchMsg.
  ///
  /// In zh, this message translates to:
  /// **'换个关键词或清空玩法 / 版本筛选试试'**
  String get mapEmptyNoMatchMsg;

  /// No description provided for @mapSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'地图列表'**
  String get mapSectionTitle;

  /// No description provided for @mapViewDetails.
  ///
  /// In zh, this message translates to:
  /// **'地图详情'**
  String get mapViewDetails;

  /// No description provided for @mapSectionStats.
  ///
  /// In zh, this message translates to:
  /// **'已加载 {loaded} 张，显示 {visible} 张'**
  String mapSectionStats(int loaded, int visible);

  /// No description provided for @mapSectionHint.
  ///
  /// In zh, this message translates to:
  /// **'单击查详情 · 行尾直接下载'**
  String get mapSectionHint;

  /// No description provided for @mapNoDescription.
  ///
  /// In zh, this message translates to:
  /// **'暂无简介'**
  String get mapNoDescription;

  /// No description provided for @mapDownloadToCurrent.
  ///
  /// In zh, this message translates to:
  /// **'下载到当前版本'**
  String get mapDownloadToCurrent;

  /// No description provided for @mapPickVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'先选一个版本'**
  String get mapPickVersionTitle;

  /// No description provided for @mapPickVersionContent.
  ///
  /// In zh, this message translates to:
  /// **'地图要放进某个版本的地图目录，先在主页选一个版本'**
  String get mapPickVersionContent;

  /// No description provided for @mapUnsupportedTitle.
  ///
  /// In zh, this message translates to:
  /// **'该版本不支持'**
  String get mapUnsupportedTitle;

  /// No description provided for @mapUnsupportedContent.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 是 v126 之前的版本，无法指定游戏数据目录，放进去游戏读不到'**
  String mapUnsupportedContent(String tag);

  /// No description provided for @mapDetailFailed.
  ///
  /// In zh, this message translates to:
  /// **'详情获取失败，检查网络或代理后重试'**
  String get mapDetailFailed;

  /// No description provided for @mapDetailLoading.
  ///
  /// In zh, this message translates to:
  /// **'载入详情…'**
  String get mapDetailLoading;

  /// No description provided for @mapMetaAuthor.
  ///
  /// In zh, this message translates to:
  /// **'作者：{author}'**
  String mapMetaAuthor(String author);

  /// No description provided for @mapMetaInternalName.
  ///
  /// In zh, this message translates to:
  /// **'地图内部名：{name}'**
  String mapMetaInternalName(String name);

  /// No description provided for @mapMetaBuild.
  ///
  /// In zh, this message translates to:
  /// **'保存时 build：{build}'**
  String mapMetaBuild(String build);

  /// No description provided for @mapMetaSavedAt.
  ///
  /// In zh, this message translates to:
  /// **'保存时间：{time}'**
  String mapMetaSavedAt(String time);

  /// No description provided for @mapMetaWave.
  ///
  /// In zh, this message translates to:
  /// **'波次：{wave}'**
  String mapMetaWave(String wave);

  /// No description provided for @mapMetaMods.
  ///
  /// In zh, this message translates to:
  /// **'依赖 mod：{mods}'**
  String mapMetaMods(String mods);

  /// No description provided for @blueprintComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'蓝图站接入中，暂未开放'**
  String get blueprintComingSoon;

  /// No description provided for @accountNameEmptyError.
  ///
  /// In zh, this message translates to:
  /// **'游戏内名称不能为空'**
  String get accountNameEmptyError;

  /// No description provided for @accountIdentitySaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存游戏内身份：{name}'**
  String accountIdentitySaved(String name);

  /// No description provided for @accountNameColorTitle.
  ///
  /// In zh, this message translates to:
  /// **'名字颜色'**
  String get accountNameColorTitle;

  /// No description provided for @accountBbsLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录 BBS'**
  String get accountBbsLoggedIn;

  /// No description provided for @accountLoginFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录没成功'**
  String get accountLoginFailedTitle;

  /// No description provided for @accountLoginLinkCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制登录链接'**
  String get accountLoginLinkCopied;

  /// No description provided for @accountLogoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'退出 BBS 账号？'**
  String get accountLogoutTitle;

  /// No description provided for @accountLogoutMsg.
  ///
  /// In zh, this message translates to:
  /// **'会撤销这个启动器的登录凭证并清掉本地账号信息；云端存档不受影响'**
  String get accountLogoutMsg;

  /// No description provided for @accountLogoutBtn.
  ///
  /// In zh, this message translates to:
  /// **'退出登录'**
  String get accountLogoutBtn;

  /// No description provided for @accountCommunityTitle.
  ///
  /// In zh, this message translates to:
  /// **'社区账号'**
  String get accountCommunityTitle;

  /// No description provided for @accountNotSignedIn.
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get accountNotSignedIn;

  /// No description provided for @accountSignedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get accountSignedIn;

  /// No description provided for @accountSigningIn.
  ///
  /// In zh, this message translates to:
  /// **'登录中…'**
  String get accountSigningIn;

  /// No description provided for @accountSignInBbs.
  ///
  /// In zh, this message translates to:
  /// **'登录 BBS'**
  String get accountSignInBbs;

  /// No description provided for @accountCommunityUnconfigured.
  ///
  /// In zh, this message translates to:
  /// **'社区功能未配置'**
  String get accountCommunityUnconfigured;

  /// No description provided for @accountOverrideOffSub.
  ///
  /// In zh, this message translates to:
  /// **'不覆写：按游戏内设置'**
  String get accountOverrideOffSub;

  /// No description provided for @accountOverrideOnBbsSub.
  ///
  /// In zh, this message translates to:
  /// **'启动前覆写 settings.bin（默认使用 BBS 用户名）'**
  String get accountOverrideOnBbsSub;

  /// No description provided for @accountOverrideOnSub.
  ///
  /// In zh, this message translates to:
  /// **'启动前覆写 settings.bin'**
  String get accountOverrideOnSub;

  /// No description provided for @accountIdentityTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏内身份'**
  String get accountIdentityTitle;

  /// No description provided for @accountPlayerName.
  ///
  /// In zh, this message translates to:
  /// **'游戏内名称'**
  String get accountPlayerName;

  /// No description provided for @accountPlayerNameBbsHint.
  ///
  /// In zh, this message translates to:
  /// **'默认使用 BBS 用户名（{name}）'**
  String accountPlayerNameBbsHint(String name);

  /// No description provided for @accountOverrideOnLaunch.
  ///
  /// In zh, this message translates to:
  /// **'启动前覆写'**
  String get accountOverrideOnLaunch;

  /// No description provided for @accountNoClientIdHint.
  ///
  /// In zh, this message translates to:
  /// **'这个构建没配 BBS client_id，社区功能不可用'**
  String get accountNoClientIdHint;

  /// No description provided for @accountLoginMethod.
  ///
  /// In zh, this message translates to:
  /// **'登录方式'**
  String get accountLoginMethod;

  /// No description provided for @accountLoginBrowser.
  ///
  /// In zh, this message translates to:
  /// **'系统浏览器授权'**
  String get accountLoginBrowser;

  /// No description provided for @accountLoginLink.
  ///
  /// In zh, this message translates to:
  /// **'登录链接'**
  String get accountLoginLink;

  /// No description provided for @accountPhoneLabel.
  ///
  /// In zh, this message translates to:
  /// **'手机号'**
  String get accountPhoneLabel;

  /// No description provided for @accountVerified.
  ///
  /// In zh, this message translates to:
  /// **'已验证'**
  String get accountVerified;

  /// No description provided for @accountUnverified.
  ///
  /// In zh, this message translates to:
  /// **'未验证'**
  String get accountUnverified;

  /// No description provided for @accountProfileLabel.
  ///
  /// In zh, this message translates to:
  /// **'账号资料'**
  String get accountProfileLabel;

  /// No description provided for @accountPhoneUnverifiedWarn.
  ///
  /// In zh, this message translates to:
  /// **'手机号未验证时云端写操作会被拒，去 BBS 完成验证'**
  String get accountPhoneUnverifiedWarn;

  /// No description provided for @accountCommunitySubIn.
  ///
  /// In zh, this message translates to:
  /// **'云存档、联机与好友都用这个账号'**
  String get accountCommunitySubIn;

  /// No description provided for @accountCommunitySubOut.
  ///
  /// In zh, this message translates to:
  /// **'登录后可同步云存档、联机与加好友'**
  String get accountCommunitySubOut;

  /// No description provided for @friendsUserFallback.
  ///
  /// In zh, this message translates to:
  /// **'用户 {id}'**
  String friendsUserFallback(String id);

  /// No description provided for @friendsDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除好友'**
  String get friendsDeleteTitle;

  /// No description provided for @friendsDeleteMsg.
  ///
  /// In zh, this message translates to:
  /// **'确定把 {name} 从好友列表删掉？'**
  String friendsDeleteMsg(String name);

  /// No description provided for @friendsSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索好友'**
  String get friendsSearchHint;

  /// No description provided for @friendsAddHint.
  ///
  /// In zh, this message translates to:
  /// **'添加好友'**
  String get friendsAddHint;

  /// No description provided for @friendsTitle.
  ///
  /// In zh, this message translates to:
  /// **'好友'**
  String get friendsTitle;

  /// No description provided for @friendsSignInTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录后查看好友'**
  String get friendsSignInTitle;

  /// No description provided for @friendsSignInMsg.
  ///
  /// In zh, this message translates to:
  /// **'登录社区账号后才能加好友、看到谁在线'**
  String get friendsSignInMsg;

  /// No description provided for @friendsGoSignIn.
  ///
  /// In zh, this message translates to:
  /// **'去登录'**
  String get friendsGoSignIn;

  /// No description provided for @friendsRequestsTitle.
  ///
  /// In zh, this message translates to:
  /// **'好友请求'**
  String get friendsRequestsTitle;

  /// No description provided for @friendsRequestsPending.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条待处理'**
  String friendsRequestsPending(int count);

  /// No description provided for @friendsOnlineSummary.
  ///
  /// In zh, this message translates to:
  /// **'在线 {online} / 共 {total}'**
  String friendsOnlineSummary(int online, int total);

  /// No description provided for @friendsRefreshing.
  ///
  /// In zh, this message translates to:
  /// **'刷新中…'**
  String get friendsRefreshing;

  /// No description provided for @friendsLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取好友…'**
  String get friendsLoading;

  /// No description provided for @friendsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有好友'**
  String get friendsEmptyTitle;

  /// No description provided for @friendsEmptyNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的好友'**
  String get friendsEmptyNoMatch;

  /// No description provided for @friendsEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'点右上角按用户名或数字 ID 添加好友'**
  String get friendsEmptyMsg;

  /// No description provided for @friendsEmptyNoMatchMsg.
  ///
  /// In zh, this message translates to:
  /// **'换个关键词试试'**
  String get friendsEmptyNoMatchMsg;

  /// No description provided for @friendsAddTip.
  ///
  /// In zh, this message translates to:
  /// **'加好友可以按用户名搜，搜不到再填数字用户 ID'**
  String get friendsAddTip;

  /// No description provided for @friendsSomeone.
  ///
  /// In zh, this message translates to:
  /// **'有玩家'**
  String get friendsSomeone;

  /// No description provided for @friendsWantsToAdd.
  ///
  /// In zh, this message translates to:
  /// **'{name} 想加你为好友'**
  String friendsWantsToAdd(String name);

  /// No description provided for @friendsOnline.
  ///
  /// In zh, this message translates to:
  /// **'在线'**
  String get friendsOnline;

  /// No description provided for @friendsPlaying.
  ///
  /// In zh, this message translates to:
  /// **'正在玩 {activity}'**
  String friendsPlaying(String activity);

  /// No description provided for @friendsOffline.
  ///
  /// In zh, this message translates to:
  /// **'离线'**
  String get friendsOffline;

  /// No description provided for @friendsInRoom.
  ///
  /// In zh, this message translates to:
  /// **'已在房间'**
  String get friendsInRoom;

  /// No description provided for @friendsInvited.
  ///
  /// In zh, this message translates to:
  /// **'已邀请'**
  String get friendsInvited;

  /// No description provided for @friendsCooldown.
  ///
  /// In zh, this message translates to:
  /// **'冷却 {sec}s'**
  String friendsCooldown(int sec);

  /// No description provided for @friendsInvite.
  ///
  /// In zh, this message translates to:
  /// **'邀请'**
  String get friendsInvite;

  /// No description provided for @friendsJoin.
  ///
  /// In zh, this message translates to:
  /// **'加入'**
  String get friendsJoin;

  /// No description provided for @friendsRequestJoin.
  ///
  /// In zh, this message translates to:
  /// **'申请加入'**
  String get friendsRequestJoin;

  /// No description provided for @friendsCannotJoin.
  ///
  /// In zh, this message translates to:
  /// **'不可进'**
  String get friendsCannotJoin;

  /// No description provided for @friendsAddDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'按用户名搜人；搜不到也可以直接填对方的数字用户 ID'**
  String get friendsAddDialogMsg;

  /// No description provided for @friendsEnterUsernameErr.
  ///
  /// In zh, this message translates to:
  /// **'输入用户名再搜'**
  String get friendsEnterUsernameErr;

  /// No description provided for @friendsNotLoggedInErr.
  ///
  /// In zh, this message translates to:
  /// **'还没登录或连不上服务器'**
  String get friendsNotLoggedInErr;

  /// No description provided for @friendsNoSearchResult.
  ///
  /// In zh, this message translates to:
  /// **'没搜到人（服务端已排除自己和已有好友）'**
  String get friendsNoSearchResult;

  /// No description provided for @friendsUsernameOrIdHint.
  ///
  /// In zh, this message translates to:
  /// **'用户名 / 数字 ID'**
  String get friendsUsernameOrIdHint;

  /// No description provided for @friendsSearching.
  ///
  /// In zh, this message translates to:
  /// **'搜索中…'**
  String get friendsSearching;

  /// No description provided for @friendsAddById.
  ///
  /// In zh, this message translates to:
  /// **'按 ID 添加用户 {id}'**
  String friendsAddById(int id);

  /// No description provided for @notifyTitle.
  ///
  /// In zh, this message translates to:
  /// **'账户通知'**
  String get notifyTitle;

  /// No description provided for @notifyUnreadCount.
  ///
  /// In zh, this message translates to:
  /// **'未读 {count} 条'**
  String notifyUnreadCount(int count);

  /// No description provided for @notifyMarkAllRead.
  ///
  /// In zh, this message translates to:
  /// **'全部已读'**
  String get notifyMarkAllRead;

  /// No description provided for @notifyEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有通知'**
  String get notifyEmptyTitle;

  /// No description provided for @notifyEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'好友请求、联机邀请会出现在这里'**
  String get notifyEmptyMsg;

  /// No description provided for @notifyUnreadBadge.
  ///
  /// In zh, this message translates to:
  /// **'未读'**
  String get notifyUnreadBadge;

  /// No description provided for @notifyProcessing.
  ///
  /// In zh, this message translates to:
  /// **'处理中…'**
  String get notifyProcessing;

  /// No description provided for @notifyAcceptInvite.
  ///
  /// In zh, this message translates to:
  /// **'接受邀请'**
  String get notifyAcceptInvite;

  /// No description provided for @notifyNotLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'还没登录'**
  String get notifyNotLoggedIn;

  /// No description provided for @notifyFriendAccepted.
  ///
  /// In zh, this message translates to:
  /// **'已同意好友请求'**
  String get notifyFriendAccepted;

  /// No description provided for @notifyFriendDeclined.
  ///
  /// In zh, this message translates to:
  /// **'已拒绝好友请求'**
  String get notifyFriendDeclined;

  /// No description provided for @notifyJoinFailed.
  ///
  /// In zh, this message translates to:
  /// **'没进得去，详情看提示'**
  String get notifyJoinFailed;

  /// No description provided for @notifyJoinedRoom.
  ///
  /// In zh, this message translates to:
  /// **'已进入房间'**
  String get notifyJoinedRoom;

  /// No description provided for @notifyIgnoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'没忽略掉，详情看提示'**
  String get notifyIgnoreFailed;

  /// No description provided for @notifyIgnoredInvite.
  ///
  /// In zh, this message translates to:
  /// **'已忽略这条邀请'**
  String get notifyIgnoredInvite;

  /// No description provided for @notifyActionFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'没成功'**
  String get notifyActionFailedTitle;

  /// No description provided for @loaderJarLabel.
  ///
  /// In zh, this message translates to:
  /// **'Copper 模组加载器'**
  String get loaderJarLabel;

  /// No description provided for @loaderPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 Copper 模组加载器'**
  String get loaderPickerTitle;

  /// No description provided for @loaderPickLocal.
  ///
  /// In zh, this message translates to:
  /// **'选本地 jar…'**
  String get loaderPickLocal;

  /// No description provided for @loaderCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法把加载器复制进加载器库'**
  String get loaderCopyFailed;

  /// No description provided for @loaderRecommendedTag.
  ///
  /// In zh, this message translates to:
  /// **'  ·  推荐'**
  String get loaderRecommendedTag;

  /// No description provided for @loaderUnsupportedTag.
  ///
  /// In zh, this message translates to:
  /// **'  ·  不支持当前游戏版本'**
  String get loaderUnsupportedTag;

  /// No description provided for @loaderNoneVanilla.
  ///
  /// In zh, this message translates to:
  /// **'不用加载器（原版启动）'**
  String get loaderNoneVanilla;

  /// No description provided for @loaderDownloaded.
  ///
  /// In zh, this message translates to:
  /// **'（已下载）'**
  String get loaderDownloaded;

  /// No description provided for @loaderDownloadedCurrent.
  ///
  /// In zh, this message translates to:
  /// **'（已下载，当前在用）'**
  String get loaderDownloadedCurrent;

  /// No description provided for @loaderDownloadTag.
  ///
  /// In zh, this message translates to:
  /// **'{tag}（下载）'**
  String loaderDownloadTag(String tag);

  /// No description provided for @loaderMinCompatDesc.
  ///
  /// In zh, this message translates to:
  /// **'最低兼容 Mindustry v{ver}；库里已有的直接复用，不重复下载'**
  String loaderMinCompatDesc(String ver);

  /// No description provided for @loaderGameCompatDesc.
  ///
  /// In zh, this message translates to:
  /// **'当前游戏版本 {ver}；库里已有的直接复用，不重复下载'**
  String loaderGameCompatDesc(String ver);

  /// No description provided for @loaderNoCompatWarn.
  ///
  /// In zh, this message translates to:
  /// **'适配表里没有标记兼容 {ver} 的加载器，选了可能启动失败'**
  String loaderNoCompatWarn(String ver);

  /// No description provided for @loaderSelectHint.
  ///
  /// In zh, this message translates to:
  /// **'选一个加载器'**
  String get loaderSelectHint;

  /// No description provided for @loaderQueryingRemote.
  ///
  /// In zh, this message translates to:
  /// **'正在查询远程版本…'**
  String get loaderQueryingRemote;

  /// No description provided for @missingModsTitle.
  ///
  /// In zh, this message translates to:
  /// **'这些模组没补回来'**
  String get missingModsTitle;

  /// No description provided for @cloudBackupTargetFallback.
  ///
  /// In zh, this message translates to:
  /// **'这个版本'**
  String get cloudBackupTargetFallback;

  /// No description provided for @cloudBackupTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机自备份'**
  String get cloudBackupTitle;

  /// No description provided for @cloudBackupDesc.
  ///
  /// In zh, this message translates to:
  /// **'{target}每次被云端存档覆盖之前，都会先把本机那份留在这里（只保留最近 {keep} 份）。选一份就能把本机覆盖回去 —— 覆盖前还会再留一份新的，所以这一步同样能退回去。'**
  String cloudBackupDesc(String target, int keep);

  /// No description provided for @cloudBackupEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有备份。每次用云端存档覆盖本机时会自动留一份。'**
  String get cloudBackupEmpty;

  /// No description provided for @onlinePresetInviteOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅邀请'**
  String get onlinePresetInviteOnly;

  /// No description provided for @onlinePresetFriends.
  ///
  /// In zh, this message translates to:
  /// **'仅好友'**
  String get onlinePresetFriends;

  /// No description provided for @onlinePresetPublic.
  ///
  /// In zh, this message translates to:
  /// **'公开'**
  String get onlinePresetPublic;

  /// No description provided for @onlineNeedAccountTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要社区账号'**
  String get onlineNeedAccountTitle;

  /// No description provided for @onlineNeedAccountText.
  ///
  /// In zh, this message translates to:
  /// **'创建 / 加入房间需要先登录社区账号；LanLink 用社区模组房间码，不登录也能加入'**
  String get onlineNeedAccountText;

  /// No description provided for @onlineServiceDownTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机服务暂不可用'**
  String get onlineServiceDownTitle;

  /// No description provided for @onlineRelayDownText.
  ///
  /// In zh, this message translates to:
  /// **'联机中继当前不可用，开房后可能连不上'**
  String get onlineRelayDownText;

  /// No description provided for @onlineFeatureClosedText.
  ///
  /// In zh, this message translates to:
  /// **'联机功能当前未开放'**
  String get onlineFeatureClosedText;

  /// No description provided for @onlineReconnectingTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机断开，正在重连'**
  String get onlineReconnectingTitle;

  /// No description provided for @onlineReconnectAttempt.
  ///
  /// In zh, this message translates to:
  /// **'第 {attempt}/3 次{suffix}'**
  String onlineReconnectAttempt(int attempt, String suffix);

  /// No description provided for @onlineChannelErrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机通道异常'**
  String get onlineChannelErrorTitle;

  /// No description provided for @onlineRetryAfterSec.
  ///
  /// In zh, this message translates to:
  /// **'{sec} 秒后可重试'**
  String onlineRetryAfterSec(int sec);

  /// No description provided for @onlineNetworkUnstableTitle.
  ///
  /// In zh, this message translates to:
  /// **'网络不稳定'**
  String get onlineNetworkUnstableTitle;

  /// No description provided for @onlineHeartbeatFailText.
  ///
  /// In zh, this message translates to:
  /// **'心跳失败 {count} 次，游戏里可能卡顿'**
  String onlineHeartbeatFailText(int count);

  /// No description provided for @onlineRoomClosingTitle.
  ///
  /// In zh, this message translates to:
  /// **'房间正在关闭'**
  String get onlineRoomClosingTitle;

  /// No description provided for @onlineRoomExpiredTitle.
  ///
  /// In zh, this message translates to:
  /// **'房间已过期'**
  String get onlineRoomExpiredTitle;

  /// No description provided for @onlineRoomClosedHint.
  ///
  /// In zh, this message translates to:
  /// **'房间关闭后房间码会失效，需要重新开房'**
  String get onlineRoomClosedHint;

  /// No description provided for @onlineLanLinkJoinedTitle.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 已加入'**
  String get onlineLanLinkJoinedTitle;

  /// No description provided for @onlineLanLinkLeave.
  ///
  /// In zh, this message translates to:
  /// **'离开 LanLink 房间'**
  String get onlineLanLinkLeave;

  /// No description provided for @onlineLanLinkRoomFallback.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 房间'**
  String get onlineLanLinkRoomFallback;

  /// No description provided for @onlineLanLinkLocalBridge.
  ///
  /// In zh, this message translates to:
  /// **'{code}  {name} · 本机桥 {addr}；进游戏在「局域网游戏」里找它'**
  String onlineLanLinkLocalBridge(String code, String name, String addr);

  /// No description provided for @onlineStatusSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'创建房间、加入房间与房间运行状态都在这里'**
  String get onlineStatusSubtitle;

  /// No description provided for @onlineRestoringRoom.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复房间…'**
  String get onlineRestoringRoom;

  /// No description provided for @onlineCreatingRoom.
  ///
  /// In zh, this message translates to:
  /// **'正在开启房间…'**
  String get onlineCreatingRoom;

  /// No description provided for @onlineJoiningRoom.
  ///
  /// In zh, this message translates to:
  /// **'正在加入房间…'**
  String get onlineJoiningRoom;

  /// No description provided for @onlineRefreshRoomHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新房间状态'**
  String get onlineRefreshRoomHint;

  /// No description provided for @onlineRoleHost.
  ///
  /// In zh, this message translates to:
  /// **'房主'**
  String get onlineRoleHost;

  /// No description provided for @onlineRoleMember.
  ///
  /// In zh, this message translates to:
  /// **'成员'**
  String get onlineRoleMember;

  /// No description provided for @onlineStatusActive.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get onlineStatusActive;

  /// No description provided for @onlineStatusClosing.
  ///
  /// In zh, this message translates to:
  /// **'正在关闭'**
  String get onlineStatusClosing;

  /// No description provided for @onlineStatusExpired.
  ///
  /// In zh, this message translates to:
  /// **'已过期'**
  String get onlineStatusExpired;

  /// No description provided for @onlineSignedOutPrompt.
  ///
  /// In zh, this message translates to:
  /// **'创建或加入房间需要先登录社区账号；LanLink 用社区模组的房间码，不登录也能加入。'**
  String get onlineSignedOutPrompt;

  /// No description provided for @onlineLanLinkJoin.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 加入'**
  String get onlineLanLinkJoin;

  /// No description provided for @onlineTabCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建房间'**
  String get onlineTabCreate;

  /// No description provided for @onlineTabJoin.
  ///
  /// In zh, this message translates to:
  /// **'加入房间'**
  String get onlineTabJoin;

  /// No description provided for @onlineRoomNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'房间名'**
  String get onlineRoomNameLabel;

  /// No description provided for @onlineRoomNameHint.
  ///
  /// In zh, this message translates to:
  /// **'好友在邀请里看到的房间名'**
  String get onlineRoomNameHint;

  /// No description provided for @onlineMaxPlayersTitle.
  ///
  /// In zh, this message translates to:
  /// **'人数'**
  String get onlineMaxPlayersTitle;

  /// No description provided for @onlineMaxPlayersDesc.
  ///
  /// In zh, this message translates to:
  /// **'房间最多容纳的玩家数'**
  String get onlineMaxPlayersDesc;

  /// No description provided for @onlinePlayerCountOption.
  ///
  /// In zh, this message translates to:
  /// **'{count} 人'**
  String onlinePlayerCountOption(int count);

  /// No description provided for @onlineApprovalTitle.
  ///
  /// In zh, this message translates to:
  /// **'进房需我同意'**
  String get onlineApprovalTitle;

  /// No description provided for @onlineApprovalOnDesc.
  ///
  /// In zh, this message translates to:
  /// **'符合加入条件的人也要我同意才进得来'**
  String get onlineApprovalOnDesc;

  /// No description provided for @onlineApprovalOffDesc.
  ///
  /// In zh, this message translates to:
  /// **'符合条件的人拿到房间码就能直接进'**
  String get onlineApprovalOffDesc;

  /// No description provided for @onlineApprovalUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'服务端暂不支持「需我同意」这一项'**
  String get onlineApprovalUnsupported;

  /// No description provided for @onlineJoinPresetLabel.
  ///
  /// In zh, this message translates to:
  /// **'加入方式预设'**
  String get onlineJoinPresetLabel;

  /// No description provided for @onlineReloadCaps.
  ///
  /// In zh, this message translates to:
  /// **'重新读取联机能力'**
  String get onlineReloadCaps;

  /// No description provided for @onlineRoomCodeLabel.
  ///
  /// In zh, this message translates to:
  /// **'房间码'**
  String get onlineRoomCodeLabel;

  /// No description provided for @onlineRoomCodeHint.
  ///
  /// In zh, this message translates to:
  /// **'6~12 位房间码，可粘贴整段分享文本'**
  String get onlineRoomCodeHint;

  /// No description provided for @onlineJoinHint.
  ///
  /// In zh, this message translates to:
  /// **'向房主要 6 位房间码；房间码只是入口，能不能进看房主设的加入方式。加入后启动游戏，在「局域网游戏」里找房间。'**
  String get onlineJoinHint;

  /// No description provided for @onlinePasteCode.
  ///
  /// In zh, this message translates to:
  /// **'粘贴房间码'**
  String get onlinePasteCode;

  /// No description provided for @onlineLanLinkDesc.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 用社区模组的 MDT-XXXXXX 房间码加入；它和官方联机都占本机 6567 端口，两者不能同时开。加入后进游戏，在「局域网游戏」里找房间。'**
  String get onlineLanLinkDesc;

  /// No description provided for @onlineCollapseAdvanced.
  ///
  /// In zh, this message translates to:
  /// **'收起高级选项'**
  String get onlineCollapseAdvanced;

  /// No description provided for @onlineExpandAdvanced.
  ///
  /// In zh, this message translates to:
  /// **'展开高级选项'**
  String get onlineExpandAdvanced;

  /// No description provided for @onlineLoadingCaps.
  ///
  /// In zh, this message translates to:
  /// **'正在读取服务端能力…'**
  String get onlineLoadingCaps;

  /// No description provided for @onlineVisibilityTitle.
  ///
  /// In zh, this message translates to:
  /// **'谁能看到房间'**
  String get onlineVisibilityTitle;

  /// No description provided for @onlineVisibilityDesc.
  ///
  /// In zh, this message translates to:
  /// **'只决定房间会不会出现在大厅列表里'**
  String get onlineVisibilityDesc;

  /// No description provided for @onlineJoinPolicyTitle.
  ///
  /// In zh, this message translates to:
  /// **'谁能加入'**
  String get onlineJoinPolicyTitle;

  /// No description provided for @onlineJoinPolicyDesc.
  ///
  /// In zh, this message translates to:
  /// **'只决定谁有资格进这个房间'**
  String get onlineJoinPolicyDesc;

  /// No description provided for @onlineOrthoHint.
  ///
  /// In zh, this message translates to:
  /// **'可见范围与加入方式是两个正交选项；「需我同意」是独立的开关。'**
  String get onlineOrthoHint;

  /// No description provided for @onlineApprovalBadge.
  ///
  /// In zh, this message translates to:
  /// **'需我同意'**
  String get onlineApprovalBadge;

  /// No description provided for @onlineLaunchCurrentGame.
  ///
  /// In zh, this message translates to:
  /// **'启动当前游戏'**
  String get onlineLaunchCurrentGame;

  /// No description provided for @onlineInviteFriends.
  ///
  /// In zh, this message translates to:
  /// **'邀请好友'**
  String get onlineInviteFriends;

  /// No description provided for @onlineShareRoom.
  ///
  /// In zh, this message translates to:
  /// **'分享房间信息'**
  String get onlineShareRoom;

  /// No description provided for @onlineShareRoomLabel.
  ///
  /// In zh, this message translates to:
  /// **'房间信息'**
  String get onlineShareRoomLabel;

  /// No description provided for @onlineCopyDiag.
  ///
  /// In zh, this message translates to:
  /// **'复制诊断'**
  String get onlineCopyDiag;

  /// No description provided for @onlineDiagLabel.
  ///
  /// In zh, this message translates to:
  /// **'诊断信息'**
  String get onlineDiagLabel;

  /// No description provided for @onlineRebuildRoom.
  ///
  /// In zh, this message translates to:
  /// **'重建房间'**
  String get onlineRebuildRoom;

  /// No description provided for @onlineClosingRoom.
  ///
  /// In zh, this message translates to:
  /// **'正在关闭…'**
  String get onlineClosingRoom;

  /// No description provided for @onlineCloseRoom.
  ///
  /// In zh, this message translates to:
  /// **'关闭房间'**
  String get onlineCloseRoom;

  /// No description provided for @onlineLeavingRoom.
  ///
  /// In zh, this message translates to:
  /// **'正在离开…'**
  String get onlineLeavingRoom;

  /// No description provided for @onlineLeaveRoom.
  ///
  /// In zh, this message translates to:
  /// **'离开房间'**
  String get onlineLeaveRoom;

  /// No description provided for @onlineNoCodeVisibility.
  ///
  /// In zh, this message translates to:
  /// **'这个可见范围没有房间码，只能靠邀请进入'**
  String get onlineNoCodeVisibility;

  /// No description provided for @onlineCodeAfterStart.
  ///
  /// In zh, this message translates to:
  /// **'开启房间后显示房间码'**
  String get onlineCodeAfterStart;

  /// No description provided for @onlineMembersInvitesTitle.
  ///
  /// In zh, this message translates to:
  /// **'房间成员与邀请'**
  String get onlineMembersInvitesTitle;

  /// No description provided for @onlineReceivedInvitesTitle.
  ///
  /// In zh, this message translates to:
  /// **'收到的邀请'**
  String get onlineReceivedInvitesTitle;

  /// No description provided for @onlineMembersInvitesSub.
  ///
  /// In zh, this message translates to:
  /// **'成员、待处理的加入申请与房间邀请'**
  String get onlineMembersInvitesSub;

  /// No description provided for @onlineReceivedInvitesSub.
  ///
  /// In zh, this message translates to:
  /// **'好友发来的房间邀请 5 分钟内有效'**
  String get onlineReceivedInvitesSub;

  /// No description provided for @onlineRefreshListHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新列表'**
  String get onlineRefreshListHint;

  /// No description provided for @onlineInvitesSignInTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录后查看房间邀请'**
  String get onlineInvitesSignInTitle;

  /// No description provided for @onlineInvitesSignInMsg.
  ///
  /// In zh, this message translates to:
  /// **'好友在房间里点「邀请」后，这里会出现可加入的房间'**
  String get onlineInvitesSignInMsg;

  /// No description provided for @onlineNoMembersTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有成员加入'**
  String get onlineNoMembersTitle;

  /// No description provided for @onlineNoMembersMsg.
  ///
  /// In zh, this message translates to:
  /// **'把房间码发给朋友，或点上方「邀请好友」'**
  String get onlineNoMembersMsg;

  /// No description provided for @onlineNoRequestsTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有待处理的加入申请'**
  String get onlineNoRequestsTitle;

  /// No description provided for @onlineNoRequestsMsg.
  ///
  /// In zh, this message translates to:
  /// **'有人申请加入时，这里会出现同意 / 拒绝按钮'**
  String get onlineNoRequestsMsg;

  /// No description provided for @onlineNoInvitesTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有收到邀请'**
  String get onlineNoInvitesTitle;

  /// No description provided for @onlineNoInvitesMsg.
  ///
  /// In zh, this message translates to:
  /// **'好友在「好友」页或房间里点「邀请」；也可以直接把房间码发给朋友'**
  String get onlineNoInvitesMsg;

  /// No description provided for @onlineSelfLabel.
  ///
  /// In zh, this message translates to:
  /// **'我'**
  String get onlineSelfLabel;

  /// No description provided for @onlineRequestSent.
  ///
  /// In zh, this message translates to:
  /// **'已发送'**
  String get onlineRequestSent;

  /// No description provided for @onlineAddFriend.
  ///
  /// In zh, this message translates to:
  /// **'加好友'**
  String get onlineAddFriend;

  /// No description provided for @onlineAppliedDefault.
  ///
  /// In zh, this message translates to:
  /// **'申请加入房间'**
  String get onlineAppliedDefault;

  /// No description provided for @onlineAppliedAgo.
  ///
  /// In zh, this message translates to:
  /// **'{time}申请'**
  String onlineAppliedAgo(String time);

  /// No description provided for @onlineRoomFallback.
  ///
  /// In zh, this message translates to:
  /// **'房间'**
  String get onlineRoomFallback;

  /// No description provided for @onlineInvitedYouTo.
  ///
  /// In zh, this message translates to:
  /// **'用户 {id} 邀请你加入{room}'**
  String onlineInvitedYouTo(String id, String room);

  /// No description provided for @onlineInviteValidity.
  ///
  /// In zh, this message translates to:
  /// **'邀请 5 分钟内有效，加入后会占用房间名额'**
  String get onlineInviteValidity;

  /// No description provided for @onlineRulesTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机说明与规则'**
  String get onlineRulesTitle;

  /// No description provided for @onlineRulesSub.
  ///
  /// In zh, this message translates to:
  /// **'房间码、可见范围与端口占用的说明'**
  String get onlineRulesSub;

  /// No description provided for @onlineCollapseRules.
  ///
  /// In zh, this message translates to:
  /// **'收起说明与规则'**
  String get onlineCollapseRules;

  /// No description provided for @onlineExpandRules.
  ///
  /// In zh, this message translates to:
  /// **'展开说明与规则'**
  String get onlineExpandRules;

  /// No description provided for @onlineRule1.
  ///
  /// In zh, this message translates to:
  /// **'房间码只发给信任的人，不要发到公开场合；房间码只是入口，能不能进看房间的加入方式。'**
  String get onlineRule1;

  /// No description provided for @onlineRule2.
  ///
  /// In zh, this message translates to:
  /// **'可见范围只决定谁能发现房间，加入方式只决定谁有资格；大厅点击、邀请链接同样只是入口。'**
  String get onlineRule2;

  /// No description provided for @onlineRule3.
  ///
  /// In zh, this message translates to:
  /// **'房间数据由社区中继转发，服务器忙的时候要等一会儿才能连上；进游戏后在「局域网游戏」里找房间，找不到再直连页面提示的地址。'**
  String get onlineRule3;

  /// No description provided for @onlineRule4.
  ///
  /// In zh, this message translates to:
  /// **'房间开启后，房间名 / 人数 / 可见范围 / 加入方式都不能改；要改先关闭房间再重新开房，房间码会跟着换。'**
  String get onlineRule4;

  /// No description provided for @onlineRule5.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 走社区模组的房间码（MDT-XXXXXX），与官方联机不能同时开：两者都占本机 6567 端口。'**
  String get onlineRule5;

  /// No description provided for @onlineMyRoom.
  ///
  /// In zh, this message translates to:
  /// **'我的房间'**
  String get onlineMyRoom;

  /// No description provided for @onlineNamedRoom.
  ///
  /// In zh, this message translates to:
  /// **'{name} 的房间'**
  String onlineNamedRoom(String name);

  /// No description provided for @onlineNeedAccountContent.
  ///
  /// In zh, this message translates to:
  /// **'创建或加入房间需要先登录社区账号'**
  String get onlineNeedAccountContent;

  /// No description provided for @onlineCopiedLabel.
  ///
  /// In zh, this message translates to:
  /// **'已复制{label}'**
  String onlineCopiedLabel(String label);

  /// No description provided for @onlineServerClosedTitle.
  ///
  /// In zh, this message translates to:
  /// **'服务端暂未开放'**
  String get onlineServerClosedTitle;

  /// No description provided for @onlineEmptyCodeErr.
  ///
  /// In zh, this message translates to:
  /// **'还没有房间码，先向房主要 6 位房间码'**
  String get onlineEmptyCodeErr;

  /// No description provided for @onlineInvalidCodeErr.
  ///
  /// In zh, this message translates to:
  /// **'房间码格式不对，请输入 6~12 位十六进制'**
  String get onlineInvalidCodeErr;

  /// No description provided for @onlineLeaveOfficialFirstTitle.
  ///
  /// In zh, this message translates to:
  /// **'先退出官方联机房间'**
  String get onlineLeaveOfficialFirstTitle;

  /// No description provided for @onlineLeaveOfficialFirstContent.
  ///
  /// In zh, this message translates to:
  /// **'LanLink 与官方联机都占本机 6567 端口，同时开会冲突'**
  String get onlineLeaveOfficialFirstContent;

  /// No description provided for @onlineLanLinkJoinedNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'已加入 LanLink 房间'**
  String get onlineLanLinkJoinedNoticeTitle;

  /// No description provided for @onlineLanLinkJoinedNoticeContent.
  ///
  /// In zh, this message translates to:
  /// **'{code} {name} · 进游戏在「局域网游戏」里找它'**
  String onlineLanLinkJoinedNoticeContent(String code, String name);

  /// No description provided for @onlineLanLinkLeftToast.
  ///
  /// In zh, this message translates to:
  /// **'已离开 LanLink 房间'**
  String get onlineLanLinkLeftToast;

  /// No description provided for @onlineSelectVersionFirst.
  ///
  /// In zh, this message translates to:
  /// **'先在主页选一个游戏版本'**
  String get onlineSelectVersionFirst;

  /// No description provided for @onlineLeaveRoomTitle.
  ///
  /// In zh, this message translates to:
  /// **'退出房间？'**
  String get onlineLeaveRoomTitle;

  /// No description provided for @onlineLeaveRoomMsg.
  ///
  /// In zh, this message translates to:
  /// **'退出后要重新拿房间码或邀请才能回来。'**
  String get onlineLeaveRoomMsg;

  /// No description provided for @onlineCloseRoomTitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭房间？'**
  String get onlineCloseRoomTitle;

  /// No description provided for @onlineCloseRoomMsg.
  ///
  /// In zh, this message translates to:
  /// **'关闭后房间码会失效，成员会被断开；重新开房会生成新的房间码。'**
  String get onlineCloseRoomMsg;

  /// No description provided for @onlineOnlyHostRebuildTitle.
  ///
  /// In zh, this message translates to:
  /// **'只有房主能重建'**
  String get onlineOnlyHostRebuildTitle;

  /// No description provided for @onlineOnlyHostRebuildContent.
  ///
  /// In zh, this message translates to:
  /// **'成员先退出房间，再让房主重新开房'**
  String get onlineOnlyHostRebuildContent;

  /// No description provided for @onlineCloseFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'房间没关掉'**
  String get onlineCloseFailedTitle;

  /// No description provided for @onlineTryAgainShortly.
  ///
  /// In zh, this message translates to:
  /// **'稍等一下再试'**
  String get onlineTryAgainShortly;

  /// No description provided for @onlineStartRoomFirstTitle.
  ///
  /// In zh, this message translates to:
  /// **'先开启房间'**
  String get onlineStartRoomFirstTitle;

  /// No description provided for @onlineStartRoomFirstContent.
  ///
  /// In zh, this message translates to:
  /// **'房间开启后才能邀请好友'**
  String get onlineStartRoomFirstContent;

  /// No description provided for @onlineShareTemplate.
  ///
  /// In zh, this message translates to:
  /// **'【Copper 联机】{name}\n房间码 {code}\n房间码只是入口；能不能进看房间的加入方式\n用 Copper 启动器 → 联机 → 加入房间，输入这个码'**
  String onlineShareTemplate(String name, String code);

  /// No description provided for @onlineRoomGeneric.
  ///
  /// In zh, this message translates to:
  /// **'联机房间'**
  String get onlineRoomGeneric;

  /// No description provided for @onlineStageSignedOutTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没登录社区账号'**
  String get onlineStageSignedOutTitle;

  /// No description provided for @onlineStageIdleTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有开启房间'**
  String get onlineStageIdleTitle;

  /// No description provided for @onlineStageSignedOutSub.
  ///
  /// In zh, this message translates to:
  /// **'登录后即可创建房间、用房间码加入好友的房间'**
  String get onlineStageSignedOutSub;

  /// No description provided for @onlineStageIdleSub.
  ///
  /// In zh, this message translates to:
  /// **'创建房间并把房间码发给朋友，或用房间码加入'**
  String get onlineStageIdleSub;

  /// No description provided for @onlineStageCreatingSub.
  ///
  /// In zh, this message translates to:
  /// **'正在向社区中继申请房间，稍等片刻'**
  String get onlineStageCreatingSub;

  /// No description provided for @onlineStageJoiningSub.
  ///
  /// In zh, this message translates to:
  /// **'正在校验房间码并接入联机通道'**
  String get onlineStageJoiningSub;

  /// No description provided for @onlineStageHostingSub.
  ///
  /// In zh, this message translates to:
  /// **'房间已开启，你是房主；把房间码或邀请发给朋友'**
  String get onlineStageHostingSub;

  /// No description provided for @onlineStageGuestingSub.
  ///
  /// In zh, this message translates to:
  /// **'你已作为成员加入房间；启动游戏后在「局域网游戏」里找它'**
  String get onlineStageGuestingSub;

  /// No description provided for @onlinePhaseReconnecting.
  ///
  /// In zh, this message translates to:
  /// **'联机断开了，正在重连（{attempt}/3）…{retry}'**
  String onlinePhaseReconnecting(int attempt, String retry);

  /// No description provided for @onlinePhasePreparing.
  ///
  /// In zh, this message translates to:
  /// **'正在准备联机…'**
  String get onlinePhasePreparing;

  /// No description provided for @onlinePhaseReady.
  ///
  /// In zh, this message translates to:
  /// **'可以进游戏了'**
  String get onlinePhaseReady;

  /// No description provided for @onlinePhaseFailed.
  ///
  /// In zh, this message translates to:
  /// **'连不上联机服务器{retry}'**
  String onlinePhaseFailed(String retry);

  /// No description provided for @onlinePhaseIdle.
  ///
  /// In zh, this message translates to:
  /// **'房间已开启，等待准备联机'**
  String get onlinePhaseIdle;

  /// No description provided for @onlineProxyErrorHint.
  ///
  /// In zh, this message translates to:
  /// **'联机通道没起来，先点上面的「重试」'**
  String get onlineProxyErrorHint;

  /// No description provided for @onlineProxyPreparingHint.
  ///
  /// In zh, this message translates to:
  /// **'正在准备联机通道…'**
  String get onlineProxyPreparingHint;

  /// No description provided for @onlineProxyHostHint.
  ///
  /// In zh, this message translates to:
  /// **'进游戏并开「主机」房间，好友就能进来'**
  String get onlineProxyHostHint;

  /// No description provided for @onlineProxyGuestHint.
  ///
  /// In zh, this message translates to:
  /// **'进游戏 → 加入游戏 → 在「局域网游戏」里找房间（没出现就直连 {addr}）'**
  String onlineProxyGuestHint(String addr);

  /// No description provided for @onlineRetryNowSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（正在重试…）'**
  String get onlineRetryNowSuffix;

  /// No description provided for @onlineRetryInSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（{sec} 秒后自动重试）'**
  String onlineRetryInSuffix(int sec);

  /// No description provided for @onlineVisPrivate.
  ///
  /// In zh, this message translates to:
  /// **'不在列表里出现'**
  String get onlineVisPrivate;

  /// No description provided for @onlineVisFriends.
  ///
  /// In zh, this message translates to:
  /// **'仅好友列表可见'**
  String get onlineVisFriends;

  /// No description provided for @onlineVisPublic.
  ///
  /// In zh, this message translates to:
  /// **'所有人可见'**
  String get onlineVisPublic;

  /// No description provided for @onlinePolicyInviteOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅受邀者'**
  String get onlinePolicyInviteOnly;

  /// No description provided for @onlinePolicyPublic.
  ///
  /// In zh, this message translates to:
  /// **'任何入口都可进'**
  String get onlinePolicyPublic;

  /// No description provided for @onlinePolicyOpen.
  ///
  /// In zh, this message translates to:
  /// **'拿到房间码就能进'**
  String get onlinePolicyOpen;

  /// No description provided for @onlinePeerJoining.
  ///
  /// In zh, this message translates to:
  /// **'加入中'**
  String get onlinePeerJoining;

  /// No description provided for @onlinePeerDisconnected.
  ///
  /// In zh, this message translates to:
  /// **'已断开'**
  String get onlinePeerDisconnected;

  /// No description provided for @onlineOnlineRatio.
  ///
  /// In zh, this message translates to:
  /// **'{online} / {max} 人'**
  String onlineOnlineRatio(String online, String max);

  /// No description provided for @onlineTabMembers.
  ///
  /// In zh, this message translates to:
  /// **'成员 {count}'**
  String onlineTabMembers(int count);

  /// No description provided for @onlineTabRequests.
  ///
  /// In zh, this message translates to:
  /// **'申请 {count}'**
  String onlineTabRequests(int count);

  /// No description provided for @onlineTabInvites.
  ///
  /// In zh, this message translates to:
  /// **'邀请 {count}'**
  String onlineTabInvites(int count);

  /// No description provided for @onlineCurrentPolicy.
  ///
  /// In zh, this message translates to:
  /// **'当前：{vis} · {policy}'**
  String onlineCurrentPolicy(String vis, String policy);

  /// No description provided for @onlineSignInOrCheckNet.
  ///
  /// In zh, this message translates to:
  /// **'先登录，或检查网络'**
  String get onlineSignInOrCheckNet;

  /// No description provided for @onlineFriendRequestSent.
  ///
  /// In zh, this message translates to:
  /// **'已发送好友请求'**
  String get onlineFriendRequestSent;

  /// No description provided for @onlineAddFriendFailed.
  ///
  /// In zh, this message translates to:
  /// **'加好友失败'**
  String get onlineAddFriendFailed;

  /// No description provided for @onlineInviteDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'邀请好友加入'**
  String get onlineInviteDialogTitle;

  /// No description provided for @onlineInviteIdErr.
  ///
  /// In zh, this message translates to:
  /// **'填对方的用户 ID（数字）'**
  String get onlineInviteIdErr;

  /// No description provided for @onlineInviteNoFriendsHint.
  ///
  /// In zh, this message translates to:
  /// **'还没有好友；可以先把房间码发给他，或在下面填用户 ID'**
  String get onlineInviteNoFriendsHint;

  /// No description provided for @onlineInviteFriendsHint.
  ///
  /// In zh, this message translates to:
  /// **'点好友右边的「邀请」，邀请 5 分钟内有效'**
  String get onlineInviteFriendsHint;

  /// No description provided for @onlineInviteUserIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'好友用户 ID（数字）'**
  String get onlineInviteUserIdLabel;

  /// No description provided for @onlineInviting.
  ///
  /// In zh, this message translates to:
  /// **'正在邀请…'**
  String get onlineInviting;

  /// No description provided for @onlineCopyRoomCode.
  ///
  /// In zh, this message translates to:
  /// **'复制房间码'**
  String get onlineCopyRoomCode;

  /// No description provided for @onlineSendingInvite.
  ///
  /// In zh, this message translates to:
  /// **'正在发送…'**
  String get onlineSendingInvite;

  /// No description provided for @onlineSendInvite.
  ///
  /// In zh, this message translates to:
  /// **'发送邀请'**
  String get onlineSendInvite;

  /// No description provided for @onlineLanLinkDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'填房主给的 MDT-XXXXXX 房间码；加入后进游戏，在「局域网游戏」里找这个房间'**
  String get onlineLanLinkDialogMsg;

  /// No description provided for @onlineLanLinkCodeFormatErr.
  ///
  /// In zh, this message translates to:
  /// **'房间码是 MDT- 加 6 位，例如 MDT-8FB633'**
  String get onlineLanLinkCodeFormatErr;

  /// No description provided for @onlineLanLinkNotFoundErr.
  ///
  /// In zh, this message translates to:
  /// **'房间不存在或已关闭'**
  String get onlineLanLinkNotFoundErr;

  /// No description provided for @onlineJoinFailedCode.
  ///
  /// In zh, this message translates to:
  /// **'加入失败（{code}）'**
  String onlineJoinFailedCode(String code);

  /// No description provided for @onlineJoinFailedGeneric.
  ///
  /// In zh, this message translates to:
  /// **'加入失败'**
  String get onlineJoinFailedGeneric;

  /// No description provided for @onlineJoinFailedErr.
  ///
  /// In zh, this message translates to:
  /// **'加入失败：{err}'**
  String onlineJoinFailedErr(String err);

  /// No description provided for @onlineLanLinkCodeLabel.
  ///
  /// In zh, this message translates to:
  /// **'房间码（MDT-XXXXXX）'**
  String get onlineLanLinkCodeLabel;

  /// No description provided for @commonUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知'**
  String get commonUnknown;

  /// No description provided for @commonMoreActions.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get commonMoreActions;

  /// No description provided for @cloudSignInOrCheckNet.
  ///
  /// In zh, this message translates to:
  /// **'请先登录或检查网络连接'**
  String get cloudSignInOrCheckNet;

  /// No description provided for @cloudDefaultSave.
  ///
  /// In zh, this message translates to:
  /// **'默认存档'**
  String get cloudDefaultSave;

  /// No description provided for @cloudSignInPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请先登录社区账号'**
  String get cloudSignInPrompt;

  /// No description provided for @cloudDownloadDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'从云端下载完成'**
  String get cloudDownloadDoneTitle;

  /// No description provided for @cloudDownloadFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'从云端下载失败'**
  String get cloudDownloadFailedTitle;

  /// No description provided for @cloudNoLocalVersions.
  ///
  /// In zh, this message translates to:
  /// **'本机还没有已安装的游戏版本'**
  String get cloudNoLocalVersions;

  /// No description provided for @cloudBindExistingTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联到已有版本'**
  String get cloudBindExistingTitle;

  /// No description provided for @cloudBindPickPrompt.
  ///
  /// In zh, this message translates to:
  /// **'选择要与「{slot}」关联的本机版本：'**
  String cloudBindPickPrompt(String slot);

  /// No description provided for @cloudTagProcessFailed.
  ///
  /// In zh, this message translates to:
  /// **'处理版本标签失败'**
  String get cloudTagProcessFailed;

  /// No description provided for @cloudUnisolatedTitle.
  ///
  /// In zh, this message translates to:
  /// **'该版本未开启数据目录隔离'**
  String get cloudUnisolatedTitle;

  /// No description provided for @cloudUnisolatedContent.
  ///
  /// In zh, this message translates to:
  /// **'未隔离版本共用默认目录，关联后不会按独立实例区分；如需独立存档请先开启隔离。'**
  String get cloudUnisolatedContent;

  /// No description provided for @cloudVersionAlreadyBound.
  ///
  /// In zh, this message translates to:
  /// **'「{tag}」当前已关联「{slot}」'**
  String cloudVersionAlreadyBound(String tag, String slot);

  /// No description provided for @cloudSlotAlreadyBound.
  ///
  /// In zh, this message translates to:
  /// **'这份云端存档当前已关联 {profile}'**
  String cloudSlotAlreadyBound(String profile);

  /// No description provided for @cloudOverwriteBindTitle.
  ///
  /// In zh, this message translates to:
  /// **'覆盖现有关联？'**
  String get cloudOverwriteBindTitle;

  /// No description provided for @cloudOverwriteBindNote.
  ///
  /// In zh, this message translates to:
  /// **'继续将建立新的关联，原关联仅解除绑定，不会删除云端或本机存档。'**
  String get cloudOverwriteBindNote;

  /// No description provided for @cloudConfirmOverwrite.
  ///
  /// In zh, this message translates to:
  /// **'确认覆盖'**
  String get cloudConfirmOverwrite;

  /// No description provided for @cloudBoundToast.
  ///
  /// In zh, this message translates to:
  /// **'已关联「{tag}」'**
  String cloudBoundToast(String tag);

  /// No description provided for @cloudBindFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联失败'**
  String get cloudBindFailedTitle;

  /// No description provided for @cloudUnbindTitle.
  ///
  /// In zh, this message translates to:
  /// **'解除本机关联？'**
  String get cloudUnbindTitle;

  /// No description provided for @cloudUnbindMsg.
  ///
  /// In zh, this message translates to:
  /// **'仅解除当前账号下的本机绑定关系，云端槽位与本机存档文件均会保留。'**
  String get cloudUnbindMsg;

  /// No description provided for @cloudUnbindBtn.
  ///
  /// In zh, this message translates to:
  /// **'解除关联'**
  String get cloudUnbindBtn;

  /// No description provided for @cloudUnboundToast.
  ///
  /// In zh, this message translates to:
  /// **'已解除关联'**
  String get cloudUnboundToast;

  /// No description provided for @cloudUnbindFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'解除关联失败'**
  String get cloudUnbindFailedTitle;

  /// No description provided for @cloudDeleteSlotTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除云端存档？'**
  String get cloudDeleteSlotTitle;

  /// No description provided for @cloudDeleteSlotMsg.
  ///
  /// In zh, this message translates to:
  /// **'将永久删除「{slot}」及其全部历史快照，本机存档不受影响。'**
  String cloudDeleteSlotMsg(String slot);

  /// No description provided for @cloudDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除云端存档'**
  String get cloudDeletedToast;

  /// No description provided for @cloudDeleteFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除失败'**
  String get cloudDeleteFailedTitle;

  /// No description provided for @cloudMasterControlTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档总控'**
  String get cloudMasterControlTitle;

  /// No description provided for @cloudEnableTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用云存档'**
  String get cloudEnableTitle;

  /// No description provided for @cloudEnableOnDesc.
  ///
  /// In zh, this message translates to:
  /// **'已开启：各版本按各自云存档开关在启动前拉取、退出后自动上传'**
  String get cloudEnableOnDesc;

  /// No description provided for @cloudEnableOffDesc.
  ///
  /// In zh, this message translates to:
  /// **'总开关已关闭：所有版本暂时都不参与云同步'**
  String get cloudEnableOffDesc;

  /// No description provided for @cloudQuotaTitle.
  ///
  /// In zh, this message translates to:
  /// **'账号云盘配额'**
  String get cloudQuotaTitle;

  /// No description provided for @cloudQuotaSignInHint.
  ///
  /// In zh, this message translates to:
  /// **'登录后查看云端容量与槽位上限'**
  String get cloudQuotaSignInHint;

  /// No description provided for @cloudQuotaLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取云端容量…'**
  String get cloudQuotaLoading;

  /// No description provided for @cloudQuotaUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂未读取到容量信息'**
  String get cloudQuotaUnavailable;

  /// No description provided for @cloudQuotaUsed.
  ///
  /// In zh, this message translates to:
  /// **'已用 {used} / {limit}'**
  String cloudQuotaUsed(String used, String limit);

  /// No description provided for @cloudQuotaSnapshots.
  ///
  /// In zh, this message translates to:
  /// **' · 快照合计 {size}'**
  String cloudQuotaSnapshots(String size);

  /// No description provided for @cloudQuotaSlots.
  ///
  /// In zh, this message translates to:
  /// **'槽位 {used}/{limit} · 单包上限 {maxFile}'**
  String cloudQuotaSlots(int used, int limit, String maxFile);

  /// No description provided for @cloudSlotsTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端存档'**
  String get cloudSlotsTitle;

  /// No description provided for @cloudSlotsSub.
  ///
  /// In zh, this message translates to:
  /// **'显式管理账号下每份云端存档与本机版本的关联'**
  String get cloudSlotsSub;

  /// No description provided for @cloudRefreshSlotsHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新云端存档'**
  String get cloudRefreshSlotsHint;

  /// No description provided for @cloudSignInEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'未登录社区账号'**
  String get cloudSignInEmptyTitle;

  /// No description provided for @cloudSignInEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'登录后自动加载云端槽位列表'**
  String get cloudSignInEmptyMsg;

  /// No description provided for @cloudLoadingSlots.
  ///
  /// In zh, this message translates to:
  /// **'正在加载云端存档…'**
  String get cloudLoadingSlots;

  /// No description provided for @cloudLoadSlotsFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'读取云端存档失败'**
  String get cloudLoadSlotsFailedTitle;

  /// No description provided for @cloudNoOtherSlots.
  ///
  /// In zh, this message translates to:
  /// **'账号下暂无其他独立云端存档'**
  String get cloudNoOtherSlots;

  /// No description provided for @cloudBadgeInCloud.
  ///
  /// In zh, this message translates to:
  /// **'云端已有'**
  String get cloudBadgeInCloud;

  /// No description provided for @cloudBadgeRecorded.
  ///
  /// In zh, this message translates to:
  /// **'已记录'**
  String get cloudBadgeRecorded;

  /// No description provided for @cloudBadgeNotUploaded.
  ///
  /// In zh, this message translates to:
  /// **'未上传'**
  String get cloudBadgeNotUploaded;

  /// No description provided for @cloudDefaultBoundUnisolated.
  ///
  /// In zh, this message translates to:
  /// **'已关联未隔离「{tag}」'**
  String cloudDefaultBoundUnisolated(String tag);

  /// No description provided for @cloudDefaultSharedHint.
  ///
  /// In zh, this message translates to:
  /// **'未隔离目录共用唯一默认存档'**
  String get cloudDefaultSharedHint;

  /// No description provided for @cloudPullToDefault.
  ///
  /// In zh, this message translates to:
  /// **'拉取到默认存档'**
  String get cloudPullToDefault;

  /// No description provided for @cloudOpenCloudSettings.
  ///
  /// In zh, this message translates to:
  /// **'打开云存档设置'**
  String get cloudOpenCloudSettings;

  /// No description provided for @cloudDeleteSlotBtn.
  ///
  /// In zh, this message translates to:
  /// **'删除云端存档'**
  String get cloudDeleteSlotBtn;

  /// No description provided for @cloudOpenSettingsShort.
  ///
  /// In zh, this message translates to:
  /// **'打开设置'**
  String get cloudOpenSettingsShort;

  /// No description provided for @cloudPullSaveShort.
  ///
  /// In zh, this message translates to:
  /// **'拉取存档'**
  String get cloudPullSaveShort;

  /// No description provided for @cloudBadgeBound.
  ///
  /// In zh, this message translates to:
  /// **'已关联'**
  String get cloudBadgeBound;

  /// No description provided for @cloudBoundToTag.
  ///
  /// In zh, this message translates to:
  /// **'已关联「{tag}」'**
  String cloudBoundToTag(String tag);

  /// No description provided for @cloudBadgeMissingLocal.
  ///
  /// In zh, this message translates to:
  /// **'本机缺失'**
  String get cloudBadgeMissingLocal;

  /// No description provided for @cloudMissingLocalHint.
  ///
  /// In zh, this message translates to:
  /// **'原关联版本已不在本机'**
  String get cloudMissingLocalHint;

  /// No description provided for @cloudBadgeUnbound.
  ///
  /// In zh, this message translates to:
  /// **'未关联'**
  String get cloudBadgeUnbound;

  /// No description provided for @cloudUnboundHint.
  ///
  /// In zh, this message translates to:
  /// **'未关联本机任何版本'**
  String get cloudUnboundHint;

  /// No description provided for @cloudDownloadAsNew.
  ///
  /// In zh, this message translates to:
  /// **'下载为新版本'**
  String get cloudDownloadAsNew;

  /// No description provided for @cloudBindExistingMenu.
  ///
  /// In zh, this message translates to:
  /// **'关联到已有版本…'**
  String get cloudBindExistingMenu;

  /// No description provided for @cloudRebindMenu.
  ///
  /// In zh, this message translates to:
  /// **'更换关联版本…'**
  String get cloudRebindMenu;

  /// No description provided for @cloudDownloadOverwriteTag.
  ///
  /// In zh, this message translates to:
  /// **'下载覆盖到「{tag}」'**
  String cloudDownloadOverwriteTag(String tag);

  /// No description provided for @cloudDirIsolated.
  ///
  /// In zh, this message translates to:
  /// **'独立目录'**
  String get cloudDirIsolated;

  /// No description provided for @cloudDirDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认目录'**
  String get cloudDirDefault;

  /// No description provided for @cloudWizardLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取账号下的云端存档…'**
  String get cloudWizardLoading;

  /// No description provided for @cloudWizardEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有可关联的云端存档'**
  String get cloudWizardEmptyTitle;

  /// No description provided for @cloudWizardEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'账号下还没有独立云端槽位；可直接点击「立即新建并上传」创建第一份'**
  String get cloudWizardEmptyMsg;

  /// No description provided for @cloudWizardNameDiff.
  ///
  /// In zh, this message translates to:
  /// **'名称不同：本机「{local}」vs 云端「{cloud}」'**
  String cloudWizardNameDiff(String local, String cloud);

  /// No description provided for @cloudWizardFollowCloud.
  ///
  /// In zh, this message translates to:
  /// **'跟随云端改名（推荐）'**
  String get cloudWizardFollowCloud;

  /// No description provided for @cloudWizardSyncLocal.
  ///
  /// In zh, this message translates to:
  /// **'同步为本机名（改云端）'**
  String get cloudWizardSyncLocal;

  /// No description provided for @cloudWizardCurrentBound.
  ///
  /// In zh, this message translates to:
  /// **'当前已关联'**
  String get cloudWizardCurrentBound;

  /// No description provided for @cloudWizardBoundOtherDir.
  ///
  /// In zh, this message translates to:
  /// **'已关联其他目录'**
  String get cloudWizardBoundOtherDir;

  /// No description provided for @cloudWizardNotBound.
  ///
  /// In zh, this message translates to:
  /// **'未关联本机'**
  String get cloudWizardNotBound;

  /// No description provided for @cloudRevisionLabel.
  ///
  /// In zh, this message translates to:
  /// **'第 {rev} 版'**
  String cloudRevisionLabel(String rev);

  /// No description provided for @cloudWizardVersionDiff.
  ///
  /// In zh, this message translates to:
  /// **'{release} · 版本不同'**
  String cloudWizardVersionDiff(String release);

  /// No description provided for @cloudWizardBindOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅关联，稍后同步'**
  String get cloudWizardBindOnly;

  /// No description provided for @cloudWizardBindUpload.
  ///
  /// In zh, this message translates to:
  /// **'关联并上传本机'**
  String get cloudWizardBindUpload;

  /// No description provided for @cloudWizardBindDownload.
  ///
  /// In zh, this message translates to:
  /// **'关联并下载云端'**
  String get cloudWizardBindDownload;

  /// No description provided for @cloudConflictTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档冲突'**
  String get cloudConflictTitle;

  /// No description provided for @cloudConflictMsg.
  ///
  /// In zh, this message translates to:
  /// **'{target}的存档本机与云端均有改动，请选择保留哪一方（覆盖前会自动留一份本机自备份），或跳过同步直接启动；关闭弹窗则取消启动。'**
  String cloudConflictMsg(String target);

  /// No description provided for @cloudConflictSkipLaunch.
  ///
  /// In zh, this message translates to:
  /// **'跳过同步并启动'**
  String get cloudConflictSkipLaunch;

  /// No description provided for @cloudConflictSkipShort.
  ///
  /// In zh, this message translates to:
  /// **'跳过启动'**
  String get cloudConflictSkipShort;

  /// No description provided for @cloudConflictCancelNoLaunch.
  ///
  /// In zh, this message translates to:
  /// **'取消（不启动）'**
  String get cloudConflictCancelNoLaunch;

  /// No description provided for @cloudConflictUseLocal.
  ///
  /// In zh, this message translates to:
  /// **'用本机覆盖云端'**
  String get cloudConflictUseLocal;

  /// No description provided for @cloudConflictUseLocalShort.
  ///
  /// In zh, this message translates to:
  /// **'用本机'**
  String get cloudConflictUseLocalShort;

  /// No description provided for @cloudConflictUseCloud.
  ///
  /// In zh, this message translates to:
  /// **'用云端覆盖本机'**
  String get cloudConflictUseCloud;

  /// No description provided for @cloudConflictUseCloudShort.
  ///
  /// In zh, this message translates to:
  /// **'用云端'**
  String get cloudConflictUseCloudShort;

  /// No description provided for @cloudTimeoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档同步超时'**
  String get cloudTimeoutTitle;

  /// No description provided for @cloudTimeoutMsg.
  ///
  /// In zh, this message translates to:
  /// **'{target}的云存档还没同步完。直接启动就用本机现在的存档，退出游戏后还会再传一次。'**
  String cloudTimeoutMsg(String target);

  /// No description provided for @cloudLaunchAnyway.
  ///
  /// In zh, this message translates to:
  /// **'直接启动'**
  String get cloudLaunchAnyway;

  /// No description provided for @cloudCardLocalTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机存档'**
  String get cloudCardLocalTitle;

  /// No description provided for @cloudCardChangedCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个文件变动'**
  String cloudCardChangedCount(int count);

  /// No description provided for @cloudCardLocalChanged.
  ///
  /// In zh, this message translates to:
  /// **'本机有改动'**
  String get cloudCardLocalChanged;

  /// No description provided for @cloudCardLatestMap.
  ///
  /// In zh, this message translates to:
  /// **'最近地图'**
  String get cloudCardLatestMap;

  /// No description provided for @cloudCardSavedAt.
  ///
  /// In zh, this message translates to:
  /// **'保存时间'**
  String get cloudCardSavedAt;

  /// No description provided for @cloudCardDevice.
  ///
  /// In zh, this message translates to:
  /// **'来源设备'**
  String get cloudCardDevice;

  /// No description provided for @cloudCardThisDevice.
  ///
  /// In zh, this message translates to:
  /// **'本机设备'**
  String get cloudCardThisDevice;

  /// No description provided for @cloudCardSize.
  ///
  /// In zh, this message translates to:
  /// **'数据大小'**
  String get cloudCardSize;

  /// No description provided for @cloudCardSizeDetail.
  ///
  /// In zh, this message translates to:
  /// **'{size} · {files} 份文件'**
  String cloudCardSizeDetail(String size, int files);

  /// No description provided for @cloudCardCloudTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端存档'**
  String get cloudCardCloudTitle;

  /// No description provided for @cloudCardCloudSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'云端快照'**
  String get cloudCardCloudSnapshot;

  /// No description provided for @cloudCardUploadedAt.
  ///
  /// In zh, this message translates to:
  /// **'上传时间'**
  String get cloudCardUploadedAt;

  /// No description provided for @cloudCardUnknownDevice.
  ///
  /// In zh, this message translates to:
  /// **'未知设备'**
  String get cloudCardUnknownDevice;

  /// No description provided for @cloudCardNoBaseline.
  ///
  /// In zh, this message translates to:
  /// **'没有上次同步的逐文件记录，判断不了具体改了哪些文件'**
  String get cloudCardNoBaseline;

  /// No description provided for @cloudCardChangedPrefix.
  ///
  /// In zh, this message translates to:
  /// **'本机改了 {count} 个文件'**
  String cloudCardChangedPrefix(int count);

  /// No description provided for @cloudCardEtcSuffix.
  ///
  /// In zh, this message translates to:
  /// **' 等'**
  String get cloudCardEtcSuffix;

  /// No description provided for @cloudCardNoMap.
  ///
  /// In zh, this message translates to:
  /// **'暂无地图记录'**
  String get cloudCardNoMap;

  /// No description provided for @cloudCardMapWave.
  ///
  /// In zh, this message translates to:
  /// **'{map} · 波次 {wave}'**
  String cloudCardMapWave(String map, int wave);

  /// No description provided for @cloudGapTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复完成，本机还缺东西'**
  String get cloudGapTitle;

  /// No description provided for @cloudGapMsg.
  ///
  /// In zh, this message translates to:
  /// **'{target}的存档已经解到 {path}，但这份云包里还有本机没有的东西。'**
  String cloudGapMsg(String target, String path);

  /// No description provided for @cloudGapLater.
  ///
  /// In zh, this message translates to:
  /// **'以后再说'**
  String get cloudGapLater;

  /// No description provided for @cloudGapFillMods.
  ///
  /// In zh, this message translates to:
  /// **'补全模组（{count}）'**
  String cloudGapFillMods(int count);

  /// No description provided for @cloudGapFillModsShort.
  ///
  /// In zh, this message translates to:
  /// **'补模组({count})'**
  String cloudGapFillModsShort(int count);

  /// No description provided for @cloudGapInstallGame.
  ///
  /// In zh, this message translates to:
  /// **'装游戏版本'**
  String get cloudGapInstallGame;

  /// No description provided for @cloudGapInstallGameShort.
  ///
  /// In zh, this message translates to:
  /// **'装游戏'**
  String get cloudGapInstallGameShort;

  /// No description provided for @cloudGapMissingModsTitle.
  ///
  /// In zh, this message translates to:
  /// **'缺 {count} 个模组'**
  String cloudGapMissingModsTitle(int count);

  /// No description provided for @cloudGapCanFillTitle.
  ///
  /// In zh, this message translates to:
  /// **'能补：{names}'**
  String cloudGapCanFillTitle(String names);

  /// No description provided for @cloudGapCanFillHint.
  ///
  /// In zh, this message translates to:
  /// **'（按云包里记的来源，或按模组内部名从官方仓库下回来）'**
  String get cloudGapCanFillHint;

  /// No description provided for @cloudGapManualTitle.
  ///
  /// In zh, this message translates to:
  /// **'要你自己装：{names}'**
  String cloudGapManualTitle(String names);

  /// No description provided for @cloudGapManualHint.
  ///
  /// In zh, this message translates to:
  /// **'（云包没记来源，官方列表里也按内部名对不上 —— 不按显示名猜，同名不同仓库的有好几对）'**
  String get cloudGapManualHint;

  /// No description provided for @cloudGapRedownloadTitle.
  ///
  /// In zh, this message translates to:
  /// **'得重新下载云端快照：{names}'**
  String cloudGapRedownloadTitle(String names);

  /// No description provided for @cloudGapRedownloadHint.
  ///
  /// In zh, this message translates to:
  /// **'（这些是随包带了字节却没落地的）'**
  String get cloudGapRedownloadHint;

  /// No description provided for @cloudGapMissingGameTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机没有这个游戏版本'**
  String get cloudGapMissingGameTitle;

  /// No description provided for @cloudGapMissingGameHint.
  ///
  /// In zh, this message translates to:
  /// **'点「装游戏版本」直接下回来，或去「下载游戏本体」页自己挑；装完这份存档就能开'**
  String get cloudGapMissingGameHint;

  /// No description provided for @cloudTagConflictTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端标签与本机不一致'**
  String get cloudTagConflictTitle;

  /// No description provided for @cloudTagConflictMsg.
  ///
  /// In zh, this message translates to:
  /// **'云签名由槽位决定，两个选项都只改可读名字，不改云存档身份。'**
  String get cloudTagConflictMsg;

  /// No description provided for @cloudTagUseLocal.
  ///
  /// In zh, this message translates to:
  /// **'使用本地标签'**
  String get cloudTagUseLocal;

  /// No description provided for @cloudTagUseLocalShort.
  ///
  /// In zh, this message translates to:
  /// **'用本地'**
  String get cloudTagUseLocalShort;

  /// No description provided for @cloudTagUseCloud.
  ///
  /// In zh, this message translates to:
  /// **'使用云端标签'**
  String get cloudTagUseCloud;

  /// No description provided for @cloudTagUseCloudShort.
  ///
  /// In zh, this message translates to:
  /// **'用云端'**
  String get cloudTagUseCloudShort;

  /// No description provided for @cloudTagLocalInstance.
  ///
  /// In zh, this message translates to:
  /// **'本机实例'**
  String get cloudTagLocalInstance;

  /// No description provided for @cloudTagCloudBinding.
  ///
  /// In zh, this message translates to:
  /// **'云端绑定'**
  String get cloudTagCloudBinding;

  /// No description provided for @cloudNoSelectedVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有选中的版本'**
  String get cloudNoSelectedVersionTitle;

  /// No description provided for @cloudNoSelectedVersionMsg.
  ///
  /// In zh, this message translates to:
  /// **'先在主页选一个游戏版本，再管理这个版本的云存档'**
  String get cloudNoSelectedVersionMsg;

  /// No description provided for @cloudVersionPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'{release} · 版本云存档'**
  String cloudVersionPageTitle(String release);

  /// No description provided for @cloudNeedBbsTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要 BBS 账号'**
  String get cloudNeedBbsTitle;

  /// No description provided for @cloudNeedBbsText.
  ///
  /// In zh, this message translates to:
  /// **'云存档按账号存；点顶栏账户入口登录 BBS 后即可上传与恢复'**
  String get cloudNeedBbsText;

  /// No description provided for @cloudLoadStateFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'读取云端状态失败'**
  String get cloudLoadStateFailedTitle;

  /// No description provided for @cloudSyncingTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步进行中'**
  String get cloudSyncingTitle;

  /// No description provided for @cloudAutoSyncGlobalOffDesc.
  ///
  /// In zh, this message translates to:
  /// **'全局总开关当前关闭；开启此开关时将同时打开全局云同步'**
  String get cloudAutoSyncGlobalOffDesc;

  /// No description provided for @cloudAutoSyncSharedDesc.
  ///
  /// In zh, this message translates to:
  /// **'与另 {count} 个未隔离版本共用默认存档，同时只启一个游戏'**
  String cloudAutoSyncSharedDesc(int count);

  /// No description provided for @cloudAutoSyncOnDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动前拉取云端，退出后自动上传'**
  String get cloudAutoSyncOnDesc;

  /// No description provided for @cloudAutoSyncOffDesc.
  ///
  /// In zh, this message translates to:
  /// **'不参与自动同步，仍可手动上传或回档'**
  String get cloudAutoSyncOffDesc;

  /// No description provided for @cloudAutoSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动云同步'**
  String get cloudAutoSyncTitle;

  /// No description provided for @cloudGlobalOffNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局云存档总开关已关闭'**
  String get cloudGlobalOffNoticeTitle;

  /// No description provided for @cloudGlobalOffNoticeText.
  ///
  /// In zh, this message translates to:
  /// **'直接开启本版本开关或点右侧按钮即可同步打开全局云同步'**
  String get cloudGlobalOffNoticeText;

  /// No description provided for @cloudEnableWithGlobalBtn.
  ///
  /// In zh, this message translates to:
  /// **'开启云存档（同时打开全局开关）'**
  String get cloudEnableWithGlobalBtn;

  /// No description provided for @cloudSyncStatusTitle.
  ///
  /// In zh, this message translates to:
  /// **'云同步状态'**
  String get cloudSyncStatusTitle;

  /// No description provided for @cloudSyncStatusSub.
  ///
  /// In zh, this message translates to:
  /// **'自动同步已开启时，启动游戏前拉取云端、退出后自动上传'**
  String get cloudSyncStatusSub;

  /// No description provided for @cloudSharedWithOthersPrefix.
  ///
  /// In zh, this message translates to:
  /// **'与另 {count} 个未隔离版本共用一份云存档；'**
  String cloudSharedWithOthersPrefix(int count);

  /// No description provided for @cloudSharedDefaultPrefix.
  ///
  /// In zh, this message translates to:
  /// **'所有未隔离版本共用默认数据目录；'**
  String get cloudSharedDefaultPrefix;

  /// No description provided for @cloudDormantSlotRestoreHint.
  ///
  /// In zh, this message translates to:
  /// **'{prefix}你之前为该版本保留的独立云存档{tag}仍在，开启隔离即可自动切回'**
  String cloudDormantSlotRestoreHint(String prefix, String tag);

  /// No description provided for @cloudEnableIsolationHint.
  ///
  /// In zh, this message translates to:
  /// **'{prefix}如需为「{tag}」单独保存进度与云存档，可直接开启存档隔离'**
  String cloudEnableIsolationHint(String prefix, String tag);

  /// No description provided for @cloudEnableIsolationBtn.
  ///
  /// In zh, this message translates to:
  /// **'开启存档隔离'**
  String get cloudEnableIsolationBtn;

  /// No description provided for @cloudUsingDefaultNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'当前正在使用「默认存档」（未开启存档隔离）'**
  String get cloudUsingDefaultNoticeTitle;

  /// No description provided for @cloudStatusSyncedBadge.
  ///
  /// In zh, this message translates to:
  /// **'已同步'**
  String get cloudStatusSyncedBadge;

  /// No description provided for @cloudStatusSyncedTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机与云端已同步'**
  String get cloudStatusSyncedTitle;

  /// No description provided for @cloudUploadNowBtn.
  ///
  /// In zh, this message translates to:
  /// **'立即上传'**
  String get cloudUploadNowBtn;

  /// No description provided for @cloudCheckingStatus.
  ///
  /// In zh, this message translates to:
  /// **'正在检查云端与本机存档状态…'**
  String get cloudCheckingStatus;

  /// No description provided for @cloudSyncedFallbackSub.
  ///
  /// In zh, this message translates to:
  /// **'当前版本已完成云端同步'**
  String get cloudSyncedFallbackSub;

  /// No description provided for @cloudRefreshCheckHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新检查'**
  String get cloudRefreshCheckHint;

  /// No description provided for @cloudCheckingBtn.
  ///
  /// In zh, this message translates to:
  /// **'检查中…'**
  String get cloudCheckingBtn;

  /// No description provided for @cloudWaveLabel.
  ///
  /// In zh, this message translates to:
  /// **'波次 {wave}'**
  String cloudWaveLabel(int wave);

  /// No description provided for @cloudLocalLatestPrefix.
  ///
  /// In zh, this message translates to:
  /// **'本机最新：{detail}'**
  String cloudLocalLatestPrefix(String detail);

  /// No description provided for @cloudRemoteAtPrefix.
  ///
  /// In zh, this message translates to:
  /// **'云端停留：{detail}'**
  String cloudRemoteAtPrefix(String detail);

  /// No description provided for @cloudStatusPendingUploadBadge.
  ///
  /// In zh, this message translates to:
  /// **'待上传'**
  String get cloudStatusPendingUploadBadge;

  /// No description provided for @cloudPendingUploadCountTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机有 {count} 处新进度待上传'**
  String cloudPendingUploadCountTitle(int count);

  /// No description provided for @cloudPendingUploadTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机有新进度待上传'**
  String get cloudPendingUploadTitle;

  /// No description provided for @cloudPendingUploadSub.
  ///
  /// In zh, this message translates to:
  /// **'本机存档已更新，上传即可同步到云端'**
  String get cloudPendingUploadSub;

  /// No description provided for @cloudUploadToCloudBtn.
  ///
  /// In zh, this message translates to:
  /// **'上传到云端'**
  String get cloudUploadToCloudBtn;

  /// No description provided for @cloudFromDevice.
  ///
  /// In zh, this message translates to:
  /// **'来自 {device}'**
  String cloudFromDevice(String device);

  /// No description provided for @cloudAutoBackupBeforeDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载前会自动留一份本机自备份'**
  String get cloudAutoBackupBeforeDownload;

  /// No description provided for @cloudStatusCloudNewerBadge.
  ///
  /// In zh, this message translates to:
  /// **'云端有更新'**
  String get cloudStatusCloudNewerBadge;

  /// No description provided for @cloudNewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端有更新进度'**
  String get cloudNewerTitle;

  /// No description provided for @cloudNewerDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端有更新进度（{detail}）'**
  String cloudNewerDetailTitle(String detail);

  /// No description provided for @cloudDownloadOverwriteBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载覆盖本机'**
  String get cloudDownloadOverwriteBtn;

  /// No description provided for @cloudConflictBannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机与云端均有新进度（存在冲突）'**
  String get cloudConflictBannerTitle;

  /// No description provided for @cloudConflictBannerText.
  ///
  /// In zh, this message translates to:
  /// **'自动同步已暂停，不会覆盖你的数据；覆盖前会自动留一份本机自备份'**
  String get cloudConflictBannerText;

  /// No description provided for @cloudKeepLocalBtn.
  ///
  /// In zh, this message translates to:
  /// **'保留本机'**
  String get cloudKeepLocalBtn;

  /// No description provided for @cloudUseCloudBtn.
  ///
  /// In zh, this message translates to:
  /// **'采用云端'**
  String get cloudUseCloudBtn;

  /// No description provided for @cloudBoundFirstSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端「{slot}」，请选择首次同步方向'**
  String cloudBoundFirstSyncTitle(String slot);

  /// No description provided for @cloudBoundFirstSyncText.
  ///
  /// In zh, this message translates to:
  /// **'选定方向后将建立同步基线；覆盖本机前会自动留一份本机自备份'**
  String get cloudBoundFirstSyncText;

  /// No description provided for @cloudCancelBindBtn.
  ///
  /// In zh, this message translates to:
  /// **'取消关联'**
  String get cloudCancelBindBtn;

  /// No description provided for @cloudLocalShort.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get cloudLocalShort;

  /// No description provided for @cloudUploadLocalBtn.
  ///
  /// In zh, this message translates to:
  /// **'上传本机'**
  String get cloudUploadLocalBtn;

  /// No description provided for @cloudDownloadCloudBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载云端'**
  String get cloudDownloadCloudBtn;

  /// No description provided for @cloudUploadSourceLabel.
  ///
  /// In zh, this message translates to:
  /// **'上传来源'**
  String get cloudUploadSourceLabel;

  /// No description provided for @cloudNewSlotTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建云端存档'**
  String get cloudNewSlotTitle;

  /// No description provided for @cloudNewSlotDesc.
  ///
  /// In zh, this message translates to:
  /// **'把这台电脑上的当前存档上传为一份新的云端存档，后续自动同步'**
  String get cloudNewSlotDesc;

  /// No description provided for @cloudNewSlotBtn.
  ///
  /// In zh, this message translates to:
  /// **'立即新建并上传'**
  String get cloudNewSlotBtn;

  /// No description provided for @cloudBindExistingCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联已有云端存档'**
  String get cloudBindExistingCardTitle;

  /// No description provided for @cloudBindExistingCardDesc.
  ///
  /// In zh, this message translates to:
  /// **'换了新电脑或重装后，直接把云端已有的一份存档接到这个版本上'**
  String get cloudBindExistingCardDesc;

  /// No description provided for @cloudSelectSlotBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择云端存档…'**
  String get cloudSelectSlotBtn;

  /// No description provided for @cloudOwnerLockedBadge.
  ///
  /// In zh, this message translates to:
  /// **'归属锁定'**
  String get cloudOwnerLockedBadge;

  /// No description provided for @cloudOwnerLockedTitle.
  ///
  /// In zh, this message translates to:
  /// **'此数据目录当前归属账号 {owner}'**
  String cloudOwnerLockedTitle(String owner);

  /// No description provided for @cloudOwnerOtherAccount.
  ///
  /// In zh, this message translates to:
  /// **'其他账号'**
  String get cloudOwnerOtherAccount;

  /// No description provided for @cloudOwnerLockedSub.
  ///
  /// In zh, this message translates to:
  /// **'本地仍可正常游玩；接管归属后即可用当前账号同步，不会删除对方云端数据'**
  String get cloudOwnerLockedSub;

  /// No description provided for @cloudTakeOwnershipBtn.
  ///
  /// In zh, this message translates to:
  /// **'接管归属到当前账号'**
  String get cloudTakeOwnershipBtn;

  /// No description provided for @cloudBrokenLinkTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联的云端存档已不存在'**
  String get cloudBrokenLinkTitle;

  /// No description provided for @cloudBrokenLinkBadge.
  ///
  /// In zh, this message translates to:
  /// **'关联失效'**
  String get cloudBrokenLinkBadge;

  /// No description provided for @cloudBrokenLinkDesc.
  ///
  /// In zh, this message translates to:
  /// **'云端槽位可能已被删除或无权访问；可重新新建一份云端存档，或改绑其他槽位'**
  String get cloudBrokenLinkDesc;

  /// No description provided for @cloudRecreateUploadBtn.
  ///
  /// In zh, this message translates to:
  /// **'重新新建并上传'**
  String get cloudRecreateUploadBtn;

  /// No description provided for @cloudBindOtherSlotBtn.
  ///
  /// In zh, this message translates to:
  /// **'关联其他云端存档…'**
  String get cloudBindOtherSlotBtn;

  /// No description provided for @cloudClearBrokenLinkBtn.
  ///
  /// In zh, this message translates to:
  /// **'解除失效关联'**
  String get cloudClearBrokenLinkBtn;

  /// No description provided for @cloudQuotaRemaining.
  ///
  /// In zh, this message translates to:
  /// **'云端还剩 {size}'**
  String cloudQuotaRemaining(String size);

  /// No description provided for @cloudEstimateUpload.
  ///
  /// In zh, this message translates to:
  /// **'本次约 {size}（{files} 份{mods}）'**
  String cloudEstimateUpload(String size, int files, String mods);

  /// No description provided for @cloudEstimateModsSuffix.
  ///
  /// In zh, this message translates to:
  /// **' · {count} 模组'**
  String cloudEstimateModsSuffix(int count);

  /// No description provided for @cloudQuotaUsedFull.
  ///
  /// In zh, this message translates to:
  /// **'云端已用 {used} / {limit}'**
  String cloudQuotaUsedFull(String used, String limit);

  /// No description provided for @cloudQuotaUsedShort.
  ///
  /// In zh, this message translates to:
  /// **'云端已用'**
  String get cloudQuotaUsedShort;

  /// No description provided for @cloudEstimateShort.
  ///
  /// In zh, this message translates to:
  /// **'本次约传'**
  String get cloudEstimateShort;

  /// No description provided for @cloudQuotaOverflowWarn.
  ///
  /// In zh, this message translates to:
  /// **'按未压缩估算超出剩余 {remaining}；上传前会自动清理最旧未固定快照'**
  String cloudQuotaOverflowWarn(String remaining);

  /// No description provided for @cloudAssocLinkedTo.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端存档「{slot}」'**
  String cloudAssocLinkedTo(String slot);

  /// No description provided for @cloudAssocBroken.
  ///
  /// In zh, this message translates to:
  /// **'当前关联已失效'**
  String get cloudAssocBroken;

  /// No description provided for @cloudChangeBindBtn.
  ///
  /// In zh, this message translates to:
  /// **'更换关联'**
  String get cloudChangeBindBtn;

  /// No description provided for @cloudUnbindHint.
  ///
  /// In zh, this message translates to:
  /// **'只删本机绑定，云端槽位与本机存档都不动；之后可重新关联'**
  String get cloudUnbindHint;

  /// No description provided for @cloudConfirmUnbindBtn.
  ///
  /// In zh, this message translates to:
  /// **'确认解绑'**
  String get cloudConfirmUnbindBtn;

  /// No description provided for @cloudUnbindShortBtn.
  ///
  /// In zh, this message translates to:
  /// **'解绑'**
  String get cloudUnbindShortBtn;

  /// No description provided for @cloudFillMissingModsBtn.
  ///
  /// In zh, this message translates to:
  /// **'补全缺失模组'**
  String get cloudFillMissingModsBtn;

  /// No description provided for @cloudTabHistory.
  ///
  /// In zh, this message translates to:
  /// **'云端历史 ({count})'**
  String cloudTabHistory(int count);

  /// No description provided for @cloudTabBackups.
  ///
  /// In zh, this message translates to:
  /// **'本机自备份 ({count})'**
  String cloudTabBackups(int count);

  /// No description provided for @cloudLoadingHistory.
  ///
  /// In zh, this message translates to:
  /// **'正在读取云端历史…'**
  String get cloudLoadingHistory;

  /// No description provided for @cloudNoSlotYetTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有云端存档'**
  String get cloudNoSlotYetTitle;

  /// No description provided for @cloudNoSnapshotsTitle.
  ///
  /// In zh, this message translates to:
  /// **'这个槽位还没有历史版本'**
  String get cloudNoSnapshotsTitle;

  /// No description provided for @cloudNoSlotYetMsg.
  ///
  /// In zh, this message translates to:
  /// **'在上方上传一次存档后，历史版本会按时间显示在这里'**
  String get cloudNoSlotYetMsg;

  /// No description provided for @cloudNoSnapshotsMsg.
  ///
  /// In zh, this message translates to:
  /// **'上传一次存档后，历史版本会按时间顺序显示在这里'**
  String get cloudNoSnapshotsMsg;

  /// No description provided for @cloudNoBackupsTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有本机自备份'**
  String get cloudNoBackupsTitle;

  /// No description provided for @cloudNoBackupsMsg.
  ///
  /// In zh, this message translates to:
  /// **'每次从云端下载覆盖本机前，都会自动留一份自备份在这里（最多保留 5 份）'**
  String get cloudNoBackupsMsg;

  /// No description provided for @cloudHistorySectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'历史版本与回档'**
  String get cloudHistorySectionTitle;

  /// No description provided for @cloudHistorySectionSub.
  ///
  /// In zh, this message translates to:
  /// **'回档覆盖本机前都会自动留一份本机自备份，出问题随时能退回'**
  String get cloudHistorySectionSub;

  /// No description provided for @cloudMoreSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'更多与高级选项'**
  String get cloudMoreSectionTitle;

  /// No description provided for @cloudMoreSectionSub.
  ///
  /// In zh, this message translates to:
  /// **'查看数据目录、删除云端存档或阅读保留规则'**
  String get cloudMoreSectionSub;

  /// No description provided for @cloudMoreCollapse.
  ///
  /// In zh, this message translates to:
  /// **'收起高级选项与规则说明'**
  String get cloudMoreCollapse;

  /// No description provided for @cloudMoreExpand.
  ///
  /// In zh, this message translates to:
  /// **'展开数据目录、删除槽位与规则说明'**
  String get cloudMoreExpand;

  /// No description provided for @cloudDataDirTitle.
  ///
  /// In zh, this message translates to:
  /// **'数据目录'**
  String get cloudDataDirTitle;

  /// No description provided for @cloudSteamNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'Steam 云同步提醒'**
  String get cloudSteamNoticeTitle;

  /// No description provided for @cloudDebugTitle.
  ///
  /// In zh, this message translates to:
  /// **'调试工具'**
  String get cloudDebugTitle;

  /// No description provided for @cloudDebugSub.
  ///
  /// In zh, this message translates to:
  /// **'仅 debug 模式可见；模拟上传、启动前拉取与冲突，请勿在游戏运行时点击'**
  String get cloudDebugSub;

  /// No description provided for @cloudDebugActionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步调试动作'**
  String get cloudDebugActionsTitle;

  /// No description provided for @cloudDebugActionsDesc.
  ///
  /// In zh, this message translates to:
  /// **'向数据目录写入假存档或手动触发同步检查'**
  String get cloudDebugActionsDesc;

  /// No description provided for @cloudDebugFakeSaveBtn.
  ///
  /// In zh, this message translates to:
  /// **'伪造假存档'**
  String get cloudDebugFakeSaveBtn;

  /// No description provided for @cloudDebugFakeSaveDone.
  ///
  /// In zh, this message translates to:
  /// **'已写入假存档'**
  String get cloudDebugFakeSaveDone;

  /// No description provided for @cloudDebugPreLaunchBtn.
  ///
  /// In zh, this message translates to:
  /// **'启动前检查'**
  String get cloudDebugPreLaunchBtn;

  /// No description provided for @cloudDebugPostExitBtn.
  ///
  /// In zh, this message translates to:
  /// **'退出后上传'**
  String get cloudDebugPostExitBtn;

  /// No description provided for @cloudDebugClearStateBtn.
  ///
  /// In zh, this message translates to:
  /// **'清同步记录'**
  String get cloudDebugClearStateBtn;

  /// No description provided for @cloudDebugClearedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已清掉本机同步记录'**
  String get cloudDebugClearedTitle;

  /// No description provided for @cloudDebugClearedMsg.
  ///
  /// In zh, this message translates to:
  /// **'再改一次本机存档，就会出现「两边都改过」的冲突'**
  String get cloudDebugClearedMsg;

  /// No description provided for @cloudMapWaveSpace.
  ///
  /// In zh, this message translates to:
  /// **'{map} 波次 {wave}'**
  String cloudMapWaveSpace(String map, int wave);

  /// No description provided for @cloudBadgeHead.
  ///
  /// In zh, this message translates to:
  /// **'云端最新'**
  String get cloudBadgeHead;

  /// No description provided for @cloudBadgePinned.
  ///
  /// In zh, this message translates to:
  /// **'已固定'**
  String get cloudBadgePinned;

  /// No description provided for @cloudRollbackBtn.
  ///
  /// In zh, this message translates to:
  /// **'回档'**
  String get cloudRollbackBtn;

  /// No description provided for @cloudUnpinSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'取消固定'**
  String get cloudUnpinSnapshot;

  /// No description provided for @cloudPinSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'固定快照'**
  String get cloudPinSnapshot;

  /// No description provided for @cloudDeleteSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'删除快照'**
  String get cloudDeleteSnapshot;

  /// No description provided for @cloudDeleteSnapshotHint.
  ///
  /// In zh, this message translates to:
  /// **'只删云端这一份历史快照，本机存档与其它快照不动；删了不可恢复'**
  String get cloudDeleteSnapshotHint;

  /// No description provided for @cloudConfirmDeleteBtn.
  ///
  /// In zh, this message translates to:
  /// **'确认删除'**
  String get cloudConfirmDeleteBtn;

  /// No description provided for @cloudBackupAtTitle.
  ///
  /// In zh, this message translates to:
  /// **'{time}的自备份'**
  String cloudBackupAtTitle(String time);

  /// No description provided for @cloudAuthExpiredOrNetErr.
  ///
  /// In zh, this message translates to:
  /// **'登录已失效或网络异常，请稍后重试或重新登录'**
  String get cloudAuthExpiredOrNetErr;

  /// No description provided for @cloudEnabledWithGlobalToast.
  ///
  /// In zh, this message translates to:
  /// **'已开启「{tag}」云存档，并同步打开全局总开关'**
  String cloudEnabledWithGlobalToast(String tag);

  /// No description provided for @cloudEnabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已开启「{tag}」云存档'**
  String cloudEnabledToast(String tag);

  /// No description provided for @cloudDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已关闭「{tag}」云存档'**
  String cloudDisabledToast(String tag);

  /// No description provided for @cloudIsolationEnabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已开启「{tag}」的存档隔离'**
  String cloudIsolationEnabledToast(String tag);

  /// No description provided for @cloudOwnershipTakenToast.
  ///
  /// In zh, this message translates to:
  /// **'已接管归属到当前账号'**
  String get cloudOwnershipTakenToast;

  /// No description provided for @cloudOwnershipFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'接管归属失败'**
  String get cloudOwnershipFailedTitle;

  /// No description provided for @cloudUploadConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'上传到云端？'**
  String get cloudUploadConfirmTitle;

  /// No description provided for @cloudUploadConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'把「{tag}」的数据目录打包传到云端，会新建一个快照；\n只读本机文件，不会改动它们'**
  String cloudUploadConfirmMsg(String tag);

  /// No description provided for @cloudUploadBtn.
  ///
  /// In zh, this message translates to:
  /// **'上传'**
  String get cloudUploadBtn;

  /// No description provided for @cloudBusyPrepareUpload.
  ///
  /// In zh, this message translates to:
  /// **'准备上传…'**
  String get cloudBusyPrepareUpload;

  /// No description provided for @cloudPhaseCheckOfficialMods.
  ///
  /// In zh, this message translates to:
  /// **'检查官方列表'**
  String get cloudPhaseCheckOfficialMods;

  /// No description provided for @cloudArchiveSizeLabel.
  ///
  /// In zh, this message translates to:
  /// **'云包 {size}'**
  String cloudArchiveSizeLabel(String size);

  /// No description provided for @cloudBusyUploading.
  ///
  /// In zh, this message translates to:
  /// **'上传中（任务列表可取消）'**
  String get cloudBusyUploading;

  /// No description provided for @cloudUploadCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消上传'**
  String get cloudUploadCancelled;

  /// No description provided for @cloudConflictNewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'云端已有更新的版本'**
  String get cloudConflictNewerTitle;

  /// No description provided for @cloudConflictNoRevMsg.
  ///
  /// In zh, this message translates to:
  /// **'没读到云端当前版本号，刷新后再试一次'**
  String get cloudConflictNoRevMsg;

  /// No description provided for @cloudUploadFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'上传失败'**
  String get cloudUploadFailedTitle;

  /// No description provided for @cloudDroppedChangedFiles.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 个文件在打包时被改动过，没进包'**
  String cloudDroppedChangedFiles(int count);

  /// No description provided for @cloudPrunedOldSnapshots.
  ///
  /// In zh, this message translates to:
  /// **'云端空间不够，已清理 {count} 个旧快照、腾出 {freed}'**
  String cloudPrunedOldSnapshots(int count, String freed);

  /// No description provided for @cloudUploadedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已上传到云端'**
  String get cloudUploadedTitle;

  /// No description provided for @cloudOverwriteRemoteMsg.
  ///
  /// In zh, this message translates to:
  /// **'云端这份不是本机上次传的那份（可能是另一台设备传的）；\n继续会用本机这份覆盖云端当前版本，云端旧版本仍留在历史里'**
  String get cloudOverwriteRemoteMsg;

  /// No description provided for @cloudOverwriteBtn.
  ///
  /// In zh, this message translates to:
  /// **'覆盖'**
  String get cloudOverwriteBtn;

  /// No description provided for @cloudGameRunningTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏正在运行'**
  String get cloudGameRunningTitle;

  /// No description provided for @cloudRestoreConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'用云端这份覆盖本机？'**
  String get cloudRestoreConfirmTitle;

  /// No description provided for @cloudRestoreManifestMsg.
  ///
  /// In zh, this message translates to:
  /// **'把云端第 {rev} 版按文件清单覆盖到本机数据目录：只覆盖清单里的文件，其它本机文件不动；覆盖前会先自备份；\nsettings.bin、键位、UI 在清单内时按云端落地，游戏内身份启动时恢复\n\n{path}'**
  String cloudRestoreManifestMsg(String rev, String path);

  /// No description provided for @cloudRestoreFullMsg.
  ///
  /// In zh, this message translates to:
  /// **'把云端第 {rev} 版整份覆盖到本机数据目录；覆盖前会先自备份，出问题可随时还原；\nsettings.bin、键位、UI、身份按云端落地，游戏内身份启动时恢复\n\n{path}'**
  String cloudRestoreFullMsg(String rev, String path);

  /// No description provided for @cloudBusyPrepareRestore.
  ///
  /// In zh, this message translates to:
  /// **'准备恢复…'**
  String get cloudBusyPrepareRestore;

  /// No description provided for @cloudTaskRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复云端存档'**
  String get cloudTaskRestoreTitle;

  /// No description provided for @cloudPhaseDownloadSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'下载云端快照'**
  String get cloudPhaseDownloadSnapshot;

  /// No description provided for @cloudBusyRestoring.
  ///
  /// In zh, this message translates to:
  /// **'恢复中（任务列表可取消）'**
  String get cloudBusyRestoring;

  /// No description provided for @cloudRestoreCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消恢复'**
  String get cloudRestoreCancelled;

  /// No description provided for @cloudRestoreFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复失败'**
  String get cloudRestoreFailedTitle;

  /// No description provided for @cloudRestoredTitle.
  ///
  /// In zh, this message translates to:
  /// **'已从云端恢复'**
  String get cloudRestoredTitle;

  /// No description provided for @cloudBusyReadManifest.
  ///
  /// In zh, this message translates to:
  /// **'读取云端清单…'**
  String get cloudBusyReadManifest;

  /// No description provided for @cloudManifestUnavailableTitle.
  ///
  /// In zh, this message translates to:
  /// **'读不到这份快照的清单'**
  String get cloudManifestUnavailableTitle;

  /// No description provided for @cloudFullArchiveNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'这份快照是整包'**
  String get cloudFullArchiveNoticeTitle;

  /// No description provided for @cloudManifestUnavailableMsg.
  ///
  /// In zh, this message translates to:
  /// **'快照可能已被删除，刷新后重试'**
  String get cloudManifestUnavailableMsg;

  /// No description provided for @cloudFullArchiveNoticeMsg.
  ///
  /// In zh, this message translates to:
  /// **'整包快照的缺口会在「恢复」时自动补，直接点恢复即可'**
  String get cloudFullArchiveNoticeMsg;

  /// No description provided for @cloudNothingMissingToast.
  ///
  /// In zh, this message translates to:
  /// **'本机什么都不缺'**
  String get cloudNothingMissingToast;

  /// No description provided for @cloudBusyFillMods.
  ///
  /// In zh, this message translates to:
  /// **'补全模组中（任务列表可取消）'**
  String get cloudBusyFillMods;

  /// No description provided for @cloudFillCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消补全'**
  String get cloudFillCancelled;

  /// No description provided for @cloudFillFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'补全失败'**
  String get cloudFillFailedTitle;

  /// No description provided for @cloudFillDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'补全完成'**
  String get cloudFillDoneTitle;

  /// No description provided for @cloudTaskGameBaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体 {release}'**
  String cloudTaskGameBaseTitle(String release);

  /// No description provided for @cloudPhaseWaitGameChoice.
  ///
  /// In zh, this message translates to:
  /// **'等待选择要不要装游戏版本'**
  String get cloudPhaseWaitGameChoice;

  /// No description provided for @cloudPhaseFindGame.
  ///
  /// In zh, this message translates to:
  /// **'查找游戏版本'**
  String get cloudPhaseFindGame;

  /// No description provided for @cloudInstallGameFailed.
  ///
  /// In zh, this message translates to:
  /// **'装游戏版本失败'**
  String get cloudInstallGameFailed;

  /// No description provided for @cloudPhaseDownloadGame.
  ///
  /// In zh, this message translates to:
  /// **'下载游戏版本 {release}'**
  String cloudPhaseDownloadGame(String release);

  /// No description provided for @cloudGameNotInstalledPrefix.
  ///
  /// In zh, this message translates to:
  /// **'游戏版本没装上：'**
  String get cloudGameNotInstalledPrefix;

  /// No description provided for @cloudGameInstalledNote.
  ///
  /// In zh, this message translates to:
  /// **'已装游戏版本 {release}'**
  String cloudGameInstalledNote(String release);

  /// No description provided for @cloudTaskFillModsTitle.
  ///
  /// In zh, this message translates to:
  /// **'补全模组（读取列表…）'**
  String get cloudTaskFillModsTitle;

  /// No description provided for @cloudPhaseFillMods.
  ///
  /// In zh, this message translates to:
  /// **'补全模组…'**
  String get cloudPhaseFillMods;

  /// No description provided for @cloudRestoreWrittenCount.
  ///
  /// In zh, this message translates to:
  /// **'写入 {count} 份'**
  String cloudRestoreWrittenCount(int count);

  /// No description provided for @cloudRestoreUnchangedCount.
  ///
  /// In zh, this message translates to:
  /// **'内容相同跳过 {count} 份'**
  String cloudRestoreUnchangedCount(int count);

  /// No description provided for @cloudRestoreRejectedCount.
  ///
  /// In zh, this message translates to:
  /// **'没进来 {count} 份'**
  String cloudRestoreRejectedCount(int count);

  /// No description provided for @cloudRollbackConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'回档到这版自备份？'**
  String get cloudRollbackConfirmTitle;

  /// No description provided for @cloudRollbackConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'用 {when} 的本机自备份覆盖当前存档；覆盖前会自动再留一份最新自备份，出问题随时能退回\n\n{path}'**
  String cloudRollbackConfirmMsg(String when, String path);

  /// No description provided for @cloudBusyRollback.
  ///
  /// In zh, this message translates to:
  /// **'正在用自备份回档…'**
  String get cloudBusyRollback;

  /// No description provided for @cloudRollbackDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'已回档到本机自备份'**
  String get cloudRollbackDoneTitle;

  /// No description provided for @cloudRollbackDoneDetail.
  ///
  /// In zh, this message translates to:
  /// **'{summary}；覆盖前那份留在 {backup}'**
  String cloudRollbackDoneDetail(String summary, String backup);

  /// No description provided for @cloudRollbackFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'回档失败'**
  String get cloudRollbackFailedTitle;

  /// No description provided for @cloudSnapshotDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除云端快照'**
  String get cloudSnapshotDeletedToast;

  /// No description provided for @cloudDeleteSnapshotTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认删除这份快照？'**
  String get cloudDeleteSnapshotTitle;

  /// No description provided for @cloudDeleteSnapshotMsg.
  ///
  /// In zh, this message translates to:
  /// **'只删云端第 {rev} 版这一份历史快照，本机存档与其它快照不动；删了不可恢复'**
  String cloudDeleteSnapshotMsg(String rev);

  /// No description provided for @cloudLoginBbsFirstTitle.
  ///
  /// In zh, this message translates to:
  /// **'先登录 BBS'**
  String get cloudLoginBbsFirstTitle;

  /// No description provided for @cloudPinNeedsLoginMsg.
  ///
  /// In zh, this message translates to:
  /// **'固定快照需要登录'**
  String get cloudPinNeedsLoginMsg;

  /// No description provided for @cloudPinFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'固定状态没改成功'**
  String get cloudPinFailedTitle;

  /// No description provided for @cloudDeleteEntireSlotTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除整个云端存档？'**
  String get cloudDeleteEntireSlotTitle;

  /// No description provided for @cloudDeleteEntireSlotMsg.
  ///
  /// In zh, this message translates to:
  /// **'会删掉云端「{slot}」这个槽位与它的全部历史快照；本机存档不受影响'**
  String cloudDeleteEntireSlotMsg(String slot);

  /// No description provided for @cloudUnboundCloudToast.
  ///
  /// In zh, this message translates to:
  /// **'已解绑云存档'**
  String get cloudUnboundCloudToast;

  /// No description provided for @cloudUnlinkFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'解绑失败'**
  String get cloudUnlinkFailedTitle;

  /// No description provided for @cloudBindNeedsLoginMsg.
  ///
  /// In zh, this message translates to:
  /// **'关联云端存档需要先登录 BBS 账号'**
  String get cloudBindNeedsLoginMsg;

  /// No description provided for @cloudBindDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联云端存档到「{tag}」'**
  String cloudBindDialogTitle(String tag);

  /// No description provided for @cloudBindDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'选一份云端存档并决定首次同步方向；覆盖前会自动备份本机'**
  String get cloudBindDialogMsg;

  /// No description provided for @cloudBusyBinding.
  ///
  /// In zh, this message translates to:
  /// **'正在关联云端存档…'**
  String get cloudBusyBinding;

  /// No description provided for @cloudBoundDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端存档'**
  String get cloudBoundDoneTitle;

  /// No description provided for @cloudBoundEmptySlotMsg.
  ///
  /// In zh, this message translates to:
  /// **'该槽位还没有快照，可直接上传本机存档'**
  String get cloudBoundEmptySlotMsg;

  /// No description provided for @cloudBoundNamedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端存档「{slot}」'**
  String cloudBoundNamedTitle(String slot);

  /// No description provided for @cloudBoundLaterHint.
  ///
  /// In zh, this message translates to:
  /// **'之后可随时点击下载覆盖本机或上传到云端'**
  String get cloudBoundLaterHint;

  /// No description provided for @vsNoFolderToast.
  ///
  /// In zh, this message translates to:
  /// **'该版本还没有{folder}目录'**
  String vsNoFolderToast(String folder);

  /// No description provided for @vsExportBtn.
  ///
  /// In zh, this message translates to:
  /// **'导出'**
  String get vsExportBtn;

  /// No description provided for @vsExportSuccessTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出成功'**
  String get vsExportSuccessTitle;

  /// No description provided for @vsExportSuccessContent.
  ///
  /// In zh, this message translates to:
  /// **'已导出到 {target}'**
  String vsExportSuccessContent(String target);

  /// No description provided for @vsExportFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出失败'**
  String get vsExportFailedTitle;

  /// No description provided for @vsExportFolderError.
  ///
  /// In zh, this message translates to:
  /// **'复制{folder}时出错'**
  String vsExportFolderError(String folder);

  /// No description provided for @vsSecStartup.
  ///
  /// In zh, this message translates to:
  /// **'启动设置'**
  String get vsSecStartup;

  /// No description provided for @vsSecMods.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get vsSecMods;

  /// No description provided for @vsSecCloud.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get vsSecCloud;

  /// No description provided for @vsSecDiag.
  ///
  /// In zh, this message translates to:
  /// **'快捷与诊断'**
  String get vsSecDiag;

  /// No description provided for @vsSecStartupShort.
  ///
  /// In zh, this message translates to:
  /// **'启动'**
  String get vsSecStartupShort;

  /// No description provided for @vsSecModsShort.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get vsSecModsShort;

  /// No description provided for @vsSecCloudShort.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get vsSecCloudShort;

  /// No description provided for @vsSecDiagShort.
  ///
  /// In zh, this message translates to:
  /// **'诊断'**
  String get vsSecDiagShort;

  /// No description provided for @vsSelectedCountBadge.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 项'**
  String vsSelectedCountBadge(int count);

  /// No description provided for @vsActionUpdate.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get vsActionUpdate;

  /// No description provided for @vsActionEnable.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get vsActionEnable;

  /// No description provided for @vsActionDisable.
  ///
  /// In zh, this message translates to:
  /// **'禁用'**
  String get vsActionDisable;

  /// No description provided for @vsActionShare.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get vsActionShare;

  /// No description provided for @vsActionDeselectAll.
  ///
  /// In zh, this message translates to:
  /// **'取消全选'**
  String get vsActionDeselectAll;

  /// No description provided for @vsActionSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get vsActionSelectAll;

  /// No description provided for @vsSectionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置分段'**
  String get vsSectionsTitle;

  /// No description provided for @vsModCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个模组'**
  String vsModCountLabel(int count);

  /// No description provided for @vsSummaryNeverLaunched.
  ///
  /// In zh, this message translates to:
  /// **'{release} · 已玩 {played} · 还没启动过'**
  String vsSummaryNeverLaunched(String release, String played);

  /// No description provided for @vsSummaryLastLaunchShort.
  ///
  /// In zh, this message translates to:
  /// **'{release} · 已玩 {played} · {last}启动'**
  String vsSummaryLastLaunchShort(String release, String played, String last);

  /// No description provided for @vsSummaryLastLaunch.
  ///
  /// In zh, this message translates to:
  /// **'{release} · 已玩 {played} · 最近启动 {last}'**
  String vsSummaryLastLaunch(String release, String played, String last);

  /// No description provided for @vsPlayedNever.
  ///
  /// In zh, this message translates to:
  /// **'还没玩过'**
  String get vsPlayedNever;

  /// No description provided for @vsPlayedLessThanMin.
  ///
  /// In zh, this message translates to:
  /// **'不到 1 分钟'**
  String get vsPlayedLessThanMin;

  /// No description provided for @vsPlayedMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟'**
  String vsPlayedMinutes(int minutes);

  /// No description provided for @vsPlayedHours.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小时'**
  String vsPlayedHours(String hours);

  /// No description provided for @vsLastLaunchNone.
  ///
  /// In zh, this message translates to:
  /// **'还没有启动记录'**
  String get vsLastLaunchNone;

  /// No description provided for @vsLastLaunchJustNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get vsLastLaunchJustNow;

  /// No description provided for @vsLastLaunchMinutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟前'**
  String vsLastLaunchMinutesAgo(int minutes);

  /// No description provided for @vsLastLaunchHoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小时前'**
  String vsLastLaunchHoursAgo(int hours);

  /// No description provided for @vsLastLaunchDaysAgo.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天前'**
  String vsLastLaunchDaysAgo(int days);

  /// No description provided for @vsHintOpenCurrentDir.
  ///
  /// In zh, this message translates to:
  /// **'在当前目录打开'**
  String get vsHintOpenCurrentDir;

  /// No description provided for @vsHintExportResourceDir.
  ///
  /// In zh, this message translates to:
  /// **'导出资源目录'**
  String get vsHintExportResourceDir;

  /// No description provided for @vsHintUnfavorite.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get vsHintUnfavorite;

  /// No description provided for @vsHintFavorite.
  ///
  /// In zh, this message translates to:
  /// **'收藏这个版本'**
  String get vsHintFavorite;

  /// No description provided for @vsHintVersionActions.
  ///
  /// In zh, this message translates to:
  /// **'版本操作'**
  String get vsHintVersionActions;

  /// No description provided for @vsDebugPackResource.
  ///
  /// In zh, this message translates to:
  /// **'资源打包（调试期）'**
  String get vsDebugPackResource;

  /// No description provided for @vsIsolationTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏存档隔离'**
  String get vsIsolationTitle;

  /// No description provided for @vsIsolationSteamDesc.
  ///
  /// In zh, this message translates to:
  /// **'Steam 版的存档位置由 Steam 管理'**
  String get vsIsolationSteamDesc;

  /// No description provided for @vsManagedBySteam.
  ///
  /// In zh, this message translates to:
  /// **'由 Steam 管理'**
  String get vsManagedBySteam;

  /// No description provided for @vsIsolationDesc.
  ///
  /// In zh, this message translates to:
  /// **'开启后该版本的存档、配置、mod 等数据会独立于其它版本'**
  String get vsIsolationDesc;

  /// No description provided for @vsJavaTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏 Java'**
  String get vsJavaTitle;

  /// No description provided for @vsJavaSteamDesc.
  ///
  /// In zh, this message translates to:
  /// **'Steam 版原版固定用 Steam 自带的 Java'**
  String get vsJavaSteamDesc;

  /// No description provided for @vsSteamBundled.
  ///
  /// In zh, this message translates to:
  /// **'Steam 自带'**
  String get vsSteamBundled;

  /// No description provided for @vsJavaDesc.
  ///
  /// In zh, this message translates to:
  /// **'选这个版本启动游戏用的 Java'**
  String get vsJavaDesc;

  /// No description provided for @vsMemTitle.
  ///
  /// In zh, this message translates to:
  /// **'内存分配'**
  String get vsMemTitle;

  /// No description provided for @vsMemDesc.
  ///
  /// In zh, this message translates to:
  /// **'自动分配会按环境和版本状态估算'**
  String get vsMemDesc;

  /// No description provided for @vsFollowGlobal.
  ///
  /// In zh, this message translates to:
  /// **'跟随全局'**
  String get vsFollowGlobal;

  /// No description provided for @vsAutoAlloc.
  ///
  /// In zh, this message translates to:
  /// **'自动分配'**
  String get vsAutoAlloc;

  /// No description provided for @vsCustomMemLimit.
  ///
  /// In zh, this message translates to:
  /// **'自定义内存上限'**
  String get vsCustomMemLimit;

  /// No description provided for @vsFreeMemHint.
  ///
  /// In zh, this message translates to:
  /// **'当前可用内存仅 {gb} GB'**
  String vsFreeMemHint(String gb);

  /// No description provided for @vsHighPerfGpuTitle.
  ///
  /// In zh, this message translates to:
  /// **'使用高性能显卡'**
  String get vsHighPerfGpuTitle;

  /// No description provided for @vsHighPerfGpuDesc.
  ///
  /// In zh, this message translates to:
  /// **'让系统用独立显卡跑游戏'**
  String get vsHighPerfGpuDesc;

  /// No description provided for @vsJvmArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 参数'**
  String get vsJvmArgsTitle;

  /// No description provided for @vsJvmArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'额外传给 Java 虚拟机的启动参数'**
  String get vsJvmArgsDesc;

  /// No description provided for @vsLeaveEmptyGlobal.
  ///
  /// In zh, this message translates to:
  /// **'留空则使用全局参数'**
  String get vsLeaveEmptyGlobal;

  /// No description provided for @vsLeaveEmptyDefault.
  ///
  /// In zh, this message translates to:
  /// **'留空使用默认参数'**
  String get vsLeaveEmptyDefault;

  /// No description provided for @vsLoaderArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'Copper Loader 参数'**
  String get vsLoaderArgsTitle;

  /// No description provided for @vsLoaderArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'传给 Copper Loader 的额外参数'**
  String get vsLoaderArgsDesc;

  /// No description provided for @vsLoaderVanillaModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'原版模式'**
  String get vsLoaderVanillaModeTitle;

  /// No description provided for @vsLoaderVanillaModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'传入 --vanilla，跳过非隐藏的 Copper 内容模组并禁用扩展网络协议以兼容原版联机；仍保留原版模组、核心模组与隐藏 Copper 插件（hidden: true）'**
  String get vsLoaderVanillaModeDesc;

  /// No description provided for @vsBridgeArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'安卓桥参数'**
  String get vsBridgeArgsTitle;

  /// No description provided for @vsBridgeArgsDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'参数按版本保存在桥目录里'**
  String get vsBridgeArgsDialogMsg;

  /// No description provided for @vsBridgeArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'桥的渲染后端、logcat 与附加参数'**
  String get vsBridgeArgsDesc;

  /// No description provided for @vsSafetyTipTitle.
  ///
  /// In zh, this message translates to:
  /// **'安全提示'**
  String get vsSafetyTipTitle;

  /// No description provided for @vsSafetyTipText.
  ///
  /// In zh, this message translates to:
  /// **'若不确定这是什么，说明您并不需要使用该功能，忽略并保持该项为空即可。'**
  String get vsSafetyTipText;

  /// No description provided for @vsPerfCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'性能'**
  String get vsPerfCardTitle;

  /// No description provided for @vsPerfCardSub.
  ///
  /// In zh, this message translates to:
  /// **'启动时使用的性能相关设置'**
  String get vsPerfCardSub;

  /// No description provided for @vsLaunchCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'启动选项'**
  String get vsLaunchCardTitle;

  /// No description provided for @vsLaunchCardSub.
  ///
  /// In zh, this message translates to:
  /// **'存档隔离与 Java 运行时'**
  String get vsLaunchCardSub;

  /// No description provided for @vsAdvancedCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'高级选项'**
  String get vsAdvancedCardTitle;

  /// No description provided for @vsAdvancedCardSub.
  ///
  /// In zh, this message translates to:
  /// **'自定义启动参数'**
  String get vsAdvancedCardSub;

  /// No description provided for @vsBridgeRenderer.
  ///
  /// In zh, this message translates to:
  /// **'渲染后端'**
  String get vsBridgeRenderer;

  /// No description provided for @vsBridgeLogcat.
  ///
  /// In zh, this message translates to:
  /// **'logcat 日志'**
  String get vsBridgeLogcat;

  /// No description provided for @vsBridgeExtraArgs.
  ///
  /// In zh, this message translates to:
  /// **'附加参数'**
  String get vsBridgeExtraArgs;

  /// No description provided for @vsBridgeExtraArgsHint.
  ///
  /// In zh, this message translates to:
  /// **'额外桥参数'**
  String get vsBridgeExtraArgsHint;

  /// No description provided for @vsModsTabUpdatableCount.
  ///
  /// In zh, this message translates to:
  /// **'可更新 ({count})'**
  String vsModsTabUpdatableCount(int count);

  /// No description provided for @vsModsTabUpdatable.
  ///
  /// In zh, this message translates to:
  /// **'可更新'**
  String get vsModsTabUpdatable;

  /// No description provided for @vsModsTabUpdatableCompactCount.
  ///
  /// In zh, this message translates to:
  /// **'更新({count})'**
  String vsModsTabUpdatableCompactCount(int count);

  /// No description provided for @vsModsTabAllCount.
  ///
  /// In zh, this message translates to:
  /// **'全部 ({count})'**
  String vsModsTabAllCount(int count);

  /// No description provided for @vsModsTabEnabledCount.
  ///
  /// In zh, this message translates to:
  /// **'已启用 ({count})'**
  String vsModsTabEnabledCount(int count);

  /// No description provided for @vsModsTabDisabledCount.
  ///
  /// In zh, this message translates to:
  /// **'已禁用 ({count})'**
  String vsModsTabDisabledCount(int count);

  /// No description provided for @vsModsRefreshHint.
  ///
  /// In zh, this message translates to:
  /// **'刷新模组列表'**
  String get vsModsRefreshHint;

  /// No description provided for @vsModsSearchCompact.
  ///
  /// In zh, this message translates to:
  /// **'搜索模组…'**
  String get vsModsSearchCompact;

  /// No description provided for @vsModsSearchFull.
  ///
  /// In zh, this message translates to:
  /// **'搜索模组名称、作者、依赖或冲突…'**
  String get vsModsSearchFull;

  /// No description provided for @vsModsImportBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入模组'**
  String get vsModsImportBtn;

  /// No description provided for @vsModsOpenFolderBtn.
  ///
  /// In zh, this message translates to:
  /// **'打开模组目录'**
  String get vsModsOpenFolderBtn;

  /// No description provided for @vsModsRefreshBtn.
  ///
  /// In zh, this message translates to:
  /// **'刷新列表'**
  String get vsModsRefreshBtn;

  /// No description provided for @vsModsExitMultiSelect.
  ///
  /// In zh, this message translates to:
  /// **'退出多选'**
  String get vsModsExitMultiSelect;

  /// No description provided for @vsModsMultiSelect.
  ///
  /// In zh, this message translates to:
  /// **'多选'**
  String get vsModsMultiSelect;

  /// No description provided for @vsModsVanillaBanner.
  ///
  /// In zh, this message translates to:
  /// **'当前处于原版模式（--vanilla），已禁用扩展网络协议以兼容原版联机；仅加载原版模组、核心模组与隐藏 Copper 插件（hidden: true）'**
  String get vsModsVanillaBanner;

  /// No description provided for @vsModsVanillaBannerSkipped.
  ///
  /// In zh, this message translates to:
  /// **'当前处于原版模式（--vanilla），有 {count} 个已启用的非隐藏 Copper 内容模组将在启动时被跳过（原版模组与隐藏插件仍生效）'**
  String vsModsVanillaBannerSkipped(int count);

  /// No description provided for @vsModsDisableVanillaBtn.
  ///
  /// In zh, this message translates to:
  /// **'关闭原版模式'**
  String get vsModsDisableVanillaBtn;

  /// No description provided for @vsModsVanillaDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已关闭此版本的原版模式'**
  String get vsModsVanillaDisabledToast;

  /// No description provided for @vsModsIssueBanner.
  ///
  /// In zh, this message translates to:
  /// **'发现 {count} 个模组存在版本不兼容或冲突'**
  String vsModsIssueBanner(int count);

  /// No description provided for @vsModsShowIssuesOnly.
  ///
  /// In zh, this message translates to:
  /// **'只看异常'**
  String get vsModsShowIssuesOnly;

  /// No description provided for @vsModsHintSelectedDrag.
  ///
  /// In zh, this message translates to:
  /// **'按住已选项可一起拖出分享 · 拖入文件可导入 · Esc 退出'**
  String get vsModsHintSelectedDrag;

  /// No description provided for @vsModsHintSelected.
  ///
  /// In zh, this message translates to:
  /// **'Shift+点击可连选 · 拖入文件可导入 · Esc 退出'**
  String get vsModsHintSelected;

  /// No description provided for @vsModsHintNormalDrag.
  ///
  /// In zh, this message translates to:
  /// **'单击多选 · 右键菜单 · 拖入导入 / 拖动拖出'**
  String get vsModsHintNormalDrag;

  /// No description provided for @vsModsHintNormal.
  ///
  /// In zh, this message translates to:
  /// **'单击多选 · 右键更多操作 · 拖入导入'**
  String get vsModsHintNormal;

  /// No description provided for @vsModsInstalledTitle.
  ///
  /// In zh, this message translates to:
  /// **'已安装模组'**
  String get vsModsInstalledTitle;

  /// No description provided for @vsModsReading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取…'**
  String get vsModsReading;

  /// No description provided for @vsModsEnabledRatio.
  ///
  /// In zh, this message translates to:
  /// **'{enabled} / {total} 已启用'**
  String vsModsEnabledRatio(int enabled, int total);

  /// No description provided for @vsModsEmptyFilteredTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的模组'**
  String get vsModsEmptyFilteredTitle;

  /// No description provided for @vsModsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有安装模组'**
  String get vsModsEmptyTitle;

  /// No description provided for @vsModsEmptyFilteredMsg.
  ///
  /// In zh, this message translates to:
  /// **'调整搜索关键字或筛选条件试试'**
  String get vsModsEmptyFilteredMsg;

  /// No description provided for @vsModsEmptyMsg.
  ///
  /// In zh, this message translates to:
  /// **'支持导入 .jar 与 .zip 格式的 Mindustry 模组'**
  String get vsModsEmptyMsg;

  /// No description provided for @vsModsUpdateTo.
  ///
  /// In zh, this message translates to:
  /// **'更新到 {ver}'**
  String vsModsUpdateTo(String ver);

  /// No description provided for @vsModsDepsPrefix.
  ///
  /// In zh, this message translates to:
  /// **'依赖：{deps}'**
  String vsModsDepsPrefix(String deps);

  /// No description provided for @vsModsBadgeCore.
  ///
  /// In zh, this message translates to:
  /// **'核心'**
  String get vsModsBadgeCore;

  /// No description provided for @vsModsBadgePlugin.
  ///
  /// In zh, this message translates to:
  /// **'插件'**
  String get vsModsBadgePlugin;

  /// No description provided for @vsModsBadgeVanillaSkipped.
  ///
  /// In zh, this message translates to:
  /// **'原版模式跳过'**
  String get vsModsBadgeVanillaSkipped;

  /// No description provided for @vsModsBadgeIncompatible.
  ///
  /// In zh, this message translates to:
  /// **'不兼容'**
  String get vsModsBadgeIncompatible;

  /// No description provided for @vsModsBadgeConflict.
  ///
  /// In zh, this message translates to:
  /// **'冲突：{mods}'**
  String vsModsBadgeConflict(String mods);

  /// No description provided for @vsModsBadgeUpdatable.
  ///
  /// In zh, this message translates to:
  /// **'可更新'**
  String get vsModsBadgeUpdatable;

  /// No description provided for @vsModsBadgeUpdatableVer.
  ///
  /// In zh, this message translates to:
  /// **'可更新 {ver}'**
  String vsModsBadgeUpdatableVer(String ver);

  /// No description provided for @vsModsDisableMod.
  ///
  /// In zh, this message translates to:
  /// **'禁用模组'**
  String get vsModsDisableMod;

  /// No description provided for @vsModsEnableMod.
  ///
  /// In zh, this message translates to:
  /// **'启用模组'**
  String get vsModsEnableMod;

  /// No description provided for @vsModsRevealFile.
  ///
  /// In zh, this message translates to:
  /// **'定位文件'**
  String get vsModsRevealFile;

  /// No description provided for @vsModsExportMod.
  ///
  /// In zh, this message translates to:
  /// **'导出模组'**
  String get vsModsExportMod;

  /// No description provided for @vsModsShareMod.
  ///
  /// In zh, this message translates to:
  /// **'分享模组'**
  String get vsModsShareMod;

  /// No description provided for @vsModsDeleteMod.
  ///
  /// In zh, this message translates to:
  /// **'删除模组'**
  String get vsModsDeleteMod;

  /// No description provided for @vsModsSelectedHeader.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 个模组'**
  String vsModsSelectedHeader(int count);

  /// No description provided for @vsModsUpdateSelected.
  ///
  /// In zh, this message translates to:
  /// **'更新已选'**
  String get vsModsUpdateSelected;

  /// No description provided for @vsModsEnableSelected.
  ///
  /// In zh, this message translates to:
  /// **'启用已选'**
  String get vsModsEnableSelected;

  /// No description provided for @vsModsDisableSelected.
  ///
  /// In zh, this message translates to:
  /// **'禁用已选'**
  String get vsModsDisableSelected;

  /// No description provided for @vsModsShareSelected.
  ///
  /// In zh, this message translates to:
  /// **'分享已选'**
  String get vsModsShareSelected;

  /// No description provided for @vsModsExportSelected.
  ///
  /// In zh, this message translates to:
  /// **'导出已选'**
  String get vsModsExportSelected;

  /// No description provided for @vsModsDeleteSelected.
  ///
  /// In zh, this message translates to:
  /// **'删除已选'**
  String get vsModsDeleteSelected;

  /// No description provided for @vsModsClearSelection.
  ///
  /// In zh, this message translates to:
  /// **'取消选择'**
  String get vsModsClearSelection;

  /// No description provided for @vsModsCoreCannotDisable.
  ///
  /// In zh, this message translates to:
  /// **'copper-core 由加载器维护，不能禁用'**
  String get vsModsCoreCannotDisable;

  /// No description provided for @vsModsToggleFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'切换失败'**
  String get vsModsToggleFailedTitle;

  /// No description provided for @vsModsRenameFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'无法重命名模组文件'**
  String get vsModsRenameFailedContent;

  /// No description provided for @vsModsCoreCannotDelete.
  ///
  /// In zh, this message translates to:
  /// **'copper-core 由加载器维护，不能删除'**
  String get vsModsCoreCannotDelete;

  /// No description provided for @vsModsDeleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定要删除模组 [{name}] ？'**
  String vsModsDeleteConfirmTitle(String name);

  /// No description provided for @vsModsDeleteConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'将删除模组文件及其启用状态记录'**
  String get vsModsDeleteConfirmMsg;

  /// No description provided for @vsModsDeleteFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除失败'**
  String get vsModsDeleteFailedTitle;

  /// No description provided for @vsModsDeleteFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'无法删除模组文件'**
  String get vsModsDeleteFailedContent;

  /// No description provided for @vsModsBatchDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定要删除选中的 {count} 个模组？'**
  String vsModsBatchDeleteTitle(int count);

  /// No description provided for @vsModsBatchDeleteMsg.
  ///
  /// In zh, this message translates to:
  /// **'将删除这些模组文件及其启用状态记录'**
  String get vsModsBatchDeleteMsg;

  /// No description provided for @vsModsExportCountContent.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {count} 个模组到 {dir}'**
  String vsModsExportCountContent(int count, String dir);

  /// No description provided for @vsModsExportCopyError.
  ///
  /// In zh, this message translates to:
  /// **'复制模组文件时出错'**
  String get vsModsExportCopyError;

  /// No description provided for @vsModsShareMissingToast.
  ///
  /// In zh, this message translates to:
  /// **'模组文件不存在，无法分享'**
  String get vsModsShareMissingToast;

  /// No description provided for @vsModsShareText.
  ///
  /// In zh, this message translates to:
  /// **'分享 {count} 个模组'**
  String vsModsShareText(int count);

  /// No description provided for @vsModsShareFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'分享失败'**
  String get vsModsShareFailedTitle;

  /// No description provided for @vsModsShareFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'准备模组文件时出错'**
  String get vsModsShareFailedContent;

  /// No description provided for @vsModsFileTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'Mindustry 模组'**
  String get vsModsFileTypeLabel;

  /// No description provided for @vsModsFileMovedToast.
  ///
  /// In zh, this message translates to:
  /// **'模组文件已被移动或删除'**
  String get vsModsFileMovedToast;

  /// No description provided for @vsModsRevealFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'定位失败'**
  String get vsModsRevealFailedTitle;

  /// No description provided for @vsModsRevealFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'无法打开模组所在位置'**
  String get vsModsRevealFailedContent;

  /// No description provided for @vsVanilla.
  ///
  /// In zh, this message translates to:
  /// **'原版'**
  String get vsVanilla;

  /// No description provided for @vsLoaderMissing.
  ///
  /// In zh, this message translates to:
  /// **'Copper Loader（加载器缺失）'**
  String get vsLoaderMissing;

  /// No description provided for @vsLoaderInstalledFile.
  ///
  /// In zh, this message translates to:
  /// **'加载器已补齐：{file}'**
  String vsLoaderInstalledFile(String file);

  /// No description provided for @vsLoaderInstalledVer.
  ///
  /// In zh, this message translates to:
  /// **'加载器已补齐：Copper Loader {ver}'**
  String vsLoaderInstalledVer(String ver);

  /// No description provided for @vsShortcutRequestedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已请求添加到桌面'**
  String get vsShortcutRequestedTitle;

  /// No description provided for @vsShortcutRequestedContent.
  ///
  /// In zh, this message translates to:
  /// **'桌面出现「{tag}」后，点它直接启动游戏'**
  String vsShortcutRequestedContent(String tag);

  /// No description provided for @vsShortcutFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'桌面快捷方式添加失败'**
  String get vsShortcutFailedTitle;

  /// No description provided for @vsShortcutUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'设备桌面不支持创建快捷方式'**
  String get vsShortcutUnsupported;

  /// No description provided for @vsShortcutCreatedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已创建桌面快捷方式'**
  String get vsShortcutCreatedTitle;

  /// No description provided for @vsShortcutCreateFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'创建快捷方式失败'**
  String get vsShortcutCreateFailedTitle;

  /// No description provided for @vsPickIconConfirm.
  ///
  /// In zh, this message translates to:
  /// **'使用这张图'**
  String get vsPickIconConfirm;

  /// No description provided for @vsFileTypeImage.
  ///
  /// In zh, this message translates to:
  /// **'图片'**
  String get vsFileTypeImage;

  /// No description provided for @vsChangeIconFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'更换图标失败'**
  String get vsChangeIconFailedTitle;

  /// No description provided for @vsChangeIconReadError.
  ///
  /// In zh, this message translates to:
  /// **'读不了这张图片，换一张试试'**
  String get vsChangeIconReadError;

  /// No description provided for @vsIconUpdatedToast.
  ///
  /// In zh, this message translates to:
  /// **'版本图标已更新'**
  String get vsIconUpdatedToast;

  /// No description provided for @vsIconRestoredToast.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认图标'**
  String get vsIconRestoredToast;

  /// No description provided for @vsNewWithOtherLauncher.
  ///
  /// In zh, this message translates to:
  /// **'换启动器新建'**
  String get vsNewWithOtherLauncher;

  /// No description provided for @vsFileTypeSupported.
  ///
  /// In zh, this message translates to:
  /// **'支持的文件'**
  String get vsFileTypeSupported;

  /// No description provided for @vsDeleteVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定删除 [{tag}]？'**
  String vsDeleteVersionTitle(String tag);

  /// No description provided for @vsDeleteVersionMsg.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除'**
  String vsDeleteVersionMsg(String tag);

  /// No description provided for @vsDeleteGameFailedContent.
  ///
  /// In zh, this message translates to:
  /// **'无法删除游戏文件'**
  String get vsDeleteGameFailedContent;

  /// No description provided for @vsNoCrashLogs.
  ///
  /// In zh, this message translates to:
  /// **'暂无崩溃日志'**
  String get vsNoCrashLogs;

  /// No description provided for @vsExportHere.
  ///
  /// In zh, this message translates to:
  /// **'导出到此'**
  String get vsExportHere;

  /// No description provided for @vsExportCrashError.
  ///
  /// In zh, this message translates to:
  /// **'复制崩溃日志时出错'**
  String get vsExportCrashError;

  /// No description provided for @vsInstallLoaderBtn.
  ///
  /// In zh, this message translates to:
  /// **'补齐加载器'**
  String get vsInstallLoaderBtn;

  /// No description provided for @vsVersionNameTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本名称：{tag}'**
  String vsVersionNameTitle(String tag);

  /// No description provided for @vsVersionNameDesc.
  ///
  /// In zh, this message translates to:
  /// **'改的是这个版本在启动器里的显示名，版本文件夹会一起重命名'**
  String get vsVersionNameDesc;

  /// No description provided for @vsRenameBtn.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get vsRenameBtn;

  /// No description provided for @vsVersionIconTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本图标'**
  String get vsVersionIconTitle;

  /// No description provided for @vsVersionIconDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动器内与之后创建的桌面图标都用这张图'**
  String get vsVersionIconDesc;

  /// No description provided for @vsChangeIconBtn.
  ///
  /// In zh, this message translates to:
  /// **'更换图标'**
  String get vsChangeIconBtn;

  /// No description provided for @vsRestoreDefaultBtn.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get vsRestoreDefaultBtn;

  /// No description provided for @vsAddedTimeTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加时间'**
  String get vsAddedTimeTitle;

  /// No description provided for @vsModLoaderTitle.
  ///
  /// In zh, this message translates to:
  /// **'模组加载器'**
  String get vsModLoaderTitle;

  /// No description provided for @vsLoaderMissingDesc.
  ///
  /// In zh, this message translates to:
  /// **'加载器文件缺失，这个版本暂时起不来；点右侧补齐一个可用版本'**
  String get vsLoaderMissingDesc;

  /// No description provided for @vsLoaderDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动时加载 Copper Loader；原版版本不经过加载器'**
  String get vsLoaderDesc;

  /// No description provided for @vsFavoriteTitle.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get vsFavoriteTitle;

  /// No description provided for @vsDeleteVersionRowTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除版本'**
  String get vsDeleteVersionRowTitle;

  /// No description provided for @vsDeleteVersionRowDesc.
  ///
  /// In zh, this message translates to:
  /// **'删除游戏文件与它的存档 / 模组 / 整合包 / 蓝图 / 地图，不可恢复'**
  String get vsDeleteVersionRowDesc;

  /// No description provided for @vsFolderSaves.
  ///
  /// In zh, this message translates to:
  /// **'存档'**
  String get vsFolderSaves;

  /// No description provided for @vsFolderMaps.
  ///
  /// In zh, this message translates to:
  /// **'地图'**
  String get vsFolderMaps;

  /// No description provided for @vsFolderSchematics.
  ///
  /// In zh, this message translates to:
  /// **'蓝图'**
  String get vsFolderSchematics;

  /// No description provided for @vsDataFoldersTitle.
  ///
  /// In zh, this message translates to:
  /// **'数据文件夹'**
  String get vsDataFoldersTitle;

  /// No description provided for @vsDataFoldersDesc.
  ///
  /// In zh, this message translates to:
  /// **'存档 / 地图 / 蓝图 / 模组，点击直接打开对应目录'**
  String get vsDataFoldersDesc;

  /// No description provided for @vsCreateShortcutTitle.
  ///
  /// In zh, this message translates to:
  /// **'创建桌面快捷方式'**
  String get vsCreateShortcutTitle;

  /// No description provided for @vsImportLocalSavesTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入本机存档'**
  String get vsImportLocalSavesTitle;

  /// No description provided for @vsImportLocalSavesDesc.
  ///
  /// In zh, this message translates to:
  /// **'把本机共享数据里的存档 / 地图 / 蓝图 / 模组搬进隔离版本，同名覆盖'**
  String get vsImportLocalSavesDesc;

  /// No description provided for @vsImportBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get vsImportBtn;

  /// No description provided for @vsCrashLogsTitle.
  ///
  /// In zh, this message translates to:
  /// **'崩溃日志'**
  String get vsCrashLogsTitle;

  /// No description provided for @vsCrashLogsDesc.
  ///
  /// In zh, this message translates to:
  /// **'日志在游戏默认数据目录的 crashes 文件夹里'**
  String get vsCrashLogsDesc;

  /// No description provided for @vsLocateBtn.
  ///
  /// In zh, this message translates to:
  /// **'定位'**
  String get vsLocateBtn;

  /// No description provided for @vsNewVariantTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建变体'**
  String get vsNewVariantTitle;

  /// No description provided for @vsNewVariantDesc.
  ///
  /// In zh, this message translates to:
  /// **'复制版本记录新建一个版本'**
  String get vsNewVariantDesc;

  /// No description provided for @vsOtherLauncherDesc.
  ///
  /// In zh, this message translates to:
  /// **'以另一种启动方式新建版本'**
  String get vsOtherLauncherDesc;

  /// No description provided for @vsImportResTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入资源'**
  String get vsImportResTitle;

  /// No description provided for @vsImportResDesc.
  ///
  /// In zh, this message translates to:
  /// **'自动识别文件类型并导入到对应位置'**
  String get vsImportResDesc;

  /// No description provided for @vsPickFileBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择文件'**
  String get vsPickFileBtn;

  /// No description provided for @vsBatchImportBtn.
  ///
  /// In zh, this message translates to:
  /// **'批量导入'**
  String get vsBatchImportBtn;

  /// No description provided for @vsExportResTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出资源'**
  String get vsExportResTitle;

  /// No description provided for @vsExportResDesc.
  ///
  /// In zh, this message translates to:
  /// **'复制到所选目录下的同名子目录，不会和目标里已有文件混淆'**
  String get vsExportResDesc;

  /// No description provided for @vsImportFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入失败'**
  String get vsImportFailedTitle;

  /// No description provided for @vsSharedDirNotFound.
  ///
  /// In zh, this message translates to:
  /// **'拿不到本机共享数据目录'**
  String get vsSharedDirNotFound;

  /// No description provided for @vsImportLocalConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'把本机存档导入 [{tag}] ？'**
  String vsImportLocalConfirmTitle(String tag);

  /// No description provided for @vsImportLocalConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'从：{src}\n到：{dst}\n\n会导入{kinds}，同名文件直接覆盖；这个版本里不同名的旧文件会留着。'**
  String vsImportLocalConfirmMsg(String src, String dst, String kinds);

  /// No description provided for @vsCannotImportLocal.
  ///
  /// In zh, this message translates to:
  /// **'这个版本不能导入本机存档'**
  String get vsCannotImportLocal;

  /// No description provided for @vsNothingToImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'没找到可导入的内容'**
  String get vsNothingToImportTitle;

  /// No description provided for @vsImportedLocalTitle.
  ///
  /// In zh, this message translates to:
  /// **'已导入本机存档'**
  String get vsImportedLocalTitle;

  /// No description provided for @vsRenameDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改版本名称'**
  String get vsRenameDialogTitle;

  /// No description provided for @vsRenameFieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'版本标签'**
  String get vsRenameFieldLabel;

  /// No description provided for @vsRenameDuplicateErr.
  ///
  /// In zh, this message translates to:
  /// **'该版本名称已存在'**
  String get vsRenameDuplicateErr;

  /// No description provided for @vsRenameFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名失败'**
  String get vsRenameFailedTitle;

  /// No description provided for @vsRenameTargetExists.
  ///
  /// In zh, this message translates to:
  /// **'目标文件夹已存在'**
  String get vsRenameTargetExists;

  /// No description provided for @vsRenameFolderError.
  ///
  /// In zh, this message translates to:
  /// **'无法重命名版本文件夹'**
  String get vsRenameFolderError;

  /// No description provided for @vsShortcutsCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'快捷方式'**
  String get vsShortcutsCardTitle;

  /// No description provided for @vsShortcutsCardSub.
  ///
  /// In zh, this message translates to:
  /// **'一键打开这个版本的各个数据文件夹'**
  String get vsShortcutsCardSub;

  /// No description provided for @vsResIoCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'资源导入导出'**
  String get vsResIoCardTitle;

  /// No description provided for @vsResIoCardSubDesktop.
  ///
  /// In zh, this message translates to:
  /// **'支持导入游戏地图、蓝图和模组；可以把文件直接拖进窗口导入'**
  String get vsResIoCardSubDesktop;

  /// No description provided for @vsResIoCardSubMobile.
  ///
  /// In zh, this message translates to:
  /// **'支持导入游戏地图、蓝图和模组'**
  String get vsResIoCardSubMobile;

  /// No description provided for @vsResIoUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'该版本不支持导入资源'**
  String get vsResIoUnsupported;

  /// No description provided for @vsVariantCardSub.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体共用，新版本默认开启存档隔离'**
  String get vsVariantCardSub;

  /// No description provided for @vsDiagCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'诊断'**
  String get vsDiagCardTitle;

  /// No description provided for @vsDiagCardSub.
  ///
  /// In zh, this message translates to:
  /// **'崩溃日志的查看、定位与导出'**
  String get vsDiagCardSub;

  /// No description provided for @vsInfoCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本信息'**
  String get vsInfoCardTitle;

  /// No description provided for @vsSelectLauncherHeader.
  ///
  /// In zh, this message translates to:
  /// **'选择启动器'**
  String get vsSelectLauncherHeader;

  /// No description provided for @vsLoaderIncompatibleTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本可能不兼容'**
  String get vsLoaderIncompatibleTitle;

  /// No description provided for @vsLoaderIncompatibleMsg.
  ///
  /// In zh, this message translates to:
  /// **'Copper 加载器最低兼容 Mindustry v{minVer}，这个版本是 {curVer}'**
  String vsLoaderIncompatibleMsg(String minVer, String curVer);

  /// No description provided for @mrTaskQueued.
  ///
  /// In zh, this message translates to:
  /// **'已加入任务：{label}'**
  String mrTaskQueued(String label);

  /// No description provided for @mrCleanConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'清理移动端运行环境？'**
  String get mrCleanConfirmTitle;

  /// No description provided for @mrCleanConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'将删除 JRE、android-bridge 和 android-wrapper（共 {size}）；已安装的加载器与原生库会保留，缺失文件在下次启动时重新下载。'**
  String mrCleanConfirmMsg(String size);

  /// No description provided for @mrCleanBtn.
  ///
  /// In zh, this message translates to:
  /// **'清理'**
  String get mrCleanBtn;

  /// No description provided for @mrCleanedToast.
  ///
  /// In zh, this message translates to:
  /// **'已清理运行环境，下次启动会重新下载'**
  String get mrCleanedToast;

  /// No description provided for @mrNotInstalled.
  ///
  /// In zh, this message translates to:
  /// **'未安装'**
  String get mrNotInstalled;

  /// No description provided for @mrJavaNotInstalled.
  ///
  /// In zh, this message translates to:
  /// **'Java {ver} · 未安装'**
  String mrJavaNotInstalled(String ver);

  /// No description provided for @mrJavaInstalled.
  ///
  /// In zh, this message translates to:
  /// **'Java {ver}（已安装）'**
  String mrJavaInstalled(String ver);

  /// No description provided for @mrJavaDownloadable.
  ///
  /// In zh, this message translates to:
  /// **'Java {ver}（可下载）'**
  String mrJavaDownloadable(String ver);

  /// No description provided for @mrJavaNotInstalledParen.
  ///
  /// In zh, this message translates to:
  /// **'Java {ver}（未安装）'**
  String mrJavaNotInstalledParen(String ver);

  /// No description provided for @mrJavaUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'Java {ver}（上游没有这个版本）'**
  String mrJavaUnavailable(String ver);

  /// No description provided for @mrNotAndroidTitle.
  ///
  /// In zh, this message translates to:
  /// **'当前平台用不到'**
  String get mrNotAndroidTitle;

  /// No description provided for @mrNotAndroidPrefix.
  ///
  /// In zh, this message translates to:
  /// **'这份运行环境只在 Android 上用得上，当前平台是'**
  String get mrNotAndroidPrefix;

  /// No description provided for @mrWhatIsThisTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端说明'**
  String get mrWhatIsThisTitle;

  /// No description provided for @mrWhatIsThisSub.
  ///
  /// In zh, this message translates to:
  /// **'移动端分为 ART 和 JVM 两种后端'**
  String get mrWhatIsThisSub;

  /// No description provided for @mrWhatIsThisDesc.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端：android-wrapper → 游戏 APK\nJVM 后端：JRE + android-bridge → 可选加载器（Copper Loader）→ 游戏 JAR + 游戏安卓移动库'**
  String get mrWhatIsThisDesc;

  /// No description provided for @mrFaqJarQ.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端（游戏 APK）'**
  String get mrFaqJarQ;

  /// No description provided for @mrFaqJarA.
  ///
  /// In zh, this message translates to:
  /// **'通过 android-wrapper 直接运行游戏 APK，更省电，对依赖反射和动态类加载的模组兼容性更好；不支持 Copper 模组。'**
  String get mrFaqJarA;

  /// No description provided for @mrFaqJavaQ.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端（可选自定义加载器 + 游戏 JAR + 安卓移动库）'**
  String get mrFaqJavaQ;

  /// No description provided for @mrFaqJavaA.
  ///
  /// In zh, this message translates to:
  /// **'性能更好，可运行 Copper 模组、原版以及普通原版模组；仅依赖反射或动态类加载的模组需要专门的 Copper 模组适配。'**
  String get mrFaqJavaA;

  /// No description provided for @mrFaqBridgeQ.
  ///
  /// In zh, this message translates to:
  /// **'可选自定义加载器与安卓移动库'**
  String get mrFaqBridgeQ;

  /// No description provided for @mrFaqBridgeA.
  ///
  /// In zh, this message translates to:
  /// **'仅运行 Copper 模组时才需要 Copper Loader（已集成 Android 适配入口），原版 JAR 不装也能跑；游戏安卓移动库（Arc / GDX）会在首次启动时自动下载。'**
  String get mrFaqBridgeA;

  /// No description provided for @mrOneClickTitle.
  ///
  /// In zh, this message translates to:
  /// **'环境状态'**
  String get mrOneClickTitle;

  /// No description provided for @mrOneClickSub.
  ///
  /// In zh, this message translates to:
  /// **'移动端提供 ART（直跑 APK，省电且反射模组兼容好）与 JVM（跑桌面版 JAR，性能更高并支持 Copper 模组）两种运行方式'**
  String get mrOneClickSub;

  /// No description provided for @mrOneClickCaption.
  ///
  /// In zh, this message translates to:
  /// **'可按当前所选版本或更新策略补齐 / 更新 JVM 后端（JRE、android-bridge）与 ART 后端（android-wrapper）。'**
  String get mrOneClickCaption;

  /// No description provided for @mrInstallAllBtn.
  ///
  /// In zh, this message translates to:
  /// **'一键更新 / 补齐环境'**
  String get mrInstallAllBtn;

  /// No description provided for @mrJavaTitle.
  ///
  /// In zh, this message translates to:
  /// **'Java 运行环境'**
  String get mrJavaTitle;

  /// No description provided for @mrJavaSub.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端必需组件，用于运行桌面版游戏 JAR；支持同一版本多变体并存并自定义命名'**
  String get mrJavaSub;

  /// No description provided for @mrVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局默认版本'**
  String get mrVersionTitle;

  /// No description provided for @mrLoadingVersions.
  ///
  /// In zh, this message translates to:
  /// **'正在读取可下载版本…'**
  String get mrLoadingVersions;

  /// No description provided for @mrJavaVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新或钉住某个大版本'**
  String get mrJavaVersionDesc;

  /// No description provided for @mrFollowLatestJava.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新（当前 Java {ver}）'**
  String mrFollowLatestJava(String ver);

  /// No description provided for @mrFollowLatest.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新'**
  String get mrFollowLatest;

  /// No description provided for @mrJavaCaption.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新会自动选用上游最新大版本；也可导入本地 JRE（如 JBR、OpenJDK）并重命名区分。设备 ABI：{abi}'**
  String mrJavaCaption(String abi);

  /// No description provided for @mrInstallSelectedJavaBtn.
  ///
  /// In zh, this message translates to:
  /// **'安装 / 重装所选版本'**
  String get mrInstallSelectedJavaBtn;

  /// No description provided for @mrBridgeTitle.
  ///
  /// In zh, this message translates to:
  /// **'安卓桥接'**
  String get mrBridgeTitle;

  /// No description provided for @mrBridgeSub.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端核心组件，负责在安卓上承接图形、输入与窗口事件'**
  String get mrBridgeSub;

  /// No description provided for @mrBridgeVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新或钉住某个 tag'**
  String get mrBridgeVersionDesc;

  /// No description provided for @mrBridgeCaption.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端桥接程序，通常保持跟随最新即可。'**
  String get mrBridgeCaption;

  /// No description provided for @mrReinstallBridgeBtn.
  ///
  /// In zh, this message translates to:
  /// **'安装 / 重装 android-bridge'**
  String get mrReinstallBridgeBtn;

  /// No description provided for @mrWrapperTitle.
  ///
  /// In zh, this message translates to:
  /// **'加载器适配层'**
  String get mrWrapperTitle;

  /// No description provided for @mrWrapperSub.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端可选组件，仅在使用 Copper 模组加载器时需要'**
  String get mrWrapperSub;

  /// No description provided for @mrWrapperCaption.
  ///
  /// In zh, this message translates to:
  /// **'仅启用 Copper Loader 时加载（默认版本 {ver}）。'**
  String mrWrapperCaption(String ver);

  /// No description provided for @mrReinstallWrapperBtn.
  ///
  /// In zh, this message translates to:
  /// **'安装 / 重装 loader-wrapper'**
  String get mrReinstallWrapperBtn;

  /// No description provided for @mrAndroidWrapperTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 运行包装器'**
  String get mrAndroidWrapperTitle;

  /// No description provided for @mrAndroidWrapperSub.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端组件，直接运行游戏 APK；更省电且对反射与动态类加载模组兼容性更好，不支持 Copper 模组'**
  String get mrAndroidWrapperSub;

  /// No description provided for @mrAndroidWrapperVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新或钉住某个 tag'**
  String get mrAndroidWrapperVersionDesc;

  /// No description provided for @mrAndroidWrapperCaption.
  ///
  /// In zh, this message translates to:
  /// **'更省电，对反射和动态类加载模组兼容性更好；不支持 Copper 模组。'**
  String get mrAndroidWrapperCaption;

  /// No description provided for @mrReinstallAndroidWrapperBtn.
  ///
  /// In zh, this message translates to:
  /// **'安装 / 重装 android-wrapper'**
  String get mrReinstallAndroidWrapperBtn;

  /// No description provided for @mrImportAndroidWrapperBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入本地 wrapper.jar'**
  String get mrImportAndroidWrapperBtn;

  /// No description provided for @mrImportAndroidWrapperSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 Android 包装器：{tag}'**
  String mrImportAndroidWrapperSuccess(String tag);

  /// No description provided for @mrImportAndroidWrapperFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入 Android 包装器失败'**
  String get mrImportAndroidWrapperFailed;

  /// No description provided for @mrCleanSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'清理运行环境'**
  String get mrCleanSectionTitle;

  /// No description provided for @mrCleanSectionSub.
  ///
  /// In zh, this message translates to:
  /// **'删除 JRE、android-bridge 与 android-wrapper'**
  String get mrCleanSectionSub;

  /// No description provided for @mrCleanCaption.
  ///
  /// In zh, this message translates to:
  /// **'删除上述运行环境文件（共 {size}），已安装的加载器与原生库会保留；下次启动时自动重下。'**
  String mrCleanCaption(String size);

  /// No description provided for @mrStatusTitle.
  ///
  /// In zh, this message translates to:
  /// **'状态'**
  String get mrStatusTitle;

  /// No description provided for @mrStatusReady.
  ///
  /// In zh, this message translates to:
  /// **'已就绪'**
  String get mrStatusReady;

  /// No description provided for @mrStatusIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'不齐（缺件）'**
  String get mrStatusIncomplete;

  /// No description provided for @mrCleanRuntimeBtn.
  ///
  /// In zh, this message translates to:
  /// **'清理运行环境'**
  String get mrCleanRuntimeBtn;

  /// No description provided for @impNothingTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有可导入的资源'**
  String get impNothingTitle;

  /// No description provided for @impUnsupportedTitle.
  ///
  /// In zh, this message translates to:
  /// **'不支持导入资源'**
  String get impUnsupportedTitle;

  /// No description provided for @impUnsupportedPre126.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 是 v126 之前的版本，无法指定游戏数据目录，资源导入后游戏读不到'**
  String impUnsupportedPre126(String tag);

  /// No description provided for @impDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入本地资源'**
  String get impDialogTitle;

  /// No description provided for @impMoreFiles.
  ///
  /// In zh, this message translates to:
  /// **' 等 {count} 个文件'**
  String impMoreFiles(int count);

  /// No description provided for @impUnrecognized.
  ///
  /// In zh, this message translates to:
  /// **'认不出这些文件（{shown}{more}）：支持游戏本体、模组、地图、蓝图'**
  String impUnrecognized(String shown, String more);

  /// No description provided for @impCopperModNoVersion.
  ///
  /// In zh, this message translates to:
  /// **'这次导入没指定版本：Copper 模组只在走 Copper 加载器的版本里生效'**
  String get impCopperModNoVersion;

  /// No description provided for @impCopperModVanillaWarn.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 没用 Copper 启动，这 {count} 个 Copper 模组不会生效'**
  String impCopperModVanillaWarn(String tag, int count);

  /// No description provided for @impImportGameTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入游戏'**
  String get impImportGameTitle;

  /// No description provided for @impGameImportedMore.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 导入完成；本次还有 {remaining} 个游戏本体未处理'**
  String impGameImportedMore(String tag, int remaining);

  /// No description provided for @impGameImportedDone.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 导入完成'**
  String impGameImportedDone(String tag);

  /// No description provided for @impExtraResTitle.
  ///
  /// In zh, this message translates to:
  /// **'还有 {count} 个资源'**
  String impExtraResTitle(int count);

  /// No description provided for @impExtraResMsg.
  ///
  /// In zh, this message translates to:
  /// **'要一起导入到刚建的 [{tag}] 吗？'**
  String impExtraResMsg(String tag);

  /// No description provided for @impImportTogetherBtn.
  ///
  /// In zh, this message translates to:
  /// **'一起导入'**
  String get impImportTogetherBtn;

  /// No description provided for @impCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制失败：{err}'**
  String impCopyFailed(String err);

  /// No description provided for @impNoDataDir.
  ///
  /// In zh, this message translates to:
  /// **'未找到游戏数据目录'**
  String get impNoDataDir;

  /// No description provided for @impGameUseImportGame.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体请用「导入游戏」或拖入启动器'**
  String get impGameUseImportGame;

  /// No description provided for @impSettingsUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'暂不支持导入设置文件'**
  String get impSettingsUnsupported;

  /// No description provided for @impUnrecognizedResource.
  ///
  /// In zh, this message translates to:
  /// **'无法识别的资源'**
  String get impUnrecognizedResource;

  /// No description provided for @impDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'资源导入'**
  String get impDoneTitle;

  /// No description provided for @impDoneAllOk.
  ///
  /// In zh, this message translates to:
  /// **'成功导入 {ok} 个资源'**
  String impDoneAllOk(int ok);

  /// No description provided for @impDonePartial.
  ///
  /// In zh, this message translates to:
  /// **'成功 {ok} 个，失败 {fail} 个：{detail}'**
  String impDonePartial(int ok, int fail, String detail);

  /// No description provided for @impTargetDir.
  ///
  /// In zh, this message translates to:
  /// **'目标目录：{path}'**
  String impTargetDir(String path);

  /// No description provided for @impTargetSelectLabel.
  ///
  /// In zh, this message translates to:
  /// **'导入目标'**
  String get impTargetSelectLabel;

  /// No description provided for @impTargetDefaultDir.
  ///
  /// In zh, this message translates to:
  /// **'默认数据目录'**
  String get impTargetDefaultDir;

  /// No description provided for @impTargetUnisolated.
  ///
  /// In zh, this message translates to:
  /// **'未隔离'**
  String get impTargetUnisolated;

  /// No description provided for @impUnisolatedWarn.
  ///
  /// In zh, this message translates to:
  /// **'当前版本未隔离，将导入默认数据目录，建议到设置中开启隔离'**
  String get impUnisolatedWarn;

  /// No description provided for @impTypeCopperMod.
  ///
  /// In zh, this message translates to:
  /// **'Copper 模组'**
  String get impTypeCopperMod;

  /// No description provided for @impTypeMod.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get impTypeMod;

  /// No description provided for @impItemModMeta.
  ///
  /// In zh, this message translates to:
  /// **'{kind}  {name}  |  作者  {author}'**
  String impItemModMeta(String kind, String name, String author);

  /// No description provided for @impItemModVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本  {ver}   |   minGameVersion {minVer}'**
  String impItemModVersion(String ver, String minVer);

  /// No description provided for @impItemMapMeta.
  ///
  /// In zh, this message translates to:
  /// **'地图  {name}  |  作者  {author}'**
  String impItemMapMeta(String name, String author);

  /// No description provided for @impItemSchematicMeta.
  ///
  /// In zh, this message translates to:
  /// **'蓝图  {name}  |  作者  {author}'**
  String impItemSchematicMeta(String name, String author);

  /// No description provided for @impSettingsItemTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置文件（暂不支持导入）'**
  String get impSettingsItemTitle;

  /// No description provided for @impSelectedCount.
  ///
  /// In zh, this message translates to:
  /// **'已选 {selected} / {total}'**
  String impSelectedCount(int selected, int total);

  /// No description provided for @impImportingBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入中...'**
  String get impImportingBtn;

  /// No description provided for @impImportSelectedBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入选中（{count}）'**
  String impImportSelectedBtn(int count);

  /// No description provided for @homeCanvasBoard.
  ///
  /// In zh, this message translates to:
  /// **'画布看板'**
  String get homeCanvasBoard;

  /// No description provided for @homeToolbarBoard.
  ///
  /// In zh, this message translates to:
  /// **'看板'**
  String get homeToolbarBoard;

  /// No description provided for @homeToolbarLayout.
  ///
  /// In zh, this message translates to:
  /// **'布局'**
  String get homeToolbarLayout;

  /// No description provided for @homeToolbarBackground.
  ///
  /// In zh, this message translates to:
  /// **'背景'**
  String get homeToolbarBackground;

  /// No description provided for @homeMenuAddCard.
  ///
  /// In zh, this message translates to:
  /// **'添加看板卡片'**
  String get homeMenuAddCard;

  /// No description provided for @homeMenuSelectVersion.
  ///
  /// In zh, this message translates to:
  /// **'选择版本'**
  String get homeMenuSelectVersion;

  /// No description provided for @homeMenuNoRecentVersions.
  ///
  /// In zh, this message translates to:
  /// **'暂无最近游玩的其他版本'**
  String get homeMenuNoRecentVersions;

  /// No description provided for @homeMenuDockLayout.
  ///
  /// In zh, this message translates to:
  /// **'启动区布局'**
  String get homeMenuDockLayout;

  /// No description provided for @homeMenuBoardCards.
  ///
  /// In zh, this message translates to:
  /// **'主页看板卡片'**
  String get homeMenuBoardCards;

  /// No description provided for @homeMenuEditBoard.
  ///
  /// In zh, this message translates to:
  /// **'编辑主页看板'**
  String get homeMenuEditBoard;

  /// No description provided for @homeMenuFinishEditBoard.
  ///
  /// In zh, this message translates to:
  /// **'完成看板编辑'**
  String get homeMenuFinishEditBoard;

  /// No description provided for @homeMenuBackground.
  ///
  /// In zh, this message translates to:
  /// **'主页背景'**
  String get homeMenuBackground;

  /// No description provided for @homeMenuCustomBgSoon.
  ///
  /// In zh, this message translates to:
  /// **'自定义图片背景（即将支持）'**
  String get homeMenuCustomBgSoon;

  /// No description provided for @homeDockUnknownVersion.
  ///
  /// In zh, this message translates to:
  /// **'未知版本'**
  String get homeDockUnknownVersion;

  /// No description provided for @homeDockIsolatedDir.
  ///
  /// In zh, this message translates to:
  /// **'隔离目录'**
  String get homeDockIsolatedDir;

  /// No description provided for @homeDockOfficialCore.
  ///
  /// In zh, this message translates to:
  /// **'官方核心'**
  String get homeDockOfficialCore;

  /// No description provided for @homeDockSwitchHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'点击选择版本 · 右键快切最近版本'**
  String get homeDockSwitchHintDesktop;

  /// No description provided for @homeDockSwitchHintTouch.
  ///
  /// In zh, this message translates to:
  /// **'点击选择版本 · 长按快切最近版本'**
  String get homeDockSwitchHintTouch;

  /// No description provided for @homeDockVersionSettingsHint.
  ///
  /// In zh, this message translates to:
  /// **'版本设置'**
  String get homeDockVersionSettingsHint;

  /// No description provided for @homeDockConfirmForceLaunch.
  ///
  /// In zh, this message translates to:
  /// **'云存档正在同步，强制启动将中断同步？'**
  String get homeDockConfirmForceLaunch;

  /// No description provided for @homeDockConfirmStopGame.
  ///
  /// In zh, this message translates to:
  /// **'确认中断正在运行的游戏？'**
  String get homeDockConfirmStopGame;

  /// No description provided for @homeDockActionForceLaunch.
  ///
  /// In zh, this message translates to:
  /// **'强制启动'**
  String get homeDockActionForceLaunch;

  /// No description provided for @homeDockActionStopGame.
  ///
  /// In zh, this message translates to:
  /// **'中断游戏'**
  String get homeDockActionStopGame;

  /// No description provided for @homeDockEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未选择游戏版本'**
  String get homeDockEmptyTitle;

  /// No description provided for @homeDockEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择已有版本'**
  String get homeDockEmptySubtitle;

  /// No description provided for @homeDockEmptySubtitleDesktop.
  ///
  /// In zh, this message translates to:
  /// **'选择已有版本，或右键快捷切换'**
  String get homeDockEmptySubtitleDesktop;

  /// No description provided for @homeDockEmptySubtitleTouch.
  ///
  /// In zh, this message translates to:
  /// **'选择已有版本，或长按快捷切换'**
  String get homeDockEmptySubtitleTouch;

  /// No description provided for @homeLaunchAborted.
  ///
  /// In zh, this message translates to:
  /// **'已中断运行中的游戏'**
  String get homeLaunchAborted;

  /// No description provided for @homeLaunchAbortRequested.
  ///
  /// In zh, this message translates to:
  /// **'已请求中止当前运行中的游戏会话'**
  String get homeLaunchAbortRequested;

  /// No description provided for @homeLaunchErrorFallbackTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏启动出了点问题'**
  String get homeLaunchErrorFallbackTitle;

  /// No description provided for @homeLaunchErrorFallbackDetail.
  ///
  /// In zh, this message translates to:
  /// **'启动失败，请查看运行日志'**
  String get homeLaunchErrorFallbackDetail;

  /// No description provided for @homeLaunchActionOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'打开设置'**
  String get homeLaunchActionOpenSettings;

  /// No description provided for @homeLaunchActionManageMods.
  ///
  /// In zh, this message translates to:
  /// **'管理模组'**
  String get homeLaunchActionManageMods;

  /// No description provided for @homeLaunchActionViewDiagnostics.
  ///
  /// In zh, this message translates to:
  /// **'查看诊断'**
  String get homeLaunchActionViewDiagnostics;

  /// No description provided for @homeLaunchActionRelaunch.
  ///
  /// In zh, this message translates to:
  /// **'重新启动'**
  String get homeLaunchActionRelaunch;

  /// No description provided for @homeCloudCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get homeCloudCardTitle;

  /// No description provided for @homeCloudLoginFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先登录社区账号'**
  String get homeCloudLoginFirst;

  /// No description provided for @homeCloudUploadRev.
  ///
  /// In zh, this message translates to:
  /// **'第 {rev} 版'**
  String homeCloudUploadRev(int rev);

  /// No description provided for @homeCloudUploadLatestSnap.
  ///
  /// In zh, this message translates to:
  /// **'最新快照'**
  String get homeCloudUploadLatestSnap;

  /// No description provided for @homeCloudUploadResult.
  ///
  /// In zh, this message translates to:
  /// **'已上传{rev}（{size}）'**
  String homeCloudUploadResult(String rev, String size);

  /// No description provided for @homeCloudUploadDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档上传完成'**
  String get homeCloudUploadDoneTitle;

  /// No description provided for @homeCloudUploadFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档上传失败'**
  String get homeCloudUploadFailedTitle;

  /// No description provided for @homeCloudStatusNoVersion.
  ///
  /// In zh, this message translates to:
  /// **'未选版本'**
  String get homeCloudStatusNoVersion;

  /// No description provided for @homeCloudSummaryNoVersion.
  ///
  /// In zh, this message translates to:
  /// **'选择一个游戏版本后查看云存档状态'**
  String get homeCloudSummaryNoVersion;

  /// No description provided for @homeCloudStatusLoggedOut.
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get homeCloudStatusLoggedOut;

  /// No description provided for @homeCloudSummaryLoggedOut.
  ///
  /// In zh, this message translates to:
  /// **'登录后可自动同步「{tag}」的存档'**
  String homeCloudSummaryLoggedOut(String tag);

  /// No description provided for @homeCloudStatusOtherOwner.
  ///
  /// In zh, this message translates to:
  /// **'归属其他账号'**
  String get homeCloudStatusOtherOwner;

  /// No description provided for @homeCloudTrailingLocked.
  ///
  /// In zh, this message translates to:
  /// **'已锁定'**
  String get homeCloudTrailingLocked;

  /// No description provided for @homeCloudSummaryOtherOwner.
  ///
  /// In zh, this message translates to:
  /// **'当前数据目录归属其他账号，需先接管归属'**
  String get homeCloudSummaryOtherOwner;

  /// No description provided for @homeCloudStatusDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未开启'**
  String get homeCloudStatusDisabled;

  /// No description provided for @homeCloudSummaryGlobalDisabled.
  ///
  /// In zh, this message translates to:
  /// **'全局云存档总开关已关闭'**
  String get homeCloudSummaryGlobalDisabled;

  /// No description provided for @homeCloudSummaryVersionDisabled.
  ///
  /// In zh, this message translates to:
  /// **'当前版本未开启云存档'**
  String get homeCloudSummaryVersionDisabled;

  /// No description provided for @homeCloudStatusConflict.
  ///
  /// In zh, this message translates to:
  /// **'存在冲突'**
  String get homeCloudStatusConflict;

  /// No description provided for @homeCloudSummaryConflict.
  ///
  /// In zh, this message translates to:
  /// **'本机与云端均有新进度，请对比处理'**
  String get homeCloudSummaryConflict;

  /// No description provided for @homeCloudActionResolve.
  ///
  /// In zh, this message translates to:
  /// **'去处理'**
  String get homeCloudActionResolve;

  /// No description provided for @homeCloudStatusPendingUpload.
  ///
  /// In zh, this message translates to:
  /// **'待上传'**
  String get homeCloudStatusPendingUpload;

  /// No description provided for @homeCloudSummaryPendingUploadCount.
  ///
  /// In zh, this message translates to:
  /// **'本机有 {count} 处新进度待上传'**
  String homeCloudSummaryPendingUploadCount(int count);

  /// No description provided for @homeCloudSummaryPendingUpload.
  ///
  /// In zh, this message translates to:
  /// **'本机有新进度待上传'**
  String get homeCloudSummaryPendingUpload;

  /// No description provided for @homeCloudActionUploadNow.
  ///
  /// In zh, this message translates to:
  /// **'立即上传'**
  String get homeCloudActionUploadNow;

  /// No description provided for @homeCloudStatusPendingDownload.
  ///
  /// In zh, this message translates to:
  /// **'云端有更新'**
  String get homeCloudStatusPendingDownload;

  /// No description provided for @homeCloudSummaryPendingDownloadRev.
  ///
  /// In zh, this message translates to:
  /// **'云端有第 {rev} 版新进度'**
  String homeCloudSummaryPendingDownloadRev(int rev);

  /// No description provided for @homeCloudSummaryPendingDownload.
  ///
  /// In zh, this message translates to:
  /// **'云端有更新进度可同步'**
  String get homeCloudSummaryPendingDownload;

  /// No description provided for @homeCloudActionManage.
  ///
  /// In zh, this message translates to:
  /// **'去管理'**
  String get homeCloudActionManage;

  /// No description provided for @homeCloudStatusSynced.
  ///
  /// In zh, this message translates to:
  /// **'已同步'**
  String get homeCloudStatusSynced;

  /// No description provided for @homeCloudSummarySynced.
  ///
  /// In zh, this message translates to:
  /// **'本机与云端已同步'**
  String get homeCloudSummarySynced;

  /// No description provided for @homeCloudStatusBoundUnsynced.
  ///
  /// In zh, this message translates to:
  /// **'待首次同步'**
  String get homeCloudStatusBoundUnsynced;

  /// No description provided for @homeCloudTrailingBound.
  ///
  /// In zh, this message translates to:
  /// **'已关联'**
  String get homeCloudTrailingBound;

  /// No description provided for @homeCloudSummaryBoundUnsynced.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端存档，请选择首次同步方向'**
  String get homeCloudSummaryBoundUnsynced;

  /// No description provided for @homeCloudSummaryBoundUnsyncedShort.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端，待首次同步'**
  String get homeCloudSummaryBoundUnsyncedShort;

  /// No description provided for @homeCloudStatusDefaultSave.
  ///
  /// In zh, this message translates to:
  /// **'默认存档'**
  String get homeCloudStatusDefaultSave;

  /// No description provided for @homeCloudStatusUnbound.
  ///
  /// In zh, this message translates to:
  /// **'未关联'**
  String get homeCloudStatusUnbound;

  /// No description provided for @homeCloudSummaryDefaultUnsynced.
  ///
  /// In zh, this message translates to:
  /// **'使用未隔离默认存档，尚未上传'**
  String get homeCloudSummaryDefaultUnsynced;

  /// No description provided for @homeCloudSummaryDefaultSave.
  ///
  /// In zh, this message translates to:
  /// **'使用未隔离默认存档'**
  String get homeCloudSummaryDefaultSave;

  /// No description provided for @homeCloudSummaryUnbound.
  ///
  /// In zh, this message translates to:
  /// **'当前版本尚未关联云端存档'**
  String get homeCloudSummaryUnbound;

  /// No description provided for @homeCloudSummaryUnboundShort.
  ///
  /// In zh, this message translates to:
  /// **'尚未关联云端存档'**
  String get homeCloudSummaryUnboundShort;

  /// No description provided for @homeCloudStatusStale.
  ///
  /// In zh, this message translates to:
  /// **'关联失效'**
  String get homeCloudStatusStale;

  /// No description provided for @homeCloudSummaryStale.
  ///
  /// In zh, this message translates to:
  /// **'关联的云端存档已不存在'**
  String get homeCloudSummaryStale;

  /// No description provided for @homeCloudStatusChecking.
  ///
  /// In zh, this message translates to:
  /// **'检查中'**
  String get homeCloudStatusChecking;

  /// No description provided for @homeCloudTrailingSyncing.
  ///
  /// In zh, this message translates to:
  /// **'同步中'**
  String get homeCloudTrailingSyncing;

  /// No description provided for @homeCloudSummaryLinkedSlot.
  ///
  /// In zh, this message translates to:
  /// **'已关联云端存档'**
  String get homeCloudSummaryLinkedSlot;

  /// No description provided for @homeCloudActionGoSettings.
  ///
  /// In zh, this message translates to:
  /// **'去设置'**
  String get homeCloudActionGoSettings;

  /// No description provided for @verSelDeleteVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定删除 [{tag}]？'**
  String verSelDeleteVersionTitle(String tag);

  /// No description provided for @verSelDeleteVersionMsg.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除'**
  String verSelDeleteVersionMsg(String tag);

  /// No description provided for @verSelRenameFolderTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名目录'**
  String get verSelRenameFolderTitle;

  /// No description provided for @verSelFolderNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'目录名称'**
  String get verSelFolderNameLabel;

  /// No description provided for @verSelNameExists.
  ///
  /// In zh, this message translates to:
  /// **'名称已存在'**
  String get verSelNameExists;

  /// No description provided for @verSelDeleteFolderTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定要删除目录 [{tag}] ？'**
  String verSelDeleteFolderTitle(String tag);

  /// No description provided for @verSelDeleteFolderMsg.
  ///
  /// In zh, this message translates to:
  /// **'将移除该目录下的所有版本记录'**
  String get verSelDeleteFolderMsg;

  /// No description provided for @verSelAddFolderFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加失败'**
  String get verSelAddFolderFailedTitle;

  /// No description provided for @verSelAddFolderNotExists.
  ///
  /// In zh, this message translates to:
  /// **'所选路径不是存在的文件夹'**
  String get verSelAddFolderNotExists;

  /// No description provided for @verSelAddFolderTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加新目录'**
  String get verSelAddFolderTitle;

  /// No description provided for @verSelAddFolderFoundToast.
  ///
  /// In zh, this message translates to:
  /// **'已添加目录，找到 {count} 个游戏版本'**
  String verSelAddFolderFoundToast(int count);

  /// No description provided for @verSelAddFolderEmptyToast.
  ///
  /// In zh, this message translates to:
  /// **'已添加目录'**
  String get verSelAddFolderEmptyToast;

  /// No description provided for @verSelNewCategoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建分类'**
  String get verSelNewCategoryTitle;

  /// No description provided for @verSelCategoryNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'分类名称'**
  String get verSelCategoryNameLabel;

  /// No description provided for @verSelCategoryDefaultName.
  ///
  /// In zh, this message translates to:
  /// **'新的分类'**
  String get verSelCategoryDefaultName;

  /// No description provided for @verSelNewCategoryFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建失败'**
  String get verSelNewCategoryFailedTitle;

  /// No description provided for @verSelNewCategoryFailedMsg.
  ///
  /// In zh, this message translates to:
  /// **'无法在应用目录下创建分类文件夹'**
  String get verSelNewCategoryFailedMsg;

  /// No description provided for @verSelSteamNotFoundTitle.
  ///
  /// In zh, this message translates to:
  /// **'没找到 Steam 版'**
  String get verSelSteamNotFoundTitle;

  /// No description provided for @verSelSteamNotFoundMsg.
  ///
  /// In zh, this message translates to:
  /// **'确认 Steam 里装过 Mindustry；装在别处可以改用「添加新目录」指到它的安装目录'**
  String get verSelSteamNotFoundMsg;

  /// No description provided for @verSelSteamFoundTitle.
  ///
  /// In zh, this message translates to:
  /// **'找到 {count} 个 Steam 版'**
  String verSelSteamFoundTitle(int count);

  /// No description provided for @verSelSteamAdded.
  ///
  /// In zh, this message translates to:
  /// **'已加入：{names}'**
  String verSelSteamAdded(String names);

  /// No description provided for @verSelSteamRefreshed.
  ///
  /// In zh, this message translates to:
  /// **'已刷新：{names}'**
  String verSelSteamRefreshed(String names);

  /// No description provided for @verSelPlayTimeNever.
  ///
  /// In zh, this message translates to:
  /// **'未游玩'**
  String get verSelPlayTimeNever;

  /// No description provided for @verSelPlayTimeLessMin.
  ///
  /// In zh, this message translates to:
  /// **'<1 分钟'**
  String get verSelPlayTimeLessMin;

  /// No description provided for @verSelPlayTimeMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟'**
  String verSelPlayTimeMinutes(int minutes);

  /// No description provided for @verSelPlayTimeHours.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小时'**
  String verSelPlayTimeHours(String hours);

  /// No description provided for @verSelLastLaunchNever.
  ///
  /// In zh, this message translates to:
  /// **'未启动过'**
  String get verSelLastLaunchNever;

  /// No description provided for @verSelLastLaunchJustNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get verSelLastLaunchJustNow;

  /// No description provided for @verSelLastLaunchMinutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟前'**
  String verSelLastLaunchMinutesAgo(int minutes);

  /// No description provided for @verSelLastLaunchHoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小时前'**
  String verSelLastLaunchHoursAgo(int hours);

  /// No description provided for @verSelLastLaunchDaysAgo.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天前'**
  String verSelLastLaunchDaysAgo(int days);

  /// No description provided for @verSelIsolationExternal.
  ///
  /// In zh, this message translates to:
  /// **'外置数据'**
  String get verSelIsolationExternal;

  /// No description provided for @verSelIsolationIsolated.
  ///
  /// In zh, this message translates to:
  /// **'隔离存档'**
  String get verSelIsolationIsolated;

  /// No description provided for @verSelIsolationShared.
  ///
  /// In zh, this message translates to:
  /// **'共享数据'**
  String get verSelIsolationShared;

  /// No description provided for @verSelActionSettings.
  ///
  /// In zh, this message translates to:
  /// **'版本设置'**
  String get verSelActionSettings;

  /// No description provided for @verSelActionCreateVariant.
  ///
  /// In zh, this message translates to:
  /// **'新建变体'**
  String get verSelActionCreateVariant;

  /// No description provided for @verSelActionDeleteVersion.
  ///
  /// In zh, this message translates to:
  /// **'删除版本'**
  String get verSelActionDeleteVersion;

  /// No description provided for @verRowSourceVanilla.
  ///
  /// In zh, this message translates to:
  /// **'原版'**
  String get verRowSourceVanilla;

  /// No description provided for @verRowSourceBe.
  ///
  /// In zh, this message translates to:
  /// **'测试'**
  String get verRowSourceBe;

  /// No description provided for @verRowSourceLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地'**
  String get verRowSourceLocal;

  /// No description provided for @verRowBadgeIsolated.
  ///
  /// In zh, this message translates to:
  /// **'隔离'**
  String get verRowBadgeIsolated;

  /// No description provided for @verRowBadgeCloudSave.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get verRowBadgeCloudSave;

  /// No description provided for @verRowUnfavoriteHint.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get verRowUnfavoriteHint;

  /// No description provided for @verRowFavoriteHint.
  ///
  /// In zh, this message translates to:
  /// **'收藏版本'**
  String get verRowFavoriteHint;

  /// No description provided for @shellBackAgainToBackground.
  ///
  /// In zh, this message translates to:
  /// **'再按一次返回键退到后台'**
  String get shellBackAgainToBackground;

  /// No description provided for @shellWinFormNarrow.
  ///
  /// In zh, this message translates to:
  /// **'窄屏窗口'**
  String get shellWinFormNarrow;

  /// No description provided for @shellWinFormStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准窗口'**
  String get shellWinFormStandard;

  /// No description provided for @shellWinFormWide.
  ///
  /// In zh, this message translates to:
  /// **'宽屏窗口'**
  String get shellWinFormWide;

  /// No description provided for @shellWinMinimize.
  ///
  /// In zh, this message translates to:
  /// **'最小化'**
  String get shellWinMinimize;

  /// No description provided for @shellWinHideToTray.
  ///
  /// In zh, this message translates to:
  /// **'收纳至托盘'**
  String get shellWinHideToTray;

  /// No description provided for @shellWinCloseCopper.
  ///
  /// In zh, this message translates to:
  /// **'关闭 Copper Launcher'**
  String get shellWinCloseCopper;

  /// No description provided for @shellAccountSignedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get shellAccountSignedIn;

  /// No description provided for @shellAccountSignedOut.
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get shellAccountSignedOut;

  /// No description provided for @shellAccountDrawerCloseHint.
  ///
  /// In zh, this message translates to:
  /// **'关闭抽屉 / 返回'**
  String get shellAccountDrawerCloseHint;

  /// No description provided for @shellAccountDrawerTitle.
  ///
  /// In zh, this message translates to:
  /// **'账户与社区'**
  String get shellAccountDrawerTitle;

  /// No description provided for @shellAccountTabAccount.
  ///
  /// In zh, this message translates to:
  /// **'账户'**
  String get shellAccountTabAccount;

  /// No description provided for @shellAccountTabFriends.
  ///
  /// In zh, this message translates to:
  /// **'好友'**
  String get shellAccountTabFriends;

  /// No description provided for @shellAccountTabCloud.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get shellAccountTabCloud;

  /// No description provided for @shellAccountTabNotices.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get shellAccountTabNotices;

  /// No description provided for @shellPageNotFound.
  ///
  /// In zh, this message translates to:
  /// **'页面未找到'**
  String get shellPageNotFound;

  /// No description provided for @dlActDateUnknown.
  ///
  /// In zh, this message translates to:
  /// **'日期未知'**
  String get dlActDateUnknown;

  /// No description provided for @dlActBeTag.
  ///
  /// In zh, this message translates to:
  /// **'测试 BE'**
  String get dlActBeTag;

  /// No description provided for @dlActSourceDomesticFirst.
  ///
  /// In zh, this message translates to:
  /// **'来源：优先国内源'**
  String get dlActSourceDomesticFirst;

  /// No description provided for @dlActSourceGithubFirst.
  ///
  /// In zh, this message translates to:
  /// **'来源：优先官方源'**
  String get dlActSourceGithubFirst;

  /// No description provided for @dlActSourceDomesticOnly.
  ///
  /// In zh, this message translates to:
  /// **'来源：只用国内源'**
  String get dlActSourceDomesticOnly;

  /// No description provided for @dlActSourceGithubOnly.
  ///
  /// In zh, this message translates to:
  /// **'来源：只用官方源'**
  String get dlActSourceGithubOnly;

  /// No description provided for @dlActStatsTotal.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 个版本'**
  String dlActStatsTotal(int total);

  /// No description provided for @dlActStatsTotalLatest.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 个版本 · 最新 {latest}'**
  String dlActStatsTotalLatest(int total, String latest);

  /// No description provided for @dlActStatsCategory.
  ///
  /// In zh, this message translates to:
  /// **'{major} · {count} 个版本 · {range}'**
  String dlActStatsCategory(String major, int count, String range);

  /// No description provided for @dlActCopiedTag.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {tag}'**
  String dlActCopiedTag(String tag);

  /// No description provided for @dlActDownloadTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载 {name}'**
  String dlActDownloadTitle(String name);

  /// No description provided for @dlActCreateVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'创建新版本 · {name}'**
  String dlActCreateVersionTitle(String name);

  /// No description provided for @dlActDownloadBeTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载指定 BE 版本'**
  String get dlActDownloadBeTitle;

  /// No description provided for @bridgeInstChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查运行环境…'**
  String get bridgeInstChecking;

  /// No description provided for @bridgeInstDetecting.
  ///
  /// In zh, this message translates to:
  /// **'正在识别设备…'**
  String get bridgeInstDetecting;

  /// No description provided for @bridgeInstUnknownAbi.
  ///
  /// In zh, this message translates to:
  /// **'认不出这台设备的 ABI，选不了对应的 Java 运行环境'**
  String get bridgeInstUnknownAbi;

  /// No description provided for @bridgeInstIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'装完了但运行环境还不齐，请重试'**
  String get bridgeInstIncomplete;

  /// No description provided for @bridgeInstTitle.
  ///
  /// In zh, this message translates to:
  /// **'准备运行环境'**
  String get bridgeInstTitle;

  /// No description provided for @bridgeInstDesc.
  ///
  /// In zh, this message translates to:
  /// **'Android 上要跑桌面版游戏，需要一份 Java 运行环境与 Copper Bridge。只在首次启动下载一次，装好后自动进入启动器。'**
  String get bridgeInstDesc;

  /// No description provided for @bridgeInstFailed.
  ///
  /// In zh, this message translates to:
  /// **'安装失败'**
  String get bridgeInstFailed;

  /// No description provided for @bridgeInstConfirmStart.
  ///
  /// In zh, this message translates to:
  /// **'确认并开始准备'**
  String get bridgeInstConfirmStart;

  /// No description provided for @bridgeInstAdvancedOptions.
  ///
  /// In zh, this message translates to:
  /// **'高级选项'**
  String get bridgeInstAdvancedOptions;

  /// No description provided for @bridgeInstAdvancedHint.
  ///
  /// In zh, this message translates to:
  /// **'自定义 Java、桥版本与网络代理'**
  String get bridgeInstAdvancedHint;

  /// No description provided for @bridgeInstSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过（不建议）'**
  String get bridgeInstSkip;

  /// No description provided for @bridgeInstSkipBack.
  ///
  /// In zh, this message translates to:
  /// **'暂不启动，返回主页'**
  String get bridgeInstSkipBack;

  /// No description provided for @bridgeInstSkipDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认跳过运行环境准备？'**
  String get bridgeInstSkipDialogTitle;

  /// No description provided for @bridgeInstSkipDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'不建议跳过：缺少 Java 运行环境或 Copper Bridge 时无法启动游戏。你仍可先进入启动器，但启动游戏前必须补充安装。'**
  String get bridgeInstSkipDialogMsg;

  /// No description provided for @bridgeInstSkipConfirm.
  ///
  /// In zh, this message translates to:
  /// **'仍要跳过'**
  String get bridgeInstSkipConfirm;

  /// No description provided for @bridgeInstContinueSetup.
  ///
  /// In zh, this message translates to:
  /// **'继续准备'**
  String get bridgeInstContinueSetup;

  /// No description provided for @bridgeInstRequiredForLaunch.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏前必须先补充运行环境（Java 运行环境与 Copper Bridge）。'**
  String get bridgeInstRequiredForLaunch;

  /// No description provided for @bridgeInstRefreshVersions.
  ///
  /// In zh, this message translates to:
  /// **'刷新版本'**
  String get bridgeInstRefreshVersions;

  /// No description provided for @bridgeInstStepDevice.
  ///
  /// In zh, this message translates to:
  /// **'识别设备架构'**
  String get bridgeInstStepDevice;

  /// No description provided for @bridgeInstStepJava.
  ///
  /// In zh, this message translates to:
  /// **'Java 运行环境'**
  String get bridgeInstStepJava;

  /// No description provided for @bridgeInstStepBridge.
  ///
  /// In zh, this message translates to:
  /// **'Copper Bridge'**
  String get bridgeInstStepBridge;

  /// No description provided for @bridgeInstAdjustOptions.
  ///
  /// In zh, this message translates to:
  /// **'调整配置'**
  String get bridgeInstAdjustOptions;

  /// No description provided for @bridgeInstCancelInstall.
  ///
  /// In zh, this message translates to:
  /// **'取消并返回配置'**
  String get bridgeInstCancelInstall;

  /// No description provided for @bridgeInstErrorCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制错误信息'**
  String get bridgeInstErrorCopied;

  /// No description provided for @bridgeInstNetworkSummary.
  ///
  /// In zh, this message translates to:
  /// **'网络与镜像'**
  String get bridgeInstNetworkSummary;

  /// No description provided for @syncProxyWindowTitle.
  ///
  /// In zh, this message translates to:
  /// **'云同步'**
  String get syncProxyWindowTitle;

  /// No description provided for @syncProxyHeaderTitle.
  ///
  /// In zh, this message translates to:
  /// **'云同步代理'**
  String get syncProxyHeaderTitle;

  /// No description provided for @syncProxyDefaultVersion.
  ///
  /// In zh, this message translates to:
  /// **'云存档'**
  String get syncProxyDefaultVersion;

  /// No description provided for @syncProxyPreparing.
  ///
  /// In zh, this message translates to:
  /// **'准备检查云端存档'**
  String get syncProxyPreparing;

  /// No description provided for @syncProxyCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消同步'**
  String get syncProxyCancel;

  /// No description provided for @syncProxyFinishing.
  ///
  /// In zh, this message translates to:
  /// **'正在收尾…'**
  String get syncProxyFinishing;

  /// No description provided for @syncProxyCancelling.
  ///
  /// In zh, this message translates to:
  /// **'正在取消…'**
  String get syncProxyCancelling;

  /// No description provided for @syncProxyElapsedSec.
  ///
  /// In zh, this message translates to:
  /// **'{seconds} 秒'**
  String syncProxyElapsedSec(int seconds);

  /// No description provided for @syncProxyElapsedMinSec.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分 {seconds} 秒'**
  String syncProxyElapsedMinSec(int minutes, int seconds);

  /// No description provided for @syncProxyElapsedPrefix.
  ///
  /// In zh, this message translates to:
  /// **'已耗时 {elapsed}'**
  String syncProxyElapsedPrefix(String elapsed);

  /// No description provided for @syncProxyPhaseChecking.
  ///
  /// In zh, this message translates to:
  /// **'检查云端'**
  String get syncProxyPhaseChecking;

  /// No description provided for @syncProxyPhaseDownloading.
  ///
  /// In zh, this message translates to:
  /// **'下载存档'**
  String get syncProxyPhaseDownloading;

  /// No description provided for @syncProxyPhaseRestoring.
  ///
  /// In zh, this message translates to:
  /// **'写入存档'**
  String get syncProxyPhaseRestoring;

  /// No description provided for @syncProxyPhaseFinishing.
  ///
  /// In zh, this message translates to:
  /// **'正在收尾'**
  String get syncProxyPhaseFinishing;

  /// No description provided for @syncProxyPhaseLaunching.
  ///
  /// In zh, this message translates to:
  /// **'正在启动游戏'**
  String get syncProxyPhaseLaunching;

  /// No description provided for @syncProxyPhaseNeedsUi.
  ///
  /// In zh, this message translates to:
  /// **'需要界面处理'**
  String get syncProxyPhaseNeedsUi;

  /// No description provided for @syncProxyPhaseFinished.
  ///
  /// In zh, this message translates to:
  /// **'同步结束'**
  String get syncProxyPhaseFinished;

  /// No description provided for @guideTipTitle.
  ///
  /// In zh, this message translates to:
  /// **'提示'**
  String get guideTipTitle;

  /// No description provided for @guideCloseHint.
  ///
  /// In zh, this message translates to:
  /// **'关闭引导'**
  String get guideCloseHint;

  /// No description provided for @guideSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过'**
  String get guideSkip;

  /// No description provided for @guidePrev.
  ///
  /// In zh, this message translates to:
  /// **'上一步'**
  String get guidePrev;

  /// No description provided for @guideNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get guideNext;

  /// No description provided for @shellBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get shellBack;

  /// No description provided for @shellSwitchSection.
  ///
  /// In zh, this message translates to:
  /// **'切换分段'**
  String get shellSwitchSection;

  /// No description provided for @shellSwitchSectionA11y.
  ///
  /// In zh, this message translates to:
  /// **'{pageTitle}，切换分段'**
  String shellSwitchSectionA11y(String pageTitle);

  /// No description provided for @shellNavMenuA11y.
  ///
  /// In zh, this message translates to:
  /// **'导航菜单，当前页 {label}'**
  String shellNavMenuA11y(String label);

  /// No description provided for @shellRailDragHint.
  ///
  /// In zh, this message translates to:
  /// **'拖动调整侧边栏'**
  String get shellRailDragHint;

  /// No description provided for @shellRailFoldHint.
  ///
  /// In zh, this message translates to:
  /// **'松开后将折叠侧边栏'**
  String get shellRailFoldHint;

  /// No description provided for @shellTasksAndLogs.
  ///
  /// In zh, this message translates to:
  /// **'任务与日志'**
  String get shellTasksAndLogs;

  /// No description provided for @taskOpenerBackground.
  ///
  /// In zh, this message translates to:
  /// **'后台任务 '**
  String get taskOpenerBackground;

  /// No description provided for @taskOpenerError.
  ///
  /// In zh, this message translates to:
  /// **'出现问题'**
  String get taskOpenerError;

  /// No description provided for @taskOpenerOpenHint.
  ///
  /// In zh, this message translates to:
  /// **'打开任务列表'**
  String get taskOpenerOpenHint;

  /// No description provided for @commonPleaseSelect.
  ///
  /// In zh, this message translates to:
  /// **'请选择'**
  String get commonPleaseSelect;

  /// No description provided for @commonSearchEllipsis.
  ///
  /// In zh, this message translates to:
  /// **'搜索…'**
  String get commonSearchEllipsis;

  /// No description provided for @commonNoMatches.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的条目'**
  String get commonNoMatches;

  /// No description provided for @commonUnlimited.
  ///
  /// In zh, this message translates to:
  /// **'不限'**
  String get commonUnlimited;

  /// No description provided for @commonExpand.
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get commonExpand;

  /// No description provided for @commonCollapse.
  ///
  /// In zh, this message translates to:
  /// **'收纳'**
  String get commonCollapse;

  /// No description provided for @viewModeCards.
  ///
  /// In zh, this message translates to:
  /// **'卡片'**
  String get viewModeCards;

  /// No description provided for @viewModeList.
  ///
  /// In zh, this message translates to:
  /// **'列表'**
  String get viewModeList;

  /// No description provided for @pagerPageOf.
  ///
  /// In zh, this message translates to:
  /// **'第 {current} / {total} 页'**
  String pagerPageOf(int current, int total);

  /// No description provided for @pagerPage.
  ///
  /// In zh, this message translates to:
  /// **'第 {current} 页'**
  String pagerPage(int current);

  /// No description provided for @colorPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择颜色'**
  String get colorPickerTitle;

  /// No description provided for @readmeNotFound.
  ///
  /// In zh, this message translates to:
  /// **'没有找到 README'**
  String get readmeNotFound;

  /// No description provided for @dragImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入本地资源'**
  String get dragImportTitle;

  /// No description provided for @dragImportSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'拖入资源以导入'**
  String get dragImportSubtitle;

  /// No description provided for @dragImportHint.
  ///
  /// In zh, this message translates to:
  /// **'支持导入游戏本体\nmod(.zip/.jar)  地图(.msav)  蓝图(.msch)  存档(.zip)\n也可以直接导入文件夹'**
  String get dragImportHint;

  /// No description provided for @memoryUsedLabel.
  ///
  /// In zh, this message translates to:
  /// **'已占用'**
  String get memoryUsedLabel;

  /// No description provided for @memoryAllocatedLabel.
  ///
  /// In zh, this message translates to:
  /// **'将为游戏分配'**
  String get memoryAllocatedLabel;

  /// No description provided for @memoryUsedSummary.
  ///
  /// In zh, this message translates to:
  /// **'已占用 {used} / {total} GB（{percent}%）'**
  String memoryUsedSummary(String used, String total, String percent);

  /// No description provided for @memoryAllocatedSummary.
  ///
  /// In zh, this message translates to:
  /// **'将为游戏分配 {allocated} GB'**
  String memoryAllocatedSummary(String allocated);

  /// No description provided for @javaDownloadFetching.
  ///
  /// In zh, this message translates to:
  /// **'正在获取可用 Java 版本…'**
  String get javaDownloadFetching;

  /// No description provided for @javaDownloadRecommendedBadge.
  ///
  /// In zh, this message translates to:
  /// **'推荐 Java {version}'**
  String javaDownloadRecommendedBadge(int version);

  /// No description provided for @javaDownloadRecommendedHint.
  ///
  /// In zh, this message translates to:
  /// **'当前版本推荐'**
  String get javaDownloadRecommendedHint;

  /// No description provided for @javaDownloadStartBtn.
  ///
  /// In zh, this message translates to:
  /// **'开始下载'**
  String get javaDownloadStartBtn;

  /// No description provided for @javaFollowGlobal.
  ///
  /// In zh, this message translates to:
  /// **'跟随全局'**
  String get javaFollowGlobal;

  /// No description provided for @javaAutoSelect.
  ///
  /// In zh, this message translates to:
  /// **'自动选择'**
  String get javaAutoSelect;

  /// No description provided for @localGameImportTagLabel.
  ///
  /// In zh, this message translates to:
  /// **'版本标签'**
  String get localGameImportTagLabel;

  /// No description provided for @vsModsDropHint.
  ///
  /// In zh, this message translates to:
  /// **'松开鼠标即可将模组导入到「{tag}」'**
  String vsModsDropHint(String tag);

  /// No description provided for @settingDynamicBgStyleTitle.
  ///
  /// In zh, this message translates to:
  /// **'动态背景'**
  String get settingDynamicBgStyleTitle;

  /// No description provided for @settingDynamicBgStyleDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择全局动态背景纹理；关闭后只留底色，零重绘开销'**
  String get settingDynamicBgStyleDesc;

  /// No description provided for @settingDynamicBgStyleNone.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get settingDynamicBgStyleNone;

  /// No description provided for @settingDynamicBgStyleDriftingGrid.
  ///
  /// In zh, this message translates to:
  /// **'漂移网格'**
  String get settingDynamicBgStyleDriftingGrid;

  /// No description provided for @settingDynamicBgStyleHexLattice.
  ///
  /// In zh, this message translates to:
  /// **'蜂窝六边'**
  String get settingDynamicBgStyleHexLattice;

  /// No description provided for @settingDynamicBgStyleContourField.
  ///
  /// In zh, this message translates to:
  /// **'等高地形'**
  String get settingDynamicBgStyleContourField;

  /// No description provided for @settingDynamicBgStyleStarfieldDrift.
  ///
  /// In zh, this message translates to:
  /// **'轨道星尘'**
  String get settingDynamicBgStyleStarfieldDrift;

  /// No description provided for @settingDynamicBgMotionTitle.
  ///
  /// In zh, this message translates to:
  /// **'动态背景动效'**
  String get settingDynamicBgMotionTitle;

  /// No description provided for @settingDynamicBgMotionDesc.
  ///
  /// In zh, this message translates to:
  /// **'控制背景何时运动；仅切页动平时零后台重绘，切页时长与页面舞台同步'**
  String get settingDynamicBgMotionDesc;

  /// No description provided for @settingDynamicBgMotionContinuous.
  ///
  /// In zh, this message translates to:
  /// **'持续动态'**
  String get settingDynamicBgMotionContinuous;

  /// No description provided for @settingDynamicBgMotionTransition.
  ///
  /// In zh, this message translates to:
  /// **'仅切页动'**
  String get settingDynamicBgMotionTransition;

  /// No description provided for @settingDynamicBgMotionStill.
  ///
  /// In zh, this message translates to:
  /// **'静止'**
  String get settingDynamicBgMotionStill;

  /// No description provided for @homeMenuBgMotion.
  ///
  /// In zh, this message translates to:
  /// **'动态方式'**
  String get homeMenuBgMotion;

  /// No description provided for @defaultVersionFolderName.
  ///
  /// In zh, this message translates to:
  /// **'默认文件夹'**
  String get defaultVersionFolderName;

  /// No description provided for @defaultVersionCategoryName.
  ///
  /// In zh, this message translates to:
  /// **'默认分类'**
  String get defaultVersionCategoryName;

  /// No description provided for @versionSortRecentAdded.
  ///
  /// In zh, this message translates to:
  /// **'最近添加'**
  String get versionSortRecentAdded;

  /// No description provided for @versionSortRecentPlayed.
  ///
  /// In zh, this message translates to:
  /// **'最近游玩'**
  String get versionSortRecentPlayed;

  /// No description provided for @versionSortName.
  ///
  /// In zh, this message translates to:
  /// **'版本名称'**
  String get versionSortName;

  /// No description provided for @mindustrySortLatest.
  ///
  /// In zh, this message translates to:
  /// **'最新发布'**
  String get mindustrySortLatest;

  /// No description provided for @mindustrySortBuildAsc.
  ///
  /// In zh, this message translates to:
  /// **'版本号'**
  String get mindustrySortBuildAsc;

  /// No description provided for @mindustrySortName.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get mindustrySortName;

  /// No description provided for @launchSettingWindowTooSmall.
  ///
  /// In zh, this message translates to:
  /// **'窗口尺寸不能小于 320×160'**
  String get launchSettingWindowTooSmall;

  /// No description provided for @loaderBadgeRecommended.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get loaderBadgeRecommended;

  /// No description provided for @loaderBadgeCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前'**
  String get loaderBadgeCurrent;

  /// No description provided for @loaderBadgeInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已下载'**
  String get loaderBadgeInstalled;

  /// No description provided for @loaderBadgeDownload.
  ///
  /// In zh, this message translates to:
  /// **'需下载'**
  String get loaderBadgeDownload;

  /// No description provided for @loaderBadgeIncompatible.
  ///
  /// In zh, this message translates to:
  /// **'不兼容'**
  String get loaderBadgeIncompatible;

  /// No description provided for @loaderBadgeLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地文件'**
  String get loaderBadgeLocal;

  /// No description provided for @loaderUseSelected.
  ///
  /// In zh, this message translates to:
  /// **'使用此版本'**
  String get loaderUseSelected;

  /// No description provided for @loaderDownloadAndUse.
  ///
  /// In zh, this message translates to:
  /// **'下载并使用'**
  String get loaderDownloadAndUse;

  /// No description provided for @loaderRemoteEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未获取到远程版本，可重试或导入本地 .jar'**
  String get loaderRemoteEmpty;

  /// No description provided for @loaderSectionInstalled.
  ///
  /// In zh, this message translates to:
  /// **'本机已下载'**
  String get loaderSectionInstalled;

  /// No description provided for @loaderSectionRemote.
  ///
  /// In zh, this message translates to:
  /// **'在线可下载'**
  String get loaderSectionRemote;

  /// No description provided for @loaderModeVanilla.
  ///
  /// In zh, this message translates to:
  /// **'原版启动'**
  String get loaderModeVanilla;

  /// No description provided for @loaderModeCopper.
  ///
  /// In zh, this message translates to:
  /// **'Copper 模组加载器'**
  String get loaderModeCopper;

  /// No description provided for @loaderLocalJar.
  ///
  /// In zh, this message translates to:
  /// **'本地 jar'**
  String get loaderLocalJar;

  /// No description provided for @vsShortcutsCardSubDesktop.
  ///
  /// In zh, this message translates to:
  /// **'一键打开这个版本的各个数据文件夹'**
  String get vsShortcutsCardSubDesktop;

  /// No description provided for @vsShortcutsCardSubAndroid.
  ///
  /// In zh, this message translates to:
  /// **'把此版本固定到主屏幕，点它直接启动游戏'**
  String get vsShortcutsCardSubAndroid;

  /// No description provided for @vsCreateShortcutTitleDesktop.
  ///
  /// In zh, this message translates to:
  /// **'创建桌面快捷方式'**
  String get vsCreateShortcutTitleDesktop;

  /// No description provided for @vsCreateShortcutTitleAndroid.
  ///
  /// In zh, this message translates to:
  /// **'添加到主屏幕'**
  String get vsCreateShortcutTitleAndroid;

  /// No description provided for @vsVersionIconDescDesktop.
  ///
  /// In zh, this message translates to:
  /// **'启动器内与之后创建的桌面图标都用这张图'**
  String get vsVersionIconDescDesktop;

  /// No description provided for @vsVersionIconDescAndroid.
  ///
  /// In zh, this message translates to:
  /// **'启动器内与之后创建的主屏幕图标都用这张图'**
  String get vsVersionIconDescAndroid;

  /// No description provided for @versionSelectEmptyCategoryMsgDesktop.
  ///
  /// In zh, this message translates to:
  /// **'导入本地游戏，或添加一个已有游戏目录'**
  String get versionSelectEmptyCategoryMsgDesktop;

  /// No description provided for @versionSelectEmptyCategoryMsgMobile.
  ///
  /// In zh, this message translates to:
  /// **'下载新版本，或新建一个分类'**
  String get versionSelectEmptyCategoryMsgMobile;

  /// No description provided for @versionSelectRefreshCategory.
  ///
  /// In zh, this message translates to:
  /// **'刷新分类'**
  String get versionSelectRefreshCategory;

  /// No description provided for @versionSelectCategoryActions.
  ///
  /// In zh, this message translates to:
  /// **'分类操作'**
  String get versionSelectCategoryActions;

  /// No description provided for @versionSelectRenameCategory.
  ///
  /// In zh, this message translates to:
  /// **'重命名分类'**
  String get versionSelectRenameCategory;

  /// No description provided for @versionSelectDeleteCategory.
  ///
  /// In zh, this message translates to:
  /// **'删除分类'**
  String get versionSelectDeleteCategory;

  /// No description provided for @versionSelectCategoryTooltip.
  ///
  /// In zh, this message translates to:
  /// **'当前分类 {tag}，{count} 个版本，{liked} 个收藏；点按切换分类'**
  String versionSelectCategoryTooltip(String tag, int count, int liked);

  /// No description provided for @verSelRenameCategoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名分类'**
  String get verSelRenameCategoryTitle;

  /// No description provided for @verSelDeleteCategoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定要删除分类 [{tag}] ？'**
  String verSelDeleteCategoryTitle(String tag);

  /// No description provided for @verSelDeleteCategoryMsg.
  ///
  /// In zh, this message translates to:
  /// **'将移除该分类下的所有版本记录'**
  String get verSelDeleteCategoryMsg;

  /// No description provided for @launchSettingOptionsSubtitleDesktop.
  ///
  /// In zh, this message translates to:
  /// **'下载与导入游戏时的默认隔离、窗口大小与 Java 运行时'**
  String get launchSettingOptionsSubtitleDesktop;

  /// No description provided for @launchSettingOptionsSubtitleAndroid.
  ///
  /// In zh, this message translates to:
  /// **'下载与导入游戏时的默认隔离选项'**
  String get launchSettingOptionsSubtitleAndroid;

  /// No description provided for @launchSettingAdvancedSubtitleDesktop.
  ///
  /// In zh, this message translates to:
  /// **'显卡、Steam 唤醒与启动参数'**
  String get launchSettingAdvancedSubtitleDesktop;

  /// No description provided for @launchSettingAdvancedSubtitleAndroid.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端与 ART 后端的全局运行参数'**
  String get launchSettingAdvancedSubtitleAndroid;

  /// No description provided for @settingSectionLaunchSubDesktop.
  ///
  /// In zh, this message translates to:
  /// **'Java 运行时与默认启动参数'**
  String get settingSectionLaunchSubDesktop;

  /// No description provided for @settingSectionLaunchSubAndroid.
  ///
  /// In zh, this message translates to:
  /// **'版本隔离、游戏内存与后端选项'**
  String get settingSectionLaunchSubAndroid;

  /// No description provided for @settingSectionLauncherSubDesktop.
  ///
  /// In zh, this message translates to:
  /// **'主题外观、语言与窗口行为'**
  String get settingSectionLauncherSubDesktop;

  /// No description provided for @settingSectionLauncherSubAndroid.
  ///
  /// In zh, this message translates to:
  /// **'主题外观、语言与显示'**
  String get settingSectionLauncherSubAndroid;

  /// No description provided for @keyCaptureDefaultHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'键盘键、鼠标键、滚轮都可以'**
  String get keyCaptureDefaultHintDesktop;

  /// No description provided for @keyCaptureDefaultHintAndroid.
  ///
  /// In zh, this message translates to:
  /// **'当前环境仅支持部分外接键盘按键'**
  String get keyCaptureDefaultHintAndroid;

  /// No description provided for @keybindCaptureHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'键盘键、鼠标键、滚轮都可以；想取消请点下面的按钮'**
  String get keybindCaptureHintDesktop;

  /// No description provided for @keybindCaptureHintAndroid.
  ///
  /// In zh, this message translates to:
  /// **'当前环境仅支持部分外接键盘按键；想取消请点按下面按钮'**
  String get keybindCaptureHintAndroid;

  /// No description provided for @modDlReleasesHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'单击选择下载文件 · 右键更多操作'**
  String get modDlReleasesHintDesktop;

  /// No description provided for @modDlReleasesHintTouch.
  ///
  /// In zh, this message translates to:
  /// **'点按选择下载文件 · 长按更多操作'**
  String get modDlReleasesHintTouch;

  /// No description provided for @mapSectionHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'单击查详情 · 行尾直接下载'**
  String get mapSectionHintDesktop;

  /// No description provided for @mapSectionHintTouch.
  ///
  /// In zh, this message translates to:
  /// **'点按查详情 · 行尾直接下载'**
  String get mapSectionHintTouch;

  /// No description provided for @modListClickHintDesktop.
  ///
  /// In zh, this message translates to:
  /// **'单击查看版本与下载'**
  String get modListClickHintDesktop;

  /// No description provided for @modListClickHintTouch.
  ///
  /// In zh, this message translates to:
  /// **'点按查看版本与下载'**
  String get modListClickHintTouch;

  /// No description provided for @impGameUseImportGameDesktop.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体请用「导入游戏」或拖入启动器'**
  String get impGameUseImportGameDesktop;

  /// No description provided for @impGameUseImportGameMobile.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体请用「导入游戏」'**
  String get impGameUseImportGameMobile;

  /// No description provided for @cloudGapMsgDesktop.
  ///
  /// In zh, this message translates to:
  /// **'{target}的存档已经解到 {path}，但这份云包里还有本机没有的东西。'**
  String cloudGapMsgDesktop(String target, String path);

  /// No description provided for @cloudGapMsgMobile.
  ///
  /// In zh, this message translates to:
  /// **'{target}的存档已经解压完成，但这份云包里还有本机没有的东西。'**
  String cloudGapMsgMobile(String target);

  /// No description provided for @vsWrapperModeNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端（游戏 APK）'**
  String get vsWrapperModeNoticeTitle;

  /// No description provided for @vsWrapperModeNoticeText.
  ///
  /// In zh, this message translates to:
  /// **'当前通过 ART 后端（android-wrapper）直接运行游戏 APK，更省电且对反射/动态类加载模组兼容性更好；不支持 Copper Loader。'**
  String get vsWrapperModeNoticeText;

  /// No description provided for @vsAndroidJarNoticeTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端（游戏 JAR）'**
  String get vsAndroidJarNoticeTitle;

  /// No description provided for @vsAndroidJarNoticeText.
  ///
  /// In zh, this message translates to:
  /// **'当前通过 JVM 后端（JRE + android-bridge）运行游戏 JAR，性能更好，兼容普通原版模组并支持 Copper Loader；仅依赖反射或动态类加载的模组需要专门的 Copper 模组适配。'**
  String get vsAndroidJarNoticeText;

  /// No description provided for @verSelAndroidPickAppTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择手机上已安装的游戏'**
  String get verSelAndroidPickAppTitle;

  /// No description provided for @verSelAndroidPickAppSub.
  ///
  /// In zh, this message translates to:
  /// **'检测到多个 Mindustry 客户端，点选要导入的版本，或直接从文件选择本地 APK'**
  String get verSelAndroidPickAppSub;

  /// No description provided for @verSelAndroidImportApkModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择导入方式'**
  String get verSelAndroidImportApkModeTitle;

  /// No description provided for @verSelAndroidImportApkModeMsg.
  ///
  /// In zh, this message translates to:
  /// **'检测到「{name}」（{pkg}）。\n• 直接导入 APK（推荐）：抽取本机 APK 到独立隔离实例，免下载本体、原生 ART 直跑（支持原版与 X 端）。\n• 仅导入存档（内置 JVM）：下载对应桌面版 .jar 走 Android 桥（支持 CopperLoader）。'**
  String verSelAndroidImportApkModeMsg(String name, String pkg);

  /// No description provided for @verSelAndroidImportApkBtn.
  ///
  /// In zh, this message translates to:
  /// **'直接导入 APK（推荐）'**
  String get verSelAndroidImportApkBtn;

  /// No description provided for @verSelAndroidImportBridgeBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载桌面版并导存档'**
  String get verSelAndroidImportBridgeBtn;

  /// No description provided for @verSelAndroidPickLocalApkBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择本地 APK 文件'**
  String get verSelAndroidPickLocalApkBtn;

  /// No description provided for @verSelAndroidSplitApkHint.
  ///
  /// In zh, this message translates to:
  /// **'该应用为商店分包（Split APK），直接抽取可能缺少原生库，建议选择本地完整 APK 或下载桌面版'**
  String get verSelAndroidSplitApkHint;

  /// No description provided for @verSelAndroidExtractingApk.
  ///
  /// In zh, this message translates to:
  /// **'正在提取已安装的 APK，请稍候…'**
  String get verSelAndroidExtractingApk;

  /// No description provided for @verSelAndroidExtractFailed.
  ///
  /// In zh, this message translates to:
  /// **'提取已安装 APK 失败，请确认应用未被卸载或改选本地 APK 文件'**
  String get verSelAndroidExtractFailed;

  /// No description provided for @verSelAndroidMigrateSavePromptTitle.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {tag}'**
  String verSelAndroidMigrateSavePromptTitle(String tag);

  /// No description provided for @verSelAndroidMigrateSavePromptMsg.
  ///
  /// In zh, this message translates to:
  /// **'APK 已导入为独立隔离版本，是否顺带迁移该游戏的本地存档？'**
  String get verSelAndroidMigrateSavePromptMsg;

  /// No description provided for @verSelAndroidMigrateSaveBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入存档'**
  String get verSelAndroidMigrateSaveBtn;

  /// No description provided for @verSelAndroidSkipBtn.
  ///
  /// In zh, this message translates to:
  /// **'暂不导入'**
  String get verSelAndroidSkipBtn;

  /// No description provided for @vsBodyFormatTitle.
  ///
  /// In zh, this message translates to:
  /// **'本体文件类型'**
  String get vsBodyFormatTitle;

  /// No description provided for @vsBodyFormatApkValue.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端（APK）'**
  String get vsBodyFormatApkValue;

  /// No description provided for @vsBodyFormatJarValue.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端（JAR）'**
  String get vsBodyFormatJarValue;

  /// No description provided for @vsBodyFormatApkDesc.
  ///
  /// In zh, this message translates to:
  /// **'使用 android-wrapper 运行 APK，省电且兼容反射类模组'**
  String get vsBodyFormatApkDesc;

  /// No description provided for @vsBodyFormatJarDesc.
  ///
  /// In zh, this message translates to:
  /// **'使用 android-bridge 运行桌面版 JAR，支持 Copper 模组与 ANGLE'**
  String get vsBodyFormatJarDesc;

  /// No description provided for @vsConvertFormatBtn.
  ///
  /// In zh, this message translates to:
  /// **'转换文件类型'**
  String get vsConvertFormatBtn;

  /// No description provided for @vsBackendRuntimeCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端运行时'**
  String get vsBackendRuntimeCardTitle;

  /// No description provided for @vsBackendRuntimeCardSub.
  ///
  /// In zh, this message translates to:
  /// **'当前实例的运行后端与本体类型，可原地切换并保留存档与云绑定'**
  String get vsBackendRuntimeCardSub;

  /// No description provided for @vsSwitchBackendRuntimeBtn.
  ///
  /// In zh, this message translates to:
  /// **'切换运行时'**
  String get vsSwitchBackendRuntimeBtn;

  /// No description provided for @vsConvertToApkTitle.
  ///
  /// In zh, this message translates to:
  /// **'转换为 APK（ART 直跑）'**
  String get vsConvertToApkTitle;

  /// No description provided for @vsConvertToApkMsg.
  ///
  /// In zh, this message translates to:
  /// **'手机端推荐使用 APK（ART 直跑），存档、配置与云存档绑定都会原样保留。\n目前暂未接入在线 APK 获取源，可从手机已安装游戏提取或选择本地 APK 文件。'**
  String get vsConvertToApkMsg;

  /// No description provided for @vsConvertToApkCopperWarn.
  ///
  /// In zh, this message translates to:
  /// **'当前版本正在使用 CopperLoader，转换为 APK 后将自动切回原版启动（CopperLoader 需安卓桥 + JAR）。'**
  String get vsConvertToApkCopperWarn;

  /// No description provided for @vsConvertReuseLibraryApkBtn.
  ///
  /// In zh, this message translates to:
  /// **'复用本体库 APK'**
  String get vsConvertReuseLibraryApkBtn;

  /// No description provided for @vsConvertExtractInstalledApkBtn.
  ///
  /// In zh, this message translates to:
  /// **'提取已安装 APK'**
  String get vsConvertExtractInstalledApkBtn;

  /// No description provided for @vsConvertPickLocalApkBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择本地 APK'**
  String get vsConvertPickLocalApkBtn;

  /// No description provided for @vsConvertToJarTitle.
  ///
  /// In zh, this message translates to:
  /// **'转换为 JAR（安卓桥）'**
  String get vsConvertToJarTitle;

  /// No description provided for @vsConvertToJarMsg.
  ///
  /// In zh, this message translates to:
  /// **'转换为桌面版 .jar 后可经安卓桥运行并支持 CopperLoader，当前版本的存档、配置与云存档绑定都会保留。'**
  String get vsConvertToJarMsg;

  /// No description provided for @vsConvertReuseLibraryJarBtn.
  ///
  /// In zh, this message translates to:
  /// **'复用本体库 JAR'**
  String get vsConvertReuseLibraryJarBtn;

  /// No description provided for @vsConvertDownloadJarBtn.
  ///
  /// In zh, this message translates to:
  /// **'在线下载对应 JAR'**
  String get vsConvertDownloadJarBtn;

  /// No description provided for @vsConvertPickLocalJarBtn.
  ///
  /// In zh, this message translates to:
  /// **'选择本地 JAR'**
  String get vsConvertPickLocalJarBtn;

  /// No description provided for @vsConvertSuccessApkToast.
  ///
  /// In zh, this message translates to:
  /// **'已转换为 APK（ART 直跑）'**
  String get vsConvertSuccessApkToast;

  /// No description provided for @vsConvertSuccessJarToast.
  ///
  /// In zh, this message translates to:
  /// **'已转换为 JAR（安卓桥）'**
  String get vsConvertSuccessJarToast;

  /// No description provided for @vsConvertFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'转换文件类型失败'**
  String get vsConvertFailedTitle;

  /// No description provided for @vsConvertNoInstalledApkToast.
  ///
  /// In zh, this message translates to:
  /// **'未检测到手机上已安装的 Mindustry 应用，请选择本地 APK 文件'**
  String get vsConvertNoInstalledApkToast;

  /// No description provided for @vsLoaderRequiresBridgeMsg.
  ///
  /// In zh, this message translates to:
  /// **'当前版本为 APK（ART 后端），不支持 Copper 模组加载器。请先在「启动 → 后端运行时」切换为 JVM 后端（JAR）后再启用。'**
  String get vsLoaderRequiresBridgeMsg;

  /// No description provided for @cloudBodyFormatTagged.
  ///
  /// In zh, this message translates to:
  /// **'云存档标记：{format}'**
  String cloudBodyFormatTagged(String format);

  /// No description provided for @cloudBodyFormatUntagged.
  ///
  /// In zh, this message translates to:
  /// **'云存档未标记文件类型'**
  String get cloudBodyFormatUntagged;

  /// No description provided for @cloudPullFormatTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择同步文件类型'**
  String get cloudPullFormatTitle;

  /// No description provided for @cloudPullFormatRecommendApk.
  ///
  /// In zh, this message translates to:
  /// **'同步默认使用云存档标记的文件类型，你也可以在此转换。手机端推荐使用 APK（ART 直跑）；如需使用 CopperLoader 则需要 JAR（安卓桥）。'**
  String get cloudPullFormatRecommendApk;

  /// No description provided for @cloudPullFormatRequiresBridge.
  ///
  /// In zh, this message translates to:
  /// **'该云存档标记使用了 CopperLoader，手机端必须通过安卓桥（JAR）运行；默认按 JAR 同步。'**
  String get cloudPullFormatRequiresBridge;

  /// No description provided for @cloudPullFormatApkNoSourceHint.
  ///
  /// In zh, this message translates to:
  /// **'提示：目前暂未接入在线 APK 获取源；如本体库内暂无匹配 APK，下一步可从手机已安装游戏提取、选择本地 APK，或改用 JAR 自动下载。'**
  String get cloudPullFormatApkNoSourceHint;

  /// No description provided for @cloudPullFormatApkLibraryReady.
  ///
  /// In zh, this message translates to:
  /// **'本体库中已有可用 APK，将直接复用并同步云存档。'**
  String get cloudPullFormatApkLibraryReady;

  /// No description provided for @cloudPullFormatOptionApk.
  ///
  /// In zh, this message translates to:
  /// **'APK（ART 推荐）'**
  String get cloudPullFormatOptionApk;

  /// No description provided for @cloudPullFormatOptionJar.
  ///
  /// In zh, this message translates to:
  /// **'JAR（安卓桥）'**
  String get cloudPullFormatOptionJar;

  /// No description provided for @cloudPullApkSourceTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 APK 来源'**
  String get cloudPullApkSourceTitle;

  /// No description provided for @cloudPullApkSourceMsg.
  ///
  /// In zh, this message translates to:
  /// **'目前暂未接入在线 APK 获取源，且本体库中暂无 {release} 的 APK。可从手机已安装游戏提取、选择本地 APK，或转换为 JAR（安卓桥）自动下载。'**
  String cloudPullApkSourceMsg(String release);

  /// No description provided for @cloudPullSwitchToJarBtn.
  ///
  /// In zh, this message translates to:
  /// **'改用 JAR 自动下载'**
  String get cloudPullSwitchToJarBtn;

  /// No description provided for @cloudGapMobileApkHint.
  ///
  /// In zh, this message translates to:
  /// **'手机端推荐使用 APK（ART 直跑）；目前暂未接入在线 APK 获取源，可直接点「装游戏版本」先按 JAR（安卓桥）下载，或在版本页导入本地/已安装 APK'**
  String get cloudGapMobileApkHint;

  /// No description provided for @cloudGapMobileCopperHint.
  ///
  /// In zh, this message translates to:
  /// **'该云存档使用了 CopperLoader，手机端需通过 JAR（安卓桥）运行，点「装游戏版本」即可下载对应桌面版 .jar'**
  String get cloudGapMobileCopperHint;

  /// No description provided for @cloudPullFormatDesktopOrigin.
  ///
  /// In zh, this message translates to:
  /// **'该云存档由桌面端上传（原版 JAR）；手机端默认推荐 APK（ART 直跑），也可以在此切换为 JAR（安卓桥）。'**
  String get cloudPullFormatDesktopOrigin;

  /// No description provided for @cloudApkCopperMismatchTitle.
  ///
  /// In zh, this message translates to:
  /// **'云存档已启用 CopperLoader'**
  String get cloudApkCopperMismatchTitle;

  /// No description provided for @cloudApkCopperMismatchText.
  ///
  /// In zh, this message translates to:
  /// **'当前版本为 APK（ART 后端），无法加载 Copper 模组加载器与 Copper 模组。请前往「启动 → 后端运行时」切换为 JVM 后端（JAR），存档与云绑定会原样保留。'**
  String get cloudApkCopperMismatchText;

  /// No description provided for @cloudBodyFormatDesktopJar.
  ///
  /// In zh, this message translates to:
  /// **'桌面 JAR'**
  String get cloudBodyFormatDesktopJar;

  /// No description provided for @launchLegacyUnisolatedTitle.
  ///
  /// In zh, this message translates to:
  /// **'无法为该版本隔离'**
  String get launchLegacyUnisolatedTitle;

  /// No description provided for @launchLegacyUnisolatedContent.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 在当前平台不支持隔离数据目录，无法与默认存档分开存放。启动后会直接读写共享默认存档，可能造成现有存档损坏或版本不兼容；建议先备份存档后再继续。'**
  String launchLegacyUnisolatedContent(String tag);

  /// No description provided for @launchLegacyUnisolatedConfirm.
  ///
  /// In zh, this message translates to:
  /// **'仍然启动'**
  String get launchLegacyUnisolatedConfirm;

  /// No description provided for @launchLegacySharedSavesTitle.
  ///
  /// In zh, this message translates to:
  /// **'共享存档风险警告'**
  String get launchLegacySharedSavesTitle;

  /// No description provided for @launchLegacySharedSavesContent.
  ///
  /// In zh, this message translates to:
  /// **'[{tag}] 是较老的版本，且当前未开启版本隔离。启动后会直接读写默认共享存档，可能导致现有存档损坏或版本不兼容；建议先开启版本隔离，或备份存档后再继续。'**
  String launchLegacySharedSavesContent(String tag);

  /// No description provided for @vsIsolationForced.
  ///
  /// In zh, this message translates to:
  /// **'已强制隔离'**
  String get vsIsolationForced;

  /// No description provided for @vsIsolationForcedDesc.
  ///
  /// In zh, this message translates to:
  /// **'BE 与 Copper 版本强制使用独立数据目录，避免污染原版共享存档'**
  String get vsIsolationForcedDesc;

  /// No description provided for @launchSharedUpgradeTitle.
  ///
  /// In zh, this message translates to:
  /// **'升级共享存档？'**
  String get launchSharedUpgradeTitle;

  /// No description provided for @launchSharedUpgradeContent.
  ///
  /// In zh, this message translates to:
  /// **'默认共享数据目录当前由 {recordedMajor} 使用，使用 [{tag}]（{currentMajor}）未隔离启动会迁移战役区块并升级存档格式，之后退回旧版本可能无法读取。如果只是体验新版，建议直接开启版本隔离启动。'**
  String launchSharedUpgradeContent(
    String recordedMajor,
    String tag,
    String currentMajor,
  );

  /// No description provided for @launchSharedUpgradeContinue.
  ///
  /// In zh, this message translates to:
  /// **'升级共享目录并启动'**
  String get launchSharedUpgradeContinue;

  /// No description provided for @launchSharedIsolateAndLaunch.
  ///
  /// In zh, this message translates to:
  /// **'开启隔离并启动'**
  String get launchSharedIsolateAndLaunch;

  /// No description provided for @launchLegacySharedSavesWithMaxContent.
  ///
  /// In zh, this message translates to:
  /// **'默认共享数据目录已由更高版本（{recordedMajor}）使用，[{tag}] 当前未开启版本隔离。直接启动可能损坏现有共享存档或引发版本不兼容；建议开启版本隔离后再启动。'**
  String launchLegacySharedSavesWithMaxContent(
    String recordedMajor,
    String tag,
  );

  /// No description provided for @aboutAutoUpdateTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动检查更新'**
  String get aboutAutoUpdateTitle;

  /// No description provided for @aboutAutoUpdateSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'启动时按所选通道及更稳定通道自动检查新版本'**
  String get aboutAutoUpdateSubtitle;

  /// No description provided for @aboutAutoUpdateModeEvery.
  ///
  /// In zh, this message translates to:
  /// **'每次更新都提醒'**
  String get aboutAutoUpdateModeEvery;

  /// No description provided for @aboutAutoUpdateModeEveryDesc.
  ///
  /// In zh, this message translates to:
  /// **'所选通道及更稳定通道发布任意新版本时提醒'**
  String get aboutAutoUpdateModeEveryDesc;

  /// No description provided for @aboutAutoUpdateModeMajor.
  ///
  /// In zh, this message translates to:
  /// **'重要版本更新'**
  String get aboutAutoUpdateModeMajor;

  /// No description provided for @aboutAutoUpdateModeMajorDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅在更新日志标明重要更新或更新篇幅较长时提醒（含严重 Bug 修复）'**
  String get aboutAutoUpdateModeMajorDesc;

  /// No description provided for @aboutAutoUpdateModeCritical.
  ///
  /// In zh, this message translates to:
  /// **'仅严重 Bug 修复'**
  String get aboutAutoUpdateModeCritical;

  /// No description provided for @aboutAutoUpdateModeCriticalDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅在更新日志明确标明严重 Bug 修复、安全或紧急修复时提醒'**
  String get aboutAutoUpdateModeCriticalDesc;

  /// No description provided for @aboutAutoUpdateModeOff.
  ///
  /// In zh, this message translates to:
  /// **'不提醒'**
  String get aboutAutoUpdateModeOff;

  /// No description provided for @aboutAutoUpdateModeOffDesc.
  ///
  /// In zh, this message translates to:
  /// **'关闭启动自动检查，仅在手动点击「检查更新」时查询'**
  String get aboutAutoUpdateModeOffDesc;

  /// No description provided for @aboutAutoUpdateSnoozedNotice.
  ///
  /// In zh, this message translates to:
  /// **'已暂停自动更新提醒至 {date}（期间即使有新版本也不会提醒）'**
  String aboutAutoUpdateSnoozedNotice(String date);

  /// No description provided for @aboutAutoUpdateResumeNow.
  ///
  /// In zh, this message translates to:
  /// **'立即恢复'**
  String get aboutAutoUpdateResumeNow;

  /// No description provided for @updateAutoPromptTitle.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本'**
  String get updateAutoPromptTitle;

  /// No description provided for @updateBadgeMajor.
  ///
  /// In zh, this message translates to:
  /// **'重要更新'**
  String get updateBadgeMajor;

  /// No description provided for @updateBadgeCritical.
  ///
  /// In zh, this message translates to:
  /// **'严重修复'**
  String get updateBadgeCritical;

  /// No description provided for @updateAutoNextTime.
  ///
  /// In zh, this message translates to:
  /// **'下次一定'**
  String get updateAutoNextTime;

  /// No description provided for @updateAutoUpdateNow.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get updateAutoUpdateNow;

  /// No description provided for @updateAutoSnoozeMenu.
  ///
  /// In zh, this message translates to:
  /// **'不再提醒'**
  String get updateAutoSnoozeMenu;

  /// No description provided for @updateAutoSnoozeDays.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天内不再提醒'**
  String updateAutoSnoozeDays(int days);

  /// No description provided for @updateAutoSnoozeNever.
  ///
  /// In zh, this message translates to:
  /// **'永不（关闭自动检查）'**
  String get updateAutoSnoozeNever;

  /// No description provided for @updateAutoBackgroundStarted.
  ///
  /// In zh, this message translates to:
  /// **'已转入后台下载更新，可在任务列表查看进度'**
  String get updateAutoBackgroundStarted;

  /// No description provided for @updateAutoSnoozedToast.
  ///
  /// In zh, this message translates to:
  /// **'已暂停自动更新提醒 {days} 天'**
  String updateAutoSnoozedToast(int days);

  /// No description provided for @updateAutoDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已关闭自动检查更新，可在「启动器设置」中重新开启'**
  String get updateAutoDisabledToast;

  /// No description provided for @launchSettingMemorySubtitleAndroid.
  ///
  /// In zh, this message translates to:
  /// **'仅对 JVM 后端（JAR）生效；自动分配会按可用内存和模组大小估算'**
  String get launchSettingMemorySubtitleAndroid;

  /// No description provided for @launchSettingBridgeRendererTitle.
  ///
  /// In zh, this message translates to:
  /// **'渲染模式'**
  String get launchSettingBridgeRendererTitle;

  /// No description provided for @launchSettingBridgeRendererDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择 OpenGL ES 版本（自动 / GL3 / GL2）；自动将交由系统按设备能力选择'**
  String get launchSettingBridgeRendererDesc;

  /// No description provided for @launchSettingBridgeLogcatTitle.
  ///
  /// In zh, this message translates to:
  /// **'输出到系统日志'**
  String get launchSettingBridgeLogcatTitle;

  /// No description provided for @launchSettingBridgeLogcatDesc.
  ///
  /// In zh, this message translates to:
  /// **'同时将启动与游戏日志输出到 Android 系统日志（logcat），默认关闭'**
  String get launchSettingBridgeLogcatDesc;

  /// No description provided for @launchSettingBridgeExtraArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'附加启动参数'**
  String get launchSettingBridgeExtraArgsTitle;

  /// No description provided for @launchSettingBridgeExtraArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅高级排查使用，附加给安卓桥接的额外参数；留空不附加'**
  String get launchSettingBridgeExtraArgsDesc;

  /// No description provided for @launchSettingArtDebugTitle.
  ///
  /// In zh, this message translates to:
  /// **'APK 启动调试日志'**
  String get launchSettingArtDebugTitle;

  /// No description provided for @launchSettingArtDebugDesc.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏 APK 时输出更详细的诊断日志'**
  String get launchSettingArtDebugDesc;

  /// No description provided for @launchSettingMobileRuntimeSummary.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端：{artState} · JVM 后端：{jvmState}（{size}）'**
  String launchSettingMobileRuntimeSummary(
    String artState,
    String jvmState,
    String size,
  );

  /// No description provided for @mrArtBackendStatus.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端状态'**
  String get mrArtBackendStatus;

  /// No description provided for @mrJvmBackendStatus.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端状态'**
  String get mrJvmBackendStatus;

  /// No description provided for @mrInstallArtBtn.
  ///
  /// In zh, this message translates to:
  /// **'补齐 ART 后端'**
  String get mrInstallArtBtn;

  /// No description provided for @mrInstalledVersionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get mrInstalledVersionsTitle;

  /// No description provided for @mrDeleteVersionConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除 {name}？'**
  String mrDeleteVersionConfirmTitle(String name);

  /// No description provided for @mrDeleteVersionConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'删除后随时可以重新下载或从本地导入。'**
  String get mrDeleteVersionConfirmMsg;

  /// No description provided for @mrDeletedVersionToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除 {name}'**
  String mrDeletedVersionToast(String name);

  /// No description provided for @mrImportJreBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入 JRE 压缩包'**
  String get mrImportJreBtn;

  /// No description provided for @mrImportJreSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 JRE：{ver}'**
  String mrImportJreSuccess(String ver);

  /// No description provided for @mrImportJreFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入 JRE 失败'**
  String get mrImportJreFailed;

  /// No description provided for @mrImportBridgeBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入本地 bridge.jar'**
  String get mrImportBridgeBtn;

  /// No description provided for @mrImportBridgeSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 android-bridge：{tag}'**
  String mrImportBridgeSuccess(String tag);

  /// No description provided for @mrImportBridgeFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入 android-bridge 失败'**
  String get mrImportBridgeFailed;

  /// No description provided for @mrWrapperVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新或钉住某个版本'**
  String get mrWrapperVersionDesc;

  /// No description provided for @mrImportWrapperBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入本地 loader-wrapper.jar'**
  String get mrImportWrapperBtn;

  /// No description provided for @mrImportWrapperSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 loader-wrapper：{ver}'**
  String mrImportWrapperSuccess(String ver);

  /// No description provided for @mrImportWrapperFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入 loader-wrapper 失败'**
  String get mrImportWrapperFailed;

  /// No description provided for @mrLoaderTitle.
  ///
  /// In zh, this message translates to:
  /// **'Copper 模组加载器'**
  String get mrLoaderTitle;

  /// No description provided for @mrLoaderSub.
  ///
  /// In zh, this message translates to:
  /// **'运行 Copper 模组时使用的加载器，不装 Copper 模组时无需安装'**
  String get mrLoaderSub;

  /// No description provided for @mrLoaderCaption.
  ///
  /// In zh, this message translates to:
  /// **'多个游戏版本共用这里的 Copper Loader；原版 JAR 不需要装。'**
  String get mrLoaderCaption;

  /// No description provided for @mrLoaderCount.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {count} 个版本'**
  String mrLoaderCount(int count);

  /// No description provided for @mrLoaderRemoteTitle.
  ///
  /// In zh, this message translates to:
  /// **'可下载版本'**
  String get mrLoaderRemoteTitle;

  /// No description provided for @mrLoaderRemoteDesc.
  ///
  /// In zh, this message translates to:
  /// **'从 MDTCopper/loader 下载到本地加载器库'**
  String get mrLoaderRemoteDesc;

  /// No description provided for @mrLoaderDownloadBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载版本'**
  String get mrLoaderDownloadBtn;

  /// No description provided for @mrLoaderImportBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入本地 Copper 模组加载器 JAR'**
  String get mrLoaderImportBtn;

  /// No description provided for @mrLoaderImportSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 Copper 模组加载器：{ver}'**
  String mrLoaderImportSuccess(String ver);

  /// No description provided for @mrLoaderImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入本地 Copper 模组加载器失败'**
  String get mrLoaderImportFailed;

  /// No description provided for @mrNativeLibsTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏原生库缓存'**
  String get mrNativeLibsTitle;

  /// No description provided for @mrNativeLibsSub.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端运行桌面版 JAR 时所需的安卓原生动态库，首次启动对应版本时会自动获取并缓存'**
  String get mrNativeLibsSub;

  /// No description provided for @mrNativeLibsStatus.
  ///
  /// In zh, this message translates to:
  /// **'已缓存 {count} 个版本 · {size}'**
  String mrNativeLibsStatus(int count, String size);

  /// No description provided for @mrNativeLibsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无缓存，首次启动 JAR 时自动下载'**
  String get mrNativeLibsEmpty;

  /// No description provided for @mrNativeLibsCaption.
  ///
  /// In zh, this message translates to:
  /// **'不同 Mindustry 版本对应各自的 Arc / GDX 原生库；原生库异常时可清理重下。'**
  String get mrNativeLibsCaption;

  /// No description provided for @mrClearNativeLibsBtn.
  ///
  /// In zh, this message translates to:
  /// **'清理安卓移动库缓存'**
  String get mrClearNativeLibsBtn;

  /// No description provided for @mrClearNativeLibsConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'清理游戏安卓移动库缓存？'**
  String get mrClearNativeLibsConfirmTitle;

  /// No description provided for @mrClearNativeLibsConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'将删除已缓存的 Arc / GDX 原生库（共 {size}），下次启动游戏 JAR 时会按版本自动重新拉取。'**
  String mrClearNativeLibsConfirmMsg(String size);

  /// No description provided for @mrClearNativeLibsToast.
  ///
  /// In zh, this message translates to:
  /// **'已清理安卓移动库缓存'**
  String get mrClearNativeLibsToast;

  /// No description provided for @vsBridgeRendererDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择 OpenGL ES 版本（自动 / GL3 / GL2），默认跟随全局设置'**
  String get vsBridgeRendererDesc;

  /// No description provided for @vsBridgeLogcatDesc.
  ///
  /// In zh, this message translates to:
  /// **'控制此版本是否把日志输出到 Android logcat'**
  String get vsBridgeLogcatDesc;

  /// No description provided for @vsBridgeExtraArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅高级排查使用，留空则跟随全局设置'**
  String get vsBridgeExtraArgsDesc;

  /// No description provided for @vsAndroidJreDesc.
  ///
  /// In zh, this message translates to:
  /// **'指定此版本使用的 JRE（含自定义变体）；默认跟随全局设置'**
  String get vsAndroidJreDesc;

  /// No description provided for @vsArtCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端选项'**
  String get vsArtCardTitle;

  /// No description provided for @vsArtCardSub.
  ///
  /// In zh, this message translates to:
  /// **'调试日志与运行缓存'**
  String get vsArtCardSub;

  /// No description provided for @vsArtDebugTitle.
  ///
  /// In zh, this message translates to:
  /// **'调试日志'**
  String get vsArtDebugTitle;

  /// No description provided for @vsArtDebugDesc.
  ///
  /// In zh, this message translates to:
  /// **'控制此版本启动 APK 时是否输出详细诊断日志，默认跟随全局设置'**
  String get vsArtDebugDesc;

  /// No description provided for @vsArtCacheTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 运行缓存'**
  String get vsArtCacheTitle;

  /// No description provided for @vsArtCacheDesc.
  ///
  /// In zh, this message translates to:
  /// **'APK 解包与优化缓存（当前 {size}），清理不影响存档与模组'**
  String vsArtCacheDesc(String size);

  /// No description provided for @vsArtClearCacheBtn.
  ///
  /// In zh, this message translates to:
  /// **'清理缓存'**
  String get vsArtClearCacheBtn;

  /// No description provided for @vsArtClearCacheToast.
  ///
  /// In zh, this message translates to:
  /// **'已清理 ART 运行缓存'**
  String get vsArtClearCacheToast;

  /// No description provided for @bridgeGlModeAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get bridgeGlModeAuto;

  /// No description provided for @launchSettingBridgeAngleTitle.
  ///
  /// In zh, this message translates to:
  /// **'使用 ANGLE 渲染'**
  String get launchSettingBridgeAngleTitle;

  /// No description provided for @launchSettingBridgeAngleDesc.
  ///
  /// In zh, this message translates to:
  /// **'将 OpenGL ES 调用转译至 Vulkan 或系统驱动，可改善部分设备的渲染异常'**
  String get launchSettingBridgeAngleDesc;

  /// No description provided for @launchSettingBridgeAnglePathTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义 ANGLE 库目录'**
  String get launchSettingBridgeAnglePathTitle;

  /// No description provided for @launchSettingBridgeAnglePathDesc.
  ///
  /// In zh, this message translates to:
  /// **'指定自定义 ANGLE 图形库所在目录；留空则不指定外部目录'**
  String get launchSettingBridgeAnglePathDesc;

  /// No description provided for @launchSettingBridgeAnglePathHint.
  ///
  /// In zh, this message translates to:
  /// **'留空不使用自定义目录'**
  String get launchSettingBridgeAnglePathHint;

  /// No description provided for @launchSettingBridgeNoJvmArgsTitle.
  ///
  /// In zh, this message translates to:
  /// **'禁用默认 JVM 调优参数'**
  String get launchSettingBridgeNoJvmArgsTitle;

  /// No description provided for @launchSettingBridgeNoJvmArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'关闭内置的默认垃圾回收与内存预分配等调优参数，仅保留自定义参数'**
  String get launchSettingBridgeNoJvmArgsDesc;

  /// No description provided for @launchSettingBridgeLogLevelTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端日志级别'**
  String get launchSettingBridgeLogLevelTitle;

  /// No description provided for @launchSettingBridgeLogLevelDesc.
  ///
  /// In zh, this message translates to:
  /// **'标准仅记录常规信息；调试包含游戏调试输出；详细记录完整运行日志'**
  String get launchSettingBridgeLogLevelDesc;

  /// No description provided for @bridgeLogLevelNormal.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get bridgeLogLevelNormal;

  /// No description provided for @bridgeLogLevelDebug.
  ///
  /// In zh, this message translates to:
  /// **'调试'**
  String get bridgeLogLevelDebug;

  /// No description provided for @bridgeLogLevelVerbose.
  ///
  /// In zh, this message translates to:
  /// **'详细'**
  String get bridgeLogLevelVerbose;

  /// No description provided for @vsBridgeAngleDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择此版本使用的 ANGLE 图形库，默认跟随全局设置'**
  String get vsBridgeAngleDesc;

  /// No description provided for @vsBridgeAnglePathDesc.
  ///
  /// In zh, this message translates to:
  /// **'填写自定义 ANGLE 图形库所在目录，留空则跟随全局设置'**
  String get vsBridgeAnglePathDesc;

  /// No description provided for @vsBridgeNoJvmArgsDesc.
  ///
  /// In zh, this message translates to:
  /// **'控制此版本是否关闭内置默认 JVM 调优参数，默认跟随全局设置'**
  String get vsBridgeNoJvmArgsDesc;

  /// No description provided for @vsBridgeLogLevelDesc.
  ///
  /// In zh, this message translates to:
  /// **'设置此版本的运行日志详细程度，默认跟随全局设置'**
  String get vsBridgeLogLevelDesc;

  /// No description provided for @commonRename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get commonRename;

  /// No description provided for @mrImportJreDirBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入 JRE 目录'**
  String get mrImportJreDirBtn;

  /// No description provided for @mrJreNameDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'命名 JRE'**
  String get mrJreNameDialogTitle;

  /// No description provided for @mrJreNameDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'起个名字方便区分同版本的不同变体，如 jbr-21、openjdk-21。'**
  String get mrJreNameDialogMsg;

  /// No description provided for @mrJreNameDialogHint.
  ///
  /// In zh, this message translates to:
  /// **'例如 jbr-21、openjdk-21'**
  String get mrJreNameDialogHint;

  /// No description provided for @mrRenameJreTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名 JRE'**
  String get mrRenameJreTitle;

  /// No description provided for @mrRenameJreSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已重命名为 {name}'**
  String mrRenameJreSuccess(String name);

  /// No description provided for @mrRenameJreFailed.
  ///
  /// In zh, this message translates to:
  /// **'重命名失败，名称不可用或已存在'**
  String get mrRenameJreFailed;

  /// No description provided for @mrAngleTitle.
  ///
  /// In zh, this message translates to:
  /// **'ANGLE 图形库'**
  String get mrAngleTitle;

  /// No description provided for @mrAngleSub.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端可选图形库（需包含 libEGL 与 libGLESv2），导入后可在高级选项或版本设置中启用'**
  String get mrAngleSub;

  /// No description provided for @mrAngleEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未导入自定义库'**
  String get mrAngleEmpty;

  /// No description provided for @mrAngleSummary.
  ///
  /// In zh, this message translates to:
  /// **'{count} 份 · 共 {size}'**
  String mrAngleSummary(String count, String size);

  /// No description provided for @mrAngleEntrySub.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个 .so · {size}'**
  String mrAngleEntrySub(String count, String size);

  /// No description provided for @mrAngleCaption.
  ///
  /// In zh, this message translates to:
  /// **'支持 zip / apk / tar.xz / tar.gz 或已解压目录，需包含 libEGL 与 libGLESv2 动态库；导入后可在下方高级选项或版本设置中选用。'**
  String get mrAngleCaption;

  /// No description provided for @mrImportAngleArchiveBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入 ANGLE 压缩包'**
  String get mrImportAngleArchiveBtn;

  /// No description provided for @mrImportAngleDirBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入 ANGLE 目录'**
  String get mrImportAngleDirBtn;

  /// No description provided for @mrAngleNameDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'命名 ANGLE 库'**
  String get mrAngleNameDialogTitle;

  /// No description provided for @mrAngleNameDialogMsg.
  ///
  /// In zh, this message translates to:
  /// **'起个名字方便区分不同版本，如 angle-arm64、angle-vk。'**
  String get mrAngleNameDialogMsg;

  /// No description provided for @mrAngleNameDialogHint.
  ///
  /// In zh, this message translates to:
  /// **'例如 angle-arm64、angle-vk'**
  String get mrAngleNameDialogHint;

  /// No description provided for @mrRenameAngleTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名 ANGLE 库'**
  String get mrRenameAngleTitle;

  /// No description provided for @mrImportAngleSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已导入 ANGLE 库：{name}'**
  String mrImportAngleSuccess(String name);

  /// No description provided for @mrImportAngleFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败，未找到 libEGL 与 libGLESv2'**
  String get mrImportAngleFailed;

  /// No description provided for @angleModeOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭（设备原生 GLES）'**
  String get angleModeOff;

  /// No description provided for @angleModeSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统自带 ANGLE'**
  String get angleModeSystem;

  /// No description provided for @angleModeCustomPath.
  ///
  /// In zh, this message translates to:
  /// **'自定义目录路径'**
  String get angleModeCustomPath;

  /// No description provided for @angleModeManaged.
  ///
  /// In zh, this message translates to:
  /// **'已导入：{name}'**
  String angleModeManaged(String name);

  /// No description provided for @launchSettingBridgeAngleSourceTitle.
  ///
  /// In zh, this message translates to:
  /// **'ANGLE 图形库'**
  String get launchSettingBridgeAngleSourceTitle;

  /// No description provided for @launchSettingBridgeAngleSourceDesc.
  ///
  /// In zh, this message translates to:
  /// **'使用 ANGLE 替代设备原生 GLES 驱动，原生驱动渲染异常时使用'**
  String get launchSettingBridgeAngleSourceDesc;

  /// No description provided for @mrRenameAngleSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已重命名为「{name}」'**
  String mrRenameAngleSuccess(String name);

  /// No description provided for @mrRenameAngleFailed.
  ///
  /// In zh, this message translates to:
  /// **'重命名 ANGLE 图形库失败'**
  String get mrRenameAngleFailed;

  /// No description provided for @backendTooltipBoth.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端（android-wrapper）：直接运行官方或第三方 Android APK，无需 JRE，启动快但不支持 Copper 模组。\nJVM 后端（android-bridge + JRE）：在独立 Java 虚拟机中运行桌面版 JAR，支持 Copper 模组加载器与 ANGLE 渲染。'**
  String get backendTooltipBoth;

  /// No description provided for @backendTooltipArt.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端通过 android-wrapper 直接在 Android 运行时中加载游戏 APK，无需 JRE 与原生库缓存，适合原版或第三方修改版 APK。'**
  String get backendTooltipArt;

  /// No description provided for @backendTooltipJvm.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端通过内置 JRE 与 android-bridge 运行桌面版 Mindustry JAR，支持 Copper 模组加载器、自定义内存上限与 ANGLE 渲染层。'**
  String get backendTooltipJvm;

  /// No description provided for @mrManageComponentsTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端组件与版本管理'**
  String get mrManageComponentsTitle;

  /// No description provided for @mrManageComponentsSub.
  ///
  /// In zh, this message translates to:
  /// **'下载、选择或导入 ART / JVM 后端组件与 Java 运行环境'**
  String get mrManageComponentsSub;

  /// No description provided for @mrOneClickCheckingToast.
  ///
  /// In zh, this message translates to:
  /// **'正在检查当前所选版本与更新策略…'**
  String get mrOneClickCheckingToast;

  /// No description provided for @mrOneClickUpToDateTitle.
  ///
  /// In zh, this message translates to:
  /// **'当前环境已是目标版本'**
  String get mrOneClickUpToDateTitle;

  /// No description provided for @mrOneClickUpToDateMsg.
  ///
  /// In zh, this message translates to:
  /// **'本地已安装的 ART 与 JVM 运行环境与当前所选版本或更新策略一致，是否重新下载并安装？'**
  String get mrOneClickUpToDateMsg;

  /// No description provided for @mrOneClickReinstallBtn.
  ///
  /// In zh, this message translates to:
  /// **'重新安装'**
  String get mrOneClickReinstallBtn;

  /// No description provided for @launchSettingJvmBackendTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端选项'**
  String get launchSettingJvmBackendTitle;

  /// No description provided for @launchSettingJvmBackendSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'仅对运行桌面版 JAR 的实例生效，单版本设置可单独覆盖'**
  String get launchSettingJvmBackendSubtitle;

  /// No description provided for @launchSettingArtBackendTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端选项'**
  String get launchSettingArtBackendTitle;

  /// No description provided for @launchSettingArtBackendSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'仅对直跑 Android APK 的实例生效，单版本设置可单独覆盖'**
  String get launchSettingArtBackendSubtitle;

  /// No description provided for @vsBridgeVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'JVM 后端桥版本'**
  String get vsBridgeVersionTitle;

  /// No description provided for @vsBridgeVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'指定该实例使用的 android-bridge 版本；跟随全局时使用启动设置中的选择'**
  String get vsBridgeVersionDesc;

  /// No description provided for @vsArtWrapperVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'ART 后端包装器版本'**
  String get vsArtWrapperVersionTitle;

  /// No description provided for @vsArtWrapperVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'指定该实例使用的 android-wrapper 版本；跟随全局时使用启动设置中的选择'**
  String get vsArtWrapperVersionDesc;

  /// No description provided for @vsCopperLoaderVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'Copper 模组加载器版本'**
  String get vsCopperLoaderVersionTitle;

  /// No description provided for @vsCopperLoaderVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'指定该实例使用的 Copper 模组加载器版本；跟随最新时自动选用本地最高版本'**
  String get vsCopperLoaderVersionDesc;

  /// No description provided for @mrDownloadVersionBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载版本'**
  String get mrDownloadVersionBtn;

  /// No description provided for @mrDownloadDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载 {name}'**
  String mrDownloadDialogTitle(String name);

  /// No description provided for @mrDownloadDialogEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未获取到可用版本，请检查网络后重试'**
  String get mrDownloadDialogEmpty;

  /// No description provided for @mrDownloadDialogInstalledTag.
  ///
  /// In zh, this message translates to:
  /// **'{ver}（已安装）'**
  String mrDownloadDialogInstalledTag(String ver);

  /// No description provided for @mrFollowLatestWithVer.
  ///
  /// In zh, this message translates to:
  /// **'跟随最新（{ver}）'**
  String mrFollowLatestWithVer(String ver);

  /// No description provided for @launcherSettingUpdateTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get launcherSettingUpdateTitle;

  /// No description provided for @launcherSettingUpdateSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'接收的版本通道与启动自动检查策略'**
  String get launcherSettingUpdateSubtitle;

  /// No description provided for @routeVersionConvert.
  ///
  /// In zh, this message translates to:
  /// **'更新或转换游戏版本'**
  String get routeVersionConvert;

  /// No description provided for @homeLaunchUpdating.
  ///
  /// In zh, this message translates to:
  /// **'更新中...'**
  String get homeLaunchUpdating;

  /// No description provided for @vsConvertVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新或转换游戏版本'**
  String get vsConvertVersionTitle;

  /// No description provided for @vsConvertVersionDesc.
  ///
  /// In zh, this message translates to:
  /// **'原地更换该实例的游戏版本，并完整列出加载器、模组与存档兼容限制（一般只推荐向上更新）'**
  String get vsConvertVersionDesc;

  /// No description provided for @vsConvertVersionBtn.
  ///
  /// In zh, this message translates to:
  /// **'更新或转换'**
  String get vsConvertVersionBtn;

  /// No description provided for @vsLockedBannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'该实例正在更新或转换中'**
  String get vsLockedBannerTitle;

  /// No description provided for @vsLockedBannerBody.
  ///
  /// In zh, this message translates to:
  /// **'在完成所有更换前，该实例仅允许只读查看，暂不可游玩、修改或删除；任务完成后将自动解锁。'**
  String get vsLockedBannerBody;

  /// No description provided for @vcNoVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'未指定游戏实例'**
  String get vcNoVersionTitle;

  /// No description provided for @vcNoVersionMsg.
  ///
  /// In zh, this message translates to:
  /// **'请从版本列表或版本设置中进入「更新或转换游戏版本」。'**
  String get vcNoVersionMsg;

  /// No description provided for @vcUpgradeRecommendedTitle.
  ///
  /// In zh, this message translates to:
  /// **'一般仅推荐向上更新游戏版本'**
  String get vcUpgradeRecommendedTitle;

  /// No description provided for @vcUpgradeRecommendedBody.
  ///
  /// In zh, this message translates to:
  /// **'向更高版本更新通常兼容性最好；往低版本降级或跨分支（正式版 ↔ BE）转换存在存档损坏与模组失效风险。如需同时保留旧版本，请改用快捷与诊断中的「新建变体」。'**
  String get vcUpgradeRecommendedBody;

  /// No description provided for @vcLockedTitle.
  ///
  /// In zh, this message translates to:
  /// **'该实例正在更新或转换中'**
  String get vcLockedTitle;

  /// No description provided for @vcLockedBody.
  ///
  /// In zh, this message translates to:
  /// **'当前已有转换任务在后台执行，实例处于只读锁定状态，完成后自动解锁。'**
  String get vcLockedBody;

  /// No description provided for @vcCurrentReleaseLabel.
  ///
  /// In zh, this message translates to:
  /// **'当前版本：{release}'**
  String vcCurrentReleaseLabel(String release);

  /// No description provided for @vcTargetReleaseBadge.
  ///
  /// In zh, this message translates to:
  /// **'目标：{tag}'**
  String vcTargetReleaseBadge(String tag);

  /// No description provided for @vcBranchRelease.
  ///
  /// In zh, this message translates to:
  /// **'正式版'**
  String get vcBranchRelease;

  /// No description provided for @vcBranchBe.
  ///
  /// In zh, this message translates to:
  /// **'BE 预览版'**
  String get vcBranchBe;

  /// No description provided for @vcSelectTargetTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择目标游戏版本'**
  String get vcSelectTargetTitle;

  /// No description provided for @vcSelectTargetSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'原地切换至任意正式版或 BE 预览版；优先推荐向上更新'**
  String get vcSelectTargetSubtitle;

  /// No description provided for @vcRefreshList.
  ///
  /// In zh, this message translates to:
  /// **'刷新列表'**
  String get vcRefreshList;

  /// No description provided for @vcSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索目标版本号（如 v159、146）'**
  String get vcSearchHint;

  /// No description provided for @vcLoadingReleases.
  ///
  /// In zh, this message translates to:
  /// **'正在拉取可用游戏版本列表…'**
  String get vcLoadingReleases;

  /// No description provided for @vcLoadReleasesFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'无法加载版本列表'**
  String get vcLoadReleasesFailedTitle;

  /// No description provided for @vcLoadReleasesFailedMsg.
  ///
  /// In zh, this message translates to:
  /// **'未能拉取远端游戏版本列表，请检查网络后重试。'**
  String get vcLoadReleasesFailedMsg;

  /// No description provided for @vcEmptyReleasesTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的目标版本'**
  String get vcEmptyReleasesTitle;

  /// No description provided for @vcEmptyReleasesMsg.
  ///
  /// In zh, this message translates to:
  /// **'尝试清空搜索关键词或切换正式版 / BE 预览版分支。'**
  String get vcEmptyReleasesMsg;

  /// No description provided for @vcBadgeCached.
  ///
  /// In zh, this message translates to:
  /// **'已缓存'**
  String get vcBadgeCached;

  /// No description provided for @vcBadgeUpgrade.
  ///
  /// In zh, this message translates to:
  /// **'推荐更新'**
  String get vcBadgeUpgrade;

  /// No description provided for @vcBadgeDowngrade.
  ///
  /// In zh, this message translates to:
  /// **'降级'**
  String get vcBadgeDowngrade;

  /// No description provided for @vcBadgeCrossFamily.
  ///
  /// In zh, this message translates to:
  /// **'跨分支'**
  String get vcBadgeCrossFamily;

  /// No description provided for @vcBadgeCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前'**
  String get vcBadgeCurrent;

  /// No description provided for @vcChecksTitle.
  ///
  /// In zh, this message translates to:
  /// **'转换条件与限制体检'**
  String get vcChecksTitle;

  /// No description provided for @vcChecksSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'逐项检查加载器、已装模组、存档兼容性与实例状态'**
  String get vcChecksSubtitle;

  /// No description provided for @vcSummaryBlockers.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项阻断'**
  String vcSummaryBlockers(int count);

  /// No description provided for @vcSummaryDangers.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项高危'**
  String vcSummaryDangers(int count);

  /// No description provided for @vcSummaryWarnings.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项警告'**
  String vcSummaryWarnings(int count);

  /// No description provided for @vcSummaryAutoActions.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项自动处理'**
  String vcSummaryAutoActions(int count);

  /// No description provided for @vcSelectTargetFirstTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未选择目标版本'**
  String get vcSelectTargetFirstTitle;

  /// No description provided for @vcSelectTargetFirstMsg.
  ///
  /// In zh, this message translates to:
  /// **'请先在上方选择一个目标游戏版本，以完整检查 Loader、模组与存档兼容限制。'**
  String get vcSelectTargetFirstMsg;

  /// No description provided for @vcAnalyzing.
  ///
  /// In zh, this message translates to:
  /// **'正在检查加载器适配表、模组索引与存档兼容性…'**
  String get vcAnalyzing;

  /// No description provided for @vcSeverityBlocker.
  ///
  /// In zh, this message translates to:
  /// **'阻断'**
  String get vcSeverityBlocker;

  /// No description provided for @vcSeverityDanger.
  ///
  /// In zh, this message translates to:
  /// **'高危'**
  String get vcSeverityDanger;

  /// No description provided for @vcSeverityWarning.
  ///
  /// In zh, this message translates to:
  /// **'警告'**
  String get vcSeverityWarning;

  /// No description provided for @vcSeverityAutoAction.
  ///
  /// In zh, this message translates to:
  /// **'自动处理'**
  String get vcSeverityAutoAction;

  /// No description provided for @vcSeverityOk.
  ///
  /// In zh, this message translates to:
  /// **'通过'**
  String get vcSeverityOk;

  /// No description provided for @vcSeverityInfo.
  ///
  /// In zh, this message translates to:
  /// **'说明'**
  String get vcSeverityInfo;

  /// No description provided for @vcDropLoaderTitle.
  ///
  /// In zh, this message translates to:
  /// **'切回原版启动（移除 Copper Loader）'**
  String get vcDropLoaderTitle;

  /// No description provided for @vcDropLoaderDescRequired.
  ///
  /// In zh, this message translates to:
  /// **'目标版本不支持 Copper Loader，必须开启此项才能继续转换。'**
  String get vcDropLoaderDescRequired;

  /// No description provided for @vcDropLoaderDescSuggested.
  ///
  /// In zh, this message translates to:
  /// **'未找到适配 Loader，建议开启以原版启动；关闭则保留原 Loader 强行转换。'**
  String get vcDropLoaderDescSuggested;

  /// No description provided for @vcModDetailsTitle.
  ///
  /// In zh, this message translates to:
  /// **'已装模组兼容明细（{count}）'**
  String vcModDetailsTitle(int count);

  /// No description provided for @vcModDetailsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看每个已装模组在目标版本下的替换或禁用策略'**
  String get vcModDetailsSubtitle;

  /// No description provided for @vcModStatusCompatible.
  ///
  /// In zh, this message translates to:
  /// **'兼容'**
  String get vcModStatusCompatible;

  /// No description provided for @vcModStatusAutoReplace.
  ///
  /// In zh, this message translates to:
  /// **'可自动替换'**
  String get vcModStatusAutoReplace;

  /// No description provided for @vcModStatusNoRelease.
  ///
  /// In zh, this message translates to:
  /// **'无适配版本'**
  String get vcModStatusNoRelease;

  /// No description provided for @vcModStatusLocalIncompatible.
  ///
  /// In zh, this message translates to:
  /// **'本地版不兼容'**
  String get vcModStatusLocalIncompatible;

  /// No description provided for @vcModStatusLocalUnknown.
  ///
  /// In zh, this message translates to:
  /// **'无法核对'**
  String get vcModStatusLocalUnknown;

  /// No description provided for @vcModStatusCopperDropped.
  ///
  /// In zh, this message translates to:
  /// **'原版不加载'**
  String get vcModStatusCopperDropped;

  /// No description provided for @vcOptionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'转换与保护选项'**
  String get vcOptionsTitle;

  /// No description provided for @vcOptionsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'执行期间实例进入只读锁定（不可游玩），全部资源下载校验就绪后才会落盘替换'**
  String get vcOptionsSubtitle;

  /// No description provided for @vcOptAutoReplaceTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动替换为适配目标版本的模组（{count} 个）'**
  String vcOptAutoReplaceTitle(int count);

  /// No description provided for @vcOptAutoReplaceDesc.
  ///
  /// In zh, this message translates to:
  /// **'先在临时目录下载并校验全部适配模组，全部就绪后再统一落盘替换。'**
  String get vcOptAutoReplaceDesc;

  /// No description provided for @vcOptDisableIncompatTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动禁用无适配版本的模组（{count} 个）'**
  String vcOptDisableIncompatTitle(int count);

  /// No description provided for @vcOptDisableIncompatDesc.
  ///
  /// In zh, this message translates to:
  /// **'为不兼容模组添加 .disable 后缀，防止转换后启动游戏崩溃。'**
  String get vcOptDisableIncompatDesc;

  /// No description provided for @vcOptBackupTitle.
  ///
  /// In zh, this message translates to:
  /// **'落盘更换前自动备份存档与设置'**
  String get vcOptBackupTitle;

  /// No description provided for @vcOptBackupDesc.
  ///
  /// In zh, this message translates to:
  /// **'将当前 saves/ 与 settings.bin 备份到实例目录下；降级或跨分支时强烈建议开启。'**
  String get vcOptBackupDesc;

  /// No description provided for @vcConfirmRiskCheckbox.
  ///
  /// In zh, this message translates to:
  /// **'我已知晓上述限制与存档损坏风险，确认原地转换该实例'**
  String get vcConfirmRiskCheckbox;

  /// No description provided for @vcStartUpgradeBtn.
  ///
  /// In zh, this message translates to:
  /// **'开始更新至 {tag}'**
  String vcStartUpgradeBtn(String tag);

  /// No description provided for @vcStartConvertBtn.
  ///
  /// In zh, this message translates to:
  /// **'开始转换至 {tag}'**
  String vcStartConvertBtn(String tag);

  /// No description provided for @vcToastUpgradeStarted.
  ///
  /// In zh, this message translates to:
  /// **'已开始更新 {source} → {target}，完成前实例已锁定'**
  String vcToastUpgradeStarted(String source, String target);

  /// No description provided for @vcToastConvertStarted.
  ///
  /// In zh, this message translates to:
  /// **'已开始转换 {source} → {target}，完成前实例已锁定'**
  String vcToastConvertStarted(String source, String target);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
