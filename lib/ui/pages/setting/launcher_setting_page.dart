import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';

import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_container.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';

import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/setting_bar/option_setting_bar.dart';
import 'package:copper_launcher/ui/components/setting_bar/switch_setting_bar.dart';
import 'package:copper_launcher/ui/vars.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:copper_launcher/util/share_out.dart';
import 'package:copper_launcher/util/display_rate_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:path/path.dart' as p;

import 'package:material_symbols_icons/symbols.dart';

class LauncherSettingPage extends StatefulWidget {
  const LauncherSettingPage({super.key});

  @override
  State<StatefulWidget> createState() => _LauncherSettingPageState();
}

class _LauncherSettingPageState extends State<LauncherSettingPage> {
  /// 系统支持的显示模式（第一项是「自动」）；null = 还没取到
  List<DisplayMode>? _displayModes;
  DisplayMode? _preferredDisplayMode;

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

  /// 启动器行为：关窗 / 游戏运行时关窗 / 游戏启动后
  Widget _buildLauncherBehaviorModule() {
    return ContentPanelModule(
      title: '启动器行为',
      child: Column(
        spacing: 8,
        children: [
          OptionSettingBar<WindowCloseAction>(
            title: '关闭窗口时',
            hintText: '没有游戏运行时，点击主窗口关闭按钮的行为',
            initialValue: personalizationOptions.windowCloseAction,
            options: const [
              DropdownOption(value: WindowCloseAction.exit, label: '关闭启动器'),
              DropdownOption(
                value: WindowCloseAction.minimizeToTray,
                label: '最小化到托盘',
              ),
            ],
            onSelect: (value) => _saveLauncherBehavior(() {
              personalizationOptions.windowCloseAction = value;
            }),
          ),
          const SizedBox(),
          OptionSettingBar<GameRunningCloseAction>(
            title: '游戏运行时关闭窗口',
            hintText: '运行中的游戏会先交接给云服务，再按这里的选择处理启动器',
            initialValue: personalizationOptions.gameRunningCloseAction,
            options: const [
              DropdownOption(
                value: GameRunningCloseAction.closeKeepService,
                label: '关闭启动器（保留云服务）',
              ),
              DropdownOption(
                value: GameRunningCloseAction.minimizeToTray,
                label: '最小化到托盘',
              ),
            ],
            onSelect: (value) => _saveLauncherBehavior(() {
              personalizationOptions.gameRunningCloseAction = value;
            }),
          ),
          const SizedBox(),
          OptionSettingBar<LauncherPostLaunchBehavior>(
            title: '游戏启动后',
            hintText: '游戏启动成功后，启动器自己做什么',
            initialValue: personalizationOptions.launcherPostLaunchBehavior,
            options: const [
              DropdownOption(
                value: LauncherPostLaunchBehavior.closeKeepService,
                label: '关闭启动器（保留云服务）',
              ),
              DropdownOption(
                value: LauncherPostLaunchBehavior.minimizeToTray,
                label: '最小化到托盘（游戏退出后恢复窗口）',
              ),
              DropdownOption(
                value: LauncherPostLaunchBehavior.none,
                label: '无行为',
              ),
            ],
            onSelect: (value) => _saveLauncherBehavior(() {
              personalizationOptions.launcherPostLaunchBehavior = value;
            }),
          ),
          const SizedBox(),
          SwitchSettingBar(
            title: '菜单跟随移动',
            wide: 200,
            value: personalizationOptions.menuRelocate,
            onChanged: (value) {
              setState(() {
                personalizationOptions.menuRelocate = value;
              });
              config.save();
            },
          ),
          // 窗口尺寸相关属于桌面窗口行为，移动端不显示
          if (!Platform.isAndroid) ...[
            const SizedBox(),
            SwitchSettingBar(
              title: '顶栏双击切换窗口尺寸',
              wide: 200,
              value: personalizationOptions.topBarDoubleClickResize,
              onChanged: (value) {
                setState(() {
                  personalizationOptions.topBarDoubleClickResize = value;
                });
                config.save();
              },
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '双击顶栏在标准横屏 880×495 与标准竖屏 360×720 之间切换',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.of(context).itemHint,
                ),
              ),
            ),
            const SizedBox(),
            SwitchSettingBar(
              title: '横竖屏转入动画',
              wide: 200,
              value: personalizationOptions.windowSizeTransitionAnimation,
              onChanged: (value) {
                setState(() {
                  personalizationOptions.windowSizeTransitionAnimation = value;
                });
                config.save();
              },
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '开启后切换横竖屏会播放 400ms 窗口尺寸过渡；关闭则直接跳变',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.of(context).itemHint,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 从桌面快捷方式启动的游戏，退出后去哪（安卓 / 桌面文案不同）
  Widget _buildShortcutLaunchModule() {
    final isAndroid = Platform.isAndroid;
    return ContentPanelModule(
      title: '快捷方式启动',
      child: Column(
        spacing: 8,
        children: [
          OptionSettingBar<ShortcutExitAction>(
            title: '退出游戏后',
            hintText: isAndroid
                ? '从桌面快捷方式启动的游戏，退出时去哪'
                : '从桌面快捷方式启动的游戏，退出时去哪（云存档上传完才退出）',
            initialValue: personalizationOptions.shortcutExitAction,
            options: [
              DropdownOption(
                value: ShortcutExitAction.backToHome,
                label: isAndroid ? '直接回桌面' : '直接退出',
              ),
              DropdownOption(
                value: ShortcutExitAction.backToLauncher,
                label: isAndroid ? '回到启动器' : '唤起启动器',
              ),
            ],
            onSelect: (value) {
              setState(() {
                personalizationOptions.shortcutExitAction = value;
              });
              config.save();
            },
          ),
          SwitchSettingBar(
            title: '快速启动云同步',
            value: personalizationOptions.quickLaunchCloudSync,
            onChanged: (value) {
              setState(() {
                personalizationOptions.quickLaunchCloudSync = value;
              });
              config.save();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildThemeColorOptions() {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Row(
      children: [
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget<ThemeColor>(
            spacing: 4,
            padding: const EdgeInsets.all(8),
            selected: themeColor == .copper,
            mode: .copper,
            onTap: () => setState(() => themeSwitchTo(themeMode, .copper)),
            icon: Image.asset(Images.copper, height: 24),
            label: '黄铜',
            style: style,
          ),
        ),
        Expanded(child: SizedBox()),
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget<ThemeColor>(
            spacing: 4,
            padding: const EdgeInsets.all(8),
            selected: themeColor == .titanium,
            mode: .titanium,
            onTap: () => setState(() => themeSwitchTo(themeMode, .titanium)),
            icon: Image.asset(Images.titanium, height: 24),
            label: '钛蓝',
            style: style,
          ),
        ),
        Expanded(child: SizedBox()),
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget<ThemeColor>(
            spacing: 4,
            padding: const EdgeInsets.all(8),
            selected: themeColor == .thorium,
            mode: .thorium,
            onTap: () => setState(() => themeSwitchTo(themeMode, .thorium)),
            icon: Image.asset(Images.thorium, height: 24),
            label: '钍粉',
            style: style,
          ),
        ),
        Expanded(child: SizedBox()),
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget<ThemeColor>(
            spacing: 4,
            padding: const EdgeInsets.all(8),
            selected: themeColor == .plastanium,
            mode: .plastanium,
            onTap: () => setState(() => themeSwitchTo(themeMode, .plastanium)),
            icon: Image.asset(Images.plastanium, height: 24),
            label: '塑钢绿',
            style: style,
          ),
        ),
      ],
    );
  }

  Widget _buildThemeModeOptions() {
    return Row(
      children: [
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget(
            spacing: 8,
            padding: const EdgeInsets.all(20),
            selected: themeMode == .dark,
            mode: ThemeMode.dark,
            onTap: () => setState(() => themeSwitchTo(.dark, themeColor)),
            icon: Icon(Icons.dark_mode),
            label: '深色模式',
          ),
        ),
        Expanded(child: SizedBox()),
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget(
            spacing: 8,
            padding: const EdgeInsets.all(20),
            selected: themeMode == .system,
            mode: ThemeMode.system,
            onTap: () => setState(() => themeSwitchTo(.system, themeColor)),
            icon: Icon(Symbols.routine),
            label: '跟随系统',
          ),
        ),
        Expanded(child: SizedBox()),
        Expanded(
          flex: 10,
          child: _ThemeOptionWidget(
            spacing: 8,
            padding: const EdgeInsets.all(20),
            selected: themeMode == .light,
            mode: ThemeMode.light,
            onTap: () => setState(() => themeSwitchTo(.light, themeColor)),
            icon: Icon(Icons.light_mode),
            label: '浅色模式',
          ),
        ),
      ],
    );
  }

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
      addNotice(icon: Icons.info_outline, title: '暂无日志', content: '启动器还没有写过日志');
      return;
    }
    showLogFileDialog(
      context,
      path: logFile.path,
      text: logFile.readAsStringSync(),
    );
  }

  /// 导出全部启动器日志：复制到所选目录下的 logs 子目录
  Future<void> _exportLogs() async {
    if (Platform.isAndroid) {
      await _exportLogsOnAndroid();
      return;
    }
    final logDir = Directory(AppPaths.logs);
    if (!logDir.existsSync()) {
      addNotice(icon: Icons.info_outline, title: '暂无日志', content: '启动器还没有写过日志');
      return;
    }

    final target = await PathSelector.selectDirectory(
      confirmButtonText: '导出到此',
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
      addNotice(
        icon: Icons.check_circle_outline,
        title: '日志已导出',
        content: '$count 份日志 → ${targetLogDir.path}',
      );
    } catch (e) {
      addNotice(icon: Icons.close, title: '导出失败', content: '复制日志时出错');
      debugPrint('导出日志失败：$e');
    }
  }

  /// 安卓没有可靠的「选目录」：打包到应用外部目录，并让用户可直接分享
  Future<void> _exportLogsOnAndroid() async {
    try {
      final zip = await _zipLogs();
      if (zip == null) {
        addNotice(
          icon: Icons.info_outline,
          title: '暂无日志',
          content: '启动器还没有写过日志',
        );
        return;
      }
      addNotice(
        icon: Icons.check_circle_outline,
        title: '日志已导出',
        content: '${p.basename(zip.path)}\n${zip.parent.path}',
      );
    } on Object catch (error) {
      addNotice(icon: Icons.close, title: '导出失败', content: '打包日志时出错');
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

  /// 分享当前这次启动的日志（手机端最省事：直接发聊天工具）
  Future<void> _shareLatestLog() async {
    final latest = _latestLogFile();
    if (latest == null) {
      addNotice(icon: Icons.info_outline, title: '暂无日志', content: '启动器还没有写过日志');
      return;
    }
    try {
      // 复制到缓存再分享：部分系统只给缓存 / 内部目录配了 FileProvider
      final copy = File(
        p.join(Directory.systemTemp.path, p.basename(latest.path)),
      );
      await latest.copy(copy.path);
      final ok = await ShareOut.shareFiles(
        [copy.path],
        title: 'Copper Launcher 日志',
        text: '联机问题日志',
      );
      if (!mounted || ok) return;
      addNotice(
        icon: Icons.info_outline,
        title: '没有分享出去',
        content: '日志仍在 ${latest.path}',
      );
    } on Object catch (error) {
      addNotice(icon: Icons.close, title: '分享失败', content: '复制日志时出错');
      debugPrint('分享日志失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListContentPanel(
      items: [
        //关窗行为与托盘相关，移动端没有这些概念；托盘不可用的桌面（比如没有状态栏宿主的 Linux）也不显示
        if (LauncherTray.traySupported) _buildLauncherBehaviorModule(),
        //快捷方式启动：安卓与 Windows 有桌面快捷方式，退出后的去处单独一块
        if (Platform.isAndroid || Platform.isWindows)
          _buildShortcutLaunchModule(),
        ContentPanelModule(
          title: '主题',
          child: Column(
            spacing: 8,
            children: [
              _buildThemeColorOptions(),
              Divider(indent: 40, endIndent: 40),
              _buildThemeModeOptions(),
              SwitchSettingBar(
                title: '多彩背景',
                value: personalizationOptions.colorfulBackground,
                onChanged: (value) {
                  setState(() {
                    personalizationOptions.colorfulBackground = value;
                  });
                  //根组件重建，背景层立即生效
                  PageKeyProvider.themeKey.currentState?.updateTheme();
                  config.save();
                },
              ),
              if (kDebugMode)
                SwitchSettingBar(
                  title: '特殊主题',
                  value: false,
                  onChanged: (_) {},
                ),
            ],
          ),
        ),
        _buildLogModule(),
        if (Platform.isAndroid) _buildDisplayModule(),
        if (kDebugMode)
          ContentPanelModule(
            title: '背景',
            child: Column(children: [Text('todo背景图片预设与自定义'), Text('背景图片不透明度')]),
          ),
        if (kDebugMode)
          ContentPanelModule(
            title: '布局',
            child: Column(children: [Text('todo 软件UI显示'), Text('主页小工具布局设置')]),
          ),
      ],
    );
  }

  /// 屏幕帧率：选项直接列系统**实际支持**的模式，控制交给 `flutter_displaymode`
  /// （和 Kazumi 的「屏幕帧率」设置完全同一条路）；「自动」= 不请求，交给系统
  Widget _buildDisplayModule() {
    final modes = _displayModes;
    final label = Theme.of(context).textTheme.labelMedium;
    return ContentPanelModule(
      title: '显示',
      child: Column(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          if (modes == null)
            Text('读取显示模式…', style: label)
          else
            OptionSettingBar<DisplayMode>(
              title: '屏幕帧率',
              hintText: '跟随系统',
              menuHeight: 240,
              options: [
                for (final mode in modes)
                  DropdownOption(value: mode, label: _displayModeLabel(mode)),
              ],
              initialValue: _preferredDisplayMode,
              onSelect: (mode) => unawaited(_applyDisplayMode(mode)),
            ),
          SwitchSettingBar(
            title: '全屏（隐藏状态栏）',
            value: personalizationOptions.fullscreen,
            onChanged: (value) {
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
          Text(
            '自动 = 不向系统请求帧率（跟随系统）；其余档位是系统支持的显示模式，'
            '由 flutter_displaymode 直接设置',
            style: label,
          ),
        ],
      ),
    );
  }

  String _displayModeLabel(DisplayMode mode) => mode.id == 0
      ? '自动'
      : '${mode.width}×${mode.height} · ${mode.refreshRate.round()}Hz';

  Widget _buildLogModule() {
    return ContentPanelModule(
      title: '日志',
      child: Column(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          Text(
            Platform.isAndroid
                ? '启动器运行日志，最多保留最近 7 天；反馈问题时点「分享日志」，直接发当前这次运行的日志'
                : '启动器运行日志，最多保留最近 7 天；反馈问题时请附上导出的日志',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              IconTextButton(
                icon: Icons.description_outlined,
                content: '查看日志',
                onTap: _viewLog,
              ),
              IconTextButton(
                icon: Icons.download_outlined,
                content: '导出日志',
                onTap: _exportLogs,
              ),
              if (Platform.isAndroid)
                IconTextButton(
                  icon: Icons.share,
                  content: '分享日志',
                  onTap: _shareLatestLog,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionWidget<T> extends StatefulWidget {
  const _ThemeOptionWidget({
    required this.selected,
    required this.mode,
    required this.onTap,
    required this.icon,
    required this.label,
    required this.padding,
    required this.spacing,
    this.style,
  });

  final bool selected;
  final T mode;
  final VoidCallback onTap;
  final Widget icon;
  final double spacing;
  final String label;
  final EdgeInsets padding;
  final TextStyle? style;

  @override
  State<StatefulWidget> createState() => _ThemeOptionWidgetState();
}

class _ThemeOptionWidgetState extends State<_ThemeOptionWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(vsync: this, duration: animationDuration);
    if (widget.selected) controller.value = 1.0;
  }

  @override
  void didUpdateWidget(covariant _ThemeOptionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected) {
      controller.forward();
    } else {
      controller.reverse();
    }
  }

  @override
  void dispose() {
    // 动画控制器绑着 vsync：不释放会随切页一直留到最后
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    final style = widget.style ?? theme.textTheme.headlineMedium;

    Widget child;

    final backgroundColorA = ColorTween(
      begin: colors.interactive.withAlpha(0),
      end: colors.interactive.withAlpha(40),
    ).animate(controller);
    final itemColorA = ColorTween(
      begin: colors.itemPrimary,
      end: colors.interactive,
    ).animate(controller);

    child = AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        return ReboundContainer(
          pressedScale: 0.95,
          backgroundColor: backgroundColorA.value,
          borderRadius: BorderRadius.circular(16),
          padding: const EdgeInsets.all(0),
          onTap: widget.onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Padding(
              padding: widget.padding,
              child: Column(
                children: [
                  IconTheme(
                    data: IconTheme.of(
                      context,
                    ).copyWith(size: 32, color: itemColorA.value),
                    child: widget.icon,
                  ),
                  SizedBox(height: widget.spacing),
                  Text(
                    widget.label,
                    style: style?.copyWith(color: itemColorA.value),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    return child;
  }
}
