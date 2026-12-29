import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/github_mirror.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import '../math/speed_calculate.dart';

///dio 类型复导出：调用方只需 import 本文件即可同时获得类型（Response、
///CancelToken、Options、DioException…）与网络单例 [cio]
export 'package:dio/dio.dart';

part 'copper_io_models.dart';
part 'copper_io_http.dart';
part 'copper_io_download.dart';

class CopperIO {
  static final CopperIO _instance = CopperIO._();

  static CopperIO get instance => _instance;

  factory CopperIO() => _instance;

  CopperIO._();

  Dio? _dio;
  bool _initialized = false;

  ///自定义代理；为 null 表示未设置自定义代理
  String? _proxyHost;
  int? _proxyPort;
  String? _proxyUsername;
  String? _proxyPassword;

  ///显式关闭代理（既不自定义也不跟随系统）
  bool _proxyOff = false;

  ///从 [config] 读取的默认下载限速（字节/秒），<=0 表示不限速
  int _defaultSpeedLimitBytes = 0;

  ///从 [config] 读取的默认分块数
  int _defaultChunkCount = 8;

  ///github token（明文），请求 api.github.com 时自动附加
  String _githubToken = '';

  ///镜像使用策略（由 [applySettings] 注入，默认优先官方源）
  MirrorStrategy _mirrorStrategy = MirrorStrategy.githubFirst;

  ///超时按**场景**分档 —— 一个 20s / 600s 打天下是错的：小请求要快失败好让镜像
  ///回退早点接上，大传输要给足连接时间、中途靠停滞看门狗收口
  ///
  ///- 探针（探大小 / Range / 节点可达）：答案只是几个响应头，失败要快
  ///- 普通请求（API / JSON）：连接短、接收给到分钟级（长轮询类调用方自己收紧）
  ///- 真在传文件：连接给足，接收用「两次数据之间」的停滞看门狗
  static const Duration _probeConnectTimeout = Duration(seconds: 8);
  static const Duration _probeReceiveTimeout = Duration(seconds: 12);

  ///下载连接的建立时间
  ///
  ///**不随文件大小放宽**：能连就是能连（建连慢本身是坏信号），被掐就是被掐；
  ///慢传输由停滞看门狗（[_downloadIdleTimeout]）管。实测放到 30s 只会让死链路多等 15 秒
  static const Duration _downloadConnectTimeout = Duration(seconds: 15);

  ///整单下载的最低速率：低于它持续 [_lowSpeedWindow] 就断开重连
  ///
  ///「停滞看门狗」只管一个字节都没有的情况，对 2KB/s 的涓流永远不触发 ——
  ///用户在界面上看到的是进度几乎不动、也不报错。业界同款是「速度阈值 + 持续时间」
  ///（aria2 `--lowest-speed-limit`、curl `--speed-limit` + `--speed-time`），
  ///**两者都是按整单（一次传输）算的**：分块并发下逐块比较会把「多块均分带宽」误判成涓流
  static const int _minDownloadRateBytes = 16 * KB;

  ///低速判定的观察窗口
  static const Duration _lowSpeedWindow = Duration(seconds: 20);

  ///低速检查的轮询间隔：必须比窗口小得多，否则定时器抖动会错过整轮判定
  static const Duration _lowSpeedCheckInterval = Duration(seconds: 5);

  ///普通请求（非下载）的默认超时
  static const Duration _connectTimeout = Duration(seconds: 10);
  static const Duration _receiveTimeout = Duration(seconds: 60);

  ///上传（云存档 PUT）连着不动就算卡住：两包数据之间超过它就断
  static const Duration _sendTimeout = Duration(seconds: 60);

  ///普通请求（非下载）的错误重试上限
  static const int _defaultRetryLimit = 5;

