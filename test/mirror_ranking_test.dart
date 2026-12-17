import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/github_mirror.dart';
import 'package:copper_launcher/util/io/mirror_node.dart';
import 'package:flutter_test/flutter_test.dart';

///三族（github / raw / api）各自一份排名表、按需取用；
///以及「节点失败该不该换下一个」与「镜像地址识别（绕开代理）」
void main() {
  final mirror = GithubMirror.instance;

  const rawUrl = 'https://raw.githubusercontent.com/Anuken/Mindustry/master/x';
  const apiUrl = 'https://api.github.com/repos/Anuken/Mindustry';
  const githubUrl = 'https://github.com/Anuken/Mindustry/releases/download/x';

  setUp(() {
    mirror.debugReset();
    // customNodes 读全局 config，用例里给一份最小的
    config = AppConfig(
      version: 'test',
      versionOptions: VersionOptions(
        selectedVersionId: null,
        versionFolds: const [],
      ),
      setting: Setting.fromJson({}),
    );
  });

  group('三族排名表各自独立', () {
    test('rankedFor 只给该族的表，别的族 / 非 github 域名为空', () {
      mirror.debugSetRanking(MirrorFamily.raw, ['https://raw-a/', 'https://raw-b/']);
      mirror.debugSetRanking(MirrorFamily.api, ['https://api-a/']);

      expect(mirror.rankedFor(rawUrl), ['https://raw-a/', 'https://raw-b/']);
      expect(mirror.rankedFor(apiUrl), ['https://api-a/']);
      expect(mirror.rankedFor(githubUrl), isEmpty, reason: 'github 族还没测过');
      expect(mirror.rankedFor('https://example.com/x'), isEmpty);
    });

    test('bestMirrorFor 取表头；demote 挪到表尾、promote 提到表头', () {
      mirror.debugSetRanking(MirrorFamily.raw, [
        'https://a/',
        'https://b/',
        'https://c/',
      ]);
      mirror.debugSetRanking(MirrorFamily.api, ['https://api/']);

      expect(mirror.bestMirrorFor(rawUrl), 'https://a/');

      mirror.demoteMirror(rawUrl, 'https://a/');
      expect(mirror.rankedFor(rawUrl), ['https://b/', 'https://c/', 'https://a/']);
      expect(mirror.bestMirrorFor(rawUrl), 'https://b/', reason: '下次自动换下一个');

      mirror.promoteMirror(rawUrl, 'https://c/');
      expect(mirror.rankedFor(rawUrl), ['https://c/', 'https://b/', 'https://a/']);

      expect(
        mirror.rankedFor(apiUrl),
        ['https://api/'],
        reason: '改 raw 族不能动 api 族',
      );
    });

    test('freshRankedFor 拿得到刚测好的表', () {
      mirror.debugSetRanking(MirrorFamily.github, ['https://g/']);
      expect(mirror.freshRankedFor(githubUrl), ['https://g/']);
    });
  });

  group('节点失败判定', () {
    DioException err(DioExceptionType type, [int? status]) => DioException(
      requestOptions: RequestOptions(path: 'https://example.com/'),
      type: type,
      response: status == null
          ? null
          : Response(
              requestOptions: RequestOptions(path: 'https://example.com/'),
              statusCode: status,
            ),
    );

    test('连接类失败 / 403 / 429 / 5xx 算节点失败，该换下一个', () {
      expect(isMirrorNodeFailure(err(DioExceptionType.connectionError)), isTrue);
      expect(isMirrorNodeFailure(err(DioExceptionType.receiveTimeout)), isTrue);
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse, 403)), isTrue);
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse, 429)), isTrue);
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse, 502)), isTrue);
    });

    test('404 / 401 是上游真实答复，换节点也没用', () {
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse, 404)), isFalse);
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse, 401)), isFalse);
      expect(isMirrorNodeFailure(err(DioExceptionType.badResponse)), isFalse);
    });

    test('传输层被掐断（dio 归到 unknown）也算节点失败 —— 真机直连下载就是这么断的', () {
      expect(isTransportFailure(err(DioExceptionType.unknown)), isTrue);
      expect(isMirrorNodeFailure(err(DioExceptionType.unknown)), isTrue);
    });

    test('用户主动取消不算链路问题：别换节点重试', () {
      final cancelled = DioException(
        requestOptions: RequestOptions(path: 'https://example.com/'),
        type: DioExceptionType.cancel,
        error: 'cancelled',
      );
      expect(isTransportFailure(cancelled), isFalse);
      expect(isMirrorNodeFailure(cancelled), isFalse);
    });

    test('失败原因写日志用：优先报状态码', () {
      expect(mirrorFailureReason(err(DioExceptionType.badResponse, 403)), 'HTTP 403');
      expect(
        mirrorFailureReason(err(DioExceptionType.connectionError)),
        DioExceptionType.connectionError.name,
      );
    });
  });

  group('直连失败短期记忆（省掉「先白等一次直连」）', () {
    test('同族失败过就跳过直连；别的族不受影响', () {
      mirror.markDirectFailed(githubUrl);

      expect(mirror.shouldSkipDirect(githubUrl), isTrue);
      expect(
        mirror.shouldSkipDirect(apiUrl),
        isFalse,
        reason: '三家链路情况不同，按族记',
      );
    });

    test('窗口过期就恢复「直连优先」（TTL 5 分钟）', () {
      mirror.debugMarkDirectFailed(
        MirrorFamily.github,
        DateTime.now().subtract(const Duration(minutes: 6)),
      );

      expect(mirror.shouldSkipDirect(githubUrl), isFalse);
    });

    test('直连成功 / 换网络设置就忘掉', () {
      mirror.markDirectFailed(githubUrl);
      mirror.markDirectOk(githubUrl);
      expect(mirror.shouldSkipDirect(githubUrl), isFalse);

      mirror.markDirectFailed(githubUrl);
      mirror.applySettings(
        MirrorOptions(
          enabled: true,
          customNodes: const [],
          strategy: MirrorStrategy.githubFirst,
        ),
      );
      expect(mirror.shouldSkipDirect(githubUrl), isFalse);
    });

    test('不是 github 的域名不记（这类请求本来就不走镜像）', () {
      mirror.markDirectFailed('https://example.com/x');

      expect(mirror.shouldSkipDirect('https://example.com/x'), isFalse);
    });

    test('直连确认可用也记：窗口内不再并行探测', () {
      mirror.markDirectOk(githubUrl);

      expect(mirror.isDirectVerified(githubUrl), isTrue);
      expect(mirror.shouldSkipDirect(githubUrl), isFalse);

      mirror.debugMarkDirectOk(
        MirrorFamily.github,
        DateTime.now().subtract(const Duration(minutes: 6)),
      );
      expect(mirror.isDirectVerified(githubUrl), isFalse, reason: '过期要重新探');
    });

    test('成功与失败互斥：后一次覆盖前一次', () {
      mirror.markDirectOk(githubUrl);
      mirror.markDirectFailed(githubUrl);
      expect(mirror.isDirectVerified(githubUrl), isFalse);
      expect(mirror.shouldSkipDirect(githubUrl), isTrue);

      mirror.markDirectOk(githubUrl);
      expect(mirror.shouldSkipDirect(githubUrl), isFalse);
      expect(mirror.isDirectVerified(githubUrl), isTrue);
    });
  });

  group('并行探测：谁先答复谁赢', () {
    test('快的那条赢（不按传入顺序）', () async {
      final winner = await CopperIO.instance.raceReachable(
        ['direct', 'mirror'],
        (candidate) async {
          await Future<void>.delayed(
            Duration(milliseconds: candidate == 'mirror' ? 10 : 200),
          );
          return true;
        },
      );

      expect(winner, 'mirror');
    });

    test('快的失败、慢的成功：仍然选成功那条', () async {
      final winner = await CopperIO.instance.raceReachable(
        ['direct', 'mirror'],
        (candidate) async {
          await Future<void>.delayed(
            Duration(milliseconds: candidate == 'direct' ? 10 : 80),
          );
          return candidate != 'direct';
        },
      );

      expect(winner, 'mirror');
    });

    test('全都不通返回 null（交回顺序回退）', () async {
      final winner = await CopperIO.instance.raceReachable(
        ['direct', 'mirror'],
        (_) async => false,
      );

      expect(winner, isNull);
    });

    test('探针抛异常也当不通，不当崩', () async {
      final winner = await CopperIO.instance.raceReachable(
        ['direct', 'mirror'],
        (candidate) async {
          if (candidate == 'direct') throw StateError('探针炸了');
          return true;
        },
      );

      expect(winner, 'mirror');
    });

    test('没有候选返回 null', () async {
      expect(await CopperIO.instance.raceReachable([], (_) async => true), isNull);
    });
  });

  group('镜像地址识别（节点请求要绕开代理）', () {
    test('预设节点地址认得出，github 官方域名不算', () {
      mirror.debugSetPresetNodes([MirrorNode(url: 'https://gh.example/')]);

      expect(mirror.isMirrorUrl('https://gh.example/$rawUrl'), isTrue);
      expect(mirror.isMirrorUrl(rawUrl), isFalse);
      expect(mirror.isMirrorUrl(apiUrl), isFalse);
    });

    test('自定义节点地址也认得出', () {
      config.setting.mirrorOptions.customNodes.add('https://mine.example/');
      expect(mirror.isMirrorUrl('https://mine.example/$rawUrl'), isTrue);
      expect(mirror.isMirrorUrl('https://other.example/$rawUrl'), isFalse);
    });
  });

  group('「镜像更快」与「直连坏了」分开记', () {
    test('markMirrorPreferred 只让这一族先走镜像，不算直连故障', () {
      mirror.markMirrorPreferred(rawUrl);

      expect(mirror.shouldPreferMirror(rawUrl), isTrue);
      expect(
        mirror.shouldSkipDirect(rawUrl),
        isFalse,
        reason: '直连只是慢一点，不能当成链路坏了（否则 API 请求也会绕镜像）',
      );
      //别的族不受影响
      expect(mirror.shouldPreferMirror(apiUrl), isFalse);
    });

    test('直连确认可用会清掉「镜像更快」的偏好', () {
      mirror.markMirrorPreferred(rawUrl);
      mirror.markDirectOk(rawUrl);

      expect(
        mirror.shouldPreferMirror(rawUrl),
        isFalse,
        reason: '直连刚成功过，不必再白试镜像',
      );
      expect(mirror.shouldSkipDirect(rawUrl), isFalse);
    });

    test('换网络设置（applySettings）会忘掉偏好', () {
      mirror.markMirrorPreferred(rawUrl);
      mirror.applySettings(config.setting.mirrorOptions);
      expect(mirror.shouldPreferMirror(rawUrl), isFalse);
    });
  });
}
