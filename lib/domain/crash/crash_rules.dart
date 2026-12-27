import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/domain/crash/crash_evidence.dart';

/// 命中时返回命中的那一行，没命中返回空
typedef CrashRuleMatcher = String? Function(CrashEvidence evidence);

/// 一条崩溃规则
///
/// 规则只描述「怎么认」与「怎么解释」，不动磁盘、不改配置
class CrashRule {
  const CrashRule({
    required this.id,
    required this.title,
    required this.severity,
    required this.fatal,
    required this.weight,
    required this.reason,
    required this.suggestions,
    required this.matcher,
    this.action = CrashAction.none,
  });

  /// 稳定的错误码
  final String id;

  /// 短语，给通知标题用
  final String title;

  /// 展示级别
  final CrashSeverity severity;

  /// 这条规则命中的情况是不是「游戏真的崩了」
  final bool fatal;

  /// 基础分，多信号投票时按分排序
  final int weight;

  /// 人话原因
  final String reason;

  /// 用户能做的事
  final List<String> suggestions;

  /// 匹配函数，返回命中行
  final CrashRuleMatcher matcher;

  /// 建议的一键动作
  final CrashAction action;

  /// 是否命中
  bool matches(CrashEvidence evidence) => matcher(evidence) != null;
}

/// 全部规则；顺序只影响同分时的先后
///
/// 致命规则在前，非致命只在没有致命命中时才用得上
const List<CrashRule> kCrashRules = [
  CrashRule(
    id: 'JAVA_MISSING',
    title: '没有可用的 Java',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 100,
    reason: '没找到能用的 Java，游戏进程根本没起来',
    suggestions: [
      '到「设置 - 启动」选一个 Java，或者直接下载一档',
      '确认 Java 安装目录没有被移动或删除',
      '走加载器时要完整 JDK，裁剪过的 JRE 带不动',
    ],
    matcher: _matchJavaMissing,
    action: CrashAction.pickJava,
  ),
  CrashRule(
    id: 'JVM_START_FAILED',
    title: 'JVM 参数起不来',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 100,
    reason: 'Java 进程没起来，参数本身不被接受，或者要的内存超过机器能给的上限',
    suggestions: [
      '版本设置里把 JVM 参数恢复默认再启动',
      '内存别超过机器实际可用，自动内存先关掉试一次',
      '确认选的 Java 与游戏版本匹配',
    ],
    matcher: _matchJvmStartFailed,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'OUT_OF_MEMORY',
    title: '堆内存不足',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 100,
    reason: '游戏把分配到的堆用完了，这一条跟存档和模组无关',
    suggestions: [
      '把本版本内存调高一档，整合包常用 4 GB 起',
      '关掉几个大模组，或者少装一点内容包',
      '游戏运行时别再开别的 JVM',
    ],
    matcher: _matchOutOfMemory,
    action: CrashAction.raiseMemory,
  ),
  CrashRule(
    id: 'LOADER_UNAVAILABLE',
    title: '模组加载器不可用',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 100,
    reason: '这个版本启用了 Copper 加载器，但加载器文件缺失、损坏或入口类读不出来',
    suggestions: [
      '到版本设置里重新下载或切换一个 Copper 加载器版本',
      '暂时关闭加载器，确认原版能先正常启动',
      '检查杀软有没有把加载器 jar 删掉或隔离',
    ],
    matcher: _matchLoaderUnavailable,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'GAME_JAR_CORRUPT',
    title: '游戏本体文件损坏或读不到',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 98,
    reason: '游戏 jar 文件不完整、损坏或路径已失效，JVM 读不出入口类',
    suggestions: [
      '在版本管理里重新下载该版本的游戏本体',
      '本地导入的版本确认原 jar 文件没有被移动、删掉或下了一半',
      '磁盘空间不足或网络中断常导致 jar 截断，重下前先留足空间',
    ],
    matcher: _matchGameJarCorrupt,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'BRIDGE_MOD_ANDROID_VM_CONFLICT',
    title: '模组与 Android 桥运行环境冲突',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 96,
    reason:
        '该模组（或其内置的 UniverseCore 等库）检测到 Android 环境后走了 ART 虚拟机反射分支，'
        '但 Android 桥实际运行在标准 OpenJDK JVM 上，缺少 ART 专有字段或类（例如 Field.accessFlags），'
        '因此手机原版正常而走桥必崩',
    suggestions: [
      '暂时关闭冲突模组，或改用手机原版 Mindustry 游玩该模组',
      '查看模组是否有更新版本或桌面版构建（不走 Android 反射分支的版本）',
      '把 crashes 里这份报告反馈给桥或模组作者，说明是桥下标准 JVM 缺少 ART 字段导致',
    ],
    matcher: _matchBridgeAndroidVmConflict,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'WRAPPER_ABI_INCOMPATIBLE',
    title: 'APK 架构与当前设备不兼容',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 94,
    reason: '目标 APK 不包含当前设备的 CPU ABI 原生库（例如纯 32 位旧包跑在纯 64 位设备上），ART 无法加载游戏 .so',
    suggestions: [
      '更换包含 arm64-v8a / 对应设备架构的 APK 版本',
      '或者改用桌面版 .jar 通过 Android 桥运行该版本',
      '查看数据目录下的 wrapper_log.txt 核对 APK 原生库搜索路径',
    ],
    matcher: _matchWrapperAbiIncompatible,
    action: CrashAction.openGameLog,
  ),
  CrashRule(
    id: 'MOD_GAME_VERSION_MISMATCH',
    title: '模组与游戏版本不匹配',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 95,
    reason: '被点名的模组是按别的游戏版本编的，加载时找不到对应的类或方法',
    suggestions: ['先关掉被点名的模组，确认能进游戏', '换成与当前游戏版本匹配的模组版本', '不确定是哪几个就全关，再逐个打开试'],
    matcher: _matchModVersionMismatch,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'MIXIN_FAILED',
    title: '模组注入失败（Mixin）',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 95,
    reason: '加载器改游戏字节码时出错，通常是模组与加载器或游戏版本对不上',
    suggestions: ['关掉最近装的模组再启动', '把模组更新到与加载器兼容的版本', '重装或回退 Copper 加载器'],
    matcher: _matchMixinFailed,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'JAVA_MODULE_ACCESS_DENIED',
    title: '高版本 Java 模块访问受限',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 95,
    reason: '模组或依赖库反射访问了 JDK 内部类，但当前高版本 Java 默认封禁了跨模块反射',
    suggestions: [
      '在版本设置里换用 Java 17 试一次，兼容老模组更稳',
      '若必须在高版本 Java 下运行，按报错模块补充 --add-opens JVM 参数',
      '也可以先关掉触发反射报错的模组确认能否正常进游戏',
    ],
    matcher: _matchJavaModuleAccessDenied,
    action: CrashAction.pickJava,
  ),
  CrashRule(
    id: 'MOD_DEPENDENCY_MISSING',
    title: '模组前置缺失或存在依赖冲突',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 92,
    reason: '有模组缺少必需的前置模组，或者两个模组重名 / 循环依赖导致加载中止',
    suggestions: [
      '按日志提示补装缺失的前置模组，并确认已启用',
      '检查模组列表里有没有重复安装同一模组的不同版本',
      '先关掉报错的模组，确认游戏能正常进主界面',
    ],
    matcher: _matchModDependencyMissing,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'GPU_TEXTURE_ATLAS_OVERFLOW',
    title: '显存不足或贴图图集超限',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 90,
    reason: '模组贴图过多或单张尺寸太大，超出了显卡最大纹理尺寸或可用显存上限',
    suggestions: [
      '关掉几个大型内容模组或高清贴图包再启动',
      '到版本设置里切到独显启动，集显的纹理上限与显存更容易顶满',
      '更新显卡驱动，或在游戏内适当调低画质与材质选项',
    ],
    matcher: _matchGpuTextureOverflow,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'JAVA_VERSION_MISMATCH',
    title: 'Java 版本不匹配',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 90,
    reason: '这次用的 Java 满足不了游戏或加载器的要求',
    suggestions: [
      '换游戏版本推荐的那档 Java，v146 起用 17，新版可以用 23',
      'Steam 版走加载器时要换完整 JDK，Steam 自带 JRE 只有 java.base',
      '改完到版本设置里点一次保存再启动',
    ],
    matcher: _matchJavaVersionMismatch,
    action: CrashAction.pickJava,
  ),
  CrashRule(
    id: 'MOD_PARSE_ERROR',
    title: '模组配置或内容格式有误',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 88,
    reason: '解析模组的 mod.hjson / JSON 内容定义时报错，通常是语法错误或字段与当前版本不兼容',
    suggestions: [
      '先关掉报错的模组，确认游戏本体能进',
      '更新该模组到最新版，或换回与当前游戏版本对应的发布包',
      '自制模组请按日志里的行号检查 HJSON / JSON 语法与字段名',
    ],
    matcher: _matchModParseError,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'MOD_PACKAGE_CORRUPT',
    title: '模组压缩包损坏',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 87,
    reason: '读取 mods 目录里的模组压缩包失败，文件可能下载中断或不是有效的 zip / jar',
    suggestions: [
      '删除最近下载或大小为 0 的模组文件，重新下载一次',
      '确认没有把网页文件或非模组压缩包误放进 mods 目录',
      '先全部停用再逐个启用，定位坏掉的那个模组包',
    ],
    matcher: _matchModPackageCorrupt,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'STACK_OVERFLOW',
    title: '程序调用栈溢出（死循环递归）',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 86,
    reason: '代码陷入无限递归导致调用栈耗尽，最常见于模组逻辑冲突或自环回调',
    suggestions: [
      '先关掉最近启用或被点名的模组再试',
      '如果是在进入特定存档时触发，尝试新建地图确认是否存档内方块状态异常',
      '把 crashes 里的完整堆栈报告发给对应模组作者排查',
    ],
    matcher: _matchStackOverflow,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'MOD_RUNTIME_ERROR',
    title: '模组自身出错',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 85,
    reason: '模组代码在运行时抛了异常，游戏跟着退出',
    suggestions: ['关掉出错的模组再启动', '把 crashes 里这份报告发给模组作者', '联机时让同房间所有人用同一套模组'],
    matcher: _matchModRuntimeError,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'ARC_NATIVE_MISSING',
    title: 'arc 原生库缺失或不匹配',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 85,
    reason: '这次用的 arc 原生库跟游戏版本或设备 ABI 对不上',
    suggestions: [
      '重装桥运行环境，让原生库按 ABI 重下',
      '换回与该游戏版本匹配的桥版本',
      '清掉桥载荷里的 arc 目录后重下一次',
    ],
    matcher: _matchArcNativeMissing,
    action: CrashAction.reinstallBridge,
  ),
  CrashRule(
    id: 'DATA_DIR_NOT_WRITABLE',
    title: '数据目录写不进去',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 85,
    reason: '版本自己的数据目录不可写，游戏写不出启动哨兵或设置',
    suggestions: ['把版本数据目录改到可写的位置', '确认盘还有空间，杀软没有拦这一下', '关掉隔离，用默认数据目录试一次'],
    matcher: _matchDataDirNotWritable,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'STEAM_API_FAILED',
    title: 'Steam 客户端未就绪',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 84,
    reason: 'Steam 版 Mindustry 初始化 Steamworks 失败，通常是因为 Steam 未启动或未登录',
    suggestions: [
      '先启动并登录 Steam 客户端，再从启动器启动 Steam 版',
      '确认启动器与 Steam 权限级别一致（不要只给其中一边开管理员）',
      '在 Steam 库里对 Mindustry 执行一次「验证游戏文件完整性」',
    ],
    matcher: _matchSteamApiFailed,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'WRAPPER_RUNTIME_FAILED',
    title: 'Android Wrapper 运行缓存或启动失败',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 84,
    reason: 'android-wrapper 准备运行缓存或拉起 APK Activity 失败，可能是 wrapper.jar 缺失、APK 损坏或缓存异常',
    suggestions: [
      '查看数据目录下的 wrapper_log.txt 定位具体报错',
      '确认 APK 文件完整且可正常安装，必要时重新导入',
      '删掉该实例后重建，或检查内部存储空间是否充足',
    ],
    matcher: _matchWrapperRuntimeFailed,
    action: CrashAction.openGameLog,
  ),
  CrashRule(
    id: 'AUDIO_INIT_FAILED',
    title: '音频设备初始化失败',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 82,
    reason: '游戏初始化 OpenAL / 音频后端时出错，常见于无可用音频输出设备或驱动异常',
    suggestions: [
      '确认系统有可用的扬声器 / 耳机输出设备，拔插蓝牙耳机后重试',
      '更新声卡驱动，或关掉独占音频设备的录屏 / 语音软件',
      '仍起不来可在版本设置排查音频相关参数或查看完整运行日志',
    ],
    matcher: _matchAudioInitFailed,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'BRIDGE_RUNTIME_FAILED',
    title: 'Android 桥运行环境起不来',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 80,
    reason: '桥的 JRE、ABI 或 so 加载失败，游戏进程没起来',
    suggestions: ['重装桥运行环境', '确认设备 ABI 与桥载荷一致', '换回匹配的桥版本'],
    matcher: _matchBridgeRuntime,
    action: CrashAction.reinstallBridge,
  ),
  CrashRule(
    id: 'CONTENT_INIT_FAILED',
    title: '游戏内容初始化失败',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 80,
    reason: '内容初始化阶段抛了异常，常见于模组内容不合法或版本资源不完整',
    suggestions: ['逐个关模组排查，先关最近装的', '确认游戏本体下载完整，必要时重装', '把 crashes 里的报告发给模组作者'],
    matcher: _matchContentInitFailed,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'SAVE_OR_MAP_INCOMPATIBLE',
    title: '存档或地图版本不兼容',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 78,
    reason: '该存档或地图来自更高版本游戏，或依赖当前未启用的模组内容，读档阶段中止',
    suggestions: [
      '用生成这份存档的游戏版本或更高版本再打开',
      '补齐并启用原存档用到的模组列表',
      '如只是单个区块 / 地图损坏，可从云存档历史恢复更早一份快照',
    ],
    matcher: _matchSaveOrMapIncompatible,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'NATIVE_JVM_CRASH',
    title: '底层原生代码崩溃（JVM / 驱动异常）',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 76,
    reason: 'JVM 在原生层触发了段错误或访问冲突，多见于显卡驱动、LWJGL / JNI 原生库或 Java 运行时缺陷',
    suggestions: [
      '更新显卡驱动，笔记本可在版本设置里切换独显 / 核显测试',
      '换一档稳定版 Java（如推荐的 Java 17 / 21）再试一次',
      '查看数据目录或游戏目录下的 hs_err_pid*.log 里的 Problematic frame 定位具体驱动或 dll',
    ],
    matcher: _matchNativeJvmCrash,
    action: CrashAction.openCrashFolder,
  ),
  CrashRule(
    id: 'SETTINGS_OR_SAVE_CORRUPT',
    title: '设置或存档损坏',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 75,
    reason: 'settings.bin 或存档读不出来，游戏在加载阶段就退了',
    suggestions: [
      '从 settings.bin.copper-backup 或 settings_backup.bin 恢复设置',
      '从云存档历史恢复一份能进的存档',
      '把重复的 -cloud- 副本挪走再试',
    ],
    matcher: _matchSettingsCorrupt,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'MOD_ASSET_MISSING',
    title: '模组资源文件缺失',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 72,
    reason: '被点名的模组缺了贴图、音效或语言文件，读文件直接失败',
    suggestions: ['重装或更新被点名的模组', '确认模组包下载完整，别用被裁剪过的包', '换成与该游戏版本匹配的模组版本'],
    matcher: _matchModAssetMissing,
    action: CrashAction.disableMod,
  ),
  CrashRule(
    id: 'PROCESS_KILLED_OOM',
    title: '游戏进程被系统强制结束（疑似内存不足）',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 70,
    reason: '系统向游戏进程发送了 SIGKILL（常见于 Android 低内存回收或整机内存耗尽），JVM 来不及写出崩溃报告',
    suggestions: [
      '适当调低游戏堆内存上限，避免把设备物理内存吃光被系统强杀',
      '先清理后台占内存的应用，或减少大型模组数量',
      '在手机系统设置里给启动器放开省电与后台限制',
    ],
    matcher: _matchProcessKilledOom,
    action: CrashAction.raiseMemory,
  ),
  CrashRule(
    id: 'GL_DRIVER',
    title: '显卡 / OpenGL 初始化失败',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 60,
    reason: '游戏建不起 OpenGL 上下文，进程在开窗口阶段就退了',
    suggestions: ['更新显卡驱动', '到版本设置里改用独显启动', '远程桌面或虚拟显卡环境下先本地启动一次'],
    matcher: _matchGlDriver,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'LOADER_RUNTIME_FAILED',
    title: 'Copper 模组加载器启动失败',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 55,
    reason: 'Copper 模组加载器在初始化游戏或加载模组阶段抛出了未捕获异常并中止启动',
    suggestions: [
      '查看运行日志里的异常堆栈，先关掉报错的 Copper 模组再试',
      '到版本设置里更新或切换 Copper 模组加载器版本',
      '暂时关闭 Copper 模组加载器，确认原版能先正常启动',
    ],
    matcher: _matchLoaderRuntimeFailed,
    action: CrashAction.openVersionSettings,
  ),
  CrashRule(
    id: 'PORT_IN_USE',
    title: '联机端口被占用',
    severity: CrashSeverity.info,
    fatal: false,
    weight: 40,
    reason: '6567 被上一局游戏或别的程序占着，只影响联机不影响单机',
    suggestions: ['关掉还在跑的游戏再开联机', '只开一种联机，官方联机或 LanLink 二选一', '等几秒再试'],
    matcher: _matchPortInUse,
  ),
  CrashRule(
    id: 'NON_FATAL_NETWORK',
    title: '社区服务器列表没取到',
    severity: CrashSeverity.info,
    fatal: false,
    weight: 20,
    reason: '拉社区服务器列表失败，纯网络问题，跟游戏能不能玩无关',
    suggestions: ['换个网络或挂代理再试'],
    matcher: _matchCommunityServers,
  ),
  CrashRule(
    id: 'NON_FATAL_GL_FALLBACK',
    title: '显卡走了降级路径',
    severity: CrashSeverity.info,
    fatal: false,
    weight: 20,
    reason: '游戏用自己的降级方式跑，GL2 / ANGLE / 着色器告警都不算崩溃',
    suggestions: ['更新显卡驱动', '版本设置里改用独显启动'],
    matcher: _matchGlFallback,
  ),
  CrashRule(
    id: 'NON_FATAL_SAVE_DUPLICATE',
    title: '同一区块有两份存档',
    severity: CrashSeverity.info,
    fatal: false,
    weight: 20,
    reason: '游戏自己会挑一份用，这条只是提示',
    suggestions: ['把 -cloud- 副本挪走'],
    matcher: _matchDuplicateSaves,
  ),
  CrashRule(
    id: 'NON_FATAL_MOD_NOISE',
    title: '模组提示，不是崩溃',
    severity: CrashSeverity.info,
    fatal: false,
    weight: 20,
    reason: '模组元数据多余字段、缺音效、联机模组不一致，都不影响单机',
    suggestions: ['按提示补齐资源或更新模组'],
    matcher: _matchModNoise,
  ),
  CrashRule(
    id: 'MOD_ATTRIBUTED_CRASH',
    title: '模组让游戏崩了',
    severity: CrashSeverity.fatal,
    fatal: true,
    weight: 15,
    reason: '报告把崩溃归到模组身上，但异常类型没归进已知几类',
    suggestions: ['关掉被点名的模组再启动', '把 crashes 里这份报告发给模组作者', '还能复现就逐个关模组排查'],
    matcher: _matchModAttributedCrash,
    action: CrashAction.disableMod,
  ),
];