  ///下载的停滞看门狗：单个连接这么久没有新字节就断掉，交给重试接管
  ///
  ///dio 在两次数据之间计时（`handleResponseStream`），所以这就是「时间戳 + 周期
  ///tick」的现成实现；全局 [_receiveTimeout] 的 60 秒是给普通 API 请求的宽限，
  ///下载照搬会让「连接活着却不发数据」白挂一分钟
  static const Duration _downloadIdleTimeout = Duration(seconds: 60);

  /// 将下载/网络异常格式化为准确可读的中文原因
  static String describeError(Object error, {CancelToken? cancelToken}) =>
      describeDownloadError(error, cancelToken: cancelToken);

  ///「中途被掐」的重试上限
  ///
  ///跟「连都连不上」分开：已经收到过数据说明链路是通的，只是这一段被掐了，
  ///退避重试能接着下（Range 从断点续）；实测 86MB 那次在 213 秒处因同一块连掐两次整单失败
  static const int _abortedRetryLimit = 3;

  ///「建连失败」的重试上限
  ///
  ///瞬时建连失败在弱网上很常见，而一个分块放弃就是整份文件白下；早期只再试 1 次，
  ///实测 4 次真实下载里有 1 次因单个分块建连超时整单作废（82MB）。
  ///本地探针 `test/harness/cio_retry_probe.dart` 可复现：注入 2 次建连失败时旧口径 10 次全败
  static const int _connectRetryLimit = 3;

  ///失败重试的退避区间：第 n 次等 random(0, min(cap, base * 2^n))，全抖动
  static const int _retryBackoffBaseMs = 500;
  static const int _retryBackoffCapMs = 5000;

  ///进度批量上报的门槛：累计这么多字节才做一次分块汇总与速率通知
  static const int _progressReportBytes = 256 * KB;

  ///每个分块攒够这么多字节就 fsync 一次并推进「已落盘水位」
  ///
  ///这是续传精度的上限（元数据只记水位）：越大越省 fsync、掉电后要重下的越多
  static const int _flushIntervalBytes = 4 * MB;

  ///动态并发的启用门槛：小文件爬坡的预热成本大于收益，走固定并发
  static const int _dynamicScaleMinSize = 32 * MB;

  ///扩容决策的采样窗口；窗口速率取最近 2 个的均值，抹掉块切换 / 慢启动的抖
  ///
  ///取 500ms 是为了「多块同时在跑」的那一段能采到样：块下得快时 1 秒的窗口
  ///会整段错过，慢块也就永远没得比；平滑只用 2 个窗口是为了跟扩容冷却期对齐
  ///（冷却期一过，窗口里就全是扩容之后的速率了）
  static const Duration _scaleSampleWindow = Duration(milliseconds: 500);

  ///扩容的最小增益：低于它说明带宽池已饱和，多加连接只是多开销
  static const double _scaleMinGain = 0.10;

  ///饱和后盲目复查的间隔：饱和不是永久结论，但也不能每几秒白开一条连接
  ///
  ///链路真变宽时速率会明显抬头，那条路走 [_saturatedRate] 判据立刻复查；
  ///这里的定时复查只兜「变宽但速率没马上体现」的情况，失败一次就翻倍
  static const Duration _saturationRecheckBase = Duration(seconds: 6);

  ///复查间隔的上限：一直没变宽时，别每几秒就白开一条连接
  static const Duration _saturationRecheckMax = Duration(seconds: 30);

  ///「速率自己抬头」触发复查的门槛：比扩容增益高得多
  ///
  ///平滑速率只有 1 秒的量，真实链路上±10% 的抖动很常见；门槛放这么高是
  ///只认真变宽（切网 / 代理换路 / CDN 换节点），不吃噪声
  static const double _recheckRateGain = 0.35;

  ///慢块判定：平均速率低于「其它块的中位数」这个比例，且连续这么多个采样窗口
  ///
  ///比的是**长跑平均速率**而不是窗口速率，所以不需要多攒几个窗口压抖，2 个（约 1 秒）就够
  static const double _slowChunkRatio = 0.15;
  static const int _slowChunkStreak = 2;

