import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/setting_bar/cu_setting_row.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapAtWidth(double width, Widget child) {
  return MaterialApp(
    theme: buildTheme(Brightness.light, ThemeColor.copper),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  for (final viewportWidth in [360.0, 480.0, 880.0]) {
    testWidgets(
      'switch rows give generous width to text and zero overflow at ${viewportWidth.toInt()}px',
      (tester) async {
        final narrow = viewportWidth < 600;
        const titleText = '启用独立版本隔离目录';
        const descText = '开启后将模组、存档与配置文件存放在当前版本独立目录中，互不干扰。';

        await tester.pumpWidget(
          _wrapAtWidth(
            viewportWidth,
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VersionSettingCard(
                      title: '版本设置',
                      enterKey: 'test-switch-$viewportWidth',
                      animate: false,
                      children: [
                        VersionSettingRow(
                          title: titleText,
                          description: descText,
                          narrow: narrow,
                          control: CuSwitch(value: true, onChanged: (_) {}),
                        ),
                        CuSettingRow(
                          title: titleText,
                          description: descText,
                          titleWide: 100,
                          control: Align(
                            alignment: Alignment.centerRight,
                            child: CuSwitch(value: false, onChanged: (_) {}),
                          ),
                        ),
                        CuListTile(
                          title: const Text(titleText),
                          subtitle: const Text(descText),
                          trailing: CuSwitch(value: true, onChanged: (_) {}),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        final titleBoxes = tester
            .widgetList<Text>(find.text(titleText))
            .map((w) => tester.getSize(find.byWidget(w)))
            .toList();
        expect(titleBoxes.length, 3);
        for (final size in titleBoxes) {
          // 标题文本区在 360px 窄屏下也应拿到充足宽度（绝不会被挤成单字竖排）
          expect(size.width, greaterThan(120));
          expect(size.height, lessThan(60));
        }

        final switchSizes = tester
            .widgetList<CuSwitch>(find.byType(CuSwitch))
            .map((w) => tester.getSize(find.byWidget(w)))
            .toList();
        expect(switchSizes.length, 3);
        for (final size in switchSizes) {
          expect(size.width, lessThanOrEqualTo(60));
        }
      },
    );
  }

  testWidgets('VersionSettingCard dividers default on and support opt-out', (
    tester,
  ) async {
    const dividerKey = ValueKey('version-setting-card-divider');

    // 默认开启分割线：3 项之间 2 条分割线
    await tester.pumpWidget(
      _wrapAtWidth(
        480,
        VersionSettingCard(
          title: '默认分割线',
          enterKey: 'div-default',
          animate: false,
          children: const [
            Text('项目 A'),
            Text('项目 B'),
            Text('项目 C'),
          ],
        ),
      ),
    );
    expect(find.byKey(dividerKey), findsNWidgets(2));

    // 强相关组关闭分割线
    await tester.pumpWidget(
      _wrapAtWidth(
        480,
        VersionSettingCard(
          title: '强相关组',
          enterKey: 'div-off',
          animate: false,
          showDividers: false,
          children: const [
            Text('项目 A'),
            Text('项目 B'),
            Text('项目 C'),
          ],
        ),
      ),
    );
    expect(find.byKey(dividerKey), findsNothing);

    // 显式指定 dividerAfter 时以 dividerAfter 为准
    await tester.pumpWidget(
      _wrapAtWidth(
        480,
        VersionSettingCard(
          title: '分组分割线',
          enterKey: 'div-after',
          animate: false,
          dividerAfter: const {0},
          children: const [
            Text('项目 A'),
            Text('项目 B'),
            Text('项目 C'),
          ],
        ),
      ),
    );
    expect(find.byKey(dividerKey), findsOneWidget);

    // 显式传入空 dividerAfter 时不画分割线（兼容旧调用）
    await tester.pumpWidget(
      _wrapAtWidth(
        480,
        VersionSettingCard(
          title: '空分组',
          enterKey: 'div-empty',
          animate: false,
          dividerAfter: const {},
          children: const [
            Text('项目 A'),
            Text('项目 B'),
            Text('项目 C'),
          ],
        ),
      ),
    );
    expect(find.byKey(dividerKey), findsNothing);
  });
}