/// 从崩溃报告里取出被点名的模组名；取不到返回空
String? namedModIn(String text) {
  for (final pattern in _namedModPatterns) {
    final name = pattern.firstMatch(text)?.group(1);
    if (name == null) continue;
    final plain = _stripColorTags(name);
    if (plain.isNotEmpty) return plain;
  }
  return null;
}

final _namedModPatterns = [
  RegExp(r"The mod '([^']+)' \("),
  RegExp(r'Likely Cause: (.+?) \('),
  RegExp(r"Error loading mod '([^']+)'"),
  RegExp(r'Error loading mod ([\w-]+)'),
  RegExp(r"Failed to load mod '([^']+)'"),
  RegExp(r"Mod '([^']+)' \("),
  RegExp(r'failed to (?:bootstrap|load|init) mod:\s*([\w.-]+)', caseSensitive: false),
  RegExp(r'found duplicated mod:\s*([\w.-]+)', caseSensitive: false),
  RegExp(r'(?:game|loader) version is rejected by\s+([\w.-]+)\s*:', caseSensitive: false),
  RegExp(r'(?:failed to find dependency for|dependency is not supported by|mod is conflict with)\s+([\w.-]+)\s*:', caseSensitive: false),
  RegExp(r'missing dependency [\w.-]+ for mod\s+([\w.-]+)', caseSensitive: false),
  RegExp(r'failed to (?:find|read) mixin config (?:in copper assets of |in )?mod\s+([\w.-]+)\s*:', caseSensitive: false),
];