  ///慢块拆出来的每半至少这么多字节，太短不值得拆
  static const int _minSplitBytes = 512 * KB;

  ///慢块拆分还要求「正常连接」至少这么快
  ///
  ///低于它说明是**全链路拥塞**而不是某条链路差：把尾巴递给同样慢的连接不会更快，
  ///只会多几个请求（真实链路实测：拥塞时段拆到 22 个分块，吞吐反而更低）
  static const int _minBaselineForSplit = 256 * KB;

  final Random _random = Random();

  String get userAgent => 'CopperLauncher/$appVersion';

  ///应用设置：token / 代理 / 下载默认值 / 镜像策略全部由**入参**提供，
  ///
  ///启动在 [initAppConfig] 之后调用；下载设置页每次改动 config 后也调用，
  ///保证新请求（含新开始的下载）即时生效
  void applySettings(Setting setting) {
    //trim 防止历史配置残留空白 token
    _githubToken = setting.githubToken.trim();
    _defaultSpeedLimitBytes = setting.downloadOptions.speedLimitBytes;
    _defaultChunkCount = setting.downloadOptions.maxTread;
    _mirrorStrategy = setting.mirrorOptions.strategy;

    applyProxySetting(setting.proxyOptions);
    GithubMirror.instance.applySettings(setting.mirrorOptions);
  }

  ///应用配置里的代理（跟随系统 / 自定义 / 关闭三种模式）
  void applyProxySetting(ProxyOptions options) {
    switch (options.mode) {
      case ProxyMode.system:
        clearProxy();
      case ProxyMode.custom:
        final host = options.host.trim();
        if (host.isEmpty || options.port <= 0) {
          //无效自定义代理 → 回落跟随系统，避免产生畸形 PROXY 串
          clearProxy();
        } else {
          setProxy(
            host: host,
            port: options.port,
            username: options.username,
            password: options.password,
          );
        }
      case ProxyMode.off:
        disableProxy();
    }
  }

  Dio get dio {
    _ensureInit();
    return _dio!;
  }

  void _ensureInit() {
    if (!_initialized) {
      _recreateClient();
      _initialized = true;
      unawaited(_detectWindowsSystemProxy());
    }
  }

  void _recreateClient() {
    final baseOptions = BaseOptions(
      connectTimeout: _connectTimeout,
      receiveTimeout: _receiveTimeout,
      sendTimeout: _sendTimeout,
    );

    final adapter = IOHttpClientAdapter(
      // ignore: deprecated_member_use
      onHttpClientCreate: (client) {
        client.findProxy = (url) {
          // 镜像节点自己走直连
          if (GithubMirror.instance.isMirrorUrl(url.toString())) {
            return 'DIRECT';
          }
          if (_hasValidCustomProxy) {
            return 'PROXY $_proxyHost:$_proxyPort';
          }
          if (_proxyOff) return 'DIRECT';
          final proxy = _detectSystemProxy(url);
          if (proxy != null) return 'PROXY $proxy';
          return 'DIRECT';
        };
        if ((_proxyUsername?.isNotEmpty ?? false) && _hasValidCustomProxy) {
          client.addProxyCredentials(
            _proxyHost!,
            _proxyPort ?? 0,
            'realm',
            HttpClientBasicCredentials(_proxyUsername!, _proxyPassword ?? ''),
          );
        }
        return client;
      },
    );

    _dio = Dio(baseOptions);
    _dio!.httpClientAdapter = adapter;
    _dio!.interceptors.add(_buildAuthInterceptor());
  }

  ///自动 UA + github token 注入：请求自身没带对应头时才补
  InterceptorsWrapper _buildAuthInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        final headers = options.headers;
        bool hasHeader(String name) =>
            headers.keys.any((key) => key.toLowerCase() == name.toLowerCase());

        if (!hasHeader('User-Agent')) {
          headers['User-Agent'] = userAgent;
        }

