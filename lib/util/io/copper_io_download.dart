part of 'copper_io.dart';

extension CopperIODownload on CopperIO {
  // ---- Download ----

  ///重试前的等待：指数退避 + 全抖动
  ///
  ///固定间隔会让同时失败的多个分块在同一时刻重试（惊群）；封顶则保证长断网时
  ///重试间隔不会无限拉长
  Duration _retryDelay(int attempt) {
    final ceilingMs = min(CopperIO._retryBackoffCapMs, CopperIO._retryBackoffBaseMs << attempt);
    return Duration(milliseconds: _random.nextInt(ceilingMs + 1));
  }

  ///统一分块下载：能拿到大小且服务端支持 Range 且足够大 → 多分块并发
  ///（临时分块可断点续传）；否则退化为单流下载
  ///
  ///[speedLimit] / [chunkCount] 不传时使用 config 默认值；speedLimit<=0 表示不限速；
  ///进度通过 [onStatus] 持续回调 [HttpDownloadState]（含分块明细）
  ///
  ///官方直连失败（网络类错误）时回退镜像：按排名换节点再试，最后才报错
  Future<void> download({
    required String url,
    required String savePath,
    int? speedLimit,
    int? chunkCount,
    CancelToken? cancelToken,
    bool deleteOnError = true,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
    Map<String, String>? headers,
  }) async {
    _ensureInit();
    const retryLimit = CopperIO._defaultRetryLimit;
    final session = _DownloadSession(
      url: url,
      savePath: savePath,
      cancelToken: cancelToken,
      deleteOnError: deleteOnError,
    );
    final host = Uri.tryParse(url)?.host ?? url;
    addLog(
      .debug,
      '开始下载：${logSafeUrl(url)} → $savePath'
      '（镜像策略 ${_mirrorStrategy.name}，重试上限 $retryLimit）',
      tag: 'Download',
    );
    _emitDownloadLog(
      onLog,
      '开始下载（$host）',
      detail: '目标：$savePath\n镜像策略：${_mirrorStrategy.name}',
    );
    try {
      await _githubFallback(
        url,
        (effectiveUrl) => _downloadOnce(
          session: session,
          url: effectiveUrl,
          speedLimit: speedLimit,
          chunkCount: chunkCount,
          retryLimit: retryLimit,
          onStatus: onStatus,
          onLog: onLog,
          headers: headers,
        ),
        //下载优先找支持 Range 的节点：能分块并发 + 断点续传；并行探测走 512KB 样片吞吐竞速
        preferRange: true,
        forDownload: true,
        cancelToken: cancelToken,
        headers: headers,
        onLog: onLog,
      );
    } catch (e) {
      //所有路由都失败才清现场：中途失败要留着给镜像回退 / 用户重试接着下。
      //预算用尽属于「网络太差、下次接着下」：它记着的水位最有价值，别清
      final keepPartial = e is DownloadBudgetExceeded;
      if (!session.userCancelled) {
        _emitDownloadLog(
          onLog,
          '下载终止（$host）',
          level: DownloadLogLevel.error,
          detail: describeDownloadError(e, cancelToken: cancelToken),
        );
      }
      if (session.deleteOnError && !session.userCancelled && !keepPartial) {
        await _cleanupPartial(File(session.partialPath), session.metaPath);
      }
      rethrow;
    }
  }

  Future<void> _downloadOnce({
    required _DownloadSession session,
    required String url,
    int? speedLimit,
    int? chunkCount,
    int retryLimit = 5,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
    Map<String, String>? headers,
  }) async {
    //每开始一条路由就记一次预算：死链路上最多试几次就得放弃
    session.budget.notePhaseStart();
    session.budget.noteAttempt('连接 ${Uri.tryParse(url)?.host ?? url}');
    final cancelToken = session.cancelToken;
    final effectiveSpeedLimit = speedLimit ?? _defaultSpeedLimitBytes;
    final effectiveChunkCount = max(1, chunkCount ?? _defaultChunkCount);

    // HEAD 只为探大小 / Range 支持，失败不该让整个下载失败：有些站点不允许 HEAD，会返回 405；
    // 此时退化为单流，大小改由 GET 响应头补齐（见 _downloadSingleStream）
    var totalSize = 0;
    var rangeSupported = false;
    //HEAD 因为链路问题没答：单流只给一次机会，别在死链路上耗满一轮重试
    var headLinkBroken = false;
    String? etag;
    try {
      final headResp = await _dio!.head(
        url,
        //探大小 / Range / ETag：探不到就退单流，不值得在这儿等太久
        options: Options(
          headers: headers,
          connectTimeout: CopperIO._probeConnectTimeout,
          receiveTimeout: CopperIO._probeReceiveTimeout,
        ),
        cancelToken: cancelToken,
      );
      totalSize =
          int.tryParse(headResp.headers.value('content-length') ?? '0') ?? 0;
      rangeSupported =
          headResp.headers.value('accept-ranges')?.toLowerCase() == 'bytes';
      //续传/重试带 If-Range 用：源一变服务器就回整包，避免新旧数据拼在一起
      etag = headResp.headers.value('etag');
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      if (isTransportFailure(e)) {
        final mirror = GithubMirror.instance;
        //有别的路可走就尽快换路：直连 HEAD 不通但镜像可用，或这次本来就是某个镜像节点。
        //否则（单源、没有镜像可换）别判死：有的源 HEAD 慢、GET 却能在 30 秒里吐出数据
        final canSwitchSource =
            (GithubMirror.isGithubUrl(url) &&
                mirror.enabled &&
                mirror.allNodes.isNotEmpty) ||
            mirror.isMirrorUrl(url);
        if (canSwitchSource) rethrow;
        //没有镜像可换：只给单流一次机会，别在死链路上耗满一轮重试（实测要 134s）
        headLinkBroken = true;
      }
      // 405 / 501 这类「不认 HEAD」不是链路问题：退化为单流，大小改由 GET 响应头补齐
    }

    //探到大小后按体积放宽预算时限（用户限速更低时按限速估）
    session.budget.applySize(totalSize, speedLimit: effectiveSpeedLimit);

    if (totalSize <= 0 || !rangeSupported || totalSize < 2 * MB) {
      final reason = totalSize <= 0
          ? '未知文件大小'
          : (!rangeSupported ? '服务端不支持 Range' : '文件小于 2MB');
      _emitDownloadLog(
        onLog,
        '使用单流下载（$reason）',
        detail: totalSize > 0
            ? '文件大小：${(totalSize / MB).toStringAsFixed(2)} MB | 来源：${Uri.tryParse(url)?.host ?? url}'
            : '来源：${Uri.tryParse(url)?.host ?? url}',
      );
      await _downloadSingleStream(
        session: session,
        url: url,
        totalSize: totalSize,
        speedLimit: effectiveSpeedLimit,
        retryLimit: retryLimit,
        //HEAD 已经判过这条链路不行：单流只给一次机会（1 = 再试一趟），
        //不给 0 是因为非 GitHub 单源没有镜像可换，一次抖动就判死太狠
        transportRetryLimit: headLinkBroken ? 1 : null,
        onStatus: onStatus,
        onLog: onLog,
        headers: headers,
      );
      return;
    }

    await _downloadChunkedWithFallback(
      session: session,
      url: url,
      totalSize: totalSize,
      chunkCount: effectiveChunkCount,
      speedLimit: effectiveSpeedLimit,
      etag: etag,
      retryLimit: retryLimit,
      onStatus: onStatus,
      onLog: onLog,
      headers: headers,
    );
  }

  ///整单重来的上限：一个分块把重试用尽后，值得带着已下部分再跑一遍
  ///
  ///单块预算只覆盖「同一个连接反复失败」，覆盖不了「这一段时间整条链路都不行」；
  ///而 `.part` 里的水位是现成的续传现场，整单再来一次只补没下完的那几块。
  ///实测真实链路 82MB 那次就是单块连着 4 次建连失败、整份白下
  static const int _chunkedWholeRetryLimit = 1;

