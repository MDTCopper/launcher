import 'package:flutter/widgets.dart';

/// Copper Launcher 自研圆角图标字体（152 枚 · 24×24 网格 · 2px 等宽全圆角纯填充）
///
/// 接入方式：在 pubspec.yaml 的 flutter.fonts 下注册 `CopperIcons`，
/// 然后直接通过 `Icon(CuIcons.play, size: 20)` 调用。
abstract final class CuIcons {
  static const String _fontFamily = 'CopperIcons';

  // ── 基础操作 ──
  /// 关闭（替代 Icons.close / close_rounded）
  static const IconData close = IconData(0xE900, fontFamily: _fontFamily);
  /// 确认（替代 Icons.check / check_rounded）
  static const IconData check = IconData(0xE901, fontFamily: _fontFamily);
  /// 新建/添加（替代 Icons.add / add_rounded）
  static const IconData add = IconData(0xE902, fontFamily: _fontFamily);
  /// 启动游戏（替代 Icons.play_arrow / play_arrow_rounded）
  static const IconData play = IconData(0xE903, fontFamily: _fontFamily);
  /// 刷新（替代 Icons.refresh / refresh_rounded）
  static const IconData refresh = IconData(0xE904, fontFamily: _fontFamily);
  /// 下载（替代 Icons.download / file_download）
  static const IconData download = IconData(0xE905, fontFamily: _fontFamily);
  /// 上传（下载图标对称配套）
  static const IconData upload = IconData(0xE906, fontFamily: _fontFamily);
  /// 搜索（替代 Icons.search / search_rounded）
  static const IconData search = IconData(0xE907, fontFamily: _fontFamily);
  /// 复制（替代 Icons.copy / copy_rounded）
  static const IconData copy = IconData(0xE908, fontFamily: _fontFamily);
  /// 编辑（替代 Icons.edit / edit_outlined）
  static const IconData edit = IconData(0xE909, fontFamily: _fontFamily);
  /// 删除（替代 Icons.delete_outline / delete_outline_rounded）
  static const IconData trash = IconData(0xE90A, fontFamily: _fontFamily);
  /// 收藏（替代 Icons.star_outline / star_outline_rounded）
  static const IconData star = IconData(0xE90B, fontFamily: _fontFamily);
  /// 已收藏（替代 Icons.star_rounded（实心态））
  static const IconData starFilled = IconData(0xE90C, fontFamily: _fontFamily);
  /// 更多（横向）（替代 Icons.more_horiz）
  static const IconData moreHoriz = IconData(0xE90D, fontFamily: _fontFamily);
  /// 更多（纵向）（替代 Icons.more_vert）
  static const IconData moreVert = IconData(0xE90E, fontFamily: _fontFamily);
  /// 外部打开（替代 Icons.open_in_new / open_in_new_rounded）
  static const IconData openInNew = IconData(0xE90F, fontFamily: _fontFamily);

  // ── 导航方向 ──
  /// 向右展开（替代 Icons.chevron_right）
  static const IconData chevronRight = IconData(0xE910, fontFamily: _fontFamily);
  /// 向左返回（替代 Icons.chevron_left）
  static const IconData chevronLeft = IconData(0xE911, fontFamily: _fontFamily);
  /// 向下展开（替代 Icons.keyboard_arrow_down_rounded）
  static const IconData chevronDown = IconData(0xE912, fontFamily: _fontFamily);
  /// 向上收起（替代 Icons.keyboard_arrow_up_rounded）
  static const IconData chevronUp = IconData(0xE913, fontFamily: _fontFamily);
  /// 返回箭头（替代 Icons.arrow_back / arrow_back_rounded）
  static const IconData arrowBack = IconData(0xE914, fontFamily: _fontFamily);
  /// 前进箭头（替代 Icons.arrow_forward_rounded）
  static const IconData arrowForward = IconData(0xE915, fontFamily: _fontFamily);
  /// 向上/升级（替代 Icons.upgrade_rounded / arrow_upward）
  static const IconData arrowUp = IconData(0xE916, fontFamily: _fontFamily);
  /// 向下箭头（替代 Icons.arrow_downward_rounded）
  static const IconData arrowDown = IconData(0xE917, fontFamily: _fontFamily);

