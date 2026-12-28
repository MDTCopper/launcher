import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/mirror_node.dart';
import 'package:copper_launcher/util/io/remote_data.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

///github 镜像节点管理
///
///仅加速 `github.com` / `api.github.com` / `raw.githubusercontent.com` 三个域名，
///用法是「镜像前缀 + 原 URL」（如 `https://ghfast.top/https://github.com/...`）
///
///节点分三类：
///- 预设：官方仓库 `remote/github_mirrors.hjson`（RemoteData 拉取，assets 兜底）
///- 爬取：从 github.akams.cn 页面 JS 里扒出来的社区节点（缓存到 remoteData）
///- 自定义：用户手动添加，存 config，与预设分开管理
///
///策略：直连失败（链路类错误）后才走镜像；网络看起来还行的站点先**并行探一次**
///直连与镜像，谁先答复走谁（赢的是镜像就短暂偏好镜像，但不算直连故障）；选镜像时
///对候选节点测速，取最快缓存
class GithubMirror {
  static final GithubMirror _instance = GithubMirror._();

  factory GithubMirror() => _instance;

  static GithubMirror get instance => _instance;

  GithubMirror._();

  static const _githubHosts = {
    'github.com',
    'api.github.com',
    'raw.githubusercontent.com',
  };

  ///镜像测速 / 爬取预检用的探测 URL（小文件，往返即可）
  static const probeUrl =
      'https://raw.githubusercontent.com/Anuken/Mindustry/master/README.md';

  ///api 域名的独立探针：部分节点只代理 raw、不代理 `api.github.com`
  ///（会回自己的健康页，如 `ok`），必须单独验一次
  static const apiProbeUrl = 'https://api.github.com/repos/Anuken/Mindustry';

  ///按目标 URL 选探针：api 用 [apiProbeUrl]，其余（raw / github.com）用 [probeUrl]
  static String probeUrlFor(String url) =>
      Uri.tryParse(url)?.host == 'api.github.com' ? apiProbeUrl : probeUrl;

