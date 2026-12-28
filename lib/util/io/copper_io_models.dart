part of 'copper_io.dart';

typedef HttpStatusCallback = void Function(HttpDownloadState state);

enum DownloadLogLevel { info, success, warning, error }

typedef DownloadLogCallback =
    void Function(
      String step, {
      DownloadLogLevel level,
      String? detail,
    });

enum HttpDownloadStatus {
  idle,
  connecting,
  downloading,
  merging,
  completed,
  failed,
  cancelled,
}

class HttpDownloadState {
  int downloaded;
  int total;
  double speed;
  double progress;
  HttpDownloadStatus status;
  int chunkCount;

  ///按分块状态汇总的值：只是给 UI 少算一遍，真相始终是 [chunks]
  int completedChunks;
  int connectingChunks;
  List<HttpChunkInfo> chunks;

  HttpDownloadState({
    this.downloaded = 0,
    this.total = 0,
    this.speed = 0,
    this.progress = 0,
    this.status = HttpDownloadStatus.idle,
    this.chunkCount = 0,
    this.completedChunks = 0,
    this.connectingChunks = 0,
    List<HttpChunkInfo>? chunks,
  }) : chunks = chunks ?? [];

  String get speedText {
    if (speed < KB) return '${speed.toStringAsFixed(1)} B/s';
    if (speed < MB) return '${(speed / KB).toStringAsFixed(1)} KB/s';
    return '${(speed / MB).toStringAsFixed(1)} MB/s';
  }

  String get progressText {
    if (total == 0) return '0.0%';
    return '${(progress * 100).toStringAsFixed(1)}%';
  }
}

class HttpChunkInfo {
  final int index;
  final int start;
  final int end;
  final int size;
  int received;
  HttpChunkStatus status;

  HttpChunkInfo({
    required this.index,
    required this.start,
    required this.end,
    required this.size,
    this.received = 0,
    this.status = HttpChunkStatus.pending,
  });

  double get progress => size > 0 ? received / size : 0;
}

enum HttpChunkStatus { pending, connecting, downloading, complete, failed }

// --- 共享限速器：基于滑动窗口，精准控制总速率 ---

class _RateLimiter {
  final int bytesPerSecond;
  int _totalBytes = 0;
  final Stopwatch _stopwatch = Stopwatch()..start();
  bool _firstChunk = true;

  _RateLimiter(this.bytesPerSecond);

  Future<void> throttle(int bytes) async {
    _totalBytes += bytes;
    final elapsedMs = _stopwatch.elapsedMilliseconds;

    // 第一个数据块通常较大（TCP 初始窗口），延后建立基线避免误伤
    if (_firstChunk) {
      _firstChunk = false;
      if (elapsedMs < 200) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
      _stopwatch.reset();
      _totalBytes = bytes;
      return;
    }

    final expectedMs = (_totalBytes / bytesPerSecond * 1000).round();
    final deficit = expectedMs - elapsedMs;

    if (deficit > 0) {
      await Future.delayed(Duration(milliseconds: deficit));
    }
  }
}

// --- 全局网络单例 ---

/// Copper 项目唯一的网络入口：合并原 [HttpHelper]（代理/分块下载）与
/// [Downloader]（多分块 task 下载），对外复刻 dio 的方法面
///
/// 请求工作流：
/// 1. 直连官方 URL，拦截器自动补 UA；请求 api.github.com 且配置了
///    token 时附加 Authorization
/// 2. 直连失败（连接类错误）→ 走 github 镜像（[GithubMirror]）回退，
///    官方优先、错误驱动，镜像选最优并带 TTL 缓存
/// 3. 大文件下载走分块并发（断点续传）或单流回退，限速/线程默认值来自
///    [config]
///
/// 代理三模式（跟随系统/自定义/关闭）与下载默认值在启动或设置页变更后
/// 通过 [applySettings] 同步，无需重启
final CopperIO cio = CopperIO.instance;


class _Chunk {
  final int index;

  ///本块在源文件里的起始偏移（区间本身，不随下载进度变）
  final int start;

  ///本块区间的末尾；慢块被拆分时会把尾部让给新块，所以要可变
  int end;
  int size;

  ///已收字节数（含续传带过来的部分）
  int received;

