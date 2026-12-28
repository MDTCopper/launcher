import 'dart:async';

import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 壳层系统通知动作按钮样式
enum CuNoticeActionStyle { quiet, plain }

/// 壳层系统通知单动作定义
class CuNoticeAction {
  const CuNoticeAction({
    required this.label,
    required this.onTap,
    this.icon,
    this.style = CuNoticeActionStyle.quiet,
    this.dismissOnTap = true,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final CuNoticeActionStyle style;
  final bool dismissOnTap;
}

/// 通知样式（旧接口保留）
///
/// 轻提示（toast）走 `ui/util/toast.dart` 的 `showToast`。
enum NoticeStyle {
  /// 壳层系统通知卡片（默认）
  card,

  /// 兼容旧 banner 参数，统一路由到新通知卡条
  banner,
}

/// L5 壳层系统通知推荐入口
void showFeedbackNotice({
  required String title,
  String? content,
  CuNoticeTone tone = CuNoticeTone.info,
  IconData? icon,
  CuNoticeAction? action,
  String? groupKey,
  bool sticky = false,
  Duration? duration,
  bool? writeLog,
  BuildContext? context,
}) => NotificationManager.showFeedbackNotice(
  title: title,
  content: content,
  tone: tone,
  icon: icon,
  action: action,
  groupKey: groupKey,
  sticky: sticky,
  duration: duration,
  writeLog: writeLog,
  context: context,
);

@Deprecated('请改用 showToast / showFeedbackNotice / 页内 CuNotice')
void addNotice({
  IconData? icon,
  String? title,
  String? content,
  VoidCallback? onTap,
  Duration duration = const Duration(seconds: 5),
  NoticeStyle style = NoticeStyle.card,
}) => NotificationManager.addNotice(
  content: content,
  title: title,
  icon: icon,
  onTap: onTap,
  duration: duration,
  style: style,
);

@Deprecated('请改用 showToast / showFeedbackNotice / 页内 CuNotice')
void addNoticeWidget({
  required Widget widget,
  VoidCallback? onTap,
  Duration duration = const Duration(seconds: 5),
  NoticeStyle style = NoticeStyle.card,
}) => NotificationManager.addNoticeWidget(
  widget: widget,
  onTap: onTap,
  duration: duration,
  style: style,
);

class NotificationManager {
  static final NotificationManager _instance = NotificationManager._();
  factory NotificationManager() => _instance;
  NotificationManager._();

  /// 桌面端右下角额外底部避让高度（供主页启动舱等底部浮层写入）
  static final ValueNotifier<double> extraBottomReserve = ValueNotifier<double>(
    0,
  );

  /// 仅用于单测观测通知落盘日志
  @visibleForTesting
  static void Function(RunTimeLogType type, String message, String? tag)?
  debugLogObserver;

  static final _globalKey = GlobalKey<_NotificationWidgetState>();
  static final NotificationWidget _widget = NotificationWidget(
    key: _globalKey,
    onDismiss: () {
      try {
        final entry = _overlayEntry;
        _overlayEntry = null;
        if (entry != null && entry.mounted) entry.remove();
      } catch (_) {
        return;
      }
    },
  );

  static OverlayEntry? _overlayEntry;
  static Future<void>? _showFuture;

  @visibleForTesting
  static bool get debugHasOverlayEntry =>
      _overlayEntry != null && (_overlayEntry?.mounted ?? false);

  @visibleForTesting
  static void debugReset() {
    _showFuture = null;
    final entry = _overlayEntry;
    _overlayEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
    extraBottomReserve.value = 0;
    debugLogObserver = null;
  }

  static Duration _defaultDurationForTone(CuNoticeTone tone) => switch (tone) {
    CuNoticeTone.info ||
    CuNoticeTone.success ||
    CuNoticeTone.note => const Duration(seconds: 4),
    CuNoticeTone.warning => const Duration(seconds: 6),
    CuNoticeTone.danger => const Duration(seconds: 8),
  };

  static CuNoticeTone _inferToneFromIcon(IconData? icon) {
    if (icon == null) return CuNoticeTone.info;
    if (icon == CuIcons.error ||
        icon == CuIcons.error ||
        icon == CuIcons.error ||
        icon == CuIcons.error ||
        icon == CuIcons.warning ||
        icon == CuIcons.error ||
        icon == CuIcons.error) {
      return CuNoticeTone.danger;
    }
    if (icon == CuIcons.warning ||
        icon == CuIcons.warning ||
        icon == CuIcons.warning ||
        icon == CuIcons.warning ||
        icon == CuIcons.warning) {
      return CuNoticeTone.warning;
    }
    if (icon == CuIcons.check ||
        icon == CuIcons.checkCircle ||
        icon == CuIcons.checkCircle ||
        icon == CuIcons.check) {
      return CuNoticeTone.success;
    }
    return CuNoticeTone.info;
  }

  /// L5 壳层系统通知
  static void showFeedbackNotice({
    required String title,
    String? content,
    CuNoticeTone tone = CuNoticeTone.info,
    IconData? icon,
    CuNoticeAction? action,
    String? groupKey,
    bool sticky = false,
    Duration? duration,
    bool? writeLog,
    BuildContext? context,
  }) async {
    final shouldWriteLog = writeLog ?? (tone == CuNoticeTone.danger);
    if (shouldWriteLog) {
      final message = [
        title,
        if (content != null && content.isNotEmpty) content,
      ].join('：');
      final cleaned = removeNewlines(message);
      addLog(.error, cleaned, tag: 'Notice');
      debugLogObserver?.call(.error, cleaned, 'Notice');
    }

    context ??= PageKeyProvider.shellKey.currentContext;
    if (context == null) return;

    final resolvedDuration = sticky
        ? null
        : (duration ?? _defaultDurationForTone(tone));

    await _show(context).then((_) {
      _globalKey.currentState?.addFeedbackItem(
        title: title,
        content: content,
        tone: tone,
        icon: icon,
        action: action,
        groupKey: groupKey,
        sticky: sticky,
        duration: resolvedDuration,
      );
    });
  }

  @Deprecated('请改用 showToast / showFeedbackNotice / 页内 CuNotice')
  static void addNotice({
    BuildContext? context,
    IconData? icon,
    String? title,
    String? content,
    VoidCallback? onTap,
    Duration duration = const Duration(seconds: 5),
    NoticeStyle style = NoticeStyle.card,
  }) {
    final resolvedTitle = (title != null && title.isNotEmpty)
        ? title
        : (content ?? '');
    final resolvedContent = (title != null && title.isNotEmpty) ? content : null;
    if (resolvedTitle.isEmpty && resolvedContent == null) return;

    showFeedbackNotice(
      context: context,
      title: resolvedTitle,
      content: resolvedContent,
      tone: _inferToneFromIcon(icon),
      icon: icon,
      action: onTap != null
          ? CuNoticeAction(label: (context?.maybeL10n ?? AppL10n.current).commonView, onTap: onTap)
          : null,
      duration: duration,
    );
  }

  @Deprecated('请改用 showToast / showFeedbackNotice / 页内 CuNotice')
  static void addNoticeWidget({
    BuildContext? context,
    required Widget widget,
    VoidCallback? onTap,
    Duration duration = const Duration(seconds: 5),
    NoticeStyle style = NoticeStyle.card,
  }) async {
    context ??= PageKeyProvider.shellKey.currentContext;
    if (context == null) return;
    await _show(context).then((_) {
      _globalKey.currentState?.addCustomItem(
        widget: widget,
        action: onTap != null
            ? CuNoticeAction(label: (context?.maybeL10n ?? AppL10n.current).commonView, onTap: onTap)
            : null,
        duration: duration,
      );
    });
  }

  static Future<void> _show(BuildContext context) {
    if (_overlayEntry != null && (_overlayEntry?.mounted ?? false)) {
      return Future.value();
    }
    return _showFuture ??= _insert(context).whenComplete(() {
      _showFuture = null;
    });
  }

  static Future<void> _insert(BuildContext context) async {
    if (_overlayEntry != null && (_overlayEntry?.mounted ?? false)) return;
    _overlayEntry = OverlayEntry(
      builder: (_) => Positioned.fill(child: _widget),
    );
    Overlay.of(context).insert(_overlayEntry!);
    await WidgetsBinding.instance.endOfFrame;
  }
}

class NotificationWidget extends StatefulWidget {
  final VoidCallback onDismiss;

  const NotificationWidget({super.key, required this.onDismiss});

  @override
  State<StatefulWidget> createState() => _NotificationWidgetState();
}

class _NotificationWidgetState extends State<NotificationWidget> {
  static const int _desktopMaxVisible = 3;
  static const int _portraitMaxVisible = 2;
  static const double _desktopMaxWidth = 360.0;
  static const double _topBarHeight = 40.0;
  static const double _desktopStackPeek = 12.0;
  static const double _portraitStackPeek = 10.0;
  static const double _defaultCardHeight = 68.0;
  static const Duration _stackAnimDuration = Duration(milliseconds: 240);

  final _uuid = const Uuid();
  final List<_NoticeData> _itemList = [];
  final Map<String, double> _itemHeights = {};
  bool _stackHovered = false;
  Timer? _hoverExitTimer;

  bool get _isPortrait {
    if (!mounted) return false;
    return AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
  }

  int get _maxVisible =>
      _isPortrait ? _portraitMaxVisible : _desktopMaxVisible;

  @override
  void dispose() {
    _hoverExitTimer?.cancel();
    super.dispose();
  }

  void _onStackHoverEnter() {
    _hoverExitTimer?.cancel();
    _hoverExitTimer = null;
    if (!_stackHovered) {
      setState(() => _stackHovered = true);
    }
  }

  void _onStackHoverExit() {
    _hoverExitTimer?.cancel();
    _hoverExitTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      if (_stackHovered) {
        setState(() => _stackHovered = false);
      }
    });
  }

