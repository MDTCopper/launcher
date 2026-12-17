import 'dart:io';

import 'package:copper_launcher/util/io/mirror_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/pick_mirrors.dart';

void main() {
  group('节点模型与预设解析', () {
    test('旧格式（只写地址）：三家乐观放行，Range 未知按不支持', () {
      final nodes = parseMirrorPreset('''
update_time: 2026-09-15
mirrors:[
    https://ghproxy.monkeyray.net/
    git.yylx.win
]
''');

      expect(nodes, hasLength(2));
      expect(nodes.first.url, 'https://ghproxy.monkeyray.net/');
      expect(nodes.first.github, isTrue);
      expect(nodes.first.raw, isTrue);
      expect(nodes.first.api, isTrue);
      expect(nodes.first.range, isFalse, reason: '没测过 Range 就不能当支持');
      expect(
        nodes.last.url,
        'https://git.yylx.win/',
        reason: '缺 scheme / 结尾斜杠都补齐',
      );
    });

    test('新格式：按字段读能力与速度', () {
      final nodes = parseMirrorPreset('''
update_time: 2026-09-23
mirrors:[
    {url: "https://a.example/", github: true, raw: true, api: false, range: true, speed: 1.70}
    {url: "https://b.example/", github: false, raw: true, api: true, range: false, speed: 0.05}
]
''');

      final a = nodes[0];
      expect(a.github, isTrue);
      expect(a.raw, isTrue);
      expect(a.api, isFalse);
      expect(a.range, isTrue);
      expect(a.speed, 1.7);
      expect(a.serves(MirrorFamily.github), isTrue);
      expect(a.serves(MirrorFamily.api), isFalse);

      final b = nodes[1];
      expect(b.github, isFalse);
      expect(b.serves(MirrorFamily.github), isFalse);
      expect(b.serves(MirrorFamily.api), isTrue);
      expect(b.speed, 0.05);
    });

    test('坏内容 / 空内容返回空表，不抛', () {
      expect(parseMirrorPreset(null), isEmpty);
      expect(parseMirrorPreset('   '), isEmpty);
      expect(parseMirrorPreset('这不是 hjson {{{'), isEmpty);
      expect(parseMirrorPreset('mirrors: [ {没有url: true} ]'), isEmpty);
    });

    test('格式化后能被自己解析回来（往返一致）', () {
      const nodes = [
        MirrorNode(
          url: 'https://a.example/',
          github: true,
          raw: false,
          api: true,
          range: true,
          speed: 1.234,
        ),
        MirrorNode(url: 'https://b.example/', github: true, api: false),
      ];

      final text = formatMirrorPreset(nodes, date: DateTime(2026, 9, 23));
      expect(text, contains('update_time: 2026-09-23'));

      final parsed = parseMirrorPreset(text);
      expect(parsed, hasLength(2));
      expect(parsed[0].url, nodes[0].url);
      expect(parsed[0].github, isTrue);
      expect(parsed[0].raw, isFalse);
      expect(parsed[0].api, isTrue);
      expect(parsed[0].range, isTrue);
      expect(parsed[0].speed, closeTo(1.23, 0.001));
      expect(parsed[1].raw, isTrue, reason: '没写的字段按默认（乐观放行）');
    });

    test('仓库里那份预设能解析，且每项都有地址', () {
      final content = File('remote/github_mirrors.hjson').readAsStringSync();
      final nodes = parseMirrorPreset(content);

      expect(nodes, isNotEmpty, reason: '预设被写坏了会静默没节点可用');
      expect(nodes.every((node) => node.url.startsWith('http')), isTrue);
      expect(nodes.every((node) => node.url.endsWith('/')), isTrue);
      expect(
        nodes.any((node) => node.github),
        isTrue,
        reason: '至少要有一个能下 github 的节点',
      );
    });

    test('域名族判定', () {
      expect(mirrorFamilyOf('https://github.com/a/b'), MirrorFamily.github);
      expect(
        mirrorFamilyOf('https://raw.githubusercontent.com/a/b'),
        MirrorFamily.raw,
      );
      expect(
        mirrorFamilyOf('https://api.github.com/repos/x'),
        MirrorFamily.api,
      );
      expect(mirrorFamilyOf('https://example.com/x'), isNull);
      expect(mirrorFamilyOf('not-a-url'), isNull);
    });
  });

  group('按族择优（脚本选点策略）', () {
    NodeResult make({
      required String node,
      int? rawMs,
      bool api = false,
      bool github = false,
      bool range = false,
      double speedBps = 0,
    }) => NodeResult(node)
      ..rawMs = rawMs
      ..apiOk = api
      ..githubOk = github
      ..rangeOk = range
      ..speedBps = speedBps;

    test('只擅长一家也能进预设：三族各自保留', () {
      final nodes = pickPerFamily([
        make(
          node: 'https://fast.example/',
          rawMs: 100,
          github: true,
          speedBps: 5e6,
        ),
        make(node: 'https://api-only.example/', rawMs: 200, api: true),
        make(node: 'https://raw-only.example/', rawMs: 300),
        make(node: 'https://dead.example/'),
      ], 3);

      final urls = [for (final node in nodes) node.url];
      expect(urls, contains('https://fast.example/'));
      expect(urls, contains('https://api-only.example/'));
      expect(urls, contains('https://raw-only.example/'));
      expect(
        urls,
        isNot(contains('https://dead.example/')),
        reason: 'raw 都没通的不进预设',
      );

      final fast = nodes.firstWhere((n) => n.url == 'https://fast.example/');
      expect(fast.github, isTrue);
      expect(fast.speed, closeTo(4.77, 0.01), reason: '速度按 MB/s（1024 进制）记');
      final apiOnly = nodes.firstWhere(
        (n) => n.url == 'https://api-only.example/',
      );
      expect(apiOnly.github, isFalse);
      expect(apiOnly.api, isTrue);
    });

    test('下载测速名额：按 github.com 探针延迟升序取前 N 个', () {
      final results = [
        make(node: 'gh-slow')..githubProbeMs = 900,
        make(node: 'gh-fast')..githubProbeMs = 120,
        make(node: 'gh-mid')..githubProbeMs = 400,
        make(node: 'raw-only', rawMs: 50), // 1KB 探针没过 → 不进下载测速
        make(node: 'dead'),
      ];

      final picked = pickDownloadTests(results, 2);
      expect(
        [for (final r in picked) r.node],
        ['gh-fast', 'gh-mid'],
        reason: 'github.com 延迟低的先测',
      );

      // 名额 0 = 不限：探针通的都测，同样按延迟升序
      expect(
        [for (final r in pickDownloadTests(results, 0)) r.node],
        ['gh-fast', 'gh-mid', 'gh-slow'],
      );
    });

    test('探针没通的节点不占下载测速名额', () {
      final onlyGithub = pickDownloadTests([
        make(node: 'gh-1')..githubProbeMs = 10,
        make(node: 'gh-2')..githubProbeMs = 20,
      ], 1);
      expect(onlyGithub.single.node, 'gh-1');
    });

    test('github 组里 Range 优先于速度', () {
      final nodes = pickPerFamily([
        make(
          node: 'https://slow-range.example/',
          github: true,
          range: true,
          speedBps: 1e6,
        ),
        make(
          node: 'https://fast-norange.example/',
          github: true,
          speedBps: 9e6,
        ),
      ], 1);

      expect(nodes, hasLength(1), reason: 'keep=1 且两家都只擅长 github');
      expect(nodes.single.url, 'https://slow-range.example/');
    });
  });

  group('命令行参数解析', () {
    test('默认值：每族 5 个、并发 6、下载测速上限 30、非 dry-run、无代理与追加节点', () {
      final options = parsePickerArgs(const []);
      expect(options.keep, 5);
      expect(options.concurrency, 6);
      expect(options.maxDownloadTests, 30);
      expect(options.dryRun, isFalse);
      expect(options.proxy, isNull);
      expect(options.nodes, isEmpty);
    });

    test('--max-download-tests 生效，0 表示不限', () {
      expect(
        parsePickerArgs(const ['--max-download-tests', '10']).maxDownloadTests,
        10,
      );
      expect(
        parsePickerArgs(const ['--max-download-tests', '0']).maxDownloadTests,
        0,
        reason: '0 = 不限',
      );
      expect(
        parsePickerArgs(const ['--max-download-tests', '-5']).maxDownloadTests,
        30,
        reason: '负数不认，保持默认',
      );
    });

    test('--concurrency 生效并夹在 1~64', () {
      expect(parsePickerArgs(const ['--concurrency', '3']).concurrency, 3);
      expect(parsePickerArgs(const ['--concurrency', '0']).concurrency, 1);
      expect(parsePickerArgs(const ['--concurrency', '999']).concurrency, 64);
      expect(
        parsePickerArgs(const ['--concurrency', 'abc']).concurrency,
        6,
        reason: '解析不出来就用默认值',
      );
      expect(
        parsePickerArgs(const ['--concurrency']).concurrency,
        6,
        reason: '缺参数不能崩',
      );
    });

    test('keep / dry-run / proxy / 追加节点一起解析', () {
      final options = parsePickerArgs(const [
        '--keep',
        '12',
        '--dry-run',
        '--proxy',
        '127.0.0.1:7890',
        'ghfast.top',
        '--concurrency',
        '2',
      ]);

      expect(options.keep, 12);
      expect(options.concurrency, 2);
      expect(options.dryRun, isTrue);
      expect(options.proxy, '127.0.0.1:7890');
      expect(options.nodes, ['ghfast.top']);
    });
  });
}
