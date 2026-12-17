import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/dialog/cloud_backup_prompt.dart';
import 'package:copper_launcher/ui/dialog/cloud_conflict_prompt.dart';
import 'package:copper_launcher/ui/dialog/cloud_restore_gap_prompt.dart';
import 'package:copper_launcher/ui/dialog/cloud_tag_conflict_dialog.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildHost({
  required Brightness brightness,
  required Size size,
  required Widget Function(BuildContext) builder,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: true),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(brightness, ThemeColor.copper),
      home: Scaffold(body: Builder(builder: builder)),
    ),
  );
}

Future<BuildContext> _pumpHost(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(1280, 720),
}) async {
  late BuildContext capturedContext;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    _buildHost(
      brightness: brightness,
      size: size,
      builder: (context) {
        capturedContext = context;
        return const SizedBox.shrink();
      },
    ),
  );
  return capturedContext;
}

CloudSyncOutcome _sampleOutcome() {
  final now = DateTime.now();
  return CloudSyncOutcome(
    status: CloudSyncStatus.conflicted,
    hasBaseline: true,
    changedFiles: const ['saves/sector-1.msav', 'settings.bin', 'maps/a.msav', 'maps/b.msav'],
    local: CloudSyncSide(
      deviceName: 'DESKTOP-MAIN',
      mapName: '零号地区',
      wave: 42,
      savedAt: now.subtract(const Duration(hours: 2)),
      fileCount: 18,
      totalBytes: 2457600,
    ),
    remote: CloudSyncSide(
      deviceName: 'PIXEL-PHONE',
      snapshotId: 'snap-1',
      revision: 7,
      mapName: '冰冻森林',
      wave: 30,
      createdAt: now.subtract(const Duration(days: 1)),
      totalBytes: 1843200,
    ),
  );
}

Mindustry _sampleVersion() => Mindustry(
      id: 'v146-id',
      tag: 'v146 正式版',
      release: 'v146',
      path: 'versions/v146',
      jarPath: 'versions/v146/Mindustry.jar',
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 1, 1),
    );

