import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/process_lock.dart';
import 'package:copper_launcher/util/io/token_encryptor.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// 联机会话的持久化片段
///
/// 加入码服务端只在创建响应里给一次，丢了找不回；恢复令牌又是一次性的、
/// 绑定用户与 OAuth 客户端，重启后恢复也要它
class StoredMultiplayerSession {
  const StoredMultiplayerSession({
    required this.sessionId,
    this.peerId,
    this.resumeToken,
    this.joinCode,
    this.activityName,
    this.savedAt,
  });

  /// 服务端给的不透明会话 ID（原样传回）
  final String sessionId;

  /// 自己在这个会话里的对端 ID（心跳要用）
  final String? peerId;

  /// 恢复令牌：秘密，落盘前加密
  final String? resumeToken;

  /// 加入码：服务端只在创建响应里给一次，必须自己存
  final String? joinCode;

  final String? activityName;
  final DateTime? savedAt;

  /// 超过这个时长就不再当作有效会话（服务端也会自己过期，这里只是别显示陈年数据）
  static const maxAge = Duration(hours: 6);

  bool isFresh(DateTime now) {
    final at = savedAt;
    if (at == null) return true;
    return now.difference(at) < maxAge;
  }

  StoredMultiplayerSession copyWith({
    String? peerId,
    String? resumeToken,
    String? joinCode,
    String? activityName,
    DateTime? savedAt,
  }) => StoredMultiplayerSession(
    sessionId: sessionId,
    peerId: peerId ?? this.peerId,
    resumeToken: resumeToken ?? this.resumeToken,
    joinCode: joinCode ?? this.joinCode,
    activityName: activityName ?? this.activityName,
    savedAt: savedAt ?? this.savedAt,
  );

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'peerId': ?peerId,
    'resumeToken': ?resumeToken,
    'joinCode': ?joinCode,
    'activityName': ?activityName,
    'savedAt': ?savedAt?.toIso8601String(),
  };

  factory StoredMultiplayerSession.fromJson(Map<String, dynamic> json) =>
      StoredMultiplayerSession(
        sessionId: '${json['sessionId'] ?? ''}',
        peerId: json['peerId'] as String?,
        resumeToken: json['resumeToken'] as String?,
        joinCode: json['joinCode'] as String?,
        activityName: json['activityName'] as String?,
        savedAt: DateTime.tryParse('${json['savedAt']}'),
      );
}

/// 落盘的账号态
///
/// **access token 只在内存**（一小时就过期，没必要写盘）；这里存的是能换回它的
/// refresh token，以及与刷新幂等性有关的那笔「未决尝试」
class StoredAccount {
  const StoredAccount({
    this.clientId,
    this.subject,
    this.username,
    this.refreshToken,
    this.lanlinkToken,
    this.multiplayerSession,
    this.pendingRefreshKey,
    this.pendingRefreshToken,
    this.pendingRefreshAt,
    this.accessToken,
    this.accessTokenExpiresAt,
    this.refreshTokenExpiresAt,
    this.refreshTokenIssuedAt,
    this.avatar,
    this.phoneVerified,
    this.profileFetchedAt,
  });

  /// 记下是哪个 client 换来的：换了 client_id 这份 token 就不再有效
  final String? clientId;

  final String? subject;
  final String? username;

  /// 刷新时会轮换，成功必须原子覆盖这一份
  final String? refreshToken;

  /// 联机服务（LanLink 控制面）的令牌
  ///
  /// 它与 BBS 是同一个论坛账号，所以跟 refresh token 存一份；
  /// 退出 BBS 时整份账号文件被清掉，联机令牌自然跟着失效
  final String? lanlinkToken;

  /// 联机会话（官方 multiplayer）：与账号绑一份，退出账号即清
  final StoredMultiplayerSession? multiplayerSession;

  /// 上一次刷新用的幂等键与那次用的原 refresh token
  ///
  /// 超时或 5xx 时结果未知，要拿这两样**原样**重试；换 key 重放会被判重放，
  /// 后果是该账号对该客户端的全部 refresh token 被撤销
  final String? pendingRefreshKey;
  final String? pendingRefreshToken;
  final DateTime? pendingRefreshAt;

