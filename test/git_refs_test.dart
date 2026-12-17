import 'package:copper_launcher/util/io/git_refs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('git ref 广告解析', () {
    //模拟 `info/refs?service=git-upload-pack` 的响应：pkt-line（4 位十六进制长度）+ 内容
    const advertisement =
        '001e# service=git-upload-pack\n'
        '0000'
        '003f8b0e0b1a9c0f4f3f4d2e1a2b3c4d5e6f7a8b refs/tags/v146\n'
        '003f8b0e0b1a9c0f4f3f4d2e1a2b3c4d5e6f7a8b refs/tags/v146^{}\n'
        '003f9c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b8 refs/tags/v159.7\n'
        '003f0000000000000000000000000000000000000000 refs/heads/master\n'
        '0000';

    test('只挑 tag，peeled 条目去重，分支不算', () {
      expect(GitRefs.parseTags(advertisement), ['v146', 'v159.7']);
    });

    test('首个 ref 行后面的能力列表（NUL 之后）不影响 tag 名', () {
      const withCapabilities =
          '003f0000000000000000000000000000000000000000 refs/tags/v146\u0000'
          'multi_ack thin-pack\n'
          '0000';

      expect(GitRefs.parseTags(withCapabilities), ['v146']);
    });

    test('不是 ref 广告时返回空列表，不炸', () {
      expect(GitRefs.parseTags('<html>404</html>'), isEmpty);
      expect(GitRefs.parseTags(''), isEmpty);
    });
  });
}