  ///**已确认落盘**的字节数：写循环每攒够一批就 fsync 一次并推进它；
  ///元数据只记这个值 —— 记 [received] 会把还在页缓存里的字节也写进去，
  ///掉电后那就是文件里的一个洞
  int durableReceived;

  ///下一个要写的绝对偏移：续传与重试都从这里接，已收的字节不重下
  int nextOffset;

  ///这个块是什么时候被领走的（算「自领块以来的平均速率」用；没领走时为 null）
  DateTime? claimedAt;

  ///被领走时的 [received]：平均速率只算这一趟下的字节
  int startReceived = 0;

  ///连续多少个采样窗口明显慢于其它块
  int slowStreak = 0;

  ///已被某个 worker 领走（避免重复下载同一区间）
  bool claimed = false;

  ///这一趟连接自己的取消令牌：低速看门狗只断这一条，不影响别的块
  CancelToken? cancelToken;

  ///刚才是不是被低速看门狗断的（是的话按链路问题重试，不当用户取消）
  bool lowSpeedAborted = false;

  HttpChunkStatus status;

  _Chunk(this.index, this.start, this.end, this.size, this.received)
    : nextOffset = start + received,
      //续传带过来的那段是上一轮记进元数据的，按定义已经落盘
      durableReceived = received,
      //续传时已经下满的块直接算完成：`claimNext` 会跳过 remaining 为 0 的块，
      //状态若还留在 pending，它就永远没被领走、也永远不算完成 ⇒ 整单收尾条件
      //永远不成立，worker 全挂起、零字节零报错地卡死
      status = received >= size
          ? HttpChunkStatus.complete
          : HttpChunkStatus.pending;

  ///还没下完的字节数
  int get remaining => end - nextOffset + 1;
}

///服务端（或中间网关）嘴上支持 Range、实际回整包 200
///
///**故意不是 [DioException]**：调用方（[_downloadChunkedWithFallback]）据此
///换成单流整包重下
class _RangeIgnored implements Exception {}

/// 运行中直连持续低速、后台实测镜像明显更快时抛出，由外层保留续传进度切到镜像
class _SwitchToMirrorSlowDirect implements Exception {
  const _SwitchToMirrorSlowDirect({
    required this.directRateBytes,
    required this.mirrorRateBytes,
    required this.mirrorNode,
  });

  final double directRateBytes;
  final double mirrorRateBytes;
  final String mirrorNode;
}

/// 直连下载中途的慢速观测器：过预热期后窗口均值低于阈值时在后台试探镜像一次，
/// 仅在镜像实测显著更快时触发切源，避免误伤本身带宽较低的弱网用户
class _SlowDirectWatcher {
  _SlowDirectWatcher({
    required this.enabled,
    required this.url,
    required this.headers,
    required this.onSwitchReady,
    required this.probeFasterMirror,
    CancelToken? parentCancelToken,
  }) : startedAt = DateTime.now(),
       _windowAt = DateTime.now() {
    if (parentCancelToken != null) {
      unawaited(
        parentCancelToken.whenCancel.then((_) => dispose()),
      );
    }
  }

  final bool enabled;
  final String url;
  final Map<String, String>? headers;
  final VoidCallback onSwitchReady;
  final Future<({String node, double rateBytes})?> Function({
    required String url,
    required double directRateBytes,
    CancelToken? cancelToken,
    Map<String, String>? headers,
  })
  probeFasterMirror;

  final DateTime startedAt;
  final CancelToken _probeCancel = CancelToken();

  DateTime _windowAt;
  int _windowBytes = 0;
  bool _checked = false;
  bool _disposed = false;

  _SwitchToMirrorSlowDirect? pendingSwitch;

  void tick({required int downloaded, required int totalSize}) {
    if (!enabled || _checked || _disposed || pendingSwitch != null) return;
    final now = DateTime.now();
    if (now.difference(startedAt) < CopperIO._slowDirectWarmup) {
      _windowAt = now;
      _windowBytes = downloaded;
      return;
    }
    final elapsedSec = now.difference(_windowAt).inMilliseconds / 1000.0;
    if (elapsedSec < CopperIO._slowDirectWindow.inSeconds) return;

    final bytes = downloaded - _windowBytes;
    _windowAt = now;
    _windowBytes = downloaded;

    if (totalSize > 0 &&
        totalSize - downloaded < CopperIO._slowDirectMinRemainingBytes) {
      return;
    }
    final rate = bytes / elapsedSec;
    if (rate >= CopperIO._slowDirectThresholdBytes) return;

    _checked = true;
    unawaited(_probe(rate));
  }