/// 模组名里可能带 `[accent]` 这类颜色标记，展示前去掉
String _stripColorTags(String raw) => raw.replaceAll(RegExp(r'\[[^\]]*\]'), '');

final _javaMissingPatterns = [
  RegExp(r'未找到可用 Java'),
  RegExp(r'未检测到 Java 环境'),
  RegExp(r'Cannot run program "java"'),
];

final _outOfMemoryPatterns = [
  RegExp(r'OutOfMemoryError: Java heap space'),
  RegExp(r'GC overhead limit exceeded'),
  RegExp(
    r'OutOfMemoryError: (Metaspace|Direct buffer memory|Compressed class space|Requested array size exceeds VM limit)',
  ),
  RegExp(r'unable to create native thread', caseSensitive: false),
  RegExp(r'OutOfMemoryError'),
];

final _loaderUnavailablePatterns = [
  RegExp(r'NoClassDefFoundError:\s*copper/'),
  RegExp(r'ClassNotFoundException:\s*copper\.'),
  RegExp(r'Could not find or load main class copper\.'),
  RegExp(r'Failed to load Copper loader', caseSensitive: false),
  RegExp(r'no --bridge-class-path was passed'),
  RegExp(r'--bridge-class-path is empty'),
  RegExp(r'failed to read loader version'),
  RegExp(r'core mod is not found'),
  RegExp(
    r'(?:Invalid or corrupt jarfile|Unable to access jarfile).*copper.*loader',
    caseSensitive: false,
  ),
];

