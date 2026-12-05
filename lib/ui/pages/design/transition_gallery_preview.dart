import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 5 套转场动画方案
enum TransitionScheme {
  depthSlide('A 景深推滑'),
  snappySpring('B 机械弹轨'),
  parallaxDeck('C 视差压栈'),
  sharedAxisZ('D 纵深聚焦'),
  staggerWave('E 舞台波浪');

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
    required this.parallaxRatio,
    required this.deckShadow,
    required this.slotStart,
    required this.staggerBudget,
    required this.slotSpan,
    required this.halfPoint,
  });

  final String tagline;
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

  /// 旧页被覆盖时横向视差比例（如 C 方案 0.28x 慢速退让）
  final double parallaxRatio;
  final bool deckShadow;
  final double slotStart;
  final double staggerBudget;
  final double slotSpan;
  final double halfPoint;
}

const Map<TransitionScheme, _TransitionSpec> _specs = {
  TransitionScheme.depthSlide: _TransitionSpec(
    tagline: '当前基线参照：高初速舒展推滑 + 轻景深缩放，稳重耐看。',
    pushMs: 500,
    popMs: 380,
    tabMs: 460,
    tabExitMs: 260,
    curveLabel: 'Cubic(0.18, 0.98, 0.28, 1.0)',
    enterCurve: Cubic(0.18, 0.98, 0.28, 1.0),
    opacityCurve: Cubic(0.14, 0.86, 0.34, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 48,
    narrowDistance: 61,
    enterScaleBegin: 0.92,
    coverScaleEnd: 0.95,
    parallaxRatio: 0.72,
    deckShadow: false,
    slotStart: 0.12,
    staggerBudget: 0.36,
    slotSpan: 0.44,
    halfPoint: 2.8,
  ),
  TransitionScheme.snappySpring: _TransitionSpec(
    tagline: '机械滑轨咬合感：旧页干脆抽离，新页极微过冲精准到位（透明度平滑零闪烁）。',
    pushMs: 460,
    popMs: 320,
    tabMs: 420,
    tabExitMs: 220,
    curveLabel: 'Cubic(0.16, 1.12, 0.28, 1.0) · 透明度纯平滑',
    enterCurve: Cubic(0.16, 1.12, 0.28, 1.0),
    opacityCurve: Cubic(0.10, 0.90, 0.30, 1.0),
    exitCurve: Curves.easeInQuart,
    desktopDistance: 52,
    narrowDistance: 66,
    enterScaleBegin: 0.95,
    coverScaleEnd: 0.96,
    parallaxRatio: 0.80,
    deckShadow: false,
    slotStart: 0.08,
    staggerBudget: 0.26,
    slotSpan: 0.46,
    halfPoint: 2.2,
  ),
  TransitionScheme.parallaxDeck: _TransitionSpec(
    tagline: '视差压栈：新页大行程推入带左侧层叠阴影，旧页 0.28× 慢速视差微缩退让，窄屏手感极佳。',
    pushMs: 480,
    popMs: 380,
    tabMs: 440,
    tabExitMs: 260,
    curveLabel: 'Cubic(0.16, 1.0, 0.30, 1.0)',
    enterCurve: Cubic(0.16, 1.0, 0.30, 1.0),
    opacityCurve: Cubic(0.12, 0.88, 0.32, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 190,
    narrowDistance: 270,
    enterScaleBegin: 0.985,
    coverScaleEnd: 0.96,
    parallaxRatio: 0.28,
    deckShadow: true,
    slotStart: 0.10,
    staggerBudget: 0.24,
    slotSpan: 0.44,
    halfPoint: 3.0,
  ),
  TransitionScheme.sharedAxisZ: _TransitionSpec(
    tagline: '纵深聚焦（Shared Axis Z）：弱化左右拖拽，新页从深处放大浮现，视觉重心最稳。',
    pushMs: 480,
    popMs: 360,
    tabMs: 440,
    tabExitMs: 250,
    curveLabel: 'Cubic(0.20, 0.96, 0.28, 1.0)',
    enterCurve: Cubic(0.20, 0.96, 0.28, 1.0),
    opacityCurve: Cubic(0.16, 0.84, 0.36, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 16,
    narrowDistance: 22,
    enterScaleBegin: 0.88,
    coverScaleEnd: 1.05,
    parallaxRatio: 0.50,
    deckShadow: false,
    slotStart: 0.10,
    staggerBudget: 0.28,
    slotSpan: 0.46,
    halfPoint: 2.6,
  ),
  TransitionScheme.staggerWave: _TransitionSpec(
    tagline: '舞台波浪：底面轻淡入，页头/分段/卡片按鲜明阶梯错峰 + 大偏移依次飞入退场。',
    pushMs: 540,
    popMs: 380,
    tabMs: 500,
    tabExitMs: 280,
    curveLabel: 'Cubic(0.16, 1.0, 0.30, 1.0)',
    enterCurve: Cubic(0.16, 1.0, 0.30, 1.0),
    opacityCurve: Cubic(0.12, 0.86, 0.32, 1.0),
    exitCurve: Curves.easeInCubic,
    desktopDistance: 64,
    narrowDistance: 80,
    enterScaleBegin: 0.90,
    coverScaleEnd: 0.94,
    parallaxRatio: 0.70,
    deckShadow: false,
    slotStart: 0.08,
    staggerBudget: 0.48,
    slotSpan: 0.44,
    halfPoint: 2.2,
  ),
};

/// 转场动画方案画廊：交互式对比 5 套转场与窄屏/桌面端表现
class TransitionGalleryPreview extends StatefulWidget {
  const TransitionGalleryPreview({super.key});

  @override
  State<TransitionGalleryPreview> createState() =>
      _TransitionGalleryPreviewState();
}

class _TransitionGalleryPreviewState extends State<TransitionGalleryPreview>
    with TickerProviderStateMixin {
  TransitionScheme _scheme = TransitionScheme.depthSlide;
  TransitionViewportPreset _viewport = TransitionViewportPreset.narrow;
  bool _slowMotion = false;
  int _tabIndex = 0;
  int _prevTabIndex = 0;
  bool _tabForward = true;
  _GalleryAction _lastAction = _GalleryAction.push;

  // 模拟页面开关状态
  bool _autoMemory = true;
  bool _isolation = true;

  late final AnimationController _routeController;
  late final AnimationController _tabEnterController;
  late final AnimationController _tabExitController;

  _TransitionSpec get _spec => _specs[_scheme]!;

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
    final distance = isNarrow ? spec.narrowDistance : spec.desktopDistance;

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
                  _paramChip(
                    colors,
                    '位移',
                    '${distance.toStringAsFixed(0)}px（${isNarrow ? "窄屏" : "桌面"}）',
                  ),
                  _paramChip(
                    colors,
                    '缩放',
                    '入 ${spec.enterScaleBegin}→1.0 / 压 ${spec.coverScaleEnd}',
                  ),
                  _paramChip(
                    colors,
                    '错峰',
                    'start ${spec.slotStart} · budget ${spec.staggerBudget}',
                  ),
                ],
              ),
            ],
          ),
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

    final progress = isReversing
        ? 1.0 - _evalInterval(1.0 - t, 0.12, 0.86, spec.enterCurve)
        : _evalInterval(t, 0.0, 0.55, spec.exitCurve);
    final op = isReversing
        ? _evalInterval(1.0 - t, 0.14, 0.78, spec.opacityCurve).clamp(0.0, 1.0)
        : (1.0 - _evalInterval(t, 0.08, 0.52, spec.exitCurve)).clamp(0.0, 1.0);

    final dx = -distance * spec.parallaxRatio * progress;
    final scale = 1.0 + (spec.coverScaleEnd - 1.0) * progress;
    final effectiveOp = spec.deckShadow ? (1.0 - 0.45 * progress) : op;

    return IgnorePointer(
      ignoring: t > 0.01,
      child: Opacity(
        opacity: effectiveOp.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.scale(scale: scale, child: child),
        ),
      ),
    );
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

    final progress = isReversing
        ? 1.0 - _evalInterval(1.0 - t, 0.0, 0.72, spec.exitCurve)
        : _evalInterval(t, 0.04, 0.92, spec.enterCurve);
    final op = isReversing
        ? (1.0 - _evalInterval(1.0 - t, 0.06, 0.65, spec.exitCurve))
              .clamp(0.0, 1.0)
        : _evalInterval(t, 0.02, 0.48, spec.opacityCurve).clamp(0.0, 1.0);

    // E 方案底面几乎不位移，主要由内部区块错峰飞入
    final containerRatio = _scheme == TransitionScheme.staggerWave ? 0.15 : 1.0;
    final dx = distance * containerRatio * (1.0 - progress);
    final scale =
        spec.enterScaleBegin + (1.0 - spec.enterScaleBegin) * progress;

    Widget content = Opacity(
      opacity: op,
      child: Transform.translate(
        offset: Offset(dx, 0),
        child: Transform.scale(scale: scale, child: child),
      ),
    );

    if (spec.deckShadow) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          color: colors.pageBackground,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28 * op),
              blurRadius: 24,
              offset: const Offset(-6, 0),
            ),
          ],
        ),
        child: content,
      );
    }

    return content;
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

    final begin = _slotStartFor(slot, spec);
    final end = (begin + spec.slotSpan).clamp(begin + 0.1, 1.0);

    final progress = isReversing
        ? 1.0 - _evalInterval(1.0 - routeT, 0.0, 0.65, spec.exitCurve)
        : _evalInterval(routeT, begin, end, spec.enterCurve);
    final op = isReversing
        ? (1.0 - _evalInterval(1.0 - routeT, 0.0, 0.60, spec.exitCurve))
              .clamp(0.0, 1.0)
        : _evalInterval(
            routeT,
            begin,
            (begin + spec.slotSpan * 0.65).clamp(begin + 0.1, 1.0),
            spec.opacityCurve,
          ).clamp(0.0, 1.0);

    // 视差方案的内部槽位只做微幅跟随，突出整页压栈感；舞台波浪则放大槽位飞入
    final slotFactor = switch (_scheme) {
      TransitionScheme.parallaxDeck => 0.12,
      TransitionScheme.staggerWave => 0.95,
      TransitionScheme.sharedAxisZ => 0.45,
      _ => 0.42,
    };
    final dx = distance * slotFactor * (1.0 - progress);
    final scale = _scheme == TransitionScheme.staggerWave
        ? (spec.enterScaleBegin + (1.0 - spec.enterScaleBegin) * progress)
        : 1.0;

    return Opacity(
      opacity: op,
      child: Transform.translate(
        offset: Offset(dx, 0),
        child: Transform.scale(scale: scale, child: child),
      ),
    );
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
                  final tabDist = math.min(distance, 72.0);

                  return Stack(
                    children: [
                      if (exitT < 0.999 &&
                          _prevTabIndex != _tabIndex &&
                          !disabled)
                        Opacity(
                          opacity: (1.0 -
                                  spec.exitCurve.transform(exitT))
                              .clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(
                              -dir *
                                  tabDist *
                                  0.75 *
                                  spec.exitCurve.transform(exitT),
                              0,
                            ),
                            child: _buildTabBody(colors, _prevTabIndex),
                          ),
                        ),
                      Opacity(
                        opacity: disabled
                            ? 1.0
                            : _evalInterval(
                                    enterT,
                                    0.06,
                                    0.72,
                                    spec.opacityCurve,
                                  )
                                  .clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: disabled
                              ? Offset.zero
                              : Offset(
                                  dir *
                                      tabDist *
                                      (1.0 -
                                          spec.enterCurve
                                              .transform(enterT)
                                              .clamp(-0.15, 1.15)),
                                  0,
                                ),
                          child: Transform.scale(
                            scale: disabled
                                ? 1.0
                                : spec.enterScaleBegin +
                                      (1.0 - spec.enterScaleBegin) *
                                          spec.enterCurve
                                              .transform(enterT)
                                              .clamp(0.0, 1.05),
                            child: _buildTabBody(colors, _tabIndex),
                          ),
                        ),
                      ),
                    ],
                  );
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
