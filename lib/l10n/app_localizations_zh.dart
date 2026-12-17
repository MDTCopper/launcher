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
  String get launcherSettingFullscreenTitle => '全屏（隐藏状态栏）';

  @override
  String get launcherSettingFullscreenDesc => '全屏显示启动器，隐藏状态栏与导航栏';

  @override
  String get launcherSettingLandscapeTitle => '横屏锁定';

  @override
  String get launcherSettingLandscapeDesc =>
      '开启后启动器固定横屏，游戏也同步锁定横屏；关闭时跟随手机系统旋转锁（游戏同步跟随）';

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
    return '已就绪 · $size';
  }

  @override
  String get launchSettingMobileRuntimeIncomplete => '不齐，点开装齐';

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
  String get gameSettingOverrideDesc => '开启后启动游戏时会把这里的设置写进游戏；关闭则完全用游戏自己的设置';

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
  String get gameSettingSectionOverrideSub => '游戏内设置由启动器统一接管，按版本保存';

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
  String get aboutCreditMdtbbsSub => '国内下载节点';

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
  String modListSectionStats(int total, int page) {
    return '共 $total 个 · 第 $page 页';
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
  String friendsUserFallback(int id) {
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
  String get loaderJarLabel => 'Copper 加载器';

  @override
  String get loaderPickerTitle => '选择 Copper 加载器';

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
}