  // ── 替代第三方包 ──
  /// 模组（替代 LineIcons.puzzlePiece / extension_outlined）
  static const IconData mod = IconData(0xE918, fontFamily: _fontFamily);
  /// 侧边栏（替代 Symbols.dock_to_right）
  static const IconData dockRight = IconData(0xE919, fontFamily: _fontFamily);
  /// 代码包/核心（替代 Symbols.deployed_code）
  static const IconData deployedCode = IconData(0xE91A, fontFamily: _fontFamily);
  /// 取消框选（替代 Symbols.remove_selection_rounded）
  static const IconData removeSelection = IconData(0xE91B, fontFamily: _fontFamily);
  /// GitHub（重绘丝滑 Octocat 轮廓，替代 FontAwesome/LineIcons）
  static const IconData github = IconData(0xE91C, fontFamily: _fontFamily);
  /// Java 运行时（替代 LineIcons.java / coffee_outlined）
  static const IconData java = IconData(0xE91D, fontFamily: _fontFamily);
  /// JS 模组（替代 LineIcons.javascriptJsSquare）
  static const IconData javascript = IconData(0xE91E, fontFamily: _fontFamily);
  /// 说明文档（替代 LineIcons.readme）
  static const IconData readme = IconData(0xE91F, fontFamily: _fontFamily);

  // ── 云端与资源 ──
  /// 云存档（替代 Icons.cloud_outlined）
  static const IconData cloud = IconData(0xE920, fontFamily: _fontFamily);
  /// 云端上传（替代 Icons.cloud_upload_outlined）
  static const IconData cloudUpload = IconData(0xE921, fontFamily: _fontFamily);
  /// 云端下载（替代 Icons.cloud_download_outlined）
  static const IconData cloudDownload = IconData(0xE922, fontFamily: _fontFamily);
  /// 云端已同步（替代 Icons.cloud_done_outlined）
  static const IconData cloudDone = IconData(0xE923, fontFamily: _fontFamily);
  /// 云端离线（替代 Icons.cloud_off_outlined）
  static const IconData cloudOff = IconData(0xE924, fontFamily: _fontFamily);
  /// 文件夹（替代 Icons.folder_open / folder_outlined）
  static const IconData folder = IconData(0xE925, fontFamily: _fontFamily);
  /// 地图（替代 Icons.map_outlined）
  static const IconData map = IconData(0xE926, fontFamily: _fontFamily);
  /// 日志/文档（替代 Icons.article_outlined / description_outlined）
  static const IconData article = IconData(0xE927, fontFamily: _fontFamily);
  /// 图片（替代 Icons.image_outlined）
  static const IconData image = IconData(0xE928, fontFamily: _fontFamily);
  /// 收件箱（替代 Icons.inbox_outlined）
  static const IconData inbox = IconData(0xE929, fontFamily: _fontFamily);
  /// 极速启动（替代 Icons.rocket_launch_outlined）
  static const IconData rocket = IconData(0xE92A, fontFamily: _fontFamily);
  /// 置顶（替代 Icons.push_pin_outlined）
  static const IconData pin = IconData(0xE92B, fontFamily: _fontFamily);
  /// 链接/联机（替代 Icons.link_rounded）
  static const IconData link = IconData(0xE92C, fontFamily: _fontFamily);
  /// 断开链接（替代 Icons.link_off / link_off_rounded）
  static const IconData linkOff = IconData(0xE92D, fontFamily: _fontFamily);