  /// 上次拿到的 access token 与过期时间
  ///
  /// 启动时先用这一份：没过期就不用刷新，省掉一次网络往返
  final String? accessToken;
  final DateTime? accessTokenExpiresAt;

  /// refresh token 的到期 / 签发时间：服务端给了有效期才有到期时间
  ///
  /// 启动时先按它判一次，已过期就直接当未登录，不用再白打一次「换 token」
  final DateTime? refreshTokenExpiresAt;
  final DateTime? refreshTokenIssuedAt;

  /// 上次拉到的账号资料
  ///
  /// 启动时先用它把顶栏画出来，等 `/me` 回来再覆盖；头像图片本身有磁盘缓存
  final String? avatar;
  final bool? phoneVerified;

  /// 上次 `/me` 回来的时间：太久远才在启动后补拉一次，省掉每次冷启动的往返
  final DateTime? profileFetchedAt;

  /// 官方给的重试窗口
  static const retryWindow = Duration(minutes: 10);

  bool get hasPendingRefresh =>
      pendingRefreshKey != null && pendingRefreshToken != null;

  bool get isLoggedIn => refreshToken != null && refreshToken!.isNotEmpty;

  bool get hasLanlinkToken => lanlinkToken != null && lanlinkToken!.isNotEmpty;

  bool matchesClient(String id) => clientId == id;

  /// 这笔未决尝试还在重试窗口内
  bool isPendingRefreshFresh(DateTime now) {
    final at = pendingRefreshAt;
    if (at == null) return false;
    return now.difference(at) < retryWindow;
  }

  StoredAccount copyWith({
    String? clientId,
    String? subject,
    String? username,
    String? refreshToken,
    String? lanlinkToken,
    StoredMultiplayerSession? multiplayerSession,
    String? pendingRefreshKey,
    String? pendingRefreshToken,
    DateTime? pendingRefreshAt,
    String? accessToken,
    DateTime? accessTokenExpiresAt,
    DateTime? refreshTokenExpiresAt,
    DateTime? refreshTokenIssuedAt,
    String? avatar,
    bool? phoneVerified,
    DateTime? profileFetchedAt,
    bool clearPendingRefresh = false,
    bool clearRefreshToken = false,
    bool clearLanlinkToken = false,
    bool clearMultiplayerSession = false,
    bool clearAccessToken = false,
    bool clearRefreshTokenExpiry = false,
  }) => StoredAccount(
    clientId: clientId ?? this.clientId,
    subject: subject ?? this.subject,
    username: username ?? this.username,
    refreshToken: clearRefreshToken
        ? null
        : (refreshToken ?? this.refreshToken),
    lanlinkToken: clearLanlinkToken
        ? null
        : (lanlinkToken ?? this.lanlinkToken),
    multiplayerSession: clearMultiplayerSession
        ? null
        : (multiplayerSession ?? this.multiplayerSession),
    pendingRefreshKey: clearPendingRefresh
        ? null
        : (pendingRefreshKey ?? this.pendingRefreshKey),
    pendingRefreshToken: clearPendingRefresh
        ? null
        : (pendingRefreshToken ?? this.pendingRefreshToken),
    pendingRefreshAt: clearPendingRefresh
        ? null
        : (pendingRefreshAt ?? this.pendingRefreshAt),
    accessToken: clearAccessToken
        ? null
        : (accessToken ?? this.accessToken),
    accessTokenExpiresAt: clearAccessToken
        ? null
        : (accessTokenExpiresAt ?? this.accessTokenExpiresAt),
    refreshTokenExpiresAt: clearRefreshToken || clearRefreshTokenExpiry
        ? null
        : (refreshTokenExpiresAt ?? this.refreshTokenExpiresAt),
    refreshTokenIssuedAt: clearRefreshToken
        ? null
        : (refreshTokenIssuedAt ?? this.refreshTokenIssuedAt),
    avatar: avatar ?? this.avatar,
    phoneVerified: phoneVerified ?? this.phoneVerified,
    profileFetchedAt: profileFetchedAt ?? this.profileFetchedAt,
  );