  Future<void> _probe(double directRate) async {
    final faster = await probeFasterMirror(
      url: url,
      directRateBytes: directRate,
      cancelToken: _probeCancel,
      headers: headers,
    );
    if (_disposed || faster == null) return;
    pendingSwitch = _SwitchToMirrorSlowDirect(
      directRateBytes: directRate,
      mirrorRateBytes: faster.rateBytes,
      mirrorNode: faster.node,
    );
    onSwitchReady();
  }

  void dispose() {
    _disposed = true;
    if (!_probeCancel.isCancelled) _probeCancel.cancel('watcher-disposed');
  }
}

///某个分块把重试用尽了
///
///带上原因与原始错误：上层据此判断「要不要带着续传现场整单再来一次」、
///「直连这条路要不要换镜像」，写盘失败与用户取消都重试不了
class ChunkDownloadFailed implements Exception {
  ChunkDownloadFailed(this.index, this.reason, {required this.cause});

  final int index;

  ///给用户看的原因（状态码 / 失败类型 / 写盘失败说明）
  final String reason;

  final Object cause;

  bool get isWriteError => cause is FileSystemException;

  @override
  String toString() => '分块 [$index] 下载失败：$reason';
}

///这次失败是不是「用户取消」
///
///两条下载路都要按它决定状态码：取消报 `cancelled`、真失败报 `failed`，
///调用方（任务卡片 / 换源逻辑）靠这个区分「自己停的」和「这个源不行」
bool _isCancelled(CancelToken? cancelToken, Object error) =>
    cancelToken?.isCancelled == true ||
    (error is DioException && CancelToken.isCancel(error));

///取消现场要抛的异常：优先用 [CancelToken] 自己那个，保证调用方
///`CancelToken.isCancel` 认得出；没有 token 时现造一个同类型的
DioException _cancelError(CancelToken? cancelToken, String url) =>
    cancelToken?.cancelError ??
    DioException(
      requestOptions: RequestOptions(path: url),
      type: DioExceptionType.cancel,
    );

/// 是否连接类失败（网络不通 / 代理不可用，属于「可重试」的网络问题）
///
/// 与 404 这类「资源不存在」、403 这类「接口拒绝」区分开
bool isNetworkFailure(DioException error) => switch (error.type) {
  DioExceptionType.connectionError ||
  DioExceptionType.connectionTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.receiveTimeout => true,
  _ => false,
};

/// 传输层失败：连接类失败 + dio 归到 [DioExceptionType.unknown] 的中断
///
/// 「Software caused connection abort」「Connection reset by peer」这类被对端掐断的
/// 连接在 dio 里是 `unknown`（不是 connectionError），但它是**链路问题**：
/// 直连时该回退镜像、镜像时该换下一个节点；用户主动取消不算
bool isTransportFailure(DioException error) =>
    !CancelToken.isCancel(error) &&
    (isNetworkFailure(error) || error.type == DioExceptionType.unknown);

/// 日志里一句「直连为什么失败」：分块失败要带上块号与原因，只看到类名不好查
String _routeFailureReason(Object error) {
  if (error is ChunkDownloadFailed) {
    return '分块 ${error.index + 1} ${error.reason}';
  }
  return error is DioException ? error.type.name : error.runtimeType.toString();
}

/// 直连失败要不要改走镜像：网络类错误一律回退；GitHub 的 401/403（空/失效 token、
/// 匿名限流）也回退——镜像请求不带 token，换 IP 常能绕过
///
/// 分块下载的失败要看成因：传输类（连接 / 接收 / 超时 / 被掐断）才值得换条路，
/// 写盘失败与上游真实答复换哪个源都一样
@visibleForTesting
bool shouldFallbackToMirror(Object error, String url) {
  if (error is ChunkDownloadFailed) {
    if (error.isWriteError) return false;
    final cause = error.cause;
    //流被对端掐断时 dio 把原始异常（HttpException / SocketException）直接抛给响应流，
    //不是 DioException —— 那同样是链路问题；上游真实答复走的是 badResponse，不会被认成链路问题
    if (cause is! DioException || isTransportFailure(cause)) return true;
    //GitHub 的 401/403（匿名限流 / token 失效）与单流路同口径：镜像不带 token，
    //换个 IP 常能绕过，所以分块路也该回退，而不是「既不重试也不换路」
    if (cause.type == DioExceptionType.badResponse &&
        GithubMirror.isGithubUrl(url)) {
      final status = cause.response?.statusCode;
      return status == 401 || status == 403;
    }
    return false;
  }
  if (error is! DioException) return false;
  if (isTransportFailure(error)) return true;
  if (error.type == DioExceptionType.badResponse &&
      GithubMirror.isGithubUrl(url)) {
    final status = error.response?.statusCode;
    return status == 401 || status == 403;
  }
  return false;
}