  ///测速用独立 Dio（避免与 copper_io 相互依赖 / 循环）
  final Dio _probeDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );

  bool _enabled = true;

  ///预设节点（来自 remote github_mirrors.hjson）：带能力的记录
  List<MirrorNode> _presetNodes = [];

  ///从 github.akams.cn 爬取并预检通过的社区节点
  List<String> _crawledNodes = [];

  ///爬取预检得到的各节点延迟（前缀 -> ms），供设置页直接展示
  Map<String, int> crawledLatencies = {};

  ///每族的「排名表」：能测通的节点前缀，按延迟从快到慢
  ///
  ///三家能力互不相同（只代理 raw 的节点对 api 请求是坏的），所以按族各存一份、
  ///按需取用：请求属于哪一族就拿哪一族的表，节点失败时顺着表往下换
  final Map<MirrorFamily, List<String>> _rankings = {};

  ///每族排名表的产生时刻（TTL 各自一份）
  final Map<MirrorFamily, DateTime> _rankingAt = {};

  ///每族「直连刚失败过」的时刻
  ///
  ///**为什么要有这个**：`githubFirst` 对每个 URL 都要先等直连失败才回退镜像，
  ///而坏网络上的直连失败代价很大 —— 一个 3.4 KB 的文件直连可能等到超时，
  ///镜像 2 秒就下完，小文件尤其亏；
  ///所以直连一旦以链路问题失败，就在这个窗口内记住「这一族先别试直连了」
  ///
  ///窗口很短（见 [_directFailureTtl]）、只在内存里，重启即忘；直连成功或换了
  ///网络设置就立刻清掉
  final Map<MirrorFamily, DateTime> _directFailedAt = {};

  ///直连失败后多久内不再先试直连
  ///
  ///要比一次连接超时（探针 8~15 秒）长约一个量级，又不至于让网络恢复后长期走镜像；
  ///这段窗口里镜像本身也是「上一次能通」的那条路
  static const _directFailureTtl = Duration(minutes: 5);

  ///每族「直连刚被验证可用」的时刻：有了它就不必每次都并行探测
  final Map<MirrorFamily, DateTime> _directOkAt = {};

  ///每族「上次探测发现镜像更快」的时刻：只影响这一小段时间的路径选择
  final Map<MirrorFamily, DateTime> _mirrorPreferredAt = {};

  ///下载场景独立的直连吞吐可用记忆：不与普通小请求的 [_directOkAt] 混用，
  ///避免一次 HEAD / API 成功导致大文件下载跳过吞吐探测
  final Map<MirrorFamily, DateTime> _downloadDirectOkAt = {};

  ///下载场景独立的「镜像吞吐更快」记忆
  final Map<MirrorFamily, DateTime> _downloadMirrorPreferredAt = {};

  ///「镜像更快」的记忆保留多久
  ///
  ///比 [_directFailureTtl] 短：链路好坏变化快，而且这只是一个性能偏好，
  ///不是「直连坏了」的结论
  static const _mirrorPreferredTtl = Duration(minutes: 2);

  ///下载吞吐偏好的有效期：比小请求短，既省重复测速又能感知带宽变化
  static const _downloadPreferenceTtl = Duration(minutes: 3);

  ///排名表缓存有效期
  static const _rankingTtl = Duration(minutes: 10);

  ///「整族一个都没探通」的短期记忆
  ///
  ///这种失败**不进排名表**（沿用上一次的表或空表），于是下一次回退会再探两轮
  ///（优先候选 + 爬取池，并行各约 5s）—— 死链路上每个下载重试都要白等这 10s
  static const _emptyRankingTtl = Duration(seconds: 60);

  bool get enabled => _enabled;

  ///该族的排名表；不是要加速的域名 / 还没测过返回空表
  List<String> rankedFor(String url) {
    final family = mirrorFamilyOf(url);
    if (family == null) return const [];
    return List.unmodifiable(_rankings[family] ?? const <String>[]);
  }

  ///该族当前首选（排名表第一位），没测过返回 null
  String? bestMirrorFor(String url) {
    final ranked = rankedFor(url);
    return ranked.isEmpty ? null : ranked.first;
  }

  ///该族 TTL 内的完整排名表；过期 / 没测过返回空
  List<String> freshRankedFor(String url) {
    final family = mirrorFamilyOf(url);
    if (family == null || !_isRankingFresh(family)) return const [];
    return List.unmodifiable(_rankings[family] ?? const <String>[]);
  }

  bool _isRankingFresh(MirrorFamily family) {
    final at = _rankingAt[family];
    if (at == null) return false;
    return DateTime.now().difference(at) <= _rankingTtl;
  }

  ///直连这一族刚刚失败过（链路问题）：记下来，这个窗口内先走镜像
  void markDirectFailed(String url) {
    final family = mirrorFamilyOf(url);
    if (family == null) return;
    _directFailedAt[family] = DateTime.now();
    _directOkAt.remove(family);
    _downloadDirectOkAt.remove(family);
  }

  ///直连这一族刚刚通了：普通请求只记 [_directOkAt]，不污染大文件下载的吞吐判定；
  ///下载场景 [forDownload] 为 true 时同时记下下载直连有效并清除镜像偏好
  void markDirectOk(String url, {bool forDownload = false}) {
    final family = mirrorFamilyOf(url);
    if (family == null) return;
    final now = DateTime.now();
    _directOkAt[family] = now;
    _directFailedAt.remove(family);
    _mirrorPreferredAt.remove(family);
    if (forDownload) {
      _downloadDirectOkAt[family] = now;
      _downloadMirrorPreferredAt.remove(family);
    }
  }

  ///这一族要不要跳过「直连先试」：最近失败过且还在 [_directFailureTtl] 内
  bool shouldSkipDirect(String url) {
    final family = mirrorFamilyOf(url);
    if (family == null) return false;
    final at = _directFailedAt[family];
    if (at == null) return false;
    if (DateTime.now().difference(at) > _directFailureTtl) {
      _directFailedAt.remove(family);
      return false;
    }
    return true;
  }

  ///这一族的直连最近确认可用吗；下载场景走独立的吞吐记忆，不被普通小请求带偏
  bool isDirectVerified(String url, {bool forDownload = false}) {
    final family = mirrorFamilyOf(url);
    if (family == null) return false;
    final store = forDownload ? _downloadDirectOkAt : _directOkAt;
    final ttl = forDownload ? _downloadPreferenceTtl : _directFailureTtl;
    final at = store[family];
    if (at == null) return false;
    if (DateTime.now().difference(at) > ttl) {
      store.remove(family);
      return false;
    }
    return true;
  }

  ///上一轮并行探测发现镜像更快：这一族短时间内先走镜像
  ///
  ///和 [markDirectFailed] 分开记：那个意思是直连坏了，这里只表示镜像更快；
  ///[forDownload] 为 true 时仅影响下载吞吐偏好，不连累 API 小请求
  void markMirrorPreferred(String url, {bool forDownload = false}) {
    final family = mirrorFamilyOf(url);
    if (family == null) return;
    if (forDownload) {
      _downloadMirrorPreferredAt[family] = DateTime.now();
      _downloadDirectOkAt.remove(family);
      return;
    }
    _mirrorPreferredAt[family] = DateTime.now();
  }

  ///这一族要不要先走镜像：普通请求与大文件下载各自读各自的偏好窗口
  bool shouldPreferMirror(String url, {bool forDownload = false}) {
    final family = mirrorFamilyOf(url);
    if (family == null) return false;
    final store = forDownload ? _downloadMirrorPreferredAt : _mirrorPreferredAt;
    final ttl = forDownload ? _downloadPreferenceTtl : _mirrorPreferredTtl;
    final at = store[family];
    if (at == null) return false;
    if (DateTime.now().difference(at) > ttl) {
      store.remove(family);
      return false;
    }
    return true;
  }

  ///这次用 [node] 成功了：把它提到该族表头，下次优先
  void promoteMirror(String url, String node) {
    final family = mirrorFamilyOf(url);
    if (family == null) return;
    final ranked = _rankings[family];
    if (ranked == null || ranked.isEmpty || ranked.first == node) return;
    ranked.remove(node);
    ranked.insert(0, node);
  }

  ///这次 [node] 失败了（连不上 / 被拒）：挪到该族表尾，本次会话不再优先它
  void demoteMirror(String url, String node) {
    final family = mirrorFamilyOf(url);
    if (family == null) return;
    final ranked = _rankings[family];
    if (ranked == null || !ranked.contains(node)) return;
    ranked.remove(node);
    ranked.add(node);
  }

  ///这个地址是不是「镜像节点自己的地址」（前缀匹配任一节点）
  ///
  ///用来让镜像请求绕开代理：节点本来就是「绕开代理上 GitHub」用的，
  ///再被代理绕出去容易失败 / 变慢
  bool isMirrorUrl(String url) {
    for (final node in _presetNodes) {
      if (url.startsWith(node.url)) return true;
    }
    for (final node in _crawledNodes) {
      if (url.startsWith(node)) return true;
    }
    for (final node in customNodes) {
      if (url.startsWith(node)) return true;
    }
    return false;
  }

  ///预设节点（只读）
  List<String> get presetNodes => [for (final node in _presetNodes) node.url];

  ///爬取节点（只读）
  List<String> get crawledNodes => List.unmodifiable(_crawledNodes);

  ///自定义节点（config，与预设分开）
  List<String> get customNodes =>
      List.unmodifiable(config.setting.mirrorOptions.customNodes);

  ///全部节点（预设 + 爬取 + 自定义），去重
  List<String> get allNodes {
    final set = <String>{...presetNodes, ..._crawledNodes, ...customNodes};
    return set.toList();
  }

  ///应用镜像设置（由调用方注入，不读全局 config）
  void applySettings(MirrorOptions options) {
    _enabled = options.enabled;
    // 换了网络设置（开关 / 代理策略）就当链路情况变了，忘掉旧的记忆
    _directFailedAt.clear();
    _directOkAt.clear();
    _mirrorPreferredAt.clear();
    _downloadDirectOkAt.clear();
    _downloadMirrorPreferredAt.clear();
  }

  ///仅供测试：直接塞预设节点（正常走 [load] 从 remote 读）
  @visibleForTesting
  void debugSetPresetNodes(List<MirrorNode> nodes) {
    _presetNodes = nodes;
  }

  ///仅供测试：把某族的「直连刚失败过」记到指定时刻（验 TTL 用）
  @visibleForTesting
  void debugMarkDirectFailed(MirrorFamily family, DateTime at) {
    _directFailedAt[family] = at;
  }

  ///仅供测试：把某族的「直连刚验证可用」记到指定时刻（验 TTL 用）
  @visibleForTesting
  void debugMarkDirectOk(MirrorFamily family, DateTime at) {
    _directOkAt[family] = at;
  }

  ///仅供测试：把某族的「下载直连吞吐已验证」记到指定时刻
  @visibleForTesting
  void debugMarkDownloadDirectOk(MirrorFamily family, DateTime at) {
    _downloadDirectOkAt[family] = at;
  }

  ///仅供测试：把某族的「下载镜像更快」记到指定时刻
  @visibleForTesting
  void debugMarkDownloadMirrorPreferred(MirrorFamily family, DateTime at) {
    _downloadMirrorPreferredAt[family] = at;
  }

  ///仅供测试：直接塞某族的排名表（正常走 [rankFamilyFor] 测速得出）
  @visibleForTesting
  void debugSetRanking(MirrorFamily family, List<String> nodes) {
    _rankings[family] = List.of(nodes);
    _rankingAt[family] = DateTime.now();
  }

  ///仅供测试：清空单例状态，隔离用例（GithubMirror 是单例，无外部重置入口）
  @visibleForTesting
  void debugReset() {
    _presetNodes = [];
    _crawledNodes = [];
    crawledLatencies = {};
    _rankings.clear();
    _rankingAt.clear();
    _directFailedAt.clear();
    _directOkAt.clear();
    _mirrorPreferredAt.clear();
    _downloadDirectOkAt.clear();
    _downloadMirrorPreferredAt.clear();
    _enabled = true;
  }

  ///加载预设节点与爬取缓存。缓存缺失或过期（>7 天）时后台自动重爬一次
  Future<void> load() async {
    final presetContent = await RemoteData.load('github_mirrors.hjson');
    _presetNodes = parseMirrorPreset(presetContent);
    _crawledNodes = await _loadCrawledCache();

    if (_shouldRefreshCrawledCache()) {
      unawaited(refreshCrawledNodes());
    }
  }

  bool _shouldRefreshCrawledCache() {
    final file = File(_crawledCachePath);
    if (!file.existsSync()) return true;
    try {
      final time = file.statSync().modified;
      return DateTime.now().difference(time) > const Duration(days: 7);
    } catch (_) {
      return true;
    }
  }

  String get _crawledCachePath =>
      p.join(AppPaths.remoteData, 'github_mirrors_crawled.json');

  ///从 github.akams.cn 拉取社区节点并预检：能测通的留下并记延迟，
  ///不通的丢弃（避免之后反复对死节点发起请求），结果缓存到本地
  Future<List<String>> refreshCrawledNodes() async {
    final domains = await crawlFromAkams();
    final candidates = domains.map((d) => 'https://$d/').toList();
    final working = await filterWorkingNodes(candidates);
    _crawledNodes = working;
    await _saveCrawledCache(working);
    return working;
  }

  ///对候选节点统一测速一遍：能测通的留下并记录延迟，失败的一律剔除
  @visibleForTesting
  Future<List<String>> filterWorkingNodes(List<String> candidates) async {
    final results = await Future.wait(
      candidates.map((node) async {
        final ms = await measure(node, probeUrl);
        return (node: node, ms: ms);
      }),
    );

    crawledLatencies = {
      for (final result in results)
        if (result.ms != null) result.node: result.ms!,
    };
    return results
        .where((result) => result.ms != null)
        .map((result) => result.node)
        .toList();
  }

  Future<List<String>> _loadCrawledCache() async {
    try {
      final file = File(_crawledCachePath);
      if (!await file.exists()) return [];
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final domains = (data['domains'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      return domains.map((d) => 'https://$d/').toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveCrawledCache(List<String> nodes) async {
    try {
      final domains = nodes
          .map(
            (n) => n
                .replaceFirst(RegExp(r'^https?://'), '')
                .replaceFirst(RegExp(r'/$'), ''),
          )
          .toList();
      final file = File(_crawledCachePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode({'domains': domains}), flush: true);
    } catch (_) {}
  }

  ///统一节点格式为「镜像前缀」，非法返回 null
  static String? normalizeNode(String raw) => MirrorNode.normalizeUrl(raw);

  ///URL 是否为需要加速的 github 域名
  static bool isGithubUrl(String url) {
    final host = Uri.tryParse(url)?.host;
    return host != null && _githubHosts.contains(host);
  }

  ///对单个节点测速，返回耗时毫秒；不能用作镜像返回 null
  ///
  ///用 GET 而非 HEAD：要**看响应内容**——有些节点只代理 raw、不代理
  ///`api.github.com`，对它发 api 请求会回自己的健康页（如 `ok`）且状态码 200，
  ///光看状态码会把这种坏节点误判为可用
  Future<int?> measure(String nodePrefix, String probeUrl) async {
    final url = '$nodePrefix$probeUrl';
    final stopwatch = Stopwatch()..start();
    try {
      final response = await _probeDio.get<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      final code = response.statusCode;
      if (code == null || code < 200 || code >= 400) return null;
      if (!_isRealProbePayload(probeUrl, response.data)) return null;
      return stopwatch.elapsedMilliseconds;
    } catch (_) {}
    return null;
  }

  ///探针响应像不像真内容：空响应、健康页（`ok` 之类）判为坏节点；
  ///api 探针额外要求是 JSON（`{` / `[` 开头）
  static bool _isRealProbePayload(String probeUrl, String? body) {
    final text = body?.trim();
    if (text == null || text.isEmpty) return false;
    if (probeUrl.startsWith('https://api.github.com')) {
      return text.startsWith('{') || text.startsWith('[');
    }
    return true;
  }

  ///为该族重测一遍，算出「能测通的节点 + 延迟」排序表并缓存，返回该表
  ///
  ///优先测「上次首选 + 自定义 + 预设」小集合；一个都测不通才碰爬取的全量池
  ///（避免每次刷新都对几十个社区节点发请求）。整族都测不通时**沿用上一次的表**，
  ///只把时刻刷新掉，免得每个请求都重测一遍
  Future<List<String>> rankFamilyFor(
    String url, {
    bool preferRange = false,
  }) async {
    final family = mirrorFamilyOf(url);
    if (family == null) return const [];
    final probe = probeUrlFor(url);

    //刚探过且一个都没通、表里也没有旧排名：这一分钟内别再探一轮
    final lastRankedAt = _rankingAt[family];
    if (lastRankedAt != null &&
        (_rankings[family] ?? const <String>[]).isEmpty &&
        DateTime.now().difference(lastRankedAt) <= _emptyRankingTtl) {
      return const [];
    }

    // 下载优先支持 Range 的节点：哪怕稍慢，分块并发也比单流快
    final preferFirst = preferRange
        ? {
            for (final node in _presetNodes)
              if (node.range) node.url,
          }
        : const <String>{};

    var ranked = await _rankWorking(
      _priorityCandidates(
        url,
        previousBest: bestMirrorFor(url),
        preferRange: preferRange,
      ),
      probe,
      preferFirst: preferFirst,
    );
    if (ranked.isEmpty) {
      ranked = await _rankWorking(
        _crawledNodes,
        probe,
        preferFirst: preferFirst,
      );
    }

    if (ranked.isEmpty) {
      final previous = _rankings[family] ?? const <String>[];
      _rankingAt[family] = DateTime.now();
      addLog(
        .warning,
        '镜像：${family.name} 族这次没有测通的节点，沿用上一次的排名（${previous.length} 个）',
        tag: 'Mirror',
      );
      return List.unmodifiable(previous);
    }

    _rankings[family] = ranked;
    _rankingAt[family] = DateTime.now();
    addLog(
      .debug,
      '镜像：${family.name} 族排名更新（${ranked.length} 个，首选 ${ranked.first}）',
      tag: 'Mirror',
    );
    return List.unmodifiable(ranked);
  }

  ///每族请求最多探几个候选：能力与速度已知的节点排前面，不必把几十个全打一遍
  static const _maxPriorityProbe = 6;

  ///按场景挑候选：先按域名族筛（api 请求别拿只会 raw 的节点去撞），
  ///再按「要 Range 的优先、预设速度高的优先」排；自定义与上次用过的排最前
  List<String> _priorityCandidates(
    String targetUrl, {
    String? previousBest,
    required bool preferRange,
  }) {
    final family = mirrorFamilyOf(targetUrl);

    final preset =
        [
          for (final node in _presetNodes)
            if (family == null || node.serves(family)) node,
        ]..sort((a, b) {
          if (preferRange && a.range != b.range) return a.range ? -1 : 1;
          return b.speed.compareTo(a.speed);
        });

    final ordered = <String>{
      ?previousBest,
      ...customNodes,
      for (final node in preset) node.url,
    };

    return ordered.take(_maxPriorityProbe).toList();
  }

  ///并行对候选节点测速，返回**能测通的**节点前缀，按「优先档 → 延迟」排序
  ///
  ///[preferFirst] 里的节点算「优先档」：只要可达就压过其它节点（下载优先挑支持
  ///Range 的节点用），档内与档外各自按延迟比
  Future<List<String>> _rankWorking(
    List<String> nodes,
    String probeUrl, {
    Set<String> preferFirst = const {},
  }) async {
    if (nodes.isEmpty) return const [];
    final results = await Future.wait(
      nodes.map((node) async {
        final ms = await measure(node, probeUrl);
        return (node: node, ms: ms, preferred: preferFirst.contains(node));
      }),
    );
    final working =
        [
          for (final result in results)
            if (result.ms != null) result,
        ]..sort((a, b) {
          if (a.preferred != b.preferred) return a.preferred ? -1 : 1;
          return a.ms!.compareTo(b.ms!);
        });
    return [for (final result in working) result.node];
  }

  // ---- 从 github.akams.cn 爬取社区节点 ----

  ///页面根地址
  static const akamsBase = 'https://github.akams.cn';

  Future<String> _fetchText(String url) async {
    final response = await _probeDio.get<String>(
      url,
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  ///爬取 akams 页面，返回社区节点域名列表（不含 scheme）
  Future<List<String>> crawlFromAkams() async {
    try {
      final page = await _fetchText(akamsBase);
      final chunkUrls = extractChunkUrls(page);
      for (final chunkUrl in chunkUrls) {
        final js = await _fetchText('$akamsBase$chunkUrl');
        final domains = extractNodeDomains(js);
        if (domains.isNotEmpty) return domains;
      }
    } catch (_) {}
    return [];
  }

  ///从页面 HTML 提取 Next.js chunk 脚本路径
  @visibleForTesting
  static List<String> extractChunkUrls(String html) {
    final regex = RegExp(r'/_next/static/chunks/[a-zA-Z0-9._-]+\.js');
    return regex.allMatches(html).map((m) => m.group(0)!).toSet().toList();
  }

  ///从 JS 源码提取节点域名（`{label:"search|contribute",value:"<域名>"}`）
  @visibleForTesting
  static List<String> extractNodeDomains(String js) {
    final regex = RegExp(
      r'\{label:"(?:search|contribute)",value:"([a-zA-Z0-9.-]+)"\}',
    );
    return regex.allMatches(js).map((m) => m.group(1)!).toSet().toList();
  }
}
