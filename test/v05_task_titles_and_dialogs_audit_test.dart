import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_meta.dart';
import 'package:copper_launcher/data/net/mod/mod_release.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/bridge_runtime_task.dart';
import 'package:copper_launcher/domain/tasks/java_download_task.dart';
import 'package:copper_launcher/domain/tasks/launcher_update_task.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/domain/tasks/map_download_task.dart';
import 'package:copper_launcher/domain/tasks/mindustry_download_task.dart';
import 'package:copper_launcher/domain/tasks/mod_download_task.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/l10n/app_localizations_zh.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/shell/drawer/task_card_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all previously generic Task subclasses expose descriptive titles & icons', () {
    final bridgeInstall = BridgeRuntimeTask(target: BridgeRuntimeTarget.all);
    expect(bridgeInstall.displayTitle, '准备运行环境');
    expect(bridgeInstall.displayIcon, TaskIcon.cloudDownload);

    final bridgeReinstall = BridgeRuntimeTask(
      target: BridgeRuntimeTarget.jre,
      force: true,
    );
    expect(bridgeReinstall.displayTitle, '重装Java 运行环境');

    final javaTask = JavaDownloadTask(version: 17);
    expect(javaTask.displayTitle, '下载 Java 17');
    expect(javaTask.displayIcon, TaskIcon.cloudDownload);

    const updateTaskRelease = LauncherRelease(
      tag: 'v0.5.0',
      name: 'v0.5.0',
      body: '',
      htmlUrl: '',
      prerelease: false,
      assets: [],
    );
    final updateTask = LauncherUpdateTask(
      release: updateTaskRelease,
      asset: const LauncherAsset(
        name: 'CopperLauncher-Setup.exe',
        url: 'https://example.com/setup.exe',
      ),
    );
    expect(updateTask.displayTitle, '更新启动器 v0.5.0');
    expect(updateTask.displayIcon, TaskIcon.arrowUp);

    final loaderTask = LoaderDownloadTask(
      tag: 'v0.1.2',
      url: 'https://example.com/loader.jar',
    );
    expect(loaderTask.displayTitle, '下载加载器 v0.1.2');
    expect(loaderTask.displayIcon, TaskIcon.cloudDownload);

    final mapTask = MapDownloadTask(
      map: MindustryTopMapMeta(
        id: 1,
        name: 'Serpulo Core',
        description: '',
        latestThreadId: 1,
        previewUrl: '',
        tags: const [],
        width: 100,
        height: 100,
        mode: MindustryTopMapMode.survive,
      ),
      version: Mindustry(
        id: 'v146-id',
        tag: 'v146',
        path: '/tmp/v146',
        jarPath: '/tmp/v146/Mindustry.jar',
        launcher: LauncherType.mindustry,
        isBe: false,
        release: 'v146',
        addTime: DateTime(2026),
        isolation: true,
      ),
      savePath: '/tmp/v146/maps/test.msav',
    );
    expect(mapTask.displayTitle, '下载地图 Serpulo Core');
    expect(mapTask.displayIcon, TaskIcon.image);
    expect(mapTask.displaySubtitle, '目标版本 v146');

    final gameTask = MindustryDownloadTask(
      mindustryMeta: const MindustryRelease(
        tag: 'v146',
        name: 'v146',
        releaseDate: '2026-01-01',
        describe: '',
        isBe: false,
        assets: [],
      ),
      tag: 'v146-vanilla',
      path: '/tmp/v146',
    );
    expect(gameTask.displayTitle, '下载游戏 v146-vanilla');
    expect(gameTask.displayIcon, TaskIcon.game);

    final modMeta = ModOfficialListEntry(
      repo: 'owner/demo-mod',
      name: 'DemoMod',
      author: 'tester',
      lastUpdated: DateTime(2026),
      stars: 1,
      minGameVersion: '146',
      hasScripts: false,
      hasJava: true,
      description: '',
    );
    final modRelease = ModRelease(
      tag: 'v1.0.0',
      name: 'v1.0.0',
      releaseDate: '2026-01-01',
      describe: '',
      assets: const [],
    );

    final javaModTask = JavaModDownloadTask(
      modListMeta: modMeta,
      modMeta: modRelease,
      savePath: '/tmp/mods/demo.jar',
    );
    expect(javaModTask.displayTitle, '下载模组 DemoMod');
    expect(javaModTask.displayIcon, TaskIcon.mod);
    expect(javaModTask.displaySubtitle, 'v1.0.0');

    final sourceModTask = SourceModDownloadTask(
      modListMeta: modMeta,
      modMeta: modRelease,
      savePath: '/tmp/mods/demo.zip',
    );
    expect(sourceModTask.displayTitle, '下载源码 DemoMod');
    expect(sourceModTask.displayIcon, TaskIcon.mod);

    final l10n = AppLocalizationsZh();
    expect(resolveTaskTitle(javaModTask, l10n), '下载模组 DemoMod');
  });

  testWidgets('StandardTaskCard renders descriptive title and tinted icon badge', (
    tester,
  ) async {
    final task = JavaDownloadTask(version: 21);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light, ThemeColor.copper),
        home: Scaffold(
          body: StandardTaskCard(
            task: task,
            callbacks: TaskCardCallbacks(
              onRetry: (_) {},
              onOpenLogs: (_) {},
              onDismiss: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('下载 Java 21'), findsOneWidget);
    expect(find.text('任务'), findsNothing);
  });
}