/// 镜像节点这次失败该不该换节点：连接类失败，或节点回 403 / 429 / 5xx///
/// 403 常是节点自己拒绝（限流 / 不服务境外 IP）而不是上游答复，换一个节点往往就好；
/// 404 这类是上游真实答复，换谁都一样，所以不算节点失败（镜像 404 不当故障）
bool isMirrorNodeFailure(DioException error) {
  if (isTransportFailure(error)) return true;
  final status = error.response?.statusCode;
  if (status == null) return false;
  return status == 403 || status == 429 || status >= 500;
}

/// 解析 `Content-Range: bytes 100-199/1000` 的区间起点；解析不了返回 null
///
/// 单流续传只看 206 不够：网关可能回 206 但区间起点不是我们要的位置，
/// 那种响应拼进旧数据后面就是静默坏文件
int? _contentRangeStart(String? header) {
  if (header == null || header.isEmpty) return null;
  final match = RegExp(r'bytes\s+(\d+)-').firstMatch(header);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// 节点失败原因（写日志用）：有状态码就报状态码，否则报 dio 的失败类型
String mirrorFailureReason(Object error) {
  if (error is ChunkDownloadFailed) {
    return '分块 ${error.index + 1} ${error.reason}';
  }
  if (error is DioException) {
    final status = error.response?.statusCode;
    return status == null ? error.type.name : 'HTTP $status';
  }
  return error.runtimeType.toString();
}

/// 将下载/网络异常格式化为准确可读的中文原因，避免把内部中止误报成用户取消
String describeDownloadError(Object error, {CancelToken? cancelToken}) {
  if (cancelToken?.isCancelled == true) return '已取消';
  if (error is DownloadBudgetExceeded) return '$error';
  if (error is MirrorUnavailable) return '$error';
  if (error is ChunkDownloadFailed) {
    final cause = error.cause;
    if (cause is DioException &&
        cause.type == DioExceptionType.receiveTimeout &&
        (cause.message?.contains('速率过低') ?? false)) {
      return cause.message!;
    }
    if (cause is FileSystemException) {
      return '写盘失败（${cause.osError?.message ?? cause.message}）';
    }
    final causeText = cause is DioException
        ? describeDownloadError(cause)
        : (cause is HttpException ? cause.message : null);
    if (causeText != null && causeText.isNotEmpty && causeText != error.reason) {
      return '分块 ${error.index + 1} 失败：$causeText';
    }
    return '分块 ${error.index + 1} 失败：${error.reason}';
  }
  if (error is FileSystemException) {
    return '文件写入失败（${error.osError?.message ?? error.message}）';
  }
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        return '连接超时，请检查网络或代理设置';
      case DioExceptionType.sendTimeout:
        return '发送请求超时';
      case DioExceptionType.receiveTimeout:
        if (error.message != null && error.message!.contains('速率过低')) {
          return error.message!;
        }
        return '接收数据超时（连接长时间无响应）';
      case DioExceptionType.connectionError:
        return '网络连接失败（网络不通或代理不可用）';
      case DioExceptionType.badCertificate:
        return 'HTTPS 证书校验失败';
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        return status == null ? '服务器返回异常响应' : '服务器返回异常状态（HTTP $status）';
      case DioExceptionType.cancel:
        return '连接被中断（非用户主动取消）';
      case DioExceptionType.unknown:
        final inner = error.error;
        if (inner is FileSystemException) {
          return '文件写入失败（${inner.osError?.message ?? inner.message}）';
        }
        if (inner is SocketException) {
          return '网络连接中断（${inner.osError?.message ?? inner.message}）';
        }
        if (inner is HttpException) {
          return '连接被对端中断（${inner.message}）';
        }
        final msg = error.message;
        return (msg != null && msg.isNotEmpty) ? '网络传输中断（$msg）' : '网络传输中断';
      default:
        final msg = error.message;
        return (msg != null && msg.isNotEmpty)
            ? '网络异常（${error.type.name}：$msg）'
            : '网络异常（${error.type.name}）';
    }
  }
  return '$error'.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
}

