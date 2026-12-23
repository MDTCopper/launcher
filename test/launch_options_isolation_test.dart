import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// 造一个只设置了「游戏默认隔离设置」的 LaunchOptions
  LaunchOptions optionsWithIsolation(Set<VersionIsolation> isolationSet) {
    return LaunchOptions.fromJson({})..versionIsolationSet.addAll(isolationSet);
  }

  test('BE 与 Copper 不可共享默认存档，无论设置是否勾选都默认隔离', () {
    final empty = LaunchOptions.fromJson({});
    expect(empty.versionIsolationSet, isEmpty);

    expect(
      empty.isIsolatedByDefault(isBe: true, launcher: LauncherType.mindustry),
      isTrue,
      reason: 'BE 预览版始终强制隔离',
    );
    expect(
      empty.isIsolatedByDefault(isBe: false, launcher: LauncherType.copper),
      isTrue,
      reason: 'Copper 加载器版本始终强制隔离',
    );
    expect(
      empty.isIsolatedByDefault(isBe: true, launcher: LauncherType.copper),
      isTrue,
      reason: 'BE + Copper 始终强制隔离',
    );
    expect(
      empty.isIsolatedByDefault(
        isBe: false,
        launcher: LauncherType.mindustry,
      ),
      isFalse,
      reason: '纯官方正式版未勾选时不默认隔离',
    );
  });

  test('勾选正式版：纯官方正式版默认隔离', () {
    final options = optionsWithIsolation({VersionIsolation.mindustry});

    expect(
      options.isIsolatedByDefault(
        isBe: false,
        launcher: LauncherType.mindustry,
      ),
      isTrue,
    );
    expect(
      options.isIsolatedByDefault(isBe: false, launcher: LauncherType.copper),
      isTrue,
    );
  });

  test('三项全勾：任意版本都隔离', () {
    final options = optionsWithIsolation(VersionIsolation.values.toSet());

    for (final isBe in [true, false]) {
      for (final launcher in LauncherType.values) {
        expect(
          options.isIsolatedByDefault(isBe: isBe, launcher: launcher),
          isTrue,
          reason: 'isBe=$isBe、launcher=$launcher 都应隔离',
        );
      }
    }
  });
}
