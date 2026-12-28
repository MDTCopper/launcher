part of 'cloud_save_service.dart';

abstract final class _CloudSaveUpload {
  /// 把这个版本的数据目录打包上传
  ///
  /// 上传的就是 `CloudArchive` 打的 zip（服务端只当不可变 blob 存）；冲突靠
  /// [CloudSaveConflictPolicy] 决定：默认 `normal`（不匹配就报错让上层处理），
  /// 由上层拿着当前 head 再决定重试还是强制覆盖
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
  }) async {
    final name = deviceName ?? CloudSaveService.deviceName;
    // 记住这次是谁的账号：中途换号时基线仍要记在发起时的账号名下，不能串到新账号
    final account = await CloudSaveService._resolveAccountId();
    if (account == null) {
      throw const MdtbbsException(message: '未登录 BBS，不能上传云存档');
    }
    try {
    onStatus?.call('查云端槽位');
    final slot = await CloudSaveService.resolveSlot(
      accessToken: accessToken,
      version: version,
      deviceName: name,
      allowCreate: allowCreateSlot,
      cancelToken: cancelToken,
    );
    await _syncSlotBodyFormatTagQuietly(
      accessToken: accessToken,
      slot: slot,
      version: version,
      deviceName: name,
      cancelToken: cancelToken,
    );

    final quota = await _quotaOrNull(accessToken, cancelToken);
    if (quota?.supportsManifest ?? false) {
      return await _uploadManifest(
        accessToken: accessToken,
        account: account,
        version: version,
        slot: slot,
        deviceName: name,
        reason: reason,
        conflictPolicy: conflictPolicy,
        confirmCurrentSnapshotId: confirmCurrentSnapshotId,
        includePreviews: includePreviews,
        includeModBytes: includeModBytes,
        includeBytesWhen: includeBytesWhen,
        quota: quota,
        onStatus: onStatus,
        onSendProgress: onSendProgress,
        cancelToken: cancelToken,
      );
    }

    final directory = Directory(CloudSaveService.tempDirPath);
    if (!directory.existsSync()) directory.createSync(recursive: true);
    final archivePath = p.join(
      CloudSaveService.tempDirPath,
      'cloud-upload-${DateTime.now().millisecondsSinceEpoch}.zip',
    );

    try {
      onStatus?.call('打包本机存档');
      final export = await _CloudSaveRestore._exportWithCache(
        version: version,
        outputPath: archivePath,
        deviceName: name,
        includePreviews: includePreviews,
        includeModBytes: includeModBytes,
        includeBytesWhen: includeBytesWhen,
        onStatus: onStatus,
      );

      final bytes = File(archivePath).readAsBytesSync();
      final sha256 = sha256OfBytes(bytes);
      // 整包路同样受单文件上限约束：超了根本传不上去，别白占一次上传会话
      final maxFile = quota?.maxFileSizeBytes;
      if (maxFile != null && bytes.length > maxFile) {
        throw MdtbbsException(
          message:
              '云包有 ${formatBytes(bytes.length)}，'
              '超过云端单文件上限 ${formatBytes(maxFile)}；'
              '在设置里关掉「随云包带上模组字节」后再试',
        );
      }

      onStatus?.call('检查云端空间');
      final guard = await _makeRoomForUpload(
        accessToken: accessToken,
        slot: slot,
        newBytes: bytes.length,
        quota: quota,
        onStatus: onStatus,
        cancelToken: cancelToken,
      );

      onStatus?.call('申请上传额度');
      final idempotencyKey = uploadIdempotencyKey(
        slotId: slot.id,
        baseSnapshotId: slot.currentSnapshotId,
        deviceName: name,
        reason: reason,
        contentSha256: sha256,
        manifestMode: false,
      );
      _markUploadInFlight(
        slotId: slot.id,
        deviceName: name,
        contentSha256: sha256,
        idempotencyKey: idempotencyKey,
      );
      final CloudSaveUploadSession session;
      try {
        session = await MdtbbsCloudSaveApi.createUpload(
          accessToken: accessToken,
          slotId: slot.id,
          sha256: sha256,
          size: bytes.length,
          baseSnapshotId: slot.currentSnapshotId,
          reason: reason,
          conflictPolicy: conflictPolicy,
          confirmCurrentSnapshotId: confirmCurrentSnapshotId,
          game: CloudSaveGameInfo(
            version: version.release,
            build: version.versionNumber ?? version.releaseInt,
          ),
          // 带上「本机在玩哪张图」：云端列表与冲突对照都靠它，不带就全是 null
          save: CloudSaveService._displayInfoOf(CloudSaveService._newestSave(export.manifest)?.meta),
          mods: _CloudSaveRestore._modsOf(export.manifest),
          deviceId: name,
          idempotencyKey: idempotencyKey,
          cancelToken: cancelToken,
        );
      } on MdtbbsException catch (error) {
        // 冲突先比内容再定：云端 head 与本机这份逐字节相同（同 sha256）就不是冲突 ——
        // 常见于「绑定丢了 / 换设备重传 / 上次传成功但没记下状态」这些其实没变的情况
        if (!error.isConflict) rethrow;
        final head = await MdtbbsCloudSaveApi.slot(
          accessToken: accessToken,
          slotId: slot.id,
          cancelToken: cancelToken,
        );
        if (head.currentSnapshot?.sha256 != sha256) {
          throw CloudSaveConflictException(
            cause: error,
            outcome: CloudSaveService.outcomeOf(
              slot: head,
              state: CloudSaveService.localState(version),
              manifest: export.manifest,
            ),
          );
        }

        addLog(.info, '云端 head 与本机这份内容相同，按已同步处理', tag: 'Cloud');
        await CloudSaveService._rememberSynced(
          version,
          account: account,
          slotId: slot.id,
          snapshotId: head.currentSnapshotId,
          files: export.manifest.fileHashes,
        );
        return CloudSaveUploadResult(
          slot: slot,
          snapshot: head.currentSnapshot,
          archiveBytes: bytes.length,
          dropped: export.dropped,
          alreadyUpToDate: true,
        );
      }

      // 服务端说「head 已经是这份内容」：不用传字节，按已同步收尾
      if (session.noUploadRequired) {
        addLog(.info, '云端 head 与本机这份内容相同（免上传）', tag: 'Cloud');
        final headId = session.snapshotId ?? slot.currentSnapshotId;
        await CloudSaveService._rememberSynced(
          version,
          account: account,
          slotId: slot.id,
          snapshotId: headId,
          files: export.manifest.fileHashes,
        );
        return CloudSaveUploadResult(
          slot: slot,
          snapshot: slot.currentSnapshot,
          archiveBytes: 0,
          dropped: export.dropped,
          alreadyUpToDate: true,
        );
      }

      onStatus?.call('上传云包');
      // 会话一建好，服务端就替我们占着配额 ⇒ 取消 / 失败都必须把它交回去
      // 不交的话那笔额度要等它自己过期，用户看到的是「刚传失败了，怎么又传不了」
      CloudSaveSnapshot? snapshot;
      try {
        await MdtbbsCloudSaveApi.putUploadBytes(
          accessToken: accessToken,
          session: session,
          bytes: bytes,
          onSendProgress: onSendProgress,
          cancelToken: cancelToken,
        );
      } on Object {
        // 字节还没传完：会话可以安全地交回去
        await _releaseUploadQuietly(
          accessToken: accessToken,
          uploadId: session.uploadId,
        );
        rethrow;
      }

      // commit 是幂等的（已提交的会话再 commit 直接回原快照，会话过期后也能回）：
      // 超时 / 502 时**原样重发**，不要 DELETE —— 删了可能把已经提交的结果当失败处理
      onStatus?.call('等云端确认');
      Future<bool> headHasThisContent() async {
        try {
          final head = await MdtbbsCloudSaveApi.slot(
            accessToken: accessToken,
            slotId: slot.id,
            cancelToken: cancelToken,
          );
          return head.currentSnapshot?.sha256 == sha256;
        } catch (_) {
          return false;
        }
      }

      var committed = false;
      for (var attempt = 0; attempt < 2 && !committed; attempt++) {
        try {
          snapshot = await MdtbbsCloudSaveApi.commitUpload(
            accessToken: accessToken,
            uploadId: session.uploadId,
            idempotencyKey: idempotencyKey,
            cancelToken: cancelToken,
          );
          committed = true;
        } on MdtbbsException catch (error) {
          if (error.isConflict && error.code == 'SAVE_UPLOAD_ALREADY_COMMITTED') {
            committed = true;
            break;
          }
          if (attempt == 0 && error.retryable) {
            addLog(
              .warning,
              '云端确认失败（可重试），原样重发一次：${removeNewlines('$error')}',
              tag: 'Cloud',
            );
            continue;
          }
          // 结果未知：看云端 head 是不是已经是这份内容
          if (await headHasThisContent()) {
            addLog(.info, '云端 head 已是这份内容，按已同步收尾', tag: 'Cloud');
            committed = true;
            break;
          }
          rethrow;
        } on Object catch (error) {
          // 断网这类没有错误码的失败：重发一次，仍失败就按「结果未知」处理
          if (attempt == 0 && !(cancelToken?.isCancelled ?? false)) {
            addLog(
              .warning,
              '云端确认结果未知，原样重发一次：${removeNewlines('$error')}',
              tag: 'Cloud',
            );
            continue;
          }
          if (await headHasThisContent()) {
            addLog(.info, '云端 head 已是这份内容，按已同步收尾', tag: 'Cloud');
            committed = true;
            break;
          }
          rethrow;
        }
      }

      // 记下「同步到哪个快照」：commit 的响应解不出快照时问一次槽位拿 head id，
      // 否则下一次状态判断会把「刚传上去的」误报成「云端有新的」
      final headId =
          snapshot?.id ??
          (await MdtbbsCloudSaveApi.slot(
            accessToken: accessToken,
            slotId: slot.id,
            cancelToken: cancelToken,
          )).currentSnapshotId;
      await CloudSaveService._rememberSynced(
        version,
        account: account,
        slotId: slot.id,
        snapshotId: headId,
        files: export.manifest.fileHashes,
      );

      return CloudSaveUploadResult(
        slot: slot,
        snapshot: snapshot,
        archiveBytes: bytes.length,
        dropped: export.dropped,
        quotaGuard: guard,
      );
    } finally {
      CloudSaveService._deleteQuietly(archivePath);
    }
    } finally {
      // 正常情况下走到这里就说明这轮上传有结论了；被强杀时进程不会执行到这里，
      // 标记会留到下次启动，由 cleanupUploadLeftovers 提示一次
      _clearUploadInFlight();
    }
  }


  /// 上传用的幂等键：同一份请求（同槽位 / 同 base / 同内容 / 同设备与原因）要一直用同一个
  ///
  /// 服务端按「账号 + 操作 + key」留 24 小时；重试时同 key 同 body 会直接回第一次的结果。
  /// 这里用内容摘要算，不需要额外落盘：内容没变就算出同一个 key
  static String uploadIdempotencyKey({
    required String slotId,
    required String? baseSnapshotId,
    required String deviceName,
    required CloudSaveUploadReason reason,
    required String contentSha256,
    required bool manifestMode,
  }) {
    final raw = [
      manifestMode ? 'manifest' : 'zip',
      slotId,
      baseSnapshotId ?? '',
      deviceName,
      reason.name,
      contentSha256,
    ].join('|');
    return sha256.convert(utf8.encode(raw)).toString();
  }

  /// 上传中途标记的位置（排查 / 用例用）
  ///
  /// 进程被强杀时标记会留下，下次启动由 cleanupUploadLeftovers 提示一次并清掉
  static String get uploadMarkerPath =>
      p.join(CloudSaveService._root, 'cloud-upload-pending.json');

  static void _markUploadInFlight({
    required String slotId,
    required String deviceName,
    required String contentSha256,
    String? idempotencyKey,
  }) {
    try {
      final file = File(uploadMarkerPath);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode({
          'format': 'copper-upload-pending-v1',
          'slot_id': slotId,
          'device': deviceName,
          'content_sha256': contentSha256,
          'idempotency_key': ?idempotencyKey,
          'at': DateTime.now().toIso8601String(),
        }),
        flush: true,
      );
    } catch (error) {
      addLog(
        .warning,
        '记「上传中」标记失败：${removeNewlines('$error')}',
        tag: 'Cloud',
      );
    }
  }

  static void _clearUploadInFlight() {
    try {
      final file = File(uploadMarkerPath);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // 删不掉不影响上传
    }
  }

  /// 上次上传被强杀时留下的东西：临时包 / 解包目录 / 标记
  ///
  /// 只清一小时以前的（避免误删正在进行的上传）；标记只用来提示一次
  static void cleanupUploadLeftovers() {
    final directory = Directory(CloudSaveService.tempDirPath);
    if (directory.existsSync()) {
      final cutoff = DateTime.now().subtract(const Duration(hours: 1));
      try {
        for (final entity in directory.listSync()) {
          final name = p.basename(entity.path);
          if (!name.startsWith('cloud-upload-') &&
              !name.startsWith('manifest-')) {
            continue;
          }
          try {
            if (entity.statSync().modified.isBefore(cutoff)) {
              entity.deleteSync(recursive: true);
            }
          } catch (_) {}
        }
      } catch (_) {}
    }
    final marker = File(uploadMarkerPath);
    if (!marker.existsSync()) return;
    try {
      final raw = jsonDecode(marker.readAsStringSync());
      final map = raw is Map ? raw.cast<String, dynamic>() : const {};
      addLog(
        .warning,
        '上次上传云存档没跑完（槽位 ${map['slot_id'] ?? '?'}）；'
        '云端可能已经有了这一版，重新上传会按同一份内容对账',
        tag: 'Cloud',
      );
    } catch (_) {}
    _clearUploadInFlight();
  }

  /// 读一次配额；读不到就当没有（不拦上传，交给服务端判）
  static Future<CloudSaveQuota?> _quotaOrNull(
    String accessToken,
    CancelToken? cancelToken,
  ) async {
    try {
      return await MdtbbsCloudSaveApi.quota(
        accessToken: accessToken,
        cancelToken: cancelToken,
      );
    } on Object catch (error) {
      addLog(
        .warning,
        '读不到云端配额，按整包上传并跳过空间检查：${removeNewlines('$error')}',
        tag: 'Cloud',
      );
      return null;
    }
  }

  /// 上传前的硬上限预检：单文件上限与 manifest 文件数
  ///
  /// 不预检的话，差量路会先把能传的都传完、最后建快照才被拒；整包路要白打包一次
  static void _checkUploadLimits(CloudSaveQuota? quota, CloudManifest manifest) {
    if (quota == null) return;
    final maxFile = quota.maxFileSizeBytes;
    if (maxFile != null) {
      for (final entry in [
        ...manifest.includedFiles.map((file) => (file.entryPath, file.size)),
        ...manifest.includedModBytes.map((mod) => (mod.fileName, mod.size)),
      ]) {
        if (entry.$2 > maxFile) {
          throw MdtbbsException(
            message:
                '「${entry.$1}」有 ${formatBytes(entry.$2)}，'
                '超过云端单文件上限 ${formatBytes(maxFile)}；先在设置里关掉「随云包带上模组字节」或换小一点的存档',
          );
        }
      }
    }
    final maxFiles = quota.manifestMaxFiles;
    if (maxFiles != null && manifest.includedFiles.length > maxFiles) {
      throw MdtbbsException(
        message:
            '本机有 ${manifest.includedFiles.length} 份文件，'
            '超过云端清单上限 $maxFiles 份',
      );
    }
  }

  /// 这次要传哪些 blob
  ///
  /// 只信服务端说「已有」的：既不在 exists 也不在 missing 的一律当作要传，
  /// 内容寻址重传是安全的，比引用一个不存在的 blob 好
  static Future<Map<String, CloudSaveManifestFile>> _missingBlobs({
    required String accessToken,
    required List<CloudSaveManifestFile> files,
    CancelToken? cancelToken,
  }) async {
    final check = await MdtbbsCloudSaveApi.checkBlobs(
      accessToken: accessToken,
      sha256: {for (final file in files) file.sha256}.toList(),
      cancelToken: cancelToken,
    );
    return {
      for (final file in files)
        if (!check.exists.contains(file.sha256)) file.sha256: file,
    };
  }

  /// 建快照前复核：扫描时列出的文件现在还在、大小没变
  ///
  /// 只 stat 不读字节，很便宜；变了的直接报错，不去传一份错的内容
  static void _checkUploadSources(
    Map<String, String> paths,
    List<CloudSaveManifestFile> files,
  ) {
    for (final file in files) {
      final local = paths[file.sha256];
      if (local == null) continue;
      final source = File(local);
      if (!source.existsSync() || source.lengthSync() != file.size) {
        throw MdtbbsException(
          message: '本机文件在扫描后变了：${file.path}，请重试上传',
        );
      }
    }
  }

  /// 差量上传：只传服务端缺的文件内容，再用 manifest 建快照
  static Future<CloudSaveUploadResult> _uploadManifest({
    required String accessToken,
    required String account,
    required Mindustry version,
    required CloudSaveSlot slot,
    required String deviceName,
    required CloudSaveUploadReason reason,
    required CloudSaveConflictPolicy conflictPolicy,
    required String? confirmCurrentSnapshotId,
    required bool includePreviews,
    required bool includeModBytes,
    required bool Function(CloudModEntry mod)? includeBytesWhen,
    CloudSaveQuota? quota,
    void Function(String status)? onStatus,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    // 私有模组先看能不能从网上下回来：能就只记下载地址，不带字节（省配额）
    var sources = const CloudModSources([]);
    if (includeBytesWhen != null) {
      onStatus?.call('检查模组来源');
      final probe = await _scanManifest(
        version: version,
        deviceName: deviceName,
        includePreviews: false,
      );
      final override = CloudSaveService.debugClassifySourcesOverride;
      sources = override != null
          ? await override(mods: probe.mods)
          : await classifyUploadSources(
              mods: probe.mods,
              officialKeys: await officialModKeys(),
              onStatus: onStatus,
            );
    }
    final linkable = {
      for (final source in sources.sources) source.internalName.toLowerCase(),
    };

    onStatus?.call('扫描本机存档');
    final manifest = await _scanManifest(
      version: version,
      deviceName: deviceName,
      includePreviews: includePreviews,
      includeModBytes: includeModBytes,
      includeBytesWhen: includeBytesWhen == null
          ? null
          : (mod) =>
                includeBytesWhen(mod) &&
                !linkable.contains((mod.internalName ?? '').toLowerCase()),
    );
    _checkUploadLimits(quota, manifest);
    final built = _manifestPayloadOf(manifest, version);
    var payload = built.payload;
    if (payload.files.isEmpty) {
      throw const MdtbbsException(message: '没有可上传的文件');
    }

    // 差量路没有整包那种「打包时逐份复核」：建快照前先确认这些文件还在、
    // 大小没变（哈希来自缓存时尤其重要），否则会记上一份早就不存在的内容
    _checkUploadSources(built.paths, payload.files);

    // 「这个私有模组去哪下」服务端存不下（mods 元数据只留 4 个字段），
    // 当成一个普通小文件放进快照，换设备恢复时照着下
    if (!sources.isEmpty) {
      final sidecarPath = p.join(version.dataPath, CloudModSources.fileName);
      final sidecarBytes = utf8.encode(sources.encode());
      File(sidecarPath).writeAsStringSync(
        utf8.decode(sidecarBytes),
        flush: true,
      );
      final sidecarSha = sha256OfBytes(sidecarBytes);
      built.paths[sidecarSha] = sidecarPath;
      payload = CloudSaveManifestPayload(
        files: [
          ...payload.files,
          CloudSaveManifestFile(
            path: CloudModSources.fileName,
            size: sidecarBytes.length,
            sha256: sidecarSha,
          ),
        ],
        game: payload.game,
        save: payload.save,
        mods: payload.mods,
      );
      addLog(
        .info,
        '模组来源清单已放进快照：${sources.sources.length} 个模组不带字节',
        tag: 'Cloud',
      );
    }

    onStatus?.call('检查云端已有文件');
    var missing = await _missingBlobs(
      accessToken: accessToken,
      files: payload.files,
      cancelToken: cancelToken,
    );

    var guard = await _makeRoomForUpload(
      accessToken: accessToken,
      slot: slot,
      newBytes: missing.values.fold(0, (sum, file) => sum + file.size),
      quota: quota,
      onStatus: onStatus,
      cancelToken: cancelToken,
    );
    if (guard.deletedSnapshots > 0) {
      // 清理删掉的旧快照可能正是这次要复用的 blob 的最后引用：重新问一次哪些要传
      missing = await _missingBlobs(
        accessToken: accessToken,
        files: payload.files,
        cancelToken: cancelToken,
      );
      final again = await _makeRoomForUpload(
        accessToken: accessToken,
        slot: slot,
        newBytes: missing.values.fold(0, (sum, file) => sum + file.size),
        onStatus: onStatus,
        cancelToken: cancelToken,
      );
      guard = CloudQuotaGuard(
        deletedSnapshots: guard.deletedSnapshots + again.deletedSnapshots,
        freedBytes: guard.freedBytes + again.freedBytes,
        remainingBytes: again.remainingBytes,
      );
    }

    var uploaded = 0;
    var uploadedBytes = 0;
    Future<void> uploadBlobs(Map<String, CloudSaveManifestFile> files) async {
      if (files.isEmpty) return;
      // 进度按「本轮已传完的 + 当前文件已传的」累计，避免每换文件归零或补传轮超 100%
      final totalBytes = files.values.fold(0, (sum, file) => sum + file.size);
      var roundUploadedBytes = 0;
      for (final file in files.values) {
        if (cancelToken?.isCancelled ?? false) {
          throw const MdtbbsException(message: '已取消');
        }
        final localPath = built.paths[file.sha256];
        final source = localPath == null ? null : File(localPath);
        if (source == null || !source.existsSync()) {
          throw MdtbbsException(message: '本机文件不见了：${file.path}');
        }
        final bytes = source.readAsBytesSync();
        if (bytes.length != file.size || sha256OfBytes(bytes) != file.sha256) {
          throw MdtbbsException(message: '文件在上传前发生变化：${file.path}');
        }
        onStatus?.call('上传 ${file.path}（${uploaded + 1}/${files.length}）');
        final session = await MdtbbsCloudSaveApi.createBlobUpload(
          accessToken: accessToken,
          sha256: file.sha256,
          size: file.size,
          cancelToken: cancelToken,
        );
        if (!session.noUploadRequired) {
          final baseBytes = roundUploadedBytes;
          await MdtbbsCloudSaveApi.putBlobBytes(
            accessToken: accessToken,
            upload: session,
            bytes: bytes,
            onSendProgress: onSendProgress == null
                ? null
                : (sent, _) => onSendProgress(
                    (baseBytes + sent).clamp(0, totalBytes),
                    totalBytes,
                  ),
            cancelToken: cancelToken,
          );
        }
        uploaded++;
        uploadedBytes += file.size;
        roundUploadedBytes += file.size;
      }
    }

    await uploadBlobs(missing);
    addLog(
      .info,
      '差量上传：清单 ${payload.files.length} 个文件，已有 '
      '${payload.files.length - missing.length}，上传 $uploaded 个'
      '（${formatBytes(uploadedBytes)}）',
      tag: 'Cloud',
    );

    final idempotencyKey = uploadIdempotencyKey(
      slotId: slot.id,
      baseSnapshotId: slot.currentSnapshotId,
      deviceName: deviceName,
      reason: reason,
      contentSha256: sha256OfBytes(
        utf8.encode(
          [
            for (final file in payload.files) '${file.path}:${file.sha256}',
          ].join('\n'),
        ),
      ),
      manifestMode: true,
    );

    _markUploadInFlight(
      slotId: slot.id,
      deviceName: deviceName,
      contentSha256: idempotencyKey,
      idempotencyKey: idempotencyKey,
    );

    onStatus?.call('创建云端快照');
    CloudSaveSnapshot? snapshot;
    // 检查与建快照之间 blob 仍可能失效（GC / 上传会话过期）：按 details 里缺的 sha 补传后重试一次
    for (var attempt = 0; ; attempt++) {
      try {
        snapshot = await MdtbbsCloudSaveApi.createManifestSnapshot(
          accessToken: accessToken,
          slotId: slot.id,
          manifest: payload,
          baseSnapshotId: slot.currentSnapshotId,
          reason: reason,
          conflictPolicy: conflictPolicy,
          confirmCurrentSnapshotId: confirmCurrentSnapshotId,
          game: CloudSaveGameInfo(
            version: version.release,
            build: version.versionNumber ?? version.releaseInt,
          ),
          save: CloudSaveService._displayInfoOf(CloudSaveService._newestSave(manifest)?.meta),
          mods: _CloudSaveRestore._modsOf(manifest),
          deviceId: deviceName,
          idempotencyKey: idempotencyKey,
          cancelToken: cancelToken,
        );
        break;
      } on MdtbbsException catch (error) {
        final missingShas = error.code == 'SAVE_BLOB_MISSING'
            ? error.missingBlobShas
            : const <String>[];
        if (attempt == 0 && missingShas.isNotEmpty) {
          addLog(
            .warning,
            '云端说还有 ${missingShas.length} 个文件没传上去，补传后重试',
            tag: 'Cloud',
          );
          final retry = {
            for (final file in payload.files)
              if (missingShas.contains(file.sha256)) file.sha256: file,
          };
          await uploadBlobs(retry);
          continue;
        }
        if (!error.isConflict) rethrow;
      final head = await MdtbbsCloudSaveApi.slot(
        accessToken: accessToken,
        slotId: slot.id,
        cancelToken: cancelToken,
      );
        throw CloudSaveConflictException(
          cause: error,
          outcome: CloudSaveService.outcomeOf(
            slot: head,
            state: CloudSaveService.localState(version),
            manifest: manifest,
          ),
        );
      }
    }

    final headId =
        snapshot?.id ??
        (await MdtbbsCloudSaveApi.slot(
          accessToken: accessToken,
          slotId: slot.id,
          cancelToken: cancelToken,
        )).currentSnapshotId;
    await CloudSaveService._rememberSynced(
      version,
      account: account,
      slotId: slot.id,
      snapshotId: headId,
      files: built.hashes,
    );
    return CloudSaveUploadResult(
      slot: slot,
      snapshot: snapshot,
      archiveBytes: uploadedBytes,
      dropped: const [],
      quotaGuard: guard,
      alreadyUpToDate: snapshot?.raw['no_changes'] == true,
    );
  }

  /// 扫描本机并复用哈希缓存
  static Future<CloudManifest> _scanManifest({
    required Mindustry version,
    required String deviceName,
    bool includePreviews = false,
    bool includeModBytes = false,
    bool Function(CloudModEntry mod)? includeBytesWhen,
  }) async {
    final cache = CloudHashCache.load(CloudSaveService.hashCachePath);
    try {
      return await CloudManifest.scan(
        version: version,
        deviceName: deviceName,
        account: CloudSaveService.currentAccountId,
        includePreviews: includePreviews,
        includeModBytes: includeModBytes,
        includeBytesWhen: includeBytesWhen,
        cache: cache,
      );
    } finally {
      cache.save();
    }
  }

  /// 把本机清单映射成服务端 manifest + 本地路径 / 哈希
  static ({
    CloudSaveManifestPayload payload,
    Map<String, String> paths,
    Map<String, String> hashes,
  })
  _manifestPayloadOf(CloudManifest manifest, Mindustry version) {
    final dataPath = version.dataPath;
    final files = <CloudSaveManifestFile>[];
    final paths = <String, String>{};
    final hashes = <String, String>{};
    for (final file in manifest.includedFiles) {
      final path = file.entryPath;
      final local = p.join(dataPath, path);
      files.add(
        CloudSaveManifestFile(path: path, size: file.size, sha256: file.sha256),
      );
      paths.putIfAbsent(file.sha256, () => local);
      hashes[path] = file.sha256;
    }
    for (final mod in manifest.includedModBytes) {
      final folder = mod.isCopper ? 'copper/mods' : 'mods';
      final path = p.posix.join(folder, mod.fileName);
      files.add(
        CloudSaveManifestFile(path: path, size: mod.size, sha256: mod.sha256),
      );
      paths.putIfAbsent(
        mod.sha256,
        () => p.join(modsDirPathIn(dataPath, copper: mod.isCopper), mod.fileName),
      );
    }
    // 基线要跟本机清单同一套键：模组不分是否随包带字节都记，
    // 否则同步状态永远觉得「本机变了」，每次退出都会白传一遍
    for (final mod in manifest.mods) {
      final folder = mod.isCopper ? 'copper/mods' : 'mods';
      hashes[p.posix.join(folder, mod.fileName)] = mod.sha256;
    }
    final display = CloudSaveService._displayInfoOf(CloudSaveService._newestSave(manifest)?.meta);
    return (
      payload: CloudSaveManifestPayload(
        files: files,
        game: {
          'version': manifest.game.release,
          if (manifest.game.build != null) 'build': manifest.game.build,
        },
        save: display?.toJson(),
        mods: [for (final mod in _CloudSaveRestore._modsOf(manifest)) mod.toJson()],
      ),
      paths: paths,
      hashes: hashes,
    );
  }

  /// 按跨设备规则决定是否静默同步云端槽位格式尾标（防止 PC ↔ 手机反复翻牌改名）
  ///
  /// 规则见 [CloudSaveService.shouldUpdateSlotFormatTag]；失败仅记日志，不阻塞上传
  static Future<void> _syncSlotBodyFormatTagQuietly({
    required String accessToken,
    required CloudSaveSlot slot,
    required Mindustry version,
    required String deviceName,
    CancelToken? cancelToken,
  }) async {
    if (!CloudSaveService.shouldUpdateSlotFormatTag(
      existingSlotName: slot.name,
      localFormat: version.bodyFormat,
      localUsesCopperLoader: version.isViaLoader,
      isAndroid: Platform.isAndroid,
    )) {
      return;
    }
    try {
      final isDefault =
          CloudSaveService.isDefaultSlotName(slot.name) ||
          CloudSaveService.profileIdOf(version) == 'default';
      final boundTag =
          CloudSaveService.boundTagOfSlotName(slot.name) ?? version.tag;
      final signature = cloudSignatureForSlot(slot.id);
      final updatedName = CloudSaveService.slotNameFor(
        deviceName: deviceName,
        game: CloudGameInfo.fromVersion(version),
        boundTag: isDefault ? null : boundTag,
        isDefault: isDefault,
        signatureShort: cloudSignatureShort(signature),
      );
      await MdtbbsCloudSaveApi.renameSlot(
        accessToken: accessToken,
        slotId: slot.id,
        name: updatedName,
        cancelToken: cancelToken,
      );
    } on Object catch (error) {
      addLog(
        .warning,
        '同步云槽位文件类型标记失败（不影响上传）：${removeNewlines('$error')}',
        tag: 'Cloud',
      );
    }
  }

  /// 把没用完的上传会话交回去（服务端据此释放它占的配额）
  ///
  /// 收尾动作，尽力而为：不带用户那个 cancelToken，取消后拿它发请求会立刻再被取消；
  /// 失败也只记日志，别盖住真正的错
  static Future<void> _releaseUploadQuietly({
    required String accessToken,
    required String uploadId,
  }) async {
    try {
      await MdtbbsCloudSaveApi.cancelUpload(
        accessToken: accessToken,
        uploadId: uploadId,
      );
      addLog(.info, '已交回未完成的上传会话：$uploadId', tag: 'Cloud');
    } on Object catch (error) {
      addLog(.warning, '交回上传会话失败（$uploadId）：$error', tag: 'Cloud');
    }
  }

  /// 上传前看额度够不够；不够就删**最旧的未固定快照**腾地方
  ///
  /// 服务端的保留策略按版本数清（每槽位 20 个未固定 / 90 天），**不按容量** ⇒
  /// 存档一大就会顶满 200 MiB；这里只做两件事：
  /// - 额度够 / 读不到额度（服务端没给、请求失败）⇒ 直接放行，交给服务端判
  /// - 额度不够 ⇒ 从最旧的未固定快照开始删（**固定的与当前 head 不碰**），
  ///   删完还差就抛 [MdtbbsException]（码 `QUOTA_INSUFFICIENT`），**不上传**
  static Future<CloudQuotaGuard> _makeRoomForUpload({
    required String accessToken,
    required CloudSaveSlot slot,
    required int newBytes,
    CloudSaveQuota? quota,
    void Function(String status)? onStatus,
    CancelToken? cancelToken,
  }) async {
    final CloudSaveQuota quotaNow;
    if (quota != null) {
      quotaNow = quota;
    } else {
      try {
        quotaNow = await MdtbbsCloudSaveApi.quota(
          accessToken: accessToken,
          cancelToken: cancelToken,
        );
      } catch (error) {
        addLog(
          .warning,
          '读不到云端配额，跳过空间检查：${removeNewlines('$error')}',
          tag: 'Cloud',
        );
        return const CloudQuotaGuard();
      }
    }
    final limit = quotaNow.limitBytes;
    final used = quotaNow.usedBytes;
    // 服务端没给额度就别拿猜出来的数字拦玩家
    if (limit == null || used == null) {
      return CloudQuotaGuard(remainingBytes: quotaNow.remainingBytes);
    }
    if (used + newBytes <= limit) {
      return CloudQuotaGuard(remainingBytes: limit - used - newBytes);
    }

    onStatus?.call('云端空间不够，清理旧快照');
    final page = await MdtbbsCloudSaveApi.listSnapshots(
      accessToken: accessToken,
      slotId: slot.id,
      limit: 100,
      cancelToken: cancelToken,
    );
    final head = slot.currentSnapshotId;
    final candidates =
        page.snapshots.where((item) => !item.pinned && item.id != head).toList()
          ..sort(
            (a, b) => (a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                  b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                ),
          );

    // 删一个就重读一次额度：计费是**去重后的唯一 blob**，拿快照逻辑大小当腾出的字节
    // 会高估（旧快照与 head 共享绝大多数 blob，删了可能一个计费字节都没释放）
    var deleted = 0;
    var usedNow = used;
    for (final snapshot in candidates) {
      if (usedNow + newBytes <= limit) break;
      try {
        await MdtbbsCloudSaveApi.deleteSnapshot(
          accessToken: accessToken,
          slotId: slot.id,
          snapshotId: snapshot.id,
          cancelToken: cancelToken,
        );
      } catch (error) {
        addLog(
          .warning,
          '删旧快照 ${snapshot.id} 失败：${removeNewlines('$error')}',
          tag: 'Cloud',
        );
        continue;
      }
      deleted++;
      addLog(
        .info,
        '云端空间不够，删掉第 ${snapshot.revision ?? 0} 版旧快照',
        tag: 'Cloud',
      );
      try {
        final after = await MdtbbsCloudSaveApi.quota(
          accessToken: accessToken,
          cancelToken: cancelToken,
        );
        final before = usedNow;
        usedNow = after.usedBytes ?? usedNow;
        // 删了快照但占用没降：说明这些内容还被别的快照共享，再删也腾不出空间，
        // 继续删只会白丢用户的历史
        if (usedNow >= before && snapshot.size != null) {
          addLog(
            .info,
            '删掉第 ${snapshot.revision ?? 0} 版后占用没有下降（内容被其它快照共享），'
            '不再继续删历史',
            tag: 'Cloud',
          );
          break;
        }
      } catch (error) {
        // 读不到就按删掉的快照大小估，别在这里中断上传
        usedNow = (usedNow - (snapshot.size ?? 0)).clamp(0, usedNow);
        addLog(
          .warning,
          '清理后读不到配额，按快照大小估算：${removeNewlines('$error')}',
          tag: 'Cloud',
        );
      }
    }

    final stillShort = usedNow + newBytes - limit;
    if (stillShort > 0) {
      final logical = quotaNow.logicalBytes;
      throw MdtbbsException(
        code: 'QUOTA_INSUFFICIENT',
        message:
            '云端空间不够：这次要 ${formatBytes(newBytes)}，'
            '清掉 $deleted 个旧快照后还差 ${formatBytes(stillShort)}'
            '${logical == null ? '' : '（快照合计 ${formatBytes(logical)}，'
                      '占用按去重后的内容算）'}；'
            '先把要长期留的版本固定住、再删掉一些旧快照后重试',
      );
    }
    return CloudQuotaGuard(
      deletedSnapshots: deleted,
      freedBytes: used - usedNow,
      remainingBytes: limit - usedNow - newBytes,
    );
  }

}
