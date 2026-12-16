// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get commonClose => '关闭';

  @override
  String get commonCancel => '取消';

  @override
  String get commonConfirm => '确定';

  @override
  String get commonRetry => '重试';

  @override
  String get commonClear => '清除';

  @override
  String get commonCopy => '复制';

  @override
  String get commonAuto => '自动';

  @override
  String get commonFollowSystem => '跟随系统';

  @override
  String get navSectionOverview => '概览';

  @override
  String get navSectionDiscover => '发现';

  @override
  String get navHome => '主页';

  @override
  String get navOnline => '联机';

  @override
  String get navMindustry => 'Mindustry';

  @override
  String get navResources => '社区资源';

  @override
  String get navSettings => '设置';

  @override
  String get navTools => '神秘小工具';

  @override
  String get navTestPage => '测试页面';

  @override
  String get routeVersionSelect => '版本选择';

  @override
  String get routeVersionSetting => '版本设置';

  @override
  String get routeAccount => '账户';

  @override
  String get routeFriends => '好友';

  @override
  String get routeNotifications => '通知';

  @override
  String get routeCloudSave => '版本云存档';

  @override
  String get routeModDownload => '模组下载';

  @override
  String get routeLicense => '开源许可';

  @override
  String get routeMobileRuntime => '移动端运行环境';

  @override
  String get drawerTabTasks => '任务';

  @override
  String drawerTabTasksWithCount(int count) {
    return '任务 ($count)';
  }

  @override
  String get drawerTabLogs => '日志';

  @override
  String get drawerCloseHint => '关闭抽屉 / 返回';

  @override
  String get taskStatusRunning => '运行中';

  @override
  String get taskStatusCompleted => '已完成';

  @override
  String get taskStatusFailed => '失败';

  @override
  String get taskStatusCancelled => '已取消';

  @override
  String get taskStatusPaused => '已暂停';

  @override
  String get taskStatusPending => '待启动';

  @override
  String get taskActionLogs => '日志';

  @override
  String taskActionLogsCount(int count) {
    return '日志 $count';
  }

  @override
  String get taskActionOpenOnline => '前往联机页';

  @override
  String taskToolbarCount(int count) {
    return '共 $count 项任务';
  }

  @override
  String get taskClearFinished => '清理已完成';

  @override
  String get taskEmptyTitle => '暂无任务';

  @override
  String get taskEmptyMessage => '下载资源、更新模组或启动游戏时的进度会显示在这里';

  @override
  String taskBatchRunningMeta(int count) {
    return '$count 项并发';
  }

  @override
  String taskBatchTotalMeta(int count) {
    return '共 $count 项';
  }

  @override
  String taskBatchExpandMore(int count) {
    return '展开其余 $count 项…';
  }

  @override
  String get taskBatchCollapse => '收起子任务';

  @override
  String get taskSubCancelHint => '取消该子任务';

  @override
  String get taskCloudUploadTitle => '云端上传';

  @override
  String get taskCloudRestoreTitle => '云端恢复';

  @override
  String get taskCloudPullTitle => '从云拉取';

  @override
  String taskCloudQueueMeta(int count) {
    return '队列 $count 项';
  }

  @override
  String get taskMpTitle => '联机';

  @override
  String get taskMpLiveMeta => '切页不中断';

  @override
  String get taskMpEndedMeta => '已结束';

  @override
  String get taskMpConnecting => '正在建立会话…';

  @override
  String get taskMpResuming => '正在恢复会话…';

  @override
  String get taskMpExited => '已退出房间';

  @override
  String taskMpActiveSummary(
    int current,
    int max,
    String heartbeat,
    String proxy,
  ) {
    return '$current/$max 人 · $heartbeat · $proxy';
  }

  @override
  String get taskMpHeartbeatOk => '心跳正常';

  @override
  String taskMpHeartbeatWarn(int count) {
    return '心跳异常 $count 次';
  }

  @override
  String taskMpProxyRunning(String address) {
    return '通道 $address';
  }

  @override
  String get taskMpProxyStopped => '通道未启动';

  @override
  String taskDiagDialogTitle(String title) {
    return '$title · 诊断日志';
  }

  @override
  String taskDiagCreatedAt(String time) {
    return '创建 $time';
  }

  @override
  String taskDiagProgress(int percent) {
    return '进度 $percent%';
  }

  @override
  String taskDiagRecordCount(int count) {
    return '共 $count 条记录';
  }

  @override
  String get taskDiagEmptyTitle => '暂无流程步骤';

  @override
  String get taskDiagEmptyMessage => '该任务尚未记录细粒度流程日志';

  @override
  String get taskDiagCopyButton => '复制诊断日志';

  @override
  String get taskDiagCopiedToast => '已复制完整诊断日志，可直接发给开发者';

  @override
  String get taskDiagGlobalLogs => '全局日志';

  @override
  String get settingSectionLaunch => '启动项';

  @override
  String get settingSectionLaunchSub => 'Java 运行时与默认启动参数';

  @override
  String get settingSectionGame => '游戏内设置';

  @override
  String get settingSectionGameSub => '键位绑定与游戏内偏好';

  @override
  String get settingSectionLauncher => '启动器设置';

  @override
  String get settingSectionLauncherSub => '主题外观、语言与窗口行为';

  @override
  String get settingSectionDownload => '下载设置';

  @override
  String get settingSectionDownloadSub => '镜像源、并发数与代理配置';

  @override
  String get settingSectionHelp => '帮助';

  @override
  String get settingSectionHelpSub => '常见问题与使用指引';

  @override
  String get settingSectionAbout => '关于';

  @override
  String get settingSectionAboutSub => '版本信息与开源许可';

  @override
  String get settingLanguageTitle => '语言';

  @override
  String get settingLanguageDesc => '立即生效，无需重启启动器';

  @override
  String get settingLanguageSystem => '跟随系统';

  @override
  String get settingThemeTitle => '外观与语言';

  @override
  String get settingThemeSubtitle => '界面语言、主题色、明暗模式与背景动效';

  @override
  String get settingThemeColorTitle => '主题色';

  @override
  String get settingThemeColorDesc => '整套界面的强调色与卡片配色都跟着换';

  @override
  String get settingColorCopper => '黄铜';

  @override
  String get settingColorTitanium => '钛蓝';

  @override
  String get settingColorThorium => '钍粉';

  @override
  String get settingColorPlastanium => '塑钢绿';

  @override
  String get settingThemeModeTitle => '明暗模式';

  @override
  String get settingThemeModeDesc => '跟随系统时随系统设置自动切换';

  @override
  String get settingThemeModeDark => '深色';

  @override
  String get settingThemeModeSystem => '跟随系统';

  @override
  String get settingThemeModeLight => '浅色';

  @override
  String get settingColorfulBgTitle => '多彩背景';

  @override
  String get settingColorfulBgDesc => '关闭后不渲染流光背景层，只留底色；低配设备更省性能';

  @override
  String get settingLogTitle => '日志';

  @override
  String get settingLogSubtitleDesktop => '运行日志保留最近 7 天，反馈问题时请附上导出的日志';

  @override
  String get settingLogSubtitleAndroid => '运行日志保留最近 7 天，反馈问题时直接分享当前日志';

  @override
  String get settingLogView => '查看日志';

  @override
  String get settingLogExport => '导出日志';

  @override
  String get settingLogShare => '分享日志';

  @override
  String get settingLogEmptyToast => '暂无日志，启动器还没有写过日志';

  @override
  String get settingDisplayTitle => '显示';

  @override
  String get settingDisplaySubtitle => '屏幕帧率、系统栏与屏幕方向；自动 = 不向系统请求帧率（跟随系统）';

  @override
  String get settingRefreshRateTitle => '屏幕帧率';

  @override
  String get settingRefreshRateLoading => '正在读取系统支持的显示模式…';

  @override
  String get settingRefreshRateDesc =>
      '其余档位是系统支持的显示模式，由 flutter_displaymode 直接设置';

  @override
  String get settingFullscreenTitle => '全屏（隐藏状态栏）';

  @override
  String get settingFullscreenDesc => '全屏显示启动器，隐藏状态栏与导航栏';

  @override
  String get settingLandscapeLockTitle => '横屏锁定';

  @override
  String get settingLandscapeLockDesc => '开启后启动器固定横屏，游戏也同步锁定横屏；关闭时跟随手机系统旋转锁';

  @override
  String get resourceTabMods => '模组';

  @override
  String get resourceTabPackages => '整合包';

  @override
  String get resourceTabBlueprints => '蓝图';

  @override
  String get resourceTabMaps => '地图';

  @override
  String get homeDockStyleIsland => '底部悬浮岛';

  @override
  String get homeDockStyleCornerPod => '右下启动舱';

  @override
  String get homeDockStyleSplitAnchors => '左右双锚点';

  @override
  String get homeLaunchIdle => '启动游戏';

  @override
  String get homeLaunchSyncing => '同步中...';

  @override
  String get homeLaunchLaunching => '启动中...';

  @override
  String get homeLaunchSuccess => '已启动成功';

  @override
  String get homeLaunchRunning => '运行中...';

  @override
  String get homeLaunchError => '出了点问题';

  @override
  String get homeSelectVersion => '选择版本';

  @override
  String get homeNoVersionInstalled => '还没有安装游戏版本';

  @override
  String get homeTapToDownload => '点此下载 Mindustry';

  @override
  String get trayShowWindow => '显示主窗口';

  @override
  String get trayQuickLaunch => '启动最近游玩';

  @override
  String get trayStopGame => '停止当前游戏';

  @override
  String get trayConfirmStopGame => '再次点击确认停止游戏';

  @override
  String get trayQuit => '退出';
}
