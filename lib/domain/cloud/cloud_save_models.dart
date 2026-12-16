part of 'cloud_save_service.dart';

/// 一次上传的结果
class CloudSaveUploadResult {
  const CloudSaveUploadResult({
    required this.slot,
    required this.snapshot,
    required this.archiveBytes,
    required this.dropped,
    this.alreadyUpToDate = false,
    this.quotaGuard = const CloudQuotaGuard(),
  });

  final CloudSaveSlot slot;

  /// 服务端建好的快照；响应结构契约没导出，解不出时为 null（不代表失败）
  final CloudSaveSnapshot? snapshot;

  /// 上传的 zip 体积
  final int archiveBytes;

  /// 扫完到打包之间又变过、没能进包的文件
  final List<String> dropped;

  /// 本来报冲突，但比下来**云端 head 与本机这份内容相同** ⇒ 什么也不用做
  final bool alreadyUpToDate;

  /// 这次上传前为了腾空间做了什么（清理了几个旧快照 / 还剩多少额度）
  final CloudQuotaGuard quotaGuard;
}

/// 上传前的配额守卫结果
///
/// 存档一大就很容易把 200 MiB 额度顶满，而服务端的保留策略是**按版本数**清的
/// （每槽位 20 个未固定 / 90 天），不按容量 ⇒ 空间不够时得自己先删最旧的未固定快照
class CloudQuotaGuard {
  const CloudQuotaGuard({
    this.deletedSnapshots = 0,
    this.freedBytes = 0,
    this.remainingBytes,
  });

  /// 这次为腾空间删掉的旧快照数
  final int deletedSnapshots;

  /// 删掉它们腾出来的字节数（按服务端给的快照体积估）
  final int freedBytes;

  /// 这次上传之后还剩多少额度；服务端没给额度时为 null
  final int? remainingBytes;

  bool get cleaned => deletedSnapshots > 0;
}

/// 这个数据目录现在处于什么状态（页面上的状态点、自动同步判断都用它）
enum CloudSyncStatus {
  /// 云端还没有这个数据目录的槽位
  noSlot,

  /// 本机与云端一致
  upToDate,

  /// 本机改过了，等上传
  pendingUpload,

  /// 云端有新的、本机没动过 —— 可以直接下载
  pendingDownload,

  /// 两边都改过：我们没有合并语义，只能让用户选（覆盖 / 留副本）
  conflicted,

  /// 已绑定但还没有同步基线：先让用户选拉取 / 上传
  boundUnsynced,
}

/// 一侧（本机 / 云端）的「这份存档是什么」
///
/// 冲突弹窗要能写出「本机：我的图 · 波次 42 · 12 分钟前」对「云上：云图 · 波次 30 ·
/// 来自 PHONE」，靠的就是这里；两侧字段并非都齐 —— 快照那套只有云端有，
/// 游戏写在存档里的保存时刻只有本机有
class CloudSyncSide {
  const CloudSyncSide({
    this.deviceName,
    this.snapshotId,
    this.revision,
    this.mapName,
    this.wave,
    this.playtimeSeconds,
    this.savedAt,
    this.createdAt,
    this.fileCount = 0,
    this.totalBytes = 0,
    this.modCount = 0,
  });

  /// 本机侧是这台设备；云端侧是上传那台设备
  final String? deviceName;

  /// 云端快照 id 与版本号；本机侧没有
  final String? snapshotId;
  final int? revision;

  /// 最新那份存档的地图名 / 波次 / 游玩时长（秒）；读不出来给 null
  final String? mapName;
  final int? wave;
  final int? playtimeSeconds;

  /// 游戏写在存档 meta 里的保存时刻；本机侧有
  final DateTime? savedAt;

  /// 快照创建时间；云端侧有
  final DateTime? createdAt;

  /// 本机侧是清单收进来的文件数；云端侧服务端不给，恒为 0
  final int fileCount;

  /// 本机侧是清单合计（**未压缩**，zip 之后更小）；云端侧是服务端记的快照体积 ——
  /// 两侧口径不同，别直接拿来比大小
  final int totalBytes;

  /// 模组数量（云端侧是快照里的模组摘要条数）
  final int modCount;
}

/// 一次同步判断的完整结果：**状态 + 两侧各是什么 + 本机改了哪些文件**
///
/// 页面拿它画状态点、拼冲突弹窗的两侧对照，不用自己再扫一遍或猜
class CloudSyncOutcome {
  const CloudSyncOutcome({
    required this.status,
    required this.local,
    this.slot,
    this.remote,
    this.changedFiles = const [],
    this.hasBaseline = false,
  });

  final CloudSyncStatus status;

  /// 本机这一侧（清单刚扫过，永远有）
  final CloudSyncSide local;

  /// 云端槽位；null 表示这个数据目录还没传过
  final CloudSaveSlot? slot;

  /// 云端 head 那一侧；槽位还没有快照时给 null
  final CloudSyncSide? remote;