  ///走分块并发；服务端忽略 Range 时退化为单流整包
  ///
  ///「HEAD 广播 Accept-Ranges、带 Range 的 GET 却回 200」在代理 / 网关上并不罕见，
  ///那种响应不能往分块区间里写，只能整包重下
  Future<void> _downloadChunkedWithFallback({
    required _DownloadSession session,
    required String url,
    required int totalSize,
    required int chunkCount,
    int? speedLimit,
    String? etag,
    int retryLimit = 5,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
    Map<String, String>? headers,
  }) async {
    for (var attempt = 0; ; attempt++) {
      //整单重来也要花预算：死链路上最多几次，别四层相乘
      if (attempt > 0) {
        session.budget.notePhaseStart();
        session.budget.noteAttempt('整单重来');
      }
      try {
        await _downloadChunked(
          session: session,
          url: url,
          totalSize: totalSize,
          chunkCount: chunkCount,
          speedLimit: speedLimit,
          etag: etag,
          retryLimit: retryLimit,
          onStatus: onStatus,
          onLog: onLog,
          headers: headers,
        );
        return;
      } on _SwitchToMirrorSlowDirect {
        rethrow;
      } on _RangeIgnored {
        addLog(
          .debug,
          '服务端忽略 Range（带 Range 的 GET 回了整包），退化为单流下载：${logSafeUrl(url)}',
          tag: 'Download',
        );
        _emitDownloadLog(
          onLog,
          '服务端忽略 Range，退化为单流下载',
          level: DownloadLogLevel.warning,
        );
        session.budget.notePhaseStart();
        session.budget.noteAttempt('忽略 Range 后退化为单流');
        await _downloadSingleStream(
          session: session,
          url: url,
          totalSize: totalSize,
          speedLimit: speedLimit,
          retryLimit: retryLimit,
          onStatus: onStatus,
          onLog: onLog,
          headers: headers,
        );
        return;
      } on ChunkDownloadFailed catch (error) {
        //统一分类：取消 / 预算 / 写盘 / 上游答复都不值得整单再来一遍
        final kind = _classifyDownloadError(
          error,
          cancelToken: session.cancelToken,
        );
        final canRetry =
            kind != _DownloadErrorKind.cancelled &&
            kind != _DownloadErrorKind.budget &&
            kind != _DownloadErrorKind.write &&
            attempt < _chunkedWholeRetryLimit;
        if (!canRetry) rethrow;
        addLog(
          .warning,
          '分块 ${error.index + 1} 下载失败（${error.reason}），'
          '带着已下部分整单再来一次：${logSafeUrl(url)}',
          tag: 'Download',
        );
        _emitDownloadLog(
          onLog,
          '分块 ${error.index + 1} 失败，保留进度整单重试',
          level: DownloadLogLevel.warning,
          detail: describeDownloadError(error),
        );
      }
    }
  }

