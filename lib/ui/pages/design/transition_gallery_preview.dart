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

enum _GalleryAction { push, pop, tab }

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

  // ── 实时调参台参数（基于当前舞台动画，专注偏移量 / 缩放量 / 先退后进交接）──
  double _tuneOffsetPx = 68;
  double _tuneEnterScale = 0.88;
  double _tuneExitScale = 0.92;
  double _tuneExitSpan = 0.34;
  double _tuneEnterStart = 0.30;
  double _tuneDurationMs = 520;
  double _tuneStaggerBudget = 0.24;
  int _tuneCurveIndex = 0; // 0 高初速舒展 / 1 标准减速 / 2 轻回弹咬合

  static const _tuneCurveLabels = ['高初速舒展', '标准减速', '轻回弹咬合'];
  static const _tuneCurves = <Curve>[
    Cubic(0.18, 0.98, 0.28, 1.0),
    Curves.easeOutCubic,
    Cubic(0.16, 1.08, 0.28, 1.0),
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
    final popMs = (pushMs * 0.82).round();
    final tabMs = (pushMs * 0.88).round();
    final tabExitMs = (tabMs * _tuneExitSpan).round().clamp(100, 400);
    return _TransitionSpec(
      tagline: '基于当前舞台动画实时调参：拖动下方滑条直接调节偏移量、缩放量与「先退后进」交接节奏。',
      motionSummary:
          '旧退 0~${(_tuneExitSpan * 100).round()}% · 新入 ${(_tuneEnterStart * 100).round()}%~100% · 位移 ${_tuneOffsetPx.round()}px · 缩放 ${_tuneEnterScale.toStringAsFixed(2)}→1.0',
      pushMs: pushMs,
      popMs: popMs,
      tabMs: tabMs,
      tabExitMs: tabExitMs,
      curveLabel: _tuneCurveLabels[_tuneCurveIndex],
      enterCurve: _tuneCurves[_tuneCurveIndex],
      opacityCurve: const Cubic(0.16, 0.88, 0.32, 1.0),
      exitCurve: Curves.easeInCubic,
      desktopDistance: _tuneOffsetPx,
      narrowDistance: _tuneOffsetPx * 1.25,
      enterScaleBegin: _tuneEnterScale,
      coverScaleEnd: _tuneExitScale,
      slotStart: _tuneEnterStart,
      staggerBudget: _tuneStaggerBudget,
      slotSpan: (1.0 - _tuneEnterStart - _tuneStaggerBudget).clamp(0.24, 0.65),
      halfPoint: 2.5,
    );
  }

  String _formatTunerParams() {
    return 'offsetPx=${_tuneOffsetPx.round()}, '
        'enterScale=${_tuneEnterScale.toStringAsFixed(2)}, '
        'exitScale=${_tuneExitScale.toStringAsFixed(2)}, '
        'exitSpan=${_tuneExitSpan.toStringAsFixed(2)}, '
        'enterStart=${_tuneEnterStart.toStringAsFixed(2)}, '
        'durationMs=${_tuneDurationMs.round()}, '
        'staggerBudget=${_tuneStaggerBudget.toStringAsFixed(2)}, '
        'curve=${_tuneCurveLabels[_tuneCurveIndex]}';
  }

  void _copyTunerParams() {
    final text = _formatTunerParams();
    Clipboard.setData(ClipboardData(text: text));
    showToast(context: context, text: '已复制当前动效参数，可直接粘贴发给我');
  }

  void _resetTunerParams() {
    setState(() {
      _tuneOffsetPx = 68;
      _tuneEnterScale = 0.88;
      _tuneExitScale = 0.92;
      _tuneExitSpan = 0.34;
      _tuneEnterStart = 0.30;
      _tuneDurationMs = 520;
      _tuneStaggerBudget = 0.24;
      _tuneCurveIndex = 0;
    });
    _replayCurrent();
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
    _syncDurations();
    setState(() => _lastAction = _GalleryAction.push);
    _routeController.forward(from: 0.0);
  }

  void _triggerPop() {
    _syncDurations();
    setState(() => _lastAction = _GalleryAction.pop);
    _routeController.reverse(from: 1.0);
  }

  void _triggerTab(int? targetIndex) {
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
    switch (_lastAction) {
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
            CuButton(
              label: '压入下一页 (Push)',
              icon: Icons.arrow_forward_rounded,
              kind: CuButtonKind.solid,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CuSegment(
              options: _tuneCurveLabels,
              value: _tuneCurveIndex,
              onChanged: (i) {
                setState(() => _tuneCurveIndex = i);
                _replayCurrent();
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
        _buildSliderRow(
          colors,
          label: '位移偏移量（桌面 / 窄屏×1.25）',
          valueText: '${_tuneOffsetPx.round()} px',
          value: _tuneOffsetPx,
          min: 0,
          max: 360,
          unit: 'px',
          onChanged: (v) => setState(() => _tuneOffsetPx = v),
        ),
        _buildSliderRow(
          colors,
          label: '入场缩放起点（<1 放大进场 / >1 缩小进场）',
          valueText: '${_tuneEnterScale.toStringAsFixed(2)} → 1.00',
          value: _tuneEnterScale,
          min: 0.50,
          max: 1.25,
          decimalPlaces: 2,
          onChanged: (v) => setState(() => _tuneEnterScale = v),
        ),
        _buildSliderRow(
          colors,
          label: '旧组件退场缩放终点',
          valueText: '1.00 → ${_tuneExitScale.toStringAsFixed(2)}',
          value: _tuneExitScale,
          min: 0.50,
          max: 1.30,
          decimalPlaces: 2,
          onChanged: (v) => setState(() => _tuneExitScale = v),
        ),
        _buildSliderRow(
          colors,
          label: '旧组件退场占比（exitSpan）',
          valueText: '${(_tuneExitSpan * 100).round()}%',
          value: _tuneExitSpan * 100,
          min: 5,
          max: 100,
          unit: '%',
          onChanged: (v) => setState(() => _tuneExitSpan = v / 100),
        ),
        _buildSliderRow(
          colors,
          label: '新组件起跑时机（≥ 退场占比即先退后进）',
          valueText: '${(_tuneEnterStart * 100).round()}%',
          value: _tuneEnterStart * 100,
          min: 0,
          max: 90,
          unit: '%',
          onChanged: (v) => setState(() => _tuneEnterStart = v / 100),
        ),
        _buildSliderRow(
          colors,
          label: '转场总时长',
          valueText: '${_tuneDurationMs.round()} ms',
          value: _tuneDurationMs,
          min: 120,
          max: 1500,
          unit: 'ms',
          onChanged: (v) => setState(() => _tuneDurationMs = v),
        ),
        _buildSliderRow(
          colors,
          label: '元素错峰预算（staggerBudget）',
          valueText: '${(_tuneStaggerBudget * 100).round()}%',
          value: _tuneStaggerBudget * 100,
          min: 0,
          max: 70,
          unit: '%',
          onChanged: (v) => setState(() => _tuneStaggerBudget = v / 100),
        ),
      ],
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
        (isReversing || _tuneStaggerBudget <= 0.001)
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
