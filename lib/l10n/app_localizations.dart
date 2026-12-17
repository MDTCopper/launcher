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
  /// **'全屏（隐藏状态栏）'**
  String get launcherSettingFullscreenTitle;

  /// No description provided for @launcherSettingFullscreenDesc.
  ///
  /// In zh, this message translates to:
  /// **'全屏显示启动器，隐藏状态栏与导航栏'**
  String get launcherSettingFullscreenDesc;

  /// No description provided for @launcherSettingLandscapeTitle.
  ///
  /// In zh, this message translates to:
  /// **'横屏锁定'**
  String get launcherSettingLandscapeTitle;

  /// No description provided for @launcherSettingLandscapeDesc.
  ///
  /// In zh, this message translates to:
  /// **'开启后启动器固定横屏，游戏也同步锁定横屏；关闭时跟随手机系统旋转锁（游戏同步跟随）'**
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
  /// **'已就绪 · {size}'**
  String launchSettingMobileRuntimeReady(String size);

  /// No description provided for @launchSettingMobileRuntimeIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'不齐，点开装齐'**
  String get launchSettingMobileRuntimeIncomplete;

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
  /// **'开启后启动游戏时会把这里的设置写进游戏；关闭则完全用游戏自己的设置'**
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
  /// **'游戏内设置由启动器统一接管，按版本保存'**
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
  /// **'国内下载节点'**
  String get aboutCreditMdtbbsSub;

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