final _gameJarCorruptPatterns = [
  RegExp(r'Error: Invalid or corrupt jarfile'),
  RegExp(r'Error: Unable to access jarfile'),
  RegExp(r'ClassNotFoundException:\s*mindustry\.desktop\.DesktopLauncher'),
  RegExp(r'NoClassDefFoundError:\s*mindustry/desktop/DesktopLauncher'),
  RegExp(r'Could not find or load main class mindustry\.'),
  RegExp(r'failed to read version\.properties from'),
  RegExp(r'failed to parse version\.properties'),
];

final _javaModuleAccessDeniedPatterns = [
  RegExp(r'InaccessibleObjectException'),
  RegExp(
    r'Unable to make .* accessible: module [\w.]+ does not "opens',
  ),
  RegExp(
    r'IllegalAccessException: class .* because module [\w.]+ does not export',
  ),
];

final _modDependencyMissingPatterns = [
  RegExp(r'Missing dependency', caseSensitive: false),
  RegExp(r'Circular dependency', caseSensitive: false),
  RegExp(r'Two mods have the same name', caseSensitive: false),
  RegExp(r'Duplicate mod', caseSensitive: false),
  RegExp(r'found duplicated mod:', caseSensitive: false),
  RegExp(r'failed to find dependency for ', caseSensitive: false),
  RegExp(r'dependency is not supported by ', caseSensitive: false),
  RegExp(r'mod is conflict with ', caseSensitive: false),
  RegExp(r'Mod .* requires .* version', caseSensitive: false),
];

final _gpuTextureOverflowPatterns = [
  RegExp(r'GL_OUT_OF_MEMORY'),
  RegExp(r"Image can't be packed with the max size"),
  RegExp(r'PixmapPacker\$PixmapPackerRuntimeException'),
  RegExp(
    r'TextureAtlas.*(?:out of memory|max size|pack)',
    caseSensitive: false,
  ),
];

/// 只看符号级报错：崩溃报告头里的「has caused」几乎每份都有，
/// 拿它判版本不匹配会把模组运行时异常也误判进来
final _modVersionMismatchPatterns = [
  RegExp(r'mindustry\.net\.Net\.registerPacket'),
  RegExp(r"NoSuchMethodError: '.*(?:mindustry|arc)\."),
  RegExp(r'NoSuchFieldError: Class '),
  RegExp(r'NoClassDefFoundError: mindustry/'),
  RegExp(r'NoSuchMethodException: (?:mindustry|arc)\.'),
  RegExp(r'(?:AbstractMethodError|IncompatibleClassChangeError): .*(?:mindustry|arc)\.'),
  RegExp(r'VerifyError: .*(?:mindustry|arc)/'),
  RegExp(r'Error loading mod [\w-]+'),
  RegExp(r'game version is rejected by ', caseSensitive: false),
  RegExp(r'loader version is rejected by ', caseSensitive: false),
];

/// 游戏把不兼容的模组禁掉而不是崩掉时不再算崩溃
final _disabledModPatterns = [RegExp(r'has been disabled due to')];

final _mixinPatterns = [
  RegExp(r'MixinTransformerError'),
  RegExp(r'Mixin apply failed'),
  RegExp(r'InvalidInjectionException'),
  RegExp(r'ClassMetadataNotFoundException'),
  RegExp(r'MixinTargetContext'),
  RegExp(r'failed to (?:find|read) mixin config', caseSensitive: false),
  RegExp(r'failed to define (?:extension )?class in container'),
];

final _javaVersionMismatchPatterns = [
  RegExp(r'UnsupportedClassVersionError'),
  RegExp(r'Unsupported JNI version'),
  RegExp(r'Unsupported major\.minor version \d+\.\d+'),
  RegExp(r'class file version \d+\.\d+'),
];

/// JVM 自己没起来时的固定报错；游戏进程还没到，规则只看日志尾部
final _jvmStartPatterns = [
  RegExp(r'Error occurred during initialization of VM'),
  RegExp(r'Invalid maximum heap size'),
  RegExp(r'Too small maximum heap'),
  RegExp(r'Could not reserve enough space for object heap'),
  RegExp(r'Unrecognized VM option'),
  RegExp(r'Error: Could not create the Java Virtual Machine'),
];

final _modParsePatterns = [
  RegExp(r'Error parsing mod\.(?:h)?json', caseSensitive: false),
  RegExp(r'Invalid mod\.(?:h)?json', caseSensitive: false),
  RegExp(r'HjsonParseException'),
  RegExp(r'SerializationException:.*mod\.(?:h)?json', caseSensitive: false),
];

final _modPackageCorruptPatterns = [
  RegExp(
    r'(?:mods[/\\]|ZipFi).*(?:ZipException|zip END header not found|error in opening zip file|invalid LOC header)',
    caseSensitive: false,
  ),
  RegExp(
    r'(?:ZipException|zip END header not found|error in opening zip file|invalid LOC header).*(?:mods[/\\]|\.zip\b)',
    caseSensitive: false,
  ),
];

