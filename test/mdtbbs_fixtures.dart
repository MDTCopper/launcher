import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/util/io/copper_io.dart';

/// 用例起步环境
///
/// `cio` 的连接工厂（`findProxy`）会读全局 `config` 判断是不是镜像节点，
/// 而 `config` 要 `initAppConfig()` 之后才存在 ⇒ 这里造一份默认配置顶上；
/// 再关掉代理，免得本地假服务端的请求被系统代理带走
void setUpMdtbbsEnvironment() {
  config = AppConfig(version: 'test');
  cio.disableProxy();
}

/// 假服务端收到的一次请求（断言请求构造用）
class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.path,
    required this.query,
    required this.headers,
    required this.bodyBytes,
  });

  final String method;

  /// 去掉 `/api/v1` 前缀后的业务路径
  final String path;
  final Map<String, String> query;

  /// 头名一律小写（[HttpHeaders] 本身就归一了）
  final Map<String, String> headers;

  /// 原始字节：上传的是 zip，用字符串承载会被 UTF-8 解码毁掉
  final List<int> bodyBytes;

  /// 文本形态（二进制内容只用于人眼看，比较请用 [bodyBytes]）
  String get body => utf8.decode(bodyBytes, allowMalformed: true);

  Map<String, dynamic> get json => bodyBytes.isEmpty
      ? const {}
      : (jsonDecode(body) as Map).cast<String, dynamic>();

  String? header(String name) => headers[name.toLowerCase()];
}

/// 假服务端的答复
class FakeResponse {
  const FakeResponse(this.statusCode, [this.body, this.headers]);

  final int statusCode;

  /// Map / List 会编成 JSON，String 原样送，null 表示空体
  final Object? body;
  final Map<String, String>? headers;

  /// 官方信封的成功响应
  static FakeResponse ok(Object? data, {Map<String, dynamic>? meta}) =>
      FakeResponse(200, {
        'data': data,
        'meta': meta ?? {'request_id': 'req_test'},
      });

  /// 官方信封的错误响应
  static FakeResponse error(
    int statusCode,
    String code, {
    String message = '',
    List<Object?> details = const [],
    bool retryable = false,
  }) => FakeResponse(statusCode, {
    'error': {
      'code': code,
      'message': message,
      'retryable': retryable,
      'details': details,
    },
    'meta': {'request_id': 'req_test'},
  });

  /// MindAuth 的 OAuth 标准错误（`error` 是字符串，不是信封）
  static FakeResponse oauthError(
    int statusCode,
    String code, [
    String? description,
  ]) => FakeResponse(statusCode, {
    'error': code,
    'error_description': ?description,
  });
}

/// 不同 key 又拿已经用过的 refresh token 来刷时，服务端的两种语义
enum FakeOldTokenPolicy {
  /// 只拒这一次，新发出去的那份继续有效
  invalidGrant,

  /// 判成重放，把这个账号对该客户端的整个 refresh token 族撤销
  revokeFamily,
}

/// 有状态的 refresh token 轮换：旧 token 用过一次即作废
///
/// 钉住官方约定的两条：同一个 `Idempotency-Key` 重复提交回放首次结果、不产生
/// 第二次轮换；换 key 拿旧 token 再刷按 [oldTokenPolicy] 拒掉或撤销整个族
class FakeRefreshTokenRotation {
  FakeRefreshTokenRotation({
    Iterable<String> initialTokens = const [],
    this.oldTokenPolicy = FakeOldTokenPolicy.invalidGrant,
  }) : _validTokens = {...initialTokens};

  final FakeOldTokenPolicy oldTokenPolicy;

  /// 仍能换 token 的那些
  final Set<String> _validTokens;

  /// 用过一次、已经作废的那些
  final Set<String> _usedTokens = {};

  /// 每个幂等键的首次结果
  final Map<String, Map<String, dynamic>> _firstResults = {};

  int _rotationCount = 0;
  bool _familyRevoked = false;

