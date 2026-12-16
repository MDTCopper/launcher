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
  /// **'移动端运行环境'**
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

  /// No description provided for @settingColorfulBgTitle.
  ///
  /// In zh, this message translates to:
  /// **'多彩背景'**
  String get settingColorfulBgTitle;

  /// No description provided for @settingColorfulBgDesc.
  ///
  /// In zh, this message translates to:
  /// **'关闭后不渲染流光背景层，只留底色；低配设备更省性能'**
  String get settingColorfulBgDesc;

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
  /// **'开启后启动器固定横屏，游戏也同步锁定横屏；关闭时跟随手机系统旋转锁'**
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