  ///单流下载：整份顺序写，中途断流就带 `Range` 试着接着下
  ///
  ///无 Range 的站点（只认 GET 的接口、把 Range 裁掉的网关）也要扛得住弱网：
  ///不能一断就整单失败。服务器不认 Range（回 200 而不是 206）时整份重来
  Future<void> _downloadSingleStream({
    required _DownloadSession session,
    required String url,
    required int totalSize,
    int? speedLimit,
    int retryLimit = 5,
    //连接类失败的重试上限（null = 用默认那档；HEAD 已判链路不通时传 1）
    int? transportRetryLimit,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
    Map<String, String>? headers,
  }) async {
    //单流也走「先写 .part 再改名」：直接截断目标文件的话，下载失败会把原来那份好文件毁掉
    final partialPath = session.partialPath;
    final partialFile = File(partialPath);
    await partialFile.parent.create(recursive: true);

    final rateLimiter = speedLimit != null && speedLimit > 0
        ? _RateLimiter(speedLimit)
        : null;

    final state = HttpDownloadState(
      total: totalSize,
      status: HttpDownloadStatus.connecting,
    );

    ///安全通知：界面回调抛异常不该把下载带走
    void notify() {
      try {
        onStatus?.call(state);
      } catch (_) {}
    }

    // 分工：notifier → SpeedCalculator → state.speed
    //       stream loop → state.downloaded, state.progress
    //       timer → 只读取 state 回调
    final notifier = ValueNotifier<int>(0);
    final speedCalc = SpeedCalculator(
      dataNotifier: notifier,
      updateCallback: (s) => state.speed = s,
    );

    Timer? periodicTimer;

    //低速看门狗：单流只有一条连接，涓流时没有别的连接可比，只能按自身速率判
    CancelToken? attemptCancel;
    var lowSpeedAborted = false;
    var lowSpeedWindowAt = DateTime.now();
    var lowSpeedWindowBytes = 0;

    final slowDirectWatcher = _SlowDirectWatcher(
      enabled:
          _mirrorStrategy == MirrorStrategy.githubFirst &&
          GithubMirror.isGithubUrl(url) &&
          GithubMirror.instance.enabled &&
          (speedLimit == null || speedLimit <= 0),
      url: url,
      headers: headers,
      parentCancelToken: session.cancelToken,
      probeFasterMirror: _probeFasterMirrorForSlowDirect,
      onSwitchReady: () {
        final current = attemptCancel;
        if (current != null && !current.isCancelled) {
          current.cancel('switch-mirror');
        }
      },
    );

    void checkLowSpeed() {
      slowDirectWatcher.tick(
        downloaded: state.downloaded,
        totalSize: state.total,
      );
      if (slowDirectWatcher.pendingSwitch != null) return;
      final current = attemptCancel;
      if (current == null || current.isCancelled) return;
      final seconds =
          DateTime.now().difference(lowSpeedWindowAt).inMilliseconds / 1000;
      if (seconds < CopperIO._lowSpeedWindow.inSeconds) return;
      final bytes = state.downloaded - lowSpeedWindowBytes;
      lowSpeedWindowAt = DateTime.now();
      lowSpeedWindowBytes = state.downloaded;
      final rate = bytes / seconds;
      if (rate >= CopperIO._minDownloadRateBytes) return;
      lowSpeedAborted = true;
      current.cancel('低速');
      addLog(
        .debug,
        '单流速率过低（${(rate / KB).toStringAsFixed(0)}KB/s 持续 '
        '${CopperIO._lowSpeedWindow.inSeconds}s），断开重连',
        tag: 'Download',
      );
      _emitDownloadLog(
        onLog,
        '单流速率过低，断开重连',
        level: DownloadLogLevel.warning,
        detail: '${(rate / KB).toStringAsFixed(0)} KB/s 持续 ${CopperIO._lowSpeedWindow.inSeconds}s',
      );
    }

    //用户自己限了速就别开看门狗：慢是用户要求的（aria2 的 lowest-speed-limit 同理）
    final lowSpeedTimer = (speedLimit != null && speedLimit > 0)
        ? null
        : Timer.periodic(CopperIO._lowSpeedCheckInterval, (_) => checkLowSpeed());

    try {
      notify();

      //重试之间 state 一直留着：不来回切 failed / connecting，界面不闪
      for (var attempt = 0; ; attempt++) {
        IOSink? sink;
        //这一趟开始时的已收字节：判断「这趟到底收到过数据没有」
        final attemptStartDownloaded = state.downloaded;
        //每趟自己的取消令牌：低速看门狗断这条连接时不能当成用户取消
        attemptCancel = CancelToken();
        final thisAttemptCancel = attemptCancel;
        session.cancelToken?.whenCancel.then((_) {
          if (!thisAttemptCancel.isCancelled) thisAttemptCancel.cancel();
        });
        lowSpeedWindowAt = DateTime.now();
        lowSpeedWindowBytes = state.downloaded;
        try {
          final resumeFrom = attemptStartDownloaded;
          final response = await _dio!.get(
            url,
            options: Options(
              responseType: ResponseType.stream,
              //下载这一档：建连给足，接收用停滞看门狗
              connectTimeout: CopperIO._downloadConnectTimeout,
              //停滞看门狗：两次数据之间超过它没字节，dio 就断掉这条连接
              receiveTimeout: CopperIO._downloadIdleTimeout,
              headers: {
                ...?headers,
                //已经下过一段就按续传问一次；服务器不认（回 200）下面会整份重写
                if (resumeFrom > 0) 'Range': 'bytes=$resumeFrom-',
              },
            ),
            cancelToken: thisAttemptCancel,
          );

          if (state.total <= 0) {
            state.total =
                int.tryParse(response.headers.value('content-length') ?? '0') ??
                0;
          }

          //续传请求只有真回了 206 才能接着写；回 200 说明整包重发过来了
          var isPartial = response.statusCode == 206;
          if (resumeFrom > 0 && isPartial) {
            //网关可能回 206 但区间起点不对：那段 body 既不能当整包写、也不能往旧数据后面拼，
            //只能把进度归零后当失败重试（下一趟不带 Range 整份重下）
            final rangeStart = _contentRangeStart(
              response.headers.value('content-range'),
            );
            if (rangeStart != null && rangeStart != resumeFrom) {
              state.downloaded = 0;
              notifier.value = 0;
              session.budget.resetProgress();
              throw HttpException(
                'Content-Range 起点不符（要 $resumeFrom，回 $rangeStart）',
              );
            }
          }
          if (resumeFrom > 0 && !isPartial) {
            state.downloaded = 0;
            notifier.value = 0;
            session.budget.resetProgress();
          }

          state.status = HttpDownloadStatus.downloading;
          periodicTimer ??= Timer.periodic(const Duration(milliseconds: 100), (
            _,
          ) {
            notify();
          });

          //续上了就 append（保住已下那段），否则 truncate 整份重写
          sink = partialFile.openWrite(
            mode: resumeFrom > 0 && isPartial
                ? FileMode.append
                : FileMode.write,
          );
          await for (final chunk in (response.data as ResponseBody).stream) {
            if (session.cancelToken?.isCancelled == true) break;

            if (rateLimiter != null) {
              await rateLimiter.throttle(chunk.length);
            }

            sink.add(chunk);
            state.downloaded += chunk.length;
            //有进展就记一下：预算里的「停滞」判定靠它
            session.budget.noteProgress(state.downloaded);
            if (state.total > 0) {
              state.progress = state.downloaded / state.total;
            }
            notifier.value = state.downloaded;
          }

          await sink.flush();
          await sink.close();
          sink = null;

          if (session.cancelToken?.isCancelled == true) {
            state.status = HttpDownloadStatus.cancelled;
            if (session.deleteOnError) await _deleteQuietly(partialFile);
            notify();
            //取消要抛出去：调用方靠 `CancelToken.isCancel` 认它，
            //静默返回会被当成「这个来源没下成」，于是自动换下一个源接着下
            throw _cancelError(session.cancelToken, url);
          }

          //知道总长就必须下满：短了说明对端提前收了连接，放任成功就是静默缺数据
          if (state.total > 0 && state.downloaded < state.total) {
            throw HttpException(
              '单流下载提前结束（${state.downloaded}/${state.total} 字节）',
            );
          }

          //原子收尾：改名转正（失败再删旧目标重试）
          await _promotePartial(partialFile, session.savePath);
          await _deleteQuietly(File(session.metaPath));

          state.progress = 1.0;
          state.speed = 0;
          state.status = HttpDownloadStatus.completed;
          notify();
          addLog(
            .debug,
            '单流下载完成：${session.savePath}（${state.downloaded} 字节）',
            tag: 'Download',
          );
          _emitDownloadLog(
            onLog,
            '单流下载完成（${(state.downloaded / MB).toStringAsFixed(2)} MB）',
            level: DownloadLogLevel.success,
          );
          return;
        } catch (e) {
          await sink?.close();
          sink = null;

          final switchTarget = slowDirectWatcher.pendingSwitch;
          if (switchTarget != null && session.cancelToken?.isCancelled != true) {
            throw switchTarget;
          }

          //读到一半被掐断时 dio 把原始错误直接抛给流，不是 DioException
          final lowSpeed = lowSpeedAborted;
          lowSpeedAborted = false;
          //低速看门狗断的连接不算用户取消：按链路问题重试
          final cancelled = _isCancelled(session.cancelToken, e) && !lowSpeed;
          if (cancelled) {
            state.status = HttpDownloadStatus.cancelled;
            if (session.deleteOnError) await _deleteQuietly(partialFile);
            notify();
            //已经是取消异常就原样抛；否则按取消现场造一个（同样要抛，别静默返回）
            throw e is DioException && CancelToken.isCancel(e)
                ? e
                : _cancelError(session.cancelToken, url);
          }

          //读到一半被掐断时 dio 把原始错误直接抛给流，不是 DioException
          final isTransport =
              lowSpeed || e is! DioException || isTransportFailure(e);
          // 连接类失败按场景分预算（收到过数据⇒断流，没收到⇒建连失败）；
          // 其它错误（服务端抖动等）按上限重试；写盘失败（磁盘满 / 路径不可写）
          // 一次都别重试 —— 退避几轮也一样满
          final delivered = state.downloaded - attemptStartDownloaded;
          final connectLimit = transportRetryLimit ?? CopperIO._connectRetryLimit;
          final limit = e is FileSystemException
              ? 0
              : (isTransport
                    ? (delivered > 0 ? CopperIO._abortedRetryLimit : connectLimit)
                    : retryLimit);
          if (attempt < limit) {
            final reason = lowSpeed
                ? '速率过低'
                : (e is DioException ? e.type.name : e.runtimeType.toString());
            //退避之前先看预算：太久没新字节就别再耗下去
            session.budget.checkStall('单流重试（$reason）');
            final delay = _retryDelay(attempt);
            addLog(
              .debug,
              '单流下载中断（$reason），${delay.inMilliseconds}ms 后接着下'
              '（已收 ${state.downloaded} 字节）',
              tag: 'Download',
            );
            _emitDownloadLog(
              onLog,
              '单流中断（$reason），准备第 ${attempt + 1} 次重试',
              level: DownloadLogLevel.warning,
              detail: '已收 ${(state.downloaded / MB).toStringAsFixed(2)} MB，退避 ${delay.inMilliseconds}ms',
            );
            await Future.delayed(delay);
            continue;
          }

          state.status = HttpDownloadStatus.failed;
          //失败不删现场：交给最外层（download）在所有路由都失败后统一清，
          //与分块路一致；这样镜像回退 / 用户重试都能接着下
          notify();
          //低速看门狗断的这条连接：收尾要给「链路问题」的错误（不是用户取消），
          //否则上层 `CancelToken.isCancel` 会把它当成用户自己停的
          final failure = lowSpeed
              ? DioException(
                  requestOptions: RequestOptions(path: url),
                  type: DioExceptionType.receiveTimeout,
                  message:
                      '单流速率过低（低于 ${(CopperIO._minDownloadRateBytes / KB).round()}KB/s '
                      '持续 ${CopperIO._lowSpeedWindow.inSeconds} 秒）',
                )
              : e;
          addLog(
            .error,
            '单流下载失败：'
            '${lowSpeed ? '速率过低' : (failure is FileSystemException ? '写盘失败（${failure.osError?.message ?? failure.message}）' : (failure is DioException ? dioFailureText(failure) : failure))}'
            '${failure is DioException && isNetworkFailure(failure) ? '（网络不通或代理不可用）' : ''}'
            '（${logSafeUrl(url)}）',
            tag: 'Download',
          );
          _emitDownloadLog(
            onLog,
            '单流下载失败',
            level: DownloadLogLevel.error,
            detail: describeDownloadError(failure, cancelToken: session.cancelToken),
          );
          throw failure;
        }
      }
    } finally {
      slowDirectWatcher.dispose();
      periodicTimer?.cancel();
      lowSpeedTimer?.cancel();
      speedCalc.cancel();
    }
  }

