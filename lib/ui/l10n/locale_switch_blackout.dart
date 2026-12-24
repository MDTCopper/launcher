import 'dart:async';

import 'package:flutter/material.dart';

/// 语言切换全屏黑屏转场宿主
///
/// 转场流程：淡入纯黑 → 在完全遮罩下执行语言切换回调并等待首帧落定 → 淡出黑幕。
/// 转场全过程拦截指针、焦点、键盘与返回键，禁止任何交互；进行中忽略重复触发。
class LocaleSwitchBlackoutHost extends StatefulWidget {
  const LocaleSwitchBlackoutHost({
    super.key,
    required this.child,
    this.fadeInDuration = const Duration(milliseconds: 180),
    this.holdDuration = const Duration(milliseconds: 90),
    this.fadeOutDuration = const Duration(milliseconds: 220),
  });

  final Widget child;
  final Duration fadeInDuration;
  final Duration holdDuration;
  final Duration fadeOutDuration;

  @override
  State<LocaleSwitchBlackoutHost> createState() =>
      LocaleSwitchBlackoutHostState();
}

class LocaleSwitchBlackoutHostState extends State<LocaleSwitchBlackoutHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 0.0,
  );
  final FocusNode _blockerFocusNode = FocusNode(
    debugLabel: 'LocaleSwitchBlackoutBlocker',
  );
  bool _transitioning = false;

  /// 当前是否正处于黑屏转场锁定期间
  bool get isTransitioning => _transitioning;

  /// 执行一次完整的黑屏转场；若已在转场中则直接忽略
  Future<void> runTransition(VoidCallback onApply) async {
    if (_transitioning || !mounted) return;
    _transitioning = true;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {});
    _blockerFocusNode.requestFocus();

    try {
      // 1. 淡入纯黑遮罩
      _controller.duration = widget.fadeInDuration;
      await _controller.forward(from: 0.0);
      if (!mounted) return;

      // 2. 在完全黑屏状态下切换语言，并等待新语言界面首帧稳定
      onApply();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (widget.holdDuration > Duration.zero) {
        await Future<void>.delayed(widget.holdDuration);
      }
      if (!mounted) return;

      // 3. 淡出黑幕露出新语言界面
      _controller.duration = widget.fadeOutDuration;
      await _controller.reverse(from: 1.0);
    } finally {
      if (mounted) {
        _controller.value = 0.0;
        setState(() => _transitioning = false);
      } else {
        _transitioning = false;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _blockerFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = PopScope(
      canPop: !_transitioning,
      child: AbsorbPointer(
        absorbing: _transitioning,
        child: FocusScope(
          canRequestFocus: !_transitioning,
          descendantsAreFocusable: !_transitioning,
          descendantsAreTraversable: !_transitioning,
          child: widget.child,
        ),
      ),
    );

    if (!_transitioning) return content;

    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        Positioned.fill(
          child: Focus(
            focusNode: _blockerFocusNode,
            autofocus: true,
            onKeyEvent: (_, _) => KeyEventResult.handled,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final curved = _controller.status == AnimationStatus.reverse
                    ? Curves.easeOutCubic.transform(
                        _controller.value.clamp(0.0, 1.0),
                      )
                    : Curves.easeInCubic.transform(
                        _controller.value.clamp(0.0, 1.0),
                      );
                return ModalBarrier(
                  key: const ValueKey('localeSwitchBlackoutBarrier'),
                  dismissible: false,
                  color: Colors.black.withValues(alpha: curved),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