/// 日志里的网络失败描述：类型 + 状态码 + 消息（消息是排查依据，URL 已在调用点脱敏）
String dioFailureText(DioException error) {
  final status = error.response?.statusCode;
  final statusText = status == null ? '' : '（HTTP $status）';
  final message = error.message;
  return message == null || message.isEmpty
      ? '${error.type.name}$statusText'
      : '${error.type.name}$statusText（$message）';
}

/// 该族的镜像节点全部失败
///
/// **故意不是 [DioException]**：调用方（[CopperIO._githubFallback]）据此回退直连
class MirrorUnavailable implements Exception {
  const MirrorUnavailable(
    this.lastError, {
    this.reason,
    this.attempts = const [],
  });

  /// 最后一个节点的失败原因
  final Object? lastError;

  /// 没有具体节点失败时的一句说明（没配置节点 / 候选全都没探通）
  final String? reason;

  /// 这次试过的节点与各自的失败原因（按尝试顺序）
  ///
  /// 用户看到的是「镜像都挂了」，得能看出是连不上、被限流还是回 5xx
  final List<({String node, String reason})> attempts;

  @override
  String toString() {
    if (reason != null) return reason!;
    if (attempts.isEmpty) return '镜像节点全部失败（最后一个错误：$lastError）';
    final detail = attempts.map((a) => '${a.node} ${a.reason}').join('、');
    return '镜像节点全部失败（$detail）';
  }
}

/// 把「直连失败」与「镜像失败」合成一条能给用户看的错误
///
/// 类型跟着 [directError] 走：网络类仍是 [DioException]，上层照旧按「网络错误」提示；
/// 只是消息里补上镜像那半 —— 原来镜像失败会整条盖掉直连的真因，用户只看到
/// 「无可用镜像节点」，分不清是网线断了还是镜像都挂了
Object combineRouteFailure(Object directError, Object mirrorError) {
  //预算用尽不是「路由失败」：它要原样冒到最外层（决定保不保 .part、怎么提示），
  //不能被合成消息包成普通网络错误
  if (mirrorError is DownloadBudgetExceeded) return mirrorError;
  if (directError is! DioException) return directError;
  final directReason = mirrorFailureReason(directError);
  return DioException(
    requestOptions: directError.requestOptions,
    response: directError.response,
    type: directError.type,
    error: directError.error,
    stackTrace: directError.stackTrace,
    message: '直连 $directReason；$mirrorError',
  );
}

/// 把响应体解成对象：已经是对象（dio 帮着解过）就原样返回
///
/// dio **只在 content-type 是 JSON 时才帮解析**：真 API 上已经解好，再 `jsonDecode`
/// 会抛 `type 'List<dynamic>' is not a subtype of type 'String'`
@visibleForTesting
Object? decodeJsonBody(Object? data) =>
    data is String ? jsonDecode(data) : data;

/// 取 JSON 并解析成对象：**固定按纯文本取**，再自己解析
///
/// 不能拿 [cio] 返回的 data 直接当对象用：镜像节点回包常常不是 JSON content-type
/// （甚至是 HTML 错误页），此时 data 是 String，当对象用会抛
/// `type 'String' is not a subtype of type 'List<dynamic>?'`
Future<Object?> fetchJsonBody(
  String url, {
  Map<String, String>? headers,
}) async {
  final response = await cio.get<String>(
    url,
    headers: headers ?? const {'User-Agent': 'CopperLauncher'},
    responseType: ResponseType.plain,
  );
  if (response.statusCode != 200) {
    throw HttpException('HTTP ${response.statusCode}');
  }

  final raw = response.data ?? '';
  try {
    return decodeJsonBody(raw);
  } catch (_) {
    throw FormatException('响应不是 JSON：${previewResponseBody(raw)}');
  }
}

/// 异常信息里的响应预览
String previewResponseBody(String raw) {
  final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  return text.length <= 120 ? text : '${text.substring(0, 120)}…';
}

