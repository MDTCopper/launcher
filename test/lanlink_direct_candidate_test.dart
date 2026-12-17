import 'package:copper_launcher/data/net/lanlink/lanlink_models.dart';
import 'package:flutter_test/flutter_test.dart';

LanLinkDirectCandidate candidate(String addr, {int port = 6567}) =>
    LanLinkDirectCandidate(
      mode: 'manual',
      addr: addr,
      tcpPort: port,
      udpPort: port,
    );

LanLinkRoom roomWith(List<LanLinkDirectCandidate> candidates) => LanLinkRoom(
  code: 'MDT-ABCDEF',
  name: '测试房',
  displayName: '测试房',
  isPublic: false,
  ownerId: '1',
  ownerUsername: 'owner',
  ownerPhoneVerified: true,
  nodeId: 'node-1',
  nodeName: '节点',
  nodeAddr: 'relay.example.com',
  roomPort: 6567,
  directCandidates: candidates,
);

void main() {
  test('本机地址不能给客人用', () {
    for (final addr in [
      '127.0.0.1',
      '127.10.0.2',
      'localhost',
      '0.0.0.0',
      '::1',
      '::',
    ]) {
      final item = candidate(addr);
      expect(item.isValid, isTrue, reason: '$addr 本身是合法写法');
      expect(item.isLocalAddress, isTrue, reason: addr);
      expect(item.isUsableByGuest, isFalse, reason: addr);
    }
  });

  test('公网与局域网地址仍可试直连', () {
    for (final addr in ['relay.example.com', '203.0.113.7', '192.168.1.20']) {
      final item = candidate(addr);
      expect(item.isLocalAddress, isFalse, reason: addr);
      expect(item.isUsableByGuest, isTrue, reason: addr);
    }
  });

  test('端口不合法时即便地址可用也不作候选', () {
    expect(candidate('203.0.113.7', port: 0).isUsableByGuest, isFalse);
    expect(candidate('203.0.113.7', port: 70000).isUsableByGuest, isFalse);
  });

  test('房间过滤掉本机候选，保留原顺序', () {
    final room = roomWith([
      candidate('127.0.0.1'),
      candidate('203.0.113.7'),
      candidate('0.0.0.0'),
      candidate('198.51.100.9'),
    ]);

    final usable = room.usableDirectCandidates;
    expect(usable.map((item) => item.addr), ['203.0.113.7', '198.51.100.9']);
    // 原始候选保持协议原样，滤掉的只是「能不能用」这一层判断
    expect(room.directCandidates.length, 4);
  });

  test('控制面的 direct_candidates 里带 loopback 时解析不丢、选路不用', () {
    final room = LanLinkRoom.fromJson({
      'code': 'MDT-ABCDEF',
      'name': '测试房',
      'node': {
        'id': 'node-1',
        'name': '节点',
        'addr': 'relay.example.com',
        'room_port': 6567,
      },
      'direct_candidates': [
        {
          'mode': 'manual',
          'addr': '127.0.0.1',
          'tcp_port': 6567,
          'udp_port': 6567,
        },
        {
          'mode': 'upnp',
          'addr': '203.0.113.7',
          'tcp_port': 7000,
          'udp_port': 7001,
        },
      ],
    });

    expect(room.directCandidates.length, 2);
    expect(room.usableDirectCandidates.single.addr, '203.0.113.7');
    expect(room.usableDirectCandidates.single.udpPort, 7001);
  });
}