final _stackOverflowPatterns = [
  RegExp(r'java\.lang\.StackOverflowError'),
  RegExp(r'^\s*StackOverflowError\b', multiLine: true),
];

final _modRuntimePatterns = [
  RegExp(r'NullPointerException'),
  RegExp(r'IndexOutOfBoundsException'),
  RegExp(r"index can't be >= size"),
  RegExp(r'NoSuchFieldException'),
  RegExp(r'ClassCastException'),
  RegExp(r'IllegalArgumentException'),
  RegExp(r'IllegalStateException'),
  RegExp(r'ArithmeticException'),
  RegExp(r'UnsupportedOperationException'),
  RegExp(r'ConcurrentModificationException'),
  RegExp(r'AssertionError'),
  RegExp(r'rhino\.EcmaError'),
  RegExp(r'rhino\.EvaluatorException'),
  RegExp(r'rhino\.JavaScriptException'),
];

final _steamApiPatterns = [
  RegExp(r'SteamException'),
  RegExp(r'SteamAPI\.init\(\) failed'),
  RegExp(r'\[S_API FAIL\]'),
  RegExp(r'Steam is not running', caseSensitive: false),
  RegExp(r'Failed to initialize Steam', caseSensitive: false),
];

final _audioInitPatterns = [
  RegExp(r'Error initializing audio', caseSensitive: false),
  RegExp(r'ALC_INVALID_DEVICE|ALC_INVALID_CONTEXT'),
  RegExp(r'OpenAL.*(?:failed|error|exception)', caseSensitive: false),
  RegExp(r'Soloud.*(?:failed|error|exception)', caseSensitive: false),
  RegExp(r'arc\.audio\.Audio.*Exception'),
];

final _arcNativeMissingPatterns = [
  RegExp(r'NoClassDefFoundError: arc/'),
  RegExp(r'Failed to locate library: lib(?:lwjgl|arc|openal)\.so'),
  RegExp(r'libarc\.so'),
  RegExp(r'UnsatisfiedLinkError: .*liblwjgl'),
  RegExp(r'no native libraries under '),
];

/// 游戏已经明说写不进去，不用再找旁证
final _dataDirWriteFailurePatterns = [
  RegExp(r'Error writing file:'),
  RegExp(r'(There is not enough space|No space left on device|磁盘空间不足)'),
];

/// 权限类报错太常见，单凭出现一次说明不了任何问题
final _permissionDeniedPatterns = [
  RegExp(r'Permission denied'),
  RegExp(r'Access is denied'),
  RegExp(r'Read-only file system'),
];

/// 数据目录与存档里的固定入口，路径落到这里才算本规则的语境
final _dataDirFilePatterns = [
  RegExp(r'settings\.bin'),
  RegExp(r'saves[/\\]'),
  RegExp(r'\.msav'),
  RegExp(r'launchid\.dat'),
  RegExp(r'keybinds\.bin'),
];

/// 写盘动作与写盘异常类型，出现在报错行前后才算真的落在写盘那一步
final _writeContextPatterns = [
  RegExp(r'Error writing file'),
  RegExp(r'Failed to (write|create|save)', caseSensitive: false),
  RegExp(r'(writing|saving|creating)', caseSensitive: false),
  RegExp(
    r'createFileExclusively|createNewFile|FileOutputStream|RandomAccessFile',
  ),
  RegExp(r'java\.io\.\w*Exception'),
  RegExp(r'ArcRuntimeException'),
  RegExp(r'FileSystemException'),
];

/// Android 桥特征：在手机上通过标准 JVM 跑桌面版，而非 Android ART
final _bridgeEnvPatterns = [
  RegExp(r'copper\.bridge\.'),
  RegExp(r'Android API level:'),
];

/// android-wrapper 运行特征（出现在 wrapper_log.txt 或启动异常日志中）
final _wrapperEnvPatterns = [
  RegExp(r'copper\.wrapper\.(?!Main\b|LoaderArgs\b)'),
  RegExp(r'android-wrapper'),
  RegExp(r'wrapper_log\.txt'),
  RegExp(r'WrapperActivity'),
];

final _wrapperAbiErrorPatterns = [
  RegExp(r'UnsatisfiedLinkError'),
  RegExp(r'dlopen failed'),
  RegExp(r"couldn't find .*\.so", caseSensitive: false),
  RegExp(r'no matching abi', caseSensitive: false),
];

final _wrapperRuntimePatterns = [
  RegExp(r'failed to build wrapper'),
  RegExp(r'Wrapper build failed'),
  RegExp(r'Runtime cache does not exist; call Wrapper\.build first'),
  RegExp(r'wrapper jar not existed'),
  RegExp(r'android-wrapper 启动失败'),
  RegExp(r'Wrapper launch failed'),
  RegExp(r'Failed to inject assets from'),
  RegExp(r'does not extend copper\.wrapper\.WrapperActivity'),
  RegExp(r'Wrapper not launched; call Wrapper\.launch first'),
];

/// 模组误判运行在 ART 上后访问 Android/Dalvik 专有反射字段或类
final _bridgeAndroidVmConflictPatterns = [
  RegExp(r'NoSuchFieldException:\s*accessFlags'),
  RegExp(r'universecore\.platform\.android\.'),
  RegExp(r'NoClassDefFoundError:\s*(?:android|dalvik)/'),
  RegExp(r'ClassNotFoundException:\s*(?:android|dalvik)\.'),
];

final _bridgeRuntimePatterns = [
  RegExp(r'UnsatisfiedLinkError'),
  RegExp(r'dlopen failed'),
  RegExp(r'libcopperbridge\.so'),
  RegExp(r'桥运行环境'),
  RegExp(r'no matching abi', caseSensitive: false),
  RegExp(r'failed to start the JVM'),
  RegExp(r'the native library failed to load'),
  RegExp(r'cannot locate the bridge jar'),
  RegExp(r'the options name no bridge library'),
  RegExp(r'the bridge jar declares no version branch'),
  RegExp(r'unknown version branch:'),
  RegExp(r'game boot failed:'),
  RegExp(r'failed to start the branch entry point:'),
  RegExp(r'BridgeActivity was created before'),
  RegExp(r'failed to extract .*\.so'),
  RegExp(r'failed to stage '),
];

/// Copper 模组加载器自身启动或加载阶段的明确报错
final _loaderRuntimePatterns = [
  RegExp(r'failed to (?:bootstrap|load|init) mod:', caseSensitive: false),
  RegExp(r'failed to (?:read|init) game\b', caseSensitive: false),
  RegExp(r'failed to find game main class:', caseSensitive: false),
  RegExp(r'failed to get main class of unknown variant of game', caseSensitive: false),
  RegExp(r'no game jar provided', caseSensitive: false),
  RegExp(r'unknown language adapter for main class:', caseSensitive: false),
  RegExp(r'language adapter .* returned null', caseSensitive: false),
  RegExp(r'failed to initialize language adapter', caseSensitive: false),
  RegExp(r'failed to setup log output file:', caseSensitive: false),
];