  Map<String, dynamic> toJson() => {
    'clientId': ?clientId,
    'subject': ?subject,
    'username': ?username,
    'refreshToken': ?refreshToken,
    'lanlinkToken': ?lanlinkToken,
    'multiplayerSession': ?multiplayerSession?.toJson(),
    'pendingRefreshKey': ?pendingRefreshKey,
    'pendingRefreshToken': ?pendingRefreshToken,
    'pendingRefreshAt': ?pendingRefreshAt?.toIso8601String(),
    'accessToken': ?accessToken,
    'accessTokenExpiresAt': ?accessTokenExpiresAt?.toIso8601String(),
    'refreshTokenExpiresAt': ?refreshTokenExpiresAt?.toIso8601String(),
    'refreshTokenIssuedAt': ?refreshTokenIssuedAt?.toIso8601String(),
    'avatar': ?avatar,
    'phoneVerified': ?phoneVerified,
    'profileFetchedAt': ?profileFetchedAt?.toIso8601String(),
  };

  factory StoredAccount.fromJson(Map<String, dynamic> json) => StoredAccount(
    clientId: json['clientId'] as String?,
    subject: json['subject'] as String?,
    username: json['username'] as String?,
    refreshToken: json['refreshToken'] as String?,
    lanlinkToken: json['lanlinkToken'] as String?,
    multiplayerSession: (json['multiplayerSession'] as Map?) == null
        ? null
        : StoredMultiplayerSession.fromJson(
            (json['multiplayerSession'] as Map).cast<String, dynamic>(),
          ),
    pendingRefreshKey: json['pendingRefreshKey'] as String?,
    pendingRefreshToken: json['pendingRefreshToken'] as String?,
    pendingRefreshAt: DateTime.tryParse('${json['pendingRefreshAt']}'),
    accessToken: json['accessToken'] as String?,
    accessTokenExpiresAt: DateTime.tryParse(
      '${json['accessTokenExpiresAt']}',
    ),
    refreshTokenExpiresAt: DateTime.tryParse(
      '${json['refreshTokenExpiresAt']}',
    ),
    refreshTokenIssuedAt: DateTime.tryParse(
      '${json['refreshTokenIssuedAt']}',
    ),
    avatar: json['avatar'] as String?,
    phoneVerified: json['phoneVerified'] as bool?,
    profileFetchedAt: DateTime.tryParse('${json['profileFetchedAt']}'),
  );
}

/// 账号态的读写：Android 上落在应用内部目录的 `mdtbbs_account.json`
///
/// - **token 文件不能放外部专属目录**：`/sdcard/Android/data/...` 通过数据线 / 文件管理器
///   就能取，而这里存的是能换 access token 的 refresh token。Android 上固定写进
///   `/data/data/<包名>/files`（[AppPaths.internalRoot]）；桌面端仍跟数据根走
/// - refresh token 经 [TokenEncryptor] 加密（Linux 无 keyring 时该项目已有的
///   降级路径会让它明文保存，与 GitHub token 同一套口径）
/// - 读写都**不抛**：账号态坏了只该是「未登录」，不该拦住启动
/// - 落盘先写 `.tmp` 再改名，避免半截文件
/// 账号文件快照读取状态：区分明确缺失与瞬时 I/O 失败
enum AccountSnapshotStatus { present, missing, unreadable }

class AccountStore {
  AccountStore._();

  static const fileName = 'mdtbbs_account.json';

  /// 用例可指定目录，默认 Android 用内部目录、其余平台用数据根
  @visibleForTesting
  static String? directoryOverride;

  /// 账号文件所在目录
  static String get directoryPath =>
      directoryOverride ??
      (Platform.isAndroid ? AppPaths.internalRoot : AppPaths.copperLauncher);

  static String get filePath =>
      p.join(directoryPath, fileName);

  /// 旧位置（Android 早期版本把账号文件放在外部专属目录）
  static String get legacyFilePath => p.join(AppPaths.copperLauncher, fileName);

  /// 跨进程写账号文件的锁文件：与账号文件同目录
  static String get lockPath => '$filePath.lock';