  void _onItemHeightChanged(String id, double height) {
    if (height <= 0) return;
    final prev = _itemHeights[id];
    if (prev != null && (prev - height).abs() < 0.5) return;
    _itemHeights[id] = height;
    if (mounted) {
      setState(() {});
    }
  }

  void addFeedbackItem({
    required String title,
    String? content,
    required CuNoticeTone tone,
    IconData? icon,
    CuNoticeAction? action,
    String? groupKey,
    required bool sticky,
    Duration? duration,
  }) {
    setState(() {
      if (groupKey != null) {
        final existingIndex = _itemList.indexWhere(
          (item) =>
              item.groupKey == groupKey && !item.isCustom && !item.dismissing,
        );
        if (existingIndex >= 0) {
          final existing = _itemList[existingIndex];
          _itemList[existingIndex] = existing.copyWith(
            title: title,
            content: content,
            tone: tone,
            icon: icon,
            action: action,
            sticky: sticky,
            duration: duration,
            count: existing.count + 1,
            revision: existing.revision + 1,
          );
          return;
        }
      }

      _itemList.add(
        _NoticeData(
          id: _uuid.v4(),
          title: title,
          content: content,
          tone: tone,
          icon: icon,
          action: action,
          groupKey: groupKey,
          sticky: sticky,
          duration: duration,
        ),
      );
      _enforceLimit();
    });
  }

