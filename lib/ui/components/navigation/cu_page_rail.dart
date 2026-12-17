import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 页内侧边栏的一个导航项：图标 + 文字 + 选中态 + 点击
class CuPageRailItem {
  const CuPageRailItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// 与 [NavigationTile.icon] 同口径（由调用方给具体图标，含颜色）
  final Icon icon;

  /// 导航文案：展开态显示、折叠态作为 tooltip
  final String label;

  final bool selected;
  final VoidCallback onTap;
}

/// 页内侧边栏（「页内导航设计规范」手段 1）
///
/// - **宽屏**（[MainLayoutTier.wide]）：自动展开，图标 + 文字，行高 40
/// - **标准**（[MainLayoutTier.standard]）：自动折叠成 [collapsedWidth]（56）的窄图标栏，
///   悬停出 tooltip；**拖动右缘**实时改宽度，松手吸附到折叠 / 展开两档
/// - **窄屏**（[MainLayoutTier.narrow]）：不渲染（返回零尺寸，调用方也可以选择不挂载，
///   由「内容区内嵌切换」手段接管）
///
/// 选中态、悬停 / 按压 / 水波沿用 [NavigationTile]（即 `CuPressable` 那套 token）；
/// 条目通过 [FocusTraversalGroup] 参与 Tab 遍历，Enter / Space 激活。
/// 宽度与展开态按 [persistenceKey] 记录：同一条路由内切档走 `PageStorage`，
/// 离开再进入（或未包在 `PageStorage` 里）走组件内会话缓存，同一 key 沿用上次结果。
class CuPageRail extends StatefulWidget {
  const CuPageRail({
    super.key,
    required this.items,
    required this.tier,
    this.persistenceKey,
    this.expandedWidth = 148,
    this.collapsedWidth = 56,
    this.minExpandedWidth = 120,
    this.maxExpandedWidth = 240,
    this.animationDuration = const Duration(milliseconds: 200),
    this.card = true,
  });

  final List<CuPageRailItem> items;

  /// 当前布局档位（同 `MainPageLayout` 的三档）
  final MainLayoutTier tier;

  /// 持久化标识：同 key 的侧边栏共享展开态与展开宽度；不给则不持久化
  final String? persistenceKey;

  /// 展开态宽度（拖动松手时落在两档之间则按拖动宽度记，夹在 min / max 之间）
  final double expandedWidth;

  /// 折叠态宽度（规范约 56）
  final double collapsedWidth;

  final double minExpandedWidth;
  final double maxExpandedWidth;

  /// 展开 / 折叠动画时长；拖动期间不使用动画（实时跟随指针）
  final Duration animationDuration;

  /// 卡装外观（默认开）：
  /// 整列包一张卡 —— [AppRadius.panelShape] 圆角 + 1px [AppColors.border] 描边 +
  /// [AppColors.cardBackground] 卡面 + [AppColors.shadow] 轻投影，
  /// 与版本选择页宽屏侧栏卡同一套语言；卡宽跟着栏宽变（折叠 56 / 展开 148）。
  /// 关掉就是贴边的透明列（旧行为，仅调试/特殊布局用）
  final bool card;

  /// 拖动边缘的命中宽度
  static const double resizeHandleWidth = 6;

  static const ValueKey<String> resizeHandleKey = ValueKey(
    'cuPageRailResizeHandle',
  );

  /// 卡片外框（测试定位 / 样式断言用；`card: false` 时也在树上）
  static const ValueKey<String> cardKey = ValueKey('cuPageRailCard');

  /// 测试用：清空组件内会话缓存，保证用例之间互不影响
  @visibleForTesting
  static void debugResetSessionMemory() =>
      _CuPageRailState._sessionMemory.clear();

  @override
  State<CuPageRail> createState() => _CuPageRailState();
}

/// 持久化的一条记录：展开态 + 展开宽度
class _RailMemory {
  _RailMemory({required this.expanded, required this.expandedWidth});

  bool expanded;
  double expandedWidth;
}

class _CuPageRailState extends State<CuPageRail> {
  /// 会话缓存：离开路由再回来（PageStorage 桶已换）时沿用上次宽度
  static final Map<String, _RailMemory> _sessionMemory = <String, _RailMemory>{};

  bool _expanded = false;
  late double _expandedWidth = widget.expandedWidth;

