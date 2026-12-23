import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_cloud_save_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_binding_store.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_sources.dart';
import 'package:copper_launcher/domain/cloud/mod_fill_runner.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_state.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/process_lock.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

export 'package:copper_launcher/domain/cloud/cloud_binding_store.dart';


part 'cloud_save_models.dart';
part 'cloud_save_upload.dart';
part 'cloud_save_restore.dart';

/// 云存档的编排层：本地云包（`CloudArchive`）↔ MDTBBS 云存档接口
///
/// 同步单元是**数据目录**：一个数据目录一个槽位，槽位名默认「设备名 · 游戏版本」
/// 槽位 id 会在本地按数据目录记一份，用户改了槽位名也不会走丢、不会重复建
class CloudSaveService {
  CloudSaveService._();

  static const bindingFileName = 'mdtbbs_cloud_slots.json';

  /// 本地云存档状态变更序号：开关切换、绑定/解绑、上传/恢复、删槽落盘时递增，
  /// 供主页云存档卡片等 UI 即时刷新，避免停留在 90s 旧缓存里
  static final ValueNotifier<int> stateRevision = ValueNotifier<int>(0);

  static void _notifyStateChanged() {
    stateRevision.value++;
  }

  /// 用例可指定目录，默认数据根
  @visibleForTesting
  static String? directoryOverride;

  static String get _root => directoryOverride ?? AppPaths.copperLauncher;

  static String get _bindingPath => p.join(_root, bindingFileName);

  /// 云包与临时文件都放这里
  ///
  /// **不能放进游戏数据目录**：Steam 云对 `saves/`、`maps/`、`mods` 等的规则是 `*`，
  /// 临时文件也会被传上去占配额
  static String get tempDirPath => p.join(_root, 'tmp');

  /// 「恢复」前的本机备份放这里，同样**不在游戏数据目录里**
  static String get backupDirPath => p.join(_root, 'cloud-backups');

  /// 清单哈希缓存（按大小与修改时间复用 sha256，见 `CloudHashCache`）
  static String get hashCachePath => p.join(_root, 'cloud-manifest-cache.json');

  /// 备份文件名前缀（清理旧备份时按它认人）
  static const backupFilePrefix = 'cloud-backup-';

  /// 备份只留最近这么多份：每次恢复留一份会一直涨
  static const backupKeep = 5;

  /// 用例可指定账号，避免依赖真实登录
  @visibleForTesting
  static String? accountOverride;

  /// 当前账号 subject；没有登录 / 还没读到资料时为 null
  static String? get currentAccountId {
    final override = accountOverride;
    if (override != null && override.trim().isNotEmpty) return override.trim();
    final subject = AccountManager.instance.subject?.trim();
    return (subject == null || subject.isEmpty) ? null : subject;
  }

  /// 云操作前确保能拿到账号；取不到就返回 null，调用方拒绝操作
  static Future<String?> _resolveAccountId() async {
    final override = accountOverride;
    if (override != null && override.trim().isNotEmpty) return override.trim();
    final accounts = AccountManager.instance;
    await accounts.ensureRestored();
    if (!accounts.isLoggedIn) return null;
    var subject = accounts.subject?.trim();
    if (subject == null || subject.isEmpty) {
      try {
        await accounts.loadAccount();
      } catch (_) {}
      subject = accounts.subject?.trim();
    }
    return (subject == null || subject.isEmpty) ? null : subject;
  }

  static CloudBindingStore _loadStore() => CloudBindingStore.load(_bindingPath);

  static void _saveStore(CloudBindingStore store) {
    store.save(_bindingPath);
    _notifyStateChanged();
  }

  static String get _bindingLockPath => '$_bindingPath.lock';

  /// 绑定文件的读-改-写事务：拿进程锁 → 读最新的盘上状态 → 改 → 写回
  ///
  /// UI 与无界面云服务都会写这份文件；不锁的话两边各自「读一次、改、整份覆盖」
  /// 会互相丢掉对方的绑定与 owner
  static Future<T> _withStore<T>(
    FutureOr<T> Function(CloudBindingStore store) action,
  ) => ProcessFileLock.run(_bindingLockPath, () async {
    final store = _loadStore();
    final result = await action(store);
    _saveStore(store);
    return result;
  });

  /// 本机同步单元：默认 / 隔离实例 / 外置目录
  static String profileIdOf(Mindustry version) => localProfileIdOf(version);

  /// 这个数据目录当前属于哪个账号；null = 未占用
  static String? ownerOf(Mindustry version) =>
      _loadStore().ownerOf(profileIdOf(version));

  static bool isLocked(Mindustry version) {
    final account = currentAccountId;
    final owner = ownerOf(version);
    return account != null && owner != null && owner != account;
  }

  static final RegExp _slotTailPattern = RegExp(
    r'(?: \[(?:(?:pc·)?jar(?:\+copper)?|apk)\])?(?: #[0-9a-fA-F]{8})?$',
    caseSensitive: false,
  );

  static final RegExp _slotFormatPattern = RegExp(
    r' \[(pc·)?(jar|apk)(\+copper)?\](?: #[0-9a-fA-F]{8})?$',
    caseSensitive: false,
  );

  static String _stripSlotTail(String name) =>
      name.replaceFirst(_slotTailPattern, '').trim();

  static String _slotFormatTagOf(CloudGameInfo game) {
    final format = game.bodyFormat;
    if (format == null) return '';
    if (format == GameBodyFormat.jar && game.requiresCopperLoader) {
      return ' [jar+copper]';
    }
    if (format == GameBodyFormat.jar && game.isDesktopOrigin) {
      return ' [pc·jar]';
    }
    return ' [${format.wire}]';
  }

