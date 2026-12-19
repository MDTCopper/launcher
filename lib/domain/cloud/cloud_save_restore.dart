part of 'cloud_save_service.dart';

abstract final class _CloudSaveRestore {
  /// 把某个快照拉下来并解进本机数据目录
  ///
  /// 严格按官方要求：**先落临时文件 → 校验字节数与 sha256 → 才交给解包**；
  /// 解包按 [mode] 处理同名文件；**默认整份覆盖**，不留 `-cloud-` 副本
  /// `settings.bin` 也在这条路上当普通文件同步（含键位 / UI / 存档标题）
  static Future<CloudImportReport> download({
    required String accessToken,
    required Mindustry version,
    required String slotId,
    required String snapshotId,
    CloudImportMode mode = CloudImportMode.overwrite,
    HttpStatusCallback? onStatus,
    CancelToken? cancelToken,
  }) async {
    final account = await CloudSaveService._resolveAccountId();
    if (account == null) {
      throw const MdtbbsException(message: '未登录 BBS，不能拉取云存档');
    }
    final profile = CloudSaveService.profileIdOf(version);
    final owner = CloudSaveService._loadStore().ownerOf(profile);
    if (owner != null && owner != account) {
      throw CloudProfileLockedException(owner, localProfileId: profile);
    }
    final tempPath = await _fetchSnapshot(
      accessToken: accessToken,
      slotId: slotId,
      snapshotId: snapshotId,
      onStatus: onStatus,
      cancelToken: cancelToken,
    );
    try {
      final reader = await CloudArchiveReader.open(tempPath);
      _validateCloudManifest(reader.manifest, version: version, slotId: slotId);
      final report = await reader.extractTo(
        dataPath: version.dataPath,
        mode: mode,
        backupDirPath: _campaignBackupDirPath(version),
      );
      await _applyModStatesQuietly(version, reader.manifest);
      if (report.rejected.isEmpty) {
        await CloudSaveService._rememberSynced(
          version,
          account: account,
          slotId: slotId,
          snapshotId: snapshotId,
          files: reader.manifest.fileHashes,
        );
      }
      return report;
    } finally {
      CloudSaveService._deleteQuietly(tempPath);
    }
  }

  /// 下载 / 恢复前校验归属与云签名；不通过就不解包
  static void _validateCloudManifest(
    CloudManifest manifest, {
    required Mindustry version,
    required String slotId,
  }) {
    final account = CloudSaveService.currentAccountId;
    if (account == null) {
      throw const MdtbbsException(message: '未登录 BBS，不能恢复云存档');
    }
    final manifestAccount = manifest.account?.trim();
    if (manifestAccount != null &&
        manifestAccount.isNotEmpty &&
        manifestAccount != account) {
      throw MdtbbsException(message: '这份云存档属于账号 $manifestAccount，不是当前账号');
    }
    final expected =
        CloudSaveService.localState(version)?.signature ?? cloudSignatureForSlot(slotId);
    final actual = manifest.cloudSignature?.trim();
    if (actual != null && actual.isNotEmpty && actual != expected) {
      throw const MdtbbsException(message: '这是另一份云存档，不能覆盖当前绑定');
    }
  }