  ///分块并发下载：各块**直接写进同一个 `.part` 文件的自己那段区间**
  ///
  ///不再「每块一个临时文件 + 收尾合并」：省掉收尾那整轮读一遍写一遍与 2× 磁盘
  ///占用，慢块拆分也只是改区间。续传现场在 `.part.json`（区间 + 已收字节 + ETag），
  ///下完把 `.part` 改名成 `session.savePath`
  Future<void> _downloadChunked({
    required _DownloadSession session,
    required String url,
    required int totalSize,
    int chunkCount = 8,
    int? speedLimit,
    String? etag,
    int retryLimit = 5,
    HttpStatusCallback? onStatus,
    DownloadLogCallback? onLog,
    Map<String, String>? headers,
  }) async {
    if (totalSize < 2 * MB) {
      chunkCount = totalSize ~/ (500 * KB);
    } else {
      chunkCount = min(chunkCount, totalSize ~/ (2 * MB));
    }
    chunkCount = max(1, chunkCount);

    final partialPath = session.partialPath;
    final metaPath = session.metaPath;
    final partialFile = File(partialPath);
    final cancelToken = session.cancelToken;

    List<_Chunk> chunks;
    try {
      chunks = await _planChunks(
        partialFile: partialFile,
        metaPath: metaPath,
        url: session.url,
        totalSize: totalSize,
        chunkCount: chunkCount,
        etag: etag,
      );
    } on FileSystemException catch (e) {
      //建不出 `.part`（磁盘满 / 目录不可写 / 路径被占）就在这里说清楚，
      //别等分块都跑起来才炸；这类错误重试也没用
      throw Exception(
        '无法创建下载临时文件（${e.osError?.message ?? e.message}）：$partialPath',
      );
    }

    // 续传信息对排查很有用：现场还在就有多少接着下
    final resumedChunks = chunks.where((c) => c.received > 0).length;
    final resumedBytes = chunks.fold<int>(0, (sum, c) => sum + c.received);
    addLog(
      .debug,
      '分块准备：${chunks.length} 个（总 $totalSize 字节），'
      '续传 $resumedChunks 个 / $resumedBytes 字节',
      tag: 'Download',
    );
    _emitDownloadLog(
      onLog,
      '分块下载计划：${chunks.length} 块（${(totalSize / MB).toStringAsFixed(2)} MB）',
      detail: resumedBytes > 0
          ? '断点续传：$resumedChunks 块 / ${(resumedBytes / MB).toStringAsFixed(2)} MB | 来源：${Uri.tryParse(url)?.host ?? url}'
          : '全新下载 | 来源：${Uri.tryParse(url)?.host ?? url}',
    );

    // HttpDownloadState 即缓存 —— 各部分各写各的，不冲突
    final state = HttpDownloadState(
      total: totalSize,
      chunkCount: chunks.length,
      status: HttpDownloadStatus.connecting,
    );

    // 分工：
    //   各分块 stream loop → state.downloaded (汇总), state.received, state.progress
    //   chunk 状态变更 → state.completedChunks, state.connectingChunks, state.chunks
    //   SpeedCalculator → state.speed
    //   Timer → 只读 state 回调
    final notifier = ValueNotifier<int>(0);
    final speedCalc = SpeedCalculator(
      dataNotifier: notifier,
      updateCallback: (s) => state.speed = s,
    );

    //内部中止令牌：判定「服务端忽略 Range」时用它把其余分块立刻收掉
    //（只靠标志位的话，停滞中的分块要等到看门狗超时才收手）；用户取消原样传导
    final abortToken = CancelToken();
    if (cancelToken != null) {
      unawaited(cancelToken.whenCancel.then((_) => abortToken.cancel()));
    }

    // 服务端是否忽略 Range（回整包 200）：一旦判定，其余分块立即收手，
    // 由 _downloadChunkedWithFallback 退化为单流整包重下
    var rangeIgnored = false;

    var lastMetaAt = DateTime.now();
    var lastMetaBytes = -1;
    var metaWriting = false;

    //镜像节点常不回 ETag：本次没拿到就沿用 meta 里记的旧值，
    //免得写回时把直连时记下的好 ETag 覆盖成 null（源变更保护就没了）
    var metaEtag = (etag != null && etag.isNotEmpty) ? etag : null;
    metaEtag ??= await _readMetaEtag(metaPath);

    ///把续传现场写进元数据：块完成时、以及下载中每 2 秒一次
    ///
    ///只记 [durableReceived]（写循环 fsync 过的水位）：元数据绝不能记下还没落盘的
    ///字节 —— 掉电后那就是文件里的一个洞（长度对、内容是 0）。这里**不碰句柄**，
    ///免得跟正在写的块抢同一个 [RandomAccessFile]（并发操作会直接抛异常）
    Future<void> saveMeta() async {
      //串行化：周期保存可能正写到一半，失败收尾必须等它写完再写 ——
      //否则「整单重来 / 镜像回退」可能读到半截 JSON 或旧水位
      while (metaWriting) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      metaWriting = true;
      try {
        await File(metaPath).writeAsString(
          jsonEncode({
            'url': session.url,
            'total': totalSize,
            'etag': metaEtag,
            'chunks': [
              for (final c in chunks)
                {'start': c.start, 'end': c.end, 'received': c.durableReceived},
            ],
          }),
          flush: true,
        );
        lastMetaAt = DateTime.now();
        lastMetaBytes = state.downloaded;
      } catch (_) {
        //写不进元数据不影响这次下载，只是下次续传要从零开始
      } finally {
        metaWriting = false;
      }
    }

    ///安全通知：界面回调抛异常不该把下载带走
    void notify() {
      try {
        onStatus?.call(state);
      } catch (_) {}
    }

    final periodicTimer = Timer.periodic(const Duration(milliseconds: 100), (
      _,
    ) {
      state.chunks = chunks
          .map(
            (c) => HttpChunkInfo(
              index: c.index,
              start: c.start,
              end: c.end,
              size: c.size,
              received: c.received,
              status: c.status,
            ),
          )
          .toList();
      notify();
      //续传要扛得住进程被杀（安卓上很常见）：下载途中也定期落一次进度
      if (DateTime.now().difference(lastMetaAt) >= const Duration(seconds: 2) &&
          state.downloaded != lastMetaBytes) {
        unawaited(saveMeta());
      }
    });

    // 共享限速器 —— 所有分块共用，控制总速率
    final rateLimiter = speedLimit != null && speedLimit > 0
        ? _RateLimiter(speedLimit)
        : null;

    void refreshChunkStats() {
      state.downloaded = chunks.fold<int>(0, (s, c) => s + c.received);
      if (state.total > 0) state.progress = state.downloaded / state.total;
      state.completedChunks = chunks
          .where((c) => c.status == HttpChunkStatus.complete)
          .length;
      state.connectingChunks = chunks
          .where((c) => c.status == HttpChunkStatus.connecting)
          .length;
    }

    //续传现场可能已经下了一部分：先按已收字节把进度算出来，别让界面从 0 开始
    refreshChunkStats();
    notify();

    //自适应调度：worker 池取「剩余最大」的块（快 worker 自然多干）；
    //≥32MB 的文件先只开 1 个连接探带宽，按增益扩容；明显慢的块拆一半让出去
    final maxWorkers = chunks.length;
    final dynamicScale = maxWorkers > 1 && totalSize >= CopperIO._dynamicScaleMinSize;
    var activeWorkers = 0;
    var scaleSaturated = !dynamicScale;
    var lastScaleRate = 0.0;
    var scaleCooldownUntil = DateTime.fromMillisecondsSinceEpoch(0);
    //饱和后什么时候再试一条连接；间隔在反复失败时翻倍
    DateTime? scaleRecheckAt;
    var recheckInterval = CopperIO._saturationRecheckBase;
    //判饱和时的速率：速率自己抬头就说明链路变宽了，不必等定时复查
    var saturatedRate = 0.0;
    final recentRates = <double>[];
    var lastSampleBytes = 0;
    var lastSampleAt = DateTime.now();
    final finished = Completer<void>();
    final workerFutures = <Future<void>>[];

    //取消兜底：worker 可能先看到取消标志就静默 return（尤其在途还有缓冲数据），
    //那样没有任何人会再完成 finished，主流程会永久挂在 `await finished.future`。
    //这里直接把取消交出去，保证收尾一定发生
    cancelToken?.whenCancel.then((_) {
      if (!finished.isCompleted) {
        finished.completeError(_cancelError(cancelToken, url));
      }
    });

    //低速看门狗的整单窗口（按聚合字节算，不逐块比）
    var lowSpeedWindowAt = DateTime.now();
    var lowSpeedWindowBytes = 0;

    Future<void> downloadPiece(_Chunk chunk, {int tryTime = 0}) async {
      if (rangeIgnored) return;
      //这一趟开始时的已收字节：判断「这趟到底收到过数据没有」
      final attemptStart = chunk.received;

      //请求区间从 nextOffset 起：续传与重试都接着已落盘的位置，已收的部分不重下
      final rangeHeader = {
        'Range': 'bytes=${chunk.nextOffset}-${chunk.end}',
        //源变了就让服务器回整包（200），走「忽略 Range」那条路整份重下
        if (etag != null && etag.isNotEmpty) 'If-Range': etag,
      };
      //只在首次尝试标「连接中」：重试途中保持原状态，免得界面在「分块明细」与
      //「分块连接中」之间来回跳
      if (tryTime == 0) {
        chunk.status = HttpChunkStatus.connecting;
        refreshChunkStats();
      }

      RandomAccessFile? raf;
      //每趟一条自己的取消令牌：低速看门狗断这条连接时不能连累其它块
      final chunkCancel = CancelToken();
      chunk.cancelToken = chunkCancel;
      unawaited(
        abortToken.whenCancel.then((_) {
          if (!chunkCancel.isCancelled) chunkCancel.cancel();
        }),
      );
      try {
        final resp = await _dio!.get(
          url,
          options: Options(
            responseType: ResponseType.stream,
            //下载这一档：建连给足（要传几十上百 MB），接收用停滞看门狗
            connectTimeout: CopperIO._downloadConnectTimeout,
            //停滞看门狗：两次数据之间超过它没字节，dio 就断掉这条连接
            receiveTimeout: CopperIO._downloadIdleTimeout,
            headers: {...?headers, ...rangeHeader},
          ),
          cancelToken: chunkCancel,
        );

        //带 Range 只认 206：回 200 说明服务端没看 Range（或源已变），
        //整包写进这一段区间只会拼出错文件
        if (resp.statusCode != 206) {
          rangeIgnored = true;
          if (!finished.isCompleted) finished.completeError(_RangeIgnored());
          if (!abortToken.isCancelled) abortToken.cancel();
          throw _RangeIgnored();
        }

        chunk.status = HttpChunkStatus.downloading;
        refreshChunkStats();

        //每块独占一个句柄，块内偏移连续递增：只在首个数据包定位一次
        //
        //必须是 writeOnlyAppend：[FileMode.writeOnly] 打开就把文件截断，
        //会把预分配的 `.part` 清成 0；append 模式只是把位置摆到末尾，
        //setPosition 照常生效（本机实测：两个句柄各写各的区间互不干扰）
        raf = await partialFile.open(mode: FileMode.writeOnlyAppend);
        await raf.setPosition(chunk.nextOffset);
        var writeOffset = chunk.nextOffset;
        var pendingReport = 0;

        await for (final data in (resp.data as ResponseBody).stream) {
          if (data.isEmpty) continue;
          if (cancelToken?.isCancelled == true || rangeIgnored) return;

          //块级边界裁剪：区间被拆小之后，在途连接多发的数据必须丢掉
          final allowed = chunk.end + 1 - writeOffset;
          if (allowed <= 0) break;
          final piece = data.length > allowed ? data.sublist(0, allowed) : data;

          if (rateLimiter != null) {
            await rateLimiter.throttle(piece.length);
          }

          await raf.writeFrom(piece);
          writeOffset += piece.length;
          //累计收到的字节数（含续传部分）；进度逐包更新才跟手，
          //分块汇总与速率通知按批做（见 CopperIO._progressReportBytes）
          chunk.received += piece.length;
          chunk.nextOffset = writeOffset;
          state.downloaded += piece.length;
          //有进展就记一下：预算里的「停滞」判定靠它
          session.budget.noteProgress(state.downloaded);
          if (state.total > 0) state.progress = state.downloaded / state.total;
          pendingReport += piece.length;
          if (pendingReport >= CopperIO._progressReportBytes) {
            pendingReport = 0;
            refreshChunkStats();
            notifier.value = state.downloaded;
          }
          //每攒够一批 fsync 一次并推进落盘水位：元数据只认这个水位，
          //掉电后不会出现「说下过了、其实是 0」的洞
          if (chunk.received - chunk.durableReceived >= CopperIO._flushIntervalBytes) {
            await raf.flush();
            chunk.durableReceived = chunk.received;
          }

          //下满即成功：服务器可能发完还拖着连接（黑洞 / keep-alive），
          //等流自然结束会白等一个看门狗周期
          if (chunk.nextOffset > chunk.end) break;
        }

        //没下满就收尾：预分配的 `.part` 里那一段还是 0，放任成功就是静默损坏
        if (chunk.nextOffset <= chunk.end) {
          throw HttpException('分块 ${chunk.index + 1} 提前结束');
        }

        chunk.status = HttpChunkStatus.complete;
        refreshChunkStats();
        notifier.value = state.downloaded;
        //先把这块落盘（fsync）再写元数据：元数据活着 ⇒ 它记的水位确实在盘上
        await raf.flush();
        chunk.durableReceived = chunk.received;
        await saveMeta();
      } on _SwitchToMirrorSlowDirect {
        rethrow;
      } on _RangeIgnored {
        rethrow;
      } catch (e) {
        //低速看门狗断开的连接不算用户取消：按链路问题重试
        final lowSpeedAbort = chunk.lowSpeedAborted;
        chunk.lowSpeedAborted = false;
        //仅当外部调用方真正取消时才按用户取消外抛
        if (cancelToken?.isCancelled == true) {
          rethrow;
        }
        //被兄弟块失败或 rangeIgnored 经由内部 abortToken 叫停时，静默收手，
        //绝不能把内部中止误抛成 DioException [request cancelled] 伪装成用户取消
        if (!lowSpeedAbort && (rangeIgnored || abortToken.isCancelled)) {
          return;
        }
        if (e is DioException && CancelToken.isCancel(e) && !lowSpeedAbort) {
          rethrow;
        }
        //读到一半被对端掐断时，dio 把原始错误（HttpException）直接抛给响应体流，
        //不是 DioException —— 那同样是弱网断连，要按一样的退避重试接着下
        final isTransport =
            lowSpeedAbort || e is! DioException || isTransportFailure(e);
        // 断网时不再空转多轮：连接类失败只再试一次；其它错误（服务端抖动等）按上限重试；
        // 写盘失败（磁盘满 / 路径不可写）一次都别重试 —— 退避几轮也一样满。
        // 但「这趟收到过数据」是另一回事：链路是通的、只是中途被掐，
        // 多给几次机会（Range 从断点续，代价只是几次退避）
        final delivered = chunk.received - attemptStart;
        final limit = e is FileSystemException
            ? 0
            : (isTransport
                  ? (delivered > 0 ? CopperIO._abortedRetryLimit : CopperIO._connectRetryLimit)
                  : retryLimit);
        if (tryTime < limit) {
          final retryReason = lowSpeedAbort
              ? '速率过低'
              : (e is DioException ? e.type.name : e.runtimeType.toString());
          //退避之前先看预算：太久没新字节就别再耗下去
          session.budget.checkStall('分块 ${chunk.index + 1} 重试');
          final delay = _retryDelay(tryTime);
          _emitDownloadLog(
            onLog,
            '分块 ${chunk.index + 1} 重试（${tryTime + 1}/$limit）',
            level: DownloadLogLevel.warning,
            detail: '原因：$retryReason | 退避 ${delay.inMilliseconds}ms',
          );
          await Future.delayed(delay);
          if (cancelToken?.isCancelled == true ||
              rangeIgnored ||
              abortToken.isCancelled) {
            return;
          }
          await downloadPiece(chunk, tryTime: tryTime + 1);
        } else {
          //写盘失败的说明要能直接看懂：磁盘满 / 路径不可写，跟网络无关
          final reason = e is FileSystemException
              ? '写盘失败（${e.osError?.message ?? e.message}）'
              : (lowSpeedAbort
                    ? '速率过低'
                    : (e is DioException
                          ? e.type.name
                          : e.runtimeType.toString()));
          chunk.status = HttpChunkStatus.failed;
          refreshChunkStats();
          addLog(
            .error,
            '分块 ${chunk.index + 1} 下载失败：$reason'
            '（已收 ${chunk.received}/${chunk.size} 字节）',
            tag: 'Download',
          );
          //低速看门狗断的这条连接：终局 cause 要换成「链路问题」，
          //否则上层把它当成用户取消 ⇒ 整单重来与镜像回退都不会发生
          final cause = lowSpeedAbort
              ? DioException(
                  requestOptions: RequestOptions(path: url),
                  type: DioExceptionType.receiveTimeout,
                  message:
                      '分块 ${chunk.index + 1} 速率过低（整单低于 '
                      '${(CopperIO._minDownloadRateBytes / KB).round()}KB/s 持续 '
                      '${CopperIO._lowSpeedWindow.inSeconds} 秒）',
                )
              : e;
          final failure = ChunkDownloadFailed(chunk.index, reason, cause: cause);
          _emitDownloadLog(
            onLog,
            '分块 ${chunk.index + 1} 下载失败',
            level: DownloadLogLevel.error,
            detail: '${describeDownloadError(failure)}（已收 ${(chunk.received / MB).toStringAsFixed(2)}/${(chunk.size / MB).toStringAsFixed(2)} MB）',
          );
          //先把真实失败写入 finished 再取消 abortToken，避免兄弟块抢先完成 finished
          if (!finished.isCompleted) finished.completeError(failure);
          if (!rangeIgnored && !abortToken.isCancelled) abortToken.cancel();
          throw failure;
        }
      } finally {
        chunk.cancelToken = null;
        if (raf != null) {
          try {
            //收手前 fsync 一次：取消 / 失败那条路靠它把「已收」变成「已落盘」，
            //元数据才敢照实记 —— 否则续传现场会退到上一次周期 fsync 的水位
            await raf.flush();
            chunk.durableReceived = chunk.received;
          } catch (_) {
            //句柄已经废了（正是写盘失败的现场）：水位就停在真实落盘的位置
          }
          await raf.close();
        }
      }
    }

    ///已下完的块的平均速率：尾部阶段（只剩一块在跑）拿它的中位数当基准
    final completedRates = <double>[];

    double? medianOf(Iterable<double> values) {
      final sorted = values.toList()..sort();
      return sorted.isEmpty ? null : sorted[sorted.length ~/ 2];
    }

    ///没有活干的 worker 在这里等新块（拆分出来的尾部）或整单收尾
    var waitingWorkers = <Completer<void>>[];

    void notifyWork() {
      final waiters = waitingWorkers;
      waitingWorkers = [];
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete();
      }
    }