  void addCustomItem({
    required Widget widget,
    CuNoticeAction? action,
    required Duration duration,
  }) {
    setState(() {
      _itemList.add(
        _NoticeData.custom(
          id: _uuid.v4(),
          customWidget: widget,
          action: action,
          duration: duration,
        ),
      );
      _enforceLimit();
    });
  }

  int get _activeCount => _itemList.where((item) => !item.dismissing).length;

  void _enforceLimit() {
    final limit = _maxVisible;
    while (_activeCount > limit) {
      var evictIndex = _itemList.indexWhere(
        (item) => !item.dismissing && !item.sticky,
      );
      if (evictIndex < 0) {
        evictIndex = _itemList.indexWhere((item) => !item.dismissing);
      }
      if (evictIndex < 0) break;
      _itemList[evictIndex] = _itemList[evictIndex].markDismissing();
    }
  }

  void _removeById(String id) {
    final index = _itemList.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _itemHeights.remove(id);
    setState(() {
      _itemList.removeAt(index);
      if (_itemList.isEmpty) {
        _stackHovered = false;
      }
    });
    if (_itemList.isEmpty) {
      widget.onDismiss();
    }
  }

  double _heightOf(String id) => _itemHeights[id] ?? _defaultCardHeight;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final isPortrait = AppBreakpoints.isPortraitLayout(size);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final stackDuration = disableAnimations
        ? Duration.zero
        : _stackAnimDuration;

    if (_itemList.isEmpty) return const SizedBox.shrink();

