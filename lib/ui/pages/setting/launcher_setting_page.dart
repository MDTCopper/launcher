import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/shell/parts/dynamic_background.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/system_theme_color.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/desktop_renderer.dart';
import 'package:copper_launcher/util/display_rate_probe.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:copper_launcher/util/screen_orientation.dart';
import 'package:copper_launcher/ui/components/file_drag_out_detector.dart';
import 'package:copper_launcher/util/file_drag_out.dart';
import 'package:copper_launcher/util/log_share.dart';
import 'package:copper_launcher/util/share_out.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 启动器设置页
///
/// 版面按「多分组设置页」：启动器行为、快捷方式启动、主题、更新、日志、显示（Android）
/// 各一张卡；日志这类聚合快捷操作统一用标准按钮网格
class LauncherSettingPage extends StatefulWidget {
  const LauncherSettingPage({super.key});

  @override
  State<StatefulWidget> createState() => _LauncherSettingPageState();
}

class _LauncherSettingPageState extends State<LauncherSettingPage> {
  /// 分项内切换代号：本页没有段内切换，恒为 0；显式传给卡片，
  /// 让「换段重播、窗口换档不重播」的语义与模板一致
  final int _enterEpoch = 0;

  /// 系统支持的显示模式（第一项是「自动」）；null = 还没取到
  List<DisplayMode>? _displayModes;
  DisplayMode? _preferredDisplayMode;

  late LauncherChannel _selectedChannel = LauncherUpdate.selectedUpdateChannel;
  late LauncherAutoUpdateMode _autoUpdateMode = LauncherUpdate.autoUpdateMode;
  late DateTime? _snoozeUntil = LauncherUpdate.snoozeUntil;

  PersonalizationOptions get personalizationOptions =>
      config.setting.personalizationOptions;