  /// 拖动中的实时宽度（为 null 表示没在拖）
  double? _dragWidth;
  bool _dragging = false;
  bool _hoverHandle = false;
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    _restore();
  }

  @override
  void didUpdateWidget(covariant CuPageRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.persistenceKey != widget.persistenceKey) {
      _restored = false;
      _restore();
      return;
    }
    if (oldWidget.tier != widget.tier) {
      // 档位变了：宽屏自动展开；标准档回到该 persistenceKey 上次记住的状态
      // （没记住过就按规范默认折叠），展开宽度同理
      _restore();
    }
  }

  void _restore() {
    final key = widget.persistenceKey;
    _expanded = widget.tier == MainLayoutTier.wide;
    _expandedWidth = widget.expandedWidth;
    if (key == null) return;
    final stored = _readMemory(key);
    if (stored != null) {
      _expanded = stored.expanded || widget.tier == MainLayoutTier.wide;
      _expandedWidth = stored.expandedWidth.clamp(
        widget.minExpandedWidth,
        widget.maxExpandedWidth,
      );
    }
  }

  _RailMemory? _readMemory(String key) {
    // 1. 同一条路由内的档位切换：PageStorage（不跨路由）
    final storage = PageStorage.maybeOf(context);
    final raw = storage?.readState(context, identifier: 'cuPageRail.$key');
    if (raw is List && raw.length == 2) {
      final expanded = raw[0] as bool? ?? false;
      final width = raw[1] as double? ?? widget.expandedWidth;
      return _sessionMemory[key] = _RailMemory(
        expanded: expanded,
        expandedWidth: width,
      );
    }
    // 2. 离开路由再进入 / 没有 PageStorage：组件内会话缓存
    return _sessionMemory[key];
  }

  void _persist() {
    final key = widget.persistenceKey;
    if (key == null) return;
    _sessionMemory[key] = _RailMemory(
      expanded: _expanded,
      expandedWidth: _expandedWidth,
    );
    PageStorage.maybeOf(
      context,
    )?.writeState(context, <Object?>[_expanded, _expandedWidth], identifier: 'cuPageRail.$key');
  }

  double get _targetWidth =>
      _expanded ? _expandedWidth : widget.collapsedWidth;

  void _onDragStart(DragStartDetails details) {
    setState(() {
      _dragging = true;
      _dragWidth = _targetWidth;
    });
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final current = _dragWidth ?? _targetWidth;
    final next = (current + details.delta.dx).clamp(
      widget.collapsedWidth,
      widget.maxExpandedWidth,
    );
    setState(() => _dragWidth = next);
  }

  void _onDragEnd(DragEndDetails details) {
    final width = _dragWidth ?? _targetWidth;
    final midpoint = (widget.collapsedWidth + _expandedWidth) / 2;
    final expand = width >= midpoint;
    setState(() {
      _dragging = false;
      _dragWidth = null;
      _expanded = expand;
      if (expand) {
        _expandedWidth = width.clamp(
          widget.minExpandedWidth,
          widget.maxExpandedWidth,
        );
      }
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tier == MainLayoutTier.narrow) {
      // 规范：窄屏隐藏侧边栏，由「内容区内嵌切换」接管（组件返回零尺寸）
      return const SizedBox.shrink();
    }

    final colors = AppColors.of(context);
    final width = _dragWidth ?? _targetWidth;
    final duration = _dragging ? Duration.zero : widget.animationDuration;
    final collapsed = !_expanded && _dragWidth == null;

    return FocusTraversalGroup(
      child: AnimatedContainer(
        key: CuPageRail.cardKey,
        duration: duration,
        curve: Curves.easeOutCubic,
        width: width,
        // 让 Column 有确定高度（Stack 里只有 Positioned.fill 时会塌成 0）
        alignment: Alignment.topCenter,
        // 仅动画宽度；底色/阴影/描边放到内层 Container，切主题瞬间同步不慢半拍
        child: Container(
          clipBehavior: widget.card ? Clip.antiAlias : Clip.none,
          decoration: widget.card
              ? BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: AppRadius.panelShape,
                  boxShadow: [
                    BoxShadow(
                      color: colors.shadow,
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ],
                )
              : null,
          // 描边画在内容之上（foreground）：折叠 56px 时不吃内容宽，
          // 里层的 40px 图标行才放得下，卡边又不和内容抢 1px
          foregroundDecoration: widget.card
              ? BoxDecoration(
                  borderRadius: AppRadius.panelShape,
                  border: Border.all(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                )
              : null,
          child: Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CuSingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpacing.related),
                        child: Column(
                          spacing: AppSpacing.inline,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in widget.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: SizedBox(
                                  height: 40,
                                  child: NavigationTile(
                                    icon: item.icon,
                                    content: item.label,
                                    onTap: item.onTap,
                                    selected: item.selected,
                                    collapse: collapsed,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 右缘拖动把手：折叠态是「拉开」入口，展开态可微调宽度
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: CuPageRail.resizeHandleWidth,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeColumn,
                onEnter: (_) => setState(() => _hoverHandle = true),
                onExit: (_) => setState(() => _hoverHandle = false),
                child: GestureDetector(
                  key: CuPageRail.resizeHandleKey,
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: _onDragStart,
                  onHorizontalDragUpdate: _onDragUpdate,
                  onHorizontalDragEnd: _onDragEnd,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: _hoverHandle || _dragging ? 2 : 1,
                      child: ColoredBox(
                        color: _hoverHandle || _dragging
                            ? colors.interactive
                            : colors.border,
                      ),
                    ),
                  ),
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