    _Chunk? claimNext() {
      if (finished.isCompleted || rangeIgnored || abortToken.isCancelled) {
        return null;
      }
      if (cancelToken?.isCancelled == true) return null;
      _Chunk? best;
      for (final chunk in chunks) {
        if (chunk.claimed || chunk.remaining <= 0) continue;
        if (best == null || chunk.remaining > best.remaining) best = chunk;
      }
      if (best != null) {
        best.claimed = true;
        best.claimedAt = DateTime.now();
        best.startReceived = best.received;
      }
      return best;
    }

    ///一个 worker：领块 → 下完 → 再领；暂时没活就挂着等，别退出
    ///
    ///不能「没活就退」：慢块拖到后期时其它 worker 早退了，拆分出来的尾部会没人接
    Future<void> workerLoop() async {
      try {
        while (!finished.isCompleted) {
          final chunk = claimNext();
          if (chunk == null) {
            if (rangeIgnored ||
                abortToken.isCancelled ||
                cancelToken?.isCancelled == true) {
              return;
            }
            //续传现场里可能所有块都已经下满：没有活可领也是一种「完成」，
            //否则没人会去置 finished，整单就停在这里等一个永远不来的块
            if (chunks.every((c) => c.status == HttpChunkStatus.complete)) {
              if (!finished.isCompleted) finished.complete();
              return;
            }
            final waiter = Completer<void>();
            waitingWorkers.add(waiter);
            await Future.any([waiter.future, finished.future]);
            continue;
          }

          final startedAt = DateTime.now();
          final bytesBefore = chunk.received;
          await downloadPiece(chunk);

          //块下完时的平均速率是「正常连接有多快」的样本：几块先下完、只剩慢块自己时，
          //慢块判据就靠它的中位数当基准（那时已经没有别的在跑的块可比了）
          final seconds =
              DateTime.now().difference(startedAt).inMilliseconds / 1000;
          final downloaded = chunk.received - bytesBefore;
          if (chunk.status == HttpChunkStatus.complete &&
              seconds >= 0.2 &&
              downloaded >= 256 * KB) {
            completedRates.add(downloaded / seconds);
          }

          //只有每块都真的下满才算完成：判定「忽略 Range」时兄弟块是提前收手的
          if (!rangeIgnored &&
              chunks.every((c) => c.status == HttpChunkStatus.complete) &&
              !finished.isCompleted) {
            finished.complete();
          }
        }
      } catch (error, stack) {
        if (!finished.isCompleted) finished.completeError(error, stack);
      }
    }