  /// 当前有效的 token 集合（断言轮换后哪份还能用）
  Set<String> get validTokens => Set.unmodifiable(_validTokens);

  /// 已经用过的 token 集合
  Set<String> get usedTokens => Set.unmodifiable(_usedTokens);

  /// 实际发生了几次轮换
  int get rotationCount => _rotationCount;

  /// 整个族是否被撤销过
  bool get familyRevoked => _familyRevoked;

  void addToken(String token) => _validTokens.add(token);

  /// 接管假服务端的 `/api/token`
  FakeResponse handle(RecordedRequest request) {
    if (request.json['grant_type'] != 'refresh_token') {
      return FakeResponse.oauthError(400, 'unsupported_grant_type');
    }
    final key = request.header('idempotency-key');
    if (key == null || key.isEmpty) {
      return FakeResponse.oauthError(
        400,
        'invalid_request',
        '刷新必须带 Idempotency-Key',
      );
    }

    // 同一个 key 只认首次结果：重试时不该再轮换一次
    final first = _firstResults[key];
    if (first != null) return FakeResponse(200, first);

    final presented = '${request.json['refresh_token'] ?? ''}';
    if (_validTokens.remove(presented)) {
      _usedTokens.add(presented);
      _rotationCount++;
      final issued = <String, dynamic>{
        'access_token': 'at-$_rotationCount',
        'refresh_token': 'rt-rotated-$_rotationCount',
        'expires_in': 3600,
      };
      _validTokens.add(issued['refresh_token'] as String);
      _firstResults[key] = issued;
      return FakeResponse(200, issued);
    }

    // 换 key 拿旧 token 来刷：按配置判重放，重放则整族作废
    if (_usedTokens.contains(presented) &&
        oldTokenPolicy == FakeOldTokenPolicy.revokeFamily) {
      _validTokens.clear();
      _familyRevoked = true;
    }
    return FakeResponse.oauthError(400, 'invalid_grant', '刷新凭证已失效');
  }
}

/// 本地假服务端：按方法 + 路径分发，并把收到的请求记下来
///
/// 真实接口要等管理员批准 scope 才能调，所以请求构造与响应处理只能靠它验证
class FakeMdtbbsServer {
  FakeMdtbbsServer._(this._server);

  final HttpServer _server;
  final Map<String, FakeResponse Function(RecordedRequest)> _routes = {};

  /// 收到过的请求，按到达顺序
  final List<RecordedRequest> requests = [];

  /// 是否模拟真实的 **CSRF 守卫**：写请求必须同时带
  /// `Cookie: csrf_token=<值>` 与 `X-CSRF-Token: <值>`，否则 403 + `{success:false}`
  /// （真实论坛就是这样，且那个错误体不是 V1 信封）
  bool csrfGuardEnabled = false;

  /// 下一次写请求**故意以 CSRF 理由拒一次**（随后恢复），
  /// 用来逼出「客户端重新引令牌并重试」那条路
  bool csrfRejectNextWrite = false;

  final String _csrfToken = 'csrf-token-initial';

  String get csrfToken => _csrfToken;