  // ── 系统与状态 ──
  /// 设置（替代 Icons.settings_outlined）
  static const IconData settings = IconData(0xE92E, fontFamily: _fontFamily);
  /// 筛选/调参（替代 Icons.tune / tune_rounded）
  static const IconData tune = IconData(0xE92F, fontFamily: _fontFamily);
  /// 漏斗筛选（替代 Icons.filter_alt）
  static const IconData filter = IconData(0xE930, fontFamily: _fontFamily);
  /// 历史/恢复（替代 Icons.history_rounded / settings_backup_restore）
  static const IconData history = IconData(0xE931, fontFamily: _fontFamily);
  /// 终端/日志（替代 Icons.terminal）
  static const IconData terminal = IconData(0xE932, fontFamily: _fontFamily);
  /// 桌面设备（替代 Icons.computer_rounded）
  static const IconData computer = IconData(0xE933, fontFamily: _fontFamily);
  /// 账号/用户（替代 Icons.person）
  static const IconData person = IconData(0xE934, fontFamily: _fontFamily);
  /// 分享（替代 Icons.ios_share_rounded / share）
  static const IconData share = IconData(0xE935, fontFamily: _fontFamily);
  /// 提示/技巧（替代 Icons.lightbulb_outline）
  static const IconData lightbulb = IconData(0xE936, fontFamily: _fontFamily);
  /// 信息（替代 Icons.info_outline）
  static const IconData info = IconData(0xE937, fontFamily: _fontFamily);
  /// 错误（替代 Icons.error_outline）
  static const IconData error = IconData(0xE938, fontFamily: _fontFamily);
  /// 警告（替代 Icons.warning_amber_outlined / rounded）
  static const IconData warning = IconData(0xE939, fontFamily: _fontFamily);
  /// 成功/完成（替代 Icons.check_circle_outline）
  static const IconData checkCircle = IconData(0xE93A, fontFamily: _fontFamily);
  /// 禁用/阻止（替代 Icons.block / block_rounded）
  static const IconData block = IconData(0xE93B, fontFamily: _fontFamily);

  // ── Mindustry 与社区 ──
  /// Mindustry（Mindustry 工业核心描边图标）
  static const IconData mindustry = IconData(0xE93C, fontFamily: _fontFamily);
  /// 蓝图（蓝图页面与原理图专属图标）
  static const IconData blueprint = IconData(0xE93D, fontFamily: _fontFamily);
  /// 社区/群组（替代 Icons.group_outlined（社区资源））
  static const IconData community = IconData(0xE93E, fontFamily: _fontFamily);
  /// 百宝箱/工具（社区百宝箱与工具页入口图标）
  static const IconData toolbox = IconData(0xE93F, fontFamily: _fontFamily);
  /// 热门/热度（替代 Icons.local_fire_department_outlined（热度排序））
  static const IconData flame = IconData(0xE940, fontFamily: _fontFamily);
  /// 标签/分类（替代 Icons.sell_outlined）
  static const IconData tag = IconData(0xE941, fontFamily: _fontFamily);
  /// 版本分层（替代 Icons.layers_outlined）
  static const IconData layers = IconData(0xE942, fontFamily: _fontFamily);
  /// 存档/压缩包（存档备份与资源包图标）
  static const IconData archive = IconData(0xE943, fontFamily: _fontFamily);
  /// 局域网联机（替代 Icons.wifi_tethering_rounded）
  static const IconData lanLink = IconData(0xE944, fontFamily: _fontFamily);
  /// 内存/硬件（替代 Icons.memory_outlined（JVM 内存配置））
  static const IconData memoryChip = IconData(0xE945, fontFamily: _fontFamily);

  // ── 导航方向 ──
  /// 主页（替代 Icons.home_filled / home）
  static const IconData home = IconData(0xE946, fontFamily: _fontFamily);

  // ── 基础操作 ──
  /// 减少/移除（替代 Icons.remove）
  static const IconData remove = IconData(0xE947, fontFamily: _fontFamily);

