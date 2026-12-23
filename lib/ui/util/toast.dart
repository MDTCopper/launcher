import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';

/// L3 轻量瞬时确认条（toast）：**独立于通知**的单条浮层，底部居中、自动消失
///
/// 定位差异：
/// - toast = 轻提示，全局最多一条，新的原地替换旧的并重置计时器，不堆叠、无按钮
/// - notification = L5 壳层系统通知（`showFeedbackNotice`），带动作与同源合并
///
/// 用法：`showToast(text: '已复制房间码', icon: CuIcons.check, tone: CuNoticeTone.success)`
void showToast({
  required String text,
  IconData? icon,
  CuNoticeTone tone = CuNoticeTone.info,
  Duration duration = const Duration(milliseconds: 2400),
  BuildContext? context,
}) {
  ToastManager.show(
    text: text,
    icon: icon,
    tone: tone,
    duration: duration,
    context: context,
  );
}

class ToastManager {
  ToastManager._();

  /// 桌面端底部额外避让高度（供主页启动舱等底部浮层写入）
  static final ValueNotifier<double> extraBottomReserve = ValueNotifier<double>(
    0,
  );

  static final _key = GlobalKey<_ToastWidgetState>();
  static final _widget = _ToastWidget(key: _key);

  static OverlayEntry? _entry;

  @visibleForTesting
  static void debugReset() {
    _removeEntry();
    extraBottomReserve.value = 0;
  }

  static void show({
    required String text,
    IconData? icon,
    CuNoticeTone tone = CuNoticeTone.info,
    Duration duration = const Duration(milliseconds: 2400),
    BuildContext? context,
  }) {
    final ctx = context ?? PageKeyProvider.shellKey.currentContext;
    if (ctx == null) return;

    _ensureEntry(ctx);
    final state = _key.currentState;
    if (state != null && state.mounted) {
      state.show(text: text, icon: icon, tone: tone, duration: duration);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _key.currentState?.show(
        text: text,
        icon: icon,
        tone: tone,
        duration: duration,
      );
    });
  }

  static void _ensureEntry(BuildContext context) {
    if (_entry != null && (_entry?.mounted ?? false)) return;
    _entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: _ToastAnchor(child: _widget),
        ),
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  static void _removeEntry() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _ToastAnchor extends StatelessWidget {
  const _ToastAnchor({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final isPortrait = AppBreakpoints.isPortraitLayout(size);
    final bottomNavState = ShellBottomNavInsets.maybeOf(context);

    if (isPortrait) {
      if (bottomNavState != null && bottomNavState.active) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.group + safe.left,
              right: AppSpacing.group + safe.right,
              bottom: bottomNavState.bottomReserve + AppSpacing.group,
            ),
            child: child,
          ),
        );
      }
      return ValueListenableBuilder<double>(
        valueListenable: ToastManager.extraBottomReserve,
        builder: (context, extraReserve, _) {
          final baseReserve = math.max(safe.bottom, extraReserve);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.group + safe.left,
                right: AppSpacing.group + safe.right,
                bottom: baseReserve + AppSpacing.group,
              ),
              child: child,
            ),
          );
        },
      );
    }

    return ValueListenableBuilder<double>(
      valueListenable: ToastManager.extraBottomReserve,
      builder: (context, extraReserve, _) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.section + safe.left,
              right: AppSpacing.section + safe.right,
              bottom: AppSpacing.block + extraReserve + safe.bottom,
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _ToastWidget extends StatefulWidget {
  const _ToastWidget({super.key});

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  static const _kEnterDuration = Duration(milliseconds: 150);
  static const _kExitDuration = Duration(milliseconds: 120);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _kEnterDuration,
    reverseDuration: _kExitDuration,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeIn,
  );
  late final Animation<double> _translateY = Tween<double>(
    begin: 6.0,
    end: 0.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  Timer? _timer;
  int _epoch = 0;
  String _text = '';
  IconData? _icon;
  CuNoticeTone _tone = CuNoticeTone.info;

  bool get _animationsDisabled =>
      mounted && MediaQuery.disableAnimationsOf(context);

  void show({
    required String text,
    IconData? icon,
    required CuNoticeTone tone,
    required Duration duration,
  }) {
    _epoch++;
    _timer?.cancel();
    setState(() {
      _text = text;
      _icon = icon;
      _tone = tone;
    });
    if (_animationsDisabled) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
    _timer = Timer(duration, _hide);
  }

  Future<void> _hide() async {
    if (!mounted) return;
    final hideEpoch = _epoch;
    if (_animationsDisabled) {
      _controller.value = 0.0;
      if (mounted && hideEpoch == _epoch) {
        ToastManager._removeEntry();
      }
      return;
    }
    await _controller.reverse();
    if (!mounted || hideEpoch != _epoch) return;
    ToastManager._removeEntry();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Color _iconColor(AppColors colors, CuNoticeTone tone) => switch (tone) {
    CuNoticeTone.info => colors.accentText,
    CuNoticeTone.success => colors.success,
    CuNoticeTone.warning => colors.warning,
    CuNoticeTone.danger => colors.error,
    CuNoticeTone.note => colors.itemSecondary,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _translateY.value),
            child: child,
          ),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.itemShape,
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withAlpha(24),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          animationDuration: Duration.zero,
          color: colors.elevatedBackground,
          borderRadius: AppRadius.itemShape,
          clipBehavior: Clip.antiAlias,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: AppRadius.itemShape,
              border: Border.all(color: colors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.related,
              children: [
                if (_icon != null)
                  Icon(_icon, size: 16, color: _iconColor(colors, _tone)),
                Flexible(
                  child: Text(
                    _text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