  ThemeMode get themeMode => personalizationOptions.themeMode;
  ThemeColor get themeColor => personalizationOptions.themeColor;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) unawaited(_loadDisplayModes());
  }

  Future<void> _loadDisplayModes() async {
    try {
      final modes = await FlutterDisplayMode.supported;
      final preferred = await FlutterDisplayMode.preferred;
      if (!mounted) return;
      setState(() {
        _displayModes = modes;
        _preferredDisplayMode = preferred;
      });
    } on Object {
      // 插件通道不可用（模拟器 / 老系统）：列表留空，只显示「自动」
    }
  }

  /// 切换屏幕帧率：交给 flutter_displaymode（和 Kazumi 同一条路），结果记进运行日志
  Future<void> _applyDisplayMode(DisplayMode mode) async {
    try {
      await FlutterDisplayMode.setPreferredMode(mode);
    } on Object {
      return;
    }
    if (!mounted) return;
    setState(() => _preferredDisplayMode = mode);
    personalizationOptions.displayModeKey = mode.toString();
    config.save();
    await DisplayRateProbe.reportModeChange();
  }

  /// 保存并立即应用启动器行为：托盘常驻与关窗拦截会跟着变
  void _saveLauncherBehavior(void Function() update) {
    setState(update);
    config.save();
    LauncherTray.instance.applyMode();
  }

  void _selectChannel(LauncherChannel channel) {
    if (_selectedChannel == channel) return;
    LauncherUpdate.setSelectedUpdateChannel(channel);
    setState(() => _selectedChannel = channel);
  }

  void _selectAutoUpdateMode(LauncherAutoUpdateMode mode) {
    final wasSnoozed = LauncherUpdate.isSnoozed;
    if (_autoUpdateMode == mode && !wasSnoozed) return;
    if (mode != LauncherAutoUpdateMode.off && wasSnoozed) {
      LauncherUpdate.clearSnooze();
    }
    LauncherUpdate.setAutoUpdateMode(mode);
    setState(() {
      _autoUpdateMode = mode;
      _snoozeUntil = LauncherUpdate.snoozeUntil;
    });
  }

  void _resumeAutoUpdate() {
    LauncherUpdate.clearSnooze();
    setState(() => _snoozeUntil = null);
  }

  static String _formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _channelDescription(
    AppLocalizations l10n,
    LauncherChannel channel,
  ) => switch (channel) {
    LauncherChannel.release => l10n.aboutUpdateChannelReleaseDesc,
    LauncherChannel.beta => l10n.aboutUpdateChannelBetaDesc,
    LauncherChannel.alpha => l10n.aboutUpdateChannelAlphaDesc,
  };

  static String _autoUpdateDesc(
    AppLocalizations l10n,
    LauncherAutoUpdateMode mode,
  ) => switch (mode) {
    LauncherAutoUpdateMode.every => l10n.aboutAutoUpdateModeEveryDesc,
    LauncherAutoUpdateMode.major => l10n.aboutAutoUpdateModeMajorDesc,
    LauncherAutoUpdateMode.critical => l10n.aboutAutoUpdateModeCriticalDesc,
    LauncherAutoUpdateMode.off => l10n.aboutAutoUpdateModeOffDesc,
  };

  // ── 数据处理 ──

  /// 最近一份启动器日志，按修改时间取最新
  File? _latestLogFile() {
    final logDir = Directory(AppPaths.logs);
    if (!logDir.existsSync()) return null;

    final logFiles = logDir
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.log'))
        .toList();
    if (logFiles.isEmpty) return null;

    logFiles.sort(
      (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
    );
    return logFiles.first;
  }

  /// 查看最近一次启动的启动器日志
  void _viewLog() {
    final logFile = _latestLogFile();
    if (logFile == null) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).launcherSettingNoLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    try {
      final text = logFile.readAsStringSync();
      showLogFileDialog(
        context,
        path: logFile.path,
        text: text,
      );
    } on Object catch (error) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).launcherSettingExportCopyFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
      debugPrint('读取日志失败：$error');
    }
  }

  /// 导出全部启动器日志：复制到所选目录下的 logs 子目录
  Future<void> _exportLogs() async {
    if (Platform.isAndroid) {
      await _exportLogsOnAndroid();
      return;
    }
    final logDir = Directory(AppPaths.logs);
    if (!logDir.existsSync()) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).launcherSettingNoLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }

    final target = await PathSelector.selectDirectory(
      confirmButtonText: AppLocalizations.of(context).launcherSettingExportHere,
    );
    if (target == null || !mounted) return;

    try {
      final targetLogDir = Directory(p.join(target, 'logs'));
      if (!await targetLogDir.exists()) {
        await targetLogDir.create(recursive: true);
      }

      var count = 0;
      await for (final entity in logDir.list()) {
        if (entity is! File) continue;
        await entity.copy(p.join(targetLogDir.path, p.basename(entity.path)));
        count++;
      }
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: AppLocalizations.of(context).launcherSettingLogsExportedTitle,
        content: AppLocalizations.of(context).launcherSettingLogsExportedContent(count, targetLogDir.path),
        tone: CuNoticeTone.success,
      );
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.launcherSettingExportFailedTitle,
        content: AppL10n.current.launcherSettingExportCopyFailed,
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出日志失败：$e');
    }
  }

  /// 安卓没有可靠的「选目录」：打包到应用外部目录，并让用户可直接分享
  Future<void> _exportLogsOnAndroid() async {
    try {
      final zip = await _zipLogs();
      if (!mounted) return;
      if (zip == null) {
        showToast(
          context: context,
          text: AppLocalizations.of(context).launcherSettingNoLogs,
          icon: CuIcons.info,
          tone: CuNoticeTone.info,
        );
        return;
      }
      showFeedbackNotice(
        context: context,
        title: AppLocalizations.of(context).launcherSettingLogsExportedTitle,
        content: p.basename(zip.path),
        tone: CuNoticeTone.success,
      );
    } on Object catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.launcherSettingExportFailedTitle,
        content: AppL10n.current.launcherSettingExportPackFailed,
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出日志失败：$error');
    }
  }

  /// 把 logs 目录打成 zip；返回 null 表示没有日志
  Future<File?> _zipLogs() async {
    final logDir = Directory(AppPaths.logs);
    if (!await logDir.exists()) return null;
    final files = logDir
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.log'))
        .toList();
    if (files.isEmpty) return null;

    final archive = Archive();
    for (final file in files) {
      archive.add(
        ArchiveFile.bytes(p.basename(file.path), file.readAsBytesSync()),
      );
    }
    final bytes = ZipEncoder().encodeBytes(archive);

    final targetDir = Directory(
      p.join(
        AppPaths.androidExternalRoot ?? AppPaths.applicationSupportPath,
        'exports',
      ),
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    final zip = File(p.join(targetDir.path, 'copper-logs-$stamp.zip'));
    await zip.writeAsBytes(bytes, flush: true);

    // 只留最近 5 份，别把用户空间堆满
    final old =
        targetDir
            .listSync()
            .whereType<File>()
            .where((file) => p.basename(file.path).startsWith('copper-logs-'))
            .toList()
          ..sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
          );
    for (final file in old.skip(5)) {
      try {
        file.deleteSync();
      } on Object {
        // 删不掉就算了
      }
    }
    return zip;
  }

  /// 分享当前这次启动的日志（手机端走系统分享；桌面端支持直接拖出，点击则另存最新日志）
  Future<void> _shareLatestLog() async {
    final latest = _latestLogFile();
    if (latest == null) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).launcherSettingNoLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    try {
      if (!Platform.isAndroid) {
        final location = await getSaveLocation(
          suggestedName: p.basename(latest.path),
          acceptedTypeGroups: [
            XTypeGroup(
              label: AppL10n.current.logExportFileType,
              extensions: const ['log', 'txt'],
            ),
          ],
        );
        if (location == null || !mounted) return;
        await latest.copy(location.path);
        if (!mounted) return;
        showToast(
          context: context,
          text: AppLocalizations.of(context).logExported,
          icon: CuIcons.check,
          tone: CuNoticeTone.success,
        );
        return;
      }
      // 复制到缓存再分享：部分系统只给缓存 / 内部目录配了 FileProvider
      final copy = copyLogForShare(latest);
      final ok = await ShareOut.shareFiles(
        [copy.path],
        title: AppL10n.current.launcherSettingShareLogTitle,
        text: AppL10n.current.launcherSettingShareLogText,
      );
      if (!mounted || ok) return;
      showFeedbackNotice(
        context: context,
        title: AppLocalizations.of(context).launcherSettingShareNotSentTitle,
        content: AppLocalizations.of(context).launcherSettingShareNotSentContent(p.basename(latest.path)),
        tone: CuNoticeTone.warning,
      );
    } on Object catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.launcherSettingShareFailedTitle,
        content: AppL10n.current.launcherSettingExportCopyFailed,
        tone: CuNoticeTone.danger,
      );
      debugPrint('分享日志失败：$error');
    }
  }

  Future<void> _dragLatestLog(Offset globalPosition) async {
    await dragOutLogFile(_latestLogFile(), globalPosition: globalPosition);
  }

  // ── 构建 ──

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局按控件类型自动转上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool? stacked,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = VersionSettingRow.isNarrowLayout(context);
    final pagePadding = isNarrow ? AppSpacing.group : AppSpacing.section;

    var order = 0;
    return CuListView(
      key: const PageStorageKey<String>('launcher-setting-scroll'),
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        pagePadding,
        pagePadding,
        AppSpacing.section,
      ),
      children: [
        //关窗行为与托盘相关，移动端没有这些概念；托盘不可用的桌面（比如没有状态栏宿主的 Linux）也不显示
        if (LauncherTray.traySupported)
          _buildLauncherBehaviorCard(order: order++),
        //快捷方式启动：安卓与 Windows 有桌面快捷方式，退出后的去处单独一块
        if (Platform.isAndroid || Platform.isWindows)
          _buildShortcutLaunchCard(order: order++),
        _buildThemeCard(order: order++),
        _buildUpdateCard(order: order++),
        _buildLogCard(order: order++),
        if (Platform.isAndroid) _buildDisplayCard(order: order++),
        // 竖屏底部浮岛占位：滚到底时最后一张卡不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 启动器行为：关窗 / 游戏运行时关窗 / 游戏启动后 / 菜单跟随移动
  Widget _buildLauncherBehaviorCard({required int order}) {
    return VersionSettingCard(
      enterKey: 'launcher-setting-behavior',
      order: order,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launcherSettingBehaviorTitle,
      subtitle: AppLocalizations.of(context).launcherSettingBehaviorSubtitle,
      children: [
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingOnCloseTitle,
          description: AppLocalizations.of(context).launcherSettingOnCloseDesc,
          controlWidth: 260,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<WindowCloseAction>(
            options: [
              CuSelectOption(value: WindowCloseAction.exit, label: AppLocalizations.of(context).launcherSettingCloseExit),
              CuSelectOption(
                value: WindowCloseAction.minimizeToTray,
                label: AppLocalizations.of(context).launcherSettingMinimizeTray,
              ),
            ],
            value: personalizationOptions.windowCloseAction,
            hint: AppLocalizations.of(context).launcherSettingCloseExit,
            onChanged: (value) => _saveLauncherBehavior(() {
              personalizationOptions.windowCloseAction = value;
            }),
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingCloseRunningTitle,
          description: AppLocalizations.of(context).launcherSettingCloseRunningDesc,
          controlWidth: 260,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<GameRunningCloseAction>(
            options: [
              CuSelectOption(
                value: GameRunningCloseAction.closeKeepService,
                label: AppLocalizations.of(context).launcherSettingCloseKeepCloud,
              ),
              CuSelectOption(
                value: GameRunningCloseAction.minimizeToTray,
                label: AppLocalizations.of(context).launcherSettingMinimizeTray,
              ),
            ],
            value: personalizationOptions.gameRunningCloseAction,
            hint: AppLocalizations.of(context).launcherSettingCloseKeepCloud,
            onChanged: (value) => _saveLauncherBehavior(() {
              personalizationOptions.gameRunningCloseAction = value;
            }),
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingAfterLaunchTitle,
          description: AppLocalizations.of(context).launcherSettingAfterLaunchDesc,
          controlWidth: 260,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<LauncherPostLaunchBehavior>(
            options: [
              CuSelectOption(
                value: LauncherPostLaunchBehavior.closeKeepService,
                label: AppLocalizations.of(context).launcherSettingCloseKeepCloud,
              ),
              CuSelectOption(
                value: LauncherPostLaunchBehavior.minimizeToTray,
                label: AppLocalizations.of(context).launcherSettingMinimizeTray,
              ),
              CuSelectOption(
                value: LauncherPostLaunchBehavior.none,
                label: AppLocalizations.of(context).launcherSettingNoAction,
              ),
            ],
            value: personalizationOptions.launcherPostLaunchBehavior,
            hint: AppLocalizations.of(context).launcherSettingNoAction,
            onChanged: (value) => _saveLauncherBehavior(() {
              personalizationOptions.launcherPostLaunchBehavior = value;
            }),
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingMenuFollowTitle,
          description: AppLocalizations.of(context).launcherSettingMenuFollowDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: personalizationOptions.menuRelocate,
            onChanged: (value) {
              setState(() => personalizationOptions.menuRelocate = value);
              config.save();
            },
          ),
        ),
        if (Platform.isWindows || Platform.isLinux)
          _buildRow(
            title: AppLocalizations.of(context).launcherSettingRendererTitle,
            description: AppLocalizations.of(context).launcherSettingRendererDesc,
            controlWidth: 220,
            controlKind: 'select',
            stretchControl: true,
            control: CuSelect<DesktopRendererBackend>(
              options: [
                CuSelectOption(
                  value: DesktopRendererBackend.skia,
                  label: AppLocalizations.of(context).launcherSettingRendererSkia,
                ),
                CuSelectOption(
                  value: DesktopRendererBackend.impeller,
                  label: AppLocalizations.of(context).launcherSettingRendererImpeller,
                ),
              ],
              value: DesktopRendererStore.read(),
              hint: AppLocalizations.of(context).launcherSettingRendererSkia,
              onChanged: (value) {
                setState(() => DesktopRendererStore.write(value));
                showToast(
                  context: context,
                  text: AppLocalizations.of(context).launcherSettingRendererSwitched(value.label),
                  icon: CuIcons.refresh,
                  tone: CuNoticeTone.info,
                );
              },
            ),
          ),
      ],
    );
  }

  /// 快捷方式启动：从桌面快捷方式启动的游戏退出后去哪
  Widget _buildShortcutLaunchCard({required int order}) {
    final isAndroid = Platform.isAndroid;
    return VersionSettingCard(
      enterKey: 'launcher-setting-shortcut',
      order: order,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launcherSettingShortcutTitle,
      subtitle: AppLocalizations.of(context).launcherSettingShortcutSubtitle,
      children: [
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingShortcutExitTitle,
          description: isAndroid
              ? AppLocalizations.of(context).launcherSettingShortcutExitDescAndroid
              : AppLocalizations.of(context).launcherSettingShortcutExitDescDesktop,
          controlWidth: 240,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<ShortcutExitAction>(
            options: [
              CuSelectOption(
                value: ShortcutExitAction.backToHome,
                label: isAndroid ? AppLocalizations.of(context).launcherSettingShortcutExitHome : AppLocalizations.of(context).launcherSettingShortcutExitQuit,
              ),
              CuSelectOption(
                value: ShortcutExitAction.backToLauncher,
                label: isAndroid ? AppLocalizations.of(context).launcherSettingShortcutReturnApp : AppLocalizations.of(context).launcherSettingShortcutBringApp,
              ),
            ],
            value: personalizationOptions.shortcutExitAction,
            hint: isAndroid ? AppLocalizations.of(context).launcherSettingShortcutReturnApp : AppLocalizations.of(context).launcherSettingShortcutBringApp,
            onChanged: (value) {
              setState(() {
                personalizationOptions.shortcutExitAction = value;
              });
              config.save();
            },
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingShortcutCloudSyncTitle,
          description: AppLocalizations.of(context).launcherSettingShortcutCloudSyncDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: personalizationOptions.quickLaunchCloudSync,
            onChanged: (value) {
              setState(() {
                personalizationOptions.quickLaunchCloudSync = value;
              });
              config.save();
            },
          ),
        ),
      ],
    );
  }

  /// 外观与语言：语言热切换 / 主题色 / 明暗模式 / 多彩背景
  Widget _buildThemeCard({required int order}) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final storedLocale = AppLocalePolicy.normalizeStoredCode(
      personalizationOptions.localeCode,
    );

    return VersionSettingCard(
      enterKey: 'launcher-setting-theme',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.settingThemeTitle,
      subtitle: l10n.settingThemeSubtitle,
      children: [
        _buildRow(
          title: l10n.settingLanguageTitle,
          description: l10n.settingLanguageDesc,
          controlWidth: 260,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<String>(
            key: const ValueKey('launcherLanguageSelect'),
            options: [
              CuSelectOption(value: '', label: l10n.settingLanguageSystem),
              const CuSelectOption(value: 'zh', label: '简体中文'),
              const CuSelectOption(value: 'en', label: 'English'),
            ],
            value: storedLocale,
            hint: l10n.settingLanguageSystem,
            onChanged: localeSwitchTo,
          ),
        ),
        _buildRow(
          title: l10n.settingThemeColorTitle,
          description: l10n.settingThemeColorDesc,
          stacked: true,
          control: _buildThemeColorChoices(),
        ),
        _buildRow(
          title: l10n.settingThemeModeTitle,
          description: l10n.settingThemeModeDesc,
          controlWidth: 320,
          control: AdaptiveSelect<ThemeMode>(
            options: [
              CuSelectOption(
                value: ThemeMode.dark,
                label: l10n.settingThemeModeDark,
              ),
              CuSelectOption(
                value: ThemeMode.system,
                label: l10n.settingThemeModeSystem,
              ),
              CuSelectOption(
                value: ThemeMode.light,
                label: l10n.settingThemeModeLight,
              ),
            ],
            value: themeMode,
            onChanged: (mode) {
              setState(() => themeSwitchTo(mode, themeColor));
            },
          ),
        ),
        _buildRow(
          title: l10n.settingDynamicBgStyleTitle,
          description: l10n.settingDynamicBgStyleDesc,
          controlWidth: 260,
          control: AdaptiveSelect<DynamicBackgroundStyle>(
            options: [
              CuSelectOption(
                value: DynamicBackgroundStyle.driftingGrid,
                label: l10n.settingDynamicBgStyleDriftingGrid,
              ),
              CuSelectOption(
                value: DynamicBackgroundStyle.hexLattice,
                label: l10n.settingDynamicBgStyleHexLattice,
              ),
              CuSelectOption(
                value: DynamicBackgroundStyle.contourField,
                label: l10n.settingDynamicBgStyleContourField,
              ),
              CuSelectOption(
                value: DynamicBackgroundStyle.starfieldDrift,
                label: l10n.settingDynamicBgStyleStarfieldDrift,
              ),
              CuSelectOption(
                value: DynamicBackgroundStyle.none,
                label: l10n.settingDynamicBgStyleNone,
              ),
            ],
            value: personalizationOptions.dynamicBackgroundStyle,
            hint: l10n.settingDynamicBgStyleDriftingGrid,
            onChanged: (style) {
              setState(() {
                DynamicBackground.setStyle(style);
              });
            },
          ),
        ),
        if (personalizationOptions.dynamicBackgroundStyle !=
            DynamicBackgroundStyle.none)
          _buildRow(
            title: l10n.settingDynamicBgMotionTitle,
            description: l10n.settingDynamicBgMotionDesc,
            controlWidth: 320,
            control: AdaptiveSelect<DynamicBackgroundMotion>(
              options: [
                CuSelectOption(
                  value: DynamicBackgroundMotion.continuous,
                  label: l10n.settingDynamicBgMotionContinuous,
                ),
                CuSelectOption(
                  value: DynamicBackgroundMotion.transitionOnly,
                  label: l10n.settingDynamicBgMotionTransition,
                ),
                CuSelectOption(
                  value: DynamicBackgroundMotion.still,
                  label: l10n.settingDynamicBgMotionStill,
                ),
              ],
              value: personalizationOptions.dynamicBackgroundMotion,
              onChanged: (motion) {
                setState(() {
                  DynamicBackground.setMotion(motion);
                });
              },
            ),
          ),
      ],
    );
  }

  /// 主题色选择：带真实强调色色环的小卡；宽屏一行四枚、窄屏 2×2
  Widget _buildThemeColorChoices() {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final showSystemColor =
        (Platform.isAndroid && SystemThemeColor.isSupported) ||
        themeColor == ThemeColor.system;
    final choices = <(ThemeColor, String)>[
      (ThemeColor.copper, l10n.settingColorCopper),
      (ThemeColor.titanium, l10n.settingColorTitanium),
      (ThemeColor.thorium, l10n.settingColorThorium),
      (ThemeColor.plastanium, l10n.settingColorPlastanium),
      if (showSystemColor) (ThemeColor.system, l10n.settingColorSystem),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460;
        final available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final itemWidth = (available - AppSpacing.related) / 2;
        final items = <Widget>[
          for (final (color, label) in choices)
            _ThemeColorChoice(
              label: label,
              color: color,
              selected: themeColor == color,
              onTap: () => setState(() => themeSwitchTo(themeMode, color)),
            ),
        ];
        if (!twoColumns) {
          return Row(
            spacing: AppSpacing.related,
            children: [for (final item in items) Expanded(child: item)],
          );
        }
        return Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.related,
          children: [
            for (final item in items) SizedBox(width: itemWidth, child: item),
          ],
        );
      },
    );
  }

  /// 更新：接收版本通道与启动自动检查策略（含暂停提醒恢复提示）
  Widget _buildUpdateCard({required int order}) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final snoozeUntil = _snoozeUntil;
    final snoozed =
        snoozeUntil != null &&
        _autoUpdateMode != LauncherAutoUpdateMode.off &&
        LauncherUpdate.isSnoozed;
    return VersionSettingCard(
      enterKey: 'launcher-setting-update',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.launcherSettingUpdateTitle,
      subtitle: l10n.launcherSettingUpdateSubtitle,
      dividerAfter: snoozed ? const {1} : null,
      children: [
        if (snoozed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.related),
            child: CuNotice(
              tone: CuNoticeTone.info,
              icon: CuIcons.clock,
              text: l10n.aboutAutoUpdateSnoozedNotice(
                _formatDate(snoozeUntil),
              ),
              action: CuButton(
                label: l10n.aboutAutoUpdateResumeNow,
                kind: CuButtonKind.plain,
                size: CuButtonSize.compact,
                onTap: _resumeAutoUpdate,
              ),
            ),
          ),
        _buildRow(
          title: l10n.aboutUpdateChannelTitle,
          description: _channelDescription(l10n, _selectedChannel),
          controlWidth: 320,
          control: AdaptiveSelect<LauncherChannel>(
            key: const ValueKey('launcherUpdateChannelSelect'),
            options: [
              CuSelectOption(
                value: LauncherChannel.release,
                label: l10n.aboutChannelRelease,
              ),
              CuSelectOption(
                value: LauncherChannel.beta,
                label: l10n.aboutChannelBeta,
              ),
              CuSelectOption(
                value: LauncherChannel.alpha,
                label: l10n.aboutChannelAlpha,
              ),
            ],
            value: _selectedChannel,
            onChanged: _selectChannel,
          ),
        ),
        _buildRow(
          title: l10n.aboutAutoUpdateTitle,
          description: _autoUpdateDesc(l10n, _autoUpdateMode),
          controlWidth: 260,
          controlKind: 'select',
          stretchControl: true,
          control: CuSelect<LauncherAutoUpdateMode>(
            key: const ValueKey('launcherAutoUpdateSelect'),
            options: [
              CuSelectOption(
                value: LauncherAutoUpdateMode.every,
                label: l10n.aboutAutoUpdateModeEvery,
              ),
              CuSelectOption(
                value: LauncherAutoUpdateMode.major,
                label: l10n.aboutAutoUpdateModeMajor,
              ),
              CuSelectOption(
                value: LauncherAutoUpdateMode.critical,
                label: l10n.aboutAutoUpdateModeCritical,
              ),
              CuSelectOption(
                value: LauncherAutoUpdateMode.off,
                label: l10n.aboutAutoUpdateModeOff,
              ),
            ],
            value: _autoUpdateMode,
            hint: l10n.aboutAutoUpdateModeMajor,
            onChanged: _selectAutoUpdateMode,
          ),
        ),
      ],
    );
  }

  /// 日志：说明 + 查看 / 导出 / 快速分享（桌面端可拖动按钮或整张卡片导出最新日志）
  Widget _buildLogCard({required int order}) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final canDragOut = FileDragOut.isSupported;
    final card = VersionSettingCard(
      enterKey: 'launcher-setting-log',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.settingLogTitle,
      subtitle: Platform.isAndroid
          ? l10n.settingLogSubtitleAndroid
          : l10n.settingLogSubtitleDesktop,
      showDividers: false,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
          child: _QuickActionGrid(
            items: [
              _QuickAction(
                label: l10n.settingLogView,
                icon: CuIcons.article,
                onTap: _viewLog,
              ),
              _QuickAction(
                label: l10n.settingLogExport,
                icon: CuIcons.download,
                onTap: _exportLogs,
              ),
              _QuickAction(
                label: l10n.settingLogShare,
                icon: CuIcons.share,
                onTap: _shareLatestLog,
                onDragStart: canDragOut ? _dragLatestLog : null,
              ),
            ],
          ),
        ),
      ],
    );
    return FileDragOutDetector(
      enabled: canDragOut,
      onDragStart: _dragLatestLog,
      child: card,
    );
  }

  /// 显示（仅 Android）：屏幕帧率、横屏隐藏状态栏与横屏锁定
  Widget _buildDisplayCard({required int order}) {
    final modes = _displayModes;
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    return VersionSettingCard(
      enterKey: 'launcher-setting-display',
      order: order,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launcherSettingDisplayTitle,
      subtitle: AppLocalizations.of(context).launcherSettingDisplaySubtitle,
      children: [
        if (modes == null)
          _buildRow(
            title: AppLocalizations.of(context).launcherSettingRefreshRateTitle,
            description: AppLocalizations.of(context).launcherSettingRefreshRateLoading,
            controlMinWidth: 120,
            control: const SizedBox.shrink(),
          )
        else
          _buildRow(
            title: AppLocalizations.of(context).launcherSettingRefreshRateTitle,
            description: AppLocalizations.of(context).launcherSettingRefreshRateDesc,
            controlWidth: 280,
            controlKind: 'select',
            stretchControl: true,
            control: CuSelect<DisplayMode>(
              options: [
                for (final mode in modes)
                  CuSelectOption(value: mode, label: _displayModeLabel(mode)),
              ],
              value: _preferredDisplayMode,
              hint: AppLocalizations.of(context).settingLanguageSystem,
              onChanged: (mode) => unawaited(_applyDisplayMode(mode)),
            ),
          ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingFullscreenTitle,
          description: AppLocalizations.of(context).launcherSettingFullscreenDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            key: const ValueKey('launcherFullscreenSwitch'),
            value: personalizationOptions.fullscreen,
            enabled: !isPortrait,
            onChanged: isPortrait
                ? null
                : (value) {
                    setState(() => personalizationOptions.fullscreen = value);
                    config.save();
                    unawaited(
                      SystemChrome.setEnabledSystemUIMode(
                        value
                            ? SystemUiMode.immersiveSticky
                            : SystemUiMode.edgeToEdge,
                      ),
                    );
                  },
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).launcherSettingLandscapeTitle,
          description: AppLocalizations.of(context).launcherSettingLandscapeDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: personalizationOptions.landscapeLock,
            onChanged: (value) {
              setState(() => personalizationOptions.landscapeLock = value);
              config.save();
              unawaited(applyLandscapeLock(value));
            },
          ),
        ),
      ],
    );
  }

  String _displayModeLabel(DisplayMode mode) => mode.id == 0
      ? AppLocalizations.of(context).commonAuto
      : '${mode.width}×${mode.height} · ${mode.refreshRate.round()}Hz';
}