  // ── 系统与状态 ──
  /// 通知（消息提醒与通知中心图标）
  static const IconData bell = IconData(0xE948, fontFamily: _fontFamily);
  /// 消息/邮件（替代 Icons.mark_email_unread_outlined）
  static const IconData mail = IconData(0xE949, fontFamily: _fontFamily);
  /// 登录（替代 Icons.login_rounded）
  static const IconData login = IconData(0xE94A, fontFamily: _fontFamily);
  /// 退出登录（登录图标对称配套）
  static const IconData logout = IconData(0xE94B, fontFamily: _fontFamily);
  /// 添加好友（替代 Icons.person_add_alt_1_outlined）
  static const IconData personAdd = IconData(0xE94C, fontFamily: _fontFamily);
  /// 个人中心（替代 Icons.account_circle_outlined）
  static const IconData accountCircle = IconData(0xE94D, fontFamily: _fontFamily);
  /// 清除筛选（替代 Icons.filter_alt_off_outlined）
  static const IconData filterOff = IconData(0xE94E, fontFamily: _fontFamily);
  /// 浅色主题（亮色/深色主题切换图标）
  static const IconData sun = IconData(0xE94F, fontFamily: _fontFamily);
  /// 深色主题（深色主题切换图标）
  static const IconData moon = IconData(0xE950, fontFamily: _fontFamily);
  /// 语言/网络（多语言与镜像节点图标）
  static const IconData globe = IconData(0xE951, fontFamily: _fontFamily);
  /// 安全/锁定（密钥加密与锁定状态图标）
  static const IconData lock = IconData(0xE952, fontFamily: _fontFamily);
  /// 主题配色（个性化主题色入口图标）
  static const IconData palette = IconData(0xE953, fontFamily: _fontFamily);