  /// 读一份快照的文件清单，用来算本机还缺什么
  ///
  /// 只有 `format = manifest` 的快照能读，整包快照返回 null
  static Future<CloudManifest?> manifestOfSnapshot({
    required String accessToken,
    required String slotId,
    required String snapshotId,
    CancelToken? cancelToken,
  }) async {
    try {
      final remote = await MdtbbsCloudSaveApi.manifest(
        accessToken: accessToken,
        slotId: slotId,
        snapshotId: snapshotId,
        cancelToken: cancelToken,
      );
      return _manifestOfRemote(remote);
    } on MdtbbsException catch (error) {
      if (error.code == 'SAVE_SNAPSHOT_FORMAT_MISMATCH' ||
          error.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }

  /// 用云端快照覆盖本机这份数据目录
  ///
  /// 覆盖前先把本机这份导出成 zip 存进 [CloudSaveService.backupDirPath]，备份失败就中止，
  /// 不能在没有退路的情况下盖掉玩家的存档；`settings.bin` 与存档一样逐字节落地
  static Future<CloudSaveRestoreResult> restore({
    required String accessToken,
    required Mindustry version,
    required String slotId,
    required String snapshotId,
    void Function(String status)? onStatus,
    HttpStatusCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    final account = await CloudSaveService._resolveAccountId();
    if (account == null) {
      throw const MdtbbsException(message: '未登录 BBS，不能恢复云存档');
    }
    final profile = CloudSaveService.profileIdOf(version);
    final owner = CloudSaveService._loadStore().ownerOf(profile);
    if (owner != null && owner != account) {
      throw CloudProfileLockedException(owner, localProfileId: profile);
    }
    // 差量快照不带账号 / 云签名字段，靠绑定对账：绑定指向别的槽位就不许覆盖
    final boundSlotId = CloudSaveService._loadStore().stateOf(account, profile)?.slotId;
    if (boundSlotId != null && boundSlotId != slotId) {
      throw const MdtbbsException(
        message: '这份云存档与当前绑定的不是同一个槽位，已中止恢复',
      );
    }

    onStatus?.call('备份本机存档');
    final backup = await _backupForRestore(version);

    onStatus?.call('读取云端清单');
    CloudSaveManifestPayload? remoteManifest;
    try {
      remoteManifest = await MdtbbsCloudSaveApi.manifest(
        accessToken: accessToken,
        slotId: slotId,
        snapshotId: snapshotId,
        cancelToken: cancelToken,
      );
    } on MdtbbsException catch (error) {
      // 整包快照会明确回格式不匹配；旧服务端没这个接口时也会 404
      if (error.code != 'SAVE_SNAPSHOT_FORMAT_MISMATCH' &&
          error.statusCode != 404) {
        rethrow;
      }
    }
    if (remoteManifest != null) {
      return _restoreManifest(
        accessToken: accessToken,
        account: account,
        version: version,
        slotId: slotId,
        snapshotId: snapshotId,
        remote: remoteManifest,
        backupPath: backup.path,
        backupBytes: backup.bytes,
        onStatus: onStatus,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );
    }

    onStatus?.call('下载云端快照');
    final tempPath = await _fetchSnapshot(
      accessToken: accessToken,
      slotId: slotId,
      snapshotId: snapshotId,
      onStatus: onProgress,
      cancelToken: cancelToken,
    );

    try {
      onStatus?.call('覆盖本机存档');
      final reader = await CloudArchiveReader.open(tempPath);
      _validateCloudManifest(reader.manifest, version: version, slotId: slotId);
      final report = await reader.extractTo(
        dataPath: version.dataPath,
        mode: CloudImportMode.overwrite,
      );
      await _applyModStatesQuietly(version, reader.manifest);
      _pruneBackups(_profileBackupDirPath(version));
      // 落干净了才记「同步到这个快照」；有拒收说明本机与云上并不一致，别谎报
      if (report.rejected.isEmpty) {
        await _rememberCurrentState(
          version,
          account: account,
          slotId: slotId,
          snapshotId: snapshotId,
        );
      }
      return CloudSaveRestoreResult(
        report: report,
        backupPath: backup.path,
        backupBytes: backup.bytes,
      );
    } finally {
      CloudSaveService._deleteQuietly(tempPath);
    }
  }

  /// manifest 快照：按缺失的 blob 下载，逐文件覆盖本机
  static Future<CloudSaveRestoreResult> _restoreManifest({
    required String accessToken,
    required String account,
    required Mindustry version,
    required String slotId,
    required String snapshotId,
    required CloudSaveManifestPayload remote,
    required String backupPath,
    required int backupBytes,
    void Function(String status)? onStatus,
    HttpStatusCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    final dataPath = version.dataPath;
    final changed = <CloudSaveManifestFile>[];
    final unchanged = <String>[];
    final paths = <String, String>{};
    final hashes = <String, String>{};
    for (final file in remote.files) {
      if (file.path.isEmpty || file.sha256.isEmpty) continue;
      final destination = _safeManifestDestination(dataPath, file.path);
      paths[file.path] = destination;
      hashes[file.path] = file.sha256;
      final local = File(destination);
      if (local.existsSync() && sha256OfFile(destination) == file.sha256) {
        unchanged.add(destination);
      } else {
        changed.add(file);
      }
    }

    final tempRoot = Directory(
      p.join(CloudSaveService.tempDirPath, 'manifest-${DateTime.now().millisecondsSinceEpoch}'),
    )..createSync(recursive: true);
    try {
      final changedBySha = {for (final file in changed) file.sha256: file};
      final tempFiles = <String, String>{};
      var downloadedBytes = 0;
      if (changedBySha.isNotEmpty) {
        onStatus?.call('获取缺失文件地址');
        final downloads = await MdtbbsCloudSaveApi.blobDownloads(
          accessToken: accessToken,
          slotId: slotId,
          snapshotId: snapshotId,
          sha256: changedBySha.keys.toList(),
          cancelToken: cancelToken,
        );
        final grantBySha = {
          for (final download in downloads) download.sha256: download,
        };
        downloadedBytes = await _downloadBlobFiles(
          accessToken: accessToken,
          entries: changedBySha.entries.toList(),
          grantBySha: grantBySha,
          tempRootPath: tempRoot.path,
          tempFiles: tempFiles,
          onStatus: onStatus,
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      }

      onStatus?.call('覆盖本机存档');
      final manifest = _manifestOfRemote(remote);
      final report = CloudImportReport(manifest: manifest);
      report.unchanged.addAll(unchanged);
      for (final file in changed) {
        final destination = paths[file.path]!;
        final target = File(destination);
        target.parent.createSync(recursive: true);
        final existed = target.existsSync();
        // 中转文件放数据目录的 tmp/（不在 Steam 云的同步规则里），写完再改名替换
        await copyFileReplacing(
          File(tempFiles[file.sha256]!),
          destination,
          tempDirPath: p.join(dataPath, 'tmp'),
        );
        report.written.add(destination);
        if (existed) {
          report.overwritten.add(destination);
          if (_isCampaignCriticalPath(file.path)) {
            report.campaignOverwritten.add(destination);
          }
        }
      }
      // 差量只按清单写文件，同一个模组的旧版本要自己收掉；
      // 移进备份目录而不是删掉 —— 私有模组删了就没处找了
      await _dedupeRestoredMods(
        version: version,
        manifest: manifest,
        rescueDir: _modsRescueDir(backupPath),
      );
      // 与整包恢复同一套口径：启用态要写回，否则装好却没生效
      final modStates = await readInstalledModStates(
        p.join(version.dataPath, 'settings.bin'),
      );
      await _applyModStatesQuietly(
        version,
        manifest,
        modStates: modStates,
      );
      _pruneBackups(_profileBackupDirPath(version));
      // 基线按恢复后的本机重扫：包里的模组名可能已被启用态改名、也可能有本机多出来的
      // 文件，直接抄清单会让状态一直显示「本机已改」
      await _rememberCurrentState(
        version,
        account: account,
        slotId: slotId,
        snapshotId: snapshotId,
      );
      addLog(
        .info,
        '差量恢复：清单 ${remote.files.length} 个文件，跳过 ${unchanged.length}，'
        '下载 ${changed.length} 个（${formatBytes(downloadedBytes)}）',
        tag: 'Cloud',
      );
      return CloudSaveRestoreResult(
        report: report,
        backupPath: backupPath,
        backupBytes: backupBytes,
      );
    } finally {
      if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
    }
  }

  /// 小文件阈值：地图 / 蓝图 / 预览图基本都在它下面
  static const _smallFileBytes = 4 * 1024 * 1024;

  /// 并发下载小文件的条数上限
  ///
  /// 大文件的单文件下载内部已有分块并发，外面再叠加会互相抢带宽
  static const _smallFileParallel = 4;

  /// 按文件大小分成并发组与顺序组
  @visibleForTesting
  static bool isSmallCloudFile({required int size}) =>
      size > 0 && size <= _smallFileBytes;

  /// 下载清单里缺的文件，返回实际下载的字节数
  ///
  /// 小文件先并发、大文件逐个下；进度按「已下完 + 在途」聚合，多路并发时不来回跳
  static Future<int> _downloadBlobFiles({
    required String accessToken,
    required List<MapEntry<String, CloudSaveManifestFile>> entries,
    required Map<String, CloudSaveBlobDownload> grantBySha,
    required String tempRootPath,
    required Map<String, String> tempFiles,
    void Function(String status)? onStatus,
    HttpStatusCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    final small = [
      for (final entry in entries)
        if (isSmallCloudFile(size: entry.value.size)) entry,
    ];
    final large = [
      for (final entry in entries)
        if (!isSmallCloudFile(size: entry.value.size)) entry,
    ];

    final totalBytes = entries.fold(0, (sum, entry) => sum + entry.value.size);
    final inFlightBytes = <String, int>{};
    var finishedBytes = 0;
    var finishedCount = 0;

    void reportProgress() {
      final inFlight = inFlightBytes.values.fold(0, (sum, bytes) => sum + bytes);
      final done = (finishedBytes + inFlight).clamp(0, totalBytes);
      onProgress?.call(
        HttpDownloadState(
          downloaded: done,
          total: totalBytes,
          speed: 0,
          progress: totalBytes <= 0 ? 1 : done / totalBytes,
          status: HttpDownloadStatus.downloading,
        ),
      );
    }

    var stopped = false;

    Future<void> downloadOne(
      MapEntry<String, CloudSaveManifestFile> entry, {
      required bool singleStream,
    }) async {
      if (stopped || (cancelToken?.isCancelled ?? false)) {
        throw const MdtbbsException(message: '已取消');
      }
      final grant = grantBySha[entry.key];
      if (grant == null) {
        throw MdtbbsException(message: '云端没有这份文件：${entry.value.path}');
      }
      final tempPath = p.join(tempRootPath, entry.key);
      inFlightBytes[entry.key] = 0;
      try {
        await MdtbbsCloudSaveApi.downloadBlobFile(
          accessToken: accessToken,
          download: grant,
          savePath: tempPath,
          singleStream: singleStream,
          onStatus: (state) {
            inFlightBytes[entry.key] = state.downloaded;
            reportProgress();
          },
          cancelToken: cancelToken,
        );
      } finally {
        inFlightBytes.remove(entry.key);
      }
      final downloaded = File(tempPath);
      if (!downloaded.existsSync() ||
          downloaded.lengthSync() != entry.value.size ||
          sha256OfFile(tempPath) != entry.key) {
        throw MdtbbsException(message: '下载校验失败：${entry.value.path}');
      }
      tempFiles[entry.key] = tempPath;
      finishedBytes += entry.value.size;
      finishedCount++;
      reportProgress();
      onStatus?.call('已下载 $finishedCount/${entries.length} 个文件');
    }

    onStatus?.call(
      '下载 ${entries.length} 个文件'
      '${small.length > 1 ? '（小文件 ${small.length} 个并发）' : ''}',
    );

    if (small.isNotEmpty) {
      try {
        var next = 0;
        Future<void> worker() async {
          while (!stopped) {
            if (next >= small.length) return;
            final entry = small[next++];
            await downloadOne(entry, singleStream: true);
          }
        }

        await Future.wait([
          for (var index = 0; index < _smallFileParallel; index++)
            if (index < small.length) worker(),
        ]);
      } on Object {
        stopped = true;
        rethrow;
      }
    }
    for (final entry in large) {
      await downloadOne(entry, singleStream: false);
    }
    return finishedBytes;
  }

  /// 把「本机现状」记成同步基线（恢复后调；上传侧直接用扫描结果）
  static Future<void> _rememberCurrentState(
    Mindustry version, {
    required String account,
    required String slotId,
    required String? snapshotId,
  }) async {
    final cache = CloudHashCache.load(CloudSaveService.hashCachePath);
    try {
      final manifest = await CloudManifest.scan(
        version: version,
        deviceName: CloudSaveService.deviceName,
        cache: cache,
      );
      await CloudSaveService._rememberSynced(
        version,
        account: account,
        slotId: slotId,
        snapshotId: snapshotId,
        files: manifest.fileHashes,
      );
    } finally {
      cache.save();
    }
  }

  /// 恢复时被顶掉的模组旧版本放在备份 zip 旁边，随备份一起清理
  static String _modsRescueDir(String backupPath) => p.join(
    p.dirname(backupPath),
    'mods-${p.basenameWithoutExtension(backupPath).replaceFirst('cloud-backup-', '')}',
  );

  /// 差量恢复落地后删掉同一个模组的其它版本文件
  ///
  /// 差量是逐文件写，不清的话新旧两版会一起被游戏加载；只处理随包带了字节的模组，
  /// 没带字节的本机没有新文件，删旧版等于把模组弄丢
  static Future<void> _dedupeRestoredMods({
    required Mindustry version,
    required CloudManifest manifest,
    String? rescueDir,
  }) async {
    final modsDirs = allModsDirPathsIn(version.dataPath);
    for (final mod in manifest.mods) {
      final internalName = (mod.internalName ?? '').trim();
      if (internalName.isEmpty || !mod.includeBytes) continue;
      final keepPath = p.join(
        modsDirPathIn(version.dataPath, copper: mod.isCopper),
        mod.fileName,
      );
      if (!File(keepPath).existsSync()) continue;
      try {
        await removeOtherModFiles(
          internalName: internalName,
          modsDirs: modsDirs,
          keepPath: keepPath,
          rescueDir: rescueDir,
        );
      } on Object catch (error) {
        addLog(
          .warning,
          '差量恢复后清理模组旧版本失败（$internalName）：'
          '${removeNewlines('$error')}',
          tag: 'Cloud',
        );
      }
    }
  }

  static bool _isCampaignCriticalPath(String path) {
    final normalized = p.posix.normalize(path);
    final name = p.posix.basename(normalized).toLowerCase();
    if (name == 'settings.bin') return true;
    final lower = normalized.toLowerCase();
    final inSaves =
        lower == 'saves' ||
        lower.startsWith('saves/') ||
        lower.contains('/saves/');
    return inSaves && name.startsWith('sector-');
  }

  static String _safeManifestDestination(String dataPath, String relative) {
    if (p.isAbsolute(relative) ||
        relative.contains('\\') ||
        relative.contains(':')) {
      throw const MdtbbsException(message: '云端清单里有非法路径');
    }
    final normalized = p.posix.normalize(relative);
    if (normalized == '..' ||
        normalized.startsWith('../') ||
        normalized.contains('/../')) {
      throw const MdtbbsException(message: '云端清单里有非法路径');
    }
    final destination = p.joinAll([dataPath, ...p.posix.split(normalized)]);
    if (!p.isWithin(p.normalize(dataPath), p.normalize(destination))) {
      throw const MdtbbsException(message: '云端清单里有非法路径');
    }
    return destination;
  }

  static CloudManifest _manifestOfRemote(CloudSaveManifestPayload remote) {
    final game = remote.game ?? const {};
    final files = <CloudFileEntry>[];
    final modPathsBySha = <String, String>{};
    for (final file in remote.files) {
      final path = p.posix.normalize(file.path);
      if (path.startsWith('mods/') || path.startsWith('copper/mods/')) {
        modPathsBySha[file.sha256] = path;
        continue;
      }
      final lower = path.toLowerCase();
      final category =
          lower.endsWith('/settings.bin') || lower == 'settings.bin'
          ? CloudCategory.settings
          : lower.startsWith('saves/') || lower.contains('/saves/')
          ? CloudCategory.save
          : lower.startsWith('maps/') || lower.contains('/maps/')
          ? CloudCategory.map
          : lower.startsWith('schematics/') || lower.contains('/schematics/')
          ? CloudCategory.schematic
          : CloudCategory.preview;
      files.add(
        CloudFileEntry(
          category: category,
          name: p.posix.basename(path),
          relativePath: path,
          size: file.size,
          sha256: file.sha256,
        ),
      );
    }
    final mods = <CloudModEntry>[];
    for (final raw in remote.mods) {
      final id = '${raw['id'] ?? ''}'.trim();
      final sha256 = '${raw['sha256'] ?? ''}'.trim();
      if (id.isEmpty && sha256.isEmpty) continue;
      final path = sha256.isEmpty ? null : modPathsBySha[sha256];
      // 服务端 mod 元数据不带文件名 / 来源：有随包字节就从路径取文件名，
      // 否则按内部名猜 `id.jar`；补全时再按内部名回官方列表找仓库
      final fileName = path != null
          ? p.posix.basename(path)
          : '${id.isEmpty ? sha256.substring(0, 8) : id}.jar';
      mods.add(
        CloudModEntry(
          fileName: fileName,
          size: 0,
          sha256: sha256,
          isCopper: path?.startsWith('copper/mods/') ?? false,
          internalName: id.isEmpty ? null : id,
          displayName: raw['name'] as String?,
          version: raw['version'] as String?,
          includeBytes: path != null,
        ),
      );
    }
    return CloudManifest(
      game: CloudGameInfo(
        tag: '',
        release: '${game['version'] ?? ''}',
        build: game['build'] is int ? game['build'] as int : null,
        bodyFormat: GameBodyFormat.tryParse(
          game['bodyFormat'] ?? game['body_format'],
        ),
        usesCopperLoader:
            game['usesCopperLoader'] == true ||
            mods.any((mod) => mod.isCopper),
      ),
      exportedAt: DateTime.now(),
      deviceName: '',
      files: files,
      mods: mods,
    );
  }

  /// 这次上传大概多大（清单合计、未压缩）与有几份文件 / 几个模组
  ///
  /// 给页面显示「这次约 X MB」用；走哈希缓存（真数据热扫约 0.67 s）；
  /// 真上传时还会再扫一次 —— 那次要的就是哈希，这里只为显示
  ///
  /// 能按来源链接装回的模组不算上传字节，与自备份收字节用同一份判定
  static Future<CloudUploadEstimate> estimateUpload(
    Mindustry version, {
    bool Function(CloudModEntry mod)? includeBytesWhen,
  }) async {
    final cache = CloudHashCache.load(CloudSaveService.hashCachePath);
    try {
      final manifest = await CloudManifest.scan(
        version: version,
        deviceName: CloudSaveService.deviceName,
        cache: cache,
        includeBytesWhen: includeBytesWhen == null
            ? null
            : (mod) => includeBytesWhen(mod) && !mod.hasSourceLink,
      );
      var bytes = 0;
      for (final entry in manifest.includedFiles) {
        bytes += entry.size;
      }
      // 随包带的模组字节也算进去（默认不带，带了就占配额）
      for (final mod in manifest.includedModBytes) {
        bytes += mod.size;
      }
      return CloudUploadEstimate(
        bytes: bytes,
        fileCount: manifest.includedFiles.length,
        modCount: manifest.mods.length,
      );
    } finally {
      cache.save();
    }
  }

  /// 当前账号的备份根目录；没登录时退回共用目录
  static String get _accountBackupDirPath {
    final account = CloudSaveService.currentAccountId;
    return account == null ? CloudSaveService.backupDirPath : p.join(CloudSaveService.backupDirPath, account);
  }

  /// 每个数据目录（profile）一份备份目录：不同版本的存档互不覆盖、互不挤占保留份数
  static String _profileBackupDirPath(Mindustry version) =>
      p.join(_accountBackupDirPath, _profileDirName(version));

  /// 这个版本的备份目录（列备份 / 还原都只认它）
  static String backupDirPathFor(Mindustry version) =>
      _profileBackupDirPath(version);

  /// profile id 里有 `:` / 尖括号之类，落成目录名要先取摘要
  static String _profileDirName(Mindustry version) => sha256
      .convert(utf8.encode(CloudSaveService.profileIdOf(version)))
      .toString()
      .substring(0, 12);

  /// 列出本机自备份，**最新在前**
  ///
  /// 文件名里就是时间戳（`cloud-backup-2026-10-15T19-30-00.zip`），所以按名字倒序
  /// 就是时间倒序 —— 与 [_pruneBackups] 的清理顺序同一套口径
  static List<CloudBackupFile> backups(Mindustry version) {
    final directory = Directory(_profileBackupDirPath(version));
    if (!directory.existsSync()) return const [];
    final files = [
      for (final entity in directory.listSync())
        if (entity is File &&
            p.basename(entity.path).startsWith(CloudSaveService.backupFilePrefix))
          entity,
    ]..sort((a, b) => b.path.compareTo(a.path));
    return [
      for (final file in files)
        CloudBackupFile(
          path: file.path,
          name: p.basename(file.path),
          bytes: file.lengthSync(),
          createdAt: _stampOf(p.basename(file.path)),
        ),
    ];
  }

  /// 用某份自备份**覆盖**本机数据目录
  ///
  /// 与云端恢复同一条规矩：**覆盖前先留底**（那份新的自备份就是这次的后路，
  /// 所以「还原」本身也能再退回去）；**不动本地同步记录** —— 本机内容已经与云端 head
  /// 不一致了，之后该判成待上传 / 冲突由状态机去说，别在这里谎报已同步
  static Future<CloudSaveRestoreResult> restoreBackup({
    required Mindustry version,
    required String backupPath,
  }) async {
    // 只认这份数据目录自己的备份：别的实例的存档混进来会把两份记录搅在一起
    final profileDir = _profileBackupDirPath(version);
    if (!p.isWithin(profileDir, backupPath)) {
      throw const MdtbbsException(message: '这份备份不属于当前版本的数据目录');
    }
    if (!File(backupPath).existsSync()) {
      throw const MdtbbsException(message: '这份自备份已经不在了');
    }
    final safety = await _backupForRestore(version);
    final extracted = await _extract(
      backupPath,
      version: version,
      mode: CloudImportMode.overwrite,
    );
    _pruneBackups(_profileBackupDirPath(version));
    addLogAndPrint(.info, '用本机自备份还原：${p.basename(backupPath)}', tag: 'Cloud');
    return CloudSaveRestoreResult(
      report: extracted.report,
      backupPath: safety.path,
      backupBytes: safety.bytes,
    );
  }

  /// 从备份文件名里解出时刻；解不出给 null（不影响展示与还原）
  static DateTime? _stampOf(String name) {
    final raw = name.substring(
      CloudSaveService.backupFilePrefix.length,
      name.length - (name.endsWith('.zip') ? 4 : 0),
    );
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})T(\d{2})-(\d{2})-(\d{2})',
    ).firstMatch(raw);
    if (match == null) return null;
    return DateTime(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
      int.parse(match[4]!),
      int.parse(match[5]!),
      int.parse(match[6]!),
    );
  }

  /// 固定 / 取消固定：固定的快照不会被服务端的保留策略清掉
  static Future<void> setSnapshotPinned({
    required String accessToken,
    required String slotId,
    required String snapshotId,
    required bool pinned,
    CancelToken? cancelToken,
  }) => MdtbbsCloudSaveApi.setSnapshotPinned(
    accessToken: accessToken,
    slotId: slotId,
    snapshotId: snapshotId,
    pinned: pinned,
    cancelToken: cancelToken,
  );

  /// 取下载凭据 → 下到临时文件 → 校验字节数与 sha256，返回那个临时文件
  static Future<String> _fetchSnapshot({
    required String accessToken,
    required String slotId,
    required String snapshotId,
    HttpStatusCallback? onStatus,
    CancelToken? cancelToken,
  }) async {
    final ticket = await MdtbbsCloudSaveApi.createDownload(
      accessToken: accessToken,
      slotId: slotId,
      snapshotId: snapshotId,
      cancelToken: cancelToken,
    );

    final directory = Directory(CloudSaveService.tempDirPath);
    if (!directory.existsSync()) directory.createSync(recursive: true);
    final tempPath = p.join(CloudSaveService.tempDirPath, 'cloud-download-$snapshotId.zip');

    // 校验不过（或下载中断）就把半截文件删掉，别留下一个「看着像下好了」的包
    var verified = false;
    try {
      await MdtbbsCloudSaveApi.downloadSnapshotFile(
        accessToken: accessToken,
        ticket: ticket,
        savePath: tempPath,
        onStatus: onStatus,
        cancelToken: cancelToken,
      );

      final file = File(tempPath);
      if (!file.existsSync()) {
        throw const MdtbbsException(message: '云端文件没下下来');
      }

      final expectedSize = ticket.size;
      if (expectedSize != null && file.lengthSync() != expectedSize) {
        throw MdtbbsException(
          message: '下载的文件大小与云端不符（期望 $expectedSize，实际 ${file.lengthSync()}）',
        );
      }

      final expectedSha = ticket.sha256;
      if (expectedSha != null && expectedSha.isNotEmpty) {
        final actual = sha256OfFile(tempPath);
        if (actual != expectedSha) {
          throw const MdtbbsException(message: '下载的文件校验不过（sha256 对不上），已丢弃');
        }
      }
      verified = true;
      return tempPath;
    } finally {
      if (!verified) CloudSaveService._deleteQuietly(tempPath);
    }
  }

  /// 按云清单把模组的启用态落回本机；失败只记日志，别把整个恢复搞挂
  ///
  /// [modStates] 给 manifest 快照用：启用态在刚恢复的 `settings.bin` 里，重读比清单可靠
  static Future<void> _applyModStatesQuietly(
    Mindustry version,
    CloudManifest manifest, {
    Map<String, bool>? modStates,
  }) async {
    try {
      await applyModEnabledStates(
        dataPath: version.dataPath,
        manifest: manifest,
        modStates: modStates,
      );
    } on Object catch (error) {
      addLog(.warning, '调整模组启用态失败：${removeNewlines('$error')}', tag: 'Cloud');
    }
  }

  static Future<({CloudImportReport report, CloudManifest manifest})> _extract(
    String archivePath, {
    required Mindustry version,
    required CloudImportMode mode,
    String? backupDirPath,
  }) async {
    final reader = await CloudArchiveReader.open(archivePath);
    final report = await reader.extractTo(
      dataPath: version.dataPath,
      mode: mode,
      backupDirPath: backupDirPath,
    );
    return (report: report, manifest: reader.manifest);
  }

  /// keepBoth 下战役关键文件被覆盖前的本机副本目录
  static String _campaignBackupDirPath(Mindustry version) {
    final stamp = DateTime.now()
        .toIso8601String()
        .substring(0, 19)
        .replaceAll(RegExp('[:.]'), '-');
    return p.join(_profileBackupDirPath(version), 'local-$stamp');
  }

  /// 恢复前留的底：把本机这份按云包格式导出到该数据目录自己的备份目录
  ///
  /// 没有来源链接的模组连字节一起收，备份才算完整退路；能按链接装回的不收，不重复占空间
  static Future<CloudArchiveExport> _backupForRestore(Mindustry version) async {
    final dirPath = _profileBackupDirPath(version);
    final directory = Directory(dirPath);
    if (!directory.existsSync()) directory.createSync(recursive: true);
    // 文件名带时间戳，清理时按名字倒序就是「最新在前」
    final stamp = DateTime.now()
        .toIso8601String()
        .substring(0, 19)
        .replaceAll(RegExp('[:.]'), '-');
    try {
      final export = await _exportWithCache(
        version: version,
        outputPath: p.join(
          dirPath,
          '${CloudSaveService.backupFilePrefix}$stamp.zip',
        ),
        deviceName: CloudSaveService.deviceName,
        // 备份即完整退路：没有来源链接的模组只能靠包里这份字节找回来
        includeBytesWhen: (mod) => !mod.hasSourceLink,
      );
      // 有文件没进备份（被跳过 / 读不了）就等于没有完整退路，直接中止
      if (export.dropped.isNotEmpty) {
        throw MdtbbsException(
          message:
              '备份本机存档不完整（${export.dropped.length} 份没进包），已中止恢复',
        );
      }
      return export;
    } on MdtbbsException {
      rethrow;
    } catch (error) {
      throw MdtbbsException(
        message: '备份本机存档失败，已中止恢复：${removeNewlines('$error')}',
      );
    }
  }

  /// 导出云包，顺带用上哈希缓存
  ///
  /// 一次扫描要给真数据里 248 MiB 的模组 jar 逐份算指纹（约 4-6 秒），而缓存让
  /// **没变过的文件只 stat 一次**；缓存读写失败都不影响导出（见 [CloudHashCache]）
  static Future<CloudArchiveExport> _exportWithCache({
    required Mindustry version,
    required String outputPath,
    required String deviceName,
    bool includePreviews = false,
    bool includeModBytes = false,
    bool Function(CloudModEntry mod)? includeBytesWhen,
    void Function(String status)? onStatus,
  }) async {
    final cache = CloudHashCache.load(CloudSaveService.hashCachePath);
    final account = CloudSaveService.currentAccountId;
    final state = CloudSaveService.localState(version);
    final profile = CloudSaveService.profileIdOf(version);
    try {
      return await CloudArchive.export(
        version: version,
        outputPath: outputPath,
        deviceName: CloudSaveService.deviceName,
        account: account,
        cloudSignature: state?.signature,
        boundTag: state?.boundTag,
        profileKind: CloudSaveService.profileKindOf(profile),
        includePreviews: includePreviews,
        includeModBytes: includeModBytes,
        includeBytesWhen: includeBytesWhen,
        onStatus: onStatus,
        cache: cache,
      );
    } finally {
      cache.save();
      addLog(
        .info,
        '清单哈希缓存：复用 ${cache.hits} 份 / 重算 ${cache.misses} 份',
        tag: 'Cloud',
      );
    }
  }

  /// 备份只留最近 [CloudSaveService.backupKeep] 份：每次恢复留一份会一直涨
  static void _pruneBackups(String dirPath) {
    try {
      final directory = Directory(dirPath);
      if (!directory.existsSync()) return;
      final files = [
        for (final entity in directory.listSync())
          if (entity is File &&
              p.basename(entity.path).startsWith(CloudSaveService.backupFilePrefix))
            entity,
      ]..sort((a, b) => b.path.compareTo(a.path));
      final kept = <String>{};
      for (final file in files.take(CloudSaveService.backupKeep)) {
        kept.add(p.basenameWithoutExtension(file.path));
      }
      for (final file in files.skip(CloudSaveService.backupKeep)) {
        file.deleteSync();
      }
      // 与备份同名的救援目录（恢复时移出来的模组旧版本）跟着清，
      // 不能留一堆没人管的 jar 占数据目录
      for (final entity in directory.listSync()) {
        if (entity is! Directory) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('mods-')) continue;
        final stamp = name.substring('mods-'.length);
        if (kept.contains('cloud-backup-$stamp')) continue;
        entity.deleteSync(recursive: true);
      }
    } catch (error) {
      addLog(.warning, '清理旧备份失败：${removeNewlines('$error')}', tag: 'Cloud');
    }
  }

  /// 删云端槽位（**不动本机存档**），顺手清掉本地绑定
  static Future<void> deleteSlot({
    required String accessToken,
    required String slotId,
    CancelToken? cancelToken,
  }) async {
    await MdtbbsCloudSaveApi.deleteSlot(
      accessToken: accessToken,
      slotId: slotId,
      cancelToken: cancelToken,
    );
    final account = CloudSaveService.currentAccountId;
    if (account == null) return;
    await CloudSaveService._withStore((store) {
      final profiles = Map<String, CloudSyncState>.from(
        store.profilesOf(account),
      );
      for (final entry in profiles.entries) {
        if (entry.value.slotId != slotId) continue;
        store.removeState(account, entry.key);
        store.clearOwner(entry.key);
      }
    });
  }

  static List<CloudSaveModInfo> _modsOf(CloudManifest manifest) => [
    for (final mod in manifest.mods)
      if (mod.internalName != null && mod.internalName!.isNotEmpty)
        CloudSaveModInfo(
          id: mod.internalName!,
          name: mod.displayName,
          version: mod.version,
          sha256: mod.sha256,
        ),
  ];

}
