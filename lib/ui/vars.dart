import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/pages/account/friends_page.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/pages/account/notifications_page.dart';
import 'package:copper_launcher/ui/pages/versions/select/version_select_page.dart';
import 'package:copper_launcher/ui/pages/versions/convert/version_convert_page.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/pages/mindustry/mindustry_download_page.dart';
import 'package:copper_launcher/ui/pages/online/online_page.dart';

import 'package:copper_launcher/ui/pages/resource/mod_download_page.dart';
import 'package:copper_launcher/ui/pages/resource/resource_page.dart';
import 'package:copper_launcher/ui/pages/home/home_page.dart';
import 'package:copper_launcher/ui/pages/setting/setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/license_page.dart';
import 'package:copper_launcher/ui/pages/setting/mobile_backend_pages.dart';
import 'package:copper_launcher/ui/pages/setting/mobile_runtime_page.dart';
import 'package:copper_launcher/ui/pages/debug/test_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

///路由映射
///
///主要页面下跟随其分项路由（分项路由 key 重定向到对应的主要页面，
///由容器页根据路由名定位到具体分项），与主要页面强相关的独立页面也跟随其下
const Map<String, Widget> routeMap = {
  if (kDebugMode) '/test': Test(),

  //概览
  '/': LaunchPage(),
  '/version_select': VersionSelectPage(),
  '/version_setting': VersionSettingPage(),
  versionConvertPageRouteKey: VersionConvertPage(),
  accountPageRouteKey: AccountPage(),
  onlinePageRouteKey: OnlinePage(),
  friendsPageRouteKey: FriendsPage(),
  notificationsPageRouteKey: NotificationsPage(),

  //发现 - Mindustry
  '/mindustry_download': MindustryDownloadPage(),

  //发现 - 社区资源
  '/community_resources': ResourcePage(),
  modViewPageRouteKey: ResourcePage(),
  packageViewPageRouteKey: ResourcePage(),
  blueprintViewPageRouteKey: ResourcePage(),
  mapViewPageRouteKey: ResourcePage(),
  versionCloudSavePageRouteKey: VersionCloudSavePage(),

  '/mod_view/download': ModDownloadPage(),

  //设置
  '/setting': SettingPage(),
  launchSettingPageRouteKey: SettingPage(),
  gameSettingPageRouteKey: SettingPage(),
  personalizedSettingPageRouteKey: SettingPage(),
  otherSettingPageRouteKey: SettingPage(),
  helpPageRouteKey: SettingPage(),
  aboutPageRouteKey: SettingPage(),
  licensePageRouteKey: OpenSourceLicensePage(),
  mobileRuntimePageRouteKey: MobileRuntimePage(),
  mobileArtRuntimePageRouteKey: MobileArtRuntimePage(),
  mobileJvmRuntimePageRouteKey: MobileJvmRuntimePage(),
};

/// 顶栏面包屑用的子路由段名
///
/// 根路由段名取自主导航项，不在这里登记；容器页的分项别名归并到容器页自己的名字
/// （页内哪个分项由页面自己回写），未登记的路由会回退到路由 key

/// 按当前语言解析路由段名（用于顶栏面包屑实时热切换）
String? localizedRouteLabel(String route, AppLocalizations l10n) =>
    switch (route) {
      '/' => l10n.navHome,
      onlinePageRouteKey => l10n.navOnline,
      '/mindustry_download' => l10n.navMindustry,
      '/community_resources' ||
      modViewPageRouteKey ||
      packageViewPageRouteKey ||
      blueprintViewPageRouteKey ||
      mapViewPageRouteKey => l10n.navResources,
      '/setting' ||
      launchSettingPageRouteKey ||
      gameSettingPageRouteKey ||
      personalizedSettingPageRouteKey ||
      otherSettingPageRouteKey ||
      helpPageRouteKey ||
      aboutPageRouteKey => l10n.navSettings,
      '/test' => l10n.navTestPage,
      versionSelectPageRouteKey => l10n.routeVersionSelect,
      versionSettingPageRouteKey => l10n.routeVersionSetting,
      versionConvertPageRouteKey => l10n.routeVersionConvert,
      accountPageRouteKey => l10n.routeAccount,
      friendsPageRouteKey => l10n.routeFriends,
      notificationsPageRouteKey => l10n.routeNotifications,
      versionCloudSavePageRouteKey => l10n.routeCloudSave,
      '/mod_view/download' => l10n.routeModDownload,
      licensePageRouteKey => l10n.routeLicense,
      mobileRuntimePageRouteKey => l10n.routeMobileRuntime,
      mobileArtRuntimePageRouteKey =>
        l10n.localeName.startsWith('zh') ? 'APK 运行环境' : 'APK Runtime',
      mobileJvmRuntimePageRouteKey =>
        l10n.localeName.startsWith('zh') ? 'JAR 运行环境' : 'JAR Runtime',
      _ => routeLabels[route],
    };

const Map<String, String> routeLabels = {
  versionSelectPageRouteKey: '版本选择',
  versionSettingPageRouteKey: '版本设置',
  versionConvertPageRouteKey: '更新或转换游戏版本',
  accountPageRouteKey: '账户',
  friendsPageRouteKey: '好友',
  notificationsPageRouteKey: '通知',
  versionCloudSavePageRouteKey: '版本云存档',
  '/mod_view/download': '模组下载',

  // 容器页的分项别名：只作为进入容器页的入口，段名用容器页自己的
  modViewPageRouteKey: '社区资源',
  packageViewPageRouteKey: '社区资源',
  blueprintViewPageRouteKey: '社区资源',
  mapViewPageRouteKey: '社区资源',
  launchSettingPageRouteKey: '设置',
  gameSettingPageRouteKey: '设置',
  personalizedSettingPageRouteKey: '设置',
  otherSettingPageRouteKey: '设置',
  helpPageRouteKey: '设置',
  aboutPageRouteKey: '设置',
  licensePageRouteKey: '开源许可',
  mobileRuntimePageRouteKey: '后端组件与版本管理',
  mobileArtRuntimePageRouteKey: 'APK 运行环境',
  mobileJvmRuntimePageRouteKey: 'JAR 运行环境',
};

//token 注入统一由 cio 拦截器处理：仅 api.github.com、且 token 非空才附加，
//避免空 token 的 `Authorization: token ` 触发 GitHub 401，以及 token 泄露给镜像/raw
Map<String, String> get modDownloadHeaders => {
  'User-Agent': 'MindustryModDownloader',
};

Map<String, String> get gameDownloadHeaders => {
  'User-Agent': 'MindustryDownloader',
};

//动画倍率
double get animationMultiplier => 1.0;

Duration get animationSwitcherDuration =>
    kDefaultAnimationSwitcherDuration * animationMultiplier;

Duration get animationDuration =>
    kDefaultAnimationDuration * animationMultiplier;

Duration get fastAnimationDuration =>
    kDefaultFastAnimationSwitcherDuration * animationMultiplier;