  /// 把 Android 旧位置里的账号文件搬进应用内部目录
  ///
  /// 账号文件里有 refresh token，留在 `/sdcard/Android/data/...` 等于把长期凭证公开；
  /// 启动时先搬再读。内部已有文件说明已经搬过（或重新登录过），旧文件直接删掉，
  /// 不能让两份凭证并存。搬运用 rename，跨文件系统时退回复制 + 删除。
  ///
  /// 同时清掉旧位置的 `.lock` / `*.tmp`：它们也可能带着半份 token。
  static Future<void> migrateLegacyLocation() async {
    if (!Platform.isAndroid || directoryOverride != null) return;
    final legacyPath = p.normalize(legacyFilePath);
    final targetPath = p.normalize(filePath);
    if (legacyPath == targetPath) return;

    // 大多数设备上没有任何要搬的东西：别为了拿锁在外部目录里创建 / 删除锁文件
    if (!File(legacyPath).existsSync()) {
      _deleteLegacyScratchFiles(legacyPath);
      return;
    }

    // 启动器 UI 与云服务进程会同时走到这里：锁住再搬，避免两边各搬一份
    await ProcessFileLock.run('$legacyPath.migrate', () {
      _deleteLegacyScratchFiles(legacyPath);
      final legacy = File(legacyPath);
      if (!legacy.existsSync()) return;

      try {
        Directory(p.dirname(targetPath)).createSync(recursive: true);
        if (File(targetPath).existsSync()) {
          // 内部目录已经有账号态：以它为准，旧位置那份必须清掉
          legacy.deleteSync();
          addLog(.info, '旧的账号文件已迁到应用内部目录，外部那份清掉了', tag: 'Account');
          return;
        }
        try {
          legacy.renameSync(targetPath);
        } on FileSystemException {
          // 外部存储与内部存储可能不在同一个文件系统上，rename 会失败
          legacy.copySync(targetPath);
          legacy.deleteSync();
        }
        addLog(.info, '账号文件已从外部目录迁到应用内部目录：$targetPath', tag: 'Account');
      } catch (error) {
        // 迁移失败不该拦住启动：读取仍会去内部目录找，找不到就是未登录
        addLog(
          .warning,
          '账号文件迁移失败：${removeNewlines('$error')}',
          tag: 'Account',
        );
      }
    }, timeout: const Duration(milliseconds: 500));
  }