  /// 槽位名：非默认 `设备 · release · boundTag [apk|jar|pc·jar|jar+copper] #短码`；
  /// 默认 `设备 · 默认存档 [apk|jar|pc·jar|jar+copper] #短码`
  ///
  /// 当 [CloudGameInfo.bodyFormat] 为 null（旧数据或未指定格式）时不附加格式尾标，保持向后兼容
  static String slotNameFor({
    required String deviceName,
    required CloudGameInfo game,
    String? boundTag,
    bool isDefault = false,
    String? signatureShort,
  }) {
    final release = game.release.isNotEmpty ? game.release : game.tag;
    final tag = (boundTag == null || boundTag.trim().isEmpty)
        ? ''
        : ' · ${boundTag.trim()}';
    final base = isDefault
        ? '$deviceName · 默认存档'
        : '$deviceName · $release$tag';
    final formatTag = _slotFormatTagOf(game);
    final shortTag = (signatureShort == null || signatureShort.isEmpty)
        ? ''
        : ' #$signatureShort';
    final suffix = '$formatTag$shortTag';
    final name = '$base$suffix';
    if (name.length <= 100) return name;
    final keep = 100 - suffix.length;
    if (keep <= 0) return name.substring(0, 100);
    return '${base.substring(0, keep)}$suffix';
  }

  /// 从槽位名解析本体文件类型标记（`[jar]` / `[pc·jar]` / `[apk]` / `[jar+copper]`）；未标记返回 null
  static GameBodyFormat? bodyFormatOfSlotName(String name) {
    final match = _slotFormatPattern.firstMatch(name.trim());
    if (match == null) return null;
    return GameBodyFormat.tryParse(match.group(2));
  }

  /// 槽位名标记是否来自桌面端原版上传（`[pc·jar]`，不含移动端偏好）
  static bool isDesktopOriginOfSlotName(String name) {
    final match = _slotFormatPattern.firstMatch(name.trim());
    return match?.group(1) != null;
  }

  /// 槽位名是否带有 CopperLoader 标记（`[jar+copper]`）
  static bool usesCopperLoaderOfSlotName(String name) {
    final match = _slotFormatPattern.firstMatch(name.trim());
    return match?.group(3) != null;
  }

  /// 云端槽位记录的本体文件类型：优先读快照元数据，其次读槽位名尾标
  static GameBodyFormat? bodyFormatOfSlot(CloudSaveSlot slot) =>
      slot.currentSnapshot?.game?.bodyFormat ?? bodyFormatOfSlotName(slot.name);

  /// 云端槽位是否由桌面端原版标记（`[pc·jar]`，移动端拉取时应推荐 APK）
  static bool isDesktopOriginOfSlot(CloudSaveSlot slot) =>
      isDesktopOriginOfSlotName(slot.name);

  /// 云端槽位是否标记为 CopperLoader 实例
  static bool usesCopperLoaderOfSlot(CloudSaveSlot slot) =>
      usesCopperLoaderOfSlotName(slot.name);

  /// 跨设备上传时是否应该刷新云槽位的格式尾标（防止 PC `.jar` ↔ 手机 `.apk` 来回翻牌改名）
  ///
  /// 规则：
  /// - 仅更新已带格式尾标的槽位（兼容旧未标记槽位）；
  /// - CopperLoader 开关变化（强约束）无论桌面还是手机都要更新；
  /// - 非 CopperLoader 时，桌面端绝不覆盖移动端写好的 `[apk]` / `[jar]` 偏好；
  /// - 移动端在槽位原为 `[pc·jar]`（首次写入移动偏好）或本机主动转换类型时更新尾标。
  static bool shouldUpdateSlotFormatTag({
    required String existingSlotName,
    required GameBodyFormat localFormat,
    required bool localUsesCopperLoader,
    required bool isAndroid,
  }) {
    final existingFormat = bodyFormatOfSlotName(existingSlotName);
    if (existingFormat == null) return false;
    final existingCopper = usesCopperLoaderOfSlotName(existingSlotName);
    if (localUsesCopperLoader != existingCopper) return true;
    if (!isAndroid) {
      // 桌面端只能跑 .jar：非 CopperLoader 变更时绝不冲掉移动端偏好
      return false;
    }
    final existingDesktopOrigin = isDesktopOriginOfSlotName(existingSlotName);
    return existingDesktopOrigin || existingFormat != localFormat;
  }

  /// 这个槽位名是不是「默认存档」：默认存档的名字里 release 那一段固定是 `默认存档`
  ///
  /// 只认整段相等（设备名 / 标签里恰好吃包含这四个字的不算），比 `contains` 稳
  static bool isDefaultSlotName(String name) {
    final withoutTail = _stripSlotTail(name);
    final parts = withoutTail.split(' · ');
    if (parts.length < 2) return false;
    return parts[1].trim() == '默认存档';
  }

  /// 绑定里记的 profile 种类：由 profile id 反推，别再按「是否隔离」猜
  static String profileKindOf(String profile) {
    if (profile == 'default') return 'default';
    if (profile.startsWith('external:')) return 'external';
    return 'instance';
  }

