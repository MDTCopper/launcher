import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 转场动画方案：首项为实时调参台（基于当前舞台动画，自由调偏移/缩放/先退后进交接），后 5 项为原型参照
enum TransitionScheme {
  liveTuner('调参台'),
  parallaxDeck('A 铜轨滑幕'),
  sharedAxisZ('B 聚焦景深'),
  verticalRise('C 升台展卷'),
  clipCurtain('D 幕布裁切'),
  staggerChoreography('E 舞台编排');

  const TransitionScheme(this.label);
  final String label;
}

/// 预览视口尺寸预设
enum TransitionViewportPreset {
  narrow('窄屏 360×520', Size(360, 520)),
  standard('标准 720×420', Size(720, 420));

  const TransitionViewportPreset(this.label, this.size);
  final String label;
  final Size size;
}

enum _GalleryAction { push, pop, tab, roundTrip }

/// 调参台位移方向预设：入场从 [enterUnit] 方向滑入，退场向反方向滑出
enum _TunerDirection {
  rightToLeft('右→左', Offset(1, 0)),
  leftToRight('左→右', Offset(-1, 0)),
  bottomToTop('下→上', Offset(0, 1)),
  topToBottom('上→下', Offset(0, -1)),
  diagonal('斜向 ↘', Offset(0.85, 0.55)),
  centerZ('中心缩放', Offset.zero);

  const _TunerDirection(this.label, this.enterUnit);
  final String label;
  final Offset enterUnit;
}

@immutable
class _TransitionSpec {
  const _TransitionSpec({
    required this.tagline,
    required this.motionSummary,
    required this.pushMs,
    required this.popMs,
    required this.tabMs,
    required this.tabExitMs,
    required this.curveLabel,
    required this.enterCurve,
    required this.opacityCurve,
    required this.exitCurve,
    required this.desktopDistance,
    required this.narrowDistance,
    required this.enterScaleBegin,
    required this.coverScaleEnd,
    required this.slotStart,
    required this.staggerBudget,
    required this.slotSpan,
    required this.halfPoint,
  });

  final String tagline;
  final String motionSummary;
  final int pushMs;
  final int popMs;
  final int tabMs;
  final int tabExitMs;
  final String curveLabel;
  final Curve enterCurve;
  final Curve opacityCurve;
  final Curve exitCurve;
  final double desktopDistance;
  final double narrowDistance;
  final double enterScaleBegin;
  final double coverScaleEnd;
  final double slotStart;
  final double staggerBudget;
  final double slotSpan;
  final double halfPoint;
}

