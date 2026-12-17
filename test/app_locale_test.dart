import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_optical_center.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  tearDown(() {
    AppLocalePolicy.debugOverrideChineseRegion = null;
    AppL10n.debugReset();
  });

  group('AppLocalePolicy.normalizeStoredCode', () {
    test('归一空串、支持语种与带地区标签，不支持值回退空串', () {
      expect(AppLocalePolicy.normalizeStoredCode(''), '');
      expect(AppLocalePolicy.normalizeStoredCode('  '), '');
      expect(AppLocalePolicy.normalizeStoredCode('zh'), 'zh');
      expect(AppLocalePolicy.normalizeStoredCode('zh_CN'), 'zh');
      expect(AppLocalePolicy.normalizeStoredCode('en-US'), 'en');
      expect(AppLocalePolicy.normalizeStoredCode('EN'), 'en');
      expect(AppLocalePolicy.normalizeStoredCode('ja'), '');
      expect(AppLocalePolicy.normalizeStoredCode('ru'), '');
    });
  });

  group('AppLocalePolicy.resolveDisplayLocale', () {
    test('显式配置优先于系统语言', () {
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: 'en',
          systemLocales: const [Locale('zh', 'CN')],
        ),
        const Locale('en'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: 'zh',
          systemLocales: const [Locale('en', 'US')],
        ),
        const Locale('zh'),
      );
    });

    test('跟随系统时按系统首选语言列表顺次匹配', () {
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('zh', 'CN')],
        ),
        const Locale('zh'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [
            Locale('fr', 'FR'),
            Locale('en', 'GB'),
            Locale('zh', 'CN'),
          ],
        ),
        const Locale('en'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [
            Locale('ja', 'JP'),
            Locale('zh', 'TW'),
            Locale('en', 'US'),
          ],
        ),
        const Locale('zh'),
      );
    });

    test('系统语言不在支持列表时按地区回落，拿不到地区则兜底中文', () {
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('ja', 'JP')],
        ),
        const Locale('en'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('de', 'DE')],
        ),
        const Locale('en'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('bo', 'CN')],
        ),
        const Locale('zh'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('ms', 'SG')],
        ),
        const Locale('zh'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [Locale('fr')],
        ),
        const Locale('zh'),
      );
      expect(
        AppLocalePolicy.resolveDisplayLocale(
          storedLocaleCode: '',
          systemLocales: const [],
        ),
        const Locale('zh'),
      );
    });
  });

  group('AppLocalePolicy.isChineseCommunityRegion', () {
    test('按系统地区码判定中文社区能力，与显示语言解耦', () {
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('en', 'CN')],
        ),
        isTrue,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'HK')],
        ),
        isTrue,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'TW')],
        ),
        isTrue,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'MO')],
        ),
        isTrue,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('en', 'US')],
        ),
        isFalse,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'US')],
        ),
        isFalse,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'SG')],
        ),
        isFalse,
      );
    });

    test('缺少地区码时退回看系统首选语言，并支持测试覆盖开关', () {
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh')],
        ),
        isTrue,
      );
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('en')],
        ),
        isFalse,
      );
      AppLocalePolicy.debugOverrideChineseRegion = false;
      expect(
        AppLocalePolicy.isChineseCommunityRegion(
          systemLocales: const [Locale('zh', 'CN')],
        ),
        isFalse,
      );
    });
  });

  group('PersonalizationOptions.localeCode', () {
    test('老配置缺字段默认为空串，新字段正常序列化往返', () {
      final legacy = PersonalizationOptions.fromJson(<String, dynamic>{});
      expect(legacy.localeCode, '');

      legacy.localeCode = 'en';
      final json = legacy.toJson();
      expect(json['localeCode'], 'en');

      final restored = PersonalizationOptions.fromJson(json);
      expect(restored.localeCode, 'en');
    });
  });

  group('resolveThemeFont', () {
    test('按平台与语言输出常见字体包主字与回落链', () {
      final winZh = resolveThemeFont(
        const Locale('zh'),
        platform: TargetPlatform.windows,
      );
      expect(winZh.fontFamily, 'Microsoft YaHei UI');
      expect(winZh.fontFamilyFallback, contains('Segoe UI'));

      final winEn = resolveThemeFont(
        const Locale('en'),
        platform: TargetPlatform.windows,
      );
      expect(winEn.fontFamily, 'Segoe UI');
      expect(
        winEn.fontFamilyFallback,
        containsAllInOrder(['Segoe UI Variable Text', 'Microsoft YaHei UI']),
      );

      final linuxZh = resolveThemeFont(
        const Locale('zh'),
        platform: TargetPlatform.linux,
      );
      expect(linuxZh.fontFamily, 'Noto Sans CJK SC');
      expect(linuxZh.fontFamilyFallback.last, 'sans-serif');

      final linuxEn = resolveThemeFont(
        const Locale('en'),
        platform: TargetPlatform.linux,
      );
      expect(linuxEn.fontFamily, 'Noto Sans');
      expect(linuxEn.fontFamilyFallback, contains('Noto Sans CJK SC'));
      expect(linuxEn.fontFamilyFallback.last, 'sans-serif');

      final androidEn = resolveThemeFont(
        const Locale('en'),
        platform: TargetPlatform.android,
      );
      expect(androidEn.fontFamily, isNull);
      expect(androidEn.fontFamilyFallback, contains('Roboto'));

      final macEn = resolveThemeFont(
        const Locale('en'),
        platform: TargetPlatform.macOS,
      );
      expect(macEn.fontFamily, isNull);
      expect(macEn.fontFamilyFallback, isEmpty);
    });
  });

  group('CuOpticalCenter per-script sampling', () {
    test('CJK 与拉丁语种分别使用各自光学采样文本', () {
      expect(CuOpticalCenter.isCjkLocale(null), isTrue);
      expect(CuOpticalCenter.isCjkLocale(const Locale('zh')), isTrue);
      expect(CuOpticalCenter.isCjkLocale(const Locale('ja')), isTrue);
      expect(CuOpticalCenter.isCjkLocale(const Locale('en')), isFalse);
      expect(
        CuOpticalCenter.sampleForLocale(const Locale('zh')),
        isNot(equals(CuOpticalCenter.sampleForLocale(const Locale('en')))),
      );
    });
  });

  group('localizedVersionFoldName', () {
    testWidgets('未改名的默认文件夹/分类随语言翻译，自定义名称保持原样', (tester) async {
      late String enFolder;
      late String enCategory;
      late String enCustom;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              enFolder = localizedVersionFoldName(context, '默认文件夹');
              enCategory = localizedVersionFoldName(context, '默认分类');
              enCustom = localizedVersionFoldName(context, '主线');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(enFolder, 'Default Folder');
      expect(enCategory, 'Default Category');
      expect(enCustom, '主线');
    });
  });

  group('Localized widgets & runtime switching', () {
    testWidgets('MaterialApp 切换中英实时更新 CuDialog 默认按钮与 AppL10n 桥接', (
      tester,
    ) async {
      final localeNotifier = ValueNotifier<Locale>(const Locale('zh'));
      addTearDown(localeNotifier.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<Locale>(
          valueListenable: localeNotifier,
          builder: (context, locale, _) {
            return MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: buildTheme(
                Brightness.dark,
                ThemeColor.copper,
                locale: locale,
              ),
              builder: (context, child) {
                final l10n = context.maybeL10n;
                if (l10n != null) AppL10n.sync(l10n);
                return child!;
              },
              home: const Scaffold(
                body: Center(
                  child: CuDialog(kind: CuDialogKind.confirm, title: 'Test'),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('取消'), findsOneWidget);
      expect(find.text('确定'), findsOneWidget);
      expect(AppL10n.current.commonClose, '关闭');
      expect(Intl.defaultLocale, 'zh');

      localeNotifier.value = const Locale('en');
      await tester.pumpAndSettle();

      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      expect(AppL10n.current.commonClose, 'Close');
      expect(Intl.defaultLocale, 'en');
    });

    testWidgets('未挂载 AppLocalizations 时 CuDialog 兜底中文默认按钮', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(
            body: Center(
              child: CuDialog(kind: CuDialogKind.content, title: 'Fallback'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('关闭'), findsOneWidget);
    });
  });
}