  /// 清掉旧位置里账号文件的锁与临时文件（它们不是账号态本体）
  static void _deleteLegacyScratchFiles(String legacyPath) {
    final directory = Directory(p.dirname(legacyPath));
    if (!directory.existsSync()) return;
    final prefix = '$fileName.';
    try {
      for (final entity in directory.listSync()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name == '$fileName.lock' ||
            (name.startsWith(prefix) && name.endsWith('.tmp'))) {
          entity.deleteSync();
        }
      }
    } catch (error) {
      addLog(
        .warning,
        '清理旧账号临时文件失败：${removeNewlines('$error')}',
        tag: 'Account',
      );
    }
  }

  /// 在进程锁内执行 [body]，并把盘上最新的账号态交给它
  ///
  /// 进锁后重新 [load]，不要拿调用方手里的内存快照；
  /// **body 里不要发网络请求**，等锁上限压在 1.5 s，小于云服务等令牌的 4 s 预算
  static Future<T> locked<T>(
    FutureOr<T> Function(StoredAccount? disk) body, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) => ProcessFileLock.run(lockPath, () {
    final disk = load();
    return body(disk);
  }, timeout: timeout);

  static StoredAccount? load() {
    final file = File(filePath);
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return null;
      final json = decoded.cast<String, dynamic>();
      final account = StoredAccount.fromJson(json);
      // 解密失败（安全存储的 key 换了 / 应用标识变过）就是这份凭证废了，
      // 按未登录处理：不能把密文原样留下，否则状态显示「已登录」但每次请求都 401
      final refresh = _restore(
        account.refreshToken,
        json['refreshTokenEncrypted'] == true,
      );
      final pending = _restore(
        account.pendingRefreshToken,
        json['pendingRefreshTokenEncrypted'] == true,
      );
      final access = _restore(
        account.accessToken,
        json['accessTokenEncrypted'] == true,
      );
      final refreshLost =
          (account.refreshToken?.isNotEmpty ?? false) && refresh == null;
      final accessLost =
          (account.accessToken?.isNotEmpty ?? false) && access == null;
      final pendingLost =
          (account.pendingRefreshToken?.isNotEmpty ?? false) && pending == null;
      return account
          .copyWith(
            refreshToken: refresh,
            clearRefreshToken: refreshLost,
            pendingRefreshToken: pending,
            clearPendingRefresh: pendingLost,
          )
          .copyWith(
            accessToken: access,
            accessTokenExpiresAt: account.accessTokenExpiresAt,
            clearAccessToken: accessLost,
          )
          .copyWith(
            lanlinkToken: _restore(
              account.lanlinkToken,
              json['lanlinkTokenEncrypted'] == true,
            ),
          )
          .copyWith(
            // 会话片段里的恢复令牌也是秘密，同一套解密
            multiplayerSession: account.multiplayerSession?.copyWith(
              resumeToken: _restore(
                account.multiplayerSession?.resumeToken,
                json['multiplayerResumeTokenEncrypted'] == true,
              ),
            ),
          );
    } catch (error) {
      // 只记异常类型与位置：jsonDecode 的 message 里带原文片段，账号 JSON 是单行，
      // 整份（含 token）会跟着进日志，而日志是可导出 / 分享的
      addLog(
        .warning,
        '账号态读取失败（${error.runtimeType}），按未登录处理',
        tag: 'Account',
      );
      return null;
    }
  }

  /// 账号文件最后修改时间；文件不在给 null（跨进程判「对方改过没有」用）
  static DateTime? lastModified() {
    final file = File(filePath);
    if (!file.existsSync()) return null;
    try {
      return file.lastModifiedSync();
    } catch (_) {
      return null;
    }
  }

  /// 账号文件原始内容快照；区分「不存在」与「瞬时读取失败」
  ///
  /// Linux / tmpfs / 部分文件系统的 mtime 精度可能只有秒级，同一秒内另一个进程
  /// 轮换等长 refresh token 时只看 lastModified 会漏判，直接比对原始文件内容最稳；
  /// Windows 跨进程替换或短暂占用时读失败不能当成「已登出」，否则会误清内存会话。
  static ({AccountSnapshotStatus status, String? content}) readSnapshot() {
    final file = File(filePath);
    if (!file.existsSync()) {
      return (status: AccountSnapshotStatus.missing, content: null);
    }
    try {
      return (
        status: AccountSnapshotStatus.present,
        content: file.readAsStringSync(),
      );
    } on FileSystemException catch (e) {
      // existsSync 与 readAsStringSync 之间文件刚被删：才按缺失处理
      if (!file.existsSync()) {
        return (status: AccountSnapshotStatus.missing, content: null);
      }
      addLog(.warning, '读取账号文件快照失败（可能正被另一进程替换）：${e.message}', tag: 'Account');
      return (status: AccountSnapshotStatus.unreadable, content: null);
    } catch (_) {
      return (status: AccountSnapshotStatus.unreadable, content: null);
    }
  }

  /// 兼容旧调用：读取成功返回内容，缺失或失败返回 null
  static String? contentSnapshot() => readSnapshot().content;

  /// 写账号态；返回 false 表示没写进盘（调用方要按失败处理，不能假装成功）
  ///
  /// [tokenOwner] 只有「刚刷新完、手里就是最新 refresh token」的调用方才传 true。
  /// 其它调用方（存联机令牌 / 会话）拿的可能是过期内存快照：写之前先看盘上是否
  /// 已被另一个进程轮换过，轮换过就采用盘上的凭证，只改自己那一项，别把别人刚换的盖回去
  static bool save(StoredAccount account, {bool tokenOwner = false}) {
    final target = File(filePath);
    try {
      var payload = account;
      if (!tokenOwner) {
        final disk = load();
        if (disk != null && disk.isLoggedIn && disk.refreshToken != account.refreshToken) {
          addLog(
            .info,
            '盘上的登录凭证更新过（另一个进程刷新的），这次写回采用盘上那份',
            tag: 'Account',
          );
          payload = account.copyWith(
            refreshToken: disk.refreshToken,
            pendingRefreshKey: disk.pendingRefreshKey,
            pendingRefreshToken: disk.pendingRefreshToken,
            pendingRefreshAt: disk.pendingRefreshAt,
            clearPendingRefresh: !disk.hasPendingRefresh,
          );
        }
      }
      final directory = Directory(p.dirname(filePath));
      if (!directory.existsSync()) directory.createSync(recursive: true);

      final refresh = _protect(payload.refreshToken);
      final access = _protect(payload.accessToken);
      final pending = _protect(payload.pendingRefreshToken);
      final lanlink = _protect(payload.lanlinkToken);
      final session = payload.multiplayerSession;
      final resume = _protect(session?.resumeToken);
      final stored = payload.copyWith(
        accessToken: access.value,
        refreshToken: refresh.value,
        pendingRefreshToken: pending.value,
        lanlinkToken: lanlink.value,
        multiplayerSession: session?.copyWith(resumeToken: resume.value),
      );

      final json = stored.toJson()
        ..['refreshTokenEncrypted'] = refresh.encrypted
        ..['accessTokenEncrypted'] = access.encrypted
        ..['pendingRefreshTokenEncrypted'] = pending.encrypted
        ..['lanlinkTokenEncrypted'] = lanlink.encrypted
        ..['multiplayerResumeTokenEncrypted'] = resume.encrypted;

      // 临时文件名带 pid：两个进程同时写时不会互相盖掉对方的半成品
      final temporary = File('$filePath.$pid.tmp');
      temporary.writeAsStringSync(jsonEncode(json), flush: true);
      try {
        // Dart 在 Windows 上 rename 是替换语义，不要先 delete：
        // 删完到改名之间被杀，下次启动就读不到账号了
        temporary.renameSync(filePath);
      } on FileSystemException {
        if (target.existsSync()) target.deleteSync();
        temporary.renameSync(filePath);
      }
      return true;
    } catch (error) {
      addLog(.error, '账号态写入失败：${removeNewlines('$error')}', tag: 'Account');
      try {
        final temporary = File('$filePath.$pid.tmp');
        if (temporary.existsSync()) temporary.deleteSync();
      } catch (_) {
        // 临时文件清不掉只能留着，不影响本次结果
      }
      return false;
    }
  }

  static void clear() {
    try {
      final file = File(filePath);
      if (file.existsSync()) file.deleteSync();
      // 登出后盘上不能还留一份带 token 的临时文件
      final temporary = File('$filePath.$pid.tmp');
      if (temporary.existsSync()) temporary.deleteSync();
    } catch (error) {
      addLog(.warning, '账号态清除失败：${removeNewlines('$error')}', tag: 'Account');
    }
    // 升级前留在外部目录里的旧账号文件也要一起清掉，别让登出后还留着一份凭证
    if (Platform.isAndroid) {
      try {
        final legacy = File(legacyFilePath);
        if (legacy.existsSync()) legacy.deleteSync();
        _deleteLegacyScratchFiles(legacyFilePath);
      } catch (error) {
        addLog(
          .warning,
          '旧账号文件清除失败：${removeNewlines('$error')}',
          tag: 'Account',
        );
      }
    }
  }

  /// 按需加密，并**明确记下这一份到底加没加密**
  ///
  /// 不能靠 `TokenEncryptor.isEncrypted` 事后猜：那个判据是「base64 可解 +
  /// 长度是 16 的倍数」，而**十六进制形态的 refresh token 必然命中**
  /// （64 位十六进制 → 48 字节 → 48 % 16 == 0）⇒ 明文会被误判成密文，
  /// 在安全存储不可用的机器上被当成「解不开的密文」**直接丢弃**、登录态存不住
  static ({String? value, bool encrypted}) _protect(String? value) {
    if (value == null || value.isEmpty) return (value: value, encrypted: false);
    // 安全存储可用时一律加密：不能靠「看起来像不像密文」判断 ——
    // 64 位十六进制的 refresh token 恰好命中 isEncrypted 的启发式，会被明文落盘
    if (!TokenEncryptor.isAvailable) return (value: value, encrypted: false);
    try {
      return (value: TokenEncryptor.encryptToken(value), encrypted: true);
    } catch (_) {
      return (value: value, encrypted: false);
    }
  }

  /// 按存下来的标记还原：没标记（老文件 / 明文）就原样用
  static String? _restore(String? value, bool encrypted) {
    if (value == null || value.isEmpty || !encrypted) return value;
    try {
      return TokenEncryptor.decryptToken(value);
    } catch (error) {
      // 真加密过却解不开：多半是安全存储的 key 换了（应用标识变过），
      // 这份密文已经没用，按未登录处理
      addLog(
        .warning,
        '已保存的登录凭证解不开，按未登录处理：${removeNewlines('$error')}',
        tag: 'Account',
      );
      return null;
    }
  }
}
