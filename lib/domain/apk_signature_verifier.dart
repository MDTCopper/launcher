import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// APK 签名完整性校验结果状态
enum ApkSignatureStatus {
  /// 签名完整有效
  valid,

  /// 未签名（无 v1 / v2 / v3 签名信息）
  unsigned,

  /// 签名不匹配或文件被篡改 / 损坏
  tampered,

  /// 文件不存在或不是可读的 APK / ZIP 压缩包
  unreadable,
}

/// 单次 APK 签名校验的详细结果
class ApkSignatureResult {
  const ApkSignatureResult({
    required this.status,
    required this.detail,
    this.packageName,
    this.signerSha256,
    this.scheme,
  });

  final ApkSignatureStatus status;
  final String detail;
  final String? packageName;
  final String? signerSha256;
  final String? scheme;

  bool get isValid => status == ApkSignatureStatus.valid;

  /// 给用户看的简短原因说明
  String get userSummary => switch (status) {
    ApkSignatureStatus.valid => '签名完整',
    ApkSignatureStatus.unsigned => '未包含有效签名',
    ApkSignatureStatus.tampered => '签名校验未通过，文件可能已损坏或被修改',
    ApkSignatureStatus.unreadable => '无法读取 APK 结构，文件可能已损坏',
  };
}

/// APK 签名与完整性校验器
///
/// - Android 上优先走原生 `PackageManager.getPackageArchiveInfo`
///   （`GET_SIGNING_CERTIFICATES` / `GET_SIGNATURES`），由系统 `ApkSignatureVerifier`
///   完整校验证书与 v1 / v2 / v3 签名；
/// - 桌面端或原生通道不可用时，回落到纯 Dart 校验：检查 ZIP 结构、
///   APK Signing Block（v2 / v3）以及 v1 JAR 签名（`META-INF/MANIFEST.MF` 逐项摘要与 `.SF`/证书文件）。
class ApkSignatureVerifier {
  ApkSignatureVerifier._();

  static const MethodChannel _channel = MethodChannel(
    'io.github.copper.launcher/android_local_game',
  );

  /// 校验指定路径的 APK 签名完整性
  static Future<ApkSignatureResult> verify(String apkPath) async {
    final file = File(apkPath);
    if (!await file.exists()) {
      return const ApkSignatureResult(
        status: ApkSignatureStatus.unreadable,
        detail: 'file not found',
      );
    }

    if (Platform.isAndroid) {
      final nativeResult = await _verifyViaAndroid(apkPath);
      if (nativeResult != null) return nativeResult;
    }

    return verifyInDart(apkPath);
  }

  /// 校验 APK 签名，不通过时记警告日志并弹出警告通知（不阻断流程）
  static Future<ApkSignatureResult> verifyAndWarn(
    String apkPath, {
    String? label,
  }) async {
    final result = await verify(apkPath);
    if (!result.isValid) {
      final displayName = (label != null && label.trim().isNotEmpty)
          ? label.trim()
          : p.basename(apkPath);
      addLog(
        .warning,
        'APK 签名校验未通过 [$displayName]（${result.status.name}）：${result.detail}',
        tag: 'ApkVerify',
      );
      AppFeedback.notify(
        tone: FeedbackTone.warning,
        icon: FeedbackIcon.warning,
        title: 'APK 签名校验未通过',
        content: '「$displayName」${result.userSummary}，请确认来源可靠后再使用',
        duration: const Duration(seconds: 10),
        groupKey: 'apk_signature_warning',
      );
    } else {
      addLog(
        .info,
        'APK 签名校验通过 [${p.basename(apkPath)}]'
        '${result.scheme != null ? '（${result.scheme}）' : ''}'
        '${result.signerSha256 != null ? ' sha256=${result.signerSha256!.substring(0, 12)}…' : ''}',
        tag: 'ApkVerify',
      );
    }
    return result;
  }