  /// 同一份数据目录是不是已经被另一个 profile 绑过
  ///
  /// 身份键是 `instance:<版本 id>`，不是数据目录：同一个 tag 装两次 / 重新导入目录
  /// 会出现两个 profile 指向同一份数据，绑定与 owner 锁各算各的（owner 锁等于分家）
  static String? conflictingProfileOf(
    String account,
    String profile,
    String dataPath,
  ) {
    final target = _normalize(dataPath);
    for (final entry in _loadStore().profilesOf(account).entries) {
      if (entry.key == profile) continue;
      final path = entry.value.dataPath;
      if (path == null) continue;
      if (_normalize(path) == target) return entry.key;
    }
    return null;
  }

  /// 从云端槽位名里解出 `boundTag`；默认存档 / 旧命名返回 null
  static String? boundTagOfSlotName(String name) {
    final withoutTail = _stripSlotTail(name);
    final parts = withoutTail.split(' · ');
    if (parts.length < 3) return null;
    final tag = parts.sublist(2).join(' · ').trim();
    return tag.isEmpty ? null : tag;
  }

  /// 采用云端标签：把本机隔离实例的 tag / 文件夹改成云端 `boundTag`
  ///
  /// 云槽位名、云签名、slotId 都不动；失败抛 [StateError]，调用方不要继续拉取
  static Future<void> adoptCloudTag(Mindustry version, String cloudTag) async {
    final tag = cloudTag.trim();
    if (tag.isEmpty || tag == version.tag) return;
    final error = WindowsFileNameValidator.tagValidate(tag);
    if (error != null) throw StateError('云端标签不能用作版本名：$error');

    final fold = config.versionOptions.versionFolds.firstWhere(
      (fold) => fold.versions.contains(version),
      orElse: () => VersionFold(tag: '', path: '', versions: []),
    );
    if (fold.versions.any((other) => other != version && other.tag == tag)) {
      throw StateError('本机已有同名版本「$tag」，不能直接采用云端标签');
    }

    final oldFolder = version.foldPath;
    final newFolder = p.join(version.resolvedPath, tag);
    if (oldFolder != newFolder && Directory(oldFolder).existsSync()) {
      if (Directory(newFolder).existsSync()) {
        throw StateError('目标版本文件夹已存在：$newFolder');
      }
      await Directory(oldFolder).rename(newFolder);
      final bodyPath = version.resolvedJarPath;
      if (p.isWithin(oldFolder, bodyPath)) {
        version.jarPath = AppPaths.toStoredPath(
          p.join(newFolder, p.relative(bodyPath, from: oldFolder)),
        );
      }
    }

    version.tag = tag;
    await config.save();
    addLog(.info, '采用云端标签，本机版本改名为 [$tag]', tag: 'Cloud');
  }

  /// 采用本地标签：把云端槽位名改成当前实例 tag；云签名与 slotId 不变
  static Future<void> renameCloudSlotToLocalTag({
    required String accessToken,
    required String slotId,
    required Mindustry version,
    CancelToken? cancelToken,
  }) async {
    final signature = cloudSignatureForSlot(slotId);
    final name = slotNameFor(
      deviceName: deviceName,
      game: CloudGameInfo.fromVersion(version),
      boundTag: version.tag,
      signatureShort: cloudSignatureShort(signature),
    );
    await MdtbbsCloudSaveApi.renameSlot(
      accessToken: accessToken,
      slotId: slotId,
      name: name,
      cancelToken: cancelToken,
    );
    addLog(.info, '采用本地标签，云端槽位改名为 [$name]', tag: 'Cloud');
  }

  /// 设备名：槽位命名与「另一台设备传的」提示用
  static String get deviceName {
    final host = Platform.localHostname.trim();
    // Android 上常是 localhost，那种情况退回系统名
    if (host.isEmpty || host.toLowerCase() == 'localhost') {
      return Platform.operatingSystem;
    }
    return host;
  }

  /// 找这个数据目录**已有**的云端槽位；找不到给 null，**不创建、不按名字认领**
  static Future<CloudSaveSlot?> findSlot({
    required String accessToken,
    required Mindustry version,
    String? deviceName,
    CancelToken? cancelToken,
  }) async {
    final account = await _resolveAccountId();
    if (account == null) return null;

    final profile = profileIdOf(version);
    final store = _loadStore();
    final owner = store.ownerOf(profile);
    if (owner != null && owner != account) {
      addLog(
        .info,
        '云存档 [${version.tag}] 被账号 $owner 占用，当前账号不能操作',
        tag: 'Cloud',
      );
      return null;
    }
    final state = store.stateOf(account, profile);
    if (state == null || state.slotId.isEmpty) return null;

    try {
      final slot = await MdtbbsCloudSaveApi.slot(
        accessToken: accessToken,
        slotId: state.slotId,
        cancelToken: cancelToken,
      );
      // 顺手刷新缓存里的 dataPath（tag 改名 / 数据目录搬迁后仍能显示对）
      if (state.dataPath != version.dataPath) {
        await _withStore((fresh) {
          final current = fresh.stateOf(account, profile);
          if (current != null) {
            fresh.putState(
              account,
              profile,
              current.copyWith(dataPath: version.dataPath),
            );
          }
        });
      }
      return slot;
    } on MdtbbsException catch (error) {
      if (error.statusCode == 404 || error.statusCode == 403) {
        // 不删、不按名字认领；只标 stale，等用户选
        if (!state.stale) {
          await _withStore((fresh) {
            final current = fresh.stateOf(account, profile);
            if (current != null) {
              fresh.putState(account, profile, current.copyWith(stale: true));
            }
          });
        }
        addLog(.warning, '云存档绑定已失效（${error.statusCode}），等待用户处理', tag: 'Cloud');
        return null;
      }
      rethrow;
    }
  }