  // ── 扩展轮廓图标 ──
  /// 游戏手柄（替代 Icons.sports_esports / gamepad_outlined）
  static const IconData gamepad = IconData(0xE954, fontFamily: _fontFamily);
  /// 数据线/直连（替代 Icons.cable_rounded）
  static const IconData cable = IconData(0xE955, fontFamily: _fontFamily);
  /// 手机设备（替代 Icons.phone_android / smartphone）
  static const IconData smartphone = IconData(0xE956, fontFamily: _fontFamily);
  /// 水平切换（替代 Icons.swap_horiz_rounded）
  static const IconData swapHoriz = IconData(0xE957, fontFamily: _fontFamily);
  /// 垂直切换（替代 Icons.swap_vert_rounded）
  static const IconData swapVert = IconData(0xE958, fontFamily: _fontFamily);
  /// 粘贴（替代 Icons.paste / content_paste）
  static const IconData paste = IconData(0xE959, fontFamily: _fontFamily);
  /// 移动文件夹（替代 Icons.drive_file_move_outlined）
  static const IconData folderMove = IconData(0xE95A, fontFamily: _fontFamily);
  /// 全选（替代 Icons.select_all_rounded）
  static const IconData selectAll = IconData(0xE95B, fontFamily: _fontFamily);
  /// 双左箭头/首页（替代 Icons.keyboard_double_arrow_left）
  static const IconData chevronsLeft = IconData(0xE95C, fontFamily: _fontFamily);
  /// 双右箭头/末页（替代 Icons.keyboard_double_arrow_right）
  static const IconData chevronsRight = IconData(0xE95D, fontFamily: _fontFamily);
  /// 清单/任务列表（替代 Icons.checklist_rounded）
  static const IconData checklist = IconData(0xE95E, fontFamily: _fontFamily);
  /// 网格视图（替代 Icons.grid_view_rounded / apps）
  static const IconData gridView = IconData(0xE95F, fontFamily: _fontFamily);
  /// 打开文件（替代 Icons.file_open_outlined / source_outlined）
  static const IconData fileOpen = IconData(0xE960, fontFamily: _fontFamily);
  /// 系统更新（替代 Icons.system_update_alt_rounded）
  static const IconData systemUpdate = IconData(0xE961, fontFamily: _fontFamily);
  /// 已选复选框（替代 Icons.check_box_outlined）
  static const IconData checkboxChecked = IconData(0xE962, fontFamily: _fontFamily);
  /// 未选复选框（替代 Icons.check_box_outline_blank）
  static const IconData checkboxEmpty = IconData(0xE963, fontFamily: _fontFamily);
  /// 时间/定时（替代 Icons.schedule_rounded）
  static const IconData clock = IconData(0xE964, fontFamily: _fontFamily);
  /// 离线下载（替代 Icons.download_for_offline_outlined）
  static const IconData downloadCircle = IconData(0xE965, fontFamily: _fontFamily);
  /// 复制文件夹（替代 Icons.folder_copy_outlined）
  static const IconData folderCopy = IconData(0xE966, fontFamily: _fontFamily);
  /// 新建文件夹（替代 Icons.create_new_folder_outlined）
  static const IconData folderAdd = IconData(0xE967, fontFamily: _fontFamily);
  /// 排序（替代 Icons.sort_rounded）
  static const IconData sort = IconData(0xE968, fontFamily: _fontFamily);
  /// 无搜索结果（替代 Icons.search_off_rounded）
  static const IconData searchOff = IconData(0xE969, fontFamily: _fontFamily);
  /// 探索（替代 Icons.explore_outlined）
  static const IconData explore = IconData(0xE96A, fontFamily: _fontFamily);
  /// 闪电/加速（替代 Icons.bolt_rounded）
  static const IconData bolt = IconData(0xE96B, fontFamily: _fontFamily);
  /// 云同步（替代 Icons.cloud_sync_outlined）
  static const IconData cloudSync = IconData(0xE96C, fontFamily: _fontFamily);
  /// 自定义面板（替代 Icons.dashboard_customize_outlined）
  static const IconData dashboardCustomize = IconData(0xE96D, fontFamily: _fontFamily);
  /// 保存（替代 Icons.save_outlined）
  static const IconData save = IconData(0xE96E, fontFamily: _fontFamily);
  /// 密钥（替代 Icons.key_rounded / vpn_key_outlined）
  static const IconData key = IconData(0xE96F, fontFamily: _fontFamily);
  /// 帮助（替代 Icons.help_outline_rounded）
  static const IconData helpCircle = IconData(0xE970, fontFamily: _fontFamily);
  /// 显示（替代 Icons.visibility）
  static const IconData eye = IconData(0xE971, fontFamily: _fontFamily);
  /// 隐藏（替代 Icons.visibility_off）
  static const IconData eyeOff = IconData(0xE972, fontFamily: _fontFamily);
  /// 图片损坏（替代 Icons.broken_image_outlined）
  static const IconData brokenImage = IconData(0xE973, fontFamily: _fontFamily);
  /// 分支（替代 Icons.call_split_rounded）
  static const IconData branch = IconData(0xE974, fontFamily: _fontFamily);
  /// 发送（替代 Icons.send）
  static const IconData send = IconData(0xE975, fontFamily: _fontFamily);
  /// 房间/进入离开（替代 Icons.meeting_room_outlined）
  static const IconData doorOpen = IconData(0xE976, fontFamily: _fontFamily);
  /// 实验功能（替代 Icons.science_outlined）
  static const IconData science = IconData(0xE977, fontFamily: _fontFamily);
  /// 服务器/节点（替代 Icons.dns_outlined）
  static const IconData server = IconData(0xE978, fontFamily: _fontFamily);
  /// 安全/盾牌（替代 Icons.shield_outlined）
  static const IconData shield = IconData(0xE979, fontFamily: _fontFamily);
  /// 停止圆框（替代 Icons.stop_circle_outlined）
  static const IconData stopCircle = IconData(0xE97A, fontFamily: _fontFamily);
  /// 暂停圆框（替代 Icons.pause_circle_outline_rounded）
  static const IconData pauseCircle = IconData(0xE97B, fontFamily: _fontFamily);
  /// 播放圆框（替代 Icons.play_circle_outline_rounded）
  static const IconData playCircle = IconData(0xE97C, fontFamily: _fontFamily);
  /// 离线/无网络（替代 Icons.wifi_off_rounded）
  static const IconData wifiOff = IconData(0xE97D, fontFamily: _fontFamily);
  /// 闪烁/特效（替代 Icons.auto_awesome）
  static const IconData sparkles = IconData(0xE97E, fontFamily: _fontFamily);
  /// 单选已选（替代 Icons.radio_button_checked_rounded）
  static const IconData radioChecked = IconData(0xE97F, fontFamily: _fontFamily);
  /// 单选未选（替代 Icons.radio_button_off_rounded）
  static const IconData radioEmpty = IconData(0xE980, fontFamily: _fontFamily);