  /// 与上次同步相比变了哪些文件（数据目录内的相对路径，已排序）；
  /// **没有可用基线时给空**（没记过，或记过但没逐文件哈希）—— 没有基线就说不出「变了哪些」
  final List<String> changedFiles;

  /// 有没有**可用的逐文件基线**（上次同步时记下的那批哈希）
  ///
  /// `false` 时 [changedFiles] 一定是空，界面该说的是「没有上次同步的逐文件记录」，
  /// 而不是「一个文件都没改」
  final bool hasBaseline;

  String? get slotId => slot?.id;

  /// 云端 head 的快照 id；上传要拿它当 `base_snapshot_id`
  String? get currentSnapshotId => slot?.currentSnapshotId;
}

/// 云端 head 与本机这份**内容不同**的冲突：带上两侧信息，界面直接拿去问用户
///
/// 继承 [MdtbbsException] 是有意的 —— 既有 `on MdtbbsException` 的调用点不用改，
/// `isConflict` 与 `conflictCurrentSnapshotId` 照旧能用
class CloudSaveConflictException extends MdtbbsException {
  CloudSaveConflictException({
    required this.outcome,
    required MdtbbsException cause,
  }) : super(
         statusCode: cause.statusCode,
         code: cause.code,
         message: cause.message,
         requestId: cause.requestId,
         retryable: cause.retryable,
         details: cause.details,
       );

  /// 比过内容、确定两边不一样的当下判断；两侧信息都在里面
  final CloudSyncOutcome outcome;
}

/// 一次「恢复」的结果
class CloudSaveRestoreResult {
  const CloudSaveRestoreResult({
    required this.report,
    required this.backupPath,
    required this.backupBytes,
  });

  final CloudImportReport report;

  /// 覆盖前那份本机存档的备份（zip）；要告诉用户放在哪，出问题好退回去
  final String backupPath;

  final int backupBytes;
}

/// 上传前的体积预估：**清单合计（未压缩）**
///
/// 页面拿它显示「这次约 X MB」，好与云端剩余配额对照；**别拿它当上传字节数**：
/// `.msav` / `.msch` 在包里原样存（本来就 zlib 过），只有模组 jar 会压 ⇒ 真实包更小
class CloudUploadEstimate {
  const CloudUploadEstimate({
    required this.bytes,
    required this.fileCount,
    required this.modCount,
  });

  final int bytes;
  final int fileCount;

  /// 清单里记着的模组数（**字节默认不进包**，这里只用来提示）
  final int modCount;

  bool get isEmpty => bytes == 0;
}

/// 一份覆盖前自备份（`<数据根>/cloud-backups/cloud-backup-<时间戳>.zip`）
///
/// 每次覆盖性恢复都会留一份，只保留最近 [CloudSaveService.backupKeep] 份，
/// 毁档时可以从这里还原
class CloudBackupFile {
  const CloudBackupFile({
    required this.path,
    required this.name,
    required this.bytes,
    this.createdAt,
  });

  final String path;
  final String name;
  final int bytes;

  /// 从文件名里的时间戳解出来的时刻（解不出给 null，不影响展示与还原）
  final DateTime? createdAt;
}


/// `cloud-enabled.json` v2：账号 → 总开关 + 已启用的 profile
class _EnabledStore {
  _EnabledStore({
    Map<String, bool>? globals,
    Map<String, Set<String>>? profiles,
  }) : globals = globals ?? {},
       profiles = profiles ?? {};

  final Map<String, bool> globals;
  final Map<String, Set<String>> profiles;

  factory _EnabledStore.fromJson(Map<String, dynamic> json) {
    final globals = <String, bool>{};
    final profiles = <String, Set<String>>{};
    final rawAccounts = json['accounts'];
    if (rawAccounts is Map) {
      for (final entry in rawAccounts.entries) {
        final account = '${entry.key}';
        final value = entry.value;
        if (value is! Map) continue;
        globals[account] = value['global'] == true;
        final rawProfiles = value['profiles'];
        profiles[account] = rawProfiles is List
            ? {
                for (final item in rawProfiles)
                  if (item is String) item,
              }
            : {};
      }
    }
    return _EnabledStore(globals: globals, profiles: profiles);
  }

  bool globalOf(String account) => globals[account] == true;

  Set<String> profilesOf(String account) => profiles[account] ?? const {};

  void setGlobal(String account, bool enabled) {
    globals[account] = enabled;
    profiles.putIfAbsent(account, () => {});
  }

  bool setProfile(String account, String profile, bool enabled) {
    final set = profiles.putIfAbsent(account, () => {});
    return enabled ? set.add(profile) : set.remove(profile);
  }

  void clearProfiles(String account) {
    profiles[account] = {};
  }

  Map<String, dynamic> toJson() => {
    'version': 2,
    'accounts': {
      for (final account in {...globals.keys, ...profiles.keys})
        account: {
          'global': globalOf(account),
          'profiles': profilesOf(account).toList(),
        },
    },
  };
}