    void spawnWorker() {
      activeWorkers++;
      workerFutures.add(workerLoop());
    }

    ///慢块让出尾部：本块收缩到 [start, mid]，新块接管 [mid+1, end]
    void splitChunk(_Chunk chunk) {
      final remaining = chunk.remaining;
      if (remaining < CopperIO._minSplitBytes * 2) return;

      final mid = chunk.nextOffset + remaining ~/ 2;
      final tail = _Chunk(
        chunks.length,
        mid,
        chunk.end,
        chunk.end - mid + 1,
        0,
      );
      chunk.end = mid - 1;
      chunk.size = chunk.end - chunk.start + 1;
      chunk.slowStreak = 0;
      chunks.add(tail);
      refreshChunkStats();
      state.chunkCount = chunks.length;
      notifyWork();
      addLog(
        .debug,
        '分块 ${chunk.index + 1} 明显慢于其它块，把尾部 ${tail.index + 1} 让出去',
        tag: 'Download',
      );
    }

    ///每个采样窗口看一遍：在跑的块里谁明显慢
    ///
    ///基准取「其它在跑的块**自领块以来的平均速率**的中位数」：长跑均值稳，
    ///不会像窗口速率那样被某一秒的抖动带偏（高方差链路上原来会误拆一堆）；
    ///只剩一块在跑时（尾部阶段）用最近一次算出来的基准兜底 —— 否则永远拆不了，
    ///而尾部正是最该拆的时候
    void splitSlowChunks() {
      final inFlight = chunks
          .where((c) => c.status == HttpChunkStatus.downloading)
          .toList();
      if (inFlight.isEmpty) return;

      final now = DateTime.now();
      final averages = <_Chunk, double>{};
      for (final chunk in inFlight) {
        final claimedAt = chunk.claimedAt;
        if (claimedAt == null) continue;
        final seconds = now.difference(claimedAt).inMilliseconds / 1000;
        //刚领上来的块还没有「平均速率」可言（采样窗口 500ms，攒到 0.4s 就够比）
        if (seconds < 0.4) continue;
        averages[chunk] = (chunk.received - chunk.startReceived) / seconds;
      }
      if (averages.isEmpty) return;

      for (final entry in averages.entries) {
        final chunk = entry.key;
        double? baseline;
        if (averages.length >= 2) {
          baseline = medianOf([
            for (final other in averages.entries)
              if (other.key != chunk) other.value,
          ]);
        }
        //只剩自己一块在跑：用先下完那些块的平均速率当中位数基准
        baseline ??= medianOf(completedRates);
        if (baseline == null || baseline <= 0) continue;
        //全链路都慢就是拥塞，拆了也白拆（多几个请求、尾巴还是那么慢）
        if (baseline < CopperIO._minBaselineForSplit) continue;

        if (entry.value < baseline * CopperIO._slowChunkRatio) {
          chunk.slowStreak++;
        } else {
          chunk.slowStreak = 0;
        }
        if (chunk.slowStreak >= CopperIO._slowChunkStreak) {
          chunk.slowStreak = 0;
          splitChunk(chunk);
        }
      }
    }