  // ── 实心填充变体（激活态 / 置顶态 / 状态徽标） ──
  /// 主页（实心态）
  static const IconData homeFilled = IconData(0xE981, fontFamily: _fontFamily);
  /// 联机/全球（实心态）
  static const IconData globeFilled = IconData(0xE982, fontFamily: _fontFamily);
  /// 代码包/3D核心（实心态）
  static const IconData deployedCodeFilled = IconData(0xE983, fontFamily: _fontFamily);
  /// 热门/社区资源（实心态）
  static const IconData flameFilled = IconData(0xE984, fontFamily: _fontFamily);
  /// 设置（实心态）
  static const IconData settingsFilled = IconData(0xE985, fontFamily: _fontFamily);
  /// 社区/群组（实心态）
  static const IconData communityFilled = IconData(0xE986, fontFamily: _fontFamily);
  /// 百宝箱/工具（实心态）
  static const IconData toolboxFilled = IconData(0xE987, fontFamily: _fontFamily);
  /// 模组（实心态）
  static const IconData modFilled = IconData(0xE988, fontFamily: _fontFamily);
  /// 已置顶（实心态）
  static const IconData pinFilled = IconData(0xE989, fontFamily: _fontFamily);
  /// 已锁定（实心态）
  static const IconData lockFilled = IconData(0xE98A, fontFamily: _fontFamily);
  /// 通知激活（实心态）
  static const IconData bellFilled = IconData(0xE98B, fontFamily: _fontFamily);
  /// 云端已连接（实心态）
  static const IconData cloudFilled = IconData(0xE98C, fontFamily: _fontFamily);
  /// 文件夹（实心态）
  static const IconData folderFilled = IconData(0xE98D, fontFamily: _fontFamily);
  /// 闪电/加速（实心态）
  static const IconData boltFilled = IconData(0xE98E, fontFamily: _fontFamily);
  /// 信息提示（实心态）
  static const IconData infoFilled = IconData(0xE98F, fontFamily: _fontFamily);
  /// 警告提示（实心态）
  static const IconData warningFilled = IconData(0xE990, fontFamily: _fontFamily);
  /// 错误提示（实心态）
  static const IconData errorFilled = IconData(0xE991, fontFamily: _fontFamily);
  /// 成功/完成（实心态）
  static const IconData checkCircleFilled = IconData(0xE992, fontFamily: _fontFamily);
  /// 安全/盾牌（实心态）
  static const IconData shieldFilled = IconData(0xE993, fontFamily: _fontFamily);
  /// 启动/播放（实心态）
  static const IconData playFilled = IconData(0xE994, fontFamily: _fontFamily);
  /// 停止（实心态）
  static const IconData stopCircleFilled = IconData(0xE995, fontFamily: _fontFamily);
  /// 暂停（实心态）
  static const IconData pauseCircleFilled = IconData(0xE996, fontFamily: _fontFamily);
  /// 已选复选框（实心态）
  static const IconData checkboxCheckedFilled = IconData(0xE997, fontFamily: _fontFamily);
  /// JSON 模组（圆角花括号）
  static const IconData json = IconData(0xE998, fontFamily: _fontFamily);
  /// 底部悬浮岛布局
  static const IconData dockIsland = IconData(0xE999, fontFamily: _fontFamily);
  /// 右下启动舱布局
  static const IconData dockCornerPod = IconData(0xE99A, fontFamily: _fontFamily);
  /// 版本适配范围（起止区间）
  static const IconData versionRange = IconData(0xE99B, fontFamily: _fontFamily);
  /// Copper Loader 加载器（六边形加载芯）
  static const IconData copperLoader = IconData(0xE99C, fontFamily: _fontFamily);
}