  /// 账号下所有槽位（把分页拉全）
  static Future<List<CloudSaveSlot>> allSlots({
    required String accessToken,
    CancelToken? cancelToken,
  }) async {
    final slots = <CloudSaveSlot>[];
    String? cursor;
    do {
      final page = await MdtbbsCloudSaveApi.listSlots(
        accessToken: accessToken,
        cursor: cursor,
        cancelToken: cancelToken,
      );
      slots.addAll(page.slots);
      cursor = page.nextCursor;
    } while (cursor != null && cursor.isNotEmpty);
    return slots;
  }

  /// 把当前账号的数据目录绑到指定槽位（供拉取 / 上传在完成对话框后调用）
  ///
  /// [slotName] 给了就能拦住「默认存档绑到实例槽位」：默认存档只对应默认槽位，
  /// 绑错会让两份存档共用同一个 profile
  static Future<void> bindSlot(
    Mindustry version,
    String slotId, {
    String? slotName,
  }) async {
    final account = currentAccountId;
    if (account == null) return;
    final profile = profileIdOf(version);
    // 先算一次（事务里还会用最新的盘上状态再校验一次）
    final conflict = conflictingProfileOf(account, profile, version.dataPath);
    if (conflict != null) {
      throw MdtbbsException(
        message:
            '同一份数据目录已经被另一个版本（$conflict）绑过云存档；'
            '先解绑那个版本，或给这个版本打开隔离数据目录',
      );
    }
    final isDefault = profile == 'default';
    if (isDefault && slotName != null && !isDefaultSlotName(slotName)) {
      throw const MdtbbsException(
        message: '默认存档只能绑默认存档槽位；这个槽位属于某个隔离实例',
      );
    }
    final signature = cloudSignatureForSlot(slotId);
    await _withStore((store) {
      final owner = store.ownerOf(profile);
      if (owner != null && owner != account) {
        throw CloudProfileLockedException(owner, localProfileId: profile);
      }
      store.putState(
      account,
      profile,
      CloudSyncState(
        slotId: slotId,
        cloudSignature: signature,
        boundTag: isDefault ? null : version.tag,
        cloudTag: isDefault ? null : version.tag,
        slotName: slotNameFor(
          deviceName: deviceName,
          game: CloudGameInfo.fromVersion(version),
          boundTag: version.tag,
          isDefault: isDefault,
          signatureShort: cloudSignatureShort(signature),
        ),
        baseline: false,
        profileKind: profileKindOf(profile),
        release: version.release,
        build: version.versionNumber ?? version.releaseInt,
        isBe: version.isBe,
        bodyFormat: version.bodyFormat,
        dataPath: version.dataPath,
        ),
      );
      store.setOwner(profile, account);
    });
  }

  /// 版本在本机转换了本体文件类型（`.jar` ↔ `.apk`）后，同步刷新本地绑定里的 `bodyFormat`
  static Future<void> updateLocalBodyFormat(Mindustry version) async {
    final account = currentAccountId;
    if (account == null) return;
    final profile = profileIdOf(version);
    await _withStore((store) {
      final current = store.stateOf(account, profile);
      if (current == null || current.bodyFormat == version.bodyFormat) return;
      store.putState(
        account,
        profile,
        current.copyWith(bodyFormat: version.bodyFormat),
      );
    });
  }

  /// 解绑当前数据目录（只删本机绑定，不动云端 / 本机存档）
  static Future<void> unbind(Mindustry version) async {
    final account = currentAccountId;
    if (account == null) return;
    final profile = profileIdOf(version);
    await _withStore((store) {
      final owner = store.ownerOf(profile);
      if (owner != null && owner != account) {
        throw CloudProfileLockedException(owner, localProfileId: profile);
      }
      store.removeState(account, profile);
      store.clearOwner(profile);
    });
  }

  /// 把当前数据目录的 active owner 覆盖为当前账号
  static Future<void> takeover(Mindustry version) async {
    final account = currentAccountId;
    if (account == null) return;
    final profile = profileIdOf(version);
    await _withStore((store) {
      final owner = store.ownerOf(profile);
      if (owner != null && owner != account) {
        // 原 owner 的绑定保留为 dormant；只改归属
        store.setOwner(profile, account);
        addLog(.info, '云存档归属改为账号 $account（原 $owner）', tag: 'Cloud');
      }
    });
  }

  /// 这份云存档在本机绑到了哪个 profile；没绑返回 null
  static String? profileIdBoundToSlot(String slotId) {
    final account = currentAccountId;
    if (account == null) return null;
    for (final entry in _loadStore().profilesOf(account).entries) {
      if (entry.value.slotId == slotId) return entry.key;
    }
    return null;
  }

  /// 某个 profile 对应的本机版本；default 取第一个未隔离版本
  static Mindustry? versionOfProfile(String profileId) {
    for (final fold in config.versionOptions.versionFolds) {
      for (final version in fold.versions) {
        if (profileIdOf(version) == profileId) return version;
      }
    }
    return null;
  }

  /// 丢弃一个失效 profile 的绑定（实例已经不在了）
  static Future<void> discardProfileBinding(String profileId) async {
    final account = currentAccountId;
    if (account == null) return;
    await _withStore((store) {
      store.removeState(account, profileId);
      store.clearOwner(profileId);
    });
  }