    final limit = isPortrait ? _portraitMaxVisible : _desktopMaxVisible;
    if (_activeCount > limit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(_enforceLimit);
      });
    }

    // 活跃条目的前→后深度（0 = 最新/最前，1 = 次新/叠在后一层，2 = 再后一层）
    final activeIds = <String>[
      for (final item in _itemList)
        if (!item.dismissing) item.id,
    ];
    final depthById = <String, int>{};
    for (var i = 0; i < activeIds.length; i++) {
      depthById[activeIds[i]] = activeIds.length - 1 - i;
    }

    final frontHeight = activeIds.isNotEmpty
        ? _heightOf(activeIds.last)
        : _heightOf(_itemList.last.id);

    if (isPortrait) {
      final visibleDepthCount = activeIds.length.clamp(1, _portraitMaxVisible);
      var stackHeight = frontHeight + (visibleDepthCount - 1) * _portraitStackPeek;
      for (final id in activeIds) {
        final h = _heightOf(id);
        if (h > stackHeight) stackHeight = h;
      }

      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(
            top: _topBarHeight + safe.top + AppSpacing.related,
            left: AppSpacing.group + safe.left,
            right: AppSpacing.group + safe.right,
          ),
          child: AnimatedContainer(
            duration: stackDuration,
            curve: Curves.easeOutCubic,
            height: stackHeight,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                for (var i = 0; i < _itemList.length; i++)
                  _buildStackedItem(
                    item: _itemList[i],
                    depth: depthById[_itemList[i].id] ??
                        (_itemList.length - 1 - i),
                    isPortrait: true,
                    expanded: false,
                    frontHeight: frontHeight,
                    activeIds: activeIds,
                    stackDuration: stackDuration,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final expanded = _stackHovered && activeIds.length > 1;
    double stackHeight;
    if (expanded) {
      stackHeight = 0;
      for (var i = 0; i < activeIds.length; i++) {
        stackHeight += _heightOf(activeIds[i]);
        if (i < activeIds.length - 1) stackHeight += AppSpacing.related;
      }
    } else {
      final visibleDepthCount = activeIds.length.clamp(1, _desktopMaxVisible);
      stackHeight = frontHeight + (visibleDepthCount - 1) * _desktopStackPeek;
      for (final id in activeIds) {
        final h = _heightOf(id);
        if (h > stackHeight) stackHeight = h;
      }
    }

    return ValueListenableBuilder<double>(
      valueListenable: NotificationManager.extraBottomReserve,
      builder: (context, extraReserve, _) {
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.only(
              right: AppSpacing.section + safe.right,
              bottom: AppSpacing.section + extraReserve + safe.bottom,
            ),
            child: MouseRegion(
              onEnter: (_) => _onStackHoverEnter(),
              onExit: (_) => _onStackHoverExit(),
              child: AnimatedContainer(
                duration: stackDuration,
                curve: Curves.easeOutCubic,
                width: _desktopMaxWidth,
                height: stackHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomRight,
                  children: [
                    for (var i = 0; i < _itemList.length; i++)
                      _buildStackedItem(
                        item: _itemList[i],
                        depth: depthById[_itemList[i].id] ??
                            (_itemList.length - 1 - i),
                        isPortrait: false,
                        expanded: expanded,
                        frontHeight: frontHeight,
                        activeIds: activeIds,
                        stackDuration: stackDuration,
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

  Widget _buildStackedItem({
    required _NoticeData item,
    required int depth,
    required bool isPortrait,
    required bool expanded,
    required double frontHeight,
    required List<String> activeIds,
    required Duration stackDuration,
  }) {
    final id = item.id;
    final myHeight = _heightOf(id);
    final clampedDepth = depth.clamp(0, 3);

    double offset;
    double scale;
    double stackOpacity;
    double elevation;

    if (expanded && !isPortrait) {
      // 悬停展开：按从新到旧向上依次排开，留出标准间距
      offset = 0;
      for (var j = activeIds.length - 1; j >= 0; j--) {
        if (activeIds[j] == id) break;
        offset += _heightOf(activeIds[j]) + AppSpacing.related;
      }
      scale = 1.0;
      stackOpacity = 1.0;
      elevation = 4.0;
    } else {
      final peek = isPortrait ? _portraitStackPeek : _desktopStackPeek;
      if (clampedDepth == 0) {
        offset = 0;
        scale = 1.0;
        stackOpacity = 1.0;
        elevation = 4.0;
      } else {
        // 让后层卡片的远端边缘固定露出 depth * peek，同时底/顶缘不越过前卡锚点
        offset = (frontHeight + clampedDepth * peek - myHeight).clamp(
          0.0,
          double.infinity,
        );
        scale = (1.0 - clampedDepth * 0.055).clamp(0.84, 1.0);
        stackOpacity = switch (clampedDepth) {
          1 => 0.92,
          2 => 0.80,
          _ => 0.68,
        };
        elevation = clampedDepth == 1 ? 2.5 : 1.5;
      }
    }

    final isBehindCollapsed = !expanded && clampedDepth > 0;
    final noticeChild = _NoticeItem(
      key: ValueKey(id),
      item: item,
      isPortrait: isPortrait,
      stackDepth: clampedDepth,
      stackExpanded: expanded,
      stackHovered: _stackHovered,
      cardElevation: elevation,
      onHeightChanged: (h) => _onItemHeightChanged(id, h),
      onRemove: () => _removeById(id),
    );

    final scaled = AnimatedScale(
      scale: scale,
      alignment: isPortrait ? Alignment.bottomCenter : Alignment.topCenter,
      duration: stackDuration,
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: stackOpacity,
        duration: stackDuration,
        curve: Curves.easeOutCubic,
        child: IgnorePointer(
          ignoring: isBehindCollapsed || item.dismissing,
          child: noticeChild,
        ),
      ),
    );

    if (isPortrait) {
      return AnimatedPositioned(
        key: ValueKey('pos_$id'),
        duration: stackDuration,
        curve: Curves.easeOutCubic,
        top: offset,
        left: 0,
        right: 0,
        child: scaled,
      );
    }

    return AnimatedPositioned(
      key: ValueKey('pos_$id'),
      duration: stackDuration,
      curve: Curves.easeOutCubic,
      bottom: offset,
      right: 0,
      child: scaled,
    );
  }
}

class _MeasureSize extends StatefulWidget {
  const _MeasureSize({required this.onChange, required this.child});

  final ValueChanged<Size> onChange;
  final Widget child;

  @override
  State<_MeasureSize> createState() => _MeasureSizeState();
}

class _MeasureSizeState extends State<_MeasureSize> {
  Size? _lastSize;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size;
      if (size != null && size != _lastSize) {
        _lastSize = size;
        widget.onChange(size);
      }
    });
    return widget.child;
  }
}

class _NoticeItem extends StatefulWidget {
  const _NoticeItem({
    super.key,
    required this.item,
    required this.isPortrait,
    required this.onRemove,
    required this.onHeightChanged,
    this.stackDepth = 0,
    this.stackExpanded = false,
    this.stackHovered = false,
    this.cardElevation = 4.0,
  });

  final _NoticeData item;
  final bool isPortrait;
  final VoidCallback onRemove;
  final ValueChanged<double> onHeightChanged;
  final int stackDepth;
  final bool stackExpanded;
  final bool stackHovered;
  final double cardElevation;

  @override
  State<_NoticeItem> createState() => _NoticeItemState();
}

class _NoticeItemState extends State<_NoticeItem>
    with TickerProviderStateMixin {
  static const _kEnterDuration = Duration(milliseconds: 240);
  static const _kExitDuration = Duration(milliseconds: 200);
  static const _kMinResumeDuration = Duration(milliseconds: 1500);
  static const _kDismissDistance = 100.0;

  late final AnimationController _enterController;
  late final AnimationController _exitController;
  late final AnimationController _dragBackController;
  late final CurvedAnimation _dragBackCurve;
  late final CurvedAnimation _enterMotionCurve;
  late final CurvedAnimation _enterOpacityCurve;
  late final CurvedAnimation _exitCurve;
  late final Animation<double> _enterScaleAnim;

  Timer? _timer;
  DateTime? _timerStartedAt;
  Duration? _remainingDuration;
  bool _hovered = false;
  bool _removing = false;
  double _dragX = 0;
  double _dragBackStart = 0;
  double _exitStartOpacity = 1.0;
  double _exitStartScale = 1.0;

  bool get _animationsDisabled =>
      mounted && MediaQuery.disableAnimationsOf(context);

  bool get _isPausedByHover => _hovered || widget.stackHovered;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: _kEnterDuration,
    );
    _enterMotionCurve = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOutCubic,
    );
    _enterOpacityCurve = CurvedAnimation(
      parent: _enterController,
      curve: const Interval(0.08, 1.0, curve: Curves.easeOutCubic),
    );
    _enterScaleAnim = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(_enterMotionCurve);
    _exitController =
        AnimationController(vsync: this, duration: _kExitDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              widget.onRemove();
            }
          });
    _exitCurve = CurvedAnimation(
      parent: _exitController,
      curve: Curves.easeInCubic,
    );
    _dragBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _dragBackCurve = CurvedAnimation(
      parent: _dragBackController,
      curve: Curves.easeOutCubic,
    );
    _dragBackController.addListener(() {
      setState(() {
        _dragX = _dragBackStart * (1 - _dragBackCurve.value);
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.item.dismissing) {
        _dismiss();
        return;
      }
      if (_animationsDisabled) {
        _enterController.value = 1.0;
      } else {
        _enterController.forward();
      }
    });

    _resetTimer();
  }

  @override
  void didUpdateWidget(covariant _NoticeItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.dismissing && !_removing) {
      _dismiss();
      return;
    }
    if (oldWidget.stackHovered != widget.stackHovered) {
      if (_isPausedByHover) {
        _pauseTimer();
      } else {
        _resumeTimer();
      }
    }
    if (oldWidget.item.revision != widget.item.revision ||
        oldWidget.item.sticky != widget.item.sticky ||
        oldWidget.item.duration != widget.item.duration) {
      _resetTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _enterMotionCurve.dispose();
    _enterOpacityCurve.dispose();
    _exitCurve.dispose();
    _dragBackCurve.dispose();
    _enterController.dispose();
    _exitController.dispose();
    _dragBackController.dispose();
    super.dispose();
  }

  void _resetTimer() {
    _timer?.cancel();
    _timer = null;
    _timerStartedAt = null;
    _remainingDuration = widget.item.sticky ? null : widget.item.duration;
    if (!_isPausedByHover && !_removing) {
      _startTimerIfNeeded();
    }
  }

  void _startTimerIfNeeded() {
    final remaining = _remainingDuration;
    if (widget.item.sticky || remaining == null || _removing) return;
    _timer?.cancel();
    _timerStartedAt = DateTime.now();
    _timer = Timer(remaining, _dismiss);
  }

  void _pauseTimer() {
    if (_timer == null || widget.item.sticky || _removing) return;
    _timer?.cancel();
    _timer = null;
    if (_timerStartedAt != null && _remainingDuration != null) {
      final elapsed = DateTime.now().difference(_timerStartedAt!);
      final left = _remainingDuration! - elapsed;
      _remainingDuration = left < _kMinResumeDuration
          ? _kMinResumeDuration
          : left;
    }
    _timerStartedAt = null;
  }

  void _resumeTimer() {
    if (widget.item.sticky || _removing || _isPausedByHover) return;
    if (_remainingDuration != null &&
        _remainingDuration! < _kMinResumeDuration) {
      _remainingDuration = _kMinResumeDuration;
    }
    _startTimerIfNeeded();
  }

  void _dismiss() {
    if (!mounted || _removing) return;
    _timer?.cancel();
    _timer = null;
    _dragBackController.stop();
    _enterController.stop();
    if (_animationsDisabled) {
      _removing = true;
      widget.onRemove();
      return;
    }
    _exitStartOpacity = _enterOpacityCurve.value.clamp(0.0, 1.0);
    _exitStartScale = _enterScaleAnim.value;
    setState(() {
      _removing = true;
    });
    if (_exitStartOpacity <= 0.01) {
      widget.onRemove();
    } else {
      _exitController.forward(from: 0);
    }
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_removing || widget.isPortrait) return;
    _dragBackController.stop();
    setState(() {
      _dragX = (_dragX + d.delta.dx).clamp(0.0, _kDismissDistance * 1.5);
    });
  }

  void _onDragEnd(DragEndDetails d) {
    if (_removing || widget.isPortrait) return;
    if (_dragX >= _kDismissDistance) {
      _dismiss();
    } else {
      _dragBackStart = _dragX;
      _dragBackController.forward(from: 0);
    }
  }

  (Color iconColor, IconData defaultIcon) _toneStyle(
    AppColors colors,
    CuNoticeTone tone,
  ) => switch (tone) {
    CuNoticeTone.info => (colors.interactive, CuIcons.info),
    CuNoticeTone.success => (colors.success, CuIcons.checkCircle),
    CuNoticeTone.warning => (colors.warning, CuIcons.warning),
    CuNoticeTone.danger => (colors.error, CuIcons.error),
    CuNoticeTone.note => (colors.itemSecondary, CuIcons.lightbulb),
  };

  @override
  Widget build(BuildContext context) {
    final enterBeginOffset = widget.isPortrait
        ? const Offset(0, -0.22)
        : const Offset(0, 0.16);
    final enterPosition = Tween(begin: enterBeginOffset, end: Offset.zero)
        .animate(_enterMotionCurve);

    // 叠在后层被顶掉时向上/下轻退，最前层关闭或滑走时向右/上轻退
    final exitOffset = widget.isPortrait
        ? const Offset(0, -0.18)
        : (widget.stackDepth > 0 && !widget.stackExpanded)
        ? const Offset(0, -0.14)
        : const Offset(0.12, 0);
    final exitPosition = _removing
        ? Tween(begin: Offset.zero, end: exitOffset).animate(_exitCurve)
        : const AlwaysStoppedAnimation(Offset.zero);
    final exitOpacity = _removing
        ? Tween(begin: _exitStartOpacity, end: 0.0).animate(_exitCurve)
        : const AlwaysStoppedAnimation(1.0);
    final exitScale = _removing
        ? Tween(begin: _exitStartScale, end: 0.92).animate(_exitCurve)
        : const AlwaysStoppedAnimation(1.0);

    final Widget cardWidget;
    if (widget.item.isCustom) {
      final action = widget.item.action;
      cardWidget = action == null
          ? widget.item.customWidget!
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                action.onTap();
                if (action.dismissOnTap) _dismiss();
              },
              child: widget.item.customWidget!,
            );
    } else {
      cardWidget = _buildFeedbackCard(context);
    }

    Widget content = _MeasureSize(
      onChange: (size) => widget.onHeightChanged(size.height),
      child: cardWidget,
    );

    content = FadeTransition(
      opacity: _removing ? exitOpacity : _enterOpacityCurve,
      child: SlideTransition(
        position: _removing ? exitPosition : enterPosition,
        child: ScaleTransition(
          scale: _removing ? exitScale : _enterScaleAnim,
          alignment: widget.isPortrait
              ? Alignment.topCenter
              : Alignment.bottomCenter,
          child: content,
        ),
      ),
    );

    if (!widget.isPortrait) {
      content = Transform.translate(offset: Offset(_dragX, 0), child: content);
      content = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        child: content,
      );
      content = MouseRegion(
        onEnter: (_) {
          _hovered = true;
          _pauseTimer();
        },
        onExit: (_) {
          _hovered = false;
          _resumeTimer();
        },
        child: content,
      );
    }

    return content;
  }

  Widget _buildFeedbackCard(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final item = widget.item;
    final (iconColor, defaultIcon) = _toneStyle(colors, item.tone);
    final resolvedIcon = item.icon ?? defaultIcon;
    final action = item.action;
    final hasContent = item.content != null && item.content!.isNotEmpty;

    const radius = 8.0;
    final hideContent = !widget.stackExpanded && widget.stackDepth > 0;
    return Material(
      animationDuration: Duration.zero,
      color: colors.cardBackground,
      elevation: widget.cardElevation,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: widget.isPortrait ? null : 320,
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: colors.border),
        ),
        child: AnimatedOpacity(
          opacity: hideContent ? 0.0 : 1.0,
          duration: _animationsDisabled
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: hasContent
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                spacing: 10,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(resolvedIcon, size: 16, color: iconColor),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasContent ? 2 : 0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          Row(
                            spacing: AppSpacing.tight,
                            children: [
                              Flexible(
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.itemPrimary,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              if (item.count > 1)
                                CuBadge(
                                  label: '×${item.count}',
                                  tone: switch (item.tone) {
                                    CuNoticeTone.info => CuBadgeTone.accent,
                                    CuNoticeTone.success => CuBadgeTone.success,
                                    CuNoticeTone.warning => CuBadgeTone.warning,
                                    CuNoticeTone.danger => CuBadgeTone.danger,
                                    CuNoticeTone.note => CuBadgeTone.neutral,
                                  },
                                ),
                            ],
                          ),
                          if (hasContent)
                            Text(
                              item.content!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.itemSecondary,
                                height: 1.45,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  CuIconButton(
                    icon: CuIcons.close,
                    size: 24,
                    iconSize: 14,
                    hint: (context.maybeL10n ?? AppL10n.current).commonClose,
                    onTap: _dismiss,
                  ),
                ],
              ),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10, left: 38),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: CuButton(
                      label: action.label,
                      icon: action.icon,
                      size: CuButtonSize.compact,
                      kind: CuButtonKind.plain,
                      onTap: () {
                        action.onTap();
                        if (action.dismissOnTap) {
                          _dismiss();
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeData {
  _NoticeData({
    required this.id,
    required this.title,
    this.content,
    this.tone = CuNoticeTone.info,
    this.icon,
    this.action,
    this.groupKey,
    this.sticky = false,
    this.duration,
    this.count = 1,
    this.revision = 0,
    this.dismissing = false,
  }) : customWidget = null,
       isCustom = false;

  _NoticeData.custom({
    required this.id,
    required Widget this.customWidget,
    this.action,
    required this.duration,
    this.dismissing = false,
  }) : title = '',
       content = null,
       tone = CuNoticeTone.info,
       icon = null,
       groupKey = null,
       sticky = false,
       count = 1,
       revision = 0,
       isCustom = true;

  final String id;
  final String title;
  final String? content;
  final CuNoticeTone tone;
  final IconData? icon;
  final CuNoticeAction? action;
  final String? groupKey;
  final bool sticky;
  final Duration? duration;
  final int count;
  final int revision;
  final bool dismissing;
  final Widget? customWidget;
  final bool isCustom;

  _NoticeData copyWith({
    String? title,
    String? content,
    CuNoticeTone? tone,
    IconData? icon,
    CuNoticeAction? action,
    bool? sticky,
    Duration? duration,
    int? count,
    int? revision,
    bool? dismissing,
  }) {
    return _NoticeData(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      tone: tone ?? this.tone,
      icon: icon ?? this.icon,
      action: action ?? this.action,
      groupKey: groupKey,
      sticky: sticky ?? this.sticky,
      duration: duration ?? this.duration,
      count: count ?? this.count,
      revision: revision ?? this.revision,
      dismissing: dismissing ?? this.dismissing,
    );
  }

  _NoticeData markDismissing() {
    if (dismissing) return this;
    if (isCustom) {
      return _NoticeData.custom(
        id: id,
        customWidget: customWidget!,
        action: action,
        duration: duration,
        dismissing: true,
      );
    }
    return copyWith(dismissing: true);
  }
}

/// 将业务层 [FeedbackTone] 映射为 UI 层 [CuNoticeTone]
CuNoticeTone resolveFeedbackTone(FeedbackTone tone) => switch (tone) {
  FeedbackTone.info => CuNoticeTone.info,
  FeedbackTone.success => CuNoticeTone.success,
  FeedbackTone.warning => CuNoticeTone.warning,
  FeedbackTone.danger => CuNoticeTone.danger,
};

/// 将业务层 [FeedbackIcon] 映射为 UI 层图标
IconData resolveFeedbackIcon(FeedbackIcon icon) => switch (icon) {
  FeedbackIcon.info => CuIcons.info,
  FeedbackIcon.success => CuIcons.checkCircle,
  FeedbackIcon.warning => CuIcons.warning,
  FeedbackIcon.error => CuIcons.error,
  FeedbackIcon.close => CuIcons.close,
  FeedbackIcon.check => CuIcons.check,
  FeedbackIcon.checkBox => CuIcons.checkboxChecked,
  FeedbackIcon.download => CuIcons.download,
  FeedbackIcon.folder => CuIcons.folder,
  FeedbackIcon.mod => CuIcons.mod,
  FeedbackIcon.personAdd => CuIcons.personAdd,
  FeedbackIcon.mail => CuIcons.mail,
  FeedbackIcon.hourglass => CuIcons.clock,
  FeedbackIcon.extensionOff => Icons.extension_off,
  FeedbackIcon.systemUpdate => CuIcons.systemUpdate,
};

/// 将 [AppFeedback] 桥接到壳层通知与主导航器（由应用启动入口调用一次）
void registerDomainFeedbackBridge() {
  AppFeedback.handler = (notice) {
    final action = notice.action;
    showFeedbackNotice(
      title: notice.title,
      content: notice.content,
      tone: resolveFeedbackTone(notice.tone),
      icon: notice.icon != null ? resolveFeedbackIcon(notice.icon!) : null,
      action: action != null
          ? CuNoticeAction(
              label: action.label,
              onTap: action.onTap,
              icon: action.icon != null
                  ? resolveFeedbackIcon(action.icon!)
                  : null,
              dismissOnTap: action.dismissOnTap,
            )
          : null,
      groupKey: notice.groupKey,
      sticky: notice.sticky,
      duration: notice.duration,
      writeLog: notice.writeLog,
    );
  };
  AppFeedback.navigator = (route, {arguments}) {
    PageKeyProvider.navigatorKey.currentState?.pushNamed(
      route,
      arguments: arguments,
    );
  };
  AppFeedback.taskDrawerOpener = () {
    final navContext = PageKeyProvider.navigatorKey.currentContext;
    if (navContext == null) return;
    Scaffold.maybeOf(navContext)?.openEndDrawer();
  };
  AppFeedback.crashDiagnosisOpener =
      ({
        required diagnosis,
        dataDirPath,
        crashReportPath,
      }) {
        final targetContext =
            PageKeyProvider.shellKey.currentContext ??
            PageKeyProvider.navigatorKey.currentContext;
        if (targetContext == null || !targetContext.mounted) return;
        unawaited(
          showCrashDiagnosisDialog(
            targetContext,
            diagnosis: diagnosis,
            dataDirPath: dataDirPath,
            crashReportPath: crashReportPath,
          ),
        );
      };
  AppFeedback.warningConfirmer =
      ({
        required title,
        required message,
        confirmLabel,
        cancelLabel,
        dangerConfirm = false,
      }) async {
        final targetContext =
            PageKeyProvider.shellKey.currentContext ??
            PageKeyProvider.navigatorKey.currentContext;
        if (targetContext == null || !targetContext.mounted) return null;
        return showCuDialog(
          context: targetContext,
          kind: CuDialogKind.warning,
          icon: CuIcons.warning,
          title: title,
          message: message,
          actions: [
            CuDialogAction(
              label: cancelLabel ?? (targetContext.maybeL10n ?? AppL10n.current).commonCancel,
              style: CuDialogActionStyle.secondary,
            ),
            CuDialogAction(
              label: confirmLabel ?? (targetContext.maybeL10n ?? AppL10n.current).commonConfirm,
              style: dangerConfirm
                  ? CuDialogActionStyle.danger
                  : CuDialogActionStyle.primary,
            ),
          ],
        );
      };
}
