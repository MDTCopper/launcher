import 'dart:convert';
import 'dart:typed_data';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/util/io/mindustry_save_file/save_file_codec.dart';
import 'package:copper_launcher/util/io/token_encryptor.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoopTask extends Task {
  _NoopTask();

  @override
  Future<void> runTask() async {}
}

void main() {
  group('WindowsFileNameValidator', () {
    test('accepts normal file names and rejects invalid cases', () {
      expect(WindowsFileNameValidator.validate('my_mod-1.0.jar'), isNull);
      expect(WindowsFileNameValidator.validate(''), isNotNull);
      expect(WindowsFileNameValidator.validate('a' * 256), isNotNull);
      expect(WindowsFileNameValidator.validate('bad:name.jar'), isNotNull);
      expect(WindowsFileNameValidator.validate('con.txt'), isNotNull);
      expect(WindowsFileNameValidator.validate('LPT9'), isNotNull);
      expect(WindowsFileNameValidator.validate(' leading.jar'), isNotNull);
      expect(WindowsFileNameValidator.validate('trailing.'), isNotNull);
    });

    test('sanitizeFileName replaces invalid chars and falls back to mod', () {
      expect(
        WindowsFileNameValidator.sanitizeFileName('owner/repo:v1*.zip'),
        'owner_repo_v1_.zip',
      );
      expect(WindowsFileNameValidator.sanitizeFileName('///'), 'mod');
      expect(WindowsFileNameValidator.sanitizeFileName('...'), 'mod');
    });

    test('tagValidate checks length, reserved names, and edges', () {
      expect(WindowsFileNameValidator.tagValidate('v146-copper'), isNull);
      expect(WindowsFileNameValidator.tagValidate(null), isNotNull);
      expect(WindowsFileNameValidator.tagValidate(''), isNotNull);
      expect(WindowsFileNameValidator.tagValidate('x' * 65), isNotNull);
      expect(WindowsFileNameValidator.tagValidate('AUX'), isNotNull);
      expect(WindowsFileNameValidator.tagValidate(' tag'), isNotNull);
      expect(WindowsFileNameValidator.tagValidate('.hidden'), isNotNull);
    });
  });

  group('SaveFileCodec boundary safety', () {
    test('throws FormatException on empty or truncated schematic bytes', () {
      expect(
        () => SaveFileCodec.decodeSchematic(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => SaveFileCodec.decodeSchematic(Uint8List.fromList([0x6D, 0x73])),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => SaveFileCodec.decodeSchematic(
          Uint8List.fromList([0x6D, 0x73, 0x63, 0x68]),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Task unique default IDs', () {
    test('rapid consecutive tasks never collide on default id', () {
      final ids = <String>{};
      for (var i = 0; i < 100; i++) {
        ids.add(_NoopTask().id);
      }
      expect(ids.length, 100);
    });
  });

  group('TokenEncryptor prefix detection', () {
    test('does not misclassify 16-byte-multiple plaintext base64 as encrypted', () {
      final plaintextBase64 = base64.encode(List<int>.filled(16, 0x41));
      expect(TokenEncryptor.isEncrypted(plaintextBase64), isFalse);
      expect(TokenEncryptor.isEncrypted('enc:v1:abc123'), isTrue);
    });
  });
}