/// 一次下载会话：原始 URL（续传键）、目标与临时路径、取消令牌、预算
///
///四层重试（单块 / 整单 / 路由 / 镜像节点）以前各自持有一半参数，
///分类判据也各写一套；现在都从这一个对象取，预算也只有它一份
class _DownloadSession {
  _DownloadSession({
    required this.url,
    required this.savePath,
    this.cancelToken,
    this.deleteOnError = true,
  }) : partialPath = '$savePath.part',
       metaPath = '$savePath.part.json',
       budget = DownloadBudget();

  ///用户传进来的原始 URL：换镜像后请求地址带前缀，续传键仍用它
  final String url;
  final String savePath;
  final String partialPath;
  final String metaPath;
  final CancelToken? cancelToken;
  final bool deleteOnError;
  final DownloadBudget budget;

  ///本次下载是否已经执行过一次“直连低速切镜像”，防止回退直连后重复触发
  bool slowDirectSwitched = false;

  ///只看用户令牌（不是 `_isCancelled` 那套「含内部取消」的判定）
  bool get userCancelled => cancelToken?.isCancelled == true;
}

/// 明确的客户端永久错误（4xx 且非 408/429）：重试与换源都无意义
bool _isPermanentClientError(Object error) {
  if (error is! DioException ||
      error.type != DioExceptionType.badResponse) {
    return false;
  }
  final code = error.response?.statusCode;
  return code != null && code >= 400 && code < 500 && code != 408 && code != 429;
}

/// 一次下载的预算：总尝试次数 + 停滞上限 + 总时限
///
///防的是「四层重试相乘」：节点轮换 3 × 整单重来 2 × 单块重试 4 …
///以前最坏要十几分钟、几百次 GET 才报错，界面全程只有「下载中」。
///公开只是为了单测能直接构造（下载路径内部只 new 一次）
@visibleForTesting
class DownloadBudget {
  DownloadBudget({DateTime? startedAt})
    : startedAt = startedAt ?? DateTime.now(),
      lastProgressAt = startedAt ?? DateTime.now(),
      deadline = (startedAt ?? DateTime.now()).add(_maxWallClock);

  final DateTime startedAt;

  ///最后一次「下载字节数变多」的时刻：停滞判定的依据
  DateTime lastProgressAt;

  ///总时限：大小探出来后按体积放宽（大文件天然要久）
  DateTime deadline;

  ///已经开始的「整次下载尝试」（整单重来 / 单流重来 / 换路由各算一次）
  int attempts = 0;

  int _lastProgressBytes = 0;

  ///总尝试次数上限：直连 1 + 最多 3 个镜像节点，每路还可能整单重来 + 退化单流；
  ///按「4 路 × 2 次 + 2 次余量」给到 10，再多就是在死链路上空转
  static const int _maxAttempts = 10;

  ///多久没有任何新字节就算「卡死」：比单块的停滞看门狗宽，
  ///因为整单重试 / 换路由期间本来就有退避等待
  static const Duration _stallLimit = Duration(seconds: 90);

  ///兜底总时限：正常下载不该超过它；按体积放宽后另说
  static const Duration _maxWallClock = Duration(minutes: 10);

  ///探到大小/限速后按时速放宽时限：「很慢但可用」按 48KB/s 估，再留一倍余量；
  ///用户自己把限速设得更低时按限速估（不然会被自己设的限速逼到超时）
  void applySize(int totalSize, {int? speedLimit}) {
    if (totalSize <= 0) return;
    final assumedRate = (speedLimit != null && speedLimit > 0)
        ? min(48 * KB, speedLimit)
        : 48 * KB;
    final estimate = Duration(
      seconds: max(120, (totalSize ~/ assumedRate) * 2),
    );
    final current = deadline.difference(startedAt);
    if (estimate > current) deadline = startedAt.add(estimate);
  }

  ///开始一条新路由 / 一次整单重来：还没收到过字节时把停滞计时重置，
  ///否则「排名探测 + 并行探针 + HEAD」这几段耗时会被算进「停滞」
  void notePhaseStart() {
    if (_lastProgressBytes > 0) return;
    lastProgressAt = DateTime.now();
  }