const Map<TransitionScheme, _TransitionSpec> _specs = {
  TransitionScheme.parallaxDeck: _TransitionSpec(
    tagline: '实心整屏推滑 + 0.26× 视差压暗：零鬼影、不发糊，窄屏像原生滑轨一样跟手利落。',
    motionSummary: '新页实心 100% 宽度推入带左侧投影；旧页 0.26× 视差左退 + 遮罩压暗',
    pushMs: 440,
    popMs: 360,
    tabMs: 380,
    tabExitMs: 240,
    curveLabel: 'Cubic(0.22, 1.0, 0.36, 1.0)',
    enterCurve: Cubic(0.22, 1.0, 0.36, 1.0),
    opacityCurve: Cubic(0.16, 0.90, 0.30, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 720,
    narrowDistance: 360,
    enterScaleBegin: 1.0,
    coverScaleEnd: 0.96,
    slotStart: 0.0,
    staggerBudget: 0.0,
    slotSpan: 0.5,
    halfPoint: 3.0,
  ),
  TransitionScheme.sharedAxisZ: _TransitionSpec(
    tagline: '纯前后 Z 轴景深（零左右晃动）：旧页迎面微放穿过，新页从深处浮现聚焦，视觉重心最稳。',
    motionSummary: '旧页 1.0→1.07 淡出；新页 0.88→1.0 聚焦浮现（水平位移 = 0）',
    pushMs: 460,
    popMs: 360,
    tabMs: 380,
    tabExitMs: 220,
    curveLabel: 'Cubic(0.20, 0.96, 0.28, 1.0)',
    enterCurve: Cubic(0.20, 0.96, 0.28, 1.0),
    opacityCurve: Cubic(0.16, 0.84, 0.36, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 0,
    narrowDistance: 0,
    enterScaleBegin: 0.88,
    coverScaleEnd: 1.07,
    slotStart: 0.08,
    staggerBudget: 0.22,
    slotSpan: 0.48,
    halfPoint: 2.5,
  ),
  TransitionScheme.verticalRise: _TransitionSpec(
    tagline: '纵向升台展卷：新页自下而上轻盈升起、旧页原地微缩沉降，与侧栏/底栏方向完全解耦。',
    motionSummary: '新页下方 +56/76px 升起 + 0.96→1.0；旧页原地 1.0→0.95 沉降淡出',
    pushMs: 460,
    popMs: 340,
    tabMs: 400,
    tabExitMs: 220,
    curveLabel: 'Cubic(0.16, 1.0, 0.30, 1.0)',
    enterCurve: Cubic(0.16, 1.0, 0.30, 1.0),
    opacityCurve: Cubic(0.12, 0.88, 0.32, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 56,
    narrowDistance: 76,
    enterScaleBegin: 0.96,
    coverScaleEnd: 0.95,
    slotStart: 0.08,
    staggerBudget: 0.26,
    slotSpan: 0.46,
    halfPoint: 2.6,
  ),
  TransitionScheme.clipCurtain: _TransitionSpec(
    tagline: '铜色光刃幕布裁切：ClipRect 幕布从右向左拉开 + 前沿 2px 主题微光边 + 内容顺势就位。',
    motionSummary: '幕布 0→100% 裁切展开 + 36px 惯性跟随 + 前沿铜色微光渐隐',
    pushMs: 480,
    popMs: 360,
    tabMs: 400,
    tabExitMs: 240,
    curveLabel: 'Cubic(0.19, 1.0, 0.22, 1.0)',
    enterCurve: Cubic(0.19, 1.0, 0.22, 1.0),
    opacityCurve: Cubic(0.14, 0.90, 0.30, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 36,
    narrowDistance: 44,
    enterScaleBegin: 1.0,
    coverScaleEnd: 0.97,
    slotStart: 0.06,
    staggerBudget: 0.18,
    slotSpan: 0.42,
    halfPoint: 3.0,
  ),
  TransitionScheme.staggerChoreography: _TransitionSpec(
    tagline: '纯舞台波次编排：零整页拖拽，头卡 → 分段 → 卡片按鲜明阶梯错峰与景深缩放依次飞入。',
    motionSummary: '页面底面静止交接；每块卡片按 55ms 阶梯错峰 + 56/72px 飞入',
    pushMs: 540,
    popMs: 380,
    tabMs: 480,
    tabExitMs: 240,
    curveLabel: 'Cubic(0.16, 1.0, 0.28, 1.0)',
    enterCurve: Cubic(0.16, 1.0, 0.28, 1.0),
    opacityCurve: Cubic(0.12, 0.86, 0.32, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 56,
    narrowDistance: 72,
    enterScaleBegin: 0.92,
    coverScaleEnd: 0.96,
    slotStart: 0.06,
    staggerBudget: 0.46,
    slotSpan: 0.44,
    halfPoint: 2.0,
  ),
};

/// 转场动画方案画廊：交互式对比 5 套空间语言截然不同的转场原型
class TransitionGalleryPreview extends StatefulWidget {
  const TransitionGalleryPreview({super.key});

  @override
  State<TransitionGalleryPreview> createState() =>
      _TransitionGalleryPreviewState();
}

class _TransitionGalleryPreviewState extends State<TransitionGalleryPreview>
    with TickerProviderStateMixin {
  TransitionScheme _scheme = TransitionScheme.liveTuner;
  TransitionViewportPreset _viewport = TransitionViewportPreset.narrow;
  bool _slowMotion = false;
  int _tabIndex = 0;
  int _prevTabIndex = 0;
  bool _tabForward = true;
  _GalleryAction _lastAction = _GalleryAction.push;

  // ── 实时调参台参数（默认：柔和推入 · 退场弱错峰统一离场，入场强错峰舒展到位）──
  double _tuneDurationMs = 610;
  _TunerDirection _tuneDirection = _TunerDirection.rightToLeft;
  double _tuneVerticalDistanceScale = 0.42;
  double _tuneVerticalStaggerScale = 0.60;

  // 退场终末态参数（0% → _tuneExitSpan）
  double _tuneExitSpan = 0.45;
  double _tuneExitOffsetPx = 72;
  double _tuneExitScale = 0.90;
  double _tuneExitStagger = 0.20;
  double _tuneExitFadeSpan = 0.85;
  int _tuneExitCurveIndex = 0; // 加速离场

  // 入场起始态参数（_tuneEnterStart → 100%）
  double _tuneEnterStart = 0.25;
  double _tuneEnterOffsetPx = 128;
  double _tuneEnterScale = 0.86;
  double _tuneEnterStagger = 0.50;
  double _tuneEnterFadeSpan = 0.60;
  int _tuneEnterCurveIndex = 1; // 标准减速

  // 来回演示控制
  int _roundTripToken = 0;
  Timer? _roundTripTimer;

  static const _tuneExitCurveLabels = ['加速离场', '疾停收尾', '线性均速', '柔和减速'];
  static const _tuneExitCurves = <Curve>[
    Curves.easeInCubic,
    Cubic(0.40, 0.0, 0.20, 1.0),
    Curves.linear,
    Curves.easeOutCubic,
  ];

  static const _tuneEnterCurveLabels = ['高初速舒展', '标准减速', '轻回弹咬合', '线性均速'];
  static const _tuneEnterCurves = <Curve>[
    Cubic(0.18, 0.98, 0.28, 1.0),
    Curves.easeOutCubic,
    Cubic(0.16, 1.08, 0.28, 1.0),
    Curves.linear,
  ];

  // 模拟页面开关状态
  bool _autoMemory = true;
  bool _isolation = true;

  late final AnimationController _routeController;
  late final AnimationController _tabEnterController;
  late final AnimationController _tabExitController;

  _TransitionSpec get _spec {
    if (_scheme != TransitionScheme.liveTuner) {
      return _specs[_scheme]!;
    }
    final pushMs = _tuneDurationMs.round();
    final popMs = pushMs;
    final tabMs = (pushMs * 0.88).round();
    final tabExitMs = (tabMs * _tuneExitSpan).round().clamp(80, 1200);
    final isVertical =
        _tuneDirection.enterUnit.dy.abs() > _tuneDirection.enterUnit.dx.abs();
    final vEnterPx = (_tuneEnterOffsetPx * _tuneVerticalDistanceScale).round();
    final vExitPx = (_tuneExitOffsetPx * _tuneVerticalDistanceScale).round();
    final vEnterStagger = (_tuneEnterStagger * _tuneVerticalStaggerScale * 100)
        .round();
    final vExitStagger = (_tuneExitStagger * _tuneVerticalStaggerScale * 100)
        .round();
    return _TransitionSpec(
      tagline: '骨架页实时调参台：左右对照调节退场终末态与入场起始态，调参后自动来回演示 A⇄B。',
      motionSummary:
          '退场 0~${(_tuneExitSpan * 100).round()}% · 入场 ${(_tuneEnterStart * 100).round()}%~100% · '
          '方向 ${_tuneDirection.label}${isVertical ? "（纵移 入${vEnterPx}px/退${vExitPx}px · 错峰 入$vEnterStagger%/退$vExitStagger%）" : ""}',
      pushMs: pushMs,
      popMs: popMs,
      tabMs: tabMs,
      tabExitMs: tabExitMs,
      curveLabel:
          '退 ${_tuneExitCurveLabels[_tuneExitCurveIndex]} / 入 ${_tuneEnterCurveLabels[_tuneEnterCurveIndex]}',
      enterCurve: _tuneEnterCurves[_tuneEnterCurveIndex],
      opacityCurve: const Cubic(0.16, 0.88, 0.32, 1.0),
      exitCurve: _tuneExitCurves[_tuneExitCurveIndex],
      desktopDistance: _tuneEnterOffsetPx,
      narrowDistance: _tuneEnterOffsetPx * 1.15,
      enterScaleBegin: _tuneEnterScale,
      coverScaleEnd: _tuneExitScale,
      slotStart: _tuneEnterStart,
      staggerBudget: _tuneEnterStagger,
      slotSpan: (1.0 - _tuneEnterStart - _tuneEnterStagger).clamp(0.18, 0.85),
      halfPoint: 2.5,
    );
  }

  String _formatTunerParams() {
    return 'durationMs=${_tuneDurationMs.round()}, '
        'dir=${_tuneDirection.name}, '
        'vDistScale=${_tuneVerticalDistanceScale.toStringAsFixed(2)}, '
        'vStaggerScale=${_tuneVerticalStaggerScale.toStringAsFixed(2)} | '
        'exit[span=${(_tuneExitSpan * 100).round()}%, '
        'offset=${_tuneExitOffsetPx.round()}px, '
        'scale=${_tuneExitScale.toStringAsFixed(2)}, '
        'stagger=${(_tuneExitStagger * 100).round()}%, '
        'fade=${(_tuneExitFadeSpan * 100).round()}%, '
        'curve=${_tuneExitCurveLabels[_tuneExitCurveIndex]}] | '
        'enter[start=${(_tuneEnterStart * 100).round()}%, '
        'offset=${_tuneEnterOffsetPx.round()}px, '
        'scale=${_tuneEnterScale.toStringAsFixed(2)}, '
        'stagger=${(_tuneEnterStagger * 100).round()}%, '
        'fade=${(_tuneEnterFadeSpan * 100).round()}%, '
        'curve=${_tuneEnterCurveLabels[_tuneEnterCurveIndex]}]';
  }

  void _copyTunerParams() {
    final text = _formatTunerParams();
    Clipboard.setData(ClipboardData(text: text));
    showToast(context: context, text: '已复制当前退场/入场参数，可直接粘贴发给我');
  }

  void _resetTunerParams() {
    setState(() {
      _tuneDurationMs = 610;
      _tuneDirection = _TunerDirection.rightToLeft;
      _tuneVerticalDistanceScale = 0.42;
      _tuneVerticalStaggerScale = 0.60;
      _tuneExitSpan = 0.45;
      _tuneExitOffsetPx = 72;
      _tuneExitScale = 0.90;
      _tuneExitStagger = 0.20;
      _tuneExitFadeSpan = 0.85;
      _tuneExitCurveIndex = 0;
      _tuneEnterStart = 0.25;
      _tuneEnterOffsetPx = 128;
      _tuneEnterScale = 0.86;
      _tuneEnterStagger = 0.50;
      _tuneEnterFadeSpan = 0.60;
      _tuneEnterCurveIndex = 1;
    });
    _triggerRoundTrip();
  }

  void _cancelRoundTrip() {
    _roundTripToken++;
    _roundTripTimer?.cancel();
    _roundTripTimer = null;
  }

  /// 调参后自动来回播一次：A → B（退场+入场）→ 短暂停留 → B → A（退场+入场）
  void _triggerRoundTrip() {
    _cancelRoundTrip();
    _syncDurations();
    final token = _roundTripToken;
    setState(() => _lastAction = _GalleryAction.roundTrip);
    _routeController.forward(from: 0.0).whenComplete(() {
      if (!mounted || token != _roundTripToken) return;
      _roundTripTimer = Timer(const Duration(milliseconds: 280), () {
        if (!mounted || token != _roundTripToken) return;
        _syncDurations();
        _routeController.reverse(from: 1.0);
      });
    });
  }

  double get _speedScale => _slowMotion ? (1.0 / 0.35) : 1.0;

  Duration _scaledMs(int ms) =>
      Duration(milliseconds: (ms * _speedScale).round());

  @override
  void initState() {
    super.initState();
    _routeController = AnimationController(
      vsync: this,
      duration: _scaledMs(_spec.pushMs),
      reverseDuration: _scaledMs(_spec.popMs),
      value: 0.0,
    );
    _tabEnterController = AnimationController(
      vsync: this,
      duration: _scaledMs(_spec.tabMs),
      value: 1.0,
    );
    _tabExitController = AnimationController(
      vsync: this,
      duration: _scaledMs(_spec.tabExitMs),
      value: 0.0,
    );
  }

  @override
  void dispose() {
    _cancelRoundTrip();
    _routeController.dispose();
    _tabEnterController.dispose();
    _tabExitController.dispose();
    super.dispose();
  }

  void _syncDurations() {
    _routeController.duration = _scaledMs(_spec.pushMs);
    _routeController.reverseDuration = _scaledMs(_spec.popMs);
    _tabEnterController.duration = _scaledMs(_spec.tabMs);
    _tabExitController.duration = _scaledMs(_spec.tabExitMs);
  }

  void _triggerPush() {
    _cancelRoundTrip();
    _syncDurations();
    setState(() => _lastAction = _GalleryAction.push);
    _routeController.forward(from: 0.0);
  }

  void _triggerPop() {
    _cancelRoundTrip();
    _syncDurations();
    setState(() => _lastAction = _GalleryAction.pop);
    _routeController.reverse(from: 1.0);
  }

  void _triggerTab(int? targetIndex) {
    _cancelRoundTrip();
    _syncDurations();
    final next = targetIndex ?? ((_tabIndex + 1) % 3);
    if (next == _tabIndex && _routeController.value >= 0.99) {
      _tabEnterController.forward(from: 0.0);
      _tabExitController.forward(from: 0.0);
      return;
    }
    setState(() {
      _prevTabIndex = _tabIndex;
      _tabForward = next >= _tabIndex;
      _tabIndex = next;
      _lastAction = _GalleryAction.tab;
    });
    if (_routeController.value < 0.99) {
      _routeController.value = 1.0;
    }
    _tabEnterController.forward(from: 0.0);
    _tabExitController.forward(from: 0.0);
  }

  void _replayCurrent() {
    if (_scheme == TransitionScheme.liveTuner) {
      _triggerRoundTrip();
      return;
    }
    switch (_lastAction) {
      case _GalleryAction.roundTrip:
        _triggerRoundTrip();
      case _GalleryAction.push:
        _triggerPush();
      case _GalleryAction.pop:
        _triggerPop();
      case _GalleryAction.tab:
        _syncDurations();
        if (_routeController.value < 0.99) {
          _routeController.value = 1.0;
        }
        _tabEnterController.forward(from: 0.0);
        _tabExitController.forward(from: 0.0);
    }
  }

  void _onSelectScheme(TransitionScheme next) {
    if (_scheme == next) return;
    setState(() => _scheme = next);
    _replayCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final spec = _spec;
    final isNarrow = _viewport == TransitionViewportPreset.narrow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 控制条：方案、视口、倍速、动作触发
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CuSegment(
              options: TransitionScheme.values.map((s) => s.label).toList(),
              value: _scheme.index,
              onChanged: (i) => _onSelectScheme(TransitionScheme.values[i]),
            ),
            CuSegment(
              options: TransitionViewportPreset.values
                  .map((v) => v.label)
                  .toList(),
              value: _viewport.index,
              onChanged: (i) => setState(
                () => _viewport = TransitionViewportPreset.values[i],
              ),
            ),
            CuSegment(
              options: const ['1.0× 正常', '0.35× 慢放'],
              value: _slowMotion ? 1 : 0,
              onChanged: (i) => setState(() => _slowMotion = i == 1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_scheme == TransitionScheme.liveTuner)
              CuButton(
                label: '来回演示 (A⇄B)',
                icon: Icons.compare_arrows_rounded,
                kind: CuButtonKind.solid,
                onTap: _triggerRoundTrip,
              ),
            CuButton(
              label: '压入下一页 (Push)',
              icon: Icons.arrow_forward_rounded,
              kind: _scheme == TransitionScheme.liveTuner
                  ? CuButtonKind.plain
                  : CuButtonKind.solid,
              onTap: _triggerPush,
            ),
            CuButton(
              label: '返回上一页 (Pop)',
              icon: Icons.arrow_back_rounded,
              kind: CuButtonKind.plain,
              onTap: _triggerPop,
            ),
            CuButton(
              label: '切分项 (Tab)',
              icon: Icons.swap_horiz_rounded,
              kind: CuButtonKind.plain,
              onTap: () => _triggerTab(null),
            ),
            CuButton(
              label: '重播当前',
              icon: Icons.replay_rounded,
              kind: CuButtonKind.quiet,
              onTap: _replayCurrent,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 模拟预览框
        Center(
          child: Container(
            decoration: BoxDecoration(
              color: colors.pageBackground,
              borderRadius: BorderRadius.circular(AppRadius.panel),
              border: Border.all(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(size: _viewport.size),
                child: SizedBox(
                  width: _viewport.size.width,
                  height: _viewport.size.height,
                  child: _buildPreviewStage(context, spec, isNarrow),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 参数卡片
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CuBadge(label: _scheme.label, tone: CuBadgeTone.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      spec.tagline,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.itemPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  _paramChip(
                    colors,
                    '时长',
                    'Push ${spec.pushMs}ms / Pop ${spec.popMs}ms / Tab ${spec.tabMs}ms',
                  ),
                  _paramChip(colors, '曲线', spec.curveLabel),
                  _paramChip(colors, '机制', spec.motionSummary),
                ],
              ),
              if (_scheme == TransitionScheme.liveTuner) ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: colors.border),
                const SizedBox(height: 12),
                _buildLiveTunerPanel(colors),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveTunerPanel(AppColors colors) {
    final totalMs = _tuneDurationMs.round();
    final exitMs = (totalMs * _tuneExitSpan).round();
    final enterMs = (totalMs * (1.0 - _tuneEnterStart)).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        // 1. 顶部全局条：方向选择 + 复制/重置
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CuSegment(
              options: _TunerDirection.values.map((d) => d.label).toList(),
              value: _tuneDirection.index,
              onChanged: (i) {
                setState(() => _tuneDirection = _TunerDirection.values[i]);
                _triggerRoundTrip();
              },
            ),
            CuButton(
              label: '复制参数',
              icon: Icons.copy_rounded,
              kind: CuButtonKind.solid,
              onTap: _copyTunerParams,
            ),
            CuButton(
              label: '恢复默认',
              icon: Icons.restart_alt_rounded,
              kind: CuButtonKind.quiet,
              onTap: _resetTunerParams,
            ),
          ],
        ),

        // 2. 总时长 + 方向倍率（横向 100% vs 纵向按独立倍率收敛）+ 可视时间轴
        _buildSliderRow(
          colors,
          label: '路由总时长（错峰按收敛曲线落在区间内，组件增多不拉长总时长）',
          valueText: '$totalMs ms',
          value: _tuneDurationMs,
          min: 120,
          max: 1500,
          unit: 'ms',
          onChanged: (v) => setState(() => _tuneDurationMs = v),
        ),
        _buildSliderRow(
          colors,
          label:
              '纵向位移倍率（横向 ${_tuneEnterOffsetPx.round()}/${_tuneExitOffsetPx.round()}px → 纵向 ${(_tuneEnterOffsetPx * _tuneVerticalDistanceScale).round()}/${(_tuneExitOffsetPx * _tuneVerticalDistanceScale).round()}px）',
          valueText: '${(_tuneVerticalDistanceScale * 100).round()}%',
          value: _tuneVerticalDistanceScale * 100,
          min: 15,
          max: 100,
          unit: '%',
          onChanged: (v) =>
              setState(() => _tuneVerticalDistanceScale = v / 100),
        ),
        _buildSliderRow(
          colors,
          label:
              '纵向错峰倍率（横向入 ${(_tuneEnterStagger * 100).round()}% / 退 ${(_tuneExitStagger * 100).round()}% → 纵向 ${(_tuneEnterStagger * _tuneVerticalStaggerScale * 100).round()}% / ${(_tuneExitStagger * _tuneVerticalStaggerScale * 100).round()}%）',
          valueText: '${(_tuneVerticalStaggerScale * 100).round()}%',
          value: _tuneVerticalStaggerScale * 100,
          min: 15,
          max: 100,
          unit: '%',
          onChanged: (v) =>
              setState(() => _tuneVerticalStaggerScale = v / 100),
        ),
        _buildTimelineBar(colors, totalMs: totalMs),

        // 3. 左右对称两张卡片：退场终末态 vs 入场起始态（逐行同高对应）
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 600;
            final exitCard = _buildPhaseCard(
              colors,
              badge: '退场终末态 · Exit',
              badgeTone: CuBadgeTone.warning,
              subtitle: '0% → ${(_tuneExitSpan * 100).round()}%（$exitMs ms）',
              rows: [
                _buildSliderRow(
                  colors,
                  label: '退场结束点（exitSpan）',
                  valueText: '${(_tuneExitSpan * 100).round()}%',
                  value: _tuneExitSpan * 100,
                  min: 5,
                  max: 100,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneExitSpan = v / 100),
                ),
                _buildSliderRow(
                  colors,
                  label: '退场位移终点',
                  valueText: '${_tuneExitOffsetPx.round()} px',
                  value: _tuneExitOffsetPx,
                  min: 0,
                  max: 360,
                  unit: 'px',
                  onChanged: (v) => setState(() => _tuneExitOffsetPx = v),
                ),
                _buildSliderRow(
                  colors,
                  label: '退场缩放终点',
                  valueText: '1.00 → ${_tuneExitScale.toStringAsFixed(2)}',
                  value: _tuneExitScale,
                  min: 0.50,
                  max: 1.30,
                  decimalPlaces: 2,
                  onChanged: (v) => setState(() => _tuneExitScale = v),
                ),
                _buildSliderRow(
                  colors,
                  label: '退场错峰预算（逐槽离开）',
                  valueText: '${(_tuneExitStagger * 100).round()}%',
                  value: _tuneExitStagger * 100,
                  min: 0,
                  max: 70,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneExitStagger = v / 100),
                ),
                _buildSliderRow(
                  colors,
                  label: '退场淡出占比',
                  valueText: '${(_tuneExitFadeSpan * 100).round()}%',
                  value: _tuneExitFadeSpan * 100,
                  min: 20,
                  max: 100,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneExitFadeSpan = v / 100),
                ),
                _buildCurvePickerRow(
                  colors,
                  label: '退场曲线',
                  options: _tuneExitCurveLabels,
                  value: _tuneExitCurveIndex,
                  onChanged: (i) {
                    setState(() => _tuneExitCurveIndex = i);
                    _triggerRoundTrip();
                  },
                ),
              ],
            );

            final enterCard = _buildPhaseCard(
              colors,
              badge: '入场起始态 · Enter',
              badgeTone: CuBadgeTone.accent,
              subtitle:
                  '${(_tuneEnterStart * 100).round()}% → 100%（$enterMs ms）',
              rows: [
                _buildSliderRow(
                  colors,
                  label: '入场起跑点（enterStart）',
                  valueText: '${(_tuneEnterStart * 100).round()}%',
                  value: _tuneEnterStart * 100,
                  min: 0,
                  max: 90,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneEnterStart = v / 100),
                ),
                _buildSliderRow(
                  colors,
                  label: '入场位移起点',
                  valueText: '${_tuneEnterOffsetPx.round()} px',
                  value: _tuneEnterOffsetPx,
                  min: 0,
                  max: 360,
                  unit: 'px',
                  onChanged: (v) => setState(() => _tuneEnterOffsetPx = v),
                ),
                _buildSliderRow(
                  colors,
                  label: '入场缩放起点',
                  valueText: '${_tuneEnterScale.toStringAsFixed(2)} → 1.00',
                  value: _tuneEnterScale,
                  min: 0.50,
                  max: 1.25,
                  decimalPlaces: 2,
                  onChanged: (v) => setState(() => _tuneEnterScale = v),
                ),
                _buildSliderRow(
                  colors,
                  label: '入场错峰预算（逐槽到达）',
                  valueText: '${(_tuneEnterStagger * 100).round()}%',
                  value: _tuneEnterStagger * 100,
                  min: 0,
                  max: 70,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneEnterStagger = v / 100),
                ),
                _buildSliderRow(
                  colors,
                  label: '入场淡入占比',
                  valueText: '${(_tuneEnterFadeSpan * 100).round()}%',
                  value: _tuneEnterFadeSpan * 100,
                  min: 20,
                  max: 100,
                  unit: '%',
                  onChanged: (v) => setState(() => _tuneEnterFadeSpan = v / 100),
                ),
                _buildCurvePickerRow(
                  colors,
                  label: '入场曲线',
                  options: _tuneEnterCurveLabels,
                  value: _tuneEnterCurveIndex,
                  onChanged: (i) {
                    setState(() => _tuneEnterCurveIndex = i);
                    _triggerRoundTrip();
                  },
                ),
              ],
            );

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: exitCard),
                  const SizedBox(width: 12),
                  Expanded(child: enterCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [exitCard, enterCard],
            );
          },
        ),
      ],
    );
  }

  Widget _buildPhaseCard(
    AppColors colors, {
    required String badge,
    required CuBadgeTone badgeTone,
    required String subtitle,
    required List<Widget> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.pageBackground,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            children: [
              CuBadge(label: badge, tone: badgeTone),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subtitle,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.itemSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Divider(height: 1, color: colors.border),
          ...rows,
        ],
      ),
    );
  }

  Widget _buildCurvePickerRow(
    AppColors colors, {
    required String label,
    required List<String> options,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: colors.itemSecondary),
        ),
        CuSegment(options: options, value: value, onChanged: onChanged),
      ],
    );
  }

  /// 可视时间线：按 0% ~ 100% 划出退场区、空档/重叠区、入场区与实时播放指针
  Widget _buildTimelineBar(AppColors colors, {required int totalMs}) {
    final exitEnd = _tuneExitSpan.clamp(0.05, 1.0);
    final enterStart = _tuneEnterStart.clamp(0.0, 0.95);
    final gap = enterStart - exitEnd;
    final relationText = gap > 0.005
        ? '先退后进 · 空档 ${(gap * totalMs).round()} ms'
        : gap < -0.005
        ? '交叉重叠 · ${(-gap * totalMs).round()} ms'
        : '无缝衔接 · 0 ms';

    return AnimatedBuilder(
      animation: _routeController,
      builder: (context, _) {
        final isReversing = _routeController.status == AnimationStatus.reverse;
        final playhead = isReversing
            ? (1.0 - _routeController.value)
            : _routeController.value;

        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: colors.pageBackground,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Row(
                children: [
                  Text(
                    '时间轴划分（0 → $totalMs ms）',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.itemPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    relationText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: gap >= 0
                          ? colors.interactive
                          : colors.itemSecondary,
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth.clamp(1.0, double.infinity);
                  final exitW = (w * exitEnd).clamp(4.0, w);
                  final enterLeft = (w * enterStart).clamp(0.0, w - 4.0);
                  final enterW = (w - enterLeft).clamp(4.0, w);
                  final overlapLeft = math.min(exitW, enterLeft);
                  final overlapW = (exitW - enterLeft).abs();
                  final playX = (w * playhead).clamp(0.0, w);

                  return SizedBox(
                    height: 36,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 底层轨道横线
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 16,
                          height: 4,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        // 空档 / 重叠标记带
                        if (overlapW > 1)
                          Positioned(
                            left: overlapLeft,
                            top: 8,
                            width: overlapW,
                            height: 20,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: gap < 0
                                    ? colors.interactive.withValues(alpha: 0.14)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: gap < 0
                                      ? colors.interactive.withValues(
                                          alpha: 0.45,
                                        )
                                      : colors.border,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        // 退场区间色带（上轨）
                        Positioned(
                          left: 0,
                          top: 4,
                          width: exitW,
                          height: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.warning.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                child: Text(
                                  '退 ${(exitEnd * totalMs).round()}ms',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 入场区间色带（下轨）
                        Positioned(
                          left: enterLeft,
                          top: 20,
                          width: enterW,
                          height: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.interactive.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                child: Text(
                                  '入 ${((1.0 - enterStart) * totalMs).round()}ms',
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: colors.itemPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 实时播放指针
                        if (_routeController.isAnimating ||
                            (playhead > 0.001 && playhead < 0.999))
                          Positioned(
                            left: (playX - 1).clamp(0.0, w - 2),
                            top: 0,
                            bottom: 0,
                            width: 2,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.itemPrimary,
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              Row(
                children: [
                  Text(
                    '0%',
                    style: TextStyle(fontSize: 10, color: colors.itemSecondary.withValues(alpha: 0.72)),
                  ),
                  const Spacer(),
                  Text(
                    '退止 ${(exitEnd * 100).round()}% · 入起 ${(enterStart * 100).round()}%',
                    style: TextStyle(fontSize: 10, color: colors.itemSecondary),
                  ),
                  const Spacer(),
                  Text(
                    '100%',
                    style: TextStyle(fontSize: 10, color: colors.itemSecondary.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSliderRow(
    AppColors colors, {
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    int decimalPlaces = 0,
    String? unit,
    required ValueChanged<double> onChanged,
  }) {
    final span = (max - min).abs() < 1e-6 ? 1.0 : (max - min);
    final normalized = ((value - min) / span).clamp(0.0, 1.0);
    final suffix = unit == null ? '' : ' $unit';
    final minLabel = decimalPlaces > 0
        ? '${min.toStringAsFixed(decimalPlaces)}$suffix'
        : '${min.round()}$suffix';
    final maxLabel = decimalPlaces > 0
        ? '${max.toStringAsFixed(decimalPlaces)}$suffix'
        : '${max.round()}$suffix';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 12, color: colors.itemSecondary),
              ),
            ),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.itemPrimary,
              ),
            ),
          ],
        ),
        CuSlider(
          value: normalized,
          min: min,
          max: max,
          decimalPlaces: decimalPlaces,
          unit: unit,
          minLabel: minLabel,
          maxLabel: maxLabel,
          onChanged: (norm) => onChanged(min + norm.clamp(0.0, 1.0) * span),
          onChangeEnd: (_) => _replayCurrent(),
        ),
      ],
    );
  }

  Widget _paramChip(AppColors colors, String key, String value) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$key：',
            style: TextStyle(fontSize: 11, color: colors.itemSecondary),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.itemPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewStage(
    BuildContext context,
    _TransitionSpec spec,
    bool isNarrow,
  ) {
    final colors = AppColors.of(context);
    final disabled = MediaQuery.disableAnimationsOf(context);
    final distance = isNarrow ? spec.narrowDistance : spec.desktopDistance;

    if (_scheme == TransitionScheme.liveTuner) {
      return _buildLiveTunerStage(
        colors: colors,
        spec: spec,
        isNarrow: isNarrow,
        disabled: disabled,
      );
    }

    return AnimatedBuilder(
      animation: _routeController,
      builder: (context, _) {
        final t = _routeController.value;
        final isReversing = _routeController.status == AnimationStatus.reverse;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 页 1：版本选择页（当 t < 1.0 时可见）
            if (t < 0.999)
              _buildUnderlayPage(
                colors: colors,
                spec: spec,
                t: t,
                isReversing: isReversing,
                distance: distance,
                disabled: disabled,
                child: _buildVersionSelectMock(colors, isNarrow),
              ),

            // 页 2：版本设置页（当 t > 0.001 时可见）
            if (t > 0.001)
              _buildOverlayPage(
                colors: colors,
                spec: spec,
                t: t,
                isReversing: isReversing,
                distance: distance,
                disabled: disabled,
                child: _buildVersionSettingMock(
                  colors,
                  spec,
                  isNarrow,
                  distance,
                  disabled,
                ),
              ),
          ],
        );
      },
    );
  }

  /// 调参台专用纯骨架舞台：无任何具体文字，A / B 两套抽象骨架页各自带 5 个独立错峰槽位，
  /// 正向（A→B）与反向（B→A）均完整演示退场错峰 + 入场错峰 + 多方向位移/缩放。
  Widget _buildLiveTunerStage({
    required AppColors colors,
    required _TransitionSpec spec,
    required bool isNarrow,
    required bool disabled,
  }) {
    final unit = _tuneDirection.enterUnit;
    final exitCurve = _tuneExitCurves[_tuneExitCurveIndex];
    final enterCurve = _tuneEnterCurves[_tuneEnterCurveIndex];
    final narrowBoost = isNarrow ? 1.15 : 1.0;

    return AnimatedBuilder(
      animation: _routeController,
      builder: (context, _) {
        final t = _routeController.value;
        final isReversing = _routeController.status == AnimationStatus.reverse;
        // 统一进度 timelineT：正向 0→1（A 退、B 入）；反向 0→1（B 退、A 入）
        final timelineT = isReversing ? (1.0 - t) : t;
        final showA = !isReversing ? (t < 0.999) : (t < 0.999 || timelineT > 0);
        final showB = !isReversing ? (t > 0.001) : (t > 0.001);

        // 正向时：A 向 -unit 退场，B 从 +unit 入场；反向时对称取反
        final exitDir = isReversing ? unit : -unit;
        final enterDir = isReversing ? -unit : unit;

        return ColoredBox(
          color: colors.pageBackground,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (showA)
                _buildSkeletonPageA(
                  colors: colors,
                  isNarrow: isNarrow,
                  slotWrap: (slot, child) {
                    if (disabled || (!isReversing && t <= 0.0001)) return child;
                    if (!isReversing) {
                      return _applyTunerExitSlot(
                        slot: slot,
                        timelineT: timelineT,
                        dir: exitDir,
                        offsetPx: _tuneExitOffsetPx * narrowBoost,
                        exitCurve: exitCurve,
                        child: child,
                      );
                    }
                    return _applyTunerEnterSlot(
                      slot: slot,
                      timelineT: timelineT,
                      dir: enterDir,
                      offsetPx: _tuneEnterOffsetPx * narrowBoost,
                      enterCurve: enterCurve,
                      opacityCurve: spec.opacityCurve,
                      child: child,
                    );
                  },
                ),
              if (showB)
                _buildSkeletonPageB(
                  colors: colors,
                  isNarrow: isNarrow,
                  slotWrap: (slot, child) {
                    if (disabled || (!isReversing && t >= 0.9999)) return child;
                    if (!isReversing) {
                      return _applyTunerEnterSlot(
                        slot: slot,
                        timelineT: timelineT,
                        dir: enterDir,
                        offsetPx: _tuneEnterOffsetPx * narrowBoost,
                        enterCurve: enterCurve,
                        opacityCurve: spec.opacityCurve,
                        child: child,
                      );
                    }
                    return _applyTunerExitSlot(
                      slot: slot,
                      timelineT: timelineT,
                      dir: exitDir,
                      offsetPx: _tuneExitOffsetPx * narrowBoost,
                      exitCurve: exitCurve,
                      child: child,
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  /// 单个骨架槽位的退场变换（在 0 .. _tuneExitSpan 内按 _tuneExitStagger 收敛错峰离场）
  Widget _applyTunerExitSlot({
    required int slot,
    required double timelineT,
    required Offset dir,
    required double offsetPx,
    required Curve exitCurve,
    required Widget child,
  }) {
    final totalExit = _tuneExitSpan.clamp(0.05, 1.0);
    final isVertical = dir.dy.abs() > dir.dx.abs();
    final effectiveStagger = isVertical
        ? _tuneExitStagger * _tuneVerticalStaggerScale
        : _tuneExitStagger;
    final staggerSpan = totalExit * effectiveStagger.clamp(0.0, 0.75);
    final ratio = slot == 0 ? 0.0 : slot / (slot + 2.2);
    final slotBegin = (staggerSpan * ratio).clamp(0.0, totalExit - 0.03);
    final slotEnd = totalExit;
    final p = _evalInterval(timelineT, slotBegin, slotEnd, exitCurve);
    final fadeEnd = (slotBegin + (slotEnd - slotBegin) * _tuneExitFadeSpan)
        .clamp(slotBegin + 0.02, slotEnd);
    final fadeP = _evalInterval(timelineT, slotBegin, fadeEnd, exitCurve);
    final op = (1.0 - fadeP).clamp(0.0, 1.0);
    if (op <= 0.001) {
      return IgnorePointer(child: Opacity(opacity: 0.0, child: child));
    }
    final dx = dir.dx * offsetPx * p;
    final dy = dir.dy * offsetPx * _tuneVerticalDistanceScale * p;
    final scale = 1.0 + (_tuneExitScale - 1.0) * p;
    return IgnorePointer(
      ignoring: timelineT > 0.01,
      child: Opacity(
        opacity: op,
        child: Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(scale: scale, child: child),
        ),
      ),
    );
  }

  /// 单个骨架槽位的入场变换（等待至 _tuneEnterStart 后按 _tuneEnterStagger 收敛错峰到达）
  Widget _applyTunerEnterSlot({
    required int slot,
    required double timelineT,
    required Offset dir,
    required double offsetPx,
    required Curve enterCurve,
    required Curve opacityCurve,
    required Widget child,
  }) {
    final start = _tuneEnterStart.clamp(0.0, 0.92);
    final available = (1.0 - start).clamp(0.08, 1.0);
    final isVertical = dir.dy.abs() > dir.dx.abs();
    final effectiveStagger = isVertical
        ? _tuneEnterStagger * _tuneVerticalStaggerScale
        : _tuneEnterStagger;
    final staggerSpan = available * effectiveStagger.clamp(0.0, 0.75);
    final ratio = slot == 0 ? 0.0 : slot / (slot + 2.2);
    final slotBegin = (start + staggerSpan * ratio).clamp(start, 0.96);
    const slotEnd = 1.0;

    if (timelineT <= slotBegin) {
      return IgnorePointer(child: Opacity(opacity: 0.0, child: child));
    }
    final p = _evalInterval(timelineT, slotBegin, slotEnd, enterCurve);
    final fadeEnd = (slotBegin + (slotEnd - slotBegin) * _tuneEnterFadeSpan)
        .clamp(slotBegin + 0.02, 1.0);
    final op = _evalInterval(
      timelineT,
      slotBegin,
      fadeEnd,
      opacityCurve,
    ).clamp(0.0, 1.0);
    final dx = dir.dx * offsetPx * (1.0 - p);
    final dy = dir.dy * offsetPx * _tuneVerticalDistanceScale * (1.0 - p);
    final scale = _tuneEnterScale + (1.0 - _tuneEnterScale) * p;
    return Opacity(
      opacity: op,
      child: Transform.translate(
        offset: Offset(dx, dy),
        child: Transform.scale(scale: scale, child: child),
      ),
    );
  }

  Widget _skelBlock(
    Color color, {
    double? width,
    required double height,
    double radius = 6,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  Widget _skelCard(
    AppColors colors, {
    required Widget child,
    Color? accentBorder,
    double padding = 12,
  }) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: accentBorder ?? colors.border),
      ),
      child: child,
    );
  }

  /// 骨架页 A（无任何文字）：顶栏 + 主横幅 + 双格指标卡 + 两条列表行（共 5 槽）
  Widget _buildSkeletonPageA({
    required AppColors colors,
    required bool isNarrow,
    required Widget Function(int slot, Widget child) slotWrap,
  }) {
    final barPrimary = colors.itemSecondary.withValues(alpha: 0.72).withValues(alpha: 0.42);
    final barMuted = colors.itemSecondary.withValues(alpha: 0.72).withValues(alpha: 0.22);
    final accent = colors.interactive.withValues(alpha: 0.72);
    final pad = isNarrow ? 14.0 : 18.0;

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          slotWrap(
            0,
            _skelCard(
              colors,
              padding: 10,
              child: Row(
                spacing: 10,
                children: [
                  _skelBlock(accent, width: 28, height: 28, radius: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        _skelBlock(barPrimary, width: 120, height: 10),
                        _skelBlock(barMuted, width: 76, height: 7),
                      ],
                    ),
                  ),
                  _skelBlock(barMuted, width: 46, height: 22, radius: 11),
                ],
              ),
            ),
          ),
          slotWrap(
            1,
            _skelCard(
              colors,
              accentBorder: colors.interactive.withValues(alpha: 0.55),
              child: Row(
                spacing: 12,
                children: [
                  _skelBlock(accent, width: 5, height: 54, radius: 3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        _skelBlock(barPrimary, width: 150, height: 12),
                        _skelBlock(barMuted, width: double.infinity, height: 8),
                        _skelBlock(barMuted, width: 110, height: 8),
                      ],
                    ),
                  ),
                  _skelBlock(accent, width: 58, height: 32, radius: 8),
                ],
              ),
            ),
          ),
          slotWrap(
            2,
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: _skelCard(
                    colors,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        _skelBlock(barMuted, width: 56, height: 8),
                        _skelBlock(barPrimary, width: 92, height: 14),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _skelCard(
                    colors,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        _skelBlock(barMuted, width: 64, height: 8),
                        _skelBlock(accent, width: 78, height: 14),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          slotWrap(
            3,
            _skelCard(
              colors,
              padding: 10,
              child: Row(
                spacing: 10,
                children: [
                  _skelBlock(barMuted, width: 22, height: 22, radius: 6),
                  Expanded(child: _skelBlock(barPrimary, height: 10)),
                  _skelBlock(barMuted, width: 42, height: 10),
                ],
              ),
            ),
          ),
          Expanded(
            child: slotWrap(
              4,
              _skelCard(
                colors,
                padding: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    _skelBlock(barPrimary, width: 140, height: 10),
                    _skelBlock(barMuted, width: double.infinity, height: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 骨架页 B（无任何文字）：三段胶囊 + 三列瓷砖 + 主内容双栏 + 底部条（共 5 槽）
  Widget _buildSkeletonPageB({
    required AppColors colors,
    required bool isNarrow,
    required Widget Function(int slot, Widget child) slotWrap,
  }) {
    final barPrimary = colors.itemSecondary.withValues(alpha: 0.72).withValues(alpha: 0.42);
    final barMuted = colors.itemSecondary.withValues(alpha: 0.72).withValues(alpha: 0.22);
    final accent = colors.warning.withValues(alpha: 0.78);
    final copper = colors.interactive.withValues(alpha: 0.65);
    final pad = isNarrow ? 14.0 : 18.0;

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          slotWrap(
            0,
            Row(
              spacing: 8,
              children: [
                _skelBlock(accent, width: 32, height: 28, radius: 8),
                Expanded(
                  child: _skelBlock(barPrimary, height: 28, radius: 8),
                ),
                _skelBlock(barMuted, width: 64, height: 28, radius: 8),
              ],
            ),
          ),
          slotWrap(
            1,
            Row(
              spacing: 8,
              children: [
                Expanded(child: _skelBlock(copper, height: 26, radius: 13)),
                Expanded(child: _skelBlock(barMuted, height: 26, radius: 13)),
                Expanded(child: _skelBlock(barMuted, height: 26, radius: 13)),
              ],
            ),
          ),
          slotWrap(
            2,
            Row(
              spacing: 10,
              children: [
                for (int i = 0; i < 3; i++)
                  Expanded(
                    child: _skelCard(
                      colors,
                      padding: 10,
                      accentBorder: i == 1
                          ? accent.withValues(alpha: 0.6)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          _skelBlock(
                            i == 1 ? accent : barMuted,
                            width: 24,
                            height: 24,
                            radius: 6,
                          ),
                          _skelBlock(barPrimary, height: 9),
                          _skelBlock(barMuted, width: 42, height: 7),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: slotWrap(
              3,
              _skelCard(
                colors,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Row(
                      spacing: 10,
                      children: [
                        _skelBlock(barPrimary, width: 110, height: 11),
                        const Spacer(),
                        _skelBlock(copper, width: 44, height: 18, radius: 9),
                      ],
                    ),
                    _skelBlock(barMuted, width: double.infinity, height: 8),
                    _skelBlock(barMuted, width: 180, height: 8),
                  ],
                ),
              ),
            ),
          ),
          slotWrap(
            4,
            _skelCard(
              colors,
              padding: 10,
              child: Row(
                spacing: 10,
                children: [
                  Expanded(child: _skelBlock(barMuted, height: 10)),
                  _skelBlock(accent, width: 72, height: 26, radius: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _evalInterval(double t, double begin, double end, Curve curve) {
    if (t <= begin) return 0.0;
    if (t >= end) return 1.0;
    final linear = ((t - begin) / (end - begin)).clamp(0.0, 1.0);
    return curve.transform(linear).clamp(-0.15, 1.15);
  }

  double _slotStartFor(int slot, _TransitionSpec spec) {
    final ratio = slot == 0 ? 0.0 : slot / (slot + spec.halfPoint);
    return (spec.slotStart + spec.staggerBudget * ratio).clamp(
      0.0,
      1.0 - spec.slotSpan,
    );
  }

  Widget _buildUnderlayPage({
    required AppColors colors,
    required _TransitionSpec spec,
    required double t,
    required bool isReversing,
    required double distance,
    required bool disabled,
    required Widget child,
  }) {
    if (disabled || t <= 0.0) return child;

    final viewportWidth = _viewport.size.width;
    final p = isReversing
        ? 1.0 - spec.enterCurve.transform(1.0 - t)
        : spec.enterCurve.transform(t);

    switch (_scheme) {
      case TransitionScheme.liveTuner:
        // 调参台：旧页在 0.._tuneExitSpan 先退场（位移 + 缩放 + 淡出）；Pop 时等新页退完再入场
        if (isReversing) {
          final revT = 1.0 - t;
          final reenter = _evalInterval(
            revT,
            _tuneEnterStart,
            1.0,
            spec.enterCurve,
          );
          final opEnd = (_tuneEnterStart + (1.0 - _tuneEnterStart) * 0.60)
              .clamp(_tuneEnterStart + 0.05, 1.0);
          final op = _evalInterval(
            revT,
            _tuneEnterStart,
            opEnd,
            spec.opacityCurve,
          ).clamp(0.0, 1.0);
          final dx = -distance * 0.55 * (1.0 - reenter);
          final scale = _tuneExitScale + (1.0 - _tuneExitScale) * reenter;
          return IgnorePointer(
            ignoring: t > 0.01,
            child: Opacity(
              opacity: op,
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          );
        }
        final exitP = _evalInterval(t, 0.0, _tuneExitSpan, spec.exitCurve);
        final exitOp = (1.0 - exitP).clamp(0.0, 1.0);
        final exitDx = -distance * 0.55 * exitP;
        final exitScale = 1.0 + (_tuneExitScale - 1.0) * exitP;
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Opacity(
            opacity: exitOp,
            child: Transform.translate(
              offset: Offset(exitDx, 0),
              child: Transform.scale(scale: exitScale, child: child),
            ),
          ),
        );

      case TransitionScheme.parallaxDeck:
        // A 铜轨滑幕：旧页以 0.26× 视差慢速左退 + 微缩 + 柔和压暗遮罩（无透明鬼影）
        final dx = -viewportWidth * 0.26 * p;
        final scale = 1.0 - 0.04 * p;
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.scale(
              scale: scale,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  ColoredBox(
                    color: colors.barrier.withValues(alpha: 0.35 * p),
                  ),
                ],
              ),
            ),
          ),
        );

      case TransitionScheme.sharedAxisZ:
        // B 聚焦景深：纯前后 Z 轴（零左右晃动），Push 时旧页迎面微放穿过、Pop 时退回聚焦
        final zProgress = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.14, 0.90, spec.enterCurve)
            : _evalInterval(t, 0.0, 0.56, spec.exitCurve);
        final op = isReversing
            ? _evalInterval(1.0 - t, 0.18, 0.80, spec.opacityCurve)
            : 1.0 - _evalInterval(t, 0.0, 0.48, spec.exitCurve);
        final scale = 1.0 + 0.07 * zProgress;
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Opacity(
            opacity: op.clamp(0.0, 1.0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );

      case TransitionScheme.verticalRise:
        // C 升台展卷：旧页原地微缩沉降淡出（无横向位移）
        final vProgress = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.12, 0.88, spec.enterCurve)
            : _evalInterval(t, 0.0, 0.52, spec.exitCurve);
        final op = isReversing
            ? _evalInterval(1.0 - t, 0.16, 0.80, spec.opacityCurve)
            : 1.0 - _evalInterval(t, 0.0, 0.46, spec.exitCurve);
        final scale = 1.0 - 0.05 * vProgress;
        final dy = -12.0 * vProgress;
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Opacity(
            opacity: op.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );

      case TransitionScheme.clipCurtain:
        // D 幕布裁切：旧页微退 + 轻压暗，等待新页幕布扫过
        final dx = -24.0 * p;
        final scale = 1.0 - 0.03 * p;
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.scale(
              scale: scale,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  ColoredBox(
                    color: colors.barrier.withValues(alpha: 0.28 * p),
                  ),
                ],
              ),
            ),
          ),
        );

      case TransitionScheme.staggerChoreography:
        // E 舞台编排：旧页快速轻左退淡出，为新页各卡片波次腾出舞台
        final sProgress = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.18, 0.90, spec.enterCurve)
            : _evalInterval(t, 0.0, 0.42, spec.exitCurve);
        final op = isReversing
            ? _evalInterval(1.0 - t, 0.22, 0.85, spec.opacityCurve)
            : 1.0 - _evalInterval(t, 0.0, 0.36, spec.exitCurve);
        return IgnorePointer(
          ignoring: t > 0.01,
          child: Opacity(
            opacity: op.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(-28.0 * sProgress, 0),
              child: child,
            ),
          ),
        );
    }
  }

  Widget _buildOverlayPage({
    required AppColors colors,
    required _TransitionSpec spec,
    required double t,
    required bool isReversing,
    required double distance,
    required bool disabled,
    required Widget child,
  }) {
    if (disabled || t >= 1.0) return child;

    final viewportWidth = _viewport.size.width;
    final p = isReversing
        ? 1.0 - spec.enterCurve.transform(1.0 - t)
        : spec.enterCurve.transform(t);

    switch (_scheme) {
      case TransitionScheme.liveTuner:
        // 调参台：新页等待至 _tuneEnterStart 后再带偏移 + 缩放进场；Pop 时在 0.._tuneExitSpan 先退场
        if (isReversing) {
          final revT = 1.0 - t;
          final exitP = _evalInterval(revT, 0.0, _tuneExitSpan, spec.exitCurve);
          final exitOp = (1.0 - exitP).clamp(0.0, 1.0);
          final exitDx = distance * exitP;
          final exitScale = 1.0 - (1.0 - _tuneEnterScale) * exitP;
          return IgnorePointer(
            ignoring: exitOp <= 0.01,
            child: Opacity(
              opacity: exitOp,
              child: Transform.translate(
                offset: Offset(exitDx, 0),
                child: Transform.scale(scale: exitScale, child: child),
              ),
            ),
          );
        }
        if (t <= _tuneEnterStart) {
          return IgnorePointer(child: Opacity(opacity: 0.0, child: child));
        }
        final enterP = _evalInterval(
          t,
          _tuneEnterStart,
          1.0,
          spec.enterCurve,
        );
        final opEnd = (_tuneEnterStart + (1.0 - _tuneEnterStart) * 0.55)
            .clamp(_tuneEnterStart + 0.05, 1.0);
        final enterOp = _evalInterval(
          t,
          _tuneEnterStart,
          opEnd,
          spec.opacityCurve,
        ).clamp(0.0, 1.0);
        final enterDx = distance * (1.0 - enterP);
        final enterScale = _tuneEnterScale + (1.0 - _tuneEnterScale) * enterP;
        return Opacity(
          opacity: enterOp,
          child: Transform.translate(
            offset: Offset(enterDx, 0),
            child: Transform.scale(scale: enterScale, child: child),
          ),
        );

      case TransitionScheme.parallaxDeck:
        // A 铜轨滑幕：实心整屏从右侧推入 + 左侧层叠柔和投影（绝不半透明）
        final dx = viewportWidth * (1.0 - p);
        final shadowAlpha = (1.0 - (p - 0.85).clamp(0.0, 0.15) / 0.15)
            .clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(dx, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.pageBackground,
              boxShadow: [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: 0.42 * shadowAlpha),
                  blurRadius: 24,
                  offset: const Offset(-6, 0),
                ),
              ],
            ),
            child: child,
          ),
        );

      case TransitionScheme.sharedAxisZ:
        // B 聚焦景深：新页纯前后放大浮现（0.88 → 1.0），无水平晃动
        final zProgress = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.0, 0.72, spec.exitCurve)
            : _evalInterval(t, 0.06, 0.94, spec.enterCurve);
        final op = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.0, 0.62, spec.exitCurve)
            : _evalInterval(t, 0.06, 0.56, spec.opacityCurve);
        final scale = 0.88 + 0.12 * zProgress;
        return Opacity(
          opacity: op.clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );

      case TransitionScheme.verticalRise:
        // C 升台展卷：新页自下而上（+56/+76px）轻缩放升起
        final vProgress = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.0, 0.74, spec.exitCurve)
            : _evalInterval(t, 0.04, 0.94, spec.enterCurve);
        final op = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.0, 0.60, spec.exitCurve)
            : _evalInterval(t, 0.02, 0.48, spec.opacityCurve);
        final dy = distance * (1.0 - vProgress);
        final scale = 0.96 + 0.04 * vProgress;
        return Opacity(
          opacity: op.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(scale: scale, child: child),
          ),
        );

      case TransitionScheme.clipCurtain:
        // D 幕布裁切：右侧拉开 ClipRect 幕布 + 内部轻惯性跟随 + 前沿 2px 铜色微光边
        final reveal = p.clamp(0.0, 1.0);
        final innerDx = distance * (1.0 - reveal);
        final edgeGlow = math.sin(reveal * math.pi).clamp(0.0, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              clipper: _CurtainClipper(progress: reveal, fromRight: true),
              child: Transform.translate(
                offset: Offset(innerDx, 0),
                child: child,
              ),
            ),
            if (edgeGlow > 0.02)
              Positioned(
                left: viewportWidth * (1.0 - reveal) - 1,
                top: 0,
                bottom: 0,
                width: 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.interactive.withValues(
                        alpha: 0.75 * edgeGlow,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.interactive.withValues(
                            alpha: 0.45 * edgeGlow,
                          ),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );

      case TransitionScheme.staggerChoreography:
        // E 舞台编排：底面纯平滑淡入（零位移），所有动势完全由内部 _stagedSlot 卡片错峰承接
        final bgOp = isReversing
            ? 1.0 - _evalInterval(1.0 - t, 0.12, 0.75, spec.exitCurve)
            : _evalInterval(t, 0.0, 0.35, spec.opacityCurve);
        return ColoredBox(
          color: colors.pageBackground.withValues(alpha: bgOp.clamp(0.0, 1.0)),
          child: child,
        );
    }
  }

  Widget _stagedSlot({
    required int slot,
    required _TransitionSpec spec,
    required double routeT,
    required bool isReversing,
    required double distance,
    required bool disabled,
    required Widget child,
  }) {
    if (disabled || routeT >= 1.0) return child;
    // A 铜轨滑幕 & D 幕布裁切以整页/幕布空间感为主，内部不做多余二次位移
    if (_scheme == TransitionScheme.parallaxDeck ||
        _scheme == TransitionScheme.clipCurtain) {
      return child;
    }

    final begin = _slotStartFor(slot, spec);
    final end = (begin + spec.slotSpan).clamp(begin + 0.1, 1.0);

    final progress = isReversing
        ? 1.0 - _evalInterval(1.0 - routeT, 0.0, 0.65, spec.exitCurve)
        : _evalInterval(routeT, begin, end, spec.enterCurve);
    final op = isReversing
        ? (1.0 - _evalInterval(1.0 - routeT, 0.0, 0.58, spec.exitCurve))
              .clamp(0.0, 1.0)
        : _evalInterval(
            routeT,
            begin,
            (begin + spec.slotSpan * 0.62).clamp(begin + 0.1, 1.0),
            spec.opacityCurve,
          ).clamp(0.0, 1.0);

    return switch (_scheme) {
      // 调参台：仅在错峰预算 > 0 且非 Pop 时叠加柔和层次感
      TransitionScheme.liveTuner =>
        (isReversing || _tuneEnterStagger <= 0.001)
            ? child
            : Opacity(
                opacity: op,
                child: Transform.translate(
                  offset: Offset(distance * 0.35 * (1.0 - progress), 0),
                  child: Transform.scale(
                    scale: 0.96 + 0.04 * progress,
                    child: child,
                  ),
                ),
              ),
      // B 聚焦景深：内部卡片按轻纵深阶梯浮现，零水平位移
      TransitionScheme.sharedAxisZ => Opacity(
        opacity: op,
        child: Transform.scale(scale: 0.94 + 0.06 * progress, child: child),
      ),
      // C 升台展卷：内部卡片纵向错峰轻升
      TransitionScheme.verticalRise => Opacity(
        opacity: op,
        child: Transform.translate(
          offset: Offset(0, 26.0 * (1.0 - progress)),
          child: child,
        ),
      ),
      // E 舞台编排：大位移 + 景深缩放强错峰飞入
      TransitionScheme.staggerChoreography => Opacity(
        opacity: op,
        child: Transform.translate(
          offset: Offset(distance * (1.0 - progress), 14.0 * (1.0 - progress)),
          child: Transform.scale(
            scale: 0.92 + 0.08 * progress,
            child: child,
          ),
        ),
      ),
      _ => child,
    };
  }

  Widget _buildVersionSelectMock(AppColors colors, bool isNarrow) {
    return Container(
      color: colors.pageBackground,
      padding: EdgeInsets.all(isNarrow ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _mockCard(
            colors,
            child: Row(
              children: [
                Icon(Icons.folder_outlined, size: 18, color: colors.itemSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '默认目录 · 3 个版本',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.itemPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const CuBadge(label: '已隔离', tone: CuBadgeTone.success),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _mockCard(
            colors,
            highlighted: true,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'v8 Copper',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colors.itemPrimary,
                            ),
                          ),
                          const CuBadge(label: '云存档', tone: CuBadgeTone.note),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Mindustry v160.7 · Copper Loader',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.itemSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CuButton(
                  label: '设置',
                  icon: Icons.tune_rounded,
                  kind: CuButtonKind.solid,
                  onTap: _triggerPush,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _mockRow(colors, 'v7 Vanilla', 'v146 · 原版客户端'),
          const SizedBox(height: 6),
          _mockRow(colors, 'v8 Bleeding', 'BE-25102 · 开发构建'),
        ],
      ),
    );
  }

  Widget _buildVersionSettingMock(
    AppColors colors,
    _TransitionSpec spec,
    bool isNarrow,
    double distance,
    bool disabled,
  ) {
    final t = _routeController.value;
    final isReversing = _routeController.status == AnimationStatus.reverse;

    return Container(
      color: colors.pageBackground,
      padding: EdgeInsets.all(isNarrow ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _stagedSlot(
            slot: 0,
            spec: spec,
            routeT: t,
            isReversing: isReversing,
            distance: distance,
            disabled: disabled,
            child: _mockCard(
              colors,
              child: Row(
                children: [
                  CuButton(
                    label: '返回',
                    icon: Icons.arrow_back_rounded,
                    kind: CuButtonKind.plain,
                    onTap: _triggerPop,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'v8 Copper · 版本设置',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.itemPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const CuBadge(label: 'v160.7', tone: CuBadgeTone.accent),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _stagedSlot(
            slot: 1,
            spec: spec,
            routeT: t,
            isReversing: isReversing,
            distance: distance,
            disabled: disabled,
            child: CuSegment(
              options: const ['性能', '启动项', '诊断'],
              value: _tabIndex,
              onChanged: (i) => _triggerTab(i),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _stagedSlot(
              slot: 2,
              spec: spec,
              routeT: t,
              isReversing: isReversing,
              distance: distance,
              disabled: disabled,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _tabEnterController,
                  _tabExitController,
                ]),
                builder: (context, _) {
                  final enterT = _tabEnterController.value;
                  final exitT = _tabExitController.value;
                  final dir = _tabForward ? 1.0 : -1.0;
                  final showPrev =
                      exitT < 0.999 && _prevTabIndex != _tabIndex && !disabled;
                  final prevBody = showPrev
                      ? _buildTabBody(colors, _prevTabIndex)
                      : null;
                  final currBody = _buildTabBody(colors, _tabIndex);

                  if (disabled || enterT >= 0.999 && !showPrev) {
                    return currBody;
                  }

                  final eCurve = spec.enterCurve.transform(enterT);
                  final xCurve = spec.exitCurve.transform(exitT);
                  final enterOp = _evalInterval(
                    enterT,
                    0.04,
                    0.70,
                    spec.opacityCurve,
                  ).clamp(0.0, 1.0);
                  final exitOp = (1.0 - xCurve).clamp(0.0, 1.0);

                  return switch (_scheme) {
                    // 调参台：同一时间轴下旧 Tab 先退（0..exitSpan），新 Tab 后进（enterStart..1）
                    TransitionScheme.liveTuner => () {
                      final tabExitP = _evalInterval(
                        enterT,
                        0.0,
                        _tuneExitSpan,
                        spec.exitCurve,
                      );
                      final tabEnterP = _evalInterval(
                        enterT,
                        _tuneEnterStart,
                        1.0,
                        spec.enterCurve,
                      );
                      final tabOpEnd =
                          (_tuneEnterStart + (1.0 - _tuneEnterStart) * 0.55)
                              .clamp(_tuneEnterStart + 0.05, 1.0);
                      final tabEnterOp = _evalInterval(
                        enterT,
                        _tuneEnterStart,
                        tabOpEnd,
                        spec.opacityCurve,
                      ).clamp(0.0, 1.0);
                      return Stack(
                        children: [
                          if (prevBody != null && tabExitP < 0.999)
                            Opacity(
                              opacity: (1.0 - tabExitP).clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(
                                  -dir * distance * 0.55 * tabExitP,
                                  0,
                                ),
                                child: Transform.scale(
                                  scale:
                                      1.0 + (_tuneExitScale - 1.0) * tabExitP,
                                  child: prevBody,
                                ),
                              ),
                            ),
                          if (enterT > _tuneEnterStart)
                            Opacity(
                              opacity: tabEnterOp,
                              child: Transform.translate(
                                offset: Offset(
                                  dir * distance * (1.0 - tabEnterP),
                                  0,
                                ),
                                child: Transform.scale(
                                  scale:
                                      _tuneEnterScale +
                                      (1.0 - _tuneEnterScale) * tabEnterP,
                                  child: currBody,
                                ),
                              ),
                            ),
                        ],
                      );
                    }(),
                    // A 铜轨滑幕：紧凑实心左右推滑
                    TransitionScheme.parallaxDeck => Stack(
                      children: [
                        if (prevBody != null)
                          Opacity(
                            opacity: (1.0 - 0.55 * xCurve).clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(-dir * 32.0 * xCurve, 0),
                              child: prevBody,
                            ),
                          ),
                        Transform.translate(
                          offset: Offset(dir * 72.0 * (1.0 - eCurve), 0),
                          child: Opacity(opacity: enterOp, child: currBody),
                        ),
                      ],
                    ),
                    // B 聚焦景深：纯前后纵深微缩，零水平位移
                    TransitionScheme.sharedAxisZ => Stack(
                      children: [
                        if (prevBody != null)
                          Opacity(
                            opacity: exitOp,
                            child: Transform.scale(
                              scale: 1.0 + 0.04 * xCurve,
                              child: prevBody,
                            ),
                          ),
                        Opacity(
                          opacity: enterOp,
                          child: Transform.scale(
                            scale: 0.93 + 0.07 * eCurve,
                            child: currBody,
                          ),
                        ),
                      ],
                    ),
                    // C 升台展卷：纵向轻升，无左右横拉
                    TransitionScheme.verticalRise => Stack(
                      children: [
                        if (prevBody != null)
                          Opacity(
                            opacity: exitOp,
                            child: Transform.translate(
                              offset: Offset(0, -14.0 * xCurve),
                              child: prevBody,
                            ),
                          ),
                        Opacity(
                          opacity: enterOp,
                          child: Transform.translate(
                            offset: Offset(0, 28.0 * (1.0 - eCurve)),
                            child: currBody,
                          ),
                        ),
                      ],
                    ),
                    // D 幕布裁切：按方向左右裁切展开
                    TransitionScheme.clipCurtain => Stack(
                      children: [
                        if (prevBody != null)
                          Opacity(opacity: exitOp, child: prevBody),
                        ClipRect(
                          clipper: _CurtainClipper(
                            progress: eCurve.clamp(0.0, 1.0),
                            fromRight: _tabForward,
                          ),
                          child: Transform.translate(
                            offset: Offset(dir * 24.0 * (1.0 - eCurve), 0),
                            child: currBody,
                          ),
                        ),
                      ],
                    ),
                    // E 舞台编排：大位移 + 景深缩放斜向飞入
                    TransitionScheme.staggerChoreography => Stack(
                      children: [
                        if (prevBody != null)
                          Opacity(
                            opacity: exitOp,
                            child: Transform.translate(
                              offset: Offset(-dir * 42.0 * xCurve, 0),
                              child: prevBody,
                            ),
                          ),
                        Opacity(
                          opacity: enterOp,
                          child: Transform.translate(
                            offset: Offset(
                              dir * 54.0 * (1.0 - eCurve),
                              12.0 * (1.0 - eCurve),
                            ),
                            child: Transform.scale(
                              scale: 0.93 + 0.07 * eCurve,
                              child: currBody,
                            ),
                          ),
                        ),
                      ],
                    ),
                  };
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(AppColors colors, int index) {
    return switch (index) {
      0 => _mockCard(
        colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _mockSwitchRow(
              colors,
              '自动分配内存上限',
              '根据可用物理内存动态计算 -Xmx',
              _autoMemory,
              (v) => setState(() => _autoMemory = v),
            ),
            Divider(height: 16, color: colors.border),
            _mockSwitchRow(
              colors,
              '版本独立存档隔离',
              '独立保存模组、地图与配置文件',
              _isolation,
              (v) => setState(() => _isolation = v),
            ),
          ],
        ),
      ),
      1 => _mockCard(
        colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'JVM 启动参数',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.itemPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: colors.pageBackground,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                '-XX:+UseG1GC -Xmx4G -Dfile.encoding=UTF-8',
                style: TextStyle(fontSize: 11, color: colors.itemSecondary),
              ),
            ),
          ],
        ),
      ),
      _ => _mockCard(
        colors,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CuButton(
              label: '打开游戏目录',
              icon: Icons.folder_open_rounded,
              kind: CuButtonKind.plain,
              onTap: () {},
            ),
            CuButton(
              label: '导出诊断包',
              icon: Icons.archive_outlined,
              kind: CuButtonKind.plain,
              onTap: () {},
            ),
          ],
        ),
      ),
    };
  }

  Widget _mockSwitchRow(
    AppColors colors,
    String title,
    String desc,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.itemPrimary,
                ),
              ),
              Text(
                desc,
                style: TextStyle(fontSize: 11, color: colors.itemSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CuSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _mockCard(
    AppColors colors, {
    required Widget child,
    bool highlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(
          color: highlighted
              ? colors.interactive.withValues(alpha: 0.55)
              : colors.border,
        ),
      ),
      child: child,
    );
  }

  Widget _mockRow(AppColors colors, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.itemPrimary,
              ),
            ),
          ),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: colors.itemSecondary),
          ),
        ],
      ),
    );
  }
}

/// 幕布裁切器：按方向与进度从右向左（或从左向右）平滑揭开页面
class _CurtainClipper extends CustomClipper<Rect> {
  const _CurtainClipper({required this.progress, required this.fromRight});

  final double progress;
  final bool fromRight;

  @override
  Rect getClip(Size size) {
    final p = progress.clamp(0.0, 1.0);
    if (fromRight) {
      final left = size.width * (1.0 - p);
      return Rect.fromLTRB(left, 0, size.width, size.height);
    }
    return Rect.fromLTRB(0, 0, size.width * p, size.height);
  }

  @override
  bool shouldReclip(covariant _CurtainClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.fromRight != fromRight;
}
