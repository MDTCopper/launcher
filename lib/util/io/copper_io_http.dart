part of 'copper_io.dart';

extension CopperIOHttp on CopperIO {
  ///把「这个请求」包一层限流等待：服务端说等多久就等多久，等不起就直接说清楚
  ///
  ///只包请求类方法，不包下载（大文件不该为了限流头空等）。
  ///[replay] 只对幂等方法打开（GET / HEAD）：PUT / POST / PATCH / DELETE 重放会产生
  ///重复副作用（重复建槽、重复发帖、整包重传），这类只把「什么时候能再来」告诉调用方
  Future<R> _withRateLimitRetry<R>(
    String url,
    Future<R> Function() send, {
    required bool replay,
    CancelToken? cancelToken,
  }) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await send();
      } on DioException catch (e) {
        final wait = CopperIO.rateLimitWait(e);
        if (wait == null) rethrow;
        if (!replay ||
            wait > CopperIO._maxRateLimitWait ||
            attempt >= CopperIO._rateLimitRetryLimit) {
          throw _rateLimitedError(e, wait, url);
        }
        addLog(
          .warning,
          '${Uri.tryParse(url)?.host ?? url} 限流：服务端要求等 '
          '${wait.inSeconds} 秒，之后再试',
          tag: 'Network',
        );
        //等待也要能被用户取消：别让「点了取消」还老老实实睡满 30 秒
        await Future.any([
          Future<void>.delayed(wait),
          if (cancelToken != null) cancelToken.whenCancel,
        ]);
        if (cancelToken?.isCancelled == true) {
          throw _cancelError(cancelToken, url);
        }
      }
    }
  }

  ///限流等不起时的错误：保留原类型（镜像回退 / 调用方判断照旧），消息说清恢复时间
  DioException _rateLimitedError(
    DioException cause,
    Duration wait,
    String url,
  ) {
    final host = Uri.tryParse(url)?.host ?? url;
    final minutes = (wait.inSeconds / 60).ceil();
    final waitText = wait.inMinutes >= 1
        ? '约 $minutes 分钟'
        : '约 ${wait.inSeconds} 秒';
    return DioException(
      requestOptions: cause.requestOptions,
      response: cause.response,
      type: cause.type,
      error: cause.error,
      stackTrace: cause.stackTrace,
      message: '$host 限流：$waitText后才能再请求（${cause.message ?? '无详情'}）',
    );
  }

  Future<Response<T>> get<T>(
    String url, {
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
  }) async {
    _ensureInit();
    return _withRateLimitRetry(
      url,
      () => _githubFallback(
        url,
        (effectiveUrl) => _dio!.get<T>(
          effectiveUrl,
          options: Options(headers: headers, responseType: responseType),
          queryParameters: queryParameters,
          cancelToken: cancelToken,
        ),
      ),
      replay: true,
      cancelToken: cancelToken,
    );
  }

  Future<Response<T>> getUri<T>(
    Uri uri, {
    Map<String, String>? headers,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
  }) async {
    _ensureInit();
    return _withRateLimitRetry(
      uri.toString(),
      () => _githubFallback(
        uri.toString(),
        (effectiveUrl) => _dio!.getUri<T>(
          Uri.parse(effectiveUrl),
          options: Options(headers: headers, responseType: responseType),
          cancelToken: cancelToken,
        ),
      ),
      replay: true,
      cancelToken: cancelToken,
    );
  }

  Future<Response> head(
    String url, {
    Map<String, String>? headers,
    CancelToken? cancelToken,
  }) async {
    _ensureInit();
    return _withRateLimitRetry(
      url,
      () => _githubFallback(
        url,
        (effectiveUrl) => _dio!.head(
          effectiveUrl,
          //HEAD 基本都是探针（探大小 / Range / 可达性）：按探针那档给超时
          options: Options(
            headers: headers,
            connectTimeout: CopperIO._probeConnectTimeout,
            receiveTimeout: CopperIO._probeReceiveTimeout,
          ),
          cancelToken: cancelToken,
        ),
      ),
      replay: true,
      cancelToken: cancelToken,
    );
  }

  Future<Response<T>> post<T>(
    String url, {
    dynamic data,
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
  }) async {
    _ensureInit();
    return _withRateLimitRetry(
      url,
      () => _githubFallback(
        url,
        (effectiveUrl) => _dio!.post<T>(
          effectiveUrl,
          data: data,
          options: Options(headers: headers, responseType: responseType),
          queryParameters: queryParameters,
          cancelToken: cancelToken,
        ),
      ),
      //写请求重放会产生重复副作用：只把「什么时候能再来」报给调用方
      replay: false,
      cancelToken: cancelToken,
    );
  }

  ///上传字节（云存档把 zip 传上去走这里）：[onSendProgress] 报发送进度
  Future<Response<T>> put<T>(
    String url, {
    dynamic data,
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
    ProgressCallback? onSendProgress,
  }) => _sendVerb<T>(
    'PUT',
    url,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    cancelToken: cancelToken,
    responseType: responseType,
    onSendProgress: onSendProgress,
  );

  ///局部更新（云存档的槽位改名、快照固定走这里）
  Future<Response<T>> patch<T>(
    String url, {
    dynamic data,
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
  }) => _sendVerb<T>(
    'PATCH',
    url,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    cancelToken: cancelToken,
    responseType: responseType,
  );

  ///删除（云存档的删槽位 / 删快照走这里）
  Future<Response<T>> delete<T>(
    String url, {
    dynamic data,
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
  }) => _sendVerb<T>(
    'DELETE',
    url,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    cancelToken: cancelToken,
    responseType: responseType,
  );

  ///PUT / PATCH / DELETE 共用：dio 的这三个动词只差一个 method 名，
  ///收敛到一处，不写三段几乎相同的样板
  Future<Response<T>> _sendVerb<T>(
    String method,
    String url, {
    dynamic data,
    Map<String, String>? headers,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    ResponseType responseType = ResponseType.json,
    ProgressCallback? onSendProgress,
  }) async {
    _ensureInit();
    return _withRateLimitRetry(
      url,
      () => _githubFallback(
        url,
        (effectiveUrl) => _dio!.request<T>(
          effectiveUrl,
          data: data,
          options: Options(
            method: method,
            headers: headers,
            responseType: responseType,
          ),
          queryParameters: queryParameters,
          cancelToken: cancelToken,
          onSendProgress: onSendProgress,
        ),
      ),
      //写动词重放会产生重复副作用：只把「什么时候能再来」报给调用方
      replay: false,
      cancelToken: cancelToken,
    );
  }

}
