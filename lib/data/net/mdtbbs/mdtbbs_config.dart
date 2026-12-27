import 'dart:io';

import 'package:flutter/foundation.dart';

/// MDTBBS 社区的接入配置
///
/// **拿到 client_id 后只改 [clientId] 一处即可启用登录**，其余按官方文档固定
class MdtbbsConfig {
  MdtbbsConfig._();

  /// MindAuth 上登记的 Public Client ID（**唯一改动点**）
  ///
  /// Public Client **没有 client_secret** —— 这个 ID 本身是公开标识，
  /// 官方明确要求任何密钥都不该进客户端
  static const defaultClientId = 'a79f33a1f47f3cf21f9b4a38a9661536';

  static String? _clientIdOverride;

  static String get clientId => _clientIdOverride ?? defaultClientId;

  static bool get isConfigured => clientId.isNotEmpty;

  @visibleForTesting
  static set clientIdOverride(String? value) => _clientIdOverride = value;

  /// 论坛 API 基址与 MindAuth issuer
  ///
  /// 例常用 [apiBaseOverride] / [issuerOverride] 把地址指到**本地假服务端**：
  /// 真实接口要等管理员批准 scope 才能调，在那之前这是唯一能自动验证
  /// 请求构造与响应处理的办法
  static const _defaultApiBase = 'https://mdtbbs.cn/api/v1';
  static const _defaultIssuer = 'https://auth.mdtbbs.cn';

  static String? _apiBaseOverride;
  static String? _issuerOverride;

  static String get apiBase => _apiBaseOverride ?? _defaultApiBase;

  static String get issuer => _issuerOverride ?? _defaultIssuer;

  @visibleForTesting
  static set apiBaseOverride(String? value) => _apiBaseOverride = value;

  @visibleForTesting
  static set issuerOverride(String? value) => _issuerOverride = value;

  /// 站点源（`https://mdtbbs.cn`）
  ///
  /// 服务端在下载 / 上传会话里回的 `url` 是**带 `/api/v1` 前缀的站内路径**
  /// （如 `/api/v1/game-saves/uploads/<id>/file`），拼这个而不是 [apiBase]，
  /// 否则会拼成 `/api/v1/api/v1/...`
  static String get origin => Uri.parse(apiBase).origin;

  /// 站内相对路径补成完整地址（头像 `/uploads/avatars/...` 就是这种）
  ///
  /// 已经是 `http(s)://` 的原样返回
  static String resolveUrl(String path) {
    if (path.isEmpty) return path;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$origin${path.startsWith('/') ? '' : '/'}$path';
  }

  static String get authorizeEndpoint => '$issuer/api/authorize';
  static String get tokenEndpoint => '$issuer/api/token';
  static String get revokeEndpoint => '$issuer/api/revoke';
  static String get userInfoEndpoint => '$issuer/api/userinfo';

  /// 桌面回调登记形态：loopback + **端口 0**，运行时随机端口也匹配登记值
  static const registeredRedirectUri = 'http://127.0.0.1:0/oauth/callback';

  /// 「URL 回到软件」用的回调地址（需要 MindAuth 把这条登记进客户端回调白名单）
  ///
  /// Android 默认走这条：跳去浏览器授权时本 App 会被系统挂起，本地 loopback
  /// 服务器收不到回调；授权完成后由系统按 `copper://` 把启动器拉回来。
  /// 桌面端仍默认 loopback，只有显式 `--dart-define=COPPER_OAUTH_SCHEME=true`
  /// 时才改走自定义协议。
  ///
  /// **服务端也要把 `copper://oauth/callback` 登记进回调白名单**，否则授权页
  /// 会以 `redirect_uri` 不匹配拒绝；旧的 `copperlauncher://` 仍被 manifest 接住，
  /// 便于服务端切换期间平滑过渡。
  static const scheme = 'copper';
  static const legacyScheme = 'copperlauncher';

  static const schemeRedirectUri = '$scheme://oauth/callback';

  static const bool _forceSchemeRedirect = bool.fromEnvironment(
    'COPPER_OAUTH_SCHEME',
  );

  /// Android 上默认用自定义协议；其它平台保持 loopback（除非构建时强制打开）
  static bool get useSchemeRedirect =>
      _forceSchemeRedirect || Platform.isAndroid;

  /// 这个 URI 是不是登录回调（新协议与旧协议都认）
  ///
  /// 只校验 scheme + host：服务端可能少写 / 多写末尾斜杠，没必要因此丢回调
  static bool isAuthCallback(Uri uri) {
    final callbackScheme = uri.scheme.toLowerCase();
    return (callbackScheme == scheme || callbackScheme == legacyScheme) &&
        uri.host == 'oauth';
  }

  /// 运行时回调地址：主机 / path / query 必须与登记值一致，只把端口换成实际绑定的那个
  static String redirectUriFor(int port) =>
      'http://127.0.0.1:$port/oauth/callback';

  /// 申请的 OIDC 身份 scope
  ///
  /// 2026-12-21 MindDev（`https://dev.mdtbbs.cn/`）与 MindAuth 完成架构拆分后，
  /// MindAuth 只负责账号核心与标准 OAuth2/OIDC 身份授权（见 `/.well-known/openid-configuration`）。
  ///
  /// 本应用（`defaultClientId`）在 MindAuth 上仅配置了 `openid` 与 `profile`；
  /// 多传未配置的 `email` 或已废弃的业务 scope（`game_content.saves.*`、`resource.*`、
  /// `friends.*`、`presence.*`、`multiplayer.*`）都会在授权页直接报 `invalid_scope`。
  /// L1 普通身份接口与 L2 特殊权限由 MindDev 按 `client_id` 统一管理并由论坛校验。
  static const scopes = <String>[
    'openid',
    'profile',
  ];

  static String get scopeParam => scopes.join(' ');

  /// 用例收尾用：把改过的地址与 client_id 还原
  @visibleForTesting
  static void resetEndpoints() {
    _apiBaseOverride = null;
    _issuerOverride = null;
    _clientIdOverride = null;
  }
}