/// 主题色选项：色环（该主题的真实强调色）+ 文案 + 选中勾；选中态强调描边
///
/// 页面内私有小控件：不引公共组件，视觉贴 CuSegment 的凹槽/卡面口径
class _ThemeColorChoice extends StatelessWidget {
  const _ThemeColorChoice({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final ThemeColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final asset = switch (color) {
      ThemeColor.copper => Images.copper,
      ThemeColor.titanium => Images.titanium,
      ThemeColor.thorium => Images.thorium,
      ThemeColor.plastanium => Images.plastanium,
      ThemeColor.system => null,
    };
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.controlShape,
        color: selected ? colors.highBackgroundOnCard : colors.cardBackground,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadius.controlShape,
        border: Border.all(
          color: selected ? colors.interactive : colors.border,
          width: selected ? AppBorderWidth.emphasis : AppBorderWidth.hairline,
        ),
      ),
      child: CuPressable(
        onTap: onTap,
        selected: selected,
        borderRadius: AppRadius.controlShape,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.related,
          vertical: AppSpacing.tight,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            if (asset != null)
              Image.asset(
                asset,
                width: AppIconSize.item,
                height: AppIconSize.item,
              )
            else
              Container(
                width: AppIconSize.item,
                height: AppIconSize.item,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SystemThemeColor.accent ?? const Color(0xFFD89148),
                  border: Border.all(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (textTheme.bodyMedium ?? const TextStyle()).copyWith(
                  color: selected ? colors.interactive : colors.itemPrimary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: motionDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: animation, child: child),
              ),
              child: selected
                  ? Icon(
                      CuIcons.check,
                      key: const ValueKey('selected'),
                      size: AppIconSize.inline,
                      color: colors.interactive,
                    )
                  : const SizedBox.shrink(key: ValueKey('unselected')),
            ),
          ],
        ),
      ),
    );
  }
}

