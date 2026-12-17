import 'package:copper_launcher/domain/launch_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LaunchRequest.fromArguments', () {
    test('空格分隔形式', () {
      final request = LaunchRequest.fromArguments([
        '--launch-version',
        '8d1f0c2e-uuid',
      ]);
      expect(request?.versionId, '8d1f0c2e-uuid');
    });

    test('等号形式', () {
      final request = LaunchRequest.fromArguments([
        '--launch-version=8d1f0c2e-uuid',
      ]);
      expect(request?.versionId, '8d1f0c2e-uuid');
    });

    test('没有请求 / 缺值返回 null', () {
      expect(LaunchRequest.fromArguments([]), isNull);
      expect(LaunchRequest.fromArguments(['--other', 'x']), isNull);
      expect(LaunchRequest.fromArguments(['--launch-version']), isNull);
      expect(LaunchRequest.fromArguments(['--launch-version=  ']), isNull);
    });

    test('忽略前后无关参数', () {
      final request = LaunchRequest.fromArguments([
        '--foo',
        'bar',
        '--launch-version',
        'id-1',
        '--bar',
      ]);
      expect(request?.versionId, 'id-1');
    });
  });

  group('metadata', () {
    test('往返', () {
      const request = LaunchRequest('id-2');
      expect(
        LaunchRequest.fromMetadata(request.toMetadata())?.versionId,
        'id-2',
      );
    });

    test('其它动作 / 空值不认', () {
      expect(LaunchRequest.fromMetadata({'action': 'show_window'}), isNull);
      expect(
        LaunchRequest.fromMetadata({
          'action': 'launch_version',
          'version_id': '',
        }),
        isNull,
      );
      expect(LaunchRequest.fromMetadata(null), isNull);
    });
  });
}