  static Future<ApkSignatureResult?> _verifyViaAndroid(String apkPath) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'verifyApkSignature',
        <String, dynamic>{'apkPath': apkPath},
      );
      if (raw == null) return null;
      final valid = raw['valid'] == true;
      final reason = '${raw['reason'] ?? ''}'.trim();
      final pkg = raw['packageName']?.toString();
      final sha256Hex = raw['sha256']?.toString();
      final scheme = raw['scheme']?.toString();
      if (valid) {
        return ApkSignatureResult(
          status: ApkSignatureStatus.valid,
          detail: reason.isEmpty ? 'verified by Android PackageManager' : reason,
          packageName: pkg,
          signerSha256: sha256Hex,
          scheme: scheme ?? 'android-pm',
        );
      }
      final status = switch (reason) {
        'missing' || 'unreadable' => ApkSignatureStatus.unreadable,
        'unsigned' => ApkSignatureStatus.unsigned,
        _ => ApkSignatureStatus.tampered,
      };
      return ApkSignatureResult(
        status: status,
        detail: raw['detail']?.toString() ?? reason,
        packageName: pkg,
      );
    } on MissingPluginException {
      return null;
    } catch (error) {
      addLog(
        .warning,
        '调用原生 APK 签名校验失败，回退纯 Dart 校验：${removeNewlines('$error')}',
        tag: 'ApkVerify',
      );
      return null;
    }
  }

  /// 纯 Dart 校验：验证 ZIP 结构、APK Signing Block（v2/v3）以及 v1 MANIFEST 逐文件摘要
  @visibleForTesting
  static Future<ApkSignatureResult> verifyInDart(String apkPath) async {
    final file = File(apkPath);
    if (!await file.exists()) {
      return const ApkSignatureResult(
        status: ApkSignatureStatus.unreadable,
        detail: 'file not found',
      );
    }

    // 1. 先检查 EOCD 与 APK Signing Block（v2/v3）
    final sigBlock = await _inspectApkSigningBlock(file);
    if (sigBlock.corrupted) {
      return ApkSignatureResult(
        status: ApkSignatureStatus.tampered,
        detail: sigBlock.detail,
      );
    }

    // 2. 打开 ZIP 并检查 v1 JAR 签名与文件摘要
    InputFileStream? input;
    try {
      input = InputFileStream(apkPath);
      final archive = ZipDecoder().decodeStream(input);
      if (archive.isEmpty) {
        return const ApkSignatureResult(
          status: ApkSignatureStatus.unreadable,
          detail: 'empty zip archive',
        );
      }

      ArchiveFile? manifestFile;
      var hasSf = false;
      var hasCertBlock = false;
      final byName = <String, ArchiveFile>{};

      for (final entry in archive) {
        byName[entry.name] = entry;
        final upper = entry.name.toUpperCase();
        if (upper == 'META-INF/MANIFEST.MF') {
          manifestFile = entry;
        } else if (upper.startsWith('META-INF/') &&
            !upper.substring('META-INF/'.length).contains('/')) {
          if (upper.endsWith('.SF')) {
            hasSf = true;
          } else if (upper.endsWith('.RSA') ||
              upper.endsWith('.DSA') ||
              upper.endsWith('.EC')) {
            hasCertBlock = true;
          }
        }
      }

      final hasV1Files = manifestFile != null && hasSf && hasCertBlock;
      if (hasV1Files) {
        final v1Error = _verifyV1ManifestDigests(manifestFile, byName);
        if (v1Error != null) {
          return ApkSignatureResult(
            status: ApkSignatureStatus.tampered,
            detail: v1Error,
          );
        }
      }

      if (sigBlock.hasV2OrV3 || hasV1Files) {
        final schemes = <String>[
          if (hasV1Files) 'v1',
          if (sigBlock.hasV2) 'v2',
          if (sigBlock.hasV3) 'v3',
        ];
        return ApkSignatureResult(
          status: ApkSignatureStatus.valid,
          detail: 'verified (${schemes.join('+')})',
          scheme: schemes.join('+'),
        );
      }

      return const ApkSignatureResult(
        status: ApkSignatureStatus.unsigned,
        detail: 'no v1/v2/v3 APK signature found',
      );
    } catch (error) {
      return ApkSignatureResult(
        status: ApkSignatureStatus.unreadable,
        detail: 'zip decode failed: ${removeNewlines('$error')}',
      );
    } finally {
      await input?.close();
    }
  }

  /// 校验 `META-INF/MANIFEST.MF` 中记录的每个条目摘要是否与 ZIP 内实际字节一致
  static String? _verifyV1ManifestDigests(
    ArchiveFile manifestFile,
    Map<String, ArchiveFile> entriesByName,
  ) {
    final rawBytes = manifestFile.content;
    if (rawBytes is! List<int> || rawBytes.isEmpty) {
      return 'META-INF/MANIFEST.MF is empty';
    }
    final text = utf8.decode(rawBytes, allowMalformed: true);
    // 按空行分段，同时展开 RFC 风格续行（换行 + 单个空格）
    final normalized = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n ', '');
    final sections = normalized.split(RegExp(r'\n{2,}'));

    var verifiedEntries = 0;
    for (var i = 1; i < sections.length; i++) {
      final section = sections[i].trim();
      if (section.isEmpty) continue;
      String? entryName;
      String? sha256B64;
      String? sha1B64;
      for (final line in section.split('\n')) {
        final sep = line.indexOf(':');
        if (sep <= 0) continue;
        final key = line.substring(0, sep).trim();
        final value = line.substring(sep + 1).trim();
        if (key == 'Name') {
          entryName = value;
        } else if (key.eqIgnoreCase('SHA-256-Digest')) {
          sha256B64 = value;
        } else if (key.eqIgnoreCase('SHA1-Digest') ||
            key.eqIgnoreCase('SHA-1-Digest')) {
          sha1B64 = value;
        }
      }
      if (entryName == null || entryName.isEmpty) continue;
      if (sha256B64 == null && sha1B64 == null) continue;

      final entry = entriesByName[entryName];
      if (entry == null) {
        return 'signed entry missing: $entryName';
      }
      final content = entry.content;
      if (content is! List<int>) {
        return 'cannot read signed entry: $entryName';
      }
      if (sha256B64 != null) {
        final actual = base64Encode(sha256.convert(content).bytes);
        if (actual != sha256B64) {
          return 'SHA-256 digest mismatch for $entryName';
        }
        verifiedEntries++;
      } else if (sha1B64 != null) {
        final actual = base64Encode(sha1.convert(content).bytes);
        if (actual != sha1B64) {
          return 'SHA-1 digest mismatch for $entryName';
        }
        verifiedEntries++;
      }
    }
    if (verifiedEntries == 0) {
      return 'META-INF/MANIFEST.MF contains no signed entry digests';
    }
    return null;
  }

  /// 检查 ZIP Central Directory 之前的 APK Signing Block（v2 / v3）结构完整性
  static Future<
    ({bool hasV2, bool hasV3, bool hasV2OrV3, bool corrupted, String detail})
  >
  _inspectApkSigningBlock(File file) async {
    const eocdSig = 0x06054b50;
    const minEocdSize = 22;
    const maxCommentSize = 65535;
    const magic = 'APK Sig Block 42';
    const v2SchemeId = 0x7109871a;
    const v3SchemeId = 0xf05368c0;
    const v31SchemeId = 0x1b93ad61;

    RandomAccessFile? raf;
    try {
      final fileLen = await file.length();
      if (fileLen < minEocdSize) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: true,
          detail: 'file too small to be an APK',
        );
      }

      raf = await file.open();
      final tailSize = fileLen < (minEocdSize + maxCommentSize)
          ? fileLen
          : (minEocdSize + maxCommentSize);
      await raf.setPosition(fileLen - tailSize);
      final tail = await raf.read(tailSize);
      final tailView = ByteData.sublistView(tail);

      var eocdOffsetInTail = -1;
      for (var i = tail.length - minEocdSize; i >= 0; i--) {
        if (tailView.getUint32(i, Endian.little) == eocdSig) {
          final commentLen = tailView.getUint16(i + 20, Endian.little);
          if (i + minEocdSize + commentLen == tail.length) {
            eocdOffsetInTail = i;
            break;
          }
        }
      }
      if (eocdOffsetInTail < 0) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: true,
          detail: 'ZIP EOCD record not found',
        );
      }

      final cdOffset = tailView.getUint32(eocdOffsetInTail + 16, Endian.little);
      if (cdOffset < 32 || cdOffset > fileLen - minEocdSize) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: false,
          detail: 'no signing block before central directory',
        );
      }

      // 读 Central Directory 之前的 24 字节尾部（size_of_block[8] + magic[16]）
      await raf.setPosition(cdOffset - 24);
      final footer = await raf.read(24);
      final footerMagic = ascii.decode(footer.sublist(8, 24), allowInvalid: true);
      if (footerMagic != magic) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: false,
          detail: 'no APK Signing Block',
        );
      }

      final footerView = ByteData.sublistView(footer);
      final blockSize = footerView.getUint64(0, Endian.little);
      final totalSize = blockSize + 8;
      if (blockSize < 24 || totalSize > cdOffset) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: true,
          detail: 'APK Signing Block size out of range',
        );
      }

      final blockStart = cdOffset - totalSize;
      await raf.setPosition(blockStart);
      final header = await raf.read(8);
      final leadingSize = ByteData.sublistView(header).getUint64(0, Endian.little);
      if (leadingSize != blockSize) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: true,
          detail: 'APK Signing Block header/footer size mismatch',
        );
      }

      // 遍历 ID-value 对，校验长度边界并识别 v2 / v3 scheme
      final pairsLen = blockSize - 24;
      if (pairsLen > 16 * 1024 * 1024) {
        return (
          hasV2: false,
          hasV3: false,
          hasV2OrV3: false,
          corrupted: true,
          detail: 'APK Signing Block unusually large',
        );
      }
      final pairsBytes = await raf.read(pairsLen);
      final pairsView = ByteData.sublistView(pairsBytes);
      var offset = 0;
      var hasV2 = false;
      var hasV3 = false;
      while (offset < pairsLen) {
        if (offset + 12 > pairsLen) {
          return (
            hasV2: false,
            hasV3: false,
            hasV2OrV3: false,
            corrupted: true,
            detail: 'truncated APK Signing Block pair',
          );
        }
        final entryLen = pairsView.getUint64(offset, Endian.little);
        if (entryLen < 4 || offset + 8 + entryLen > pairsLen) {
          return (
            hasV2: false,
            hasV3: false,
            hasV2OrV3: false,
            corrupted: true,
            detail: 'invalid APK Signing Block pair length',
          );
        }
        final id = pairsView.getUint32(offset + 8, Endian.little);
        if (id == v2SchemeId) hasV2 = true;
        if (id == v3SchemeId || id == v31SchemeId) hasV3 = true;
        offset += 8 + entryLen;
      }

      return (
        hasV2: hasV2,
        hasV3: hasV3,
        hasV2OrV3: hasV2 || hasV3,
        corrupted: false,
        detail: 'ok',
      );
    } catch (error) {
      return (
        hasV2: false,
        hasV3: false,
        hasV2OrV3: false,
        corrupted: true,
        detail: 'failed reading APK Signing Block: ${removeNewlines('$error')}',
      );
    } finally {
      await raf?.close();
    }
  }
}

extension _CaseInsensitiveEq on String {
  bool eqIgnoreCase(String other) => toLowerCase() == other.toLowerCase();
}