  ///有进展就更新「最后动过」的时刻；只在字节数真的变多时更新
  void noteProgress(int bytes) {
    if (bytes <= _lastProgressBytes) return;
    _lastProgressBytes = bytes;
    lastProgressAt = DateTime.now();
  }

  ///进度归零（回 200 整包重下 / 206 起点不符 / 分块退化为单流）时同步归零水位，
  ///否则新进度全会因为「没有比旧水位大」被丢掉，停滞计时跟着冻结
  void resetProgress() {
    _lastProgressBytes = 0;
    lastProgressAt = DateTime.now();
  }

  ///开始一次整下载尝试：次数或总时限超了就抛出去，不再让四层相乘。
  ///没真正开始的这次不计入 [attempts]（消息里的次数要如实）
  void noteAttempt(String phase) {
    final now = DateTime.now();
    final wouldBe = attempts + 1;
    if (wouldBe > _maxAttempts || now.isAfter(deadline)) {
      throw DownloadBudgetExceeded(
        attempts: attempts,
        elapsed: now.difference(startedAt),
        phase: phase,
        reason: wouldBe > _maxAttempts ? '尝试次数过多' : '总用时过长',
      );
    }
    attempts = wouldBe;
  }

  ///重试退避 / 换路由之前调用：太久没有新字节就别再空转
  void checkStall(String phase) {
    final now = DateTime.now();
    final elapsed = now.difference(startedAt);
    if (now.isAfter(deadline)) {
      throw DownloadBudgetExceeded(
        attempts: attempts,
        elapsed: elapsed,
        phase: phase,
        reason: '总用时过长',
      );
    }
    final idle = now.difference(lastProgressAt);
    if (idle <= _stallLimit) return;
    throw DownloadBudgetExceeded(
      attempts: attempts,
      elapsed: elapsed,
      phase: phase,
      reason: '${idle.inSeconds} 秒没有任何新数据',
    );
  }
}

/// 预算用尽：直接冒泡到最外层，不再被镜像回退/整单重试吞掉
@visibleForTesting
class DownloadBudgetExceeded implements Exception {
  DownloadBudgetExceeded({
    required this.attempts,
    required this.elapsed,
    required this.phase,
    required this.reason,
  });

  final int attempts;
  final Duration elapsed;
  final String phase;
  final String reason;

  @override
  String toString() =>
      '下载已停止：$reason（已尝试 $attempts 次，用时 ${elapsed.inSeconds} 秒，'
      '最后一步：$phase）。网络恢复后重新开始即可，已下部分会接着续传';
}

/// 下载层的统一错误分类：四层重试 / 回退都看它，避免各写一套判据
///
///[transport] 与 [upstream] 目前在「要不要整单重来」上是等价的（都值得再试一次），
///分开是为了以后按类型给不同预算；[budget] 是防御性分支 —— 预算异常按设计直接冒泡，
///不会包进 [ChunkDownloadFailed]
enum _DownloadErrorKind {
  ///用户取消
  cancelled,

  ///预算用尽（次数 / 停滞 / 总时限）
  budget,

  ///写盘失败（磁盘满 / 路径不可写）：换源重试没用
  write,

  ///链路问题（建连 / 接收 / 超时 / 被掐断）：值得换条路再试
  transport,

  ///上游真实答复（404 / 403 等）：换谁都一样
  upstream,
}

_DownloadErrorKind _classifyDownloadError(
  Object error, {
  CancelToken? cancelToken,
}) {
  if (error is DownloadBudgetExceeded) return _DownloadErrorKind.budget;
  if (error is ChunkDownloadFailed) {
    if (error.isWriteError) return _DownloadErrorKind.write;
    //分块失败把原始异常包在 cause 里：按成因分类才准
    return _classifyDownloadError(error.cause, cancelToken: cancelToken);
  }
  if (error is FileSystemException) return _DownloadErrorKind.write;
  if (cancelToken?.isCancelled == true) return _DownloadErrorKind.cancelled;
  if (error is DioException) {
    if (CancelToken.isCancel(error)) return _DownloadErrorKind.cancelled;
    return isTransportFailure(error)
        ? _DownloadErrorKind.transport
        : _DownloadErrorKind.upstream;
  }
  //流被对端掐断时 dio 会把原始异常直接抛给响应体流，不是 DioException
  if (error is HttpException || error is SocketException) {
    return _DownloadErrorKind.transport;
  }
  return _DownloadErrorKind.upstream;
}
