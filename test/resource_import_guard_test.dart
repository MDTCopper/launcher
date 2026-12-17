import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/dialog/resource_importer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  Mindustry makeVersion({required bool viaLoader}) => Mindustry(
    id: 'v160.4 Build 160',
    tag: 'v160.4 Build 160',
    release: 'v160.4',
    path: p.join('root', 'versions'),
    jarPath: p.join('root', 'mindustrys', 'mindustry.jar'),
    launcher: viaLoader ? LauncherType.copper : LauncherType.mindustry,
    launcherPath: viaLoader
        ? p.join('root', 'copper_loader', 'desktop-0.1.1.jar')
        : null,
    isBe: false,
    isolation: true,
    addTime: DateTime(2026, 9, 19),
    versionNumber: 8,
  );

  test('全都认不出来时，提示里列出文件名（只留文件名不带目录）', () {
    final message = unrecognizedMessage([
      p.join('C:', 'somewhere', 'note.txt'),
      p.join('C:', 'somewhere', 'shot.png'),
    ]);

    expect(message, contains('note.txt'));
    expect(message, contains('shot.png'));
    expect(message, isNot(contains('somewhere')));
  });

  test('文件多时只列前三个并报总数', () {
    final files = [for (var i = 0; i < 5; i++) 'file$i.txt'];

    final message = unrecognizedMessage(files);

    expect(message, contains('file0.txt'));
    expect(message, contains('file2.txt'));
    expect(message, isNot(contains('file3.txt')));
    expect(message, contains('等 5 个文件'));
  });

  test('Copper 模组导进非 Copper 版本时给警告，走加载器的不给', () {
    final plain = makeVersion(viaLoader: false);
    final copper = makeVersion(viaLoader: true);

    expect(
      copperModWarning(copperModCount: 2, version: plain),
      allOf(contains('没用 Copper 启动'), contains('2 个')),
    );
    expect(copperModWarning(copperModCount: 2, version: copper), isNull);
    expect(copperModWarning(copperModCount: 0, version: plain), isNull);
    expect(
      copperModWarning(copperModCount: 1, version: null),
      isNotNull,
      reason: '没指定版本时也不知道会不会生效，提醒一句',
    );
  });
}