/// Android 后端（bridge / wrapper / CopperLoader）在 `CrashSender` 接管前或
/// `System.exit(1)` 直接结束 `:mdt_process` 导致无退出码时的明确致命日志信号
final _fatalBackendLogSignals = [
  RegExp(r'failed to start the JVM'),
  RegExp(r'the native library failed to load'),
  RegExp(r'cannot locate the bridge jar'),
  RegExp(r'the bridge jar declares no version branch'),
  RegExp(r'unknown version branch:'),
  RegExp(r'game boot failed:'),
  RegExp(r'failed to start the branch entry point:'),
  RegExp(r'\bthe game crashed\b'),
  RegExp(r'Exception in thread "main"'),
  RegExp(
    r'Error: (?:Could not find or load main class|LinkageError occurred while loading main class|A JNI error has occurred)',
  ),
  RegExp(r'no --bridge-class-path was passed'),
  RegExp(r'--bridge-class-path is empty'),
  RegExp(r'no game jar provided'),
  RegExp(r'failed to read loader version'),
  RegExp(r'core mod is not found'),
  RegExp(r'failed to (?:read|init) game\b'),
  RegExp(r'failed to find game main class:'),
  RegExp(r'failed to (?:bootstrap|load|init) mod:'),
  RegExp(r'found duplicated mod:'),
  RegExp(r'missing dependency [\w.-]+ for mod '),
  RegExp(r'(?:game|loader) version is rejected by '),
  RegExp(r'failed to find dependency for '),
  RegExp(r'dependency is not supported by '),
  RegExp(r'mod is conflict with '),
  RegExp(r'failed to (?:find|read) mixin config'),
  RegExp(r'failed to define (?:extension )?class in container'),
  RegExp(r'MixinTransformerError'),
  RegExp(r'Mixin apply failed'),
  RegExp(r'InvalidInjectionException'),
  RegExp(r'ClassMetadataNotFoundException'),
  RegExp(r'UnsupportedClassVersionError'),
  RegExp(r'Unsupported JNI version'),
  RegExp(r'NoClassDefFoundError'),
  RegExp(r'NoSuchMethodError'),
  RegExp(r'NoSuchFieldError'),
  RegExp(r'AbstractMethodError'),
  RegExp(r'IncompatibleClassChangeError'),
  RegExp(r'VerifyError'),
  RegExp(r'StackOverflowError'),
  RegExp(r'Wrapper build failed'),
  RegExp(r'Wrapper launch failed'),
  RegExp(r'Runtime cache does not exist; call Wrapper\.build first'),
  RegExp(r'A fatal error has been detected by the Java Runtime Environment'),
  RegExp(r'Fatal signal \d+ \(SIG(?:SEGV|ABRT|BUS)\)'),
  RegExp(r'UnsatisfiedLinkError'),
  RegExp(r'OutOfMemoryError'),
];

final _copperLoaderEntryFramePattern = RegExp(
  r'^\s+at copper\.(?:standalone\.Launcher|wrapper\.Main)\.main\(',
  multiLine: true,
);

final _copperLoaderCleanAfterPattern = RegExp(
  r'Total time to load|the JVM exited with code 0\b',
);

final _copperLoaderExceptionHeaderPattern = RegExp(
  r'(?:\[E\]\s*)?[\w$.]+(?:Exception|Error|Throwable)\b',
);

/// 识别 CopperLoader `Launcher.main` 捕获 `Throwable` 后直接 `System.exit(1)` 的堆栈
///
/// 排除 `Mods.read()` 里非致命跳过坏 mod 后游戏仍正常进入主界面/正常退出的场景
String? _uncaughtCopperLoaderCrashLine(String text) {
  if (text.isEmpty) return null;
  RegExpMatch? lastFrame;
  for (final match in _copperLoaderEntryFramePattern.allMatches(text)) {
    lastFrame = match;
  }
  if (lastFrame == null) return null;
  final after = text.substring(lastFrame.end);
  if (_copperLoaderCleanAfterPattern.hasMatch(after)) return null;
  // 若该异常出现在 `Mods.read()` 且后面仍继续执行到了 `Launching game.`，说明是非致命跳过
  final before = text.substring(0, lastFrame.start);
  final blockStart = before.lastIndexOf('[E]');
  final blockText = blockStart >= 0 ? text.substring(blockStart, lastFrame.end) : before;
  if (blockText.contains('at copper.loader.mod.Mods.read(') &&
      after.contains('Launching game.')) {
    return null;
  }
  // 向上回溯找到最近的异常首行作为命中行
  final lines = text.substring(0, lastFrame.end).split('\n');
  for (var i = lines.length - 1; i >= 0 && i >= lines.length - 30; i--) {
    final trimmed = lines[i].trim();
    if (trimmed.startsWith('at ')) continue;
    if (_copperLoaderExceptionHeaderPattern.hasMatch(trimmed)) {
      return trimmed;
    }
  }
  return _lineAt(text, lastFrame.start);
}

/// 检查本局的 `last_log.txt` 或 `wrapper_log.txt` 中是否出现明确的后端致命启动/运行报错
bool hasFatalBackendLogSignal(CrashEvidence evidence) {
  for (final text in [
    evidence.lastLogOfThisLaunch,
    evidence.wrapperLogOfThisLaunch,
  ]) {
    if (text == null || text.isEmpty) continue;
    if (_fatalBackendLogSignals.any((pattern) => pattern.hasMatch(text))) {
      return true;
    }
    if (_uncaughtCopperLoaderCrashLine(text) != null) {
      return true;
    }
  }
  return false;
}

final _contentInitPatterns = [
  RegExp(r"Couldn't load dependencies of asset"),
  RegExp(r'Error loading content'),
  RegExp(r'ContentLoader\.initialize'),
];

final _saveOrMapIncompatiblePatterns = [
  RegExp(r'Unsupported save version', caseSensitive: false),
  RegExp(r'Not a valid save file', caseSensitive: false),
  RegExp(r'\bSaveException\b'),
  RegExp(r'\bMapException\b'),
  RegExp(r'Unknown content type', caseSensitive: false),
];

final _nativeJvmCrashPatterns = [
  RegExp(r'A fatal error has been detected by the Java Runtime Environment'),
  RegExp(r'EXCEPTION_ACCESS_VIOLATION'),
  RegExp(r'SIGSEGV\s*\(0xb\)'),
  RegExp(r'Fatal signal \d+ \(SIG(?:SEGV|ABRT|BUS)\)'),
  RegExp(r'hs_err_pid\d+\.log'),
  RegExp(r'# Problematic frame:'),
];

final _settingsCorruptPatterns = [
  RegExp(r'NumberFormatException: For input string'),
  RegExp(
    r'Error reading file: .*(settings|settings\.bin|keybinds\.bin|saves[/\\]|\.msav)',
  ),
  RegExp(r'StreamCorruptedException'),
];

