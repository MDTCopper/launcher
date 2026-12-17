import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_relay_frames.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stream_id 按无符号 32 位编码：大于 2^31 也能往返', () {
    const id = 3803342150; // 2026-10-23 服务端实际分配的 stream
    final frame = MdtbbsRelayFrame.tcpData(id, const [1, 2, 3, 4]);
    expect(frame, isNotNull);

    final parsed = MdtbbsRelayFrame.parse(frame!);
    expect(parsed, isNotNull);
    expect(parsed!.streamId, id);
    expect(parsed.payload, [1, 2, 3, 4]);
  });

  test('stream_id 上限 0xFFFFFFFF 不变成负数', () {
    const id = 0xFFFFFFFF;
    final parsed = MdtbbsRelayFrame.parse(MdtbbsRelayFrame.tcpClose(id));
    expect(parsed, isNotNull);
    expect(parsed!.streamId, id);
  });
}
