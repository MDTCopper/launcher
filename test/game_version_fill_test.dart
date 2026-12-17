import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:flutter_test/flutter_test.dart';

/// 从一页官方 release 里挑出云包记的那个版本
void main() {
  MindustryRelease release(String tag, {String? name}) => MindustryRelease(
    tag: tag,
    name: name ?? tag,
    releaseDate: '2026-10-01T00:00:00Z',
    describe: '',
    isBe: false,
    assets: const [],
  );

  CloudGameInfo game({
    String tag = 'v8 Build 160.5',
    String release = 'v160.5',
  }) => CloudGameInfo(tag: tag, release: release, build: 1605);

  test('按发布号对上 GitHub 的 tag', () {
    final picked = pickGameRelease([
      release('v170'),
      release('v160.5'),
      release('v146'),
    ], game());

    expect(picked?.tag, 'v160.5');
  });

  test('大小写与开头的 v 不影响（160.5 / V160.5 都算）', () {
    expect(pickGameRelease([release('160.5')], game())?.tag, '160.5');
    expect(
      pickGameRelease([release('V160.5')], game(release: 'v160.5'))?.tag,
      'V160.5',
    );
  });

  test('发布号对不上时退回按启动器 tag 对', () {
    final picked = pickGameRelease([
      release('v8 Build 160.5', name: 'v8 Build 160.5'),
    ], game(release: 'v160.5.1'));

    expect(picked?.tag, 'v8 Build 160.5');
  });

  test('列表里没有 → null（调用方据此说「可能太旧，不在第一页」）', () {
    expect(pickGameRelease([release('v170'), release('v171')], game()), isNull);
  });

  test('云包没记版本号 → null', () {
    expect(
      pickGameRelease([release('v160.5')], game(tag: '', release: '')),
      isNull,
    );
  });

  test('列表里有空 tag 的条目不会误命中', () {
    expect(
      pickGameRelease([release(''), release('v160.5')], game())?.tag,
      'v160.5',
    );
  });
}
