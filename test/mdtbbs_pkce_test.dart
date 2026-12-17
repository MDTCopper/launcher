import 'package:copper_launcher/domain/account/pkce.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PKCE', () {
    test('verifier 长度落在 43–128，且是 base64url 无填充字符集', () {
      for (var i = 0; i < 50; i++) {
        final verifier = Pkce.createVerifier();
        expect(verifier.length, greaterThanOrEqualTo(43));
        expect(verifier.length, lessThanOrEqualTo(128));
        // 不能出现 `+` `/` `=`：MindAuth 只收 base64url 形态
        expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(verifier), isTrue);
      }
    });

    test('challenge 命中 RFC 7636 的官方向量', () {
      // RFC 7636 Appendix B：这一对是独立于本实现的权威向量
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      expect(
        Pkce.challengeOf(verifier),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
    });

    test('challenge 是 BASE64URL(SHA256(verifier))，且不带填充', () {
      final verifier = Pkce.createVerifier();
      final challenge = Pkce.challengeOf(verifier);
      // SHA-256 是 32 字节，base64 无填充固定 43 个字符
      expect(challenge.length, 43);
      expect(challenge.contains('='), isFalse);
      expect(challenge, isNot(verifier));
    });

    test('每次调用的 verifier / state 都不同（不复用上一次的值）', () {
      final verifiers = {for (var i = 0; i < 20; i++) Pkce.createVerifier()};
      final states = {for (var i = 0; i < 20; i++) Pkce.createState()};
      expect(verifiers.length, 20);
      expect(states.length, 20);
    });
  });
}