  /// 槽位名里的发布号
  ///
  /// 名字是 `设备名 · release[ · boundTag][ [jar|apk]] #短码`，默认存档是 `设备名 · 默认存档 #短码`；
  /// 末尾是标签不是发布号，设备名本身也可能带分隔符，
  /// 所以在第 1 段之后找第一个像发布号的
  static String releaseFromSlotName(String name) {
    final withoutTail = _stripSlotTail(name);
    final parts = [
      for (final part in withoutTail.split(' · '))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    if (parts.length <= 1) return withoutTail;
    for (var index = 1; index < parts.length; index++) {
      if (_looksLikeRelease(parts[index])) return parts[index];
    }
    return parts[1];
  }

  /// `v160.5` / `160.5` / BE 的 `27898` 这类发布号
  static bool _looksLikeRelease(String text) =>
      RegExp(r'^v?\d+(\.\d+)*$').hasMatch(text.toLowerCase());

  /// 取当前绑定槽位；没有绑定时只有 [allowCreate] 才建新槽
  ///
  /// 自动同步不允许建槽；手动上传 / 显式新建才允许
  static Future<CloudSaveSlot> resolveSlot({
    required String accessToken,
    required Mindustry version,
    String? deviceName,
    bool allowCreate = true,
    CancelToken? cancelToken,
  }) async {
    final account = await _resolveAccountId();
    if (account == null) {
      throw const CloudBindingRequiredException('未登录 BBS，无法操作云存档');
    }
    final profile = profileIdOf(version);
    final store = _loadStore();
    final owner = store.ownerOf(profile);
    if (owner != null && owner != account) {
      throw CloudProfileLockedException(owner, localProfileId: profile);
    }

    final state = store.stateOf(account, profile);
    if (state != null) {
      try {
        return await MdtbbsCloudSaveApi.slot(
          accessToken: accessToken,
          slotId: state.slotId,
          cancelToken: cancelToken,
        );
      } on MdtbbsException catch (error) {
        if (error.statusCode == 404 || error.statusCode == 403) {
          await _withStore((fresh) {
            final current = fresh.stateOf(account, profile);
            if (current != null) {
              fresh.putState(account, profile, current.copyWith(stale: true));
            }
          });
          throw const CloudBindingRequiredException('云存档绑定已失效，先重新选择槽位');
        }
        rethrow;
      }
    }

    if (!allowCreate) {
      throw const CloudBindingRequiredException('还没有绑定云存档');
    }

    final name = deviceName ?? CloudSaveService.deviceName;
    final isDefault = profile == 'default';
    final baseName = slotNameFor(
      deviceName: name,
      game: CloudGameInfo.fromVersion(version),
      boundTag: version.tag,
      isDefault: isDefault,
    );
    final created = await MdtbbsCloudSaveApi.createSlot(
      accessToken: accessToken,
      name: baseName,
      cancelToken: cancelToken,
    );
    final signature = cloudSignatureForSlot(created.id);
    final short = cloudSignatureShort(signature);
    var slotName = baseName;
    try {
      final withShort = slotNameFor(
        deviceName: name,
        game: CloudGameInfo.fromVersion(version),
        boundTag: version.tag,
        isDefault: isDefault,
        signatureShort: short,
      );
      await MdtbbsCloudSaveApi.renameSlot(
        accessToken: accessToken,
        slotId: created.id,
        name: withShort,
        cancelToken: cancelToken,
      );
      slotName = withShort;
    } catch (error) {
      addLog(.warning, '槽位名补短码失败：${removeNewlines('$error')}', tag: 'Cloud');
    }

    await _withStore((fresh) {
      fresh.putState(
        account,
        profile,
        CloudSyncState(
          slotId: created.id,
          cloudSignature: signature,
          boundTag: isDefault ? null : version.tag,
          cloudTag: isDefault ? null : version.tag,
          slotName: slotName,
          baseline: false,
          profileKind: profileKindOf(profile),
          release: version.release,
          build: version.versionNumber ?? version.releaseInt,
          isBe: version.isBe,
          bodyFormat: version.bodyFormat,
          dataPath: version.dataPath,
        ),
      );
      fresh.setOwner(profile, account);
    });
    return created;
  }

  static Future<CloudSaveQuota> quota({
    required String accessToken,
    CancelToken? cancelToken,
  }) => MdtbbsCloudSaveApi.quota(
    accessToken: accessToken,
    cancelToken: cancelToken,
  );

  static Future<CloudSaveSnapshotPage> snapshots({
    required String accessToken,
    required String slotId,
    CancelToken? cancelToken,
  }) => MdtbbsCloudSaveApi.listSnapshots(
    accessToken: accessToken,
    slotId: slotId,
    cancelToken: cancelToken,
  );


  /// 测试用：替换「给私有模组查下载来源」这一步（默认联网查 GitHub）
  static Future<CloudModSources> Function({
    required Iterable<CloudModEntry> mods,
  })?
  debugClassifySourcesOverride;

  static Future<CloudSaveUploadResult> upload({
    required String accessToken,
    required Mindustry version,
    String? deviceName,
    CloudSaveUploadReason reason = CloudSaveUploadReason.manual,
    CloudSaveConflictPolicy conflictPolicy = CloudSaveConflictPolicy.normal,
    String? confirmCurrentSnapshotId,
    bool includePreviews = false,
    bool includeModBytes = false,
    bool Function(CloudModEntry mod)? includeBytesWhen,
    bool allowCreateSlot = true,
    void Function(String status)? onStatus,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) => _CloudSaveUpload.upload(
    accessToken: accessToken,
    version: version,
    deviceName: deviceName,
    reason: reason,
    conflictPolicy: conflictPolicy,
    confirmCurrentSnapshotId: confirmCurrentSnapshotId,
    includePreviews: includePreviews,
    includeModBytes: includeModBytes,
    includeBytesWhen: includeBytesWhen,
    allowCreateSlot: allowCreateSlot,
    onStatus: onStatus,
    onSendProgress: onSendProgress,
    cancelToken: cancelToken,
  );

  static String uploadIdempotencyKey({
    required String slotId,
    required String? baseSnapshotId,
    required String deviceName,
    required CloudSaveUploadReason reason,
    required String contentSha256,
    required bool manifestMode,
  }) => _CloudSaveUpload.uploadIdempotencyKey(
    slotId: slotId,
    baseSnapshotId: baseSnapshotId,
    deviceName: deviceName,
    reason: reason,
    contentSha256: contentSha256,
    manifestMode: manifestMode,
  );

  static String get uploadMarkerPath => _CloudSaveUpload.uploadMarkerPath;

  static void cleanupUploadLeftovers() =>
      _CloudSaveUpload.cleanupUploadLeftovers();

  static Future<CloudImportReport> download({
    required String accessToken,
    required Mindustry version,
    required String slotId,
    required String snapshotId,
    CloudImportMode mode = CloudImportMode.overwrite,
    HttpStatusCallback? onStatus,
    CancelToken? cancelToken,
  }) => _CloudSaveRestore.download(
    accessToken: accessToken,
    version: version,
    slotId: slotId,
    snapshotId: snapshotId,
    mode: mode,
    onStatus: onStatus,
    cancelToken: cancelToken,
  );

  static Future<CloudManifest?> manifestOfSnapshot({
    required String accessToken,
    required String slotId,
    required String snapshotId,
    CancelToken? cancelToken,
  }) => _CloudSaveRestore.manifestOfSnapshot(
    accessToken: accessToken,
    slotId: slotId,
    snapshotId: snapshotId,
    cancelToken: cancelToken,
  );

  static Future<CloudSaveRestoreResult> restore({
    required String accessToken,
    required Mindustry version,
    required String slotId,
    required String snapshotId,
    void Function(String status)? onStatus,
    HttpStatusCallback? onProgress,
    CancelToken? cancelToken,
  }) => _CloudSaveRestore.restore(
    accessToken: accessToken,
    version: version,
    slotId: slotId,
    snapshotId: snapshotId,
    onStatus: onStatus,
    onProgress: onProgress,
    cancelToken: cancelToken,
  );

  static bool isSmallCloudFile({required int size}) =>
      _CloudSaveRestore.isSmallCloudFile(size: size);

  static Future<CloudUploadEstimate> estimateUpload(
    Mindustry version, {
    bool Function(CloudModEntry mod)? includeBytesWhen,
  }) => _CloudSaveRestore.estimateUpload(
    version,
    includeBytesWhen: includeBytesWhen,
  );

  static String backupDirPathFor(Mindustry version) =>
      _CloudSaveRestore.backupDirPathFor(version);

  static List<CloudBackupFile> backups(Mindustry version) =>
      _CloudSaveRestore.backups(version);

  static Future<CloudSaveRestoreResult> restoreBackup({
    required Mindustry version,
    required String backupPath,
  }) => _CloudSaveRestore.restoreBackup(
    version: version,
    backupPath: backupPath,
  );

  static Future<void> setSnapshotPinned({
    required String accessToken,
    required String slotId,
    required String snapshotId,
    required bool pinned,
    CancelToken? cancelToken,
  }) => _CloudSaveRestore.setSnapshotPinned(
    accessToken: accessToken,
    slotId: slotId,
    snapshotId: snapshotId,
    pinned: pinned,
    cancelToken: cancelToken,
  );

  static Future<void> deleteSlot({
    required String accessToken,
    required String slotId,
    CancelToken? cancelToken,
  }) async {
    await _CloudSaveRestore.deleteSlot(
      accessToken: accessToken,
      slotId: slotId,
      cancelToken: cancelToken,
    );
    _notifyStateChanged();
  }

  // ---- 本地绑定：数据目录 → 云端槽位 + 上次同步到哪儿 ----

  /// 开了云存档的数据目录清单（开关按**数据目录**存：同步单元就是它，
  /// 多个版本共用一份目录时天然共用这个开关，UI 按版本呈现）
  static String get enabledPath => p.join(_root, 'cloud-enabled.json');

  /// 绑定文件（`<数据根>/mdtbbs_cloud_slots.json`）：数据目录 → 云端槽位 + 上次同步到哪儿
  static String get bindingPath => _bindingPath;

  /// 这个版本当前使用的数据目录开没开云存档
  ///
  /// 总开关是前置条件；profile 按账号记，换账号不继承
  static bool isEnabled(Mindustry version) {
    final account = currentAccountId;
    if (account == null || !globallyEnabled) return false;
    final profile = profileIdOf(version);
    final owner = ownerOf(version);
    if (owner != null && owner != account) return false;
    return _loadEnabled().profilesOf(account).contains(profile);
  }

  /// 云存档总开关（账户 → 云存档那一页用的就是这个）
  static bool get globallyEnabled {
    final account = currentAccountId;
    if (account == null) return false;
    return _loadEnabled().globalOf(account);
  }

  /// 开关文件的读-改-写也要拿锁：UI 与无界面服务都会改它
  static String get _enabledLockPath => '$enabledPath.lock';

  /// 打开 / 关掉总开关（按当前账号）
  static Future<void> setGlobalEnabled(bool enabled) async {
    final account = currentAccountId;
    if (account == null) return;
    await ProcessFileLock.run(_enabledLockPath, () {
      final store = _loadEnabled();
      store.setGlobal(account, enabled);
      if (!enabled) store.clearProfiles(account);
      _saveEnabled(store);
    });
  }

  /// 开关：按当前账号 + profile 记；总开关关着时开不了
  static Future<bool> setEnabled(Mindustry version, bool enabled) async {
    final account = currentAccountId;
    if (account == null) return false;
    if (enabled && !globallyEnabled) return false;
    final profile = profileIdOf(version);
    final owner = ownerOf(version);
    if (enabled && owner != null && owner != account) return false;
    return ProcessFileLock.run<bool>(_enabledLockPath, () {
      final store = _loadEnabled();
      final changed = store.setProfile(account, profile, enabled);
      if (changed) _saveEnabled(store);
      return true;
    });
  }

  /// 有多少个版本共用这份数据目录（含自己）
  ///
  /// 开关按数据目录记 ⇒ 共用目录的版本共用同一个开关，UI 得把这件事说清楚
  static int versionsSharingDataPath(
    Mindustry version,
    Iterable<Mindustry> versions,
  ) {
    final path = _normalize(version.dataPath);
    var count = 0;
    for (final other in versions) {
      if (_normalize(other.dataPath) == path) count++;
    }
    return count;
  }

  /// 这个数据目录上次同步到哪儿；没记过给 null
  static CloudSyncState? localState(Mindustry version) {
    final account = currentAccountId;
    if (account == null) return null;
    return _loadStore().stateOf(account, profileIdOf(version));
  }

  /// 查询当前账号下该版本对应的隔离实例（`instance:<version.id>`）是否有保留的独立绑定
  ///
  /// 用于版本切回未隔离（默认存档）后，提示「之前保留的独立云存档仍在，开启隔离即可切回」
  static CloudSyncState? isolatedStateOf(Mindustry version) {
    final account = currentAccountId;
    if (account == null) return null;
    final id = version.id.trim();
    if (id.isEmpty) return null;
    return _loadStore().stateOf(account, 'instance:$id');
  }

  /// 现在处于什么状态（**纯函数**，不联网、不扫盘）
  static CloudSyncStatus statusOf({
    required CloudSaveSlot? slot,
    required CloudSyncState? state,
    required Map<String, String> localHashes,
  }) {
    if (slot == null) return CloudSyncStatus.noSlot;
    if (state != null && !state.hasBaseline) {
      return CloudSyncStatus.boundUnsynced;
    }

    final localChanged = state == null
        ? localHashes.isNotEmpty
        : !_sameHashes(localHashes, state.files);
    final remoteChanged = state == null
        ? slot.currentSnapshotId != null
        : slot.currentSnapshotId != null &&
              slot.currentSnapshotId != state.snapshotId;

    if (localChanged && remoteChanged) return CloudSyncStatus.conflicted;
    if (localChanged) return CloudSyncStatus.pendingUpload;
    if (remoteChanged) return CloudSyncStatus.pendingDownload;
    return CloudSyncStatus.upToDate;
  }

  /// 扫一遍本机清单（走哈希缓存）后给出完整判断；页面要显示「状态点」时用它
  ///
  /// 代价是一次扫描（真数据热扫约 0.67 s）；只要网络那半的便宜判断用
  /// [statusOf] + 只读槽位就够
  static Future<CloudSyncOutcome> syncStatus({
    required String accessToken,
    required Mindustry version,
    String? deviceName,
    bool includePreviews = false,
    CancelToken? cancelToken,
  }) async {
    final name = deviceName ?? CloudSaveService.deviceName;
    final slot = await findSlot(
      accessToken: accessToken,
      version: version,
      deviceName: name,
      cancelToken: cancelToken,
    );
    final cache = CloudHashCache.load(hashCachePath);
    final manifest = await CloudManifest.scan(
      version: version,
      deviceName: name,
      includePreviews: includePreviews,
      cache: cache,
    );
    cache.save();
    return outcomeOf(
      slot: slot,
      state: localState(version),
      manifest: manifest,
    );
  }

  /// 完整判断：状态 + 两侧各是什么 + 本机改了哪些文件
  ///
  /// **纯函数**（清单由调用方扫好）—— 与 [statusOf] 同一套判据，只是把界面要用的
  /// 上下文一起给出来；冲突时拿它拼「本机 vs 云上」的对照
  static CloudSyncOutcome outcomeOf({
    required CloudSaveSlot? slot,
    required CloudSyncState? state,
    required CloudManifest manifest,
  }) {
    final snapshot = slot?.currentSnapshot;
    return CloudSyncOutcome(
      status: statusOf(
        slot: slot,
        state: state,
        localHashes: manifest.fileHashes,
      ),
      local: _sideOfManifest(manifest),
      slot: slot,
      remote: snapshot == null ? null : _sideOfSnapshot(snapshot),
      changedFiles: _changedFiles(state?.files, manifest.fileHashes),
      hasBaseline: state?.hasBaseline ?? false,
    );
  }

  /// 本机这一侧：最新那份存档的地图 / 波次 / 时长，加清单合计
  static CloudSyncSide _sideOfManifest(CloudManifest manifest) {
    final newest = _newestSave(manifest);
    final save = _displayInfoOf(newest?.meta);
    return CloudSyncSide(
      deviceName: manifest.deviceName,
      mapName: save?.mapName,
      wave: save?.wave,
      playtimeSeconds: save?.playtimeSeconds,
      savedAt: newest?.savedAt,
      fileCount: manifest.includedFiles.length,
      totalBytes: manifest.totalIncludedBytes,
      modCount: manifest.mods.length,
    );
  }

  /// 云端 head 那一侧
  static CloudSyncSide _sideOfSnapshot(CloudSaveSnapshot snapshot) {
    final save = snapshot.save;
    return CloudSyncSide(
      deviceName: snapshot.deviceId,
      snapshotId: snapshot.id,
      revision: snapshot.revision,
      mapName: save?.mapName,
      wave: save?.wave,
      playtimeSeconds: save?.playtimeSeconds,
      createdAt: snapshot.createdAt,
      totalBytes: snapshot.size ?? 0,
      modCount: snapshot.mods?.count ?? 0,
    );
  }

  /// 本机最新那份存档：按游戏写在 meta 里的 `saved` 取最大，读不出时间的排最后
  static CloudFileEntry? _newestSave(CloudManifest manifest) {
    CloudFileEntry? newest;
    var newestAt = -1;
    for (final file in manifest.files) {
      if (file.category != CloudCategory.save) continue;
      final at = file.savedAt?.millisecondsSinceEpoch ?? 0;
      if (at < newestAt) continue;
      newest = file;
      newestAt = at;
    }
    return newest;
  }

  /// 与上次同步相比变了哪些文件（内容变了 / 新增 / 没了，已排序）；
  /// **没有可用的基线**（没记过，或记过但没逐文件哈希）时给空 —— 说不出「变了哪些」
  static List<String> _changedFiles(
    Map<String, String>? baseline,
    Map<String, String> current,
  ) {
    if (baseline == null || baseline.isEmpty) return const [];
    final changed = <String>[
      for (final entry in current.entries)
        if (baseline[entry.key] != entry.value) entry.key,
      for (final path in baseline.keys)
        if (!current.containsKey(path)) path,
    ];
    changed.sort();
    return changed;
  }

  /// 存档摘要（上传体里的 `save`，服务端列表与冲突对照都读它）
  ///
  /// 直接读 meta 原字段而不走 [CloudFileEntry.mapSave]：`MapSave` 会给缺失项填展示用的
  /// 「未知」，那个不该当成地图名发给服务端
  static CloudSaveDisplayInfo? _displayInfoOf(Map<String, dynamic>? meta) {
    if (meta == null) return null;
    final mapName = meta['mapname'];
    final wave = meta['wave'];
    final playtime = meta['playtime'];
    final info = CloudSaveDisplayInfo(
      mapName: mapName is String && mapName.isNotEmpty ? mapName : null,
      wave: wave is int && wave > 0 ? wave : null,
      playtimeSeconds: playtime is int && playtime > 0
          ? playtime ~/ 1000
          : null,
    );
    final empty =
        info.mapName == null &&
        info.wave == null &&
        info.playtimeSeconds == null;
    return empty ? null : info;
  }

  static bool _sameHashes(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static _EnabledStore _loadEnabled() {
    final file = File(enabledPath);
    if (!file.existsSync()) return _EnabledStore();
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return _EnabledStore();
      return _EnabledStore.fromJson(decoded.cast<String, dynamic>());
    } catch (error) {
      addLog(
        .warning,
        '云存档开关读取失败，按都没开处理：${removeNewlines('$error')}',
        tag: 'Cloud',
      );
      return _EnabledStore();
    }
  }

  static void _saveEnabled(_EnabledStore store) {
    try {
      final directory = Directory(p.dirname(enabledPath));
      if (!directory.existsSync()) directory.createSync(recursive: true);
      File(
        enabledPath,
      ).writeAsStringSync(jsonEncode(store.toJson()), flush: true);
      _notifyStateChanged();
    } catch (error) {
      addLog(.warning, '云存档开关写入失败：${removeNewlines('$error')}', tag: 'Cloud');
    }
  }

  /// 记下「同步到这个快照」的基线；绑定的读改写走文件锁，避免两个进程互相覆盖
  static Future<void> _rememberSynced(
    Mindustry version, {
    required String account,
    required String slotId,
    required String? snapshotId,
    required Map<String, String> files,
  }) => _withStore((store) {
    final profile = profileIdOf(version);
    final existing = store.stateOf(account, profile);
    final isDefault = profile == 'default';
    final signature = existing?.signature ?? cloudSignatureForSlot(slotId);
    store.putState(
      account,
      profile,
      CloudSyncState(
        slotId: slotId,
        cloudSignature: signature,
        snapshotId: snapshotId,
        files: files,
        boundTag: isDefault ? null : (existing?.boundTag ?? version.tag),
        cloudTag: isDefault ? null : (existing?.cloudTag ?? version.tag),
        slotName: existing?.slotName,
        pendingSlotRename: existing?.pendingSlotRename ?? false,
        baseline: true,
        profileKind: profileKindOf(profile),
        release: version.release,
        build: version.versionNumber ?? version.releaseInt,
        isBe: version.isBe,
        bodyFormat: version.bodyFormat,
        dataPath: version.dataPath,
      ),
    );
    store.setOwner(profile, account);
  });

  /// 路径大小写不敏感的平台上要归一，否则同一个目录会记成两条绑定
  static String _normalize(String path) {
    final normalized = p.normalize(path);
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  static void _deleteQuietly(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // 临时文件删不掉不影响结果
    }
  }
}

