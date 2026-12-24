/// MDTBBS 云存档的模型
///
/// **请求体字段来自官方 OpenAPI 的 `components.schemas`（已核对）**；
/// 但槽位 / 快照 / 配额这些**响应**结构在契约里没有导出（`paths` 是空的），
/// 所以这里一律「能读就读、读不出给 null」，并把原始 JSON 留在 [raw] 里 ——
/// 审核通过后跑 `test/harness/mdtbbs_probe.dart` 打一次真实响应即可核对
library;

import 'package:copper_launcher/data/mindustry/mindustry.dart';

/// 上传这份存档的原因（`reason` 字段，取值来自契约 enum）
enum CloudSaveUploadReason {
  manual('manual'),
  beforeLaunch('before_launch'),
  afterExit('after_exit'),
  periodic('periodic'),
  restore('restore'),
  conflict('conflict'),
  import('import');

  const CloudSaveUploadReason(this.wire);

  final String wire;
}

/// 云端已经有更新快照时的处理策略（`conflict_resolution` 字段）
enum CloudSaveConflictPolicy {
  /// 冲突就报错，让客户端自己决定
  normal('normal'),

  /// 另存一份冲突副本
  createConflictCopy('create_conflict_copy'),

  /// 强制覆盖当前 head，必须同时给 `confirm_current_snapshot_id`
  forceReplaceHead('force_replace_head');

  const CloudSaveConflictPolicy(this.wire);

  final String wire;
}

/// 账号信息（`/api/v1/me` 或 MindAuth UserInfo）
class MdtbbsAccount {
  const MdtbbsAccount({
    required this.subject,
    this.username,
    this.avatar,
    this.phoneVerified,
    this.raw = const {},
  });

  /// MindAuth 的稳定账号标识（`sub`）：本地只认它，不认用户名
  final String subject;

  final String? username;
  final String? avatar;

  /// 手机号验证状态：论坛的写操作会卡这一条
  final bool? phoneVerified;

  /// 原始 JSON 留着，字段变动时好核对
  final Map<String, dynamic> raw;

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'username': ?username,
    'avatar': ?avatar,
    'phoneVerified': ?phoneVerified,
  };

  factory MdtbbsAccount.fromJson(Map<String, dynamic> json) {
    final verification = (json['verification'] as Map?)
        ?.cast<String, dynamic>();
    return MdtbbsAccount(
      subject: '${json['sub'] ?? json['id'] ?? ''}',
      username: (json['username'] ?? json['display_name']) as String?,
      // 论坛 /me 给的是 `avatar_url`，不是 `avatar`
      avatar: (json['avatar_url'] ?? json['avatar']) as String?,
      phoneVerified: verification?['phone'] as bool?,
      raw: json,
    );
  }
}

/// 一次 token 交换 / 刷新的结果
class MdtbbsTokens {
  const MdtbbsTokens({
    required this.accessToken,
    this.refreshToken,
    this.expiresIn,
    this.refreshExpiresIn,
    this.scope,
  });

  final String accessToken;

  /// 刷新时会轮换，必须原子保存新的那份
  final String? refreshToken;

  /// access token 剩余寿命（秒）
  final int? expiresIn;

  /// refresh token 剩余寿命（秒）；服务端没给就是 null
  final int? refreshExpiresIn;

  final String? scope;

  factory MdtbbsTokens.fromJson(Map<String, dynamic> json) => MdtbbsTokens(
    accessToken: '${json['access_token'] ?? ''}',
    refreshToken: json['refresh_token'] as String?,
    expiresIn: json['expires_in'] is num
        ? (json['expires_in'] as num).toInt()
        : null,
    refreshExpiresIn: switch (json['refresh_expires_in'] ??
        json['refresh_token_expires_in']) {
      final num value => value.toInt(),
      _ => null,
    },
    scope: json['scope'] as String?,
  );
}

/// 配额与保留策略（`GET /game-saves/quota`）
///
/// 字段名**已对真实响应核过**（2026-10-03）：
/// ```json
/// {
///   "used_bytes": 0,
///   "limit_bytes": 209715200,
///   "max_file_size_bytes": 52428800,
///   "slots": { "used": 0, "limit": 100 },
///   "retention": { "max_unpinned_versions_per_slot": 20, "max_unpinned_age_days": 90 }
/// }
/// ```
class CloudSaveQuota {
  const CloudSaveQuota({
    this.usedBytes,
    this.logicalBytes,
    this.limitBytes,
    this.maxFileSizeBytes,
    this.formats = const ['zip'],
    this.manifestMaxFiles,
    this.manifestMaxBytes,
    this.slotsUsed,
    this.slotsLimit,
    this.maxUnpinnedVersionsPerSlot,
    this.maxUnpinnedAgeDays,
    this.raw = const {},
  });

