import 'dart:convert';
import 'dart:typed_data';

import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_lan_advertiser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('负载末尾是端口（v152+ 的字段）', () {
    final data = buildMindustryServerData(
      roomName: '测试房间',
      port: 6568,
      players: 2,
      maxPlayers: 8,
    );

    final view = ByteData.sublistView(data);
    expect(view.getInt16(data.length - 2, Endian.big), 6568);
  });

  test('房间名与人数写在负载开头', () {
    final data = buildMindustryServerData(
      roomName: 'Copper',
      port: 6567,
      players: 2,
      maxPlayers: 8,
    );

    final nameLength = data[0];
    expect(utf8.decode(data.sublist(1, 1 + nameLength)), 'Copper');

    var offset = 1 + nameLength;
    offset += 1 + data[offset]; // 跳过地图名
    final view = ByteData.sublistView(data);
    expect(view.getInt32(offset, Endian.big), 2);
  });
}
