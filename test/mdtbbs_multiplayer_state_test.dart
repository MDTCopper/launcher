import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_state.dart';
import 'package:flutter_test/flutter_test.dart';

MdtbbsPeer peer(String id, String status) => MdtbbsPeer(
  peerId: id,
  userId: id,
  clientId: 'client-$id',
  role: id == 'owner' ? 'owner' : 'member',
  status: status,
);

MdtbbsSession session() => const MdtbbsSession(
  id: 'session-1',
  ownerUserId: '1',
  visibility: 'private',
  joinPolicy: 'public',
  gameId: 'mindustry',
  currentPlayers: 1,
  maxPlayers: 8,
  status: 'active',
);

void main() {
  test('人数只数在线成员，掉线的不算', () {
    final state = MultiplayerState(
      peers: [
        peer('owner', 'active'),
        peer('a', 'active'),
        peer('b', 'disconnected'),
        peer('c', 'joining'),
      ],
    );

    expect(state.onlinePeerCount, 2);
  });

  test('重连状态能写进状态，也能显式清掉错误', () {
    final state = const MultiplayerState().copyWith(
      reconnecting: true,
      reconnectAttempt: 2,
      proxyError: '连不上联机服务器',
    );

    expect(state.reconnecting, isTrue);
    expect(state.reconnectAttempt, 2);
    expect(state.proxyError, isNotNull);

    final cleared = state.copyWith(
      reconnecting: false,
      reconnectAttempt: 0,
      clearProxyError: true,
    );
    expect(cleared.reconnecting, isFalse);
    expect(cleared.reconnectAttempt, 0);
    expect(cleared.proxyError, isNull);
  });

  test('copyWith 不传时保留重连字段', () {
    final state = const MultiplayerState().copyWith(
      reconnecting: true,
      reconnectAttempt: 3,
    );

    final next = state.copyWith(proxyRunning: true);
    expect(next.reconnecting, isTrue);
    expect(next.reconnectAttempt, 3);
  });

  test('阶段从标志位收口', () {
    expect(const MultiplayerState().phase, MultiplayerPhase.idle);
    expect(
      const MultiplayerState().copyWith(creating: true).phase,
      MultiplayerPhase.creating,
    );
    expect(
      const MultiplayerState()
          .copyWith(session: session(), proxyRunning: true)
          .phase,
      MultiplayerPhase.ready,
    );
    expect(
      const MultiplayerState()
          .copyWith(session: session(), proxyError: '失败')
          .phase,
      MultiplayerPhase.failed,
    );
    expect(
      const MultiplayerState()
          .copyWith(session: session(), reconnecting: true)
          .phase,
      MultiplayerPhase.reconnecting,
    );
  });

  test('重试时间能写进状态并显式清掉', () {
    final at = DateTime(2026, 10, 21, 22);
    final state = const MultiplayerState().copyWith(proxyRetryAt: at);
    expect(state.proxyRetryAt, at);

    final cleared = state.copyWith(clearProxyRetryAt: true);
    expect(cleared.proxyRetryAt, isNull);
  });
}
