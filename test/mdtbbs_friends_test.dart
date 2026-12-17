import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

void main() {
  late FakeMdtbbsServer server;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    await server.close();
  });

  /// 官方文档「好友在线聚合」那一节的示例响应
  Map<String, dynamic> presenceExampleData() => {
    'data': [
      {
        'user': {
          'id': 456,
          'username': 'rainfall',
          'avatar_url': 'https://bbs.example/avatar/456.png',
          'friendship_since': '2026-09-01T10:00:00.000Z',
        },
        'presence': {'status': 'online'},
        'activity': {
          'type': 'playing',
          'name': 'Mindustry',
          'details': 'Salt Flats',
          'game': {'id': 'mindustry', 'version': 'v8 Build 160.5'},
          'party': {'current': 2, 'max': 8},
          'timestamps': {'started_at': 1786000000},
          'join': {'session_id': 'ses_AbCdEf0123456789_-wxyz'},
          'client_id': 'desktop-launcher',
          'platform': 'windows',
          'client': {'client_id': 'desktop-launcher', 'name': 'Copper Launcher'},
        },
        'actions': {
          'can_join': true,
          'can_request_join': false,
          'can_invite': true,
          'invite_session_id': 'ses_Mine000000000000000000',
          'session_visible': true,
        },
      },
      {
        'user': {'id': 457, 'username': 'offline-guy'},
        'presence': {'status': 'offline', 'last_seen_at': 1786000123},
        'activity': null,
        'actions': {
          'can_join': false,
          'can_request_join': false,
          'can_invite': false,
          'session_visible': false,
        },
      },
    ],
    'pagination': {'page': 1, 'limit': 50, 'total': 73, 'totalPages': 2},
  };

  group('好友在线聚合', () {
    test('按文档示例解析：在线 / 活动 / 门禁 / 翻页', () async {
      server.reply(
        'GET',
        '/social/friends/presence',
        FakeResponse.ok(presenceExampleData()),
      );

      final page = await MdtbbsFriendsApi.friendsPresence(accessToken: 'token');

      final request = server.requestsTo('/social/friends/presence').single;
      expect(request.method, 'GET');
      expect(request.query['page'], '1');
      expect(request.query['limit'], '50');
      expect(request.header('authorization'), 'Bearer token');

      expect(page.entries, hasLength(2));
      expect(page.total, 73);
      expect(page.totalPages, 2);
      expect(page.hasMore, isTrue);
      expect(page.onlineCount, 1);

      final online = page.entries.first;
      expect(online.user.userId, 456);
      expect(online.user.username, 'rainfall');
      expect(online.user.avatarUrl, 'https://bbs.example/avatar/456.png');
      expect(online.user.friendshipSince, '2026-09-01T10:00:00.000Z');
      expect(online.isOnline, isTrue);
      expect(online.presence.status, 'online');
      expect(online.presence.lastSeenAt, isNull);

      final activity = online.activity!;
      expect(activity.type, 'playing');
      expect(activity.name, 'Mindustry');
      expect(activity.details, 'Salt Flats');
      expect(activity.gameId, 'mindustry');
      expect(activity.gameVersion, 'v8 Build 160.5');
      expect(activity.partyCurrent, 2);
      expect(activity.partyMax, 8);
      expect(activity.joinSessionId, 'ses_AbCdEf0123456789_-wxyz');
      expect(activity.clientId, 'desktop-launcher');
      expect(activity.clientName, 'Copper Launcher');

      expect(online.actions.canJoin, isTrue);
      expect(online.actions.canRequestJoin, isFalse);
      expect(online.actions.canInvite, isTrue);
      expect(online.actions.inviteSessionId, 'ses_Mine000000000000000000');
      expect(online.actions.canInviteIntoSession, isTrue);
      expect(online.joinableSessionId, 'ses_AbCdEf0123456789_-wxyz');

      final offline = page.entries.last;
      expect(offline.isOnline, isFalse);
      expect(offline.activity, isNull);
      expect(
        offline.presence.lastSeenAt,
        DateTime.fromMillisecondsSinceEpoch(1786000123 * 1000),
      );
      expect(offline.joinableSessionId, isNull);
    });

    test('缺字段一律按最保守的语义兜底，且不抛', () {
      final page = MdtbbsFriendPage.fromJson({
        'data': [
          {'user': {}, 'presence': {}, 'actions': {}},
          {'user': {'id': 9, 'username': 'x'}, 'presence': null, 'actions': null},
          'not-a-map',
        ],
      });

      expect(page.entries, hasLength(2));
      final entry = page.entries.first;
      expect(entry.user.userId, 0);
      expect(entry.user.username, '');
      // 状态不明 → 离线，别把人显示成在线
      expect(entry.presence.status, 'offline');
      expect(entry.isOnline, isFalse);
      expect(entry.actions.canJoin, isFalse);
      expect(entry.actions.canInviteIntoSession, isFalse);
      // 没给 pagination 时按「一页装下」算
      expect(page.page, 1);
      expect(page.totalPages, 1);
      expect(page.hasMore, isFalse);
      expect(page.total, 2);
    });

    test('last_seen_at 是 Unix 秒，0 与负数当成没有', () {
      expect(
        MdtbbsFriendPresence.fromJson({'last_seen_at': 1786000123}).lastSeenAt,
        DateTime.fromMillisecondsSinceEpoch(1786000123 * 1000),
      );
      expect(MdtbbsFriendPresence.fromJson({'last_seen_at': 0}).lastSeenAt,
          isNull);
      expect(MdtbbsFriendPresence.fromJson({'last_seen_at': -5}).lastSeenAt,
          isNull);
    });

    test('can_invite 为真但没有会话 ID 时不算能邀请', () {
      final actions = MdtbbsFriendActions.fromJson({
        'can_invite': true,
        'invite_session_id': '',
      });
      expect(actions.canInvite, isTrue);
      expect(actions.canInviteIntoSession, isFalse);
    });

    test('活动里的 join.session_id 与 can_join 都要齐才给可加入会话', () {
      const noJoin = MdtbbsFriendEntry(
        user: MdtbbsFriendUser(userId: 1, username: 'a'),
        presence: MdtbbsFriendPresence(status: 'online'),
        actions: MdtbbsFriendActions(canJoin: true),
        activity: MdtbbsFriendActivity(type: 'playing', name: 'Mindustry'),
      );
      expect(noJoin.joinableSessionId, isNull);
    });

    test('服务端直接把数组放在 data 里也认', () async {
      server.reply(
        'GET',
        '/social/friends/presence',
        FakeResponse.ok([
          {
            'user': {'id': 8, 'username': 'direct-array'},
            'presence': {'status': 'idle'},
            'actions': {},
          },
        ]),
      );

      final page = await MdtbbsFriendsApi.friendsPresence(accessToken: 'token');

      expect(page.entries.single.user.userId, 8);
      expect(page.entries.single.presence.status, 'idle');
      expect(page.entries.single.isOnline, isTrue);
    });
  });

  group('好友请求', () {
    test('发请求：POST /friends/requests，target_user_id 必须是数字', () async {
      server.reply('POST', '/friends/requests', FakeResponse.ok(null));

      await MdtbbsFriendsApi.sendRequest(
        accessToken: 'token',
        targetUserId: 456,
      );

      final body = server.requestsTo('/friends/requests').single.json;
      expect(body['target_user_id'], 456);
      expect(body['target_user_id'], isA<int>());
    });

    test('接受 / 拒绝走「请求 ID」而不是用户 ID', () async {
      server.reply('POST', '/friends/requests/req_1/accept', FakeResponse.ok(null));
      server.reply('POST', '/friends/requests/req_1/reject', FakeResponse.ok(null));

      await MdtbbsFriendsApi.acceptRequest(
        accessToken: 'token',
        requestId: 'req_1',
      );
      await MdtbbsFriendsApi.rejectRequest(
        accessToken: 'token',
        requestId: 'req_1',
      );

      expect(server.requestsTo('/friends/requests/req_1/accept'), hasLength(1));
      expect(server.requestsTo('/friends/requests/req_1/reject'), hasLength(1));
    });

    test('删好友：DELETE /friends/{整数用户 ID}', () async {
      server.reply('DELETE', '/friends/456', FakeResponse.ok(null));

      await MdtbbsFriendsApi.removeFriend(
        accessToken: 'token',
        userId: 456,
      );

      final request = server.requestsTo('/friends/456').single;
      expect(request.method, 'DELETE');
    });

    test('列表：data 形态，请求人取 requester', () async {
      server.reply(
        'GET',
        '/friends/requests',
        FakeResponse.ok({
          'data': [
            {
              'id': 'req_9',
              'requester': {'id': 91, 'username': 'sora', 'avatar_url': null},
              'created_at': '2026-10-13T09:00:00.000Z',
            },
          ],
          'total': 1,
          'pagination': {'page': 1, 'limit': 50, 'total': 1, 'totalPages': 1},
        }),
      );

      final page = await MdtbbsFriendsApi.requests(accessToken: 'token');

      expect(page.total, 1);
      expect(page.hasMore, isFalse);
      final request = page.requests.single;
      expect(request.requestId, 'req_9');
      expect(request.user?.userId, 91);
      expect(request.user?.username, 'sora');
      expect(request.createdAt, '2026-10-13T09:00:00.000Z');
    });

    test('列表：requests / 裸数组形态也能读出请求 ID 与人', () {
      final wrapped = MdtbbsFriendRequestPage.fromJson({
        'requests': [
          {'request_id': 'r1', 'sender': {'id': 5, 'username': 'b'}},
        ],
        'total': 3,
        'total_pages': 2,
      });
      expect(wrapped.requests.single.requestId, 'r1');
      expect(wrapped.requests.single.user?.userId, 5);
      expect(wrapped.total, 3);
      expect(wrapped.hasMore, isTrue);

      final flat = MdtbbsFriendRequestPage.fromJson({
        'data': [
          // 人摊在顶层：请求 ID 是字符串、用户 ID 是数字
          {'request_id': 'r2', 'user_id': 7, 'username': 'c'},
        ],
      });
      expect(flat.requests.single.requestId, 'r2');
      expect(flat.requests.single.user?.userId, 7);
    });

    test('顶层 id 是字符串（那是请求 ID）时不当用户 ID，也不崩', () {
      final page = MdtbbsFriendRequestPage.fromJson({
        'data': [
          {'id': 'r2', 'username': 'c'},
        ],
      });

      expect(page.requests.single.requestId, 'r2');
      expect(page.requests.single.user, isNull);
    });

    test('数字字段给成字符串也能读出来（一个字段坏掉不该毁掉整份列表）', () {
      final page = MdtbbsFriendPage.fromJson({
        'data': [
          {
            'user': {'id': '456', 'username': 'a'},
            'presence': {'status': 'online', 'last_seen_at': '1786000123'},
            'actions': {},
          },
        ],
        'pagination': {
          'page': '1',
          'limit': '50',
          'total': '73',
          'totalPages': '2',
        },
      });

      expect(page.entries.single.user.userId, 456);
      expect(page.entries.single.presence.lastSeenAt, isNotNull);
      expect(page.total, 73);
      expect(page.hasMore, isTrue);
    });

    test('认不出人时只留请求 ID，不硬猜', () {
      final request = MdtbbsFriendRequest.fromJson({'request_id': 'r3'});
      expect(request.requestId, 'r3');
      expect(request.user, isNull);
    });

    test('服务端直接把数组放在 data 里也认', () async {
      server.reply(
        'GET',
        '/friends/requests',
        FakeResponse.ok([
          {
            'request_id': 'r9',
            'requester': {'id': 3, 'username': 'e'},
          },
        ]),
      );

      final page = await MdtbbsFriendsApi.requests(accessToken: 'token');

      expect(page.requests.single.requestId, 'r9');
      expect(page.requests.single.user?.userId, 3);
    });
  });

  group('错误', () {
    test('写操作被手机号门禁拦下时，稳定错误码透传', () async {
      server.reply(
        'POST',
        '/friends/requests',
        FakeResponse.error(
          403,
          'PHONE_NOT_VERIFIED',
          message: '需要先绑定手机号',
        ),
      );

      await expectLater(
        MdtbbsFriendsApi.sendRequest(accessToken: 'token', targetUserId: 1),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.code, 'code', 'PHONE_NOT_VERIFIED'),
        ),
      );
    });

    test('好友接口不可用时同样是稳定错误码', () async {
      server.reply(
        'GET',
        '/social/friends/presence',
        FakeResponse.error(403, 'FEATURE_DISABLED', message: '功能未开启'),
      );

      await expectLater(
        MdtbbsFriendsApi.friendsPresence(accessToken: 'token'),
        throwsA(
          isA<MdtbbsException>()
              .having((error) => error.code, 'code', 'FEATURE_DISABLED'),
        ),
      );
    });
  });
}