        // 只对 GitHub API 域名注入 token，避免 token 暴露给 codeload/raw 等 CDN
        final host = Uri.tryParse(options.path)?.host;
        if (host == Uri.parse(githubAPI).host &&
            _githubToken.isNotEmpty &&
            !hasHeader('Authorization')) {
          final rawToken = _githubToken.replaceFirst(
            RegExp(r'^(?:Bearer|token)\s+', caseSensitive: false),
            '',
          );
          if (rawToken.isNotEmpty) {
            headers['Authorization'] = 'Bearer $rawToken';
          }
        }
        handler.next(options);
      },
    );
  }

  ///按镜像策略决定 GitHub 请求走哪条路
  ///
  /// - [MirrorStrategy.githubFirst]（默认）：直连优先，网络类错误才回退镜像
  /// - [MirrorStrategy.mirrorFirst]：先走镜像，
  ///   失败再回退官方源
  /// - [MirrorStrategy.githubOnly]：只用官方源
  ///
  /// [preferRange] 给大文件下载用：挑镜像时优先支持 Range 的节点
  void _emitDownloadLog(
    DownloadLogCallback? onLog,
    String step, {
    DownloadLogLevel level = DownloadLogLevel.info,
    String? detail,
  }) {
    if (onLog == null) return;
    try {
      onLog(step, level: level, detail: detail);
    } catch (_) {}
  }

  Future<R> _githubFallback<R>(
    String url,
    Future<R> Function(String effectiveUrl) send, {
    bool preferRange = false,
    DownloadLogCallback? onLog,
  }) async {
    if (!GithubMirror.isGithubUrl(url)) return send(url);

    switch (_mirrorStrategy) {
      case MirrorStrategy.githubOnly:
        return send(url);

      case MirrorStrategy.mirrorFirst:
        if (!GithubMirror.instance.enabled) return send(url);
        try {
          return await _sendViaMirror(
            url,
            send,
            preferRange: preferRange,
            onLog: onLog,
          );
        } catch (e) {
          //镜像拿到真实 HTTP 响应（404 等）就原样抛出，别再回退直连：
          //否则「资源不存在」会被伪装成连接错误，且直连 raw 在部分网络注定失败
          if (e is DownloadBudgetExceeded) rethrow;
          if (e is DioException && !isTransportFailure(e)) rethrow;
          _emitDownloadLog(
            onLog,
            '镜像不可用，回退官方直连',
            level: DownloadLogLevel.warning,
            detail: describeDownloadError(e),
          );
          //镜像不可用 / 无可用节点 → 回退官方源兜底；直连也没成时把镜像那半带进消息
          try {
            return await send(url);
          } on DownloadBudgetExceeded {
            rethrow;
          } catch (directError) {
            throw combineRouteFailure(directError, e);
          }
        }

      case MirrorStrategy.githubFirst:
        //直连这一族最近失败过（链路问题）就别再白等一次：直接走镜像；
        //或者上次并行探测发现镜像明显更快 —— 这两种记忆分开存，别把「慢」记成「坏」
        final mirror = GithubMirror.instance;
        if (mirror.enabled &&
            (mirror.shouldSkipDirect(url) || mirror.shouldPreferMirror(url))) {
          try {
            return await _sendViaMirror(
              url,
              send,
              preferRange: preferRange,
              onLog: onLog,
            );
          } catch (e) {
            //镜像不可用 → 下面直连兜底；镜像拿到真实答复（404 等）仍原样抛
            if (e is DownloadBudgetExceeded) rethrow;
            if (e is DioException && !isTransportFailure(e)) rethrow;
            _emitDownloadLog(
              onLog,
              '镜像回退官方直连',
              level: DownloadLogLevel.warning,
              detail: describeDownloadError(e),
            );
          }
        } else if (mirror.enabled && !mirror.isDirectVerified(url)) {
          //这一族还没有结论：直连与镜像**同时探一次**，谁先答复谁赢 ——
          //网络好时只多一个往返，网络坏时省掉一次直连超时
          final isMirrorFaster = await _pickPathByProbe(url);
          if (isMirrorFaster == true) {
            try {
              return await _sendViaMirror(
                url,
                send,
                preferRange: preferRange,
                onLog: onLog,
              );
            } catch (e) {
              if (e is DownloadBudgetExceeded) rethrow;
              if (e is DioException && !isTransportFailure(e)) rethrow;
              _emitDownloadLog(
                onLog,
                '镜像回退官方直连',
                level: DownloadLogLevel.warning,
                detail: describeDownloadError(e),
              );
            }
          }
        }
        try {
          final result = await send(url);
          mirror.markDirectOk(url);
          return result;
        } catch (e) {
          if (e is DownloadBudgetExceeded) rethrow;
          if (!shouldFallbackToMirror(e, url)) rethrow;
          //分块失败也是「直连这条路过不去」：记下来，窗口内先走镜像，别再白等直连
          final directBroken = e is DioException
              ? isTransportFailure(e)
              : e is ChunkDownloadFailed && !e.isWriteError;
          if (directBroken) mirror.markDirectFailed(url);
          addLog(
            .debug,
            '直连失败（${_routeFailureReason(e)}），改走镜像：${logSafeUrl(url)}',
            tag: 'Mirror',
          );
          _emitDownloadLog(
            onLog,
            '直连失败，改走 GitHub 镜像',
            level: DownloadLogLevel.warning,
            detail: describeDownloadError(e),
          );
          try {
            return await _sendViaMirror(
              url,
              send,
              preferRange: preferRange,
              onLog: onLog,
            );
          } catch (mirrorError) {
            //预算用尽要原样往上抛，别被下面的「合成两半」吞掉
            if (mirrorError is DownloadBudgetExceeded) rethrow;
            //镜像拿到真实答复（404 等）照旧原样抛；两边都不通时合成一条，别只留镜像那半
            if (mirrorError is DioException &&
                !isTransportFailure(mirrorError)) {
              rethrow;
            }
            throw combineRouteFailure(e, mirrorError);
          }
        }
    }
  }

  ///并行探一次「直连还是镜像快」，只用探测结果决定走哪条路
  ///
  ///- true：镜像先答复（调用方走镜像）
  ///- false：直连先答复（调用方照旧走直连）
  ///- null：探不出结论（没有可用节点 / 两条都不答复）—— 交回原有的顺序回退
  ///
  ///探测只发 HEAD、不拉正文；结论写进短期记忆，这一族在窗口内就不必再探
  Future<bool?> _pickPathByProbe(String url) async {
    final mirror = GithubMirror.instance;
    var ranked = mirror.freshRankedFor(url);
    if (ranked.isEmpty) {
      try {
        ranked = await mirror.rankFamilyFor(url, preferRange: true);
      } catch (_) {
        return null;
      }
    }
    if (ranked.isEmpty) return null;

    final mirrorUrl = '${ranked.first}$url';
    final winner = await raceReachable([
      url,
      mirrorUrl,
    ], (candidate) => _probeReachable(candidate));
    if (winner == null) return null;

    final isMirrorFaster = winner == mirrorUrl;
    addLog(
      .debug,
      '并行探测：${isMirrorFaster ? '镜像' : '直连'}先答复，这次走'
      '${isMirrorFaster ? '镜像' : '直连'}：${logSafeUrl(url)}',
      tag: 'Mirror',
    );
    if (isMirrorFaster) {
      //只记「这族先偏镜像」，**不能**记成「直连坏了」：直连刚刚答过 probes，
      //把它当故障会让 5 分钟内所有 GitHub 请求（含 API）都绕道镜像
      mirror.markMirrorPreferred(url);
    } else {
      mirror.markDirectOk(url);
    }
    return isMirrorFaster;
  }

  ///同时探几条路，先答复的那条赢；全都不答复返回 null
  ///
  ///输的那条不再理会：探针只是个 HEAD，dio 自己会按连接超时收口，不影响调用方
  @visibleForTesting
  Future<String?> raceReachable(
    List<String> candidates,
    Future<bool> Function(String candidate) probe,
  ) async {
    if (candidates.isEmpty) return null;
    final completer = Completer<String?>();
    var pending = candidates.length;

    for (final candidate in candidates) {
      unawaited(() async {
        var isReachable = false;
        try {
          isReachable = await probe(candidate);
        } catch (_) {
          isReachable = false;
        }
        if (completer.isCompleted) return;
        if (isReachable) {
          completer.complete(candidate);
        } else if (--pending == 0) {
          completer.complete(null);
        }
      }());
    }

    return completer.future;
  }

  ///这条路通不通：发个 HEAD，**只要有 HTTP 答复就算通**（404 / 405 也说明链路是好的）
  Future<bool> _probeReachable(String url) async {
    _ensureInit();
    try {
      await _dio!.head(
        url,
        options: Options(
          validateStatus: (_) => true,
          //节点探测：不通就赶紧下一个，别让一条死节点拖住整族人
          connectTimeout: _probeConnectTimeout,
          receiveTimeout: _probeReceiveTimeout,
        ),
      );
      return true;
    } on DioException {
      return false;
    }
  }

  /// 一次请求最多试几个节点：排名表可能很长，前几个都不通就直接回退直连
  static const _maxMirrorAttempts = 3;

  ///经镜像发一次请求：取该族的排名表（TTL 内直接用，过期才重测）顺着往下试
  ///
  ///节点级失败（连不上 / 403 / 429 / 5xx）就换下一个节点；404 这类「资源不存在」
  ///是上游真实答复，换节点也一样，直接抛出。全部节点都失败时抛
  ///[MirrorUnavailable]（不是 DioException），让 [_githubFallback] 回退直连
  Future<R> _sendViaMirror<R>(
    String url,
    Future<R> Function(String effectiveUrl) send, {
    bool preferRange = false,
    DownloadLogCallback? onLog,
  }) async {
    final mirror = GithubMirror.instance;
    if (!mirror.enabled) throw StateError('镜像未启用');

    var ranked = mirror.freshRankedFor(url);
    if (ranked.isEmpty) {
      ranked = await mirror.rankFamilyFor(url, preferRange: preferRange);
    }
    if (ranked.isEmpty) {
      final nodeCount = mirror.allNodes.length;
      throw MirrorUnavailable(
        null,
        reason: nodeCount == 0
            ? '没有可用的镜像节点（一个都没配置）'
            : '没有测通的镜像节点（$nodeCount 个候选全部探测失败）',
      );
    }

    Object? lastError;
    final failures = <({String node, String reason})>[];
    for (final prefix in ranked.take(_maxMirrorAttempts)) {
      final nodeHost = Uri.tryParse(prefix)?.host ?? prefix;
      _emitDownloadLog(onLog, '尝试镜像节点：$nodeHost');
      try {
        final result = await send('$prefix$url');
        mirror.promoteMirror(url, prefix);
        return result;
      } catch (error) {
        if (error is DownloadBudgetExceeded) rethrow;
        if (error is DioException && !isMirrorNodeFailure(error)) rethrow;
        lastError = error;
        mirror.demoteMirror(url, prefix);
        final reason = mirrorFailureReason(error);
        failures.add((node: prefix, reason: reason));
        addLog(.debug, '镜像节点失败：$prefix（$reason），换下一个', tag: 'Mirror');
        _emitDownloadLog(
          onLog,
          '镜像节点失败，切换下一节点',
          level: DownloadLogLevel.warning,
          detail: '$nodeHost：$reason',
        );
      }
    }
    throw MirrorUnavailable(lastError, attempts: failures);
  }

  String? _detectSystemProxy(Uri url) {
    final scheme = url.scheme;

    final proxyEnv =
        Platform.environment['${scheme}_proxy'] ??
        Platform.environment['${scheme.toUpperCase()}_PROXY'] ??
        Platform.environment['all_proxy'] ??
        Platform.environment['ALL_PROXY'];

    if (proxyEnv != null && proxyEnv.isNotEmpty) {
      return proxyEnv.replaceFirst(RegExp(r'^https?://'), '');
    }

    if (Platform.isWindows) {
      //缓存过期时后台重检一次（reg 是进程调用，不能阻塞请求路径）；
      //本次连接仍用旧值，后续连接生效——代理软件开关后最多一个保鲜期内自愈
      if (shouldRedetectSystemProxy(
        checked: _windowsSystemProxyChecked,
        at: _windowsSystemProxyAt,
        refreshing: _windowsSystemProxyRefreshing,
        now: DateTime.now(),
      )) {
        unawaited(_detectWindowsSystemProxy());
      }
      return _windowsSystemProxyChecked ? _windowsSystemProxy : null;
    }

    return null;
  }

  ///Windows 系统代理检测结果（null = 无代理）；由异步检测填充
  String? _windowsSystemProxy;

  ///是否已完成过检测（区分「未检测」与「无代理」两种 null）
  bool _windowsSystemProxyChecked = false;

  ///最近一次检测完成的时间，用于缓存保鲜期判断
  DateTime? _windowsSystemProxyAt;

  ///是否正在后台重检
  bool _windowsSystemProxyRefreshing = false;

  ///系统代理缓存的保鲜期：过期后请求路径会触发后台重检；
  ///否则代理软件开关后，注册表里已变化的代理会被一直使用
  static const _systemProxyTtl = Duration(seconds: 30);

  ///异步检测 Windows 系统代理并缓存结果
  ///
  ///`reg` 是进程调用，不能在请求路径同步执行——否则每个连接都
  ///`Process.runSync` 阻塞主 isolate 导致 UI 卡顿；启动时检测一次，
  ///缓存过期（[_systemProxyTtl]）后由请求路径再次触发，保证代理软件
  ///开关后注册表的变化能在保鲜期之内被感知
  Future<void> _detectWindowsSystemProxy() async {
    if (_windowsSystemProxyRefreshing) return;
    _windowsSystemProxyRefreshing = true;
    try {
      final result = await Process.run('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
      ], runInShell: false);
      if (result.exitCode == 0) {
        _windowsSystemProxy = parseWindowsSystemProxy(result.stdout.toString());
      }
    } catch (_) {
      //检测失败保持旧值（可能只是 reg 暂时不可用），下个保鲜期再试
    } finally {
      _windowsSystemProxyRefreshing = false;
      _windowsSystemProxyChecked = true;
      _windowsSystemProxyAt = DateTime.now();
    }
  }

  ///是否需要（重新）检测系统代理：没检测过、结果过期时为 true；
  ///已有检测在跑时不重复触发
  @visibleForTesting
  static bool shouldRedetectSystemProxy({
    required bool checked,
    required DateTime? at,
    required bool refreshing,
    required DateTime now,
  }) {
    if (refreshing) return false;
    if (!checked || at == null) return true;
    return now.difference(at) >= _systemProxyTtl;
  }

  ///从 `reg query` 输出解析系统代理
  ///
  ///必须同时满足 `ProxyEnable = 1` 才启用，否则即使 `ProxyServer` 残留历史值
  ///（关停的代理软件常留下 `127.0.0.1:<port>`）也视为无代理，避免把已关闭的
  ///代理当成有效路由导致请求全部被拒
  @visibleForTesting
  static String? parseWindowsSystemProxy(String regOutput) {
    final enableMatch = RegExp(
      r'ProxyEnable\s+REG_DWORD\s+0x([0-9a-fA-F]+)',
    ).firstMatch(regOutput);
    if (enableMatch == null) return null;
    if (int.tryParse(enableMatch.group(1)!, radix: 16) != 1) return null;

    final serverMatch = RegExp(
      r'ProxyServer\s+REG_SZ\s+(.+)',
    ).firstMatch(regOutput);
    if (serverMatch == null) return null;
    final proxy = serverMatch.group(1)!.trim();
    return proxy.isEmpty ? null : proxy;
  }

  ///切换为跟随系统代理（取消自定义 / 关闭状态）
  void clearProxy() {
    _proxyHost = null;
    _proxyPort = null;
    _proxyUsername = null;
    _proxyPassword = null;
    _proxyOff = false;
    _recreateClient();
  }

  ///设置自定义代理
  void setProxy({
    required String host,
    required int port,
    String? username,
    String? password,
  }) {
    _proxyHost = host;
    _proxyPort = port;
    _proxyUsername = username;
    _proxyPassword = password;
    _proxyOff = false;
    _recreateClient();
  }

  ///显式关闭代理（直连）
  void disableProxy() {
    _proxyHost = null;
    _proxyPort = null;
    _proxyUsername = null;
    _proxyPassword = null;
    _proxyOff = true;
    _recreateClient();
  }

  ///自定义代理是否有效（host 非空且 port 合法）
  bool get _hasValidCustomProxy =>
      (_proxyHost?.isNotEmpty ?? false) && (_proxyPort ?? 0) > 0;

  bool get hasCustomProxy => _hasValidCustomProxy;

  /// 日志 / 设置页展示用的代理描述：**不带用户名**，凭证不落日志
  String get proxyInfo {
    if (!_hasValidCustomProxy) return _proxyOff ? 'off' : 'system';
    return '$_proxyHost:$_proxyPort';
  }

  // ---- HTTP methods ----

  ///限流时最多等多久：等太久不如直接告诉用户什么时候恢复，别把界面挂住
  static const Duration _maxRateLimitWait = Duration(seconds: 30);

  ///限流后最多再试几次
  static const int _rateLimitRetryLimit = 2;

  ///限流的等待时长：只认服务端明确给出的信号
  ///
  ///GitHub 文档要求：有 `retry-after` 就照它等；`x-ratelimit-remaining` 为 0 时
  ///等到 `x-ratelimit-reset`（UTC 纪元秒）。429 / 带 Retry-After 的 503 也算。
  ///没有这些头的 403 / 503 不算限流，交给上层原有逻辑（镜像回退 / 报错）
  @visibleForTesting
  static Duration? rateLimitWait(DioException error) {
    final response = error.response;
    if (response == null) return null;
    final status = response.statusCode;
    final headers = response.headers;
    final retryAfterRaw = headers.value('retry-after')?.trim();
    final retryAfter = _parseRetryAfter(retryAfterRaw);
    final isRateLimited =
        status == 429 ||
        (status == 403 &&
            (headers.value('x-ratelimit-remaining')?.trim() == '0' ||
                retryAfter != null)) ||
        (status == 503 && retryAfter != null);
    if (!isRateLimited) return null;

    if (retryAfter != null) return retryAfter;
    final reset = int.tryParse(
      headers.value('x-ratelimit-reset')?.trim() ?? '',
    );
    if (reset != null) {
      final wait = DateTime.fromMillisecondsSinceEpoch(
        reset * 1000,
      ).difference(DateTime.now());
      return wait.isNegative ? Duration.zero : wait;
    }
    return null;
  }

  ///`retry-after` 两种形态都认：秒数，或 HTTP-date（RFC 7231）
  static Duration? _parseRetryAfter(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final seconds = int.tryParse(raw);
    if (seconds != null) return Duration(seconds: max(0, seconds));
    try {
      final at = HttpDate.parse(raw);
      final wait = at.difference(DateTime.now());
      return wait.isNegative ? Duration.zero : wait;
    } catch (_) {
      //畸形头（`1.5`、`120s`、坏日期）：HttpDate.parse 抛的是 HttpException，
      //这里一律当「没给等待时长」，别让限流判据把请求带崩
      return null;
    }
  }

}
