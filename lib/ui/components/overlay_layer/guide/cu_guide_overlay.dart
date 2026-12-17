import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'cu_guide_controller.dart';
import 'cu_guide_hit_barrier.dart';
import 'cu_guide_painter.dart';
import 'cu_guide_target.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 引导浮层宿主：包在壳层或演示容器外侧，承载聚光灯遮罩、高亮描边、气泡卡与无暗罩浮标
class CuGuideOverlay extends StatefulWidget {
  const CuGuideOverlay({
    super.key,
    required this.child,
    this.controller,
  });

  final Widget child;

  /// 显式指定控制器；省略时绑定 [CuGuideController.instance]
  final CuGuideController? controller;

  /// 公开测量与测试定位键
  static const Key cardKey = ValueKey('cuGuideCard');
  static const Key softBarKey = ValueKey('cuGuideSoftBar');
  static const Key nextButtonKey = ValueKey('cuGuideNextButton');
  static const Key prevButtonKey = ValueKey('cuGuidePrevButton');
  static const Key closeButtonKey = ValueKey('cuGuideCloseButton');
  static const Key secondaryButtonKey = ValueKey('cuGuideSecondaryButton');

  @override
  State<CuGuideOverlay> createState() => _CuGuideOverlayState();
}

class _CuGuideOverlayState extends State<CuGuideOverlay>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _entranceDuration = Duration(milliseconds: 240);
  static const Duration _exitDuration = Duration(milliseconds: 160);
  static const Duration _morphDuration = Duration(milliseconds: 320);
  static const Duration _cardEnterDuration = Duration(milliseconds: 180);
  static const Duration _cardExitDuration = Duration(milliseconds: 110);
  static const Duration _pulseDuration = Duration(milliseconds: 1800);
  static const Duration _nudgeDuration = Duration(milliseconds: 260);
  static const Duration _ensureVisibleDuration = Duration(milliseconds: 240);

  static const double _cardMaxWidth = 320;
  static const double _cardMinWidth = 236;
  static const double _edgeMargin = 12;
  static const double _targetGap = 10;
  static const double _beakHeight = 6;

  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: _entranceDuration,
    reverseDuration: _exitDuration,
  );

  late final AnimationController _morphController = AnimationController(
    vsync: this,
    duration: _morphDuration,
    value: 1,
  );

  late final AnimationController _cardController = AnimationController(
    vsync: this,
    duration: _cardEnterDuration,
    reverseDuration: _cardExitDuration,
  );

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  );

  late final AnimationController _nudgeController = AnimationController(
    vsync: this,
    duration: _nudgeDuration,
  );

  final FocusNode _focusNode = FocusNode(debugLabel: 'cuGuideOverlayFocus');
  final _BeakLayoutHolder _beakHolder = _BeakLayoutHolder();

  CuGuideFlow? _displayedFlow;
  CuGuideStep? _displayedStep;
  int _displayedStepPosition = 0;
  int _displayedStepCount = 0;
  bool _displayedIsFirst = true;
  bool _displayedIsLast = true;

  bool _isMountedOverlay = false;
  int _trackedSessionId = -1;
  int _trackedStepIndex = -1;
  int _transitionToken = 0;
  bool _remeasureScheduled = false;

  RRect? _fromHole;
  RRect? _toHole;

  CuGuideController get _controller =>
      widget.controller ?? CuGuideController.instance;

  RRect? get _currentAnimatedHole {
    final to = _toHole;
    final from = _fromHole;
    if (to == null && from == null) return null;
    if (to == null || from == null) return to;
    final progress = Curves.easeInOutCubic.transform(_morphController.value);
    return RRect.lerp(from, to, progress);
  }

  /// 当前聚光灯镂空框，含入场微收敛与退场微散开
  RRect? _effectiveHoleRRect() {
    final base = _currentAnimatedHole;
    if (base == null) return null;
    final entrance = Curves.easeOutCubic.transform(_entranceController.value);
    final expand = (1.0 - entrance) * 14.0;
    return expand > 0.01 ? base.inflate(expand) : base;
  }

  void _attachController(CuGuideController controller) {
    controller.addListener(_onControllerChanged);
  }

  void _detachController(CuGuideController controller) {
    controller.removeListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final controller = _controller;

    if (!controller.isActive) {
      if (_isMountedOverlay) {
        _playExit();
      }
      return;
    }

    final isNewSession =
        !_isMountedOverlay || _trackedSessionId != controller.sessionId;
    final isStepChanged = _trackedStepIndex != controller.currentStepIndex;

    if (isNewSession) {
      _startNewSession();
      return;
    }
    if (isStepChanged) {
      unawaited(_transitionToCurrentStep());
      return;
    }
    // 同一步骤下目标晚到挂载或跳步条件变化，原位补测
    _scheduleRemeasureInPlace();
  }

  void _snapshotCurrentStep() {
    final controller = _controller;
    _displayedFlow = controller.currentFlow;
    _displayedStep = controller.currentStep;
    _displayedStepPosition = controller.visibleStepPosition;
    _displayedStepCount = controller.visibleStepCount;
    _displayedIsFirst = controller.isFirstStep;
    _displayedIsLast = controller.isLastStep;
    _trackedSessionId = controller.sessionId;
    _trackedStepIndex = controller.currentStepIndex;
  }

  void _startNewSession() {
    final token = ++_transitionToken;
    _pulseController.stop();
    _pulseController.value = 0;
    _snapshotCurrentStep();
    _fromHole = null;
    _toHole = null;
    _morphController.value = 1;

    setState(() => _isMountedOverlay = true);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || token != _transitionToken || !_controller.isActive) {
        return;
      }
      final resolved = await _resolveCurrentStepHole(allowScroll: true);
      if (!mounted || token != _transitionToken || !_controller.isActive) {
        return;
      }
      setState(() {
        _fromHole = resolved;
        _toHole = resolved;
        _morphController.value = 1;
      });
      _requestOverlayFocusIfNeeded();
      await Future.wait([
        _entranceController.forward(from: 0),
        _cardController.forward(from: 0),
      ]);
      if (!mounted || token != _transitionToken || !_controller.isActive) {
        return;
      }
      _startPulseIfAllowed();
    });
  }

  Future<void> _transitionToCurrentStep() async {
    final token = ++_transitionToken;
    _pulseController.stop();
    _pulseController.value = 0;

    final startHole = _currentAnimatedHole;

    // 轨道 B 先原地淡出旧气泡，避免文字带框斜飞
    final exitCardFuture = _cardController.value > 0
        ? _cardController.reverse()
        : Future<void>.value();

    final targetHole = await _resolveCurrentStepHole(allowScroll: true);
    if (!mounted || token != _transitionToken || !_controller.isActive) return;

    // 轨道 A 聚光灯连续形变到新目标
    setState(() {
      _fromHole = startHole ?? targetHole;
      _toHole = targetHole;
    });
    final morphFuture = _fromHole != null && _toHole != null
        ? _morphController.forward(from: 0)
        : Future<void>.value();

    await exitCardFuture;
    if (!mounted || token != _transitionToken || !_controller.isActive) return;

    setState(_snapshotCurrentStep);
    _requestOverlayFocusIfNeeded();

    await Future.wait([
      morphFuture,
      _cardController.forward(from: 0),
    ]);
    if (!mounted || token != _transitionToken || !_controller.isActive) return;
    _startPulseIfAllowed();
  }

  void _playExit() {
    final token = ++_transitionToken;
    _pulseController.stop();
    _pulseController.value = 0;
    _trackedSessionId = -1;
    _trackedStepIndex = -1;

    Future.wait([
      _entranceController.reverse(),
      _cardController.reverse(),
    ]).then((_) {
      if (!mounted || token != _transitionToken || _controller.isActive) return;
      setState(() {
        _isMountedOverlay = false;
        _displayedFlow = null;
        _displayedStep = null;
        _fromHole = null;
        _toHole = null;
      });
    });
  }

  void _startPulseIfAllowed() {
    if (!mounted || !_controller.isActive || _toHole == null) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _pulseController.repeat();
  }

  void _requestOverlayFocusIfNeeded() {
    // 无暗罩模式不抢键盘焦点，避免干扰用户在输入框中键入
    if (_displayedStep?.softFollow == true) return;
    if (_focusNode.canRequestFocus) {
      _focusNode.requestFocus();
    }
  }

  Future<RRect?> _resolveCurrentStepHole({required bool allowScroll}) async {
    final step = _controller.currentStep;
    if (step == null || step.targetIds.isEmpty) return null;
    final ancestor = context.findRenderObject();
    if (ancestor is! RenderBox || !ancestor.attached || !ancestor.hasSize) {
      return null;
    }

    var metrics = _controller.resolveTarget(step.targetIds, ancestor);
    if (metrics == null) return null;

    if (allowScroll && _needsScrollIntoView(metrics.rect, ancestor.size)) {
      final scrollable = Scrollable.maybeOf(metrics.context);
      if (scrollable != null) {
        await Scrollable.ensureVisible(
          metrics.context,
          duration: _ensureVisibleDuration,
          curve: Curves.easeOutCubic,
          alignment: 0.35,
        );
        if (!mounted) return null;
        await SchedulerBinding.instance.endOfFrame;
        if (!mounted) return null;
        final refreshedAncestor = context.findRenderObject();
        if (refreshedAncestor is! RenderBox || !refreshedAncestor.attached) {
          return null;
        }
        metrics = _controller.resolveTarget(step.targetIds, refreshedAncestor);
      }
    }

    return metrics?.holeRRect;
  }

  bool _needsScrollIntoView(Rect targetRect, Size viewportSize) {
    final safe = MediaQuery.viewPaddingOf(context);
    const inset = 16.0;
    return targetRect.top < safe.top + inset ||
        targetRect.bottom > viewportSize.height - safe.bottom - inset ||
        targetRect.left < safe.left + inset ||
        targetRect.right > viewportSize.width - safe.right - inset;
  }

  void _scheduleRemeasureInPlace() {
    if (_remeasureScheduled || !_isMountedOverlay || !_controller.isActive) {
      return;
    }
    _remeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _remeasureScheduled = false;
      if (!mounted || !_isMountedOverlay || !_controller.isActive) return;
      final step = _controller.currentStep;
      final ancestor = context.findRenderObject();
      if (step == null ||
          ancestor is! RenderBox ||
          !ancestor.attached ||
          !ancestor.hasSize) {
        return;
      }
      final nextHole = step.targetIds.isEmpty
          ? null
          : _controller.resolveTarget(step.targetIds, ancestor)?.holeRRect;
      if (nextHole == _toHole) return;
      setState(() {
        _fromHole = nextHole;
        _toHole = nextHole;
        _morphController.value = 1;
      });
    });
  }

  void _handleBarrierTap() {
    // 导览步点暗罩不误关，轻晃气泡卡提示视线
    _nudgeController.forward(from: 0);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_controller.isActive) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _controller.dismiss();
      return KeyEventResult.handled;
    }
    if (_displayedStep?.softFollow == true) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      unawaited(_controller.next());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft && !_controller.isFirstStep) {
      _controller.previous();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_isMountedOverlay && _controller.isActive) {
      _scheduleRemeasureInPlace();
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attachController(_controller);
    if (_controller.isActive) {
      _startNewSession();
    }
  }

  @override
  void didUpdateWidget(covariant CuGuideOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldController = oldWidget.controller ?? CuGuideController.instance;
    final nextController = _controller;
    if (oldController != nextController) {
      _detachController(oldController);
      _attachController(nextController);
      _onControllerChanged();
    }
  }

  @override
  void didChangeMetrics() {
    if (_isMountedOverlay && _controller.isActive) {
      _scheduleRemeasureInPlace();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detachController(_controller);
    _entranceController.dispose();
    _morphController.dispose();
    _cardController.dispose();
    _pulseController.dispose();
    _nudgeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CuGuideScope(
      controller: _controller,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _handleScrollNotification,
            child: widget.child,
          ),
          if (_isMountedOverlay && _displayedStep != null)
            Positioned.fill(child: _buildGuideLayer()),
        ],
      ),
    );
  }

  Widget _buildGuideLayer() {
    final step = _displayedStep!;
    final flow = _displayedFlow;
    final isSoftFollow = step.softFollow;
    final colors = AppColors.of(context);
    final baseAlpha = flow?.lightScrim == true
        ? (colors.isDark ? 0.38 : 0.28)
        : (colors.isDark ? 0.62 : 0.46);

    final spotlightAnimation = Listenable.merge([
      _entranceController,
      _morphController,
      _pulseController,
    ]);

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 聚光灯暗罩与聚焦边框
          IgnorePointer(
            child: AnimatedBuilder(
              animation: spotlightAnimation,
              builder: (context, _) {
                final entrance = Curves.easeOutCubic.transform(
                  _entranceController.value,
                );
                final hole = _effectiveHoleRRect();
                final showPulse =
                    _morphController.isCompleted &&
                    _entranceController.isCompleted &&
                    _pulseController.isAnimating;
                return CustomPaint(
                  painter: CuGuideSpotlightPainter(
                    scrimColor: colors.barrier.withValues(
                      alpha: baseAlpha * entrance,
                    ),
                    ringColor: colors.interactive.withValues(alpha: entrance),
                    drawScrim: !isSoftFollow,
                    holeRRect: hole,
                    pulseProgress: Curves.easeOutCubic.transform(
                      _pulseController.value,
                    ),
                    showPulse: showPulse,
                  ),
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),

          // 精准命中穿透屏障
          AnimatedBuilder(
            animation: _morphController,
            builder: (context, child) {
              return CuGuideHitBarrier(
                holeRect: _currentAnimatedHole?.outerRect,
                allowTargetInteraction: step.allowTargetInteraction,
                passThroughAll: isSoftFollow,
                child: child!,
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleBarrierTap,
              child: const SizedBox.expand(),
            ),
          ),

          // 引导气泡卡或无暗罩浮标
          if (isSoftFollow)
            _buildSoftFollowBar(step)
          else
            _buildPositionedTooltipCard(step),
        ],
      ),
    );
  }

  Widget _buildPositionedTooltipCard(CuGuideStep step) {
    final safeArea = MediaQuery.viewPaddingOf(context);
    final cardMotion = Listenable.merge([
      _cardController,
      _morphController,
      _nudgeController,
    ]);

    return AnimatedBuilder(
      animation: cardMotion,
      builder: (context, child) {
        final isReversing =
            _cardController.status == AnimationStatus.reverse;
        final curve = isReversing ? Curves.easeIn : Curves.easeOutCubic;
        final opacity = curve.transform(_cardController.value).clamp(0.0, 1.0);

        final slideDistance = isReversing ? 6.0 : 8.0;
        final slideOffset = _slideOffsetForBeak(
          _beakHolder.beakSide,
          slideDistance * (1.0 - opacity),
        );
        // 阻尼微晃，引导用户视线回到卡片
        final nudgeX = _nudgeController.isAnimating
            ? math.sin(_nudgeController.value * math.pi * 3) *
                4.0 *
                (1.0 - _nudgeController.value)
            : 0.0;

        return CustomSingleChildLayout(
          delegate: _GuideCardLayoutDelegate(
            holeRect: _currentAnimatedHole?.outerRect,
            preferredPlacement: step.preferredPlacement,
            safeArea: safeArea,
            edgeMargin: _edgeMargin,
            targetGap: _targetGap,
            beakHeight: _beakHeight,
            maxWidth: _cardMaxWidth,
            minWidth: _cardMinWidth,
            beakHolder: _beakHolder,
          ),
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: slideOffset + Offset(nudgeX, 0),
              child: child,
            ),
          ),
        );
      },
      child: _buildTooltipCardBody(step),
    );
  }

  Offset _slideOffsetForBeak(CuGuideBeakSide? beakSide, double distance) {
    return switch (beakSide) {
      CuGuideBeakSide.top => Offset(0, distance),
      CuGuideBeakSide.bottom => Offset(0, -distance),
      CuGuideBeakSide.left => Offset(distance, 0),
      CuGuideBeakSide.right => Offset(-distance, 0),
      null => Offset(0, distance),
    };
  }

  Widget _buildTooltipCardBody(CuGuideStep step) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final primaryLabel =
        step.primaryLabel ?? (_displayedIsLast ? l10n.commonDone : l10n.guideNext);
    final primaryIcon = _displayedIsLast
        ? CuIcons.check
        : CuIcons.arrowForward;

    return DefaultTextStyle.merge(
      style: theme.textTheme.bodyMedium,
      child: CustomPaint(
        key: CuGuideOverlay.cardKey,
        painter: _LiveBeakCardPainter(
          fillColor: colors.cardBackground,
          borderColor: colors.border,
          shadowColor: colors.shadow,
          cornerRadius: AppRadius.panel,
          beakHeight: _beakHeight,
          holeRect: _currentAnimatedHole?.outerRect,
          beakHolder: _beakHolder,
        ),
        child: Padding(
          padding: const EdgeInsets.all(_beakHeight + AppSpacing.section),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [
              _buildCardHeader(),
              _buildCardContent(step),
              _buildCardActions(
                step: step,
                primaryLabel: primaryLabel,
                primaryIcon: primaryIcon,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardHeader() {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final total = _displayedStepCount;
    final current = _displayedStepPosition;

    return Row(
      children: [
        if (total > 1) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              for (var index = 0; index < total; index++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: index == current ? 18 : 6,
                  height: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: index == current
                          ? colors.interactive
                          : index < current
                          ? colors.interactiveLow
                          : colors.border,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.related),
          Text(
            '${current + 1} / $total',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.itemHint,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ] else
          Text(
            l10n.guideTipTitle,
            style: theme.textTheme.labelSmall?.copyWith(color: colors.itemHint),
          ),
        const Spacer(),
        CuIconButton(
          key: CuGuideOverlay.closeButtonKey,
          icon: CuIcons.close,
          size: 28,
          iconSize: 16,
          hint: l10n.guideCloseHint,
          onTap: () => _controller.dismiss(),
        ),
      ],
    );
  }

  Widget _buildCardContent(CuGuideStep step) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final badgeText = step.badgeText;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        Text(
          step.title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.itemPrimary,
          ),
        ),
        Text(
          step.description,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.itemSecondary,
            height: 1.45,
          ),
        ),
        if (badgeText != null && badgeText.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.related,
              vertical: AppSpacing.inline,
            ),
            decoration: BoxDecoration(
              color: colors.indicatorBackground,
              borderRadius: AppRadius.controlShape,
            ),
            child: Text(
              badgeText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onAccentTint,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCardActions({
    required CuGuideStep step,
    required String primaryLabel,
    required IconData primaryIcon,
  }) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final secondaryLabel = step.secondaryActionLabel;

    return Row(
      children: [
        if (_displayedIsFirst)
          CuButton(
            key: CuGuideOverlay.prevButtonKey,
            label: l10n.guideSkip,
            icon: CuIcons.close,
            kind: CuButtonKind.quiet,
            onTap: () => _controller.dismiss(),
          )
        else
          CuButton(
            key: CuGuideOverlay.prevButtonKey,
            label: l10n.guidePrev,
            icon: CuIcons.arrowBack,
            kind: CuButtonKind.plain,
            onTap: _controller.previous,
          ),
        const Spacer(),
        if (_displayedIsLast && secondaryLabel != null) ...[
          CuButton(
            key: CuGuideOverlay.secondaryButtonKey,
            label: secondaryLabel,
            icon: CuIcons.openInNew,
            kind: CuButtonKind.plain,
            onTap: _controller.triggerSecondaryAction,
          ),
          const SizedBox(width: AppSpacing.related),
        ],
        CuButton(
          key: CuGuideOverlay.nextButtonKey,
          label: primaryLabel,
          icon: primaryIcon,
          kind: CuButtonKind.solid,
          onTap: () => unawaited(_controller.next()),
        ),
      ],
    );
  }

  /// 无暗罩自由操作步的顶部 / 底部轻胶囊提示条，避开高亮目标所在半屏
  Widget _buildSoftFollowBar(CuGuideStep step) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final safeArea = MediaQuery.viewPaddingOf(context);
    final holeCenterY = _toHole?.outerRect.center.dy;

    return LayoutBuilder(
      builder: (context, constraints) {
        final placeAtBottom =
            holeCenterY != null && holeCenterY < constraints.maxHeight * 0.38;
        return AnimatedBuilder(
          animation: _cardController,
          builder: (context, child) {
            final opacity = Curves.easeOutCubic
                .transform(_cardController.value)
                .clamp(0.0, 1.0);
            final shiftY = (placeAtBottom ? 12.0 : -12.0) * (1.0 - opacity);
            return Align(
              alignment: placeAtBottom
                  ? Alignment.bottomCenter
                  : Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  safeArea.left + _edgeMargin,
                  safeArea.top + _edgeMargin,
                  safeArea.right + _edgeMargin,
                  safeArea.bottom + _edgeMargin,
                ),
                child: Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(0, shiftY),
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: DefaultTextStyle.merge(
            style: theme.textTheme.bodyMedium,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                key: CuGuideOverlay.softBarKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.group,
                  vertical: AppSpacing.related,
                ),
                decoration: BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: AppRadius.panelShape,
                  border: Border.all(color: colors.interactive),
                  boxShadow: [
                    BoxShadow(
                      color: colors.shadow,
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.group,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.interactive,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.inline,
                        children: [
                          Text(
                            step.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.itemPrimary,
                            ),
                          ),
                          Text(
                            step.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CuButton(
                      key: CuGuideOverlay.nextButtonKey,
                      label:
                          step.primaryLabel ??
                          (_displayedIsLast
                              ? (context.maybeL10n ?? AppL10n.current).commonDone
                              : (context.maybeL10n ?? AppL10n.current).guideNext),
                      icon: _displayedIsLast
                          ? CuIcons.check
                          : CuIcons.arrowForward,
                      kind: CuButtonKind.solid,
                      onTap: () => unawaited(_controller.next()),
                    ),
                    CuIconButton(
                      key: CuGuideOverlay.closeButtonKey,
                      icon: CuIcons.close,
                      size: 28,
                      iconSize: 16,
                      hint: (context.maybeL10n ?? AppL10n.current).guideCloseHint,
                      onTap: () => _controller.dismiss(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 布局阶段写入、绘制阶段读取的尖角几何缓存，避免一帧闪烁
class _BeakLayoutHolder {
  CuGuideBeakSide? beakSide;
  double beakOffset = 0;
}

class _LiveBeakCardPainter extends CustomPainter {
  _LiveBeakCardPainter({
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
    required this.cornerRadius,
    required this.beakHeight,
    required this.holeRect,
    required this.beakHolder,
  });

  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;
  final double cornerRadius;
  final double beakHeight;
  final Rect? holeRect;
  final _BeakLayoutHolder beakHolder;

  @override
  void paint(Canvas canvas, Size size) {
    CuGuideCardPainter(
      fillColor: fillColor,
      borderColor: borderColor,
      shadowColor: shadowColor,
      cornerRadius: cornerRadius,
      beakSide: beakHolder.beakSide,
      beakOffset: beakHolder.beakOffset,
      beakHeight: beakHeight,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _LiveBeakCardPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.holeRect != holeRect;
}

/// 空间评分定位器：避开安全区与高亮目标，空间不足时平滑退化为居中卡片
class _GuideCardLayoutDelegate extends SingleChildLayoutDelegate {
  const _GuideCardLayoutDelegate({
    required this.holeRect,
    required this.preferredPlacement,
    required this.safeArea,
    required this.edgeMargin,
    required this.targetGap,
    required this.beakHeight,
    required this.maxWidth,
    required this.minWidth,
    required this.beakHolder,
  });

  final Rect? holeRect;
  final CuGuidePlacement preferredPlacement;
  final EdgeInsets safeArea;
  final double edgeMargin;
  final double targetGap;
  final double beakHeight;
  final double maxWidth;
  final double minWidth;
  final _BeakLayoutHolder beakHolder;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final horizontalReserve = safeArea.left + safeArea.right + edgeMargin * 2;
    final verticalReserve = safeArea.top + safeArea.bottom + edgeMargin * 2;
    final availableWidth = math.max(
      0.0,
      constraints.maxWidth - horizontalReserve,
    );
    final availableHeight = math.max(
      0.0,
      constraints.maxHeight - verticalReserve,
    );
    final effectiveMaxWidth = math.min(maxWidth + beakHeight * 2, availableWidth);
    final effectiveMinWidth = math.min(minWidth + beakHeight * 2, effectiveMaxWidth);
    return BoxConstraints(
      minWidth: effectiveMinWidth,
      maxWidth: effectiveMaxWidth,
      maxHeight: availableHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = safeArea.left + edgeMargin;
    final maxX = math.max(minX, size.width - safeArea.right - edgeMargin - childSize.width);
    final minY = safeArea.top + edgeMargin;
    final maxY = math.max(minY, size.height - safeArea.bottom - edgeMargin - childSize.height);

    final hole = holeRect;
    if (hole == null) {
      beakHolder.beakSide = null;
      beakHolder.beakOffset = 0;
      return Offset(
        ((size.width - childSize.width) / 2).clamp(minX, maxX),
        ((size.height - childSize.height) / 2).clamp(minY, maxY),
      );
    }

    // 卡片四周已有 beakHeight 透明留白，间距扣除该值使尖角恰好距离目标 targetGap
    final gap = math.max(0.0, targetGap - beakHeight);
    final topSpace = hole.top - minY - gap;
    final bottomSpace = (size.height - safeArea.bottom - edgeMargin) - hole.bottom - gap;
    final leftSpace = hole.left - minX - gap;
    final rightSpace = (size.width - safeArea.right - edgeMargin) - hole.right - gap;

    final candidates = <_SideCandidate>[
      _SideCandidate(
        placement: CuGuidePlacement.bottom,
        clearance: bottomSpace - childSize.height,
      ),
      _SideCandidate(
        placement: CuGuidePlacement.top,
        clearance: topSpace - childSize.height,
      ),
      _SideCandidate(
        placement: CuGuidePlacement.right,
        clearance: rightSpace - childSize.width,
      ),
      _SideCandidate(
        placement: CuGuidePlacement.left,
        clearance: leftSpace - childSize.width,
      ),
    ];

    CuGuidePlacement? chosen;
    if (preferredPlacement != CuGuidePlacement.auto) {
      final preferred = candidates.firstWhere(
        (candidate) => candidate.placement == preferredPlacement,
      );
      if (preferred.clearance >= 0) {
        chosen = preferred.placement;
      }
    }

    if (chosen == null) {
      final fitting = candidates.where((candidate) => candidate.clearance >= 0).toList();
      if (fitting.isNotEmpty) {
        fitting.sort((a, b) => b.clearance.compareTo(a.clearance));
        chosen = fitting.first.placement;
      }
    }

    if (chosen == null) {
      beakHolder.beakSide = null;
      beakHolder.beakOffset = 0;
      return Offset(
        ((size.width - childSize.width) / 2).clamp(minX, maxX),
        ((size.height - childSize.height) / 2).clamp(minY, maxY),
      );
    }

    switch (chosen) {
      case CuGuidePlacement.bottom:
        final dx = (hole.center.dx - childSize.width / 2).clamp(minX, maxX);
        final dy = (hole.bottom + gap).clamp(minY, maxY);
        beakHolder.beakSide = CuGuideBeakSide.top;
        beakHolder.beakOffset = hole.center.dx - dx;
        return Offset(dx, dy);
      case CuGuidePlacement.top:
        final dx = (hole.center.dx - childSize.width / 2).clamp(minX, maxX);
        final dy = (hole.top - gap - childSize.height).clamp(minY, maxY);
        beakHolder.beakSide = CuGuideBeakSide.bottom;
        beakHolder.beakOffset = hole.center.dx - dx;
        return Offset(dx, dy);
      case CuGuidePlacement.right:
        final dx = (hole.right + gap).clamp(minX, maxX);
        final dy = (hole.center.dy - childSize.height / 2).clamp(minY, maxY);
        beakHolder.beakSide = CuGuideBeakSide.left;
        beakHolder.beakOffset = hole.center.dy - dy;
        return Offset(dx, dy);
      case CuGuidePlacement.left:
        final dx = (hole.left - gap - childSize.width).clamp(minX, maxX);
        final dy = (hole.center.dy - childSize.height / 2).clamp(minY, maxY);
        beakHolder.beakSide = CuGuideBeakSide.right;
        beakHolder.beakOffset = hole.center.dy - dy;
        return Offset(dx, dy);
      case CuGuidePlacement.auto:
        beakHolder.beakSide = null;
        beakHolder.beakOffset = 0;
        return Offset(
          ((size.width - childSize.width) / 2).clamp(minX, maxX),
          ((size.height - childSize.height) / 2).clamp(minY, maxY),
        );
    }
  }

  @override
  bool shouldRelayout(covariant _GuideCardLayoutDelegate oldDelegate) =>
      oldDelegate.holeRect != holeRect ||
      oldDelegate.preferredPlacement != preferredPlacement ||
      oldDelegate.safeArea != safeArea ||
      oldDelegate.maxWidth != maxWidth ||
      oldDelegate.minWidth != minWidth;
}

class _SideCandidate {
  const _SideCandidate({required this.placement, required this.clearance});

  final CuGuidePlacement placement;
  final double clearance;
}
