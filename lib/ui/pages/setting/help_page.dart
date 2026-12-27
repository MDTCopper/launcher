import 'dart:async';

import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

class _HelpTopic {
  const _HelpTopic({
    required this.anchor,
    required this.titleZh,
    required this.titleEn,
    required this.bodyZh,
    required this.bodyEn,
  });

  final HelpAnchor anchor;
  final String titleZh;
  final String titleEn;
  final String bodyZh;
  final String bodyEn;
}

const List<_HelpTopic> _kHelpTopics = [
  _HelpTopic(
    anchor: HelpAnchor.artBackend,
    titleZh: 'APK 运行方式（ART）',
    titleEn: 'APK Runtime (ART)',
    bodyZh:
        '使用内置的 android-wrapper 直接在安卓系统运行时中加载官方或第三方 Mindustry APK。\n'
        '优点是启动快、省电、无需额外安装 JRE 与原生库；限制是不支持 Copper 模组加载器与自定义 JVM 内存上限。',
    bodyEn:
        'Uses the bundled android-wrapper to load official or third-party Mindustry APKs directly on the Android runtime.\n'
        'Fast to launch and lighter on battery without needing a separate JRE or native libraries, but does not support Copper Loader or custom JVM memory caps.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.jvmBackend,
    titleZh: 'JAR 运行方式（JVM）',
    titleEn: 'JAR Runtime (JVM)',
    bodyZh:
        '通过内置的独立 Java 运行环境（JRE）与 android-bridge 在手机上运行桌面版 Mindustry JAR。\n'
        '支持 Copper 模组加载器、自定义内存上限与 ANGLE 渲染层；需要安装 JRE、android-bridge 与原生库组件。',
    bodyEn:
        'Runs desktop Mindustry JAR builds on mobile using a bundled Java runtime (JRE) and android-bridge.\n'
        'Supports Copper Loader, custom memory limits, and ANGLE rendering. Requires JRE, android-bridge, and native library components.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.glRenderer,
    titleZh: '渲染模式（OpenGL ES / GL2 / GL3）',
    titleEn: 'Renderer Mode (OpenGL ES / GL2 / GL3)',
    bodyZh:
        '决定 JAR 版本启动时请求哪一代 OpenGL ES 图形接口。\n'
        '日常建议保持「自动」；如果部分老设备或特定驱动出现闪退、贴图丢失，可尝试切换为 GL2 或 GL3。',
    bodyEn:
        'Chooses which OpenGL ES version the JVM backend requests at launch.\n'
        'Keep "Auto" by default. If older devices or specific GPU drivers crash or show missing textures, try switching to GL2 or GL3.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.angle,
    titleZh: 'ANGLE 图形库',
    titleEn: 'ANGLE Graphics Library',
    bodyZh:
        'ANGLE 可将 OpenGL ES 渲染调用转译为 Vulkan 或更兼容的驱动接口。\n'
        '当设备原生驱动出现花屏、黑屏或启动即闪退时，可尝试开启「系统自带 ANGLE」或导入外部 ANGLE 图形库包。',
    bodyEn:
        'ANGLE translates OpenGL ES calls to Vulkan or a more compatible backend.\n'
        'If your device\'s native driver shows graphical glitches, black screens, or startup crashes, try enabling system ANGLE or importing an ANGLE archive.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.jvmArgs,
    titleZh: 'JVM 虚拟机参数与默认调优',
    titleEn: 'JVM Arguments & Default Tuning',
    bodyZh:
        '启动器默认会为游戏附加一套垃圾回收（GC）与内存预分配参数以减少卡顿。\n'
        '普通玩家保持默认并留空即可。只有明确需要排查问题或自定义 GC 参数时，才开启「禁用默认 JVM 调优参数」并填写自定义参数。',
    bodyEn:
        'By default the launcher passes tuned garbage-collection and memory pre-allocation flags to reduce stutter.\n'
        'Most players should leave this empty. Only disable default tuning flags when troubleshooting or supplying custom GC options.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.extraArgs,
    titleZh: '附加启动参数（android-bridge）',
    titleEn: 'Extra Launch Arguments (android-bridge)',
    bodyZh:
        '仅在高级排查时使用，内容会原样附加到 android-bridge 的启动命令行参数中。\n'
        '错误的参数可能导致游戏无法启动，日常请保持留空。',
    bodyEn:
        'For advanced troubleshooting only. Arguments are appended verbatim to the android-bridge launch command.\n'
        'Invalid arguments may prevent launching; keep this empty for normal play.',
  ),
  _HelpTopic(
    anchor: HelpAnchor.logging,
    titleZh: '日志级别与系统日志（logcat）',
    titleEn: 'Log Level & System Log (logcat)',
    bodyZh:
        '• 标准：只记录常规启动与错误信息，日常使用推荐。\n'
        '• 调试 / 详细：输出更多运行细节，方便反馈崩溃或黑屏问题（日志文件会变大）。\n'
        '• 输出到系统日志（logcat）：同时将启动与游戏日志写入 Android 系统日志，仅配合 adb 抓日志排查时开启。',
    bodyEn:
        '• Standard: records normal launch and error messages (recommended).\n'
        '• Debug / Verbose: emits extra diagnostics for bug reports (larger logs).\n'
        '• Output to system log (logcat): mirrors logs to Android logcat for adb debugging.',
  ),
];

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  final Map<HelpAnchor, GlobalKey> _anchorKeys = {
    for (final topic in _kHelpTopics) topic.anchor: GlobalKey(),
  };

  HelpAnchor? _highlightedAnchor;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    HelpNavigation.pendingAnchor.addListener(_handlePendingAnchor);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handlePendingAnchor();
    });
  }

  @override
  void dispose() {
    HelpNavigation.pendingAnchor.removeListener(_handlePendingAnchor);
    _highlightTimer?.cancel();
    super.dispose();
  }

  void _handlePendingAnchor() {
    final anchor = HelpNavigation.consumePending();
    if (anchor == null || !mounted) return;
    setState(() => _highlightedAnchor = anchor);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 2000), () {
      if (!mounted) return;
      if (_highlightedAnchor == anchor) {
        setState(() => _highlightedAnchor = null);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _anchorKeys[anchor]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          alignment: 0.15,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListContentPanel(
      items: [
        for (var i = 0; i < _kHelpTopics.length; i++)
          StageItem(
            slot: i,
            transitionBuilder: StageTransitions.depthSlide(
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: KeyedSubtree(
              key: _anchorKeys[_kHelpTopics[i].anchor],
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.all(
                  _highlightedAnchor == _kHelpTopics[i].anchor ? 6 : 0,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.panel + 4),
                  border: Border.all(
                    color: _highlightedAnchor == _kHelpTopics[i].anchor
                        ? colors.interactive
                        : Colors.transparent,
                    width: _highlightedAnchor == _kHelpTopics[i].anchor ? 1.5 : 0,
                  ),
                ),
                child: ContentPanelModule(
                  title: isZh ? _kHelpTopics[i].titleZh : _kHelpTopics[i].titleEn,
                  child: Text(
                    isZh ? _kHelpTopics[i].bodyZh : _kHelpTopics[i].bodyEn,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.itemSecondary,
                      height: 1.55,
                    ),
                  ),
                ),
              ),
            ),
          ),
        // 竖屏底部浮岛占位：滚到底时最后一块不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }
}