    ///扩容决策：多一条连接没换来 ≥10% 增益就判定带宽池饱和
    ///
    ///**不设「单连接够快就停」的绝对阈值**：实验那台机器单连接就能跑 25MB/s，
    ///1.5MB/s 的阈值永远碰不到；本项目真实链路上单连接就有 ~2MB/s（实测），
    ///同一个阈值会直接停在 1 条连接 —— 而那条链路 3 条连接能给 5.9MB/s。
    ///「一条够不够」本来就取决于链路，只能靠增益试出来
    ///
    ///饱和**不是永久结论**：链路中途可能变宽（切网 / 代理换路 / CDN 换节点），
    ///所以隔一段冷却期直接放一条连接试一次；复查失败就把间隔翻倍
    void scaleIfNeeded(double smoothedRate) {
      if (activeWorkers >= maxWorkers) return;
      //刚扩过就先等平滑窗口换过一批：否则「上一轮的增益」里还混着扩容前的
      //低速率（启动期尤其明显），会被假增益一路推着把连接开满
      final now = DateTime.now();
      if (now.isBefore(scaleCooldownUntil)) return;

      final recheckAt = scaleRecheckAt;
      //两种复查时机：定时到了（盲目试一条），或速率自己明显抬头（链路变宽了）
      final improved =
          scaleSaturated &&
          saturatedRate > 0 &&
          smoothedRate >= saturatedRate * (1 + CopperIO._recheckRateGain);
      final isRecheckDue =
          scaleSaturated &&
          (improved || (recheckAt != null && !now.isBefore(recheckAt)));
      if (scaleSaturated && !isRecheckDue) return;

      //复查时不比增益：新连接还没跑起来，现在量到的必然和上一轮一样
      final hasGain =
          lastScaleRate == 0 ||
          smoothedRate >= lastScaleRate * (1 + CopperIO._scaleMinGain);
      if (!isRecheckDue && !hasGain) {
        scaleSaturated = true;
        saturatedRate = smoothedRate;
        scaleRecheckAt = now.add(recheckInterval);
        addLog(
          .debug,
          '扩容增益不足（${(smoothedRate / MB).toStringAsFixed(1)}MB/s），'
          '判定带宽池饱和，停在 $activeWorkers 个连接'
          '（${recheckInterval.inSeconds} 秒后再试一条）',
          tag: 'Download',
        );
        //复查失败就把间隔翻倍：真饱和的链路上别每几秒白开一条连接
        final doubled = recheckInterval * 2;
        recheckInterval = doubled > CopperIO._saturationRecheckMax
            ? CopperIO._saturationRecheckMax
            : doubled;
        return;
      }

      scaleSaturated = false;
      lastScaleRate = smoothedRate;
      scaleCooldownUntil = now.add(CopperIO._scaleSampleWindow * 2);
      scaleRecheckAt = null;
      //正常扩容成功就把复查间隔复位；复查这条不算，免得反复白试
      if (!isRecheckDue) recheckInterval = CopperIO._saturationRecheckBase;
      spawnWorker();
      addLog(
        .debug,
        '${isRecheckDue ? '饱和复查：' : ''}扩到 $activeWorkers 个连接'
        '（平滑速率 ${(smoothedRate / MB).toStringAsFixed(1)}MB/s）',
        tag: 'Download',
      );
    }

    final sampleTimer = Timer.periodic(CopperIO._scaleSampleWindow, (_) {
      final now = DateTime.now();
      final elapsed = now.difference(lastSampleAt).inMilliseconds / 1000;
      if (elapsed <= 0) return;

      final rate = (state.downloaded - lastSampleBytes) / elapsed;
      lastSampleBytes = state.downloaded;
      lastSampleAt = now;

      recentRates.add(rate);
      if (recentRates.length > 2) recentRates.removeAt(0);
      final smoothed = recentRates.reduce((a, b) => a + b) / recentRates.length;

      if (state.downloaded < totalSize) splitSlowChunks();
      scaleIfNeeded(smoothed);
    });

    late final _SlowDirectWatcher slowDirectWatcher;
    slowDirectWatcher = _SlowDirectWatcher(
      enabled:
          _mirrorStrategy == MirrorStrategy.githubFirst &&
          GithubMirror.isGithubUrl(url) &&
          GithubMirror.instance.enabled &&
          (speedLimit == null || speedLimit <= 0),
      url: url,
      headers: headers,
      parentCancelToken: cancelToken,
      probeFasterMirror: _probeFasterMirrorForSlowDirect,
      onSwitchReady: () {
        if (!abortToken.isCancelled) abortToken.cancel('switch-mirror');
        final target = slowDirectWatcher.pendingSwitch;
        if (target != null && !finished.isCompleted) {
          finished.completeError(target);
        }
      },
    );

    ///低速看门狗：整单在观察窗口里的平均速率低于阈值就断开重连
    ///
    ///按**整单聚合**算，不逐块比（同 aria2 / curl 的口径）：分块并发时每块只分到
    ///总带宽的几分之一，逐块比会把「多块均分」误判成涓流。命中时把所有在跑的
    ///连接一起断掉，让重试带 Range 从各自水位续
    void checkLowSpeed() {
      slowDirectWatcher.tick(
        downloaded: state.downloaded,
        totalSize: totalSize,
      );
      if (slowDirectWatcher.pendingSwitch != null) return;
      final now = DateTime.now();
      final seconds = now.difference(lowSpeedWindowAt).inMilliseconds / 1000;
      if (seconds < CopperIO._lowSpeedWindow.inSeconds) return;
      final bytes = state.downloaded - lowSpeedWindowBytes;
      lowSpeedWindowAt = now;
      lowSpeedWindowBytes = state.downloaded;
      final rate = bytes / seconds;
      if (rate >= CopperIO._minDownloadRateBytes) return;

      var aborted = 0;
      for (final chunk in chunks) {
        if (chunk.status != HttpChunkStatus.downloading) continue;
        //只掐「真在跑」的连接：重试退避中的块没有令牌，给它打标记会让
        //下一次普通网络错误被误报成「速率过低」
        final token = chunk.cancelToken;
        if (token == null || token.isCancelled) continue;
        chunk.lowSpeedAborted = true;
        token.cancel('低速');
        aborted++;
      }
      if (aborted == 0) return;
      addLog(
        .debug,
        '整单速率过低（${(rate / KB).toStringAsFixed(0)}KB/s 持续 '
        '${CopperIO._lowSpeedWindow.inSeconds}s），断开 $aborted 条连接重连',
        tag: 'Download',
      );
      _emitDownloadLog(
        onLog,
        '整单速率过低，断开 $aborted 条连接重连',
        level: DownloadLogLevel.warning,
        detail: '${(rate / KB).toStringAsFixed(0)} KB/s 持续 ${CopperIO._lowSpeedWindow.inSeconds}s',
      );
    }

    //用户自己限了速就别开看门狗：慢是用户要求的（aria2 的 lowest-speed-limit 同理）
    final lowSpeedTimer = (speedLimit != null && speedLimit > 0)
        ? null
        : Timer.periodic(CopperIO._lowSpeedCheckInterval, (_) => checkLowSpeed());

    var settled = false;

    ///停掉所有定时器并等 worker 收手（可能还有 worker 正占着 `.part` 的句柄）
    ///
    ///幂等：成功、失败、取消、忽略 Range 四条路径都先走它，保证「收尾一定发生、
    ///且只发生一次」—— 之前这段在 4 个 catch 里各抄一遍，「取消」那条还漏了
    Future<void> stopAndDrain() async {
      if (settled) return;
      settled = true;
      slowDirectWatcher.dispose();
      periodicTimer.cancel();
      speedCalc.cancel();
      sampleTimer.cancel();
      lowSpeedTimer?.cancel();
      //兜底超时：worker 若卡在磁盘 I/O 上，收尾不能跟着无限等
      await Future.wait(
        workerFutures,
      ).timeout(const Duration(seconds: 30), onTimeout: () => const <void>[]);
    }

