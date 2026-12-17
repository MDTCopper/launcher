import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_models.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_error_text.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 好友服务：拉取 / 加好友 / 处理请求 / 删好友，以及「一个接口失败不拖垮另一个」
void main() {
  // 服务的统一错误出口会走通知层（`addNotice` 里读 `WidgetsBinding.instance`），
  // 不起这个绑定就会抛「Binding has not yet been initialized」
  TestWidgetsFlutterBinding.ensureInitialized();
  // ⚠ 起了这个绑定之后，flutter_test 会把 HttpClient 换成「一律回 400」的假实现
  // （防用例偷偷联网）⇒ 要打本地假服务端就得把它撤掉，否则全是 HTTP 400
  HttpOverrides.global = null;

  late FakeMdtbbsServer server;
  final service = MdtbbsFriendsService.instance;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsFriendsService.tokenOverride = () async => 'token';
    service.state.value = const FriendsState();
  });

  tearDown(() async {
    MdtbbsFriendsService.tokenOverride = null;
    MdtbbsConfig.resetEndpoints();
    service.state.value = const FriendsState();
    await server.close();
  });

  Map<String, dynamic> presencePayload() => {
    'data': [
      {
        'user': {'id': 456, 'username': 'rainfall'},
        'presence': {'status': 'online'},
        'actions': {'can_invite': true, 'invite_session_id': 'ses_1'},
      },
      {
        'user': {'id': 457, 'username': 'zzz-offline'},
        'presence': {'status': 'offline'},
        'actions': {},
      },
    ],
    'pagination': {'page': 1, 'limit': 50, 'total': 2, 'totalPages': 1},
  };

  void serveFriends(Map<String, dynamic>? payload) {
    server.reply(
      'GET',
      '/social/friends/presence',
      payload == null
          ? FakeResponse.error(403, 'FEATURE_DISABLED')
          : FakeResponse.ok(payload),
    );
  }

  void serveRequests(Map<String, dynamic>? payload) {
    server.reply(
      'GET',
      '/friends/requests',
      payload == null
          ? FakeResponse.error(500, 'INTERNAL')
          : FakeResponse.ok(payload),
    );
  }

  group('拉取', () {
    test('好友与请求一起进状态', () async {
      serveFriends(presencePayload());
      serveRequests({
        'data': [
          {
            'id': 'req_1',
            'requester': {'id': 91, 'username': 'sora'},
          },
        ],
        'total': 1,
      });

      await service.load();

      final state = service.state.value;
      expect(state.friends, hasLength(2));
      expect(state.requests, hasLength(1));
      expect(state.requests.single.user?.username, 'sora');
      expect(state.loaded, isTrue);
      expect(state.loading, isFalse);
      expect(state.total, 2);
      expect(state.hasMore, isFalse);
      expect(state.onlineCount, 1);
    });

    test('已加载过就不再重复拉（除非 force）', () async {
      serveFriends(presencePayload());
      serveRequests({'data': []});

      await service.load();
      await service.load();

      expect(server.requestsTo('/social/friends/presence'), hasLength(1));

      await service.load(force: true);
      expect(server.requestsTo('/social/friends/presence'), hasLength(2));
    });

    test('好友接口挂了、请求照常显示 —— 不能让「拉失败」长得像「没有好友」', () async {
      serveFriends(null);
      serveRequests({
        'data': [
          {
            'id': 'req_1',
            'requester': {'id': 91, 'username': 'sora'},
          },
        ],
      });

      await service.load();

      final state = service.state.value;
      expect(state.friends, isEmpty);
      expect(state.requests, hasLength(1));
      expect(state.lastMessageIsError, isTrue);
      expect(state.lastMessage, contains('好友列表：'));
      expect(state.lastMessage, contains('社区暂时关闭了这项功能'));
    });

    test('未登录时一个请求都不发', () async {
      MdtbbsFriendsService.tokenOverride = () async => null;

      await service.load();

      expect(server.requestsTo('/social/friends/presence'), isEmpty);
      expect(server.requestsTo('/friends/requests'), isEmpty);
    });
  });

  group('加好友', () {
    test('发的是整数用户 ID，成功后重拉一次好友', () async {
      server.reply('POST', '/friends/requests', FakeResponse.ok(null));
      serveFriends({'data': [], 'pagination': {'totalPages': 1}});
      serveRequests({'data': []});

      await service.addFriend(91);

      final posts = server
          .requestsTo('/friends/requests')
          .where((request) => request.method == 'POST');
      expect(posts, hasLength(1));
      expect(posts.single.json['target_user_id'], 91);
      expect(posts.single.json['target_user_id'], isA<int>());
      expect(service.state.value.busyUserIds, isEmpty);
      // 反向请求可能被服务端合并成已接受关系 ⇒ 成功后会重拉
      expect(server.requestsTo('/social/friends/presence'), hasLength(1));
    });

    test('手机号未验证时把人话摆到状态里，且不重拉', () async {
      server.reply(
        'POST',
        '/friends/requests',
        FakeResponse.error(403, 'PHONE_NOT_VERIFIED'),
      );

      await service.addFriend(91);

      expect(service.state.value.lastMessageIsError, isTrue);
      expect(service.state.value.lastMessage, contains('手机号验证'));
      expect(service.state.value.busyUserIds, isEmpty);
      expect(server.requestsTo('/social/friends/presence'), isEmpty);
    });

    test('用户 ID 不合法时直接拦下', () async {
      await service.addFriend(0);

      expect(server.requestsTo('/friends/requests'), isEmpty);
      expect(service.state.value.lastMessage, contains('ID 不对'));
    });
  });

  group('好友请求', () {
    test('接受走请求 ID，并从本地列表摘掉', () async {
      server.reply(
        'POST',
        '/friends/requests/req_1/accept',
        FakeResponse.ok(null),
      );
      serveFriends({'data': [], 'pagination': {'totalPages': 1}});
      serveRequests({'data': []});
      service.state.value = const FriendsState(
        requests: [MdtbbsFriendRequest(requestId: 'req_1')],
      );

      await service.acceptRequest('req_1');

      expect(server.requestsTo('/friends/requests/req_1/accept'), hasLength(1));
      expect(service.state.value.requests, isEmpty);
      expect(service.state.value.busyRequestIds, isEmpty);
    });

    test('拒绝走请求 ID，只摘本地不乱拉好友', () async {
      server.reply(
        'POST',
        '/friends/requests/req_2/reject',
        FakeResponse.ok(null),
      );
      service.state.value = const FriendsState(
        requests: [MdtbbsFriendRequest(requestId: 'req_2')],
      );

      await service.rejectRequest('req_2');

      expect(server.requestsTo('/friends/requests/req_2/reject'), hasLength(1));
      expect(service.state.value.requests, isEmpty);
      expect(server.requestsTo('/social/friends/presence'), isEmpty);
    });

    test('请求没有 ID 时不动网络', () async {
      await service.acceptRequest('');

      expect(service.state.value.lastMessage, contains('没有 ID'));
    });
  });

  group('删好友', () {
    test('走整数用户 ID，并从状态里摘掉', () async {
      server.reply('DELETE', '/friends/45', FakeResponse.ok(null));
      service.state.value = const FriendsState(
        friends: [
          MdtbbsFriendEntry(
            user: MdtbbsFriendUser(userId: 45, username: 'x'),
            presence: MdtbbsFriendPresence(status: 'online'),
            actions: MdtbbsFriendActions(),
          ),
        ],
      );

      await service.removeFriend(45);

      expect(server.requestsTo('/friends/45').single.method, 'DELETE');
      expect(service.state.value.friends, isEmpty);
      expect(service.state.value.busyUserIds, isEmpty);
    });
  });

  group('状态辅助', () {
    test('在线优先、其次按名字排', () {
      const state = FriendsState(
        friends: [
          MdtbbsFriendEntry(
            user: MdtbbsFriendUser(userId: 1, username: 'zeta'),
            presence: MdtbbsFriendPresence(status: 'online'),
            actions: MdtbbsFriendActions(),
          ),
          MdtbbsFriendEntry(
            user: MdtbbsFriendUser(userId: 2, username: 'alpha'),
            presence: MdtbbsFriendPresence(status: 'offline'),
            actions: MdtbbsFriendActions(),
          ),
          MdtbbsFriendEntry(
            user: MdtbbsFriendUser(userId: 3, username: 'beta'),
            presence: MdtbbsFriendPresence(status: 'idle'),
            actions: MdtbbsFriendActions(),
          ),
        ],
      );

      expect(
        [for (final entry in state.sortedFriends) entry.user.username],
        ['beta', 'zeta', 'alpha'],
      );
      expect(state.onlineCount, 2);
    });

    test('好友列表里没有的人就给「用户 ID」', () {
      const state = FriendsState();
      expect(state.displayNameOf(456), '用户 456');
    });
  });

  group('错误码翻人话', () {
    test('认识的码用自己的话说', () {
      expect(
        describeMdtbbsError(const MdtbbsException(code: 'INVITE_EXPIRED')),
        contains('5 分钟'),
      );
      expect(
        describeMdtbbsError(const MdtbbsException(code: 'SESSION_FULL')),
        '房间人数已满',
      );
    });

    test('不认识的码退回服务端 message', () {
      expect(
        describeMdtbbsError(
          const MdtbbsException(code: 'WHAT_IS_THIS', message: '服务端说的'),
        ),
        '服务端说的',
      );
    });

    test('连码都没有就带原文', () {
      expect(
        describeMdtbbsError(const MdtbbsException()),
        contains('MDTBBS 请求失败'),
      );
    });

    test('不是 MdtbbsException 的原样带出', () {
      expect(describeMdtbbsError(StateError('boom')), contains('boom'));
    });
  });
}