  final int? usedBytes;

  /// 所有存活快照的逻辑大小之和（与 unique blob 计费口径不同）
  final int? logicalBytes;

  /// 账号总配额（实测 200 MiB）
  final int? limitBytes;

  /// **单文件上限（实测 50 MiB）** —— 带模组字节的云包很容易超，打包前拿它挡一下
  final int? maxFileSizeBytes;

  /// 服务端支持的快照格式；含 `manifest` 才能走差量上传
  final List<String> formats;
  final int? manifestMaxFiles;
  final int? manifestMaxBytes;

  bool get supportsManifest => formats.contains('manifest');

  final int? slotsUsed;

  /// 槽位数量上限（实测 100）
  final int? slotsLimit;

  /// 每个槽位保留多少个未固定的历史版本
  final int? maxUnpinnedVersionsPerSlot;

  /// 未固定的历史版本保留多少天
  final int? maxUnpinnedAgeDays;

  /// 原始 JSON 留着，字段变动时好核对
  final Map<String, dynamic> raw;

  int? get remainingBytes => (limitBytes == null || usedBytes == null)
      ? null
      : limitBytes! - usedBytes!;

  /// 这个体积传得上去吗：既看单文件上限，也看剩余额度
  bool allowsFileSize(int bytes) {
    final maxFile = maxFileSizeBytes;
    if (maxFile != null && bytes > maxFile) return false;
    final remaining = remainingBytes;
    if (remaining != null && bytes > remaining) return false;
    return true;
  }

  factory CloudSaveQuota.fromJson(Map<String, dynamic> json) {
    final slots = (json['slots'] as Map?)?.cast<String, dynamic>();
    final retention = (json['retention'] as Map?)?.cast<String, dynamic>();
    final limits = (json['manifest_limits'] as Map?)?.cast<String, dynamic>();
    final formats = json['formats'];
    return CloudSaveQuota(
      usedBytes: _intOf(json['used_bytes']),
      logicalBytes: _intOf(json['logical_bytes']),
      limitBytes: _intOf(json['limit_bytes']),
      maxFileSizeBytes: _intOf(json['max_file_size_bytes']),
      formats: formats is List
          ? [
              for (final item in formats)
                if (item is String) item,
            ]
          : const ['zip'],
      manifestMaxFiles: _intOf(limits?['max_files']),
      manifestMaxBytes: _intOf(limits?['max_manifest_bytes']),
      slotsUsed: _intOf(slots?['used']),
      slotsLimit: _intOf(slots?['limit']),
      maxUnpinnedVersionsPerSlot: _intOf(
        retention?['max_unpinned_versions_per_slot'],
      ),
      maxUnpinnedAgeDays: _intOf(retention?['max_unpinned_age_days']),
      raw: json,
    );
  }
}

/// 一页槽位：翻页游标在信封的 `meta.next_cursor` 里，不在 `data` 里
class CloudSaveSlotPage {
  const CloudSaveSlotPage({required this.slots, this.nextCursor});

  final List<CloudSaveSlot> slots;
  final String? nextCursor;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;
}

/// 一页快照历史
class CloudSaveSnapshotPage {
  const CloudSaveSnapshotPage({required this.snapshots, this.nextCursor});

  final List<CloudSaveSnapshot> snapshots;
  final String? nextCursor;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;
}

/// 一个云端槽位（对应本机一份数据目录）
class CloudSaveSlot {
  const CloudSaveSlot({
    required this.id,
    required this.name,
    this.createdAt,
    this.updatedAt,
    this.currentSnapshot,
    this.raw = const {},
  });

  final String id;
  final String name;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 云端当前 head；上传时作为 `base_snapshot_id` 的依据
  final CloudSaveSnapshot? currentSnapshot;

  final Map<String, dynamic> raw;

  String? get currentSnapshotId => currentSnapshot?.id;