    ///失败收尾：失败先保住现场（交给最外层在所有路由都失败后统一清），
    ///取消 / [session.deleteOnError] 才当场清掉
    ///
    ///用户取消也走这里 —— 状态要如实报成 `cancelled`
    Future<void> settleFailed({required bool cancelled}) async {
      await stopAndDrain();
      if (cancelled && session.deleteOnError) {
        await _cleanupPartial(partialFile, metaPath);
      } else {
        await saveMeta();
      }
      state.status = cancelled
          ? HttpDownloadStatus.cancelled
          : HttpDownloadStatus.failed;
      notify();
    }

    try {
      state.status = HttpDownloadStatus.downloading;
      //固定并发就一次开满；大文件先开 1 个探带宽，后面按增益加
      final initialWorkers = dynamicScale ? 1 : maxWorkers;
      for (var i = 0; i < initialWorkers; i++) {
        spawnWorker();
      }

      await finished.future;
      await stopAndDrain();

      state.status = HttpDownloadStatus.merging;
      state.speed = 0;
      notify();

      //收尾：`.part` 改名成目标文件，续传现场作废（改名是元数据操作，不搬字节）
      await _promotePartial(partialFile, session.savePath);
      await _deleteQuietly(File(metaPath));

      state.status = HttpDownloadStatus.completed;
      state.progress = 1.0;
      state.completedChunks = chunks.length;
      notify();
      addLog(
        .debug,
        '分块下载完成：${chunks.length} 个分块 → ${session.savePath}'
        '（${state.downloaded} 字节）',
        tag: 'Download',
      );
      _emitDownloadLog(
        onLog,
        '分块下载完成（${chunks.length} 块，${(state.downloaded / MB).toStringAsFixed(2)} MB）',
        level: DownloadLogLevel.success,
      );
    } on _RangeIgnored {
      //换个下载形态重来，不算失败：`.part` 与元数据一律清掉，单流会整份重写
      await stopAndDrain();
      await _cleanupPartial(partialFile, metaPath);
      rethrow;
    } catch (e) {
      //先判「忽略 Range」：兄弟块被 abort 打断会抛 cancel 错误，若它先抢到
      //finished，就会把「该退化为单流」误报成用户取消
      if (rangeIgnored) {
        await stopAndDrain();
        await _cleanupPartial(partialFile, metaPath);
        throw _RangeIgnored();
      }
      final switchTarget = slowDirectWatcher.pendingSwitch;
      if (switchTarget != null && cancelToken?.isCancelled != true) {
        await stopAndDrain();
        await saveMeta();
        throw switchTarget;
      }
      //收尾前先把兄弟块叫停：预算中断 / 写盘失败等终局错误也要走这条，
      //否则 stopAndDrain 的 30 秒兜底超时后它们还在开新连接、写 `.part`
      if (!abortToken.isCancelled) abortToken.cancel();
      await settleFailed(cancelled: _isCancelled(cancelToken, e));
      rethrow;
    }
  }

  ///规划分块：能从 `.part.json` 恢复就恢复已下部分，否则清掉现场从零开始
  ///
  ///新现场会把 `.part` 预分配到全量长度，所以「文件长度 == 总大小」是续传的
  ///前提之一；元数据对不上（源变了 / 区间拼不满 / 文件被删过）就当没有，重下
  Future<List<_Chunk>> _planChunks({
    required File partialFile,
    required String metaPath,
    required String url,
    required int totalSize,
    required int chunkCount,
    required String? etag,
  }) async {
    final resumed = await _readResumeMeta(
      partialFile: partialFile,
      metaPath: metaPath,
      url: url,
      totalSize: totalSize,
      etag: etag,
    );
    if (resumed != null) return resumed;

    await _cleanupPartial(partialFile, metaPath);

    final raf = await partialFile.open(mode: FileMode.write);
    try {
      await raf.truncate(totalSize);
    } finally {
      await raf.close();
    }

    final chunkSize = totalSize ~/ chunkCount;
    final chunks = <_Chunk>[];
    for (var i = 0; i < chunkCount; i++) {
      final start = i * chunkSize;
      final end = i == chunkCount - 1 ? totalSize - 1 : (i + 1) * chunkSize - 1;
      chunks.add(_Chunk(i, start, end, end - start + 1, 0));
    }
    return chunks;
  }

  ///读续传元数据；不可用（没有 / 坏了 / 跟当前源对不上）返回 null
  Future<List<_Chunk>?> _readResumeMeta({
    required File partialFile,
    required String metaPath,
    required String url,
    required int totalSize,
    required String? etag,
  }) async {
    final metaFile = File(metaPath);
    if (!await metaFile.exists() || !await partialFile.exists()) return null;
    if (await partialFile.length() != totalSize) return null;

    try {
      final meta = jsonDecode(await metaFile.readAsString());
      if (meta is! Map<String, dynamic>) return null;
      if (meta['url'] != url || meta['total'] != totalSize) return null;

      //ETag 只做「两边都有就必须相同」：镜像节点不一定回 ETag，缺了就按旧的接着下
      final savedEtag = meta['etag'];
      final currentEtag = etag;
      if (savedEtag is String &&
          savedEtag.isNotEmpty &&
          currentEtag != null &&
          currentEtag.isNotEmpty &&
          savedEtag != currentEtag) {
        return null;
      }

      final rawChunks = meta['chunks'];
      if (rawChunks is! List || rawChunks.isEmpty) return null;

      //按起点排序再校验：慢块拆分出来的 tail 是追加在列表末尾的，
      //不排序的话「区间必须首尾相接」这条会把拆过块的现场整份判废
      final sorted = rawChunks.map((item) {
        if (item is! Map<String, dynamic>) return null;
        final start = item['start'];
        final end = item['end'];
        final received = item['received'];
        if (start is! int || end is! int || received is! int) return null;
        return (start: start, end: end, received: received);
      }).toList();
      if (sorted.any((item) => item == null)) return null;
      sorted.sort((a, b) => a!.start.compareTo(b!.start));

      final chunks = <_Chunk>[];
      var cursor = 0;
      for (var i = 0; i < sorted.length; i++) {
        final item = sorted[i]!;
        final start = item.start;
        final end = item.end;
        final received = item.received;
        //区间必须严丝合缝地拼满整个文件：对不上说明元数据是上一轮留下的
        if (start != cursor || end < start || end >= totalSize) return null;
        if (received < 0 || received > end - start + 1) return null;
        chunks.add(_Chunk(i, start, end, end - start + 1, received));
        cursor = end + 1;
      }
      if (cursor != totalSize) return null;
      return chunks;
    } catch (_) {
      //元数据坏了（写到一半被杀）当没有：从零开始总比拼出个错文件强
      return null;
    }
  }

  ///读既有 meta 里的 ETag（镜像不回 ETag 时用它保住源变更保护）
  Future<String?> _readMetaEtag(String metaPath) async {
    try {
      final meta = jsonDecode(await File(metaPath).readAsString());
      if (meta is Map<String, dynamic>) {
        final value = meta['etag'];
        if (value is String && value.isNotEmpty) return value;
      }
    } catch (_) {
      //没有 meta / 坏 meta：当作没有旧 ETag
    }
    return null;
  }

  ///把 `.part` 转正成目标文件
  ///
  ///先直接 rename（POSIX 上会覆盖），失败再删目标重试一次：Windows 的 rename
  ///不允许目标存在。顺序反过来（先删再改名）会在「已删未改名」间留下旧文件丢失的窗口
  Future<void> _promotePartial(File partialFile, String savePath) async {
    try {
      await partialFile.rename(savePath);
    } on FileSystemException {
      final target = File(savePath);
      if (await target.exists()) await _deleteWithRetry(target);
      await partialFile.rename(savePath);
    }
  }

  ///清掉续传现场：`.part` 与它的元数据
  Future<void> _cleanupPartial(File partialFile, String metaPath) async {
    await _deleteWithRetry(partialFile);
    await _deleteQuietly(File(metaPath));
  }

  ///删临时文件，删不掉也不抛
  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      //留给系统清理
    }
  }

  ///删除临时文件并在被占用时短暂重试（Windows 下句柄释放是异步的）
  Future<void> _deleteWithRetry(File file, {int maxTry = 10}) async {
    for (int i = 0; i < maxTry; i++) {
      try {
        if (await file.exists()) await file.delete();
        return;
      } on FileSystemException {
        await Future.delayed(const Duration(milliseconds: 30));
      }
    }
  }
}
