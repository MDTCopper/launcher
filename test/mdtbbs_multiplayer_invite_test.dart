import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 邀请：收到的 / 我发出的 / 撤销与拒绝
///
/// 只测不牵动任务卡片与心跳的那几条路（`acceptInvite` 会起任务卡片与 30 秒心跳定时器，
/// 那条按老规矩留给真机验收）
void main() {
  // 服务的统一错误出口会走通知层（`addNotice` 里读 `WidgetsBinding.instance`），
  // 不起这个绑定就会抛「Binding has not yet been initialized」
  TestWidgetsFlutterBinding.ensureInitialized();
  // ⚠ 起了这个绑定之后，flutter_test 会把 HttpClient 换成「一律回 400」的假实现
  // （防用例偷偷联网）⇒ 要打本地假服务端就得把它撤掉，否则全是 HTTP 400
  HttpOverrides.global = null;

  late FakeMdtbbsServer server;
  final service = MdtbbsMultiplayerService.instance;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsMultiplayerService.tokenOverride = () async => 'token';
    service.clearInviteCooldownsForTesting();
    service.state.value = const MultiplayerState();
  });

  tearDown(() async {
    MdtbbsMultiplayerService.tokenOverride = null;
    MdtbbsConfig.resetEndpoints();
    service.stopInvitePolling();
    service.forgetSession();
    service.state.value = const MultiplayerState();
    await server.close();
  });

  MdtbbsSession sessionFixture({String id = 'ses_1'}) => MdtbbsSession(
    id: id,
    ownerUserId: '91',
    visibility: 'unlisted',
    joinPolicy: 'invite_only',
    gameId: 'mindustry',
    currentPlayers: 1,
    maxPlayers: 8,
    status: 'active',
  );

  group('收到的邀请', () {
    test('refreshInvites 把服务端那份放进状态', () async {
      server.reply(
        'GET',
        '/multiplayer/invites',
        FakeResponse.ok([
          {
            'invite_id': 'inv_1',
            'session_id': 'ses_9',
            'sender_user_id': 91,
            'target_user_id': 92,
            'status': 'pending',
            'expires_at': '2026-10-13T12:05:00.000Z',
            'session': {
              'id': 'ses_9',
              'owner_user_id': '91',
              'visibility': 'unlisted',
              'join_policy': 'invite_only',
              'game': {'id': 'mindustry', 'version': 'v8 Build 160.5'},
              'current_players': 1,
              'max_players': 8,
              'status': 'active',
            },
          },
        ]),
      );

      await service.refreshInvites();

      final invites = service.state.value.invites;
      expect(invites, hasLength(1));
      expect(invites.single.inviteId, 'inv_1');
      expect(invites.single.sessionId, 'ses_9');
      expect(invites.single.session?.activityName, isNull);
      expect(service.state.value.pendingInviteCount, 1);
      expect(service.state.value.loadingInvites, isFalse);
    });

    test('未登录时不发请求', () async {
      MdtbbsMultiplayerService.tokenOverride = () async => null;

      await service.refreshInvites();

      expect(server.requestsTo('/multiplayer/invites'), isEmpty);
    });
  });

  group('加入申请（房主）', () {
    MultiplayerState hostState() => MultiplayerState(
      session: sessionFixture(),
      self: const MdtbbsPeer(
        peerId: 'peer_owner',
        userId: '91',
        clientId: 'cid',
        role: 'owner',
        status: 'active',
      ),
    );

    test('refreshJoinRequests 读入列表与分页摘要', () async {
      service.state.value = hostState();
      server.reply(
        'GET',
        '/multiplayer/sessions/ses_1/join-requests',
        FakeResponse.ok(
          [
            {
              'id': 'jr_1',
              'created_at': '2026-10-30T12:00:00.000Z',
              'expires_at': '2026-10-30T12:05:00.000Z',
              'user': {
                'id': 92,
                'username': 'builder',
                'avatar_url': 'https://example.com/a.png',
              },
            },
          ],
          meta: {
            'pagination': {'page': 1, 'limit': 50, 'total': 1},
          },
        ),
      );

      await service.refreshJoinRequests();

      final request = service.state.value.joinRequests.single;
      expect(request.requestId, 'jr_1');
      expect(request.userId, '92');
      expect(request.displayName, 'builder');
      expect(request.avatarUrl, 'https://example.com/a.png');
      expect(service.state.value.pendingJoinRequestCount, 1);
      expect(
        server.requestsTo('/multiplayer/sessions/ses_1/join-requests').single
            .query['page'],
        '1',
      );
    });

    test('批准 / 拒绝后从列表移除', () async {
      service.state.value = hostState().copyWith(
        joinRequests: const [
          MdtbbsJoinRequest(requestId: 'jr_1'),
          MdtbbsJoinRequest(requestId: 'jr_2'),
        ],
      );
      server.reply(
        'POST',
        '/multiplayer/join-requests/jr_1/approve',
        FakeResponse.ok({'intent_id': 'intent_1'}),
      );
      server.reply(
        'POST',
        '/multiplayer/join-requests/jr_2/reject',
        FakeResponse.ok(null),
      );

      expect(await service.approveJoinRequest('jr_1'), isTrue);
      expect(service.state.value.joinRequests.single.requestId, 'jr_2');
      expect(await service.rejectJoinRequest('jr_2'), isTrue);
      expect(service.state.value.joinRequests, isEmpty);
      expect(service.state.value.busyJoinRequestId, isNull);
    });
  });

  group('发邀请', () {
    test('用整数用户 ID，成功后记进「我发出的」', () async {
      service.state.value = MultiplayerState(session: sessionFixture());
      server.reply(
        'POST',
        '/multiplayer/invites',
        FakeResponse.ok({
          'invite_id': 'inv_9',
          'session_id': 'ses_1',
          'sender_user_id': 91,
          'target_user_id': 92,
          'status': 'pending',
        }),
      );

      await service.inviteFriend(92);

      final body = server.requestsTo('/multiplayer/invites').single.json;
      expect(body['session_id'], 'ses_1');
      expect(body['target_user_id'], 92);
      expect(body['target_user_id'], isA<int>());
      expect(service.state.value.sentInvites.single.inviteId, 'inv_9');
      expect(service.state.value.inviting, isFalse);
      expect(service.state.value.lastMessageIsError, isFalse);
    });

    test('不在房间里时拦下，不发请求', () async {
      await service.inviteFriend(92);

      expect(server.requestsTo('/multiplayer/invites'), isEmpty);
      expect(service.state.value.lastMessage, contains('先创建或加入'));
    });

    test('手机号未验证时把人话摆进状态', () async {
      service.state.value = MultiplayerState(session: sessionFixture());
      server.reply(
        'POST',
        '/multiplayer/invites',
        FakeResponse.error(403, 'PHONE_NOT_VERIFIED'),
      );

      await service.inviteFriend(92);

      expect(service.state.value.lastMessageIsError, isTrue);
      expect(service.state.value.lastMessage, contains('手机号验证'));
      expect(service.state.value.inviting, isFalse);
    });
  });

  group('撤销与拒绝', () {
    test('撤销：走 revoke，并从「我发出的」里摘掉', () async {
      service.state.value = MultiplayerState(
        sentInvites: [
          const MdtbbsInvite(
            inviteId: 'inv_9',
            sessionId: 'ses_1',
            senderUserId: '91',
            targetUserId: '92',
            status: 'pending',
          ),
        ],
      );
      server.reply(
        'POST',
        '/multiplayer/invites/inv_9/revoke',
        FakeResponse.ok({'status': 'revoked'}),
      );

      await service.revokeInvite('inv_9');

      expect(server.requestsTo('/multiplayer/invites/inv_9/revoke'), hasLength(1));
      expect(service.state.value.sentInvites, isEmpty);
      expect(service.state.value.busyInviteId, isNull);
    });

    test('拒绝：走 decline，并从「收到的」里摘掉', () async {
      service.state.value = MultiplayerState(
        invites: [
          const MdtbbsInvite(
            inviteId: 'inv_3',
            sessionId: 'ses_9',
            senderUserId: '91',
            targetUserId: '92',
            status: 'pending',
          ),
        ],
      );
      server.reply(
        'POST',
        '/multiplayer/invites/inv_3/decline',
        FakeResponse.ok({'status': 'declined'}),
      );

      await service.declineInvite('inv_3');

      expect(
        server.requestsTo('/multiplayer/invites/inv_3/decline'),
        hasLength(1),
      );
      expect(service.state.value.invites, isEmpty);
    });

    test('失败时状态里的忙碌标记要收回来', () async {
      service.state.value = MultiplayerState(
        sentInvites: [
          const MdtbbsInvite(
            inviteId: 'inv_9',
            sessionId: 'ses_1',
            senderUserId: '91',
            targetUserId: '92',
            status: 'pending',
          ),
        ],
      );
      server.reply(
        'POST',
        '/multiplayer/invites/inv_9/revoke',
        FakeResponse.error(404, 'INVITE_NOT_FOUND'),
      );

      await service.revokeInvite('inv_9');

      expect(service.state.value.busyInviteId, isNull);
      expect(service.state.value.lastMessage, contains('邀请不存在'));
      // 失败的邀请还留着，用户能再试一次
      expect(service.state.value.sentInvites, hasLength(1));
    });
  });

  group('状态', () {
    test('离开房间会清掉「我发出的邀请」', () async {
      final state = MultiplayerState(
        session: sessionFixture(),
        sentInvites: [
          const MdtbbsInvite(
            inviteId: 'inv_9',
            sessionId: 'ses_1',
            senderUserId: '91',
            targetUserId: '92',
            status: 'pending',
          ),
        ],
      );
      final cleared = state.copyWith(
        clearSession: true,
        clearSentInvites: true,
      );

      expect(cleared.session, isNull);
      expect(cleared.sentInvites, isEmpty);
    });

    test('忙碌标记能显式清掉（copyWith 的 ?? 清不掉 null）', () {
      const state = MultiplayerState(busyInviteId: 'inv_9');

      expect(state.copyWith(clearBusyInvite: true).busyInviteId, isNull);
      expect(state.copyWith(busyInviteId: 'inv_2').busyInviteId, 'inv_2');
    });

    test('anyBusy 把发邀请也算进去', () {
      expect(const MultiplayerState(inviting: true).anyBusy, isTrue);
      expect(const MultiplayerState(inviting: true).workloadLabel, '正在发送邀请…');
    });
  });
}