  factory CloudSaveSlot.fromJson(Map<String, dynamic> json) {
    final snapshot = json['current_snapshot'] ?? json['currentSnapshot'];
    return CloudSaveSlot(
      id: '${json['id'] ?? json['slot_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      createdAt: _timeOf(json['created_at'] ?? json['createdAt']),
      updatedAt: _timeOf(json['updated_at'] ?? json['updatedAt']),
      currentSnapshot: snapshot is Map
          ? CloudSaveSnapshot.fromJson(snapshot.cast<String, dynamic>())
          : null,
      raw: json,
    );
  }
}

/// 快照里的模组摘要
///
/// **是对象 `{count, manifest_hash}`，不是模组数组** —— 按数组硬转会让整个
/// 快照解析崩掉（2026-10-03 实测踩过）。模组明细只在**上传请求**里传
/// （见 [CloudSaveModInfo]），服务端只回摘要
class CloudSaveModSummary {
  const CloudSaveModSummary({this.count, this.manifestHash});

  final int? count;

  /// 模组清单的哈希：用来判断「这套模组变没变」
  final String? manifestHash;

  factory CloudSaveModSummary.fromJson(Map<String, dynamic> json) =>
      CloudSaveModSummary(
        count: _intOf(json['count']),
        manifestHash: json['manifest_hash'] as String?,
      );
}

/// 快照来源：哪个客户端、哪台设备传的
class CloudSaveSource {
  const CloudSaveSource({this.clientId, this.clientName, this.deviceId});

  final String? clientId;
  final String? clientName;

  /// 上传时我们报的 `device_id`（冲突提示里说「另一台设备 X 传的」用它）
  final String? deviceId;

  factory CloudSaveSource.fromJson(Map<String, dynamic> json) =>
      CloudSaveSource(
        clientId: json['client_id'] as String?,
        clientName: json['client_name'] as String?,
        deviceId: json['device_id'] as String?,
      );
}

/// 一个不可变快照
///
/// 字段名**已对真实响应核过**（2026-10-03，整条上传链路跑通后拿到的）：
/// ```json
/// {
///   "id": "...", "revision": 2, "reason": "manual", "size": 1099, "sha256": "...",
///   "game": { "version": "v160.5", "build": 8 },
///   "save": { "map_name": null, "wave": null, "playtime_seconds": null },
///   "mods": { "count": 0, "manifest_hash": null },
///   "source": { "client_id": "...", "client_name": null, "device_id": "..." },
///   "pinned": false, "created_at": "2026-10-03T09:50:09.000Z"
/// }
/// ```
/// 提交（commit）那次的响应还会多一个 `slot_id`；`mods` / `source` 是**对象**
class CloudSaveSnapshot {
  const CloudSaveSnapshot({
    required this.id,
    this.slotId,
    this.revision,
    this.size,
    this.sha256,
    this.createdAt,
    this.reason,
    this.format = 'zip',
    this.fileCount,
    this.pinned = false,
    this.source,
    this.game,
    this.save,
    this.mods,
    this.raw = const {},
  });

  final String id;

  /// 属于哪个槽位（只有 commit 的响应里带）
  final String? slotId;

  /// **单调递增的版本号**：恢复旧快照会产生一个新的 revision
  final int? revision;

  final int? size;
  final String? sha256;
  final DateTime? createdAt;
  final String? reason;

  /// `zip` 整包快照 / `manifest` 文件级快照
  final String format;
  final int? fileCount;

  bool get isManifest => format == 'manifest';

  /// 固定后不会被保留策略自动清理
  final bool pinned;

  final CloudSaveSource? source;
  final CloudSaveGameInfo? game;
  final CloudSaveDisplayInfo? save;
  final CloudSaveModSummary? mods;

  final Map<String, dynamic> raw;

  /// 哪台设备传的（冲突提示用）
  String? get deviceId => source?.deviceId;

  factory CloudSaveSnapshot.fromJson(Map<String, dynamic> json) {
    final game = json['game'];
    final save = json['save'];
    final mods = json['mods'];
    final source = json['source'];
    return CloudSaveSnapshot(
      id: '${json['id'] ?? json['snapshot_id'] ?? ''}',
      slotId: json['slot_id'] as String?,
      revision: _intOf(json['revision']),
      size: _intOf(json['size'] ?? json['bytes']),
      sha256: json['sha256'] as String?,
      createdAt: _timeOf(json['created_at'] ?? json['createdAt']),
      reason: json['reason'] as String?,
      format: '${json['format'] ?? 'zip'}',
      fileCount: _intOf(json['file_count']),
      pinned: json['pinned'] == true,
      source: source is Map
          ? CloudSaveSource.fromJson(source.cast<String, dynamic>())
          : null,
      game: game is Map
          ? CloudSaveGameInfo.fromJson(game.cast<String, dynamic>())
          : null,
      save: save is Map
          ? CloudSaveDisplayInfo.fromJson(save.cast<String, dynamic>())
          : null,
      // **不能硬转 List**：真实结构是对象，转错会让整个快照解析崩掉
      mods: mods is Map
          ? CloudSaveModSummary.fromJson(mods.cast<String, dynamic>())
          : null,
      raw: json,
    );
  }