/// 聚合快捷操作条目
class _QuickAction {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.onDragStart,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Future<void> Function(Offset globalPosition)? onDragStart;
}

/// 聚合类快捷操作响应式网格：窄屏或可用宽度 < 460 切 2 列，宽敞最多 4 列
class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid({required this.items});

  /// 宽敞时最多排几列
  static const int _maxColumns = 4;

  final List<_QuickAction> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final useNarrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460;
        final maxCols = useNarrow ? 2 : _maxColumns;
        final fitCols =
            ((constraints.maxWidth + AppSpacing.related) / (156 + AppSpacing.related))
                .floor()
                .clamp(1, maxCols);
        final columns = fitCols.clamp(1, items.length);
        final rowCount = (items.length + columns - 1) ~/ columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (var r = 0; r < rowCount; r++)
              Row(
                spacing: AppSpacing.related,
                children: [
                  for (var c = 0; c < columns; c++)
                    if (r * columns + c < items.length)
                      Expanded(
                        child: FileDragOutDetector(
                          enabled: items[r * columns + c].onDragStart != null,
                          onDragStart: (pos) =>
                              items[r * columns + c].onDragStart?.call(pos),
                          child: CuButton(
                            kind: CuButtonKind.plain,
                            label: items[r * columns + c].label,
                            icon: items[r * columns + c].icon,
                            expanded: true,
                            onTap: items[r * columns + c].onTap,
                          ),
                        ),
                      )
                    else
                      const Expanded(child: SizedBox.shrink()),
                ],
              ),
          ],
        );
      },
    );
  }
}