void main() {
  group('云存档弹窗 CuDialog 改造验证', () {
    testWidgets('冲突弹窗渲染左右对比卡、CuDialog 无横线/C 底条结构与全选项返回', (tester) async {
      final outcome = _sampleOutcome();
      final ctx = await _pumpHost(tester);
      final skin = cuSkinOf(ctx);

      final future = showCloudConflictPrompt(
        outcome: outcome,
        versionTag: 'v146 正式版',
        context: ctx,
      );
      await tester.pumpAndSettle();

      // 无 Divider，底部操作栏使用 sunken 色面
      expect(
        find.descendant(
          of: find.byKey(CuDialog.cardKey),
          matching: find.byType(Divider),
        ),
        findsNothing,
      );
      final barBox = tester.widget<DecoratedBox>(
        find.byKey(CuDialog.actionsBarKey),
      );
      expect((barBox.decoration as BoxDecoration).color, equals(skin.sunken));

      // 唯一 solid 主行动按钮
      final solidButtons = tester
          .widgetList<CuButton>(find.byType(CuButton))
          .where((b) => b.kind == CuButtonKind.solid);
      expect(solidButtons.length, equals(1));

      // 左右对比信息完整
      expect(find.text('本机存档'), findsOneWidget);
      expect(find.text('云端存档'), findsOneWidget);
      expect(find.text('零号地区 · 波次 42'), findsOneWidget);
      expect(find.text('冰冻森林 · 波次 30'), findsOneWidget);
      expect(find.text('DESKTOP-MAIN'), findsOneWidget);
      expect(find.text('PIXEL-PHONE'), findsOneWidget);
      expect(find.text('第 7 版'), findsOneWidget);
      expect(find.text('4 个文件变动'), findsOneWidget);
      expect(find.textContaining('覆盖前会自动留一份本机自备份'), findsOneWidget);

      await tester.tap(
        find.text('用云端').evaluate().isNotEmpty
            ? find.text('用云端')
            : find.text('用云端覆盖本机'),
      );
      await tester.pumpAndSettle();
      expect(await future, CloudConflictChoice.useCloud);

      // 测试 useLocal / skipAndLaunch / Esc -> cancel
      final fLocal = showCloudConflictPrompt(outcome: outcome, context: ctx);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('用本机').evaluate().isNotEmpty
            ? find.text('用本机')
            : find.text('用本机覆盖云端'),
      );
      await tester.pumpAndSettle();
      expect(await fLocal, CloudConflictChoice.useLocal);

      final fSkip = showCloudConflictPrompt(outcome: outcome, context: ctx);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('跳过启动').evaluate().isNotEmpty
            ? find.text('跳过启动')
            : find.text('跳过同步并启动'),
      );
      await tester.pumpAndSettle();
      expect(await fSkip, CloudConflictChoice.skipAndLaunch);

      final fEsc = showCloudConflictPrompt(outcome: outcome, context: ctx);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await fEsc, CloudConflictChoice.cancel);
    });

    testWidgets('冲突弹窗 360px 窄屏上下堆叠且桌面有 X / 移动无 X，双主题 0 溢出', (tester) async {
      final outcome = _sampleOutcome();

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final ctx = await _pumpHost(tester, size: const Size(1280, 720));
        final future = showCloudConflictPrompt(outcome: outcome, context: ctx);
        await tester.pumpAndSettle();
        expect(find.byKey(CuDialog.closeButtonKey), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(CuDialog.closeButtonKey));
        await tester.pumpAndSettle();
        expect(await future, CloudConflictChoice.cancel);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          final ctx = await _pumpHost(
            tester,
            brightness: brightness,
            size: const Size(360, 720),
          );
          final future = showCloudConflictPrompt(
            outcome: outcome,
            versionTag: '超长版本名称-测试窄屏不溢出',
            context: ctx,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(CuDialog.closeButtonKey), findsNothing);
          expect(tester.takeException(), isNull);
          // 窄屏按钮区严格单排一层（<= 44px），且只有唯一 solid 主按钮
          expect(
            tester.getSize(find.byKey(CuDialog.actionsAreaKey)).height,
            lessThanOrEqualTo(44),
          );
          final solidButtons = tester
              .widgetList<CuButton>(find.byType(CuButton))
              .where((b) => b.kind == CuButtonKind.solid);
          expect(solidButtons.length, equals(1));

          await tester.tap(
            find.descendant(
              of: find.byKey(CuDialog.actionsAreaKey),
              matching: find.byIcon(CuIcons.close),
            ),
          );
          await tester.pumpAndSettle();
          expect(await future, CloudConflictChoice.cancel);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('同步超时弹窗迁至 CuDialog 并正确返回布尔值', (tester) async {
      for (final size in [const Size(360, 720), const Size(1280, 720)]) {
        final ctx = await _pumpHost(tester, size: size);

        final f1 = showCloudSyncTimeoutPrompt(versionTag: 'v146', context: ctx);
        await tester.pumpAndSettle();
        expect(find.byKey(CuDialog.cardKey), findsOneWidget);
        expect(tester.takeException(), isNull);
        final skin = cuSkinOf(ctx);
        final barBox = tester.widget<DecoratedBox>(
          find.byKey(CuDialog.actionsBarKey),
        );
        expect((barBox.decoration as BoxDecoration).color, equals(skin.surface));
        await tester.tap(find.text('直接启动'));
        await tester.pumpAndSettle();
        expect(await f1, isTrue);

        final f2 = showCloudSyncTimeoutPrompt(context: ctx);
        await tester.pumpAndSettle();
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(await f2, isFalse);
      }
    });

    testWidgets('本机自备份弹窗迁至 CuDialog，支持空态、还原选中项与 360px/1280px 0 溢出', (tester) async {
      final backups = [
        CloudBackupFile(
          path: 'backups/b1.zip',
          name: 'cloud-backup-20261204-120000.zip',
          bytes: 512000,
          createdAt: DateTime(2026, 12, 4, 12, 0),
        ),
        const CloudBackupFile(
          path: 'backups/b2.zip',
          name: 'cloud-backup-legacy.zip',
          bytes: 102400,
        ),
      ];

      for (final size in [const Size(360, 720), const Size(1280, 720)]) {
        final ctx = await _pumpHost(tester, size: size);

        final fEmpty = showCloudBackupPrompt(
          backups: const [],
          versionTag: 'v146',
          context: ctx,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('还没有备份'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('关闭'));
        await tester.pumpAndSettle();
        expect(await fEmpty, isNull);

        final fSelect = showCloudBackupPrompt(backups: backups, context: ctx);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('还原').first);
        await tester.pumpAndSettle();
        expect(await fSelect, equals(backups.first));
      }
    });

    testWidgets('恢复缺口弹窗迁至 CuDialog，正确返回 fillMods / installGame / later 且 0 溢出', (tester) async {
      final version = _sampleVersion();
      final gap = CloudRestoreGap(
        dataPath: 'D:/Mindustry/saves/v146/data',
        missingMods: [
          CloudModEntry(
            fileName: 'scheme-size.jar',
            size: 1024,
            sha256: 'abc',
            isCopper: false,
            displayName: 'Scheme Size',
            internalName: 'scheme-size',
            source: 'jean/scheme-size',
          ),
          CloudModEntry(
            fileName: 'mystery.jar',
            size: 2048,
            sha256: 'def',
            isCopper: false,
            displayName: 'Mystery Mod',
          ),
        ],
        missingGame: const CloudGameInfo(
          tag: 'v146',
          release: 'v146',
          build: 146,
        ),
      );

      for (final size in [const Size(360, 720), const Size(1280, 720)]) {
        final ctx = await _pumpHost(tester, size: size);

        final fFill = showRestoreGapPrompt(
          gap: gap,
          version: version,
          versionTag: 'v146',
          context: ctx,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(CuDialog.actionsAreaKey)).height,
          lessThanOrEqualTo(44),
        );
        final fillFinder = find.text('补模组(1)').evaluate().isNotEmpty
            ? find.text('补模组(1)')
            : find.text('补全模组（1）');
        await tester.tap(fillFinder);
        await tester.pumpAndSettle();
        expect(await fFill, CloudRestoreGapChoice.fillMods);

        final fGame = showRestoreGapPrompt(
          gap: gap,
          version: version,
          offerModFill: false,
          context: ctx,
        );
        await tester.pumpAndSettle();
        expect(find.text('补全模组（1）'), findsNothing);
        await tester.tap(find.text('装游戏版本'));
        await tester.pumpAndSettle();
        expect(await fGame, CloudRestoreGapChoice.installGame);

        final fLater = showRestoreGapPrompt(
          gap: gap,
          version: version,
          context: ctx,
        );
        await tester.pumpAndSettle();
        final laterFinder = find.text('以后再说').evaluate().isNotEmpty
            ? find.text('以后再说')
            : (find.text('稍后').evaluate().isNotEmpty
                  ? find.text('稍后')
                  : find.descendant(
                      of: find.byKey(CuDialog.actionsAreaKey),
                      matching: find.byIcon(CuIcons.close),
                    ));
        await tester.tap(laterFinder);
        await tester.pumpAndSettle();
        expect(await fLater, CloudRestoreGapChoice.later);
      }
    });

    testWidgets('标签冲突弹窗迁至 CuDialog，正确返回三种选择且 360px/1280px 0 溢出', (tester) async {
      for (final size in [const Size(360, 720), const Size(1280, 720)]) {
        final ctx = await _pumpHost(tester, size: size);

        final fCloud = showCloudTagConflictPrompt(
          localTag: '本机超长实例名称-Mindustry-v146-Modded',
          cloudTag: '云端超长槽位标签-DESKTOP-MAIN',
          context: ctx,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CuDialog.cardKey), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(CuDialog.actionsAreaKey)).height,
          lessThanOrEqualTo(44),
        );
        await tester.tap(
          find.text('用云端').evaluate().isNotEmpty
              ? find.text('用云端')
              : find.text('使用云端标签'),
        );
        await tester.pumpAndSettle();
        expect(await fCloud, CloudTagChoice.useCloud);

        final fLocal = showCloudTagConflictPrompt(
          localTag: 'local',
          cloudTag: 'cloud',
          context: ctx,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.text('用本地').evaluate().isNotEmpty
              ? find.text('用本地')
              : find.text('使用本地标签'),
        );
        await tester.pumpAndSettle();
        expect(await fLocal, CloudTagChoice.useLocal);

        final fCancel = showCloudTagConflictPrompt(
          localTag: 'local',
          cloudTag: 'cloud',
          context: ctx,
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await fCancel, CloudTagChoice.cancel);
      }
    });
  });
}
