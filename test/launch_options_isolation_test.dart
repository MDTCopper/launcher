import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// 造一个只设置了「游戏默认隔离设置」的 LaunchOptions
  LaunchOptions optionsWithIsolation(Set<VersionIsolation> isolationSet) {
    return LaunchOptions.fromJson({})..versionIsolationSet.addAll(isolationSet);
  }

  test('勾选预览版：只隔离预览版，正式版与 Copper 不受影响', () {
    final options = optionsWithIsolation({VersionIsolation.be});

    expect(
      options.isIsolatedByDefault(isBe: true, launcher: LauncherType.mindustry),
      isTrue,
      reason: '预览版在设置里勾上了',
    );
    expect(
      options.isIsolatedByDefault(
        isBe: false,
        launcher: LauncherType.mindustry,
      ),
      isFalse,
      reason: '正式版没勾',
    );
    expect(
      options.isIsolatedByDefault(isBe: false, launcher: LauncherType.copper),
      isFalse,
      reason: 'Copper 没勾',
    );
  });

  test('勾选正式版：Copper 版本归 Copper 那一类，不跟着正式版走', () {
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
      isFalse,
      reason: 'Copper 与正式版是两个分类',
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

  test('默认（一项都没勾）不隔离，与原先写死的 false 一致', () {
    final options = LaunchOptions.fromJson({});

    expect(options.versionIsolationSet, isEmpty);
    for (final isBe in [true, false]) {
      for (final launcher in LauncherType.values) {
        expect(
          options.isIsolatedByDefault(isBe: isBe, launcher: launcher),
          isFalse,
          reason: 'isBe=$isBe、launcher=$launcher 都不隔离',
        );
      }
    }
  });
}
