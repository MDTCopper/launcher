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
  String get routeMobileRuntime => '后端组件与版本管理';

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
  String get settingColorSystem => '手机主题色';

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
  String get settingLandscapeLockDesc =>
      '开启后仅启动器固定横屏；关闭时跟随手机系统旋转锁（不影响游戏内横竖屏设置）';

  @override
  String get resourceTabMods => '模组';

  @override
  String get resourceTabPackages => '整合包';

  @override
  String get resourceTabBlueprints => '蓝图';

  @override
  String get resourceTabMaps => '地图';

  @override
  String get resourceTabModsSub => '浏览社区模组与多源索引';

  @override
  String get resourceTabPackagesSub => '获取社区整合包与预设配置';

  @override
  String get resourceTabBlueprintsSub => '查找并导入实用工厂蓝图';

  @override
  String get resourceTabMapsSub => '探索社区地图与自定义存档';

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

  @override
  String get commonSave => '保存';

  @override
  String get commonOpen => '打开';

  @override
  String get commonAdd => '添加';

  @override
  String get commonRemove => '移除';

  @override
  String get commonDefault => '默认';

  @override
  String get commonOn => '开';

  @override
  String get commonOff => '关';

  @override
  String get commonAll => '全部';

  @override
  String get commonReset => '重置';

  @override
  String get commonComingSoon => '功能待实现';

  @override
  String get logCopiedSingle => '已复制日志';

  @override
  String logCopiedCount(int count) {
    return '已复制 $count 条日志';
  }

  @override
  String get logExportFileType => '文本文件';

  @override
  String get logExported => '日志已导出';

  @override
  String get logSearchHint => '搜索日志...';

  @override
  String get logCopyHint => '复制日志';

  @override
  String get logExportHint => '导出日志';

  @override
  String get logClearHint => '清空日志';

  @override
  String get logLevelInfo => '信息';

  @override
  String get logLevelSuccess => '成功';

  @override
  String get logLevelWarning => '警告';

  @override
  String get logLevelError => '错误';

  @override
  String get logEmptyTitle => '暂无运行日志';

  @override
  String get logEmptyMessage => '启动游戏、下载资源或执行任务时将在此记录日志';

  @override
  String get logNoMatchTitle => '没有匹配的日志';

  @override
  String get logNoMatchMessage => '尝试调整搜索关键词或日志级别筛选';

  @override
  String get logResetFilters => '重置筛选';

  @override
  String get launcherSettingNoLogs => '暂无日志，启动器还没有写过日志';

  @override
  String get launcherSettingExportHere => '导出到此';

  @override
  String get launcherSettingLogsExportedTitle => '日志已导出';

  @override
  String launcherSettingLogsExportedContent(int count, String path) {
    return '$count 份日志 → $path';
  }

  @override
  String get launcherSettingExportFailedTitle => '导出失败';

  @override
  String get launcherSettingExportCopyFailed => '复制日志时出错';

  @override
  String get launcherSettingExportPackFailed => '打包日志时出错';

  @override
  String get launcherSettingShareLogTitle => 'Copper Launcher 日志';

  @override
  String get launcherSettingShareLogText => '联机问题日志';

  @override
  String get launcherSettingShareNotSentTitle => '没有分享出去';

  @override
  String launcherSettingShareNotSentContent(String path) {
    return '日志仍在 $path';
  }

  @override
  String get launcherSettingShareFailedTitle => '分享失败';

  @override
  String get launcherSettingBehaviorTitle => '启动器行为';

  @override
  String get launcherSettingBehaviorSubtitle => '关闭窗口、游戏启动与退出时启动器自己做什么';

  @override
  String get launcherSettingOnCloseTitle => '关闭窗口时';

  @override
  String get launcherSettingOnCloseDesc => '没有游戏运行时，点击主窗口关闭按钮的行为';

  @override
  String get launcherSettingCloseExit => '关闭启动器';

  @override
  String get launcherSettingMinimizeTray => '最小化到托盘';

  @override
  String get launcherSettingCloseRunningTitle => '游戏运行时关闭窗口';

  @override
  String get launcherSettingCloseRunningDesc => '运行中的游戏会先交接给云服务，再按这里的选择处理启动器';

  @override
  String get launcherSettingCloseKeepCloud => '关闭启动器（保留云服务）';

  @override
  String get launcherSettingAfterLaunchTitle => '游戏启动后';

  @override
  String get launcherSettingAfterLaunchDesc =>
      '游戏启动成功后，启动器自己做什么；最小化到托盘时游戏退出后恢复窗口';

  @override
  String get launcherSettingNoAction => '无行为';

  @override
  String get launcherSettingMenuFollowTitle => '菜单跟随移动';

  @override
  String get launcherSettingMenuFollowDesc => '同级菜单出现时，原菜单平移到新位置并换内容';

  @override
  String get launcherSettingRendererTitle => '渲染后端';

  @override
  String get launcherSettingRendererDesc => '默认 Skia 在桌面大窗口下更流畅；修改后重启启动器生效';

  @override
  String get launcherSettingRendererSkia => 'Skia（默认）';

  @override
  String get launcherSettingRendererImpeller => 'Impeller（实验）';

  @override
  String launcherSettingRendererSwitched(String label) {
    return '已切换为 $label，重启启动器后生效';
  }

  @override
  String get launcherSettingShortcutTitle => '快捷方式启动';

  @override
  String get launcherSettingShortcutSubtitle => '从桌面快捷方式启动的游戏，退出后回到哪里';

  @override
  String get launcherSettingShortcutExitTitle => '退出游戏后';

  @override
  String get launcherSettingShortcutExitDescAndroid => '从桌面快捷方式启动的游戏，退出时去哪';

  @override
  String get launcherSettingShortcutExitDescDesktop =>
      '从桌面快捷方式启动的游戏，退出时去哪（云存档上传完才退出）';

  @override
  String get launcherSettingShortcutExitHome => '直接回桌面';

  @override
  String get launcherSettingShortcutExitQuit => '直接退出';

  @override
  String get launcherSettingShortcutReturnApp => '回到启动器';

  @override
  String get launcherSettingShortcutBringApp => '唤起启动器';

  @override
  String get launcherSettingShortcutCloudSyncTitle => '快速启动云同步';

  @override
  String get launcherSettingShortcutCloudSyncDesc => '快速启动时先等云同步完成，退出后也自动上传';

  @override
  String get launcherSettingSpecialThemeTitle => '特殊主题';

  @override
  String get launcherSettingSpecialThemeDesc => '调试期占位，暂未接入';

  @override
  String get launcherSettingDisplayTitle => '显示';

  @override
  String get launcherSettingDisplaySubtitle =>
      '屏幕帧率、系统栏与屏幕方向；自动 = 不向系统请求帧率（跟随系统）';

  @override
  String get launcherSettingRefreshRateTitle => '屏幕帧率';

  @override
  String get launcherSettingRefreshRateLoading => '正在读取系统支持的显示模式…';

  @override
  String get launcherSettingRefreshRateDesc =>
      '其余档位是系统支持的显示模式，由 flutter_displaymode 直接设置';

  @override
  String get launcherSettingFullscreenTitle => '横屏隐藏状态栏';

  @override
  String get launcherSettingFullscreenDesc => '横屏时隐藏状态栏与导航栏；竖屏不可修改';

  @override
  String get launcherSettingLandscapeTitle => '横屏锁定';

  @override
  String get launcherSettingLandscapeDesc => '仅固定启动器为横屏，关闭时跟随系统旋转';

  @override
  String get launcherSettingBackgroundTitle => '背景';

  @override
  String get launcherSettingBackgroundSubtitle => '背景图片预设与自定义';

  @override
  String get launcherSettingLayoutTitle => '布局';

  @override
  String get launcherSettingLayoutSubtitle => '软件 UI 显示与主页小工具布局设置';

  @override
  String get launchSettingSearchingJava => '正在搜索 Java…';

  @override
  String get launchSettingSearchJavaTitle => '搜索 Java';

  @override
  String get launchSettingSearchJavaEmpty => '没有找到可用的 Java：可手动添加';

  @override
  String launchSettingSearchJavaFound(int count) {
    return '共找到可用 Java：$count 个';
  }

  @override
  String get launchSettingAddJavaFailTitle => '添加失败';

  @override
  String get launchSettingAddJavaNotJava => '该文件不是 Java';

  @override
  String launchSettingAddJavaSuccess(String version) {
    return '已添加 Java $version';
  }

  @override
  String get launchSettingOptionsTitle => '启动选项';

  @override
  String get launchSettingOptionsSubtitle => '下载与导入游戏时的默认隔离、窗口大小与 Java 运行时';

  @override
  String get launchSettingIsolationTitle => '游戏默认隔离设置';

  @override
  String get launchSettingIsolationDesc => '在下载或导入游戏时，给游戏的默认隔离设置；一项都不选就是不隔离';

  @override
  String get launchSettingIsolationNone => '无隔离';

  @override
  String get launchSettingEditionBe => '预览版';

  @override
  String get launchSettingEditionRelease => '正式版';

  @override
  String get launchSettingWindowDefault => '默认';

  @override
  String get launchSettingWindowMaximized => '最大化';

  @override
  String get launchSettingWindowFullscreen => '全屏';

  @override
  String get launchSettingWindowCustom => '自定义';

  @override
  String get launchSettingWindowSizeTitle => '游戏窗口大小';

  @override
  String get launchSettingWindowSizeDesc =>
      '启动游戏时窗口怎么摆放；默认用游戏自己的窗口，选自定义后可以填具体尺寸';

  @override
  String get launchSettingCustomWindowTitle => '自定义窗口大小';

  @override
  String get launchSettingCustomWindowDesc => '宽 × 高（像素），最小 320 × 160';

  @override
  String get launchSettingWidthHint => '宽度';

  @override
  String get launchSettingHeightHint => '高度';

  @override
  String get launchSettingJavaTitle => '游戏 Java';

  @override
  String get launchSettingJavaDesc => '启动器全局使用的 Java；版本设置里可以给单个版本单独指定';

  @override
  String get launchSettingJavaAuto => '自动选择合适的 Java';

  @override
  String get launchSettingJavaUnknown => '未知版本';

  @override
  String get launchSettingJavaDownload => '下载 Java';

  @override
  String get launchSettingJavaAddManual => '手动添加';

  @override
  String get launchSettingJavaAutoSearch => '自动搜索';

  @override
  String get launchSettingMemoryTitle => '游戏内存';

  @override
  String get launchSettingMemorySubtitle => '自动分配会按可用内存和模组体积估算，也可以手动指定上限';

  @override
  String get launchSettingMemoryAutoTitle => '内存自动分配';

  @override
  String get launchSettingMemoryAutoDesc => '按当前可用内存与已启用模组体积估算一个合适值';

  @override
  String get launchSettingMemoryLimitTitle => '内存上限';

  @override
  String launchSettingMemoryExceedWarning(String freeGb) {
    return '当前可用内存仅 $freeGb GB，分配值已超过可用内存';
  }

  @override
  String get launchSettingGpuTitle => '使用高性能显卡';

  @override
  String get launchSettingGpuDesc => '让系统优先用独立显卡跑游戏';

  @override
  String get launchSettingSteamTitle => '自动唤醒 Steam';

  @override
  String get launchSettingSteamDesc => 'Steam 没在跑时先启动并登录，否则游戏拿不到 Steam API';

  @override
  String get launchSettingMultiInstanceTitle => '多游戏运行';

  @override
  String get launchSettingMultiInstanceDesc => '允许同时运行多个数据目录不同的版本';

  @override
  String get launchSettingJvmArgsTitle => 'JVM 虚拟机参数';

  @override
  String get launchSettingJvmArgsDesc => '额外传给 Java 虚拟机的启动参数；留空使用默认参数';

  @override
  String get launchSettingJvmArgsHint => '留空使用默认参数';

  @override
  String get launchSettingAdvancedTitle => '高级选项';

  @override
  String get launchSettingAdvancedSubtitle => '显卡、Steam 唤醒与启动参数';

  @override
  String get launchSettingMobileRuntimeTitle => '移动端运行环境';

  @override
  String get launchSettingMobileRuntimeChecking => '正在检查…';

  @override
  String launchSettingMobileRuntimeReady(String size) {
    return '已就绪（$size）';
  }

  @override
  String get launchSettingMobileRuntimeIncomplete => '不齐，点开装齐';

  @override
  String get launchSettingMobileRuntimeCardSub => '管理 ART / JVM 后端、加载器与原生库';

  @override
  String get mrJvmArgsCardSubtitle => '传给内置 JVM 的附加启动参数';

  @override
  String get launchSettingPerVersionTitle => '版本专属设置';

  @override
  String get launchSettingPerVersionSubtitle => '这些是全局默认值，单个版本可以单独覆盖';

  @override
  String get launchSettingOpenVersionSettingTitle => '转到单独版本设置';

  @override
  String get launchSettingOpenVersionSettingDesc => '按版本单独调整启动参数、内存、模组与云存档';

  @override
  String get gameSettingOverrideTitle => '启动时覆盖游戏内部设置';

  @override
  String get gameSettingOverrideDesc => '关闭时保留各版本自己的游戏设置；开启后，下方修改过的内容会在启动时写入游戏';

  @override
  String get gameSettingTargetVersionTitle => '编辑版本';

  @override
  String get gameSettingTargetVersionDesc => '设置按版本保存；默认跟随启动器当前选中的版本';

  @override
  String get gameSettingFollowSelected => '跟随选中版本';

  @override
  String get gameSettingSectionVersion => '版本';

  @override
  String get gameSettingSectionOverride => '覆盖';

  @override
  String get gameSettingSectionVersionSub => '键位直接写进这个版本的游戏设置文件';

  @override
  String get gameSettingSectionOverrideSub => '开启后，启动任意版本都会应用下方已覆盖的设置';

  @override
  String get gameSettingKeybindTitle => '键位';

  @override
  String get gameSettingKeybindSubtitle =>
      '改动直接写入这个数据目录的 settings.bin，游戏下次启动生效';

  @override
  String get gameSettingKeybindUnsupported => '当前版本不支持键位编辑';

  @override
  String get gameSettingCategoryEmptySub => '这个分类下没有可设置的项';

  @override
  String get gameSettingCategoryEmptyBody => '换个分类看看，或先选择一个支持适配数据的版本';

  @override
  String gameSettingCategoryCountSub(int count) {
    return '$count 项设置，改动会在游戏下次启动时生效';
  }

  @override
  String get gameSettingGameDefault => '游戏默认';

  @override
  String get gameSettingKeepGame => '不覆盖';

  @override
  String get gameSettingDoOverride => '覆盖';

  @override
  String get gameSettingPreviewVersionTitle => '参考版本';

  @override
  String get gameSettingPreviewVersionDesc =>
      '读取该版本当前的游戏设置作为对照与导入来源；下方覆盖项对所有版本生效';

  @override
  String gameSettingImportFromVersion(String version) {
    return '从 $version 导入当前设置';
  }

  @override
  String gameSettingClearAllOverrides(int count) {
    return '恢复全部默认 ($count)';
  }

  @override
  String gameSettingImportedToast(String version, int count) {
    return '已从 $version 导入 $count 项设置';
  }

  @override
  String gameSettingImportEmptyToast(String version) {
    return '$version 的游戏设置文件中暂无可导入项';
  }

  @override
  String gameSettingClearedToast(int count) {
    return '已恢复 $count 项为跟随游戏默认';
  }

  @override
  String get gameSettingOverrideOffNotice => '总开关未开启，下方仅预览游戏当前值；开启后即可编辑并在启动时生效';

  @override
  String gameSettingOverrideOffSavedNotice(int count) {
    return '已暂存 $count 项覆盖，但总开关未开启，启动游戏时不会写入';
  }

  @override
  String get gameSettingEnableNow => '立即开启';

  @override
  String get gameSettingSearchHint => '搜索设置名称或说明…';

  @override
  String get gameSettingOnlyOverridden => '仅看已修改';

  @override
  String gameSettingOnlyOverriddenCount(int count) {
    return '仅看已修改 ($count)';
  }

  @override
  String get gameSettingOverriddenSectionTitle => '已修改的设置';

  @override
  String get gameSettingFilteredSectionTitle => '筛选结果';

  @override
  String gameSettingFilteredCountSub(int count) {
    return '跨全部分类共找到 $count 项';
  }

  @override
  String get gameSettingNoOverridesTitle => '还没有修改过任何设置';

  @override
  String get gameSettingNoOverridesDesc => '开启上方开关后直接调整任意项，或从当前版本一键导入';

  @override
  String get gameSettingNoMatchTitle => '没有匹配的设置项';

  @override
  String get gameSettingNoMatchDesc => '换个关键词试试，或清除筛选查看全部分类';

  @override
  String get gameSettingClearFilter => '清除筛选';

  @override
  String get gameSettingOverriddenBadge => '已覆盖';

  @override
  String get gameSettingResetToGame => '还原为跟随游戏';

  @override
  String get keybindSaveFailedTitle => '保存键位失败';

  @override
  String get keybindSaveFailedContent => '写入 settings.bin 失败，键位没有改动';

  @override
  String get keybindCaptureHint => '键盘键、鼠标键、滚轮都可以；想取消请点下面的按钮';

  @override
  String get keybindAxisPositive => '正方向';

  @override
  String get keybindAxisNegative => '负方向';

  @override
  String keybindCodeFallback(int code) {
    return '键码 $code';
  }

  @override
  String get keybindMobileNotice => '移动端大多数键位无法使用';

  @override
  String get keybindNewFileNotice => '还没有这个文件，改键位会新建一份';

  @override
  String get keybindUnreadableError => 'settings.bin 读不出来，暂不能改键位';

  @override
  String get keybindResetAll => '全部恢复默认';

  @override
  String keybindResetAllHint(int count) {
    return '把 $count 个键位都恢复成游戏默认值，改动会写进 settings.bin';
  }

  @override
  String get keybindResetAllConfirm => '确认恢复默认';

  @override
  String get keybindResetSingleHint => '恢复默认';

  @override
  String get keyCaptureInvalidKey => '这个键不能绑定，换一个试试';

  @override
  String get keyCaptureTitle => '重新绑定';

  @override
  String get keyCapturePrompt => '请按一个键';

  @override
  String get keyCaptureDefaultHint => '键盘键、鼠标键、滚轮都可以';

  @override
  String get downloadSettingNodesFetched => '已拉取并预检社区节点';

  @override
  String get downloadSettingInvalidNode => '请输入有效的镜像节点地址';

  @override
  String get downloadSettingDuplicateNode => '该节点已存在';

  @override
  String downloadSettingNodeAdded(String node) {
    return '已添加节点：$node';
  }

  @override
  String get downloadSettingTesting => '测速中...';

  @override
  String get downloadSettingUnavailable => '不可用';

  @override
  String get downloadSettingTapToTest => '点击测速';

  @override
  String get downloadSettingUnlimited => '不限速';

  @override
  String get downloadSettingSectionTitle => '下载';

  @override
  String get downloadSettingSectionSubtitle => '速度、线程与本体下载来源';

  @override
  String get downloadSettingSpeedLimitTitle => '限速';

  @override
  String get downloadSettingThreadsTitle => '下载线程数';

  @override
  String downloadSettingThreadsValue(int count) {
    return '$count 线程';
  }

  @override
  String get downloadSettingGameSourceTitle => '本体下载来源';

  @override
  String get downloadSettingGameSourceDesc =>
      '国内源支持分块与 sha256 校验，通常更快；选「只用」时版本列表也只列那边有的版本';

  @override
  String get downloadSettingSourceCnFirst => '优先国内源';

  @override
  String get downloadSettingSourceOfficialFirst => '优先官方源';

  @override
  String get downloadSettingSourceCnOnly => '只用国内源';

  @override
  String get downloadSettingSourceOfficialOnly => '只用官方源';

  @override
  String get downloadSettingGithubTokenTitle => 'GitHub 访问 Token';

  @override
  String get downloadSettingGithubTokenDesc => '可选；填了可以提高 GitHub API 的请求限额';

  @override
  String get downloadSettingGithubTokenHint => '不填则匿名请求';

  @override
  String get downloadSettingProxySectionTitle => 'HTTP 代理';

  @override
  String get downloadSettingProxySectionSubtitle => '下载与 GitHub 请求走的代理';

  @override
  String get downloadSettingProxyModeTitle => '代理方式';

  @override
  String get downloadSettingProxyModeDesc => '自定义时填地址与端口，留空按系统代理处理';

  @override
  String get downloadSettingProxySystem => '跟随系统';

  @override
  String get downloadSettingProxyCustom => '自定义';

  @override
  String get downloadSettingProxyOff => '关闭';

  @override
  String get downloadSettingProxyHostTitle => '代理地址';

  @override
  String get downloadSettingProxyHostDesc => '自定义代理的主机名或 IP';

  @override
  String get downloadSettingProxyPortTitle => '端口';

  @override
  String get downloadSettingProxyPortDesc => '自定义代理的端口号';

  @override
  String get downloadSettingProxyUserTitle => '用户名';

  @override
  String get downloadSettingProxyUserDesc => '可选，代理需要认证时填';

  @override
  String get downloadSettingProxyPassTitle => '密码';

  @override
  String get downloadSettingProxyPassDesc => '可选，代理需要认证时填';

  @override
  String get downloadSettingMirrorSectionTitle => 'GitHub 镜像加速';

  @override
  String get downloadSettingMirrorSectionSubtitle => 'GitHub 请求优先走哪条路';

  @override
  String get downloadSettingMirrorEnableTitle => '启用镜像加速';

  @override
  String get downloadSettingMirrorEnableDesc => '关闭后所有 GitHub 请求直连官方源';

  @override
  String get downloadSettingMirrorStrategyTitle => '镜像策略';

  @override
  String get downloadSettingMirrorStrategyDesc => '优先镜像时先试节点，失败回退官方源';

  @override
  String get downloadSettingMirrorFirst => '优先镜像';

  @override
  String downloadSettingNodeStats(int preset, int custom) {
    return '预设节点 $preset 个，自定义节点 $custom 个';
  }

  @override
  String get downloadSettingFetching => '拉取中...';

  @override
  String get downloadSettingFetchNodes => '拉取节点';

  @override
  String get downloadSettingTestAll => '全部测速';

  @override
  String get downloadSettingNodePrefixLabel => '节点前缀';

  @override
  String get downloadSettingAddCustomNode => '添加自定义';

  @override
  String get downloadSettingNoNodesTitle => '暂无节点';

  @override
  String get downloadSettingNoNodesMessage => '可点击「拉取节点」或添加自定义节点';

  @override
  String get downloadSettingRemoveNodeHint => '移除节点';

  @override
  String get aboutSectionTitle => '关于启动器';

  @override
  String get aboutSectionSubtitle => '版本与作者';

  @override
  String aboutVersionLine(String version, String build) {
    return '版本：$version (Build $build)';
  }

  @override
  String get aboutAuthorLauncher => 'Copper Launcher 开发者';

  @override
  String get aboutAuthorLoader => 'Copper Loader 开发者';

  @override
  String get aboutCheckUpdate => '检查更新';

  @override
  String get aboutRepository => '项目仓库';

  @override
  String get aboutViewLicenses => '查看开源许可';

  @override
  String get aboutCreditsTitle => '鸣谢';

  @override
  String get aboutCreditsSubtitle => '本项目依赖的第三方资源';

  @override
  String get aboutCreditGame => '游戏本体';

  @override
  String get aboutCreditMaps => '地图站资源';

  @override
  String get aboutCreditMirrorsTitle => 'GitHub 镜像节点提供者';

  @override
  String get aboutCreditMirrorsSub => '加速下载';

  @override
  String get aboutCreditMdtbbsTitle => '国内论坛 MDTBBS';

  @override
  String get aboutCreditMdtbbsSub =>
      'Mindustry 中文玩家社区与讨论论坛，提供国内下载节点、模组与地图资源交流及联机互助';

  @override
  String get aboutCreditAndroidBridgeTitle => 'mindustry-oxygen-core';

  @override
  String get aboutCreditAndroidBridgeSub =>
      '安卓运行桥核心实现的主要参考仓库（EmmmM9O/mindustry-oxygen-core）';

  @override
  String get aboutSponsorsTitle => '赞助名单';

  @override
  String get aboutSponsorsEmpty => '暂无赞助名单';

  @override
  String get aboutJoinUsTitle => '加入我们';

  @override
  String get aboutLicenseTitle => '许可证';

  @override
  String get aboutLicenseSubtitle => '开源协议';

  @override
  String get aboutLicenseMit => '本项目基于 MIT 许可证开源';

  @override
  String get aboutChannelRelease => '正式';

  @override
  String get aboutChannelBeta => '公测';

  @override
  String get aboutChannelAlpha => '内测';

  @override
  String get aboutUpdateChannelTitle => '更新通道';

  @override
  String get aboutUpdateChannelSubtitle => '选择检查更新时接收的版本通道';

  @override
  String get aboutUpdateChannelCurrentInstalled => '当前安装';

  @override
  String get aboutUpdateChannelReleaseDesc => '经过完整测试的稳定版本，更新频率较低，适合日常长期使用';

  @override
  String get aboutUpdateChannelBetaDesc =>
      '抢先体验即将发布的新特性与修复，整体较稳定，偶发小问题；可同时接收正式版更新';

  @override
  String get aboutUpdateChannelAlphaDesc =>
      '第一时间获取最新功能与实验改动，更新最频繁，可能不稳定；可接收全部通道更新';

  @override
  String updateDialogChannelLine(String channel) {
    return '更新通道：$channel';
  }

  @override
  String get helpTitle => '帮助';

  @override
  String get licenseUnattributed => '（未标注）';

  @override
  String get licenseLoading => '正在读取开源许可…';

  @override
  String get licenseThisProjectTitle => '本项目';

  @override
  String get licenseThisProjectSub => 'Copper Launcher 的开源协议';

  @override
  String get licenseThisProjectMit => 'Copper Launcher 基于 MIT 许可证开源';

  @override
  String get licenseViewFile => '查看 LICENSE';

  @override
  String get licenseThirdPartyTitle => '第三方开源许可';

  @override
  String licensePackageCount(int count) {
    return '$count 个包';
  }

  @override
  String get licenseMergeNotice => '展开条目查看各包的许可正文；同一份许可文本的多个包已合并成一行';

  @override
  String get licenseEmptyTitle => '没有可展示的许可条目';

  @override
  String get licenseEmptyMessage => '构建产物里没有注册任何许可文本';

  @override
  String licenseEntryCount(int count) {
    return '$count 份许可';
  }

  @override
  String get commonDone => '完成';

  @override
  String get commonRefresh => '刷新';

  @override
  String get commonDownload => '下载';

  @override
  String get commonDownloaded => '已下载';

  @override
  String get commonCreate => '创建';

  @override
  String get commonLater => '稍后';

  @override
  String get commonCustom => '自定义';

  @override
  String get commonCurrent => '当前';

  @override
  String get commonLatest => '最新';

  @override
  String get commonOpenFolder => '打开目录';

  @override
  String get commonClearFilters => '清空筛选';

  @override
  String get homeBoardRecentPlay => '最近游玩';

  @override
  String get homeBoardOnlineStatus => '联机状态';

  @override
  String get homeBoardQuickSwitch => '快捷切换';

  @override
  String get homeBoardInstanceDigest => '实例概览';

  @override
  String get homeBoardCloudSync => '云存档';

  @override
  String get homeBoardUnitMinutes => '分钟';

  @override
  String get homeBoardUnitHours => '小时';

  @override
  String get homeBoardJustNow => '刚刚';

  @override
  String homeBoardMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String homeBoardHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String homeBoardDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get homeBoardEditHint => '编辑主页看板 · 拖动排序 / 切尺寸';

  @override
  String get homeBoardAddCard => '添加卡片';

  @override
  String get homeBoardEmptyMessage => '当前没有启用任何看板卡片，点击上方「添加卡片」加入主页。';

  @override
  String get homeBoardSwitchNarrowHint => '切换为窄卡 (1×1)';

  @override
  String get homeBoardSwitchWideHint => '切换为宽卡 (2×1)';

  @override
  String get homeBoardRemoveCardHint => '移除卡片';

  @override
  String get homeBoardNoPlayRecord => '启动一次游戏后开始统计';

  @override
  String get homeBoardTotalLabel => '累计';

  @override
  String get homeBoardPreviewChip => '模板';

  @override
  String get homeBoardOnlinePending => '待接入联机状态';

  @override
  String get homeBoardOnlineFooter => '后续展示好友在线与联机房间';

  @override
  String homeBoardVersionCount(int count) {
    return '$count 个版本';
  }

  @override
  String get homeBoardSelectOrDownload => '选择或下载一个游戏版本';

  @override
  String get homeBoardNoVersionSelected => '未选择版本';

  @override
  String get homeBoardSteamInstance => 'Steam 实例';

  @override
  String get homeBoardIsolatedDir => '独立隔离目录';

  @override
  String get homeBoardSharedDir => '共享默认目录';

  @override
  String get homeBoardCloudPending => '待接入云同步';

  @override
  String get homeBoardCloudFooter => '后续展示最近同步与备份状态';

  @override
  String get homeGuideInstallTitle => '安装第一个版本';

  @override
  String get homeGuideInstallSub => '前往版本选择下载或导入 Mindustry';

  @override
  String get homeGuideCloudTitle => '登录开启云存档';

  @override
  String get homeGuideCloudSub => '同步存档与跨设备配置';

  @override
  String get homeGuideBoardTitle => '自定义主页看板';

  @override
  String get homeGuideBoardSub => '拖拽排布卡片，切换窄/宽尺寸';

  @override
  String get homeGuideTitle => '快速上手';

  @override
  String get homeGuideCollapseAll => '全部收起';

  @override
  String homeGuideTitleProgress(int current, int total) {
    return '快速上手 ($current/$total)';
  }

  @override
  String get homeGuideNextHint => '下一条引导';

  @override
  String get homeGuideDismissHint => '收起全部引导';

  @override
  String get versionSelectFolderList => '目录列表';

  @override
  String get versionSelectCategoryList => '分类列表';

  @override
  String get versionSelectAddFolder => '添加新目录';

  @override
  String get versionSelectAddCategory => '新建分类';

  @override
  String get versionSelectImportLocal => '导入本地游戏';

  @override
  String get versionSelectScanSteam => '扫描 Steam 版';

  @override
  String get versionSelectImportAndroidLocal => '导入手机版存档';

  @override
  String get verSelAndroidNotInstalledTitle => '未检测到手机版 Mindustry';

  @override
  String get verSelAndroidNotInstalledMsg =>
      '当前设备未安装官方手机版 Mindustry（io.anuke.mindustry）。如果已有游戏内导出的存档压缩包，请先下载对应版本后再在版本设置中导入。';

  @override
  String get verSelAndroidImportAuthTitle => '需要授权读取手机存档';

  @override
  String get verSelAndroidImportAuthMsg =>
      '未能直接读取手机版 Mindustry 的存档目录。请授予存储访问权限，或在接下来的目录选择器中手动指定存档目录。';

  @override
  String get verSelAndroidImportAuthBtn => '去授权';

  @override
  String get verSelAndroidManualPickWarnTitle => '不建议手动指定目录';

  @override
  String get verSelAndroidManualPickWarnMsg =>
      '仍未能自动读取手机版 Mindustry 的存档目录。如果你不清楚系统目录结构，不建议继续手动选择。\n\n更推荐的做法：直接打开手机上的 Mindustry 游戏，进入「设置 → 游戏数据 → 导出数据」导出存档压缩包，再回到启动器中导入。\n\n如仍要手动指定，请在下一步选择 Android/data/io.anuke.mindustry/files 目录（内含 saves、maps、mods 等文件夹）。';

  @override
  String get verSelAndroidManualPickContinueBtn => '仍要手动选择';

  @override
  String get verSelAndroidImportSourceTitle => '选择手机存档导入方式';

  @override
  String verSelAndroidImportSourceMsg(String packageName) {
    return '受 Android 分区存储限制，启动器无法直接读取其他应用的 Android/data 目录。\n\n推荐：在手机版 Mindustry 中进入「设置 → 游戏数据 → 导出数据」生成 .zip 压缩包，再直接选择该压缩包导入（所有 Android 版本通用）。\n\n也可以尝试「授权游戏目录」直达 Android/data/$packageName/files 授权读取（部分 Android 13/14+ 系统仍会拦截此目录）。';
  }

  @override
  String get verSelAndroidPickZipBtn => '选择导出压缩包 (.zip)';

  @override
  String get verSelAndroidPickSafBtn => '授权游戏目录';

  @override
  String get verSelAndroidNotInstalledZipMsg =>
      '当前设备未检测到官方手机版 Mindustry（io.anuke.mindustry）。如果你已通过游戏内「设置 → 游戏数据 → 导出数据」导出了存档压缩包，也可以直接选择 .zip 压缩包导入。';

  @override
  String get verSelAndroidExtractingZip => '正在读取并解压存档压缩包...';

  @override
  String get verSelAndroidSafReadFailed =>
      '未能从所选目录读取到存档数据。若系统拦截了 Android/data 授权，请改用游戏内导出的 .zip 压缩包导入。';

  @override
  String get verSelAndroidZipReadFailed =>
      '解压存档压缩包失败，请确认选择的是 Mindustry 导出的有效 .zip 文件。';

  @override
  String get verSelAndroidVersionPromptTitle => '输入手机版 Mindustry 版本号';

  @override
  String get verSelAndroidVersionPromptLabel =>
      '未能自动识别版本，请输入版本号（如 v146、v154.3）';

  @override
  String get verSelAndroidVersionInvalid => '请输入有效版本号，例如 v146 或 154.3';

  @override
  String verSelAndroidFetchingRelease(String version) {
    return '正在匹配并下载 $version 游戏本体...';
  }

  @override
  String verSelAndroidReleaseNotFound(String version) {
    return '未找到 $version 对应的官方游戏本体';
  }

  @override
  String get verSelAndroidDownloadFailed => '对应游戏本体下载未完成，已取消导入';

  @override
  String get verSelAndroidImportFailedTitle => '导入手机版存档失败';

  @override
  String verSelAndroidImportDoneTitle(String tag) {
    return '已创建 [$tag] 并导入手机存档';
  }

  @override
  String versionSelectFolderTooltip(String tag, int count, int liked) {
    return '当前目录 $tag，$count 个版本，$liked 个收藏；点击切换目录';
  }

  @override
  String versionSelectLikedCount(int count) {
    return '$count 个收藏';
  }

  @override
  String get versionSelectRefreshFolder => '刷新目录';

  @override
  String get versionSelectFolderActions => '目录操作';

  @override
  String get versionSelectRenameFolder => '重命名目录';

  @override
  String get versionSelectDeleteFolder => '删除目录';

  @override
  String get versionSelectFilterVanilla => '原版';

  @override
  String get versionSelectFilterCopper => 'Copper';

  @override
  String get versionSelectFilterBeta => '测试';

  @override
  String get versionSelectSearchHint => '搜索版本名称、发行号或路径…';

  @override
  String versionSelectStarredOnlyHint(int count) {
    return '只看收藏（$count 个）';
  }

  @override
  String versionSelectStarredChip(int count) {
    return '收藏 $count';
  }

  @override
  String get versionSelectNeverLaunched => '尚未启动过';

  @override
  String get versionSelectUnstarHint => '取消收藏';

  @override
  String get versionSelectStarHint => '收藏版本';

  @override
  String get versionSelectLoadingList => '正在读取版本列表…';

  @override
  String versionSelectEmptySearchTitle(String query) {
    return '没有匹配「$query」的版本';
  }

  @override
  String get versionSelectEmptyStarredTitle => '还没有收藏的版本';

  @override
  String get versionSelectEmptyCategoryTitle => '这个分类下还没有版本';

  @override
  String get versionSelectEmptySearchMsg => '换个关键词试试，或清空筛选条件';

  @override
  String get versionSelectEmptyStarredMsg => '点版本卡片右上角的星标即可收进收藏';

  @override
  String get versionSelectEmptyCategoryMsg => '导入本地游戏，或添加一个已有游戏目录';

  @override
  String get mindustryDlCategories => '版本分类';

  @override
  String get mindustryDlRefreshList => '刷新版本列表';

  @override
  String mindustryDlAllTooltip(int count) {
    return '全部版本（$count）';
  }

  @override
  String get mindustryDlByBuild => '下载指定 build';

  @override
  String get mindustryDlHeroTitle => 'Mindustry 游戏本体';

  @override
  String get mindustryDlHeroSubtitle => '选一个版本下载游戏本体，下载时再设置名称与启动方式';

  @override
  String get mindustryDlLatestTitle => '最新版本';

  @override
  String get mindustryDlLatestSub => '一键下载最新正式版与预览版';

  @override
  String get mindustryDlLatestRelease => '最新正式版';

  @override
  String get mindustryDlLatestBe => '最新预览版';

  @override
  String mindustryDlAllCount(int count) {
    return '全部 ($count)';
  }

  @override
  String get mindustryDlSearchHint => '搜索版本名称或发行号…';

  @override
  String get mindustryDlErrorTitle => '没能拿到版本列表';

  @override
  String get mindustryDlErrorMsg => '网络错误，请检查网络环境后再重试';

  @override
  String get mindustryDlEmptyCategoryMsg => '换个分类看看，或刷新版本列表';

  @override
  String get mindustryDlBadgeBe => '测试 BE';

  @override
  String mindustryDlReleasedOn(String date) {
    return '发布于 $date';
  }

  @override
  String get mindustryDlDownloadThis => '下载此版本';

  @override
  String get mindustryDlCreateNewVersion => '创建新版本';

  @override
  String get mindustryDlReuseBodyNotice =>
      '本机本体库已有此版本的游戏文件，将直接复用并创建一个新版本，无需重新下载。';

  @override
  String get mindustryDlCopyVersion => '复制版本号';

  @override
  String get mindustryDlNoAsset => '该版本没有本体';

  @override
  String get mindustryDlNoSource => '没有可用来源';

  @override
  String get mindustryDlSourceCn => '国内源';

  @override
  String get mindustryDlSourceOfficial => '官方源';

  @override
  String get mindustryDlNameExists => '名称已存在';

  @override
  String get mindustryDlGameName => '游戏名称';

  @override
  String get mindustryDlLoaderMode => '启动方式';

  @override
  String get mindustryDlVanillaJar => '原版 Jar';

  @override
  String mindustryDlSourceLabel(String source) {
    return '下载来源: $source';
  }

  @override
  String get mindustryDlStart => '开始下载';

  @override
  String get mindustryDlEnterBuild => '请输入 build 号';

  @override
  String mindustryDlBuildNotFound(String build) {
    return '没有 build $build 这个版本';
  }

  @override
  String mindustryDlFetchFailed(String reason) {
    return '获取失败：$reason';
  }

  @override
  String get mindustryDlBuildLabel => 'build 号';

  @override
  String get mindustryDlBuildHint => 'MindustryBuilds 的 tag 即 build 号，例如 27793';

  @override
  String get mindustryDlQuerying => '查询中';

  @override
  String get mindustryDlQueryVersion => '查询版本';

  @override
  String updateDialogCurrentVersion(String version, String build) {
    return '当前版本：$version (Build $build)';
  }

  @override
  String get updateDialogChecking => '正在查询…';

  @override
  String get updateDialogCheckFailed => '查询失败，检查网络后重试';

  @override
  String get updateDialogUpToDate => '已经是最新版本';

  @override
  String get updateDialogConfirmTitle => '现在更新？';

  @override
  String updateDialogConfirmInstaller(String name) {
    return '将下载并运行安装程序（$name）。安装时启动器会退出，装完重新打开即可\n\n更新期间请不要强制关闭启动器';
  }

  @override
  String updateDialogConfirmPackage(String name) {
    return '将下载更新包（$name）。下载完启动器会退出、自动覆盖并重新打开，用户数据不受影响\n\n更新期间请不要强制关闭启动器';
  }

  @override
  String get updateDialogNow => '现在更新';

  @override
  String get updateDialogOpenPage => '前往下载页';

  @override
  String get updateDialogDownloadInstall => '下载并安装';

  @override
  String get updateDialogDownloadPkg => '下载更新包';

  @override
  String get gameLogDialogTitle => '日志文件';

  @override
  String get gameLogCrashTitle => '崩溃日志';

  @override
  String gameLogReadNotFound(String name) {
    return '读取崩溃日志失败：文件不存在（$name）';
  }

  @override
  String gameLogReadFailed(String error) {
    return '读取崩溃日志失败：$error';
  }

  @override
  String get gameLogCopied => '已复制崩溃日志';

  @override
  String get gameLogNoCrashLogs => '暂无崩溃日志';

  @override
  String get gameLogEmptyFile => '（文件为空）';

  @override
  String get javaMissingTitle => '缺少 Java';

  @override
  String javaMissingBody(String version) {
    return '本机没有找到可用的 Java，游戏无法启动。\n可以现在下载一个（推荐 Java $version，装好会自动加入列表），也可以到「设置 - 启动」里手动添加已有的 Java。';
  }

  @override
  String get variantCopySuffix => '副本';

  @override
  String get variantDialogTitle => '新建变体';

  @override
  String variantSharedJarNotice(String tag) {
    return '游戏本体与 [$tag] 共用，新版本默认开启存档隔离';
  }

  @override
  String get variantNewTagLabel => '新版本标签';

  @override
  String get variantInheritData => '要继承的数据';

  @override
  String get commonView => '查看';

  @override
  String get commonSelect => '选择';

  @override
  String get commonDelete => '删除';

  @override
  String get commonSearch => '搜索';

  @override
  String get commonAccept => '接受';

  @override
  String get commonDecline => '拒绝';

  @override
  String get commonIgnore => '忽略';

  @override
  String get commonRestore => '还原';

  @override
  String get commonGotIt => '知道了';

  @override
  String get commonOpenSettings => '前往设置';

  @override
  String get commonFirstPage => '第一页';

  @override
  String get commonPrevPage => '上一页';

  @override
  String get commonNextPage => '下一页';

  @override
  String get commonLastPage => '最后一页';

  @override
  String commonPageOf(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String commonUpdatedAgo(String time) {
    return '更新于 $time';
  }

  @override
  String get commonLoadMore => '加载更多';

  @override
  String get commonEndOfList => '已经到底了';

  @override
  String get commonLoading => '正在加载…';

  @override
  String get modSortHeat => '热度';

  @override
  String get modSortExplore => '探索';

  @override
  String get modSortUpdated => '最近更新';

  @override
  String get modSortDownloads => '下载量';

  @override
  String get modSortStars => '星标';

  @override
  String get modSortNewest => '最新发布';

  @override
  String get modIndexEmptyError => '模组索引为空或无法解析';

  @override
  String get modListHeroTitle => 'Mindustry 模组列表';

  @override
  String get modListSourceCompact => 'MDTCopper/mindustry-data-index · 公共索引';

  @override
  String get modListSourceFull =>
      'MDTCopper/mindustry-data-index · 公共数据索引 · 点标题切换数据来源';

  @override
  String modListStatsBar(int total, int visible, int page) {
    return '共 $total 个模组 · 当前显示 $visible 个 · 第 $page 页';
  }

  @override
  String get modListClickHint => '单击查看版本与下载';

  @override
  String get modListRefreshHint => '刷新模组列表';

  @override
  String get modListSourceMenuHeader => '数据来源 · MDTCopper/mindustry-data-index';

  @override
  String get modListAdjustMirror => '前往设置调整 GitHub 镜像';

  @override
  String get modListVersionHint => '游戏版本';

  @override
  String get modListVersionAny => '不限版本';

  @override
  String modListVersionCurrent(String release) {
    return '当前版本 $release';
  }

  @override
  String get modListVersionV154 => 'v154 及以上';

  @override
  String get modListVersionV147 => 'v147 及以上';

  @override
  String get modListSearchCompact => '搜索模组…';

  @override
  String get modListSearchFull => '搜索模组名称、作者或简介…';

  @override
  String get modListSortHint => '排序';

  @override
  String get modListOrderDescHint => '当前降序，点击升序';

  @override
  String get modListOrderAscHint => '当前升序，点击降序';

  @override
  String get modListOrderDesc => '降序';

  @override
  String get modListOrderAsc => '升序';

  @override
  String get modListSearchBtnHint => '按关键词搜索模组';

  @override
  String get modListAllTypes => '全部类型';

  @override
  String get modListMirrorNotice => '国内访问github受限，可去设置调整github镜像策略';

  @override
  String get modListCachedFallback => '刷新失败，正在显示缓存的模组列表';

  @override
  String get modListEmptyTitle => '没有找到任何模组';

  @override
  String get modListEmptyMsg => '换个关键词或调整版本 / 类型筛选试试';

  @override
  String get modListFetchFailedTitle => '模组列表获取失败';

  @override
  String get modListFetchFailedMsg => '检查网络或代理后重试；国内网络可到设置调整 GitHub 镜像策略';

  @override
  String get modListSectionTitle => '模组列表';

  @override
  String modListSectionStats(int total) {
    return '共 $total 个';
  }

  @override
  String get modDlMissingTitle => '缺少模组信息';

  @override
  String get modDlMissingMsg => '请从模组列表重新进入该页面';

  @override
  String get modDlTagScripts => '脚本';

  @override
  String get modDlNoVersion => '未获取版本';

  @override
  String modDlLatestTag(String tag) {
    return '最新 $tag';
  }

  @override
  String get modDlDownloadSource => '下载源码';

  @override
  String get modDlDownloadLatest => '下载最新版本';

  @override
  String get modDlDetails => '模组详情';

  @override
  String get modDlLinksHeader => '模组链接';

  @override
  String get modDlRepoLink => '源码仓库';

  @override
  String get modDlAuthorLink => '作者主页';

  @override
  String get modDlGithubReleases => '在 GitHub 查看发布';

  @override
  String get modDlIndexNotice =>
      '模组版本数据来自公共数据索引（GitHub raw），国内访问受限时可去设置调整 GitHub 镜像策略';

  @override
  String get modDlFetchFailedTitle => '版本数据获取失败';

  @override
  String get modDlFetchFailedMsg => '没能从公共数据索引取到该模组的版本文件；检查网络 / 代理后点「重试」';

  @override
  String get modDlNoReleaseTitle => '该模组没有可用的发布版本';

  @override
  String get modDlNotIndexedTitle => '索引里没有该模组的版本数据';

  @override
  String get modDlNotIndexedMsg => '公共数据索引还没收录这个模组的版本，稍后再试或从 GitHub 查看';

  @override
  String get modDlJavaNoJarMsg => '版本文件里只有已删除的留档版本；Java 模组需要编译后的 jar 才能载入';

  @override
  String get modDlSourceFallbackMsg => '可以点「下载最新版本」获取仓库源码；开发中的模组可能无法正常载入';

  @override
  String get modDlReleasesTitle => '发布版本';

  @override
  String get modDlReleasesHint => '单击选择下载文件 · 右键更多操作';

  @override
  String modDlDownloadCount(int count) {
    return '$count 次';
  }

  @override
  String get modDlReleaseDetails => '版本详情';

  @override
  String get modDlMetaVersionRange => '版本范围';

  @override
  String get modDlMetaTotalDownloads => '总下载量';

  @override
  String get modDlMetaType => '类型';

  @override
  String get modDlMetaLatest => '最新版本';

  @override
  String get modDlMetaNotIndexed => '索引未收录版本数据';

  @override
  String get modDlMetaNoRelease => '没有可用的发布版本';

  @override
  String get modDlMetaFetchErr => '获取失败（网络或数据索引问题）';

  @override
  String get modDlDescription => '描述';

  @override
  String get modDlWarningTitle => '警告！';

  @override
  String modDlSheetTitle(String name, String tag) {
    return '下载 : $name $tag';
  }

  @override
  String modDlSheetTitleSource(String name, String tag) {
    return '下载源码 : $name $tag';
  }

  @override
  String get modDlPickOtherPath => '选择其他路径';

  @override
  String get modDlJavaSourceWarn => '注意：未经编译的 java 源码无法直接载入';

  @override
  String get modDlNoAssetWarn => '该版本未发布资源，请尝试下载其他版本';

  @override
  String get modDlNoAssetAutoSource => '该版本未发布资源，将自动下载该版本的源码';

  @override
  String get modDlPickFileHint => '选择要下载的文件，体积最大一般为 mod 本体';

  @override
  String get modDlUnknownSize => '大小未知';

  @override
  String get modDlNoVersionSelected => '未选中任何版本，请先选择版本或自定义存储路径';

  @override
  String get modDlSavePath => '存储路径';

  @override
  String get modDlTargetCurrentVersion => '将下载到当前选中的版本';

  @override
  String get modDlUnisolatedWarn => '当前版本未隔离，将下载至默认路径，建议到设置中开启隔离模式';

  @override
  String get mapModeSurvival => '生存';

  @override
  String get mapModeSandbox => '沙盒';

  @override
  String get mapModeAttack => '进攻';

  @override
  String get mapModeUnknown => '未标注';

  @override
  String get mapFetchFailedMsg => '地图列表获取失败，检查网络或代理后重试';

  @override
  String get mapHeroTitle => 'mindustry.top 地图站';

  @override
  String get mapSourceBadge => '社区源';

  @override
  String get mapSourceCompact => '社区地图 · 按发布时间排序';

  @override
  String get mapSourceFull => '社区地图 · 按最新发布排序 · 点标题切换数据来源';

  @override
  String mapStatsLine(int loaded, int visible) {
    return '已加载 $loaded 张 · 显示 $visible 张';
  }

  @override
  String get mapStatsNoTarget => ' · 未选下载版本';

  @override
  String mapStatsTarget(String tag) {
    return ' · 下载至 $tag';
  }

  @override
  String get mapRefreshHint => '刷新地图列表';

  @override
  String get mapSourceMenuHeader => '数据来源 · mindustry.top 社区地图站';

  @override
  String get mapClearAndRefresh => '清空筛选并刷新';

  @override
  String get mapSearchCompact => '搜索地图…';

  @override
  String get mapSearchFull => '搜索地图名称或简介…';

  @override
  String get mapAllVersions => '全部版本';

  @override
  String get mapSearchBtnHint => '按关键词搜索地图';

  @override
  String get mapFetchFailedTitle => '地图列表获取失败';

  @override
  String get mapEmptyNoneTitle => '还没有加载到地图';

  @override
  String get mapEmptyNoMatchTitle => '没有匹配的地图';

  @override
  String get mapEmptyNoneMsg => '点上方「刷新」重新拉取社区地图列表';

  @override
  String get mapEmptyNoMatchMsg => '换个关键词或清空玩法 / 版本筛选试试';

  @override
  String get mapSectionTitle => '地图列表';

  @override
  String get mapViewDetails => '地图详情';

  @override
  String mapSectionStats(int loaded, int visible) {
    return '已加载 $loaded 张，显示 $visible 张';
  }

  @override
  String get mapSectionHint => '单击查详情 · 行尾直接下载';

  @override
  String get mapNoDescription => '暂无简介';

  @override
  String get mapDownloadToCurrent => '下载到当前版本';

  @override
  String get mapPickVersionTitle => '先选一个版本';

  @override
  String get mapPickVersionContent => '地图要放进某个版本的地图目录，先在主页选一个版本';

  @override
  String get mapUnsupportedTitle => '该版本不支持';

  @override
  String mapUnsupportedContent(String tag) {
    return '[$tag] 是 v126 之前的版本，无法指定游戏数据目录，放进去游戏读不到';
  }

  @override
  String get mapDetailFailed => '详情获取失败，检查网络或代理后重试';

  @override
  String get mapDetailLoading => '载入详情…';

  @override
  String mapMetaAuthor(String author) {
    return '作者：$author';
  }

  @override
  String mapMetaInternalName(String name) {
    return '地图内部名：$name';
  }

  @override
  String mapMetaBuild(String build) {
    return '保存时 build：$build';
  }

  @override
  String mapMetaSavedAt(String time) {
    return '保存时间：$time';
  }

  @override
  String mapMetaWave(String wave) {
    return '波次：$wave';
  }

  @override
  String mapMetaMods(String mods) {
    return '依赖 mod：$mods';
  }

  @override
  String get blueprintComingSoon => '蓝图站接入中，暂未开放';

  @override
  String get accountNameEmptyError => '游戏内名称不能为空';

  @override
  String accountIdentitySaved(String name) {
    return '已保存游戏内身份：$name';
  }

  @override
  String get accountNameColorTitle => '名字颜色';

  @override
  String get accountBbsLoggedIn => '已登录 BBS';

  @override
  String get accountLoginFailedTitle => '登录没成功';

  @override
  String get accountLoginLinkCopied => '已复制登录链接';

  @override
  String get accountLogoutTitle => '退出 BBS 账号？';

  @override
  String get accountLogoutMsg => '会撤销这个启动器的登录凭证并清掉本地账号信息；云端存档不受影响';

  @override
  String get accountLogoutBtn => '退出登录';

  @override
  String get accountCommunityTitle => '社区账号';

  @override
  String get accountNotSignedIn => '未登录';

  @override
  String get accountSignedIn => '已登录';

  @override
  String get accountSigningIn => '登录中…';

  @override
  String get accountSignInBbs => '登录 BBS';

  @override
  String get accountCommunityUnconfigured => '社区功能未配置';

  @override
  String get accountOverrideOffSub => '不覆写：按游戏内设置';

  @override
  String get accountOverrideOnBbsSub => '启动前覆写 settings.bin（默认使用 BBS 用户名）';

  @override
  String get accountOverrideOnSub => '启动前覆写 settings.bin';

  @override
  String get accountIdentityTitle => '游戏内身份';

  @override
  String get accountPlayerName => '游戏内名称';

  @override
  String accountPlayerNameBbsHint(String name) {
    return '默认使用 BBS 用户名（$name）';
  }

  @override
  String get accountOverrideOnLaunch => '启动前覆写';

  @override
  String get accountNoClientIdHint => '这个构建没配 BBS client_id，社区功能不可用';

  @override
  String get accountLoginMethod => '登录方式';

  @override
  String get accountLoginBrowser => '系统浏览器授权';

  @override
  String get accountLoginLink => '登录链接';

  @override
  String get accountPhoneLabel => '手机号';

  @override
  String get accountVerified => '已验证';

  @override
  String get accountUnverified => '未验证';

  @override
  String get accountProfileLabel => '账号资料';

  @override
  String get accountPhoneUnverifiedWarn => '手机号未验证时云端写操作会被拒，去 BBS 完成验证';

  @override
  String get accountCommunitySubIn => '云存档、联机与好友都用这个账号';

  @override
  String get accountCommunitySubOut => '登录后可同步云存档、联机与加好友';

  @override
  String friendsUserFallback(String id) {
    return '用户 $id';
  }

  @override
  String get friendsDeleteTitle => '删除好友';

  @override
  String friendsDeleteMsg(String name) {
    return '确定把 $name 从好友列表删掉？';
  }

  @override
  String get friendsSearchHint => '搜索好友';

  @override
  String get friendsAddHint => '添加好友';

  @override
  String get friendsTitle => '好友';

  @override
  String get friendsSignInTitle => '登录后查看好友';

  @override
  String get friendsSignInMsg => '登录社区账号后才能加好友、看到谁在线';

  @override
  String get friendsGoSignIn => '去登录';

  @override
  String get friendsRequestsTitle => '好友请求';

  @override
  String friendsRequestsPending(int count) {
    return '$count 条待处理';
  }

  @override
  String friendsOnlineSummary(int online, int total) {
    return '在线 $online / 共 $total';
  }

  @override
  String get friendsRefreshing => '刷新中…';

  @override
  String get friendsLoading => '正在读取好友…';

  @override
  String get friendsEmptyTitle => '还没有好友';

  @override
  String get friendsEmptyNoMatch => '没有匹配的好友';

  @override
  String get friendsEmptyMsg => '点右上角按用户名或数字 ID 添加好友';

  @override
  String get friendsEmptyNoMatchMsg => '换个关键词试试';

  @override
  String get friendsAddTip => '加好友可以按用户名搜，搜不到再填数字用户 ID';

  @override
  String get friendsSomeone => '有玩家';

  @override
  String friendsWantsToAdd(String name) {
    return '$name 想加你为好友';
  }

  @override
  String get friendsOnline => '在线';

  @override
  String friendsPlaying(String activity) {
    return '正在玩 $activity';
  }

  @override
  String get friendsOffline => '离线';

  @override
  String get friendsInRoom => '已在房间';

  @override
  String get friendsInvited => '已邀请';

  @override
  String friendsCooldown(int sec) {
    return '冷却 ${sec}s';
  }

  @override
  String get friendsInvite => '邀请';

  @override
  String get friendsJoin => '加入';

  @override
  String get friendsRequestJoin => '申请加入';

  @override
  String get friendsCannotJoin => '不可进';

  @override
  String get friendsAddDialogMsg => '按用户名搜人；搜不到也可以直接填对方的数字用户 ID';

  @override
  String get friendsEnterUsernameErr => '输入用户名再搜';

  @override
  String get friendsNotLoggedInErr => '还没登录或连不上服务器';

  @override
  String get friendsNoSearchResult => '没搜到人（服务端已排除自己和已有好友）';

  @override
  String get friendsUsernameOrIdHint => '用户名 / 数字 ID';

  @override
  String get friendsSearching => '搜索中…';

  @override
  String friendsAddById(int id) {
    return '按 ID 添加用户 $id';
  }

  @override
  String get notifyTitle => '账户通知';

  @override
  String notifyUnreadCount(int count) {
    return '未读 $count 条';
  }

  @override
  String get notifyMarkAllRead => '全部已读';

  @override
  String get notifyEmptyTitle => '还没有通知';

  @override
  String get notifyEmptyMsg => '好友请求、联机邀请会出现在这里';

  @override
  String get notifyUnreadBadge => '未读';

  @override
  String get notifyProcessing => '处理中…';

  @override
  String get notifyAcceptInvite => '接受邀请';

  @override
  String get notifyNotLoggedIn => '还没登录';

  @override
  String get notifyFriendAccepted => '已同意好友请求';

  @override
  String get notifyFriendDeclined => '已拒绝好友请求';

  @override
  String get notifyJoinFailed => '没进得去，详情看提示';

  @override
  String get notifyJoinedRoom => '已进入房间';

  @override
  String get notifyIgnoreFailed => '没忽略掉，详情看提示';

  @override
  String get notifyIgnoredInvite => '已忽略这条邀请';

  @override
  String get notifyActionFailedTitle => '没成功';

  @override
  String get loaderJarLabel => 'Copper 模组加载器';

  @override
  String get loaderPickerTitle => '选择 Copper 模组加载器';

  @override
  String get loaderPickLocal => '选本地 jar…';

  @override
  String get loaderCopyFailed => '无法把加载器复制进加载器库';

  @override
  String get loaderRecommendedTag => '  ·  推荐';

  @override
  String get loaderUnsupportedTag => '  ·  不支持当前游戏版本';

  @override
  String get loaderNoneVanilla => '不用加载器（原版启动）';

  @override
  String get loaderDownloaded => '（已下载）';

  @override
  String get loaderDownloadedCurrent => '（已下载，当前在用）';

  @override
  String loaderDownloadTag(String tag) {
    return '$tag（下载）';
  }

  @override
  String loaderMinCompatDesc(String ver) {
    return '最低兼容 Mindustry v$ver；库里已有的直接复用，不重复下载';
  }

  @override
  String loaderGameCompatDesc(String ver) {
    return '当前游戏版本 $ver；库里已有的直接复用，不重复下载';
  }

  @override
  String loaderNoCompatWarn(String ver) {
    return '适配表里没有标记兼容 $ver 的加载器，选了可能启动失败';
  }

  @override
  String get loaderSelectHint => '选一个加载器';

  @override
  String get loaderQueryingRemote => '正在查询远程版本…';

  @override
  String get missingModsTitle => '这些模组没补回来';

  @override
  String get cloudBackupTargetFallback => '这个版本';

  @override
  String get cloudBackupTitle => '本机自备份';

  @override
  String cloudBackupDesc(String target, int keep) {
    return '$target每次被云端存档覆盖之前，都会先把本机那份留在这里（只保留最近 $keep 份）。选一份就能把本机覆盖回去 —— 覆盖前还会再留一份新的，所以这一步同样能退回去。';
  }

  @override
  String get cloudBackupEmpty => '还没有备份。每次用云端存档覆盖本机时会自动留一份。';

  @override
  String get onlinePresetInviteOnly => '仅邀请';

  @override
  String get onlinePresetFriends => '仅好友';

  @override
  String get onlinePresetPublic => '公开';

  @override
  String get onlineNeedAccountTitle => '需要社区账号';

  @override
  String get onlineNeedAccountText =>
      '创建 / 加入房间需要先登录社区账号；LanLink 用社区模组房间码，不登录也能加入';

  @override
  String get onlineServiceDownTitle => '联机服务暂不可用';

  @override
  String get onlineRelayDownText => '联机中继当前不可用，开房后可能连不上';

  @override
  String get onlineFeatureClosedText => '联机功能当前未开放';

  @override
  String get onlineReconnectingTitle => '联机断开，正在重连';

  @override
  String onlineReconnectAttempt(int attempt, String suffix) {
    return '第 $attempt/3 次$suffix';
  }

  @override
  String get onlineChannelErrorTitle => '联机通道异常';

  @override
  String onlineRetryAfterSec(int sec) {
    return '$sec 秒后可重试';
  }

  @override
  String get onlineNetworkUnstableTitle => '网络不稳定';

  @override
  String onlineHeartbeatFailText(int count) {
    return '心跳失败 $count 次，游戏里可能卡顿';
  }

  @override
  String get onlineRoomClosingTitle => '房间正在关闭';

  @override
  String get onlineRoomExpiredTitle => '房间已过期';

  @override
  String get onlineRoomClosedHint => '房间关闭后房间码会失效，需要重新开房';

  @override
  String get onlineLanLinkJoinedTitle => 'LanLink 已加入';

  @override
  String get onlineLanLinkLeave => '离开 LanLink 房间';

  @override
  String get onlineLanLinkRoomFallback => 'LanLink 房间';

  @override
  String onlineLanLinkLocalBridge(String code, String name, String addr) {
    return '$code  $name · 本机桥 $addr；进游戏在「局域网游戏」里找它';
  }

  @override
  String get onlineStatusSubtitle => '创建房间、加入房间与房间运行状态都在这里';

  @override
  String get onlineRestoringRoom => '正在恢复房间…';

  @override
  String get onlineCreatingRoom => '正在开启房间…';

  @override
  String get onlineJoiningRoom => '正在加入房间…';

  @override
  String get onlineRefreshRoomHint => '刷新房间状态';

  @override
  String get onlineRoleHost => '房主';

  @override
  String get onlineRoleMember => '成员';

  @override
  String get onlineStatusActive => '进行中';

  @override
  String get onlineStatusClosing => '正在关闭';

  @override
  String get onlineStatusExpired => '已过期';

  @override
  String get onlineSignedOutPrompt =>
      '创建或加入房间需要先登录社区账号；LanLink 用社区模组的房间码，不登录也能加入。';

  @override
  String get onlineLanLinkJoin => 'LanLink 加入';

  @override
  String get onlineTabCreate => '创建房间';

  @override
  String get onlineTabJoin => '加入房间';

  @override
  String get onlineRoomNameLabel => '房间名';

  @override
  String get onlineRoomNameHint => '好友在邀请里看到的房间名';

  @override
  String get onlineMaxPlayersTitle => '人数';

  @override
  String get onlineMaxPlayersDesc => '房间最多容纳的玩家数';

  @override
  String onlinePlayerCountOption(int count) {
    return '$count 人';
  }

  @override
  String get onlineApprovalTitle => '进房需我同意';

  @override
  String get onlineApprovalOnDesc => '符合加入条件的人也要我同意才进得来';

  @override
  String get onlineApprovalOffDesc => '符合条件的人拿到房间码就能直接进';

  @override
  String get onlineApprovalUnsupported => '服务端暂不支持「需我同意」这一项';

  @override
  String get onlineJoinPresetLabel => '加入方式预设';

  @override
  String get onlineReloadCaps => '重新读取联机能力';

  @override
  String get onlineRoomCodeLabel => '房间码';

  @override
  String get onlineRoomCodeHint => '6~12 位房间码，可粘贴整段分享文本';

  @override
  String get onlineJoinHint =>
      '向房主要 6 位房间码；房间码只是入口，能不能进看房主设的加入方式。加入后启动游戏，在「局域网游戏」里找房间。';

  @override
  String get onlinePasteCode => '粘贴房间码';

  @override
  String get onlineLanLinkDesc =>
      'LanLink 用社区模组的 MDT-XXXXXX 房间码加入；它和官方联机都占本机 6567 端口，两者不能同时开。加入后进游戏，在「局域网游戏」里找房间。';

  @override
  String get onlineCollapseAdvanced => '收起高级选项';

  @override
  String get onlineExpandAdvanced => '展开高级选项';

  @override
  String get onlineLoadingCaps => '正在读取服务端能力…';

  @override
  String get onlineVisibilityTitle => '谁能看到房间';

  @override
  String get onlineVisibilityDesc => '只决定房间会不会出现在大厅列表里';

  @override
  String get onlineJoinPolicyTitle => '谁能加入';

  @override
  String get onlineJoinPolicyDesc => '只决定谁有资格进这个房间';

  @override
  String get onlineOrthoHint => '可见范围与加入方式是两个正交选项；「需我同意」是独立的开关。';

  @override
  String get onlineApprovalBadge => '需我同意';

  @override
  String get onlineLaunchCurrentGame => '启动当前游戏';

  @override
  String get onlineInviteFriends => '邀请好友';

  @override
  String get onlineShareRoom => '分享房间信息';

  @override
  String get onlineShareRoomLabel => '房间信息';

  @override
  String get onlineCopyDiag => '复制诊断';

  @override
  String get onlineDiagLabel => '诊断信息';

  @override
  String get onlineRebuildRoom => '重建房间';

  @override
  String get onlineClosingRoom => '正在关闭…';

  @override
  String get onlineCloseRoom => '关闭房间';

  @override
  String get onlineLeavingRoom => '正在离开…';

  @override
  String get onlineLeaveRoom => '离开房间';

  @override
  String get onlineNoCodeVisibility => '这个可见范围没有房间码，只能靠邀请进入';

  @override
  String get onlineCodeAfterStart => '开启房间后显示房间码';

  @override
  String get onlineMembersInvitesTitle => '房间成员与邀请';

  @override
  String get onlineReceivedInvitesTitle => '收到的邀请';

  @override
  String get onlineMembersInvitesSub => '成员、待处理的加入申请与房间邀请';

  @override
  String get onlineReceivedInvitesSub => '好友发来的房间邀请 5 分钟内有效';

  @override
  String get onlineRefreshListHint => '刷新列表';

  @override
  String get onlineInvitesSignInTitle => '登录后查看房间邀请';

  @override
  String get onlineInvitesSignInMsg => '好友在房间里点「邀请」后，这里会出现可加入的房间';

  @override
  String get onlineNoMembersTitle => '还没有成员加入';

  @override
  String get onlineNoMembersMsg => '把房间码发给朋友，或点上方「邀请好友」';

  @override
  String get onlineNoRequestsTitle => '还没有待处理的加入申请';

  @override
  String get onlineNoRequestsMsg => '有人申请加入时，这里会出现同意 / 拒绝按钮';

  @override
  String get onlineNoInvitesTitle => '还没有收到邀请';

  @override
  String get onlineNoInvitesMsg => '好友在「好友」页或房间里点「邀请」；也可以直接把房间码发给朋友';

  @override
  String get onlineSelfLabel => '我';

  @override
  String get onlineRequestSent => '已发送';

  @override
  String get onlineAddFriend => '加好友';

  @override
  String get onlineAppliedDefault => '申请加入房间';

  @override
  String onlineAppliedAgo(String time) {
    return '$time申请';
  }

  @override
  String get onlineRoomFallback => '房间';

  @override
  String onlineInvitedYouTo(String id, String room) {
    return '用户 $id 邀请你加入$room';
  }

  @override
  String get onlineInviteValidity => '邀请 5 分钟内有效，加入后会占用房间名额';

  @override
  String get onlineRulesTitle => '联机说明与规则';

  @override
  String get onlineRulesSub => '房间码、可见范围与端口占用的说明';

  @override
  String get onlineCollapseRules => '收起说明与规则';

  @override
  String get onlineExpandRules => '展开说明与规则';

  @override
  String get onlineRule1 => '房间码只发给信任的人，不要发到公开场合；房间码只是入口，能不能进看房间的加入方式。';

  @override
  String get onlineRule2 => '可见范围只决定谁能发现房间，加入方式只决定谁有资格；大厅点击、邀请链接同样只是入口。';

  @override
  String get onlineRule3 =>
      '房间数据由社区中继转发，服务器忙的时候要等一会儿才能连上；进游戏后在「局域网游戏」里找房间，找不到再直连页面提示的地址。';

  @override
  String get onlineRule4 =>
      '房间开启后，房间名 / 人数 / 可见范围 / 加入方式都不能改；要改先关闭房间再重新开房，房间码会跟着换。';

  @override
  String get onlineRule5 =>
      'LanLink 走社区模组的房间码（MDT-XXXXXX），与官方联机不能同时开：两者都占本机 6567 端口。';

  @override
  String get onlineMyRoom => '我的房间';

  @override
  String onlineNamedRoom(String name) {
    return '$name 的房间';
  }

  @override
  String get onlineNeedAccountContent => '创建或加入房间需要先登录社区账号';

  @override
  String onlineCopiedLabel(String label) {
    return '已复制$label';
  }

  @override
  String get onlineServerClosedTitle => '服务端暂未开放';

  @override
  String get onlineEmptyCodeErr => '还没有房间码，先向房主要 6 位房间码';

  @override
  String get onlineInvalidCodeErr => '房间码格式不对，请输入 6~12 位十六进制';

  @override
  String get onlineLeaveOfficialFirstTitle => '先退出官方联机房间';

  @override
  String get onlineLeaveOfficialFirstContent =>
      'LanLink 与官方联机都占本机 6567 端口，同时开会冲突';

  @override
  String get onlineLanLinkJoinedNoticeTitle => '已加入 LanLink 房间';

  @override
  String onlineLanLinkJoinedNoticeContent(String code, String name) {
    return '$code $name · 进游戏在「局域网游戏」里找它';
  }

  @override
  String get onlineLanLinkLeftToast => '已离开 LanLink 房间';

  @override
  String get onlineSelectVersionFirst => '先在主页选一个游戏版本';

  @override
  String get onlineLeaveRoomTitle => '退出房间？';

  @override
  String get onlineLeaveRoomMsg => '退出后要重新拿房间码或邀请才能回来。';

  @override
  String get onlineCloseRoomTitle => '关闭房间？';

  @override
  String get onlineCloseRoomMsg => '关闭后房间码会失效，成员会被断开；重新开房会生成新的房间码。';

  @override
  String get onlineOnlyHostRebuildTitle => '只有房主能重建';

  @override
  String get onlineOnlyHostRebuildContent => '成员先退出房间，再让房主重新开房';

  @override
  String get onlineCloseFailedTitle => '房间没关掉';

  @override
  String get onlineTryAgainShortly => '稍等一下再试';

  @override
  String get onlineStartRoomFirstTitle => '先开启房间';

  @override
  String get onlineStartRoomFirstContent => '房间开启后才能邀请好友';

  @override
  String onlineShareTemplate(String name, String code) {
    return '【Copper 联机】$name\n房间码 $code\n房间码只是入口；能不能进看房间的加入方式\n用 Copper 启动器 → 联机 → 加入房间，输入这个码';
  }

  @override
  String get onlineRoomGeneric => '联机房间';

  @override
  String get onlineStageSignedOutTitle => '还没登录社区账号';

  @override
  String get onlineStageIdleTitle => '还没有开启房间';

  @override
  String get onlineStageSignedOutSub => '登录后即可创建房间、用房间码加入好友的房间';

  @override
  String get onlineStageIdleSub => '创建房间并把房间码发给朋友，或用房间码加入';

  @override
  String get onlineStageCreatingSub => '正在向社区中继申请房间，稍等片刻';

  @override
  String get onlineStageJoiningSub => '正在校验房间码并接入联机通道';

  @override
  String get onlineStageHostingSub => '房间已开启，你是房主；把房间码或邀请发给朋友';

  @override
  String get onlineStageGuestingSub => '你已作为成员加入房间；启动游戏后在「局域网游戏」里找它';

  @override
  String onlinePhaseReconnecting(int attempt, String retry) {
    return '联机断开了，正在重连（$attempt/3）…$retry';
  }

  @override
  String get onlinePhasePreparing => '正在准备联机…';

  @override
  String get onlinePhaseReady => '可以进游戏了';

  @override
  String onlinePhaseFailed(String retry) {
    return '连不上联机服务器$retry';
  }

  @override
  String get onlinePhaseIdle => '房间已开启，等待准备联机';

  @override
  String get onlineProxyErrorHint => '联机通道没起来，先点上面的「重试」';

  @override
  String get onlineProxyPreparingHint => '正在准备联机通道…';

  @override
  String get onlineProxyHostHint => '进游戏并开「主机」房间，好友就能进来';

  @override
  String onlineProxyGuestHint(String addr) {
    return '进游戏 → 加入游戏 → 在「局域网游戏」里找房间（没出现就直连 $addr）';
  }

  @override
  String get onlineRetryNowSuffix => '（正在重试…）';

  @override
  String onlineRetryInSuffix(int sec) {
    return '（$sec 秒后自动重试）';
  }

  @override
  String get onlineVisPrivate => '不在列表里出现';

  @override
  String get onlineVisFriends => '仅好友列表可见';

  @override
  String get onlineVisPublic => '所有人可见';

  @override
  String get onlinePolicyInviteOnly => '仅受邀者';

  @override
  String get onlinePolicyPublic => '任何入口都可进';

  @override
  String get onlinePolicyOpen => '拿到房间码就能进';

  @override
  String get onlinePeerJoining => '加入中';

  @override
  String get onlinePeerDisconnected => '已断开';

  @override
  String onlineOnlineRatio(String online, String max) {
    return '$online / $max 人';
  }

  @override
  String onlineTabMembers(int count) {
    return '成员 $count';
  }

  @override
  String onlineTabRequests(int count) {
    return '申请 $count';
  }

  @override
  String onlineTabInvites(int count) {
    return '邀请 $count';
  }

  @override
  String onlineCurrentPolicy(String vis, String policy) {
    return '当前：$vis · $policy';
  }

  @override
  String get onlineSignInOrCheckNet => '先登录，或检查网络';

  @override
  String get onlineFriendRequestSent => '已发送好友请求';

  @override
  String get onlineAddFriendFailed => '加好友失败';

  @override
  String get onlineInviteDialogTitle => '邀请好友加入';

  @override
  String get onlineInviteIdErr => '填对方的用户 ID（数字）';

  @override
  String get onlineInviteNoFriendsHint => '还没有好友；可以先把房间码发给他，或在下面填用户 ID';

  @override
  String get onlineInviteFriendsHint => '点好友右边的「邀请」，邀请 5 分钟内有效';

  @override
  String get onlineInviteUserIdLabel => '好友用户 ID（数字）';

  @override
  String get onlineInviting => '正在邀请…';

  @override
  String get onlineCopyRoomCode => '复制房间码';

  @override
  String get onlineSendingInvite => '正在发送…';

  @override
  String get onlineSendInvite => '发送邀请';

  @override
  String get onlineLanLinkDialogMsg =>
      '填房主给的 MDT-XXXXXX 房间码；加入后进游戏，在「局域网游戏」里找这个房间';

  @override
  String get onlineLanLinkCodeFormatErr => '房间码是 MDT- 加 6 位，例如 MDT-8FB633';

  @override
  String get onlineLanLinkNotFoundErr => '房间不存在或已关闭';

  @override
  String onlineJoinFailedCode(String code) {
    return '加入失败（$code）';
  }

  @override
  String get onlineJoinFailedGeneric => '加入失败';

  @override
  String onlineJoinFailedErr(String err) {
    return '加入失败：$err';
  }

  @override
  String get onlineLanLinkCodeLabel => '房间码（MDT-XXXXXX）';

  @override
  String get commonUnknown => '未知';

  @override
  String get commonMoreActions => '更多操作';

  @override
  String get cloudSignInOrCheckNet => '请先登录或检查网络连接';

  @override
  String get cloudDefaultSave => '默认存档';

  @override
  String get cloudSignInPrompt => '请先登录社区账号';

  @override
  String get cloudDownloadDoneTitle => '从云端下载完成';

  @override
  String get cloudDownloadFailedTitle => '从云端下载失败';

  @override
  String get cloudNoLocalVersions => '本机还没有已安装的游戏版本';

  @override
  String get cloudBindExistingTitle => '关联到已有版本';

  @override
  String cloudBindPickPrompt(String slot) {
    return '选择要与「$slot」关联的本机版本：';
  }

  @override
  String get cloudTagProcessFailed => '处理版本标签失败';

  @override
  String get cloudUnisolatedTitle => '该版本未开启数据目录隔离';

  @override
  String get cloudUnisolatedContent => '未隔离版本共用默认目录，关联后不会按独立实例区分；如需独立存档请先开启隔离。';

  @override
  String cloudVersionAlreadyBound(String tag, String slot) {
    return '「$tag」当前已关联「$slot」';
  }

  @override
  String cloudSlotAlreadyBound(String profile) {
    return '这份云端存档当前已关联 $profile';
  }

  @override
  String get cloudOverwriteBindTitle => '覆盖现有关联？';

  @override
  String get cloudOverwriteBindNote => '继续将建立新的关联，原关联仅解除绑定，不会删除云端或本机存档。';

  @override
  String get cloudConfirmOverwrite => '确认覆盖';

  @override
  String cloudBoundToast(String tag) {
    return '已关联「$tag」';
  }

  @override
  String get cloudBindFailedTitle => '关联失败';

  @override
  String get cloudUnbindTitle => '解除本机关联？';

  @override
  String get cloudUnbindMsg => '仅解除当前账号下的本机绑定关系，云端槽位与本机存档文件均会保留。';

  @override
  String get cloudUnbindBtn => '解除关联';

  @override
  String get cloudUnboundToast => '已解除关联';

  @override
  String get cloudUnbindFailedTitle => '解除关联失败';

  @override
  String get cloudDeleteSlotTitle => '删除云端存档？';

  @override
  String cloudDeleteSlotMsg(String slot) {
    return '将永久删除「$slot」及其全部历史快照，本机存档不受影响。';
  }

  @override
  String get cloudDeletedToast => '已删除云端存档';

  @override
  String get cloudDeleteFailedTitle => '删除失败';

  @override
  String get cloudMasterControlTitle => '云存档总控';

  @override
  String get cloudEnableTitle => '启用云存档';

  @override
  String get cloudEnableOnDesc => '已开启：各版本按各自云存档开关在启动前拉取、退出后自动上传';

  @override
  String get cloudEnableOffDesc => '总开关已关闭：所有版本暂时都不参与云同步';

  @override
  String get cloudQuotaTitle => '账号云盘配额';

  @override
  String get cloudQuotaSignInHint => '登录后查看云端容量与槽位上限';

  @override
  String get cloudQuotaLoading => '正在读取云端容量…';

  @override
  String get cloudQuotaUnavailable => '暂未读取到容量信息';

  @override
  String cloudQuotaUsed(String used, String limit) {
    return '已用 $used / $limit';
  }

  @override
  String cloudQuotaSnapshots(String size) {
    return ' · 快照合计 $size';
  }

  @override
  String cloudQuotaSlots(int used, int limit, String maxFile) {
    return '槽位 $used/$limit · 单包上限 $maxFile';
  }

  @override
  String get cloudSlotsTitle => '云端存档';

  @override
  String get cloudSlotsSub => '显式管理账号下每份云端存档与本机版本的关联';

  @override
  String get cloudRefreshSlotsHint => '刷新云端存档';

  @override
  String get cloudSignInEmptyTitle => '未登录社区账号';

  @override
  String get cloudSignInEmptyMsg => '登录后自动加载云端槽位列表';

  @override
  String get cloudLoadingSlots => '正在加载云端存档…';

  @override
  String get cloudLoadSlotsFailedTitle => '读取云端存档失败';

  @override
  String get cloudNoOtherSlots => '账号下暂无其他独立云端存档';

  @override
  String get cloudBadgeInCloud => '云端已有';

  @override
  String get cloudBadgeRecorded => '已记录';

  @override
  String get cloudBadgeNotUploaded => '未上传';

  @override
  String cloudDefaultBoundUnisolated(String tag) {
    return '已关联未隔离「$tag」';
  }

  @override
  String get cloudDefaultSharedHint => '未隔离目录共用唯一默认存档';

  @override
  String get cloudPullToDefault => '拉取到默认存档';

  @override
  String get cloudOpenCloudSettings => '打开云存档设置';

  @override
  String get cloudDeleteSlotBtn => '删除云端存档';

  @override
  String get cloudOpenSettingsShort => '打开设置';

  @override
  String get cloudPullSaveShort => '拉取存档';

  @override
  String get cloudBadgeBound => '已关联';

  @override
  String cloudBoundToTag(String tag) {
    return '已关联「$tag」';
  }

  @override
  String get cloudBadgeMissingLocal => '本机缺失';

  @override
  String get cloudMissingLocalHint => '原关联版本已不在本机';

  @override
  String get cloudBadgeUnbound => '未关联';

  @override
  String get cloudUnboundHint => '未关联本机任何版本';

  @override
  String get cloudDownloadAsNew => '下载为新版本';

  @override
  String get cloudBindExistingMenu => '关联到已有版本…';

  @override
  String get cloudRebindMenu => '更换关联版本…';

  @override
  String cloudDownloadOverwriteTag(String tag) {
    return '下载覆盖到「$tag」';
  }

  @override
  String get cloudDirIsolated => '独立目录';

  @override
  String get cloudDirDefault => '默认目录';

  @override
  String get cloudWizardLoading => '正在读取账号下的云端存档…';

  @override
  String get cloudWizardEmptyTitle => '没有可关联的云端存档';

  @override
  String get cloudWizardEmptyMsg => '账号下还没有独立云端槽位；可直接点击「立即新建并上传」创建第一份';

  @override
  String cloudWizardNameDiff(String local, String cloud) {
    return '名称不同：本机「$local」vs 云端「$cloud」';
  }

  @override
  String get cloudWizardFollowCloud => '跟随云端改名（推荐）';

  @override
  String get cloudWizardSyncLocal => '同步为本机名（改云端）';

  @override
  String get cloudWizardCurrentBound => '当前已关联';

  @override
  String get cloudWizardBoundOtherDir => '已关联其他目录';

  @override
  String get cloudWizardNotBound => '未关联本机';

  @override
  String cloudRevisionLabel(String rev) {
    return '第 $rev 版';
  }

  @override
  String cloudWizardVersionDiff(String release) {
    return '$release · 版本不同';
  }

  @override
  String get cloudWizardBindOnly => '仅关联，稍后同步';

  @override
  String get cloudWizardBindUpload => '关联并上传本机';

  @override
  String get cloudWizardBindDownload => '关联并下载云端';

  @override
  String get cloudConflictTitle => '云存档冲突';

  @override
  String cloudConflictMsg(String target) {
    return '$target的存档本机与云端均有改动，请选择保留哪一方（覆盖前会自动留一份本机自备份），或跳过同步直接启动；关闭弹窗则取消启动。';
  }

  @override
  String get cloudConflictSkipLaunch => '跳过同步并启动';

  @override
  String get cloudConflictSkipShort => '跳过启动';

  @override
  String get cloudConflictCancelNoLaunch => '取消（不启动）';

  @override
  String get cloudConflictUseLocal => '用本机覆盖云端';

  @override
  String get cloudConflictUseLocalShort => '用本机';

  @override
  String get cloudConflictUseCloud => '用云端覆盖本机';

  @override
  String get cloudConflictUseCloudShort => '用云端';

  @override
  String get cloudTimeoutTitle => '云存档同步超时';

  @override
  String cloudTimeoutMsg(String target) {
    return '$target的云存档还没同步完。直接启动就用本机现在的存档，退出游戏后还会再传一次。';
  }

  @override
  String get cloudLaunchAnyway => '直接启动';

  @override
  String get cloudCardLocalTitle => '本机存档';

  @override
  String cloudCardChangedCount(int count) {
    return '$count 个文件变动';
  }

  @override
  String get cloudCardLocalChanged => '本机有改动';

  @override
  String get cloudCardLatestMap => '最近地图';

  @override
  String get cloudCardSavedAt => '保存时间';

  @override
  String get cloudCardDevice => '来源设备';

  @override
  String get cloudCardThisDevice => '本机设备';

  @override
  String get cloudCardSize => '数据大小';

  @override
  String cloudCardSizeDetail(String size, int files) {
    return '$size · $files 份文件';
  }

  @override
  String get cloudCardCloudTitle => '云端存档';

  @override
  String get cloudCardCloudSnapshot => '云端快照';

  @override
  String get cloudCardUploadedAt => '上传时间';

  @override
  String get cloudCardUnknownDevice => '未知设备';

  @override
  String get cloudCardNoBaseline => '没有上次同步的逐文件记录，判断不了具体改了哪些文件';

  @override
  String cloudCardChangedPrefix(int count) {
    return '本机改了 $count 个文件';
  }

  @override
  String get cloudCardEtcSuffix => ' 等';

  @override
  String get cloudCardNoMap => '暂无地图记录';

  @override
  String cloudCardMapWave(String map, int wave) {
    return '$map · 波次 $wave';
  }

  @override
  String get cloudGapTitle => '恢复完成，本机还缺东西';

  @override
  String cloudGapMsg(String target, String path) {
    return '$target的存档已经解到 $path，但这份云包里还有本机没有的东西。';
  }

  @override
  String get cloudGapLater => '以后再说';

  @override
  String cloudGapFillMods(int count) {
    return '补全模组（$count）';
  }

  @override
  String cloudGapFillModsShort(int count) {
    return '补模组($count)';
  }

  @override
  String get cloudGapInstallGame => '装游戏版本';

  @override
  String get cloudGapInstallGameShort => '装游戏';

  @override
  String cloudGapMissingModsTitle(int count) {
    return '缺 $count 个模组';
  }

  @override
  String cloudGapCanFillTitle(String names) {
    return '能补：$names';
  }

  @override
  String get cloudGapCanFillHint => '（按云包里记的来源，或按模组内部名从官方仓库下回来）';

  @override
  String cloudGapManualTitle(String names) {
    return '要你自己装：$names';
  }

  @override
  String get cloudGapManualHint =>
      '（云包没记来源，官方列表里也按内部名对不上 —— 不按显示名猜，同名不同仓库的有好几对）';

  @override
  String cloudGapRedownloadTitle(String names) {
    return '得重新下载云端快照：$names';
  }

  @override
  String get cloudGapRedownloadHint => '（这些是随包带了字节却没落地的）';

  @override
  String get cloudGapMissingGameTitle => '本机没有这个游戏版本';

  @override
  String get cloudGapMissingGameHint =>
      '点「装游戏版本」直接下回来，或去「下载游戏本体」页自己挑；装完这份存档就能开';

  @override
  String get cloudTagConflictTitle => '云端标签与本机不一致';

  @override
  String get cloudTagConflictMsg => '云签名由槽位决定，两个选项都只改可读名字，不改云存档身份。';

  @override
  String get cloudTagUseLocal => '使用本地标签';

  @override
  String get cloudTagUseLocalShort => '用本地';

  @override
  String get cloudTagUseCloud => '使用云端标签';

  @override
  String get cloudTagUseCloudShort => '用云端';

  @override
  String get cloudTagLocalInstance => '本机实例';

  @override
  String get cloudTagCloudBinding => '云端绑定';

  @override
  String get cloudNoSelectedVersionTitle => '还没有选中的版本';

  @override
  String get cloudNoSelectedVersionMsg => '先在主页选一个游戏版本，再管理这个版本的云存档';

  @override
  String cloudVersionPageTitle(String release) {
    return '$release · 版本云存档';
  }

  @override
  String get cloudNeedBbsTitle => '需要 BBS 账号';

  @override
  String get cloudNeedBbsText => '云存档按账号存；点顶栏账户入口登录 BBS 后即可上传与恢复';

  @override
  String get cloudLoadStateFailedTitle => '读取云端状态失败';

  @override
  String get cloudSyncingTitle => '同步进行中';

  @override
  String get cloudAutoSyncGlobalOffDesc => '全局总开关当前关闭；开启此开关时将同时打开全局云同步';

  @override
  String cloudAutoSyncSharedDesc(int count) {
    return '与另 $count 个未隔离版本共用默认存档，同时只启一个游戏';
  }

  @override
  String get cloudAutoSyncOnDesc => '启动前拉取云端，退出后自动上传';

  @override
  String get cloudAutoSyncOffDesc => '不参与自动同步，仍可手动上传或回档';

  @override
  String get cloudAutoSyncTitle => '自动云同步';

  @override
  String get cloudGlobalOffNoticeTitle => '全局云存档总开关已关闭';

  @override
  String get cloudGlobalOffNoticeText => '直接开启本版本开关或点右侧按钮即可同步打开全局云同步';

  @override
  String get cloudEnableWithGlobalBtn => '开启云存档（同时打开全局开关）';

  @override
  String get cloudSyncStatusTitle => '云同步状态';

  @override
  String get cloudSyncStatusSub => '自动同步已开启时，启动游戏前拉取云端、退出后自动上传';

  @override
  String cloudSharedWithOthersPrefix(int count) {
    return '与另 $count 个未隔离版本共用一份云存档；';
  }

  @override
  String get cloudSharedDefaultPrefix => '所有未隔离版本共用默认数据目录；';

  @override
  String cloudDormantSlotRestoreHint(String prefix, String tag) {
    return '$prefix你之前为该版本保留的独立云存档$tag仍在，开启隔离即可自动切回';
  }

  @override
  String cloudEnableIsolationHint(String prefix, String tag) {
    return '$prefix如需为「$tag」单独保存进度与云存档，可直接开启存档隔离';
  }

  @override
  String get cloudEnableIsolationBtn => '开启存档隔离';

  @override
  String get cloudUsingDefaultNoticeTitle => '当前正在使用「默认存档」（未开启存档隔离）';

  @override
  String get cloudStatusSyncedBadge => '已同步';

  @override
  String get cloudStatusSyncedTitle => '本机与云端已同步';

  @override
  String get cloudUploadNowBtn => '立即上传';

  @override
  String get cloudCheckingStatus => '正在检查云端与本机存档状态…';

  @override
  String get cloudSyncedFallbackSub => '当前版本已完成云端同步';

  @override
  String get cloudRefreshCheckHint => '刷新检查';

  @override
  String get cloudCheckingBtn => '检查中…';

  @override
  String cloudWaveLabel(int wave) {
    return '波次 $wave';
  }

  @override
  String cloudLocalLatestPrefix(String detail) {
    return '本机最新：$detail';
  }

  @override
  String cloudRemoteAtPrefix(String detail) {
    return '云端停留：$detail';
  }

  @override
  String get cloudStatusPendingUploadBadge => '待上传';

  @override
  String cloudPendingUploadCountTitle(int count) {
    return '本机有 $count 处新进度待上传';
  }

  @override
  String get cloudPendingUploadTitle => '本机有新进度待上传';

  @override
  String get cloudPendingUploadSub => '本机存档已更新，上传即可同步到云端';

  @override
  String get cloudUploadToCloudBtn => '上传到云端';

  @override
  String cloudFromDevice(String device) {
    return '来自 $device';
  }

  @override
  String get cloudAutoBackupBeforeDownload => '下载前会自动留一份本机自备份';

  @override
  String get cloudStatusCloudNewerBadge => '云端有更新';

  @override
  String get cloudNewerTitle => '云端有更新进度';

  @override
  String cloudNewerDetailTitle(String detail) {
    return '云端有更新进度（$detail）';
  }

  @override
  String get cloudDownloadOverwriteBtn => '下载覆盖本机';

  @override
  String get cloudConflictBannerTitle => '本机与云端均有新进度（存在冲突）';

  @override
  String get cloudConflictBannerText => '自动同步已暂停，不会覆盖你的数据；覆盖前会自动留一份本机自备份';

  @override
  String get cloudKeepLocalBtn => '保留本机';

  @override
  String get cloudUseCloudBtn => '采用云端';

  @override
  String cloudBoundFirstSyncTitle(String slot) {
    return '已关联云端「$slot」，请选择首次同步方向';
  }

  @override
  String get cloudBoundFirstSyncText => '选定方向后将建立同步基线；覆盖本机前会自动留一份本机自备份';

  @override
  String get cloudCancelBindBtn => '取消关联';

  @override
  String get cloudLocalShort => '本机';

  @override
  String get cloudUploadLocalBtn => '上传本机';

  @override
  String get cloudDownloadCloudBtn => '下载云端';

  @override
  String get cloudUploadSourceLabel => '上传来源';

  @override
  String get cloudNewSlotTitle => '新建云端存档';

  @override
  String get cloudNewSlotDesc => '把这台电脑上的当前存档上传为一份新的云端存档，后续自动同步';

  @override
  String get cloudNewSlotBtn => '立即新建并上传';

  @override
  String get cloudBindExistingCardTitle => '关联已有云端存档';

  @override
  String get cloudBindExistingCardDesc => '换了新电脑或重装后，直接把云端已有的一份存档接到这个版本上';

  @override
  String get cloudSelectSlotBtn => '选择云端存档…';

  @override
  String get cloudOwnerLockedBadge => '归属锁定';

  @override
  String cloudOwnerLockedTitle(String owner) {
    return '此数据目录当前归属账号 $owner';
  }

  @override
  String get cloudOwnerOtherAccount => '其他账号';

  @override
  String get cloudOwnerLockedSub => '本地仍可正常游玩；接管归属后即可用当前账号同步，不会删除对方云端数据';

  @override
  String get cloudTakeOwnershipBtn => '接管归属到当前账号';

  @override
  String get cloudBrokenLinkTitle => '关联的云端存档已不存在';

  @override
  String get cloudBrokenLinkBadge => '关联失效';

  @override
  String get cloudBrokenLinkDesc => '云端槽位可能已被删除或无权访问；可重新新建一份云端存档，或改绑其他槽位';

  @override
  String get cloudRecreateUploadBtn => '重新新建并上传';

  @override
  String get cloudBindOtherSlotBtn => '关联其他云端存档…';

  @override
  String get cloudClearBrokenLinkBtn => '解除失效关联';

  @override
  String cloudQuotaRemaining(String size) {
    return '云端还剩 $size';
  }

  @override
  String cloudEstimateUpload(String size, int files, String mods) {
    return '本次约 $size（$files 份$mods）';
  }

  @override
  String cloudEstimateModsSuffix(int count) {
    return ' · $count 模组';
  }

  @override
  String cloudQuotaUsedFull(String used, String limit) {
    return '云端已用 $used / $limit';
  }

  @override
  String get cloudQuotaUsedShort => '云端已用';

  @override
  String get cloudEstimateShort => '本次约传';

  @override
  String cloudQuotaOverflowWarn(String remaining) {
    return '按未压缩估算超出剩余 $remaining；上传前会自动清理最旧未固定快照';
  }

  @override
  String cloudAssocLinkedTo(String slot) {
    return '已关联云端存档「$slot」';
  }

  @override
  String get cloudAssocBroken => '当前关联已失效';

  @override
  String get cloudChangeBindBtn => '更换关联';

  @override
  String get cloudUnbindHint => '只删本机绑定，云端槽位与本机存档都不动；之后可重新关联';

  @override
  String get cloudConfirmUnbindBtn => '确认解绑';

  @override
  String get cloudUnbindShortBtn => '解绑';

  @override
  String get cloudFillMissingModsBtn => '补全缺失模组';

  @override
  String cloudTabHistory(int count) {
    return '云端历史 ($count)';
  }

  @override
  String cloudTabBackups(int count) {
    return '本机自备份 ($count)';
  }

  @override
  String get cloudLoadingHistory => '正在读取云端历史…';

  @override
  String get cloudNoSlotYetTitle => '还没有云端存档';

  @override
  String get cloudNoSnapshotsTitle => '这个槽位还没有历史版本';

  @override
  String get cloudNoSlotYetMsg => '在上方上传一次存档后，历史版本会按时间显示在这里';

  @override
  String get cloudNoSnapshotsMsg => '上传一次存档后，历史版本会按时间顺序显示在这里';

  @override
  String get cloudNoBackupsTitle => '还没有本机自备份';

  @override
  String get cloudNoBackupsMsg => '每次从云端下载覆盖本机前，都会自动留一份自备份在这里（最多保留 5 份）';

  @override
  String get cloudHistorySectionTitle => '历史版本与回档';

  @override
  String get cloudHistorySectionSub => '回档覆盖本机前都会自动留一份本机自备份，出问题随时能退回';

  @override
  String get cloudMoreSectionTitle => '更多与高级选项';

  @override
  String get cloudMoreSectionSub => '查看数据目录、删除云端存档或阅读保留规则';

  @override
  String get cloudMoreCollapse => '收起高级选项与规则说明';

  @override
  String get cloudMoreExpand => '展开数据目录、删除槽位与规则说明';

  @override
  String get cloudDataDirTitle => '数据目录';

  @override
  String get cloudSteamNoticeTitle => 'Steam 云同步提醒';

  @override
  String get cloudDebugTitle => '调试工具';

  @override
  String get cloudDebugSub => '仅 debug 模式可见；模拟上传、启动前拉取与冲突，请勿在游戏运行时点击';

  @override
  String get cloudDebugActionsTitle => '同步调试动作';

  @override
  String get cloudDebugActionsDesc => '向数据目录写入假存档或手动触发同步检查';

  @override
  String get cloudDebugFakeSaveBtn => '伪造假存档';

  @override
  String get cloudDebugFakeSaveDone => '已写入假存档';

  @override
  String get cloudDebugPreLaunchBtn => '启动前检查';

  @override
  String get cloudDebugPostExitBtn => '退出后上传';

  @override
  String get cloudDebugClearStateBtn => '清同步记录';

  @override
  String get cloudDebugClearedTitle => '已清掉本机同步记录';

  @override
  String get cloudDebugClearedMsg => '再改一次本机存档，就会出现「两边都改过」的冲突';

  @override
  String cloudMapWaveSpace(String map, int wave) {
    return '$map 波次 $wave';
  }

  @override
  String get cloudBadgeHead => '云端最新';

  @override
  String get cloudBadgePinned => '已固定';

  @override
  String get cloudRollbackBtn => '回档';

  @override
  String get cloudUnpinSnapshot => '取消固定';

  @override
  String get cloudPinSnapshot => '固定快照';

  @override
  String get cloudDeleteSnapshot => '删除快照';

  @override
  String get cloudDeleteSnapshotHint => '只删云端这一份历史快照，本机存档与其它快照不动；删了不可恢复';

  @override
  String get cloudConfirmDeleteBtn => '确认删除';

  @override
  String cloudBackupAtTitle(String time) {
    return '$time的自备份';
  }

  @override
  String get cloudAuthExpiredOrNetErr => '登录已失效或网络异常，请稍后重试或重新登录';

  @override
  String cloudEnabledWithGlobalToast(String tag) {
    return '已开启「$tag」云存档，并同步打开全局总开关';
  }

  @override
  String cloudEnabledToast(String tag) {
    return '已开启「$tag」云存档';
  }

  @override
  String cloudDisabledToast(String tag) {
    return '已关闭「$tag」云存档';
  }

  @override
  String cloudIsolationEnabledToast(String tag) {
    return '已开启「$tag」的存档隔离';
  }

  @override
  String get cloudOwnershipTakenToast => '已接管归属到当前账号';

  @override
  String get cloudOwnershipFailedTitle => '接管归属失败';

  @override
  String get cloudUploadConfirmTitle => '上传到云端？';

  @override
  String cloudUploadConfirmMsg(String tag) {
    return '把「$tag」的数据目录打包传到云端，会新建一个快照；\n只读本机文件，不会改动它们';
  }

  @override
  String get cloudUploadBtn => '上传';

  @override
  String get cloudBusyPrepareUpload => '准备上传…';

  @override
  String get cloudPhaseCheckOfficialMods => '检查官方列表';

  @override
  String cloudArchiveSizeLabel(String size) {
    return '云包 $size';
  }

  @override
  String get cloudBusyUploading => '上传中（任务列表可取消）';

  @override
  String get cloudUploadCancelled => '已取消上传';

  @override
  String get cloudConflictNewerTitle => '云端已有更新的版本';

  @override
  String get cloudConflictNoRevMsg => '没读到云端当前版本号，刷新后再试一次';

  @override
  String get cloudUploadFailedTitle => '上传失败';

  @override
  String cloudDroppedChangedFiles(int count) {
    return '有 $count 个文件在打包时被改动过，没进包';
  }

  @override
  String cloudPrunedOldSnapshots(int count, String freed) {
    return '云端空间不够，已清理 $count 个旧快照、腾出 $freed';
  }

  @override
  String get cloudUploadedTitle => '已上传到云端';

  @override
  String get cloudOverwriteRemoteMsg =>
      '云端这份不是本机上次传的那份（可能是另一台设备传的）；\n继续会用本机这份覆盖云端当前版本，云端旧版本仍留在历史里';

  @override
  String get cloudOverwriteBtn => '覆盖';

  @override
  String get cloudGameRunningTitle => '游戏正在运行';

  @override
  String get cloudRestoreConfirmTitle => '用云端这份覆盖本机？';

  @override
  String cloudRestoreManifestMsg(String rev, String path) {
    return '把云端第 $rev 版按文件清单覆盖到本机数据目录：只覆盖清单里的文件，其它本机文件不动；覆盖前会先自备份；\nsettings.bin、键位、UI 在清单内时按云端落地，游戏内身份启动时恢复\n\n$path';
  }

  @override
  String cloudRestoreFullMsg(String rev, String path) {
    return '把云端第 $rev 版整份覆盖到本机数据目录；覆盖前会先自备份，出问题可随时还原；\nsettings.bin、键位、UI、身份按云端落地，游戏内身份启动时恢复\n\n$path';
  }

  @override
  String get cloudBusyPrepareRestore => '准备恢复…';

  @override
  String get cloudTaskRestoreTitle => '恢复云端存档';

  @override
  String get cloudPhaseDownloadSnapshot => '下载云端快照';

  @override
  String get cloudBusyRestoring => '恢复中（任务列表可取消）';

  @override
  String get cloudRestoreCancelled => '已取消恢复';

  @override
  String get cloudRestoreFailedTitle => '恢复失败';

  @override
  String get cloudRestoredTitle => '已从云端恢复';

  @override
  String get cloudBusyReadManifest => '读取云端清单…';

  @override
  String get cloudManifestUnavailableTitle => '读不到这份快照的清单';

  @override
  String get cloudFullArchiveNoticeTitle => '这份快照是整包';

  @override
  String get cloudManifestUnavailableMsg => '快照可能已被删除，刷新后重试';

  @override
  String get cloudFullArchiveNoticeMsg => '整包快照的缺口会在「恢复」时自动补，直接点恢复即可';

  @override
  String get cloudNothingMissingToast => '本机什么都不缺';

  @override
  String get cloudBusyFillMods => '补全模组中（任务列表可取消）';

  @override
  String get cloudFillCancelled => '已取消补全';

  @override
  String get cloudFillFailedTitle => '补全失败';

  @override
  String get cloudFillDoneTitle => '补全完成';

  @override
  String cloudTaskGameBaseTitle(String release) {
    return '游戏本体 $release';
  }

  @override
  String get cloudPhaseWaitGameChoice => '等待选择要不要装游戏版本';

  @override
  String get cloudPhaseFindGame => '查找游戏版本';

  @override
  String get cloudInstallGameFailed => '装游戏版本失败';

  @override
  String cloudPhaseDownloadGame(String release) {
    return '下载游戏版本 $release';
  }

  @override
  String get cloudGameNotInstalledPrefix => '游戏版本没装上：';

  @override
  String cloudGameInstalledNote(String release) {
    return '已装游戏版本 $release';
  }

  @override
  String get cloudTaskFillModsTitle => '补全模组（读取列表…）';

  @override
  String get cloudPhaseFillMods => '补全模组…';

  @override
  String cloudRestoreWrittenCount(int count) {
    return '写入 $count 份';
  }

  @override
  String cloudRestoreUnchangedCount(int count) {
    return '内容相同跳过 $count 份';
  }

  @override
  String cloudRestoreRejectedCount(int count) {
    return '没进来 $count 份';
  }

  @override
  String get cloudRollbackConfirmTitle => '回档到这版自备份？';

  @override
  String cloudRollbackConfirmMsg(String when, String path) {
    return '用 $when 的本机自备份覆盖当前存档；覆盖前会自动再留一份最新自备份，出问题随时能退回\n\n$path';
  }

  @override
  String get cloudBusyRollback => '正在用自备份回档…';

  @override
  String get cloudRollbackDoneTitle => '已回档到本机自备份';

  @override
  String cloudRollbackDoneDetail(String summary, String backup) {
    return '$summary；覆盖前那份留在 $backup';
  }

  @override
  String get cloudRollbackFailedTitle => '回档失败';

  @override
  String get cloudSnapshotDeletedToast => '已删除云端快照';

  @override
  String get cloudDeleteSnapshotTitle => '确认删除这份快照？';

  @override
  String cloudDeleteSnapshotMsg(String rev) {
    return '只删云端第 $rev 版这一份历史快照，本机存档与其它快照不动；删了不可恢复';
  }

  @override
  String get cloudLoginBbsFirstTitle => '先登录 BBS';

  @override
  String get cloudPinNeedsLoginMsg => '固定快照需要登录';

  @override
  String get cloudPinFailedTitle => '固定状态没改成功';

  @override
  String get cloudDeleteEntireSlotTitle => '删除整个云端存档？';

  @override
  String cloudDeleteEntireSlotMsg(String slot) {
    return '会删掉云端「$slot」这个槽位与它的全部历史快照；本机存档不受影响';
  }

  @override
  String get cloudUnboundCloudToast => '已解绑云存档';

  @override
  String get cloudUnlinkFailedTitle => '解绑失败';

  @override
  String get cloudBindNeedsLoginMsg => '关联云端存档需要先登录 BBS 账号';

  @override
  String cloudBindDialogTitle(String tag) {
    return '关联云端存档到「$tag」';
  }

  @override
  String get cloudBindDialogMsg => '选一份云端存档并决定首次同步方向；覆盖前会自动备份本机';

  @override
  String get cloudBusyBinding => '正在关联云端存档…';

  @override
  String get cloudBoundDoneTitle => '已关联云端存档';

  @override
  String get cloudBoundEmptySlotMsg => '该槽位还没有快照，可直接上传本机存档';

  @override
  String cloudBoundNamedTitle(String slot) {
    return '已关联云端存档「$slot」';
  }

  @override
  String get cloudBoundLaterHint => '之后可随时点击下载覆盖本机或上传到云端';

  @override
  String vsNoFolderToast(String folder) {
    return '该版本还没有$folder目录';
  }

  @override
  String get vsExportBtn => '导出';

  @override
  String get vsExportSuccessTitle => '导出成功';

  @override
  String vsExportSuccessContent(String target) {
    return '已导出到 $target';
  }

  @override
  String get vsExportFailedTitle => '导出失败';

  @override
  String vsExportFolderError(String folder) {
    return '复制$folder时出错';
  }

  @override
  String get vsSecStartup => '启动设置';

  @override
  String get vsSecMods => '模组';

  @override
  String get vsSecCloud => '云存档';

  @override
  String get vsSecDiag => '快捷与诊断';

  @override
  String get vsSecStartupShort => '启动';

  @override
  String get vsSecModsShort => '模组';

  @override
  String get vsSecCloudShort => '云存档';

  @override
  String get vsSecDiagShort => '诊断';

  @override
  String vsSelectedCountBadge(int count) {
    return '已选 $count 项';
  }

  @override
  String get vsActionUpdate => '更新';

  @override
  String get vsActionEnable => '启用';

  @override
  String get vsActionDisable => '禁用';

  @override
  String get vsActionShare => '分享';

  @override
  String get vsActionDeselectAll => '取消全选';

  @override
  String get vsActionSelectAll => '全选';

  @override
  String get vsSectionsTitle => '设置分段';

  @override
  String vsModCountLabel(int count) {
    return '$count 个模组';
  }

  @override
  String vsSummaryNeverLaunched(String release, String played) {
    return '$release · 已玩 $played · 还没启动过';
  }

  @override
  String vsSummaryLastLaunchShort(String release, String played, String last) {
    return '$release · 已玩 $played · $last启动';
  }

  @override
  String vsSummaryLastLaunch(String release, String played, String last) {
    return '$release · 已玩 $played · 最近启动 $last';
  }

  @override
  String get vsPlayedNever => '还没玩过';

  @override
  String get vsPlayedLessThanMin => '不到 1 分钟';

  @override
  String vsPlayedMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String vsPlayedHours(String hours) {
    return '$hours 小时';
  }

  @override
  String get vsLastLaunchNone => '还没有启动记录';

  @override
  String get vsLastLaunchJustNow => '刚刚';

  @override
  String vsLastLaunchMinutesAgo(int minutes) {
    return '$minutes 分钟前';
  }

  @override
  String vsLastLaunchHoursAgo(int hours) {
    return '$hours 小时前';
  }

  @override
  String vsLastLaunchDaysAgo(int days) {
    return '$days 天前';
  }

  @override
  String get vsHintOpenCurrentDir => '在当前目录打开';

  @override
  String get vsHintExportResourceDir => '导出资源目录';

  @override
  String get vsHintUnfavorite => '取消收藏';

  @override
  String get vsHintFavorite => '收藏这个版本';

  @override
  String get vsHintVersionActions => '版本操作';

  @override
  String get vsDebugPackResource => '资源打包（调试期）';

  @override
  String get vsIsolationTitle => '游戏存档隔离';

  @override
  String get vsIsolationSteamDesc => 'Steam 版的存档位置由 Steam 管理';

  @override
  String get vsManagedBySteam => '由 Steam 管理';

  @override
  String get vsIsolationDesc => '开启后该版本的存档、配置、mod 等数据会独立于其它版本';

  @override
  String get vsJavaTitle => '游戏 Java';

  @override
  String get vsJavaSteamDesc => 'Steam 版原版固定用 Steam 自带的 Java';

  @override
  String get vsSteamBundled => 'Steam 自带';

  @override
  String get vsJavaDesc => '选这个版本启动游戏用的 Java';

  @override
  String get vsMemTitle => '内存分配';

  @override
  String get vsMemDesc => '自动分配会按环境和版本状态估算';

  @override
  String get vsFollowGlobal => '跟随全局';

  @override
  String get vsAutoAlloc => '自动分配';

  @override
  String get vsCustomMemLimit => '自定义内存上限';

  @override
  String vsFreeMemHint(String gb) {
    return '当前可用内存仅 $gb GB';
  }

  @override
  String get vsHighPerfGpuTitle => '使用高性能显卡';

  @override
  String get vsHighPerfGpuDesc => '让系统用独立显卡跑游戏';

  @override
  String get vsJvmArgsTitle => 'JVM 参数';

  @override
  String get vsJvmArgsDesc => '额外传给 Java 虚拟机的启动参数';

  @override
  String get vsLeaveEmptyGlobal => '留空则使用全局参数';

  @override
  String get vsLeaveEmptyDefault => '留空使用默认参数';

  @override
  String get vsLoaderArgsTitle => 'Copper Loader 参数';

  @override
  String get vsLoaderArgsDesc => '传给 Copper Loader 的额外参数';

  @override
  String get vsLoaderVanillaModeTitle => '原版模式';

  @override
  String get vsLoaderVanillaModeDesc =>
      '传入 --vanilla，跳过非隐藏的 Copper 内容模组并禁用扩展网络协议以兼容原版联机；仍保留原版模组、核心模组与隐藏 Copper 插件（hidden: true）';

  @override
  String get vsBridgeArgsTitle => '安卓桥参数';

  @override
  String get vsBridgeArgsDialogMsg => '参数按版本保存在桥目录里';

  @override
  String get vsBridgeArgsDesc => '桥的渲染后端、logcat 与附加参数';

  @override
  String get vsSafetyTipTitle => '安全提示';

  @override
  String get vsSafetyTipText => '若不确定这是什么，说明您并不需要使用该功能，忽略并保持该项为空即可。';

  @override
  String get vsPerfCardTitle => '性能';

  @override
  String get vsPerfCardSub => '启动时使用的性能相关设置';

  @override
  String get vsLaunchCardTitle => '启动选项';

  @override
  String get vsLaunchCardSub => '存档隔离与 Java 运行时';

  @override
  String get vsAdvancedCardTitle => '高级选项';

  @override
  String get vsAdvancedCardSub => '自定义启动参数';

  @override
  String get vsBridgeRenderer => '渲染后端';

  @override
  String get vsBridgeLogcat => 'logcat 日志';

  @override
  String get vsBridgeExtraArgs => '附加参数';

  @override
  String get vsBridgeExtraArgsHint => '额外桥参数';

  @override
  String vsModsTabUpdatableCount(int count) {
    return '可更新 ($count)';
  }

  @override
  String get vsModsTabUpdatable => '可更新';

  @override
  String vsModsTabUpdatableCompactCount(int count) {
    return '更新($count)';
  }

  @override
  String vsModsTabAllCount(int count) {
    return '全部 ($count)';
  }

  @override
  String vsModsTabEnabledCount(int count) {
    return '已启用 ($count)';
  }

  @override
  String vsModsTabDisabledCount(int count) {
    return '已禁用 ($count)';
  }

  @override
  String get vsModsRefreshHint => '刷新模组列表';

  @override
  String get vsModsSearchCompact => '搜索模组…';

  @override
  String get vsModsSearchFull => '搜索模组名称、作者、依赖或冲突…';

  @override
  String get vsModsImportBtn => '导入模组';

  @override
  String get vsModsOpenFolderBtn => '打开模组目录';

  @override
  String get vsModsRefreshBtn => '刷新列表';

  @override
  String get vsModsExitMultiSelect => '退出多选';

  @override
  String get vsModsMultiSelect => '多选';

  @override
  String get vsModsVanillaBanner =>
      '当前处于原版模式（--vanilla），已禁用扩展网络协议以兼容原版联机；仅加载原版模组、核心模组与隐藏 Copper 插件（hidden: true）';

  @override
  String vsModsVanillaBannerSkipped(int count) {
    return '当前处于原版模式（--vanilla），有 $count 个已启用的非隐藏 Copper 内容模组将在启动时被跳过（原版模组与隐藏插件仍生效）';
  }

  @override
  String get vsModsDisableVanillaBtn => '关闭原版模式';

  @override
  String get vsModsVanillaDisabledToast => '已关闭此版本的原版模式';

  @override
  String vsModsIssueBanner(int count) {
    return '发现 $count 个模组存在版本不兼容或冲突';
  }

  @override
  String get vsModsShowIssuesOnly => '只看异常';

  @override
  String get vsModsHintSelectedDrag => '按住已选项可一起拖出分享 · 拖入文件可导入 · Esc 退出';

  @override
  String get vsModsHintSelected => 'Shift+点击可连选 · 拖入文件可导入 · Esc 退出';

  @override
  String get vsModsHintNormalDrag => '单击多选 · 右键菜单 · 拖入导入 / 拖动拖出';

  @override
  String get vsModsHintNormal => '单击多选 · 右键更多操作 · 拖入导入';

  @override
  String get vsModsInstalledTitle => '已安装模组';

  @override
  String get vsModsReading => '正在读取…';

  @override
  String vsModsEnabledRatio(int enabled, int total) {
    return '$enabled / $total 已启用';
  }

  @override
  String get vsModsEmptyFilteredTitle => '没有匹配的模组';

  @override
  String get vsModsEmptyTitle => '还没有安装模组';

  @override
  String get vsModsEmptyFilteredMsg => '调整搜索关键字或筛选条件试试';

  @override
  String get vsModsEmptyMsg => '支持导入 .jar 与 .zip 格式的 Mindustry 模组';

  @override
  String vsModsUpdateTo(String ver) {
    return '更新到 $ver';
  }

  @override
  String vsModsDepsPrefix(String deps) {
    return '依赖：$deps';
  }

  @override
  String get vsModsBadgeCore => '核心';

  @override
  String get vsModsBadgePlugin => '插件';

  @override
  String get vsModsBadgeVanillaSkipped => '原版模式跳过';

  @override
  String get vsModsBadgeIncompatible => '不兼容';

  @override
  String vsModsBadgeConflict(String mods) {
    return '冲突：$mods';
  }

  @override
  String get vsModsBadgeUpdatable => '可更新';

  @override
  String vsModsBadgeUpdatableVer(String ver) {
    return '可更新 $ver';
  }

  @override
  String get vsModsDisableMod => '禁用模组';

  @override
  String get vsModsEnableMod => '启用模组';

  @override
  String get vsModsRevealFile => '定位文件';

  @override
  String get vsModsExportMod => '导出模组';

  @override
  String get vsModsShareMod => '分享模组';

  @override
  String get vsModsDeleteMod => '删除模组';

  @override
  String vsModsSelectedHeader(int count) {
    return '已选 $count 个模组';
  }

  @override
  String get vsModsUpdateSelected => '更新已选';

  @override
  String get vsModsEnableSelected => '启用已选';

  @override
  String get vsModsDisableSelected => '禁用已选';

  @override
  String get vsModsShareSelected => '分享已选';

  @override
  String get vsModsExportSelected => '导出已选';

  @override
  String get vsModsDeleteSelected => '删除已选';

  @override
  String get vsModsClearSelection => '取消选择';

  @override
  String get vsModsCoreCannotDisable => 'copper-core 由加载器维护，不能禁用';

  @override
  String get vsModsToggleFailedTitle => '切换失败';

  @override
  String get vsModsRenameFailedContent => '无法重命名模组文件';

  @override
  String get vsModsCoreCannotDelete => 'copper-core 由加载器维护，不能删除';

  @override
  String vsModsDeleteConfirmTitle(String name) {
    return '确定要删除模组 [$name] ？';
  }

  @override
  String get vsModsDeleteConfirmMsg => '将删除模组文件及其启用状态记录';

  @override
  String get vsModsDeleteFailedTitle => '删除失败';

  @override
  String get vsModsDeleteFailedContent => '无法删除模组文件';

  @override
  String vsModsBatchDeleteTitle(int count) {
    return '确定要删除选中的 $count 个模组？';
  }

  @override
  String get vsModsBatchDeleteMsg => '将删除这些模组文件及其启用状态记录';

  @override
  String vsModsExportCountContent(int count, String dir) {
    return '已导出 $count 个模组到 $dir';
  }

  @override
  String get vsModsExportCopyError => '复制模组文件时出错';

  @override
  String get vsModsShareMissingToast => '模组文件不存在，无法分享';

  @override
  String vsModsShareText(int count) {
    return '分享 $count 个模组';
  }

  @override
  String get vsModsShareFailedTitle => '分享失败';

  @override
  String get vsModsShareFailedContent => '准备模组文件时出错';

  @override
  String get vsModsFileTypeLabel => 'Mindustry 模组';

  @override
  String get vsModsFileMovedToast => '模组文件已被移动或删除';

  @override
  String get vsModsRevealFailedTitle => '定位失败';

  @override
  String get vsModsRevealFailedContent => '无法打开模组所在位置';

  @override
  String get vsVanilla => '原版';

  @override
  String get vsLoaderMissing => 'Copper Loader（加载器缺失）';

  @override
  String vsLoaderInstalledFile(String file) {
    return '加载器已补齐：$file';
  }

  @override
  String vsLoaderInstalledVer(String ver) {
    return '加载器已补齐：Copper Loader $ver';
  }

  @override
  String get vsShortcutRequestedTitle => '已请求添加到桌面';

  @override
  String vsShortcutRequestedContent(String tag) {
    return '桌面出现「$tag」后，点它直接启动游戏';
  }

  @override
  String get vsShortcutFailedTitle => '桌面快捷方式添加失败';

  @override
  String get vsShortcutUnsupported => '设备桌面不支持创建快捷方式';

  @override
  String get vsShortcutCreatedTitle => '已创建桌面快捷方式';

  @override
  String get vsShortcutCreateFailedTitle => '创建快捷方式失败';

  @override
  String get vsPickIconConfirm => '使用这张图';

  @override
  String get vsFileTypeImage => '图片';

  @override
  String get vsChangeIconFailedTitle => '更换图标失败';

  @override
  String get vsChangeIconReadError => '读不了这张图片，换一张试试';

  @override
  String get vsIconUpdatedToast => '版本图标已更新';

  @override
  String get vsIconRestoredToast => '已恢复默认图标';

  @override
  String get vsNewWithOtherLauncher => '换启动器新建';

  @override
  String get vsFileTypeSupported => '支持的文件';

  @override
  String vsDeleteVersionTitle(String tag) {
    return '确定删除 [$tag]？';
  }

  @override
  String vsDeleteVersionMsg(String tag) {
    return '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除';
  }

  @override
  String get vsDeleteGameFailedContent => '无法删除游戏文件';

  @override
  String get vsNoCrashLogs => '暂无崩溃日志';

  @override
  String get vsExportHere => '导出到此';

  @override
  String get vsExportCrashError => '复制崩溃日志时出错';

  @override
  String get vsInstallLoaderBtn => '补齐加载器';

  @override
  String vsVersionNameTitle(String tag) {
    return '版本名称：$tag';
  }

  @override
  String get vsVersionNameDesc => '改的是这个版本在启动器里的显示名，版本文件夹会一起重命名';

  @override
  String get vsRenameBtn => '重命名';

  @override
  String get vsVersionIconTitle => '版本图标';

  @override
  String get vsVersionIconDesc => '启动器内与之后创建的桌面图标都用这张图';

  @override
  String get vsChangeIconBtn => '更换图标';

  @override
  String get vsRestoreDefaultBtn => '恢复默认';

  @override
  String get vsAddedTimeTitle => '添加时间';

  @override
  String get vsModLoaderTitle => '模组加载器';

  @override
  String get vsLoaderMissingDesc => '加载器文件缺失，这个版本暂时起不来；点右侧补齐一个可用版本';

  @override
  String get vsLoaderDesc => '启动时加载 Copper Loader；原版版本不经过加载器';

  @override
  String get vsFavoriteTitle => '收藏';

  @override
  String get vsDeleteVersionRowTitle => '删除版本';

  @override
  String get vsDeleteVersionRowDesc => '删除游戏文件与它的存档 / 模组 / 整合包 / 蓝图 / 地图，不可恢复';

  @override
  String get vsFolderSaves => '存档';

  @override
  String get vsFolderMaps => '地图';

  @override
  String get vsFolderSchematics => '蓝图';

  @override
  String get vsDataFoldersTitle => '数据文件夹';

  @override
  String get vsDataFoldersDesc => '存档 / 地图 / 蓝图 / 模组，点击直接打开对应目录';

  @override
  String get vsCreateShortcutTitle => '创建桌面快捷方式';

  @override
  String get vsImportLocalSavesTitle => '导入本机存档';

  @override
  String get vsImportLocalSavesDesc => '把本机共享数据里的存档 / 地图 / 蓝图 / 模组搬进隔离版本，同名覆盖';

  @override
  String get vsImportBtn => '导入';

  @override
  String get vsCrashLogsTitle => '崩溃日志';

  @override
  String get vsCrashLogsDesc => '日志在游戏默认数据目录的 crashes 文件夹里';

  @override
  String get vsLocateBtn => '定位';

  @override
  String get vsNewVariantTitle => '新建变体';

  @override
  String get vsNewVariantDesc => '复制版本记录新建一个版本';

  @override
  String get vsOtherLauncherDesc => '以另一种启动方式新建版本';

  @override
  String get vsImportResTitle => '导入资源';

  @override
  String get vsImportResDesc => '自动识别文件类型并导入到对应位置';

  @override
  String get vsPickFileBtn => '选择文件';

  @override
  String get vsBatchImportBtn => '批量导入';

  @override
  String get vsExportResTitle => '导出资源';

  @override
  String get vsExportResDesc => '复制到所选目录下的同名子目录，不会和目标里已有文件混淆';

  @override
  String get vsImportFailedTitle => '导入失败';

  @override
  String get vsSharedDirNotFound => '拿不到本机共享数据目录';

  @override
  String vsImportLocalConfirmTitle(String tag) {
    return '把本机存档导入 [$tag] ？';
  }

  @override
  String vsImportLocalConfirmMsg(String src, String dst, String kinds) {
    return '从：$src\n到：$dst\n\n会导入$kinds，同名文件直接覆盖；这个版本里不同名的旧文件会留着。';
  }

  @override
  String get vsCannotImportLocal => '这个版本不能导入本机存档';

  @override
  String get vsNothingToImportTitle => '没找到可导入的内容';

  @override
  String get vsImportedLocalTitle => '已导入本机存档';

  @override
  String get vsRenameDialogTitle => '修改版本名称';

  @override
  String get vsRenameFieldLabel => '版本标签';

  @override
  String get vsRenameDuplicateErr => '该版本名称已存在';

  @override
  String get vsRenameFailedTitle => '重命名失败';

  @override
  String get vsRenameTargetExists => '目标文件夹已存在';

  @override
  String get vsRenameFolderError => '无法重命名版本文件夹';

  @override
  String get vsShortcutsCardTitle => '快捷方式';

  @override
  String get vsShortcutsCardSub => '一键打开这个版本的各个数据文件夹';

  @override
  String get vsResIoCardTitle => '资源导入导出';

  @override
  String get vsResIoCardSubDesktop => '支持导入游戏地图、蓝图和模组；可以把文件直接拖进窗口导入';

  @override
  String get vsResIoCardSubMobile => '支持导入游戏地图、蓝图和模组';

  @override
  String get vsResIoUnsupported => '该版本不支持导入资源';

  @override
  String get vsVariantCardSub => '游戏本体共用，新版本默认开启存档隔离';

  @override
  String get vsDiagCardTitle => '诊断';

  @override
  String get vsDiagCardSub => '崩溃日志的查看、定位与导出';

  @override
  String get vsInfoCardTitle => '版本信息';

  @override
  String get vsSelectLauncherHeader => '选择启动器';

  @override
  String get vsLoaderIncompatibleTitle => '版本可能不兼容';

  @override
  String vsLoaderIncompatibleMsg(String minVer, String curVer) {
    return 'Copper 加载器最低兼容 Mindustry v$minVer，这个版本是 $curVer';
  }

  @override
  String mrTaskQueued(String label) {
    return '已加入任务：$label';
  }

  @override
  String get mrCleanConfirmTitle => '清理移动端运行环境？';

  @override
  String mrCleanConfirmMsg(String size) {
    return '将删除 JRE、android-bridge 和 android-wrapper（共 $size）；已安装的加载器与原生库会保留，缺失文件在下次启动时重新下载。';
  }

  @override
  String get mrCleanBtn => '清理';

  @override
  String get mrCleanedToast => '已清理运行环境，下次启动会重新下载';

  @override
  String get mrNotInstalled => '未安装';

  @override
  String mrJavaNotInstalled(String ver) {
    return 'Java $ver · 未安装';
  }

  @override
  String mrJavaInstalled(String ver) {
    return 'Java $ver（已安装）';
  }

  @override
  String mrJavaDownloadable(String ver) {
    return 'Java $ver（可下载）';
  }

  @override
  String mrJavaNotInstalledParen(String ver) {
    return 'Java $ver（未安装）';
  }

  @override
  String mrJavaUnavailable(String ver) {
    return 'Java $ver（上游没有这个版本）';
  }

  @override
  String get mrNotAndroidTitle => '当前平台用不到';

  @override
  String get mrNotAndroidPrefix => '这份运行环境只在 Android 上用得上，当前平台是';

  @override
  String get mrWhatIsThisTitle => '后端说明';

  @override
  String get mrWhatIsThisSub => '移动端分为 ART 和 JVM 两种后端';

  @override
  String get mrWhatIsThisDesc =>
      'ART 后端：android-wrapper → 游戏 APK\nJVM 后端：JRE + android-bridge → 可选加载器（Copper Loader）→ 游戏 JAR + 游戏安卓移动库';

  @override
  String get mrFaqJarQ => 'ART 后端（游戏 APK）';

  @override
  String get mrFaqJarA =>
      '通过 android-wrapper 直接运行游戏 APK，更省电，对依赖反射和动态类加载的模组兼容性更好；不支持 Copper 模组。';

  @override
  String get mrFaqJavaQ => 'JVM 后端（可选自定义加载器 + 游戏 JAR + 安卓移动库）';

  @override
  String get mrFaqJavaA =>
      '性能更好，可运行 Copper 模组、原版以及普通原版模组；仅依赖反射或动态类加载的模组需要专门的 Copper 模组适配。';

  @override
  String get mrFaqBridgeQ => '可选自定义加载器与安卓移动库';

  @override
  String get mrFaqBridgeA =>
      '仅运行 Copper 模组时才需要 Copper Loader（已集成 Android 适配入口），原版 JAR 不装也能跑；游戏安卓移动库（Arc / GDX）会在首次启动时自动下载。';

  @override
  String get mrOneClickTitle => '环境状态';

  @override
  String get mrOneClickSub =>
      '移动端提供 ART（直跑 APK，省电且反射模组兼容好）与 JVM（跑桌面版 JAR，性能更高并支持 Copper 模组）两种运行方式';

  @override
  String get mrOneClickCaption =>
      '可按当前所选版本或更新策略补齐 / 更新 JVM 后端（JRE、android-bridge）与 ART 后端（android-wrapper）。';

  @override
  String get mrInstallAllBtn => '一键更新 / 补齐环境';

  @override
  String get mrJavaTitle => 'Java 运行环境';

  @override
  String get mrJavaSub => 'JVM 后端必需组件，用于运行桌面版游戏 JAR；支持同一版本多变体并存并自定义命名';

  @override
  String get mrVersionTitle => '全局默认版本';

  @override
  String get mrLoadingVersions => '正在读取可下载版本…';

  @override
  String get mrJavaVersionDesc => '跟随最新或钉住某个大版本';

  @override
  String mrFollowLatestJava(String ver) {
    return '跟随最新（当前 Java $ver）';
  }

  @override
  String get mrFollowLatest => '跟随最新';

  @override
  String mrJavaCaption(String abi) {
    return '跟随最新会自动选用上游最新大版本；也可导入本地 JRE（如 JBR、OpenJDK）并重命名区分。设备 ABI：$abi';
  }

  @override
  String get mrInstallSelectedJavaBtn => '安装 / 重装所选版本';

  @override
  String get mrBridgeTitle => '安卓桥接';

  @override
  String get mrBridgeSub => 'JVM 后端核心组件，负责在安卓上承接图形、输入与窗口事件';

  @override
  String get mrBridgeVersionDesc => '跟随最新或钉住某个 tag';

  @override
  String get mrBridgeCaption => 'JVM 后端桥接程序，通常保持跟随最新即可。';

  @override
  String get mrReinstallBridgeBtn => '安装 / 重装 android-bridge';

  @override
  String get mrWrapperTitle => '加载器适配层';

  @override
  String get mrWrapperSub => 'JVM 后端可选组件，仅在使用 Copper 模组加载器时需要';

  @override
  String mrWrapperCaption(String ver) {
    return '仅启用 Copper Loader 时加载（默认版本 $ver）。';
  }

  @override
  String get mrReinstallWrapperBtn => '安装 / 重装 loader-wrapper';

  @override
  String get mrAndroidWrapperTitle => 'ART 运行包装器';

  @override
  String get mrAndroidWrapperSub =>
      'ART 后端组件，直接运行游戏 APK；更省电且对反射与动态类加载模组兼容性更好，不支持 Copper 模组';

  @override
  String get mrAndroidWrapperVersionDesc => '跟随最新或钉住某个 tag';

  @override
  String get mrAndroidWrapperCaption => '更省电，对反射和动态类加载模组兼容性更好；不支持 Copper 模组。';

  @override
  String get mrReinstallAndroidWrapperBtn => '安装 / 重装 android-wrapper';

  @override
  String get mrImportAndroidWrapperBtn => '导入本地 wrapper.jar';

  @override
  String mrImportAndroidWrapperSuccess(String tag) {
    return '已导入 Android 包装器：$tag';
  }

  @override
  String get mrImportAndroidWrapperFailed => '导入 Android 包装器失败';

  @override
  String get mrCleanSectionTitle => '清理运行环境';

  @override
  String get mrCleanSectionSub => '删除 JRE、android-bridge 与 android-wrapper';

  @override
  String mrCleanCaption(String size) {
    return '删除上述运行环境文件（共 $size），已安装的加载器与原生库会保留；下次启动时自动重下。';
  }

  @override
  String get mrStatusTitle => '状态';

  @override
  String get mrStatusReady => '已就绪';

  @override
  String get mrStatusIncomplete => '不齐（缺件）';

  @override
  String get mrCleanRuntimeBtn => '清理运行环境';

  @override
  String get impNothingTitle => '没有可导入的资源';

  @override
  String get impUnsupportedTitle => '不支持导入资源';

  @override
  String impUnsupportedPre126(String tag) {
    return '[$tag] 是 v126 之前的版本，无法指定游戏数据目录，资源导入后游戏读不到';
  }

  @override
  String get impDialogTitle => '导入本地资源';

  @override
  String impMoreFiles(int count) {
    return ' 等 $count 个文件';
  }

  @override
  String impUnrecognized(String shown, String more) {
    return '认不出这些文件（$shown$more）：支持游戏本体、模组、地图、蓝图';
  }

  @override
  String get impCopperModNoVersion => '这次导入没指定版本：Copper 模组只在走 Copper 加载器的版本里生效';

  @override
  String impCopperModVanillaWarn(String tag, int count) {
    return '[$tag] 没用 Copper 启动，这 $count 个 Copper 模组不会生效';
  }

  @override
  String get impImportGameTitle => '导入游戏';

  @override
  String impGameImportedMore(String tag, int remaining) {
    return '[$tag] 导入完成；本次还有 $remaining 个游戏本体未处理';
  }

  @override
  String impGameImportedDone(String tag) {
    return '[$tag] 导入完成';
  }

  @override
  String impExtraResTitle(int count) {
    return '还有 $count 个资源';
  }

  @override
  String impExtraResMsg(String tag) {
    return '要一起导入到刚建的 [$tag] 吗？';
  }

  @override
  String get impImportTogetherBtn => '一起导入';

  @override
  String impCopyFailed(String err) {
    return '复制失败：$err';
  }

  @override
  String get impNoDataDir => '未找到游戏数据目录';

  @override
  String get impGameUseImportGame => '游戏本体请用「导入游戏」或拖入启动器';

  @override
  String get impSettingsUnsupported => '暂不支持导入设置文件';

  @override
  String get impUnrecognizedResource => '无法识别的资源';

  @override
  String get impDoneTitle => '资源导入';

  @override
  String impDoneAllOk(int ok) {
    return '成功导入 $ok 个资源';
  }

  @override
  String impDonePartial(int ok, int fail, String detail) {
    return '成功 $ok 个，失败 $fail 个：$detail';
  }

  @override
  String impTargetDir(String path) {
    return '目标目录：$path';
  }

  @override
  String get impTargetSelectLabel => '导入目标';

  @override
  String get impTargetDefaultDir => '默认数据目录';

  @override
  String get impTargetUnisolated => '未隔离';

  @override
  String get impUnisolatedWarn => '当前版本未隔离，将导入默认数据目录，建议到设置中开启隔离';

  @override
  String get impTypeCopperMod => 'Copper 模组';

  @override
  String get impTypeMod => '模组';

  @override
  String impItemModMeta(String kind, String name, String author) {
    return '$kind  $name  |  作者  $author';
  }

  @override
  String impItemModVersion(String ver, String minVer) {
    return '版本  $ver   |   minGameVersion $minVer';
  }

  @override
  String impItemMapMeta(String name, String author) {
    return '地图  $name  |  作者  $author';
  }

  @override
  String impItemSchematicMeta(String name, String author) {
    return '蓝图  $name  |  作者  $author';
  }

  @override
  String get impSettingsItemTitle => '设置文件（暂不支持导入）';

  @override
  String impSelectedCount(int selected, int total) {
    return '已选 $selected / $total';
  }

  @override
  String get impImportingBtn => '导入中...';

  @override
  String impImportSelectedBtn(int count) {
    return '导入选中（$count）';
  }

  @override
  String get homeCanvasBoard => '画布看板';

  @override
  String get homeToolbarBoard => '看板';

  @override
  String get homeToolbarLayout => '布局';

  @override
  String get homeToolbarBackground => '背景';

  @override
  String get homeMenuAddCard => '添加看板卡片';

  @override
  String get homeMenuSelectVersion => '选择版本';

  @override
  String get homeMenuNoRecentVersions => '暂无最近游玩的其他版本';

  @override
  String get homeMenuDockLayout => '启动区布局';

  @override
  String get homeMenuBoardCards => '主页看板卡片';

  @override
  String get homeMenuEditBoard => '编辑主页看板';

  @override
  String get homeMenuFinishEditBoard => '完成看板编辑';

  @override
  String get homeMenuBackground => '主页背景';

  @override
  String get homeMenuCustomBgSoon => '自定义图片背景（即将支持）';

  @override
  String get homeDockUnknownVersion => '未知版本';

  @override
  String get homeDockIsolatedDir => '隔离目录';

  @override
  String get homeDockOfficialCore => '官方核心';

  @override
  String get homeDockSwitchHintDesktop => '点击选择版本 · 右键快切最近版本';

  @override
  String get homeDockSwitchHintTouch => '点击选择版本 · 长按快切最近版本';

  @override
  String get homeDockVersionSettingsHint => '版本设置';

  @override
  String get homeDockConfirmForceLaunch => '云存档正在同步，强制启动将中断同步？';

  @override
  String get homeDockConfirmStopGame => '确认中断正在运行的游戏？';

  @override
  String get homeDockActionForceLaunch => '强制启动';

  @override
  String get homeDockActionStopGame => '中断游戏';

  @override
  String get homeDockEmptyTitle => '尚未选择游戏版本';

  @override
  String get homeDockEmptySubtitle => '选择已有版本';

  @override
  String get homeDockEmptySubtitleDesktop => '选择已有版本，或右键快捷切换';

  @override
  String get homeDockEmptySubtitleTouch => '选择已有版本，或长按快捷切换';

  @override
  String get homeLaunchAborted => '已中断运行中的游戏';

  @override
  String get homeLaunchAbortRequested => '已请求中止当前运行中的游戏会话';

  @override
  String get homeLaunchErrorFallbackTitle => '游戏启动出了点问题';

  @override
  String get homeLaunchErrorFallbackDetail => '启动失败，请查看运行日志';

  @override
  String get homeLaunchActionOpenSettings => '打开设置';

  @override
  String get homeLaunchActionManageMods => '管理模组';

  @override
  String get homeLaunchActionViewDiagnostics => '查看诊断';

  @override
  String get homeLaunchActionRelaunch => '重新启动';

  @override
  String get homeCloudCardTitle => '云存档';

  @override
  String get homeCloudLoginFirst => '请先登录社区账号';

  @override
  String homeCloudUploadRev(int rev) {
    return '第 $rev 版';
  }

  @override
  String get homeCloudUploadLatestSnap => '最新快照';

  @override
  String homeCloudUploadResult(String rev, String size) {
    return '已上传$rev（$size）';
  }

  @override
  String get homeCloudUploadDoneTitle => '云存档上传完成';

  @override
  String get homeCloudUploadFailedTitle => '云存档上传失败';

  @override
  String get homeCloudStatusNoVersion => '未选版本';

  @override
  String get homeCloudSummaryNoVersion => '选择一个游戏版本后查看云存档状态';

  @override
  String get homeCloudStatusLoggedOut => '未登录';

  @override
  String homeCloudSummaryLoggedOut(String tag) {
    return '登录后可自动同步「$tag」的存档';
  }

  @override
  String get homeCloudStatusOtherOwner => '归属其他账号';

  @override
  String get homeCloudTrailingLocked => '已锁定';

  @override
  String get homeCloudSummaryOtherOwner => '当前数据目录归属其他账号，需先接管归属';

  @override
  String get homeCloudStatusDisabled => '未开启';

  @override
  String get homeCloudSummaryGlobalDisabled => '全局云存档总开关已关闭';

  @override
  String get homeCloudSummaryVersionDisabled => '当前版本未开启云存档';

  @override
  String get homeCloudStatusConflict => '存在冲突';

  @override
  String get homeCloudSummaryConflict => '本机与云端均有新进度，请对比处理';

  @override
  String get homeCloudActionResolve => '去处理';

  @override
  String get homeCloudStatusPendingUpload => '待上传';

  @override
  String homeCloudSummaryPendingUploadCount(int count) {
    return '本机有 $count 处新进度待上传';
  }

  @override
  String get homeCloudSummaryPendingUpload => '本机有新进度待上传';

  @override
  String get homeCloudActionUploadNow => '立即上传';

  @override
  String get homeCloudStatusPendingDownload => '云端有更新';

  @override
  String homeCloudSummaryPendingDownloadRev(int rev) {
    return '云端有第 $rev 版新进度';
  }

  @override
  String get homeCloudSummaryPendingDownload => '云端有更新进度可同步';

  @override
  String get homeCloudActionManage => '去管理';

  @override
  String get homeCloudStatusSynced => '已同步';

  @override
  String get homeCloudSummarySynced => '本机与云端已同步';

  @override
  String get homeCloudStatusBoundUnsynced => '待首次同步';

  @override
  String get homeCloudTrailingBound => '已关联';

  @override
  String get homeCloudSummaryBoundUnsynced => '已关联云端存档，请选择首次同步方向';

  @override
  String get homeCloudSummaryBoundUnsyncedShort => '已关联云端，待首次同步';

  @override
  String get homeCloudStatusDefaultSave => '默认存档';

  @override
  String get homeCloudStatusUnbound => '未关联';

  @override
  String get homeCloudSummaryDefaultUnsynced => '使用未隔离默认存档，尚未上传';

  @override
  String get homeCloudSummaryDefaultSave => '使用未隔离默认存档';

  @override
  String get homeCloudSummaryUnbound => '当前版本尚未关联云端存档';

  @override
  String get homeCloudSummaryUnboundShort => '尚未关联云端存档';

  @override
  String get homeCloudStatusStale => '关联失效';

  @override
  String get homeCloudSummaryStale => '关联的云端存档已不存在';

  @override
  String get homeCloudStatusChecking => '检查中';

  @override
  String get homeCloudTrailingSyncing => '同步中';

  @override
  String get homeCloudSummaryLinkedSlot => '已关联云端存档';

  @override
  String get homeCloudActionGoSettings => '去设置';

  @override
  String verSelDeleteVersionTitle(String tag) {
    return '确定删除 [$tag]？';
  }

  @override
  String verSelDeleteVersionMsg(String tag) {
    return '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除';
  }

  @override
  String get verSelRenameFolderTitle => '重命名目录';

  @override
  String get verSelFolderNameLabel => '目录名称';

  @override
  String get verSelNameExists => '名称已存在';

  @override
  String verSelDeleteFolderTitle(String tag) {
    return '确定要删除目录 [$tag] ？';
  }

  @override
  String get verSelDeleteFolderMsg => '将移除该目录下的所有版本记录';

  @override
  String get verSelAddFolderFailedTitle => '添加失败';

  @override
  String get verSelAddFolderNotExists => '所选路径不是存在的文件夹';

  @override
  String get verSelAddFolderTitle => '添加新目录';

  @override
  String verSelAddFolderFoundToast(int count) {
    return '已添加目录，找到 $count 个游戏版本';
  }

  @override
  String get verSelAddFolderEmptyToast => '已添加目录';

  @override
  String get verSelNewCategoryTitle => '新建分类';

  @override
  String get verSelCategoryNameLabel => '分类名称';

  @override
  String get verSelCategoryDefaultName => '新的分类';

  @override
  String get verSelNewCategoryFailedTitle => '新建失败';

  @override
  String get verSelNewCategoryFailedMsg => '无法在应用目录下创建分类文件夹';

  @override
  String get verSelSteamNotFoundTitle => '没找到 Steam 版';

  @override
  String get verSelSteamNotFoundMsg =>
      '确认 Steam 里装过 Mindustry；装在别处可以改用「添加新目录」指到它的安装目录';

  @override
  String verSelSteamFoundTitle(int count) {
    return '找到 $count 个 Steam 版';
  }

  @override
  String verSelSteamAdded(String names) {
    return '已加入：$names';
  }

  @override
  String verSelSteamRefreshed(String names) {
    return '已刷新：$names';
  }

  @override
  String get verSelPlayTimeNever => '未游玩';

  @override
  String get verSelPlayTimeLessMin => '<1 分钟';

  @override
  String verSelPlayTimeMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String verSelPlayTimeHours(String hours) {
    return '$hours 小时';
  }

  @override
  String get verSelLastLaunchNever => '未启动过';

  @override
  String get verSelLastLaunchJustNow => '刚刚';

  @override
  String verSelLastLaunchMinutesAgo(int minutes) {
    return '$minutes 分钟前';
  }

  @override
  String verSelLastLaunchHoursAgo(int hours) {
    return '$hours 小时前';
  }

  @override
  String verSelLastLaunchDaysAgo(int days) {
    return '$days 天前';
  }

  @override
  String get verSelIsolationExternal => '外置数据';

  @override
  String get verSelIsolationIsolated => '隔离存档';

  @override
  String get verSelIsolationShared => '共享数据';

  @override
  String get verSelActionSettings => '版本设置';

  @override
  String get verSelActionCreateVariant => '新建变体';

  @override
  String get verSelActionDeleteVersion => '删除版本';

  @override
  String get verRowSourceVanilla => '原版';

  @override
  String get verRowSourceBe => '测试';

  @override
  String get verRowSourceLocal => '本地';

  @override
  String get verRowBadgeIsolated => '隔离';

  @override
  String get verRowBadgeCloudSave => '云存档';

  @override
  String get verRowUnfavoriteHint => '取消收藏';

  @override
  String get verRowFavoriteHint => '收藏版本';

  @override
  String get shellBackAgainToBackground => '再按一次返回键退到后台';

  @override
  String get shellWinFormNarrow => '窄屏窗口';

  @override
  String get shellWinFormStandard => '标准窗口';

  @override
  String get shellWinFormWide => '宽屏窗口';

  @override
  String get shellWinMinimize => '最小化';

  @override
  String get shellWinHideToTray => '收纳至托盘';

  @override
  String get shellWinCloseCopper => '关闭 Copper Launcher';

  @override
  String get shellAccountSignedIn => '已登录';

  @override
  String get shellAccountSignedOut => '未登录';

  @override
  String get shellAccountDrawerCloseHint => '关闭抽屉 / 返回';

  @override
  String get shellAccountDrawerTitle => '账户与社区';

  @override
  String get shellAccountTabAccount => '账户';

  @override
  String get shellAccountTabFriends => '好友';

  @override
  String get shellAccountTabCloud => '云存档';

  @override
  String get shellAccountTabNotices => '通知';

  @override
  String get shellPageNotFound => '页面未找到';

  @override
  String get dlActDateUnknown => '日期未知';

  @override
  String get dlActBeTag => '测试 BE';

  @override
  String get dlActSourceDomesticFirst => '来源：优先国内源';

  @override
  String get dlActSourceGithubFirst => '来源：优先官方源';

  @override
  String get dlActSourceDomesticOnly => '来源：只用国内源';

  @override
  String get dlActSourceGithubOnly => '来源：只用官方源';

  @override
  String dlActStatsTotal(int total) {
    return '共 $total 个版本';
  }

  @override
  String dlActStatsTotalLatest(int total, String latest) {
    return '共 $total 个版本 · 最新 $latest';
  }

  @override
  String dlActStatsCategory(String major, int count, String range) {
    return '$major · $count 个版本 · $range';
  }

  @override
  String dlActCopiedTag(String tag) {
    return '已复制 $tag';
  }

  @override
  String dlActDownloadTitle(String name) {
    return '下载 $name';
  }

  @override
  String dlActCreateVersionTitle(String name) {
    return '创建新版本 · $name';
  }

  @override
  String get dlActDownloadBeTitle => '下载指定 BE 版本';

  @override
  String get bridgeInstChecking => '正在检查运行环境…';

  @override
  String get bridgeInstDetecting => '正在识别设备…';

  @override
  String get bridgeInstUnknownAbi => '认不出这台设备的 ABI，选不了对应的 Java 运行环境';

  @override
  String get bridgeInstIncomplete => '装完了但运行环境还不齐，请重试';

  @override
  String get bridgeInstTitle => '准备运行环境';

  @override
  String get bridgeInstDesc =>
      'Android 上要跑桌面版游戏，需要一份 Java 运行环境与 Copper Bridge。只在首次启动下载一次，装好后自动进入启动器。';

  @override
  String get bridgeInstFailed => '安装失败';

  @override
  String get bridgeInstConfirmStart => '确认并开始准备';

  @override
  String get bridgeInstAdvancedOptions => '高级选项';

  @override
  String get bridgeInstAdvancedHint => '自定义 Java、桥版本与网络代理';

  @override
  String get bridgeInstSkip => '跳过（不建议）';

  @override
  String get bridgeInstSkipBack => '暂不启动，返回主页';

  @override
  String get bridgeInstSkipDialogTitle => '确认跳过运行环境准备？';

  @override
  String get bridgeInstSkipDialogMsg =>
      '不建议跳过：缺少 Java 运行环境或 Copper Bridge 时无法启动游戏。你仍可先进入启动器，但启动游戏前必须补充安装。';

  @override
  String get bridgeInstSkipConfirm => '仍要跳过';

  @override
  String get bridgeInstContinueSetup => '继续准备';

  @override
  String get bridgeInstRequiredForLaunch =>
      '启动游戏前必须先补充运行环境（Java 运行环境与 Copper Bridge）。';

  @override
  String get bridgeInstRefreshVersions => '刷新版本';

  @override
  String get bridgeInstStepDevice => '识别设备架构';

  @override
  String get bridgeInstStepJava => 'Java 运行环境';

  @override
  String get bridgeInstStepBridge => 'Copper Bridge';

  @override
  String get bridgeInstAdjustOptions => '调整配置';

  @override
  String get bridgeInstCancelInstall => '取消并返回配置';

  @override
  String get bridgeInstErrorCopied => '已复制错误信息';

  @override
  String get bridgeInstNetworkSummary => '网络与镜像';

  @override
  String get syncProxyWindowTitle => '云同步';

  @override
  String get syncProxyHeaderTitle => '云同步代理';

  @override
  String get syncProxyDefaultVersion => '云存档';

  @override
  String get syncProxyPreparing => '准备检查云端存档';

  @override
  String get syncProxyCancel => '取消同步';

  @override
  String get syncProxyFinishing => '正在收尾…';

  @override
  String get syncProxyCancelling => '正在取消…';

  @override
  String syncProxyElapsedSec(int seconds) {
    return '$seconds 秒';
  }

  @override
  String syncProxyElapsedMinSec(int minutes, int seconds) {
    return '$minutes 分 $seconds 秒';
  }

  @override
  String syncProxyElapsedPrefix(String elapsed) {
    return '已耗时 $elapsed';
  }

  @override
  String get syncProxyPhaseChecking => '检查云端';

  @override
  String get syncProxyPhaseDownloading => '下载存档';

  @override
  String get syncProxyPhaseRestoring => '写入存档';

  @override
  String get syncProxyPhaseFinishing => '正在收尾';

  @override
  String get syncProxyPhaseLaunching => '正在启动游戏';

  @override
  String get syncProxyPhaseNeedsUi => '需要界面处理';

  @override
  String get syncProxyPhaseFinished => '同步结束';

  @override
  String get guideTipTitle => '提示';

  @override
  String get guideCloseHint => '关闭引导';

  @override
  String get guideSkip => '跳过';

  @override
  String get guidePrev => '上一步';

  @override
  String get guideNext => '下一步';

  @override
  String get shellBack => '返回';

  @override
  String get shellSwitchSection => '切换分段';

  @override
  String shellSwitchSectionA11y(String pageTitle) {
    return '$pageTitle，切换分段';
  }

  @override
  String shellNavMenuA11y(String label) {
    return '导航菜单，当前页 $label';
  }

  @override
  String get shellRailDragHint => '拖动调整侧边栏';

  @override
  String get shellRailFoldHint => '松开后将折叠侧边栏';

  @override
  String get shellTasksAndLogs => '任务与日志';

  @override
  String get taskOpenerBackground => '后台任务 ';

  @override
  String get taskOpenerError => '出现问题';

  @override
  String get taskOpenerOpenHint => '打开任务列表';

  @override
  String get commonPleaseSelect => '请选择';

  @override
  String get commonSearchEllipsis => '搜索…';

  @override
  String get commonNoMatches => '没有匹配的条目';

  @override
  String get commonUnlimited => '不限';

  @override
  String get commonExpand => '展开';

  @override
  String get commonCollapse => '收纳';

  @override
  String get viewModeCards => '卡片';

  @override
  String get viewModeList => '列表';

  @override
  String pagerPageOf(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String pagerPage(int current) {
    return '第 $current 页';
  }

  @override
  String get colorPickerTitle => '选择颜色';

  @override
  String get readmeNotFound => '没有找到 README';

  @override
  String get dragImportTitle => '导入本地资源';

  @override
  String get dragImportSubtitle => '拖入资源以导入';

  @override
  String get dragImportHint =>
      '支持导入游戏本体\nmod(.zip/.jar)  地图(.msav)  蓝图(.msch)  存档(.zip)\n也可以直接导入文件夹';

  @override
  String get memoryUsedLabel => '已占用';

  @override
  String get memoryAllocatedLabel => '将为游戏分配';

  @override
  String memoryUsedSummary(String used, String total, String percent) {
    return '已占用 $used / $total GB（$percent%）';
  }

  @override
  String memoryAllocatedSummary(String allocated) {
    return '将为游戏分配 $allocated GB';
  }

  @override
  String get javaDownloadFetching => '正在获取可用 Java 版本…';

  @override
  String javaDownloadRecommendedBadge(int version) {
    return '推荐 Java $version';
  }

  @override
  String get javaDownloadRecommendedHint => '当前版本推荐';

  @override
  String get javaDownloadStartBtn => '开始下载';

  @override
  String get javaFollowGlobal => '跟随全局';

  @override
  String get javaAutoSelect => '自动选择';

  @override
  String get localGameImportTagLabel => '版本标签';

  @override
  String vsModsDropHint(String tag) {
    return '松开鼠标即可将模组导入到「$tag」';
  }

  @override
  String get settingDynamicBgStyleTitle => '动态背景';

  @override
  String get settingDynamicBgStyleDesc => '选择全局动态背景纹理；关闭后只留底色，零重绘开销';

  @override
  String get settingDynamicBgStyleNone => '关闭';

  @override
  String get settingDynamicBgStyleDriftingGrid => '漂移网格';

  @override
  String get settingDynamicBgStyleHexLattice => '蜂窝六边';

  @override
  String get settingDynamicBgStyleContourField => '等高地形';

  @override
  String get settingDynamicBgStyleStarfieldDrift => '轨道星尘';

  @override
  String get settingDynamicBgMotionTitle => '动态背景动效';

  @override
  String get settingDynamicBgMotionDesc => '控制背景何时运动；仅切页动平时零后台重绘，切页时长与页面舞台同步';

  @override
  String get settingDynamicBgMotionContinuous => '持续动态';

  @override
  String get settingDynamicBgMotionTransition => '仅切页动';

  @override
  String get settingDynamicBgMotionStill => '静止';

  @override
  String get homeMenuBgMotion => '动态方式';

  @override
  String get defaultVersionFolderName => '默认文件夹';

  @override
  String get defaultVersionCategoryName => '默认分类';

  @override
  String get versionSortRecentAdded => '最近添加';

  @override
  String get versionSortRecentPlayed => '最近游玩';

  @override
  String get versionSortName => '版本名称';

  @override
  String get mindustrySortLatest => '最新发布';

  @override
  String get mindustrySortBuildAsc => '版本号';

  @override
  String get mindustrySortName => '名称';

  @override
  String get launchSettingWindowTooSmall => '窗口尺寸不能小于 320×160';

  @override
  String get loaderBadgeRecommended => '推荐';

  @override
  String get loaderBadgeCurrent => '当前';

  @override
  String get loaderBadgeInstalled => '已下载';

  @override
  String get loaderBadgeDownload => '需下载';

  @override
  String get loaderBadgeIncompatible => '不兼容';

  @override
  String get loaderBadgeLocal => '本地文件';

  @override
  String get loaderUseSelected => '使用此版本';

  @override
  String get loaderDownloadAndUse => '下载并使用';

  @override
  String get loaderRemoteEmpty => '未获取到远程版本，可重试或导入本地 .jar';

  @override
  String get loaderSectionInstalled => '本机已下载';

  @override
  String get loaderSectionRemote => '在线可下载';

  @override
  String get loaderModeVanilla => '原版启动';

  @override
  String get loaderModeCopper => 'Copper 模组加载器';

  @override
  String get loaderLocalJar => '本地 jar';

  @override
  String get vsShortcutsCardSubDesktop => '一键打开这个版本的各个数据文件夹';

  @override
  String get vsShortcutsCardSubAndroid => '把此版本固定到主屏幕，点它直接启动游戏';

  @override
  String get vsCreateShortcutTitleDesktop => '创建桌面快捷方式';

  @override
  String get vsCreateShortcutTitleAndroid => '添加到主屏幕';

  @override
  String get vsVersionIconDescDesktop => '启动器内与之后创建的桌面图标都用这张图';

  @override
  String get vsVersionIconDescAndroid => '启动器内与之后创建的主屏幕图标都用这张图';

  @override
  String get versionSelectEmptyCategoryMsgDesktop => '导入本地游戏，或添加一个已有游戏目录';

  @override
  String get versionSelectEmptyCategoryMsgMobile => '下载新版本，或新建一个分类';

  @override
  String get versionSelectRefreshCategory => '刷新分类';

  @override
  String get versionSelectCategoryActions => '分类操作';

  @override
  String get versionSelectRenameCategory => '重命名分类';

  @override
  String get versionSelectDeleteCategory => '删除分类';

  @override
  String versionSelectCategoryTooltip(String tag, int count, int liked) {
    return '当前分类 $tag，$count 个版本，$liked 个收藏；点按切换分类';
  }

  @override
  String get verSelRenameCategoryTitle => '重命名分类';

  @override
  String verSelDeleteCategoryTitle(String tag) {
    return '确定要删除分类 [$tag] ？';
  }

  @override
  String get verSelDeleteCategoryMsg => '将移除该分类下的所有版本记录';

  @override
  String get launchSettingOptionsSubtitleDesktop =>
      '下载与导入游戏时的默认隔离、窗口大小与 Java 运行时';

  @override
  String get launchSettingOptionsSubtitleAndroid => '下载与导入游戏时的默认隔离选项';

  @override
  String get launchSettingAdvancedSubtitleDesktop => '显卡、Steam 唤醒与启动参数';

  @override
  String get launchSettingAdvancedSubtitleAndroid => 'JVM 后端与 ART 后端的全局运行参数';

  @override
  String get settingSectionLaunchSubDesktop => 'Java 运行时与默认启动参数';

  @override
  String get settingSectionLaunchSubAndroid => '版本隔离、游戏内存与后端选项';

  @override
  String get settingSectionLauncherSubDesktop => '主题外观、语言与窗口行为';

  @override
  String get settingSectionLauncherSubAndroid => '主题外观、语言与显示';

  @override
  String get keyCaptureDefaultHintDesktop => '键盘键、鼠标键、滚轮都可以';

  @override
  String get keyCaptureDefaultHintAndroid => '当前环境仅支持部分外接键盘按键';

  @override
  String get keybindCaptureHintDesktop => '键盘键、鼠标键、滚轮都可以；想取消请点下面的按钮';

  @override
  String get keybindCaptureHintAndroid => '当前环境仅支持部分外接键盘按键；想取消请点按下面按钮';

  @override
  String get modDlReleasesHintDesktop => '单击选择下载文件 · 右键更多操作';

  @override
  String get modDlReleasesHintTouch => '点按选择下载文件 · 长按更多操作';

  @override
  String get mapSectionHintDesktop => '单击查详情 · 行尾直接下载';

  @override
  String get mapSectionHintTouch => '点按查详情 · 行尾直接下载';

  @override
  String get modListClickHintDesktop => '单击查看版本与下载';

  @override
  String get modListClickHintTouch => '点按查看版本与下载';

  @override
  String get impGameUseImportGameDesktop => '游戏本体请用「导入游戏」或拖入启动器';

  @override
  String get impGameUseImportGameMobile => '游戏本体请用「导入游戏」';

  @override
  String cloudGapMsgDesktop(String target, String path) {
    return '$target的存档已经解到 $path，但这份云包里还有本机没有的东西。';
  }

  @override
  String cloudGapMsgMobile(String target) {
    return '$target的存档已经解压完成，但这份云包里还有本机没有的东西。';
  }

  @override
  String get vsWrapperModeNoticeTitle => 'ART 后端（游戏 APK）';

  @override
  String get vsWrapperModeNoticeText =>
      '当前通过 ART 后端（android-wrapper）直接运行游戏 APK，更省电且对反射/动态类加载模组兼容性更好；不支持 Copper Loader。';

  @override
  String get vsAndroidJarNoticeTitle => 'JVM 后端（游戏 JAR）';

  @override
  String get vsAndroidJarNoticeText =>
      '当前通过 JVM 后端（JRE + android-bridge）运行游戏 JAR，性能更好，兼容普通原版模组并支持 Copper Loader；仅依赖反射或动态类加载的模组需要专门的 Copper 模组适配。';

  @override
  String get verSelAndroidPickAppTitle => '选择手机上已安装的游戏';

  @override
  String get verSelAndroidPickAppSub =>
      '检测到多个 Mindustry 客户端，点选要导入的版本，或直接从文件选择本地 APK';

  @override
  String get verSelAndroidImportApkModeTitle => '选择导入方式';

  @override
  String verSelAndroidImportApkModeMsg(String name, String pkg) {
    return '检测到「$name」（$pkg）。\n• 直接导入 APK（推荐）：抽取本机 APK 到独立隔离实例，免下载本体、原生 ART 直跑（支持原版与 X 端）。\n• 仅导入存档（内置 JVM）：下载对应桌面版 .jar 走 Android 桥（支持 CopperLoader）。';
  }

  @override
  String get verSelAndroidImportApkBtn => '直接导入 APK（推荐）';

  @override
  String get verSelAndroidImportBridgeBtn => '下载桌面版并导存档';

  @override
  String get verSelAndroidPickLocalApkBtn => '选择本地 APK 文件';

  @override
  String get verSelAndroidSplitApkHint =>
      '该应用为商店分包（Split APK），直接抽取可能缺少原生库，建议选择本地完整 APK 或下载桌面版';

  @override
  String get verSelAndroidExtractingApk => '正在提取已安装的 APK，请稍候…';

  @override
  String get verSelAndroidExtractFailed => '提取已安装 APK 失败，请确认应用未被卸载或改选本地 APK 文件';

  @override
  String verSelAndroidMigrateSavePromptTitle(String tag) {
    return '已导入 $tag';
  }

  @override
  String get verSelAndroidMigrateSavePromptMsg =>
      'APK 已导入为独立隔离版本，是否顺带迁移该游戏的本地存档？';

  @override
  String get verSelAndroidMigrateSaveBtn => '导入存档';

  @override
  String get verSelAndroidSkipBtn => '暂不导入';

  @override
  String get vsBodyFormatTitle => '本体文件类型';

  @override
  String get vsBodyFormatApkValue => 'ART 后端（APK）';

  @override
  String get vsBodyFormatJarValue => 'JVM 后端（JAR）';

  @override
  String get vsBodyFormatApkDesc => '使用 android-wrapper 运行 APK，省电且兼容反射类模组';

  @override
  String get vsBodyFormatJarDesc =>
      '使用 android-bridge 运行桌面版 JAR，支持 Copper 模组与 ANGLE';

  @override
  String get vsConvertFormatBtn => '转换文件类型';

  @override
  String get vsBackendRuntimeCardTitle => '后端运行时';

  @override
  String get vsBackendRuntimeCardSub => '当前实例的运行后端与本体类型，可原地切换并保留存档与云绑定';

  @override
  String get vsSwitchBackendRuntimeBtn => '切换运行时';

  @override
  String get vsConvertToApkTitle => '转换为 APK（ART 直跑）';

  @override
  String get vsConvertToApkMsg =>
      '手机端推荐使用 APK（ART 直跑），存档、配置与云存档绑定都会原样保留。\n目前暂未接入在线 APK 获取源，可从手机已安装游戏提取或选择本地 APK 文件。';

  @override
  String get vsConvertToApkCopperWarn =>
      '当前版本正在使用 CopperLoader，转换为 APK 后将自动切回原版启动（CopperLoader 需安卓桥 + JAR）。';

  @override
  String get vsConvertReuseLibraryApkBtn => '复用本体库 APK';

  @override
  String get vsConvertExtractInstalledApkBtn => '提取已安装 APK';

  @override
  String get vsConvertPickLocalApkBtn => '选择本地 APK';

  @override
  String get vsConvertToJarTitle => '转换为 JAR（安卓桥）';

  @override
  String get vsConvertToJarMsg =>
      '转换为桌面版 .jar 后可经安卓桥运行并支持 CopperLoader，当前版本的存档、配置与云存档绑定都会保留。';

  @override
  String get vsConvertReuseLibraryJarBtn => '复用本体库 JAR';

  @override
  String get vsConvertDownloadJarBtn => '在线下载对应 JAR';

  @override
  String get vsConvertPickLocalJarBtn => '选择本地 JAR';

  @override
  String get vsConvertSuccessApkToast => '已转换为 APK（ART 直跑）';

  @override
  String get vsConvertSuccessJarToast => '已转换为 JAR（安卓桥）';

  @override
  String get vsConvertFailedTitle => '转换文件类型失败';

  @override
  String get vsConvertNoInstalledApkToast =>
      '未检测到手机上已安装的 Mindustry 应用，请选择本地 APK 文件';

  @override
  String get vsLoaderRequiresBridgeMsg =>
      '当前版本为 APK（ART 后端），不支持 Copper 模组加载器。请先在「启动 → 后端运行时」切换为 JVM 后端（JAR）后再启用。';

  @override
  String cloudBodyFormatTagged(String format) {
    return '云存档标记：$format';
  }

  @override
  String get cloudBodyFormatUntagged => '云存档未标记文件类型';

  @override
  String get cloudPullFormatTitle => '选择同步文件类型';

  @override
  String get cloudPullFormatRecommendApk =>
      '同步默认使用云存档标记的文件类型，你也可以在此转换。手机端推荐使用 APK（ART 直跑）；如需使用 CopperLoader 则需要 JAR（安卓桥）。';

  @override
  String get cloudPullFormatRequiresBridge =>
      '该云存档标记使用了 CopperLoader，手机端必须通过安卓桥（JAR）运行；默认按 JAR 同步。';

  @override
  String get cloudPullFormatApkNoSourceHint =>
      '提示：目前暂未接入在线 APK 获取源；如本体库内暂无匹配 APK，下一步可从手机已安装游戏提取、选择本地 APK，或改用 JAR 自动下载。';

  @override
  String get cloudPullFormatApkLibraryReady => '本体库中已有可用 APK，将直接复用并同步云存档。';

  @override
  String get cloudPullFormatOptionApk => 'APK（ART 推荐）';

  @override
  String get cloudPullFormatOptionJar => 'JAR（安卓桥）';

  @override
  String get cloudPullApkSourceTitle => '选择 APK 来源';

  @override
  String cloudPullApkSourceMsg(String release) {
    return '目前暂未接入在线 APK 获取源，且本体库中暂无 $release 的 APK。可从手机已安装游戏提取、选择本地 APK，或转换为 JAR（安卓桥）自动下载。';
  }

  @override
  String get cloudPullSwitchToJarBtn => '改用 JAR 自动下载';

  @override
  String get cloudGapMobileApkHint =>
      '手机端推荐使用 APK（ART 直跑）；目前暂未接入在线 APK 获取源，可直接点「装游戏版本」先按 JAR（安卓桥）下载，或在版本页导入本地/已安装 APK';

  @override
  String get cloudGapMobileCopperHint =>
      '该云存档使用了 CopperLoader，手机端需通过 JAR（安卓桥）运行，点「装游戏版本」即可下载对应桌面版 .jar';

  @override
  String get cloudPullFormatDesktopOrigin =>
      '该云存档由桌面端上传（原版 JAR）；手机端默认推荐 APK（ART 直跑），也可以在此切换为 JAR（安卓桥）。';

  @override
  String get cloudApkCopperMismatchTitle => '云存档已启用 CopperLoader';

  @override
  String get cloudApkCopperMismatchText =>
      '当前版本为 APK（ART 后端），无法加载 Copper 模组加载器与 Copper 模组。请前往「启动 → 后端运行时」切换为 JVM 后端（JAR），存档与云绑定会原样保留。';

  @override
  String get cloudBodyFormatDesktopJar => '桌面 JAR';

  @override
  String get launchLegacyUnisolatedTitle => '无法为该版本隔离';

  @override
  String launchLegacyUnisolatedContent(String tag) {
    return '[$tag] 在当前平台不支持隔离数据目录，无法与默认存档分开存放。启动后会直接读写共享默认存档，可能造成现有存档损坏或版本不兼容；建议先备份存档后再继续。';
  }

  @override
  String get launchLegacyUnisolatedConfirm => '仍然启动';

  @override
  String get launchLegacySharedSavesTitle => '共享存档风险警告';

  @override
  String launchLegacySharedSavesContent(String tag) {
    return '[$tag] 是较老的版本，且当前未开启版本隔离。启动后会直接读写默认共享存档，可能导致现有存档损坏或版本不兼容；建议先开启版本隔离，或备份存档后再继续。';
  }

  @override
  String get vsIsolationForced => '已强制隔离';

  @override
  String get vsIsolationForcedDesc => 'BE 与 Copper 版本强制使用独立数据目录，避免污染原版共享存档';

  @override
  String get launchSharedUpgradeTitle => '升级共享存档？';

  @override
  String launchSharedUpgradeContent(
    String recordedMajor,
    String tag,
    String currentMajor,
  ) {
    return '默认共享数据目录当前由 $recordedMajor 使用，使用 [$tag]（$currentMajor）未隔离启动会迁移战役区块并升级存档格式，之后退回旧版本可能无法读取。如果只是体验新版，建议直接开启版本隔离启动。';
  }

  @override
  String get launchSharedUpgradeContinue => '升级共享目录并启动';

  @override
  String get launchSharedIsolateAndLaunch => '开启隔离并启动';

  @override
  String launchLegacySharedSavesWithMaxContent(
    String recordedMajor,
    String tag,
  ) {
    return '默认共享数据目录已由更高版本（$recordedMajor）使用，[$tag] 当前未开启版本隔离。直接启动可能损坏现有共享存档或引发版本不兼容；建议开启版本隔离后再启动。';
  }

  @override
  String get aboutAutoUpdateTitle => '自动检查更新';

  @override
  String get aboutAutoUpdateSubtitle => '启动时按所选通道及更稳定通道自动检查新版本';

  @override
  String get aboutAutoUpdateModeEvery => '每次更新都提醒';

  @override
  String get aboutAutoUpdateModeEveryDesc => '所选通道及更稳定通道发布任意新版本时提醒';

  @override
  String get aboutAutoUpdateModeMajor => '重要版本更新';

  @override
  String get aboutAutoUpdateModeMajorDesc =>
      '仅在更新日志标明重要更新或更新篇幅较长时提醒（含严重 Bug 修复）';

  @override
  String get aboutAutoUpdateModeCritical => '仅严重 Bug 修复';

  @override
  String get aboutAutoUpdateModeCriticalDesc =>
      '仅在更新日志明确标明严重 Bug 修复、安全或紧急修复时提醒';

  @override
  String get aboutAutoUpdateModeOff => '不提醒';

  @override
  String get aboutAutoUpdateModeOffDesc => '关闭启动自动检查，仅在手动点击「检查更新」时查询';

  @override
  String aboutAutoUpdateSnoozedNotice(String date) {
    return '已暂停自动更新提醒至 $date（期间即使有新版本也不会提醒）';
  }

  @override
  String get aboutAutoUpdateResumeNow => '立即恢复';

  @override
  String get updateAutoPromptTitle => '发现新版本';

  @override
  String get updateBadgeMajor => '重要更新';

  @override
  String get updateBadgeCritical => '严重修复';

  @override
  String get updateAutoNextTime => '下次一定';

  @override
  String get updateAutoUpdateNow => '更新';

  @override
  String get updateAutoSnoozeMenu => '不再提醒';

  @override
  String updateAutoSnoozeDays(int days) {
    return '$days 天内不再提醒';
  }

  @override
  String get updateAutoSnoozeNever => '永不（关闭自动检查）';

  @override
  String get updateAutoBackgroundStarted => '已转入后台下载更新，可在任务列表查看进度';

  @override
  String updateAutoSnoozedToast(int days) {
    return '已暂停自动更新提醒 $days 天';
  }

  @override
  String get updateAutoDisabledToast => '已关闭自动检查更新，可在「启动器设置」中重新开启';

  @override
  String get launchSettingMemorySubtitleAndroid =>
      '仅对 JVM 后端（JAR）生效；自动分配会按可用内存和模组大小估算';

  @override
  String get launchSettingBridgeRendererTitle => '渲染模式';

  @override
  String get launchSettingBridgeRendererDesc =>
      '选择 OpenGL ES 版本（自动 / GL3 / GL2）；自动将交由系统按设备能力选择';

  @override
  String get launchSettingBridgeLogcatTitle => '输出到系统日志';

  @override
  String get launchSettingBridgeLogcatDesc =>
      '同时将启动与游戏日志输出到 Android 系统日志（logcat），默认关闭';

  @override
  String get launchSettingBridgeExtraArgsTitle => '附加启动参数';

  @override
  String get launchSettingBridgeExtraArgsDesc => '仅高级排查使用，附加给安卓桥接的额外参数；留空不附加';

  @override
  String get launchSettingArtDebugTitle => 'APK 启动调试日志';

  @override
  String get launchSettingArtDebugDesc => '启动游戏 APK 时输出更详细的诊断日志';

  @override
  String launchSettingMobileRuntimeSummary(
    String artState,
    String jvmState,
    String size,
  ) {
    return 'ART 后端：$artState · JVM 后端：$jvmState（$size）';
  }

  @override
  String get mrArtBackendStatus => 'ART 后端状态';

  @override
  String get mrJvmBackendStatus => 'JVM 后端状态';

  @override
  String get mrInstallArtBtn => '补齐 ART 后端';

  @override
  String get mrInstalledVersionsTitle => '已安装';

  @override
  String mrDeleteVersionConfirmTitle(String name) {
    return '删除 $name？';
  }

  @override
  String get mrDeleteVersionConfirmMsg => '删除后随时可以重新下载或从本地导入。';

  @override
  String mrDeletedVersionToast(String name) {
    return '已删除 $name';
  }

  @override
  String get mrImportJreBtn => '导入 JRE 压缩包';

  @override
  String mrImportJreSuccess(String ver) {
    return '已导入 JRE：$ver';
  }

  @override
  String get mrImportJreFailed => '导入 JRE 失败';

  @override
  String get mrImportBridgeBtn => '导入本地 bridge.jar';

  @override
  String mrImportBridgeSuccess(String tag) {
    return '已导入 android-bridge：$tag';
  }

  @override
  String get mrImportBridgeFailed => '导入 android-bridge 失败';

  @override
  String get mrWrapperVersionDesc => '跟随最新或钉住某个版本';

  @override
  String get mrImportWrapperBtn => '导入本地 loader-wrapper.jar';

  @override
  String mrImportWrapperSuccess(String ver) {
    return '已导入 loader-wrapper：$ver';
  }

  @override
  String get mrImportWrapperFailed => '导入 loader-wrapper 失败';

  @override
  String get mrLoaderTitle => 'Copper 模组加载器';

  @override
  String get mrLoaderSub => '运行 Copper 模组时使用的加载器，不装 Copper 模组时无需安装';

  @override
  String get mrLoaderCaption => '多个游戏版本共用这里的 Copper Loader；原版 JAR 不需要装。';

  @override
  String mrLoaderCount(int count) {
    return '已安装 $count 个版本';
  }

  @override
  String get mrLoaderRemoteTitle => '可下载版本';

  @override
  String get mrLoaderRemoteDesc => '从 MDTCopper/loader 下载到本地加载器库';

  @override
  String get mrLoaderDownloadBtn => '下载版本';

  @override
  String get mrLoaderImportBtn => '导入本地 Copper 模组加载器 JAR';

  @override
  String mrLoaderImportSuccess(String ver) {
    return '已导入 Copper 模组加载器：$ver';
  }

  @override
  String get mrLoaderImportFailed => '导入本地 Copper 模组加载器失败';

  @override
  String get mrNativeLibsTitle => '游戏原生库缓存';

  @override
  String get mrNativeLibsSub => 'JVM 后端运行桌面版 JAR 时所需的安卓原生动态库，首次启动对应版本时会自动获取并缓存';

  @override
  String mrNativeLibsStatus(int count, String size) {
    return '已缓存 $count 个版本 · $size';
  }

  @override
  String get mrNativeLibsEmpty => '暂无缓存，首次启动 JAR 时自动下载';

  @override
  String get mrNativeLibsCaption =>
      '不同 Mindustry 版本对应各自的 Arc / GDX 原生库；原生库异常时可清理重下。';

  @override
  String get mrClearNativeLibsBtn => '清理安卓移动库缓存';

  @override
  String get mrClearNativeLibsConfirmTitle => '清理游戏安卓移动库缓存？';

  @override
  String mrClearNativeLibsConfirmMsg(String size) {
    return '将删除已缓存的 Arc / GDX 原生库（共 $size），下次启动游戏 JAR 时会按版本自动重新拉取。';
  }

  @override
  String get mrClearNativeLibsToast => '已清理安卓移动库缓存';

  @override
  String get vsBridgeRendererDesc => '选择 OpenGL ES 版本（自动 / GL3 / GL2），默认跟随全局设置';

  @override
  String get vsBridgeLogcatDesc => '控制此版本是否把日志输出到 Android logcat';

  @override
  String get vsBridgeExtraArgsDesc => '仅高级排查使用，留空则跟随全局设置';

  @override
  String get vsAndroidJreDesc => '指定此版本使用的 JRE（含自定义变体）；默认跟随全局设置';

  @override
  String get vsArtCardTitle => 'ART 后端选项';

  @override
  String get vsArtCardSub => '调试日志与运行缓存';

  @override
  String get vsArtDebugTitle => '调试日志';

  @override
  String get vsArtDebugDesc => '控制此版本启动 APK 时是否输出详细诊断日志，默认跟随全局设置';

  @override
  String get vsArtCacheTitle => 'ART 运行缓存';

  @override
  String vsArtCacheDesc(String size) {
    return 'APK 解包与优化缓存（当前 $size），清理不影响存档与模组';
  }

  @override
  String get vsArtClearCacheBtn => '清理缓存';

  @override
  String get vsArtClearCacheToast => '已清理 ART 运行缓存';

  @override
  String get bridgeGlModeAuto => '自动';

  @override
  String get launchSettingBridgeAngleTitle => '使用 ANGLE 渲染';

  @override
  String get launchSettingBridgeAngleDesc =>
      '将 OpenGL ES 调用转译至 Vulkan 或系统驱动，可改善部分设备的渲染异常';

  @override
  String get launchSettingBridgeAnglePathTitle => '自定义 ANGLE 库目录';

  @override
  String get launchSettingBridgeAnglePathDesc =>
      '指定自定义 ANGLE 图形库所在目录；留空则不指定外部目录';

  @override
  String get launchSettingBridgeAnglePathHint => '留空不使用自定义目录';

  @override
  String get launchSettingBridgeNoJvmArgsTitle => '禁用默认 JVM 调优参数';

  @override
  String get launchSettingBridgeNoJvmArgsDesc =>
      '关闭内置的默认垃圾回收与内存预分配等调优参数，仅保留自定义参数';

  @override
  String get launchSettingBridgeLogLevelTitle => 'JVM 后端日志级别';

  @override
  String get launchSettingBridgeLogLevelDesc =>
      '标准仅记录常规信息；调试包含游戏调试输出；详细记录完整运行日志';

  @override
  String get bridgeLogLevelNormal => '标准';

  @override
  String get bridgeLogLevelDebug => '调试';

  @override
  String get bridgeLogLevelVerbose => '详细';

  @override
  String get vsBridgeAngleDesc => '选择此版本使用的 ANGLE 图形库，默认跟随全局设置';

  @override
  String get vsBridgeAnglePathDesc => '填写自定义 ANGLE 图形库所在目录，留空则跟随全局设置';

  @override
  String get vsBridgeNoJvmArgsDesc => '控制此版本是否关闭内置默认 JVM 调优参数，默认跟随全局设置';

  @override
  String get vsBridgeLogLevelDesc => '设置此版本的运行日志详细程度，默认跟随全局设置';

  @override
  String get commonRename => '重命名';

  @override
  String get mrImportJreDirBtn => '导入 JRE 目录';

  @override
  String get mrJreNameDialogTitle => '命名 JRE';

  @override
  String get mrJreNameDialogMsg => '起个名字方便区分同版本的不同变体，如 jbr-21、openjdk-21。';

  @override
  String get mrJreNameDialogHint => '例如 jbr-21、openjdk-21';

  @override
  String get mrRenameJreTitle => '重命名 JRE';

  @override
  String mrRenameJreSuccess(String name) {
    return '已重命名为 $name';
  }

  @override
  String get mrRenameJreFailed => '重命名失败，名称不可用或已存在';

  @override
  String get mrAngleTitle => 'ANGLE 图形库';

  @override
  String get mrAngleSub =>
      'JVM 后端可选图形库（需包含 libEGL 与 libGLESv2），导入后可在高级选项或版本设置中启用';

  @override
  String get mrAngleEmpty => '未导入自定义库';

  @override
  String mrAngleSummary(String count, String size) {
    return '$count 份 · 共 $size';
  }

  @override
  String mrAngleEntrySub(String count, String size) {
    return '$count 个 .so · $size';
  }

  @override
  String get mrAngleCaption =>
      '支持 zip / apk / tar.xz / tar.gz 或已解压目录，需包含 libEGL 与 libGLESv2 动态库；导入后可在下方高级选项或版本设置中选用。';

  @override
  String get mrImportAngleArchiveBtn => '导入 ANGLE 压缩包';

  @override
  String get mrImportAngleDirBtn => '导入 ANGLE 目录';

  @override
  String get mrAngleNameDialogTitle => '命名 ANGLE 库';

  @override
  String get mrAngleNameDialogMsg => '起个名字方便区分不同版本，如 angle-arm64、angle-vk。';

  @override
  String get mrAngleNameDialogHint => '例如 angle-arm64、angle-vk';

  @override
  String get mrRenameAngleTitle => '重命名 ANGLE 库';

  @override
  String mrImportAngleSuccess(String name) {
    return '已导入 ANGLE 库：$name';
  }

  @override
  String get mrImportAngleFailed => '导入失败，未找到 libEGL 与 libGLESv2';

  @override
  String get angleModeOff => '关闭（设备原生 GLES）';

  @override
  String get angleModeSystem => '系统自带 ANGLE';

  @override
  String get angleModeCustomPath => '自定义目录路径';

  @override
  String angleModeManaged(String name) {
    return '已导入：$name';
  }

  @override
  String get launchSettingBridgeAngleSourceTitle => 'ANGLE 图形库';

  @override
  String get launchSettingBridgeAngleSourceDesc =>
      '使用 ANGLE 替代设备原生 GLES 驱动，原生驱动渲染异常时使用';

  @override
  String mrRenameAngleSuccess(String name) {
    return '已重命名为「$name」';
  }

  @override
  String get mrRenameAngleFailed => '重命名 ANGLE 图形库失败';

  @override
  String get backendTooltipBoth =>
      'ART 后端（android-wrapper）：直接运行官方或第三方 Android APK，无需 JRE，启动快但不支持 Copper 模组。\nJVM 后端（android-bridge + JRE）：在独立 Java 虚拟机中运行桌面版 JAR，支持 Copper 模组加载器与 ANGLE 渲染。';

  @override
  String get backendTooltipArt =>
      'ART 后端通过 android-wrapper 直接在 Android 运行时中加载游戏 APK，无需 JRE 与原生库缓存，适合原版或第三方修改版 APK。';

  @override
  String get backendTooltipJvm =>
      'JVM 后端通过内置 JRE 与 android-bridge 运行桌面版 Mindustry JAR，支持 Copper 模组加载器、自定义内存上限与 ANGLE 渲染层。';

  @override
  String get mrManageComponentsTitle => '后端组件与版本管理';

  @override
  String get mrManageComponentsSub => '下载、选择或导入 ART / JVM 后端组件与 Java 运行环境';

  @override
  String get mrOneClickCheckingToast => '正在检查当前所选版本与更新策略…';

  @override
  String get mrOneClickUpToDateTitle => '当前环境已是目标版本';

  @override
  String get mrOneClickUpToDateMsg =>
      '本地已安装的 ART 与 JVM 运行环境与当前所选版本或更新策略一致，是否重新下载并安装？';

  @override
  String get mrOneClickReinstallBtn => '重新安装';

  @override
  String get launchSettingJvmBackendTitle => 'JVM 后端选项';

  @override
  String get launchSettingJvmBackendSubtitle => '仅对运行桌面版 JAR 的实例生效，单版本设置可单独覆盖';

  @override
  String get launchSettingArtBackendTitle => 'ART 后端选项';

  @override
  String get launchSettingArtBackendSubtitle =>
      '仅对直跑 Android APK 的实例生效，单版本设置可单独覆盖';

  @override
  String get vsBridgeVersionTitle => 'JVM 后端桥版本';

  @override
  String get vsBridgeVersionDesc =>
      '指定该实例使用的 android-bridge 版本；跟随全局时使用启动设置中的选择';

  @override
  String get vsArtWrapperVersionTitle => 'ART 后端包装器版本';

  @override
  String get vsArtWrapperVersionDesc =>
      '指定该实例使用的 android-wrapper 版本；跟随全局时使用启动设置中的选择';

  @override
  String get vsCopperLoaderVersionTitle => 'Copper 模组加载器版本';

  @override
  String get vsCopperLoaderVersionDesc =>
      '指定该实例使用的 Copper 模组加载器版本；跟随最新时自动选用本地最高版本';

  @override
  String get mrDownloadVersionBtn => '下载版本';

  @override
  String mrDownloadDialogTitle(String name) {
    return '下载 $name';
  }

  @override
  String get mrDownloadDialogEmpty => '未获取到可用版本，请检查网络后重试';

  @override
  String mrDownloadDialogInstalledTag(String ver) {
    return '$ver（已安装）';
  }

  @override
  String mrFollowLatestWithVer(String ver) {
    return '跟随最新（$ver）';
  }

  @override
  String get launcherSettingUpdateTitle => '更新';

  @override
  String get launcherSettingUpdateSubtitle => '接收的版本通道与启动自动检查策略';

  @override
  String get routeVersionConvert => '更新或转换游戏版本';

  @override
  String get homeLaunchUpdating => '更新中...';

  @override
  String get vsConvertVersionTitle => '更新或转换游戏版本';

  @override
  String get vsConvertVersionDesc =>
      '原地更换该实例的游戏版本，并完整列出加载器、模组与存档兼容限制（一般只推荐向上更新）';

  @override
  String get vsConvertVersionBtn => '更新或转换';

  @override
  String get vsLockedBannerTitle => '该实例正在更新或转换中';

  @override
  String get vsLockedBannerBody =>
      '在完成所有更换前，该实例仅允许只读查看，暂不可游玩、修改或删除；任务完成后将自动解锁。';

  @override
  String get vcNoVersionTitle => '未指定游戏实例';

  @override
  String get vcNoVersionMsg => '请从版本列表或版本设置中进入「更新或转换游戏版本」。';

  @override
  String get vcUpgradeRecommendedTitle => '一般仅推荐向上更新游戏版本';

  @override
  String get vcUpgradeRecommendedBody =>
      '向更高版本更新通常兼容性最好；往低版本降级或跨分支（正式版 ↔ BE）转换存在存档损坏与模组失效风险。如需同时保留旧版本，请改用快捷与诊断中的「新建变体」。';

  @override
  String get vcLockedTitle => '该实例正在更新或转换中';

  @override
  String get vcLockedBody => '当前已有转换任务在后台执行，实例处于只读锁定状态，完成后自动解锁。';

  @override
  String vcCurrentReleaseLabel(String release) {
    return '当前版本：$release';
  }

  @override
  String vcTargetReleaseBadge(String tag) {
    return '目标：$tag';
  }

  @override
  String get vcBranchRelease => '正式版';

  @override
  String get vcBranchBe => 'BE 预览版';

  @override
  String get vcSelectTargetTitle => '选择目标游戏版本';

  @override
  String get vcSelectTargetSubtitle => '原地切换至任意正式版或 BE 预览版；优先推荐向上更新';

  @override
  String get vcRefreshList => '刷新列表';

  @override
  String get vcSearchHint => '搜索目标版本号（如 v159、146）';

  @override
  String get vcLoadingReleases => '正在拉取可用游戏版本列表…';

  @override
  String get vcLoadReleasesFailedTitle => '无法加载版本列表';

  @override
  String get vcLoadReleasesFailedMsg => '未能拉取远端游戏版本列表，请检查网络后重试。';

  @override
  String get vcEmptyReleasesTitle => '没有匹配的目标版本';

  @override
  String get vcEmptyReleasesMsg => '尝试清空搜索关键词或切换正式版 / BE 预览版分支。';

  @override
  String get vcBadgeCached => '已缓存';

  @override
  String get vcBadgeUpgrade => '推荐更新';

  @override
  String get vcBadgeDowngrade => '降级';

  @override
  String get vcBadgeCrossFamily => '跨分支';

  @override
  String get vcBadgeCurrent => '当前';

  @override
  String get vcChecksTitle => '转换条件与限制体检';

  @override
  String get vcChecksSubtitle => '逐项检查加载器、已装模组、存档兼容性与实例状态';

  @override
  String vcSummaryBlockers(int count) {
    return '$count 项阻断';
  }

  @override
  String vcSummaryDangers(int count) {
    return '$count 项高危';
  }

  @override
  String vcSummaryWarnings(int count) {
    return '$count 项警告';
  }

  @override
  String vcSummaryAutoActions(int count) {
    return '$count 项自动处理';
  }

  @override
  String get vcSelectTargetFirstTitle => '尚未选择目标版本';

  @override
  String get vcSelectTargetFirstMsg =>
      '请先在上方选择一个目标游戏版本，以完整检查 Loader、模组与存档兼容限制。';

  @override
  String get vcAnalyzing => '正在检查加载器适配表、模组索引与存档兼容性…';

  @override
  String get vcSeverityBlocker => '阻断';

  @override
  String get vcSeverityDanger => '高危';

  @override
  String get vcSeverityWarning => '警告';

  @override
  String get vcSeverityAutoAction => '自动处理';

  @override
  String get vcSeverityOk => '通过';

  @override
  String get vcSeverityInfo => '说明';

  @override
  String get vcDropLoaderTitle => '切回原版启动（移除 Copper Loader）';

  @override
  String get vcDropLoaderDescRequired => '目标版本不支持 Copper Loader，必须开启此项才能继续转换。';

  @override
  String get vcDropLoaderDescSuggested =>
      '未找到适配 Loader，建议开启以原版启动；关闭则保留原 Loader 强行转换。';

  @override
  String vcModDetailsTitle(int count) {
    return '已装模组兼容明细（$count）';
  }

  @override
  String get vcModDetailsSubtitle => '查看每个已装模组在目标版本下的替换或禁用策略';

  @override
  String get vcModStatusCompatible => '兼容';

  @override
  String get vcModStatusAutoReplace => '可自动替换';

  @override
  String get vcModStatusNoRelease => '无适配版本';

  @override
  String get vcModStatusLocalIncompatible => '本地版不兼容';

  @override
  String get vcModStatusLocalUnknown => '无法核对';

  @override
  String get vcModStatusCopperDropped => '原版不加载';

  @override
  String get vcOptionsTitle => '转换与保护选项';

  @override
  String get vcOptionsSubtitle => '执行期间实例进入只读锁定（不可游玩），全部资源下载校验就绪后才会落盘替换';

  @override
  String vcOptAutoReplaceTitle(int count) {
    return '自动替换为适配目标版本的模组（$count 个）';
  }

  @override
  String get vcOptAutoReplaceDesc => '先在临时目录下载并校验全部适配模组，全部就绪后再统一落盘替换。';

  @override
  String vcOptDisableIncompatTitle(int count) {
    return '自动禁用无适配版本的模组（$count 个）';
  }

  @override
  String get vcOptDisableIncompatDesc => '为不兼容模组添加 .disable 后缀，防止转换后启动游戏崩溃。';

  @override
  String get vcOptBackupTitle => '落盘更换前自动备份存档与设置';

  @override
  String get vcOptBackupDesc =>
      '将当前 saves/ 与 settings.bin 备份到实例目录下；降级或跨分支时强烈建议开启。';

  @override
  String get vcConfirmRiskCheckbox => '我已知晓上述限制与存档损坏风险，确认原地转换该实例';

  @override
  String vcStartUpgradeBtn(String tag) {
    return '开始更新至 $tag';
  }

  @override
  String vcStartConvertBtn(String tag) {
    return '开始转换至 $tag';
  }

  @override
  String vcToastUpgradeStarted(String source, String target) {
    return '已开始更新 $source → $target，完成前实例已锁定';
  }

  @override
  String vcToastConvertStarted(String source, String target) {
    return '已开始转换 $source → $target，完成前实例已锁定';
  }
}