  /// 回传服务端用的精简形态（只写服务端认的字段）
  Map<String, dynamic> toJson() => {
    'id': id,
    if (slotId != null) 'slot_id': slotId,
    if (revision != null) 'revision': revision,
    if (size != null) 'size': size,
    if (sha256 != null) 'sha256': sha256,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (reason != null) 'reason': reason,
    'format': format,
    if (fileCount != null) 'file_count': fileCount,
    'pinned': pinned,
    if (source != null)
      'source': {
        if (source!.clientId != null) 'client_id': source!.clientId,
        if (source!.deviceId != null) 'device_id': source!.deviceId,
      },
    if (game != null) 'game': game!.toJson(),
    if (save != null) 'save': save!.toJson(),
  };
}

/// 上传体里的游戏版本信息
class CloudSaveGameInfo {
  const CloudSaveGameInfo({this.version, this.build, this.bodyFormat});

  /// 例如 `v160.5`（契约 maxLength 32）
  final String? version;
  final int? build;

  /// 本体文件类型（若服务端透传/扩展了该字段则读出；默认不发给旧契约接口）
  final GameBodyFormat? bodyFormat;

  Map<String, dynamic> toJson() => {
    if (version != null) 'version': version,
    if (build != null) 'build': build,
  };

  factory CloudSaveGameInfo.fromJson(Map<String, dynamic> json) =>
      CloudSaveGameInfo(
        version: json['version'] as String?,
        build: _intOf(json['build']),
        bodyFormat: GameBodyFormat.tryParse(
          json['body_format'] ?? json['bodyFormat'],
        ),
      );
}

/// 上传体里的存档显示信息（列表页不用解开整个 zip 就能展示）
class CloudSaveDisplayInfo {
  const CloudSaveDisplayInfo({this.mapName, this.wave, this.playtimeSeconds});

  final String? mapName;
  final int? wave;
  final int? playtimeSeconds;

  Map<String, dynamic> toJson() => {
    if (mapName != null) 'map_name': mapName,
    if (wave != null) 'wave': wave,
    if (playtimeSeconds != null) 'playtime_seconds': playtimeSeconds,
  };

  factory CloudSaveDisplayInfo.fromJson(Map<String, dynamic> json) =>
      CloudSaveDisplayInfo(
        mapName: json['map_name'] as String?,
        wave: _intOf(json['wave']),
        playtimeSeconds: _intOf(json['playtime_seconds']),
      );
}

/// 上传体里的模组条目（契约：id / name / version / sha256）
class CloudSaveModInfo {
  const CloudSaveModInfo({
    required this.id,
    this.name,
    this.version,
    this.sha256,
  });

  /// 模组内部名（对齐 Mindustry 的 `internalName`）
  final String id;
  final String? name;
  final String? version;
  final String? sha256;

  Map<String, dynamic> toJson() => {
    'id': id,
    if (name != null) 'name': name,
    if (version != null) 'version': version,
    if (sha256 != null) 'sha256': sha256,
  };

  factory CloudSaveModInfo.fromJson(Map<String, dynamic> json) =>
      CloudSaveModInfo(
        id: '${json['id'] ?? ''}',
        name: json['name'] as String?,
        version: json['version'] as String?,
        sha256: json['sha256'] as String?,
      );
}

/// 上传会话：服务端占好配额、给出去哪 PUT
class CloudSaveUploadSession {
  const CloudSaveUploadSession({
    required this.uploadId,
    required this.url,
    this.method = 'PUT',
    this.headers = const {},
    this.expiresAt,
    this.noUploadRequired = false,
    this.snapshotId,
  });

  final String uploadId;

  /// 相对 `/api/v1` 的路径（服务端给的就是相对路径）
  final String url;
  final String method;
  final Map<String, String> headers;
  final DateTime? expiresAt;

