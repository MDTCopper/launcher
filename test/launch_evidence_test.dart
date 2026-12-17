import 'dart:io';

import 'package:copper_launcher/domain/crash/crash_diagnoser.dart';
import 'package:copper_launcher/domain/crash/launch_evidence.dart';
import 'package:copper_launcher/domain/launch_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 启动任务退出时的证据组装与落盘：样本都取自真实日志的原样行
void main() {
  test('组装证据 → 诊断 → 记录里带 diagnosis', () {
    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 1',
        logTail: 'java.lang.OutOfMemoryError: Java heap space',
        memoryMb: 2048,
        versionTag: 'v8 Build 160.3',
        versionRelease: 'v160.3',
        dataDirPath: _tempPath('data'),
        defaultCrashesPath: _tempPath('crashes'),
      ),
    );

    expect(evidence.exitCode, 1);
    expect(evidence.memoryMb, 2048);

    final diagnosis = diagnose(evidence)!;
    expect(diagnosis.code, 'OUT_OF_MEMORY');
    expect(diagnosis.fatal, isTrue);

    final record = LaunchRecord(
      versionId: 'v1',
      tag: '主线',
      startedAt: DateTime(2026, 11, 15),
      diagnosis: diagnosis.code,
    );
    final restored = LaunchRecord.fromJson(record.toJson())!;
    expect(restored.diagnosis, 'OUT_OF_MEMORY');
  });

  test('用户取消：证据里有崩溃行也不诊断', () {
    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit -1',
        canceledByUser: true,
        logTail: 'java.lang.OutOfMemoryError: Java heap space',
        dataDirPath: _tempPath('data'),
        defaultCrashesPath: _tempPath('crashes'),
      ),
    );

    expect(evidence.canceledByUser, isTrue);
    expect(diagnose(evidence), isNull);
  });

  test('桥那条路拿不到退出码：证据里留空', () {
    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        reachedMainMenu: true,
        dataDirPath: _tempPath('data'),
        defaultCrashesPath: _tempPath('crashes'),
      ),
    );

    expect(evidence.exitCode, isNull);
    expect(diagnose(evidence), isNull);
  });

  test('stdout 尾部缓冲只留最近若干行', () {
    final tail = StdoutTailBuffer(maxLines: 3);
    for (var index = 0; index < 10; index++) {
      tail.add('line $index');
    }

    expect(tail.text, 'line 7\nline 8\nline 9');
  });

  test('stdout 尾部缓冲按字数上限丢最早的行', () {
    final tail = StdoutTailBuffer(maxLines: 100, maxChars: 10);
    tail.add('aaaaaaaaaa');
    tail.add('bb');

    expect(tail.text, 'bb');
  });
}

/// 用例里的目录只要不存在即可，读不到文件时证据按「没拿到」处理
String _tempPath(String name) =>
    p.join(Directory.systemTemp.path, 'copper_launch_evidence_$name');