/// 资源文件后缀；命中它说明是模组包里缺文件，而不是数据目录写不进去
const _assetFileSuffixPattern =
    r'\.(?:properties|hjson|json|png|jpg|jpeg|ogg|wav|mp3|atlas|frag|vert|glsl|ttf|fnt|zip)';

final _modAssetPatterns = [
  RegExp(
    'FileNotFoundException: .*$_assetFileSuffixPattern',
    caseSensitive: false,
  ),
  RegExp(
    'Error reading file: .*$_assetFileSuffixPattern',
    caseSensitive: false,
  ),
  RegExp(
    'Error loading file: .*$_assetFileSuffixPattern',
    caseSensitive: false,
  ),
  RegExp(
    '(?:File not found|No such file|cannot find).*$_assetFileSuffixPattern',
    caseSensitive: false,
  ),
];

final _processKilledPatterns = [
  RegExp(r'Out of memory: Killed process'),
  RegExp(r'\bKilled\s+java\b'),
  RegExp(r'\bSIGKILL\b'),
];

final _glDriverPatterns = [
  RegExp(r'Could not create GL'),
  RegExp(r'Failed to create window'),
  RegExp(r"Couldn't create window"),
  RegExp(r'GLFW error'),
  RegExp(r'GLFW_PLATFORM_ERROR|GLFW_VERSION_UNAVAILABLE'),
  RegExp(r'EGL_BAD_CONFIG|EGL_BAD_CONTEXT|GLXBadFBConfig'),
  RegExp(r'No OpenGL'),
  RegExp(r'OpenGL 2\.0 or higher is required', caseSensitive: false),
  RegExp(r'Failed to create GL context'),
  RegExp(r'Display creation failed', caseSensitive: false),
  RegExp(r"Frame buffer couldn't be constructed"),
];

final _glDisabledPatterns = [
  RegExp(r'#version directive missing'),
  RegExp(r'Using OpenGL 2'),
  RegExp(r'Intel GPU detected'),
];

final _portInUsePatterns = [
  RegExp(r'Address already in use'),
  RegExp(r'端口被占用'),
  RegExp(r'本机端口 6567 起不来'),
];

final _communityServersPatterns = [
  RegExp(r'Failed to fetch community servers'),
  RegExp(r'Connection reset'),
  RegExp(r'HttpStatusException'),
];

final _glFallbackPatterns = [
  RegExp(r'Intel GPU detected'),
  RegExp(r'Using OpenGL 2'),
  RegExp(r'ANGLE'),
  RegExp(r'#version directive missing'),
];

final _duplicateSavePatterns = [
  RegExp(r'has two corresponding saves'),
  RegExp(r'-cloud-'),
];

final _modNoisePatterns = [
  RegExp(r'Incompatible mods'),
  RegExp(r"Unknown field '"),
  RegExp(r'Audio file not found'),
];

/// 报告头把崩溃归到模组身上；只当兜底用，分低于所有非致命规则
final _modAttributedPatterns = [
  RegExp(r'has caused Mindustry to crash'),
  RegExp(r'Likely Cause:'),
];

/// Java 确定不可用的信号行，判不了时为空
///
/// 桥 / 无界面路径的 Java 由 JRE 提供，启动器拿不到结论；只认两种确定信号：
/// 日志里明说没有 Java，或者选过的 Java 路径已经用不了
String? javaUnavailableHit(CrashEvidence evidence) {
  final hit = _matchPatterns(evidence.diagnosticText, _javaMissingPatterns);
  if (hit != null) return hit;
  if (evidence.javaReady) return null;
  final javaPath = evidence.javaPath;
  if (javaPath == null || javaPath.isEmpty) return null;
  return 'Java 路径不可用：$javaPath';
}

String? _matchJavaMissing(CrashEvidence evidence) =>
    javaUnavailableHit(evidence);

String? _matchOutOfMemory(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _outOfMemoryPatterns);

String? _matchLoaderUnavailable(CrashEvidence evidence) {
  if (evidence.viaLoader && !evidence.loaderReady) {
    return '加载器不可用';
  }
  return _matchPatterns(evidence.diagnosticText, _loaderUnavailablePatterns);
}

String? _matchGameJarCorrupt(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _gameJarCorruptPatterns);
  if (hit != null) return hit;
  // 非 mods 目录下的 ZipException（如游戏本体 jar 截断）
  if (!text.contains('mods/') && !text.contains(r'mods\')) {
    final zipHit = _matchPatterns(text, [
      RegExp(
        r'ZipException:\s*(?:zip END header not found|error in opening zip file)',
      ),
    ]);
    if (zipHit != null) return zipHit;
  }
  return null;
}

String? _matchJvmStartFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _jvmStartPatterns);

String? _matchModVersionMismatch(CrashEvidence evidence) => _matchPatterns(
  evidence.diagnosticText,
  _modVersionMismatchPatterns,
  suppressors: _disabledModPatterns,
);

String? _matchMixinFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _mixinPatterns);

String? _matchJavaModuleAccessDenied(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _javaModuleAccessDeniedPatterns);

String? _matchModDependencyMissing(CrashEvidence evidence) => _matchPatterns(
  evidence.diagnosticText,
  _modDependencyMissingPatterns,
  suppressors: _disabledModPatterns,
);

String? _matchGpuTextureOverflow(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _gpuTextureOverflowPatterns);

String? _matchModParseError(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _modParsePatterns);
  if (hit != null) return hit;
  if ((_mentionsMod(text) || text.contains('content/')) &&
      text.contains('SerializationException')) {
    return _lineContaining(text, 'SerializationException');
  }
  return null;
}

String? _matchModPackageCorrupt(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _modPackageCorruptPatterns);
  if (hit != null) return hit;
  if (text.contains('Error loading mod') &&
      (text.contains('ZipException') ||
          text.contains('EOFException') ||
          text.contains('invalid LOC header'))) {
    return _lineContaining(text, 'Error loading mod');
  }
  return null;
}

String? _matchStackOverflow(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _stackOverflowPatterns);

String? _matchSteamApiFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _steamApiPatterns);

String? _matchAudioInitFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _audioInitPatterns);

String? _matchSaveOrMapIncompatible(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _saveOrMapIncompatiblePatterns);
  if (hit != null) return hit;
  if ((text.contains('SaveIO') || text.contains('MapIO')) &&
      (text.contains('EOFException') ||
          text.contains('ZipException') ||
          text.contains('IOException'))) {
    return _lineContaining(text, 'SaveIO') ?? _lineContaining(text, 'MapIO');
  }
  return null;
}

String? _matchNativeJvmCrash(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _nativeJvmCrashPatterns);

String? _matchProcessKilledOom(CrashEvidence evidence) {
  final hit = _matchPatterns(evidence.diagnosticText, _processKilledPatterns);
  if (hit != null) return hit;
  if (evidence.exitCode == 137) {
    return '退出码 137（进程收到 SIGKILL，通常为系统内存不足强杀）';
  }
  return null;
}