  /// 服务端判断「head 已经是这份内容」：不用传字节，直接按 [snapshotId] 收尾
  final bool noUploadRequired;
  final String? snapshotId;

  factory CloudSaveUploadSession.fromJson(Map<String, dynamic> json) {
    final upload =
        (json['upload'] as Map?)?.cast<String, dynamic>() ?? const {};
    final headers = (upload['headers'] as Map?) ?? const {};
    return CloudSaveUploadSession(
      uploadId: '${json['upload_id'] ?? ''}',
      url: '${upload['url'] ?? ''}',
      method: '${upload['method'] ?? 'PUT'}',
      headers: headers.map((key, value) => MapEntry('$key', '$value')),
      noUploadRequired: json['no_upload_required'] == true,
      snapshotId: json['snapshot_id'] as String?,
      expiresAt: _timeOf(upload['expires_at']),
    );
  }
}

/// 差量上传：blob 存在性检查结果
class CloudSaveBlobCheck {
  const CloudSaveBlobCheck({this.exists = const {}, this.missing = const {}});

  final Set<String> exists;
  final Set<String> missing;

  factory CloudSaveBlobCheck.fromJson(Map<String, dynamic> json) =>
      CloudSaveBlobCheck(
        exists: {
          for (final item in (json['exists'] as List? ?? const []))
            if (item is String) item,
        },
        missing: {
          for (final item in (json['missing'] as List? ?? const []))
            if (item is String) item,
        },
      );
}

/// 差量上传：单个 blob 的上传会话；[noUploadRequired] 时不需要 PUT
class CloudSaveBlobUpload {
  const CloudSaveBlobUpload({
    required this.uploadId,
    this.url,
    this.method = 'PUT',
    this.headers = const {},
    this.noUploadRequired = false,
  });

  final String uploadId;
  final String? url;
  final String method;
  final Map<String, String> headers;
  final bool noUploadRequired;

  factory CloudSaveBlobUpload.fromJson(Map<String, dynamic> json) {
    final upload = (json['upload'] as Map?)?.cast<String, dynamic>() ?? const {};
    final headers = (upload['headers'] as Map?) ?? const {};
    return CloudSaveBlobUpload(
      uploadId: '${json['upload_id'] ?? ''}',
      url: upload['url'] as String?,
      method: '${upload['method'] ?? 'PUT'}',
      headers: headers.map((key, value) => MapEntry('$key', '$value')),
      noUploadRequired: json['no_upload_required'] == true,
    );
  }
}

/// 差量下载：清单里一个文件的下载地址
class CloudSaveBlobDownload {
  const CloudSaveBlobDownload({
    required this.path,
    required this.sha256,
    required this.size,
    required this.url,
    this.headers = const {},
  });

  final String path;
  final String sha256;
  final int size;
  final String url;
  final Map<String, String> headers;

  factory CloudSaveBlobDownload.fromJson(Map<String, dynamic> json) {
    final download =
        (json['download'] as Map?)?.cast<String, dynamic>() ?? const {};
    final headers = (download['headers'] as Map?) ?? const {};
    return CloudSaveBlobDownload(
      path: '${json['path'] ?? ''}',
      sha256: '${json['sha256'] ?? ''}',
      size: _intOf(json['size']) ?? 0,
      url: '${download['url'] ?? ''}',
      headers: headers.map((key, value) => MapEntry('$key', '$value')),
    );
  }
}

/// 下载凭据：先拿它、再按它对文件发 GET
class CloudSaveDownloadTicket {
  const CloudSaveDownloadTicket({
    required this.url,
    this.method = 'GET',
    this.headers = const {},
    this.size,
    this.sha256,
    this.fileName,
  });

  final String url;
  final String method;
  final Map<String, String> headers;

  /// 落地后要按它逐字节校验，对不上不能替换本机存档
  final int? size;
  final String? sha256;
  final String? fileName;

  factory CloudSaveDownloadTicket.fromJson(Map<String, dynamic> json) {
    final download =
        (json['download'] as Map?)?.cast<String, dynamic>() ?? const {};
    final headers = (download['headers'] as Map?) ?? const {};
    return CloudSaveDownloadTicket(
      url: '${download['url'] ?? ''}',
      method: '${download['method'] ?? 'GET'}',
      headers: headers.map((key, value) => MapEntry('$key', '$value')),
      size: _intOf(download['size']),
      sha256: download['sha256'] as String?,
      fileName: download['file_name'] as String?,
    );
  }
}

int? _intOf(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _timeOf(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