  static Future<FakeMdtbbsServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = FakeMdtbbsServer._(server);
    fake._serve();
    return fake;
  }

  String get origin => 'http://127.0.0.1:${_server.port}';

  /// 论坛 API 基址（配置覆盖用）
  String get apiBase => '$origin/api/v1';

  /// MindAuth issuer（配置覆盖用）
  String get issuer => origin;

  /// 注册路由；[method] 传 null 表示任意方法
  void on(
    String? method,
    String path,
    FakeResponse Function(RecordedRequest request) handler,
  ) {
    _routes['${method ?? '*'}|$path'] = handler;
  }

  /// 固定答复（不关心请求内容时用）
  void reply(String? method, String path, FakeResponse response) {
    on(method, path, (_) => response);
  }

  /// 装上有状态的 refresh token 轮换，返回轮换器供断言
  ///
  /// 只接管 `/api/token`；没显式启用的用例仍走 [reply] / [on] 的固定答复
  FakeRefreshTokenRotation enableRefreshRotation({
    Iterable<String> initialTokens = const [],
    FakeOldTokenPolicy oldTokenPolicy = FakeOldTokenPolicy.invalidGrant,
  }) {
    final rotation = FakeRefreshTokenRotation(
      initialTokens: initialTokens,
      oldTokenPolicy: oldTokenPolicy,
    );
    on('POST', '/api/token', rotation.handle);
    return rotation;
  }

  List<RecordedRequest> requestsTo(String path) => [
    for (final request in requests)
      if (request.path == path) request,
  ];

  Future<void> close() async {
    await _server.close(force: true);
  }

  /// 写请求的 CSRF 校验：`X-CSRF-Token` 与 `Cookie` 里的值都要等于当前令牌
  bool _csrfAccepted(RecordedRequest request) {
    final header = request.header('x-csrf-token');
    if (header == null || header != _csrfToken) return false;
    final cookie = request.header('cookie') ?? '';
    return cookie.contains('csrf_token=$_csrfToken');
  }

  void _serve() {
    _server.listen((request) async {
      final bodyBytes = <int>[];
      await for (final chunk in request) {
        bodyBytes.addAll(chunk);
      }
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name.toLowerCase()] = values.join(', ');
      });

      final recorded = RecordedRequest(
        method: request.method,
        path: _stripApiPrefix(request.uri.path),
        query: request.uri.queryParameters,
        headers: headers,
        bodyBytes: bodyBytes,
      );
      requests.add(recorded);

      final handler =
          _routes['${request.method}|${recorded.path}'] ??
          _routes['*|${recorded.path}'];
      var response =
          handler?.call(recorded) ??
          FakeResponse(404, {'error': 'no_route_for_${recorded.path}'});

      // CSRF 守卫：只在写请求上校验，且错误体刻意用论坛第一方的形状
      final isWrite = request.method != 'GET';
      var rejectedByCsrf = false;
      if (csrfGuardEnabled && isWrite) {
        if (csrfRejectNextWrite) {
          // 故意拒一次（随后恢复）：逼出客户端「重新引令牌 + 重试」
          csrfRejectNextWrite = false;
          rejectedByCsrf = true;
        } else if (!_csrfAccepted(recorded)) {
          rejectedByCsrf = true;
        }
      }
      if (rejectedByCsrf) {
        response = const FakeResponse(403, {
          'success': false,
          'message': 'CSRF token invalid',
        });
      }

      // 真实站点**每个响应**都会 set-cookie 发令牌（不只在守卫开启时），
      // 所以客户端通常不用专门去「引」一次
      request.response.headers.add(
        'set-cookie',
        'csrf_token=$_csrfToken; Max-Age=86400; Path=/',
      );

      request.response.statusCode = response.statusCode;
      final payload = response.body;
      if (payload != null) {
        // 与 [FakeResponse.body] 的约定一致：String 原样送（当纯文本），Map / List 编成 JSON
        request.response.headers.contentType = switch (payload) {
          List<int>() => ContentType.binary,
          String() => ContentType.text,
          _ => ContentType.json,
        };
      }
      // 自定义响应头必须在**写正文之前**设：write / add 一提交，headers 就不可变了
      // （此前这段在下面，所以自定义头从来没能真正发出去，会抛 HTTP headers are not mutable）
      response.headers?.forEach((name, value) {
        request.response.headers.set(name, value);
      });
      if (payload is List<int>) {
        request.response.add(payload);
      } else if (payload != null) {
        request.response.write(
          payload is String ? payload : jsonEncode(payload),
        );
      }
      await request.response.close();
    });
  }

  static String _stripApiPrefix(String path) =>
      path.startsWith('/api/v1') ? path.substring('/api/v1'.length) : path;
}