String? _matchJavaVersionMismatch(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _javaVersionMismatchPatterns);
  if (hit != null) return hit;
  // Steam 裁剪过的 JRE 带不动 Mixin：只有这一条时也是 Java 的问题
  if (text.contains('java/util/logging/Logger') &&
      text.contains('MixinConfig.onLoad')) {
    return 'NoClassDefFoundError: java/util/logging/Logger';
  }
  return null;
}

String? _matchModRuntimeError(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _modRuntimePatterns);
  if (hit == null) return null;
  return _mentionsMod(text) ? hit : null;
}

String? _matchArcNativeMissing(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _arcNativeMissingPatterns);

String? _matchDataDirNotWritable(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final writeFailure = _matchPatterns(text, _dataDirWriteFailurePatterns);
  if (writeFailure != null) return writeFailure;
  return _matchPermissionDeniedNearWrite(text);
}

/// 权限报错要和数据目录的写盘语境挨着才判命中
String? _matchPermissionDeniedNearWrite(String text) {
  if (text.isEmpty) return null;
  final lines = text.split('\n');
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (!_permissionDeniedPatterns.any((pattern) => pattern.hasMatch(line))) {
      continue;
    }
    if (_hasWriteContextNear(lines, index)) return line.trim();
  }
  return null;
}

/// 命中行前后各一行：路径常在前一行，写盘栈帧常在后一行，都算同一处失败
bool _hasWriteContextNear(List<String> lines, int index) {
  final start = index > 0 ? index - 1 : 0;
  final end = index + 1 < lines.length ? index + 1 : index;
  for (var cursor = start; cursor <= end; cursor++) {
    final line = lines[cursor];
    if (_dataDirFilePatterns.any((pattern) => pattern.hasMatch(line))) {
      return true;
    }
    if (_writeContextPatterns.any((pattern) => pattern.hasMatch(line))) {
      return true;
    }
  }
  return false;
}

String? _matchBridgeAndroidVmConflict(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  if (text.isEmpty) return null;
  final onBridge = _bridgeEnvPatterns.any((pattern) => pattern.hasMatch(text));
  if (!onBridge) return null;
  return _matchPatterns(text, _bridgeAndroidVmConflictPatterns);
}

String? _matchWrapperAbiIncompatible(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  if (text.isEmpty) return null;
  final hasWrapperLog =
      evidence.wrapperLogOfThisLaunch != null &&
      evidence.wrapperLogOfThisLaunch!.trim().isNotEmpty;
  if (!hasWrapperLog &&
      _bridgeEnvPatterns.any((pattern) => pattern.hasMatch(text))) {
    return null;
  }
  final fromWrapper =
      hasWrapperLog ||
      _wrapperEnvPatterns.any((pattern) => pattern.hasMatch(text));
  if (!fromWrapper) return null;
  return _matchPatterns(text, _wrapperAbiErrorPatterns);
}

String? _matchWrapperRuntimeFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _wrapperRuntimePatterns);

String? _matchLoaderRuntimeFailed(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _loaderRuntimePatterns);
  if (hit != null) return hit;
  return _uncaughtCopperLoaderCrashLine(text);
}

String? _matchBridgeRuntime(CrashEvidence evidence) {
  if (!evidence.bridgeReady) return '桥运行环境：不可用';
  return _matchPatterns(evidence.diagnosticText, _bridgeRuntimePatterns);
}

String? _matchContentInitFailed(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _contentInitPatterns);

String? _matchSettingsCorrupt(CrashEvidence evidence) {
  final text = evidence.diagnosticText;
  final hit = _matchPatterns(text, _settingsCorruptPatterns);
  if (hit != null) return hit;
  if (_settingsOrSaveMentioned(text) && text.contains('EOFException')) {
    return _lineContaining(text, 'EOFException');
  }
  // 越界报错要先看到 settings / 存档的字样，否则更像模组的运行时异常
  if (!text.contains("index can't be >= size")) return null;
  if (!_settingsOrSaveMentioned(text)) return null;
  return _lineContaining(text, "index can't be >= size");
}

String? _matchModAssetMissing(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _modAssetPatterns);

String? _matchGlDriver(CrashEvidence evidence) => _matchPatterns(
  evidence.diagnosticText,
  _glDriverPatterns,
  suppressors: _glDisabledPatterns,
);

String? _matchPortInUse(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _portInUsePatterns);

String? _matchCommunityServers(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _communityServersPatterns);

String? _matchGlFallback(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _glFallbackPatterns);

String? _matchDuplicateSaves(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _duplicateSavePatterns);

String? _matchModNoise(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _modNoisePatterns);

String? _matchModAttributedCrash(CrashEvidence evidence) =>
    _matchPatterns(evidence.diagnosticText, _modAttributedPatterns);

/// 在一份文本里按顺序找第一个命中行
String? _matchPatterns(
  String text,
  List<RegExp> patterns, {
  List<RegExp> suppressors = const [],
}) {
  if (text.isEmpty) return null;
  for (final suppressor in suppressors) {
    if (suppressor.hasMatch(text)) return null;
  }
  for (final pattern in patterns) {
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    return _lineAt(text, match.start);
  }
  return null;
}

String _lineAt(String text, int offset) {
  final start = text.lastIndexOf('\n', offset);
  final end = text.indexOf('\n', offset);
  return text.substring(start + 1, end < 0 ? text.length : end).trim();
}

String? _lineContaining(String text, String needle) {
  final index = text.indexOf(needle);
  if (index < 0) return null;
  return _lineAt(text, index);
}

bool _settingsOrSaveMentioned(String text) =>
    text.contains('settings.bin') ||
    text.contains('keybinds.bin') ||
    text.contains('saves/') ||
    text.contains(r'saves\') ||
    text.contains('.msav');

/// 文本里有没有指向某个模组的证据
bool _mentionsMod(String text) =>
    text.contains('has caused Mindustry to crash') ||
    text.contains('Likely Cause:') ||
    text.contains('Error loading mod') ||
    text.contains('Failed to load mod') ||
    _modPackageIn(text) != null;

final _stackFramePattern = RegExp(r'^\s+at ([\w$.]+)', multiLine: true);

/// 栈里属于游戏 / 引擎 / 标准库的包，出现这些不算模组
const _corePackagePrefixes = [
  'mindustry.',
  'arc.',
  'io.anuke.arc.',
  'java.',
  'javax.',
  'jdk.',
  'sun.',
  'com.sun.',
  'org.spongepowered.',
  'copper.',
  'kotlin.',
  'rhino.',
  'org.lwjgl.',
  'com.badlogic.',
  'adapter',
];

/// 栈里第一个不属于核心的类，用它判断异常出在模组里
String? _modPackageIn(String text) {
  for (final match in _stackFramePattern.allMatches(text)) {
    final symbol = match.group(1);
    if (symbol == null || !symbol.contains('.')) continue;
    // JS 模组编译出来的类叫 rhino.gen.<脚本名>_<数字>
    if (symbol.startsWith('rhino.gen.')) return symbol;
    if (_corePackagePrefixes.any(symbol.startsWith)) continue;
    return symbol;
  }
  return null;
}
