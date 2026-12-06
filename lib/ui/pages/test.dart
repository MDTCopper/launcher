import 'dart:async';

import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/loop/drill_loading.dart';
import 'package:copper_launcher/ui/components/button/action_button.dart';
import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_search_select.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/components/overlay_layer/guide/cu_guide.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/pages/design/input_align_compare.dart';
import 'package:copper_launcher/ui/pages/design/page_viewport_preview.dart';
import 'package:copper_launcher/ui/pages/design/task_card_variants_preview.dart';
import 'package:copper_launcher/ui/pages/design/transition_gallery_preview.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/net/p2p_probe.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';

/// 测试页
class Test extends StatefulWidget {
  const Test({super.key});

  @override
  State<StatefulWidget> createState() => TestState();
}

class TestState extends State<Test> {
  // ── 第 19 区演示状态（DrillLoading 铜钻头循环）──
  DrillLoadingState _drillState = DrillLoadingState.spinning;
  int _drillCycles = 0; // onCycleFinished 计数

  // ── 第 20 区演示状态（ContextMenu 右键菜单）──
  bool _menuRelocate = true; // 同级菜单替换：同一个面板移动过去
  bool _menuMobilePosition = false; // 强制用移动端定位策略
  bool _menuPinned = true; // 菜单里那条「固定」的勾选态
  int _menuHits = 0; // 菜单动作被点的次数
  String _menuLastAction = '（还没点过菜单条目）';

  // ── 第 21 区演示状态（P2P 打洞诊断）──
  final _peerController = TextEditingController();
  P2pProbe? _p2pProbe;
  String _p2pMine = '（还没查询）';
  String _p2pLog = '';
  bool _p2pBusy = false;

  // ── 第 23 区演示状态（CuTextField 多高度 / 图标交互 / CuSearchSelect）──
  int _inputIconHits = 0;
  bool _interceptOutside = true;
  int _pageButtonHits = 0;
  String? _interceptSelectValue;
  String? _searchDemoValue;

  // ── 第 24 区演示状态（CuPageRail 页内侧边栏）──
  int _railIndex = 0;

  // ── 第 26 区演示状态（CuInlineConfirm 轻量二次确认）──
  int _inlineConfirmHits = 0;

  // ── 第 27 区演示状态（CuBottomSheetMenu 底部滑出菜单）──
  String _bottomSheetLast = '（还没选）';

  // ── 第 28 区演示状态（CuGuideOverlay 新手引导基建）──
  final CuGuideController _guideDemoController = CuGuideController();
  int _guideInteractiveHits = 0;
  int _guideFreeHits = 0;
  String _guideLastResult = '尚未运行';

  @override
  void dispose() {
    _peerController.dispose();
    _p2pProbe?.close();
    _guideDemoController.dispose();
    super.dispose();
  }

  /// 当前状态在做什么，配合演示说清三种状态的差别
  String get _drillStateHint => switch (_drillState) {
    DrillLoadingState.spinning => '旋转态：不停转，每转一次闪一下灯；不出铜',
    DrillLoadingState.completing => '结束态：只转一次，转到头弹一粒铜就停住',
    DrillLoadingState.error => '错误态：只转一次，转到头后中心转红、金属泛红，停住',
  };

  Widget _card({
    required String title,
    required String desc,
    required Widget child,
  }) {
    final colors = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(desc, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
    child: Text(
      text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return CuSingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _viewportPreviewSection(),
          _transitionGallerySection(),
          _taskCardVariantsSection(),
          _dotMatrixLoadingSection(),
          _inlineConfirmSection(),
          _bottomSheetSection(),
          _guideSection(),
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  // ════════ 29. 多窗口页面响应式预览实验室（PageViewportPreview） ════════

  Widget _viewportPreviewSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionTitle('29. 多窗口页面响应式预览实验室（PageViewportPreview）'),
      _card(
        title: '在隔离的虚拟窗口中实时预览各页面在不同尺寸、明暗主题与平台下的效果',
        desc:
            '支持 360×720 / 360×450 / 880×495 / 1280×720 四档窗口、Dark/Light 主题、'
            'Windows/Android 平台模拟、自适应缩放 / 1:1 滚动、云存档 5 态切换、左右抽屉以及弹窗/通知快测。',
        child: const PageViewportPreview(),
      ),
    ],
  );

  // ════════ 30. 转场动画方案画廊（TransitionGalleryPreview） ════════

  Widget _transitionGallerySection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionTitle('30. 转场动画方案画廊（TransitionGalleryPreview）'),
      _card(
        title: '5 套转场动画方案交互体验（支持窄屏/桌面对比、0.35× 慢放与 Push/Pop/Tab 实操）',
        desc:
            '对比 A 景深推滑、B 机械弹轨、C 视差压栈、D 纵深聚焦、E 舞台波浪五套转场方案，'
            '可随时切换 360×520 窄屏 / 720×420 标准视口与慢放倍率细看曲线与错峰层次。',
        child: const TransitionGalleryPreview(),
      ),
    ],
  );

  // ════════ 31. 任务卡片重设计对比样例（TaskCardVariantsPreview） ════════

  Widget _taskCardVariantsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionTitle('31. 任务卡片重设计对比样例（TaskCardVariantsPreview）'),
      _card(
        title: '3 套任务卡片重构方案对比（360px 窄抽屉 / 520px 标准抽屉）',
        desc:
            '解决旧卡标题行拥挤、缺少步骤摘要与流程日志入口的问题；对比「方案 A 两段信息流」「方案 B 侧条高密度」「方案 C 步骤时间线」供挑样定版。',
        child: const TaskCardVariantsPreview(),
      ),
    ],
  );

  // ════════ 20. 圆点矩阵闪烁（DotMatrixLoading） ════════

  /// 圆点矩阵闪烁：几颗光点按节奏依次亮起 → 留白 → 换一组
  Widget _dotMatrixLoadingSection() {
    Widget plate(String label, Widget child) =>
        _buildDrillPlate(label: label, child: child);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('20. DotMatrixLoading（圆点矩阵闪烁）'),
        _card(
          title: '统一网格 + 高斯光斑：只让点的亮度变，网格不动',
          desc:
              '节奏：一波 3~5 颗光点、相隔 220ms 依次亮起、每颗亮 760ms，然后留白 350ms 换一组；'
              '整圈 18s（固定种子 → 每次看到的位置序列一样）。尺寸小到 16 也能认出。',
          child: Wrap(
            spacing: 24,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              plate('16', const DotMatrixLoading(size: 16)),
              plate('28', const DotMatrixLoading(size: 28)),
              plate('56', const DotMatrixLoading(size: 56)),
              plate('96', const DotMatrixLoading(size: 96)),
            ],
          ),
        ),
        _card(
          title: '真实等待场景',
          desc: '整页等待用 56，行内 / 列表用 20~28；配色自动取主题强调色与轨道色。',
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).cardBackground,
                    borderRadius: const BorderRadius.all(Radius.circular(8)),
                    border: Border.all(color: AppColors.of(context).border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 12,
                    children: [
                      const DotMatrixLoading(size: 56),
                      Text(
                        '正在读取版本列表…',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.of(context).itemSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              const DotMatrixLoading(size: 28),
              const SizedBox(width: 8),
              Text(
                '行内加载',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.of(context).itemSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 19. 铜钻头循环（DrillLoading） ════════

  void _onDrillCycle() => setState(() => _drillCycles++);

  /// 一块底色牌子，模拟真实等待场景（等待动画基本都出现在卡片/对话框里）
  Widget _buildDrillPlate({required String label, required Widget child}) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: const BorderRadius.all(Radius.circular(6)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          child,
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(color: colors.itemPrimary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _drillLoadingSection() {
    final colors = AppColors.of(context);
    final labelStyle = TextStyle(color: colors.itemPrimary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('19. DrillLoading（铜钻头循环）'),
        _card(
          title: '线条化的 Mindustry 机械钻头：转一次、闪一下、弹一粒铜',
          desc:
              '层次是底座 → 四片钻臂 → 顶盖 → 中心亮点 → 铜粒。'
              '一个周期走一步：钻臂转到下一个 90 度 → 中心亮点闪到最亮（就是"钻到了"那一下）'
              '→ 从中心弹出一粒铜。下面四块是不停转的尺寸对照。',
          child: Wrap(
            spacing: 24,
            runSpacing: 24,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildDrillPlate(
                label: '16',
                child: const DrillLoading(size: 16),
              ),
              _buildDrillPlate(
                label: '28',
                child: const DrillLoading(size: 28),
              ),
              _buildDrillPlate(label: '56（默认）', child: const DrillLoading()),
              _buildDrillPlate(
                label: '96',
                child: const DrillLoading(size: 96),
              ),
            ],
          ),
        ),
        _card(
          title: '三种状态：旋转 / 结束 / 错误（点哪颗切哪个）',
          desc:
              '旋转态不停转、只闪灯不出铜；结束态只转一次、转到头弹一粒铜就停住；'
              '错误态只转一次、转到头后中心亮点转红、结构线条略微变红，不出铜。'
              '切状态会**等当前这一步走完**（转完那 90 度再进新状态），所以看不到半路被打断的钻头 —— '
              '可以趁它转的时候连点几下，看它是走完才切。右边那块实时记 onCycleFinished 的次数。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 24,
                runSpacing: 24,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildDrillPlate(
                    label: '三种状态共用这一块',
                    child: DrillLoading(size: 96, state: _drillState),
                  ),
                  _buildDrillPlate(
                    label: '回调已计 $_drillCycles 步',
                    child: DrillLoading(
                      size: 64,
                      state: _drillState,
                      onCycleFinished: _onDrillCycle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(_drillStateHint, style: labelStyle),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final state in DrillLoadingState.values)
                    IconTextButton(
                      icon: switch (state) {
                        DrillLoadingState.spinning => Icons.rotate_right,
                        DrillLoadingState.completing =>
                          Icons.check_circle_outline,
                        DrillLoadingState.error => Icons.error_outline,
                      },
                      content: switch (state) {
                        DrillLoadingState.spinning => '旋转态',
                        DrillLoadingState.completing => '结束态（转一次弹铜）',
                        DrillLoadingState.error => '错误态（转一次转红）',
                      },
                      onTap: () => setState(() => _drillState = state),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 20. 右键菜单（ContextMenu） ════════

  void _noteMenuAction(String action) {
    setState(() {
      _menuHits++;
      _menuLastAction = action;
      if (action == '固定 / 取消固定') _menuPinned = !_menuPinned;
    });
  }

  /// 演示菜单：分组标题 / 勾选 / 分隔线 / 两级子菜单 / 禁用项 / 危险动作都有
  ///
  /// [spot] 是右键落在触发区的哪个方位，内容与条目数按它变 —— 换位置右键时
  /// 面板要既移动又换内容还得改尺寸，这一条才好看出效果
  List<ContextMenuEntry> _buildDemoMenuEntries({String spot = ''}) {
    return [
      ContextMenuHeader(spot.isEmpty ? '版本操作' : '点在$spot'),
      ContextMenuAction(
        icon: Icons.play_arrow,
        label: '启动游戏',
        onSelected: () => _noteMenuAction('启动游戏'),
      ),
      ContextMenuAction(
        icon: Icons.push_pin_outlined,
        label: _menuPinned ? '取消固定' : '固定到首页',
        checked: _menuPinned,
        onSelected: () => _noteMenuAction('固定 / 取消固定'),
      ),
      if (spot.contains('左')) ...[
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: Icons.file_copy_outlined,
          label: '复制到左侧版本目录',
          onSelected: () => _noteMenuAction('复制到左侧目录'),
        ),
      ],
      if (spot.contains('下')) ...[
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: Icons.history,
          label: '查看这次启动的完整日志与崩溃堆栈',
          onSelected: () => _noteMenuAction('查看完整日志'),
        ),
        ContextMenuAction(
          icon: Icons.terminal,
          label: '在终端里打开',
          onSelected: () => _noteMenuAction('在终端里打开'),
        ),
      ],
      const ContextMenuDivider(),
      // 条目可以自带颜色，不必只有普通 / 错误两档
      ContextMenuAction(
        icon: Icons.star_border,
        label: '标记为收藏',
        color: Colors.amber,
        onSelected: () => _noteMenuAction('标记为收藏'),
      ),
      ContextMenuSubmenu(
        icon: Icons.more_horiz,
        label: '更多操作',
        entries: [
          ContextMenuAction(
            icon: Icons.folder_open,
            label: '打开目录',
            onSelected: () => _noteMenuAction('打开目录'),
          ),
          ContextMenuSubmenu(
            icon: Icons.save_alt,
            label: '导出',
            entries: [
              ContextMenuAction(
                label: '导出为 PNG',
                onSelected: () => _noteMenuAction('导出为 PNG'),
              ),
              ContextMenuAction(
                label: '导出为 SVG',
                onSelected: () => _noteMenuAction('导出为 SVG'),
              ),
            ],
          ),
          const ContextMenuDivider(),
          ContextMenuAction(
            icon: Icons.delete_outline,
            label: '删除版本',
            danger: true,
            onSelected: () => _noteMenuAction('删除版本'),
          ),
        ],
      ),
      const ContextMenuAction(
        icon: Icons.block,
        label: '这条不可点',
        enabled: false,
      ),
    ];
  }

  /// 为空表示按平台取默认策略
  ContextMenuPositionDelegate? get _demoPositionDelegate =>
      _menuMobilePosition ? const ContextMenuMobilePosition() : null;

  /// 把触发区按上下左右切成四块，说出右键点在哪一块
  String _spotName(Offset local, Size size) {
    final horizontal = local.dx < size.width / 2 ? '左' : '右';
    final vertical = local.dy < size.height / 2 ? '上' : '下';
    return '$horizontal$vertical';
  }

  Widget _buildMenuTriggerArea(String hint) {
    final colors = AppColors.of(context);
    // 高度放在 LayoutBuilder 外面给：外面的 Column 高度无界，
    // 直接读 constraints.biggest 会拿到 Infinity，四分之一的判断就永远命中上半
    return SizedBox(
      height: 120,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              if ((event.buttons & kSecondaryButton) == 0) return;
              ContextMenu.show(
                context: context,
                position: event.position,
                entries: _buildDemoMenuEntries(
                  spot: _spotName(event.localPosition, size),
                ),
                relocateOnReopen: _menuRelocate,
                positionDelegate: _demoPositionDelegate,
              );
            },
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.lowBackgroundOnCard,
                borderRadius: AppRadius.itemShape,
                border: Border.all(color: colors.border),
              ),
              child: Text(hint, style: TextStyle(color: colors.itemSecondary)),
            ),
          );
        },
      ),
    );
  }

  /// 全局控制器是 Listenable，菜单开合 / 层级变化时这里会自动重建
  Widget _buildMenuStatusRow() {
    final colors = AppColors.of(context);
    return ListenableBuilder(
      listenable: ContextMenu.controller,
      builder: (context, child) {
        final depth = ContextMenu.depth;
        return Row(
          children: [
            Expanded(
              child: Text(
                depth == 0 ? '菜单已收起' : '菜单展开中：当前第 $depth 级',
                style: TextStyle(color: colors.itemSecondary),
              ),
            ),
            IconTextButton(
              icon: Icons.close,
              content: '收起',
              weight: ActionWeight.tertiary,
              onTap: depth == 0 ? null : () => ContextMenu.dismiss(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuListTile(String name) {
    final colors = AppColors.of(context);
    return ContextMenuField(
      menuBuilder: (context) => [
        ContextMenuHeader(name),
        ContextMenuAction(
          icon: Icons.play_arrow,
          label: '启动',
          onSelected: () => _noteMenuAction('启动 $name'),
        ),
        ContextMenuAction(
          icon: Icons.drive_file_rename_outline,
          label: '重命名',
          onSelected: () => _noteMenuAction('重命名 $name'),
        ),
        const ContextMenuDivider(),
        ContextMenuSubmenu(
          icon: Icons.more_horiz,
          label: '更多操作',
          entries: [
            ContextMenuAction(
              icon: Icons.copy_all,
              label: '复制版本数据',
              onSelected: () => _noteMenuAction('复制 $name 的数据'),
            ),
            ContextMenuAction(
              icon: Icons.delete_outline,
              label: '删除',
              danger: true,
              onSelected: () => _noteMenuAction('删除 $name'),
            ),
          ],
        ),
      ],
      relocateOnReopen: _menuRelocate,
      positionDelegate: _demoPositionDelegate,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.section),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.itemShape,
          border: Border.all(color: colors.border),
        ),
        child: Text(name, style: TextStyle(color: colors.itemPrimary)),
      ),
    );
  }

  Widget _contextMenuSection() {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('21. ContextMenu（右键菜单）'),
        _card(
          title: '右键 / 长按弹出：一个全局控制器管住所有菜单实例',
          desc:
              '面板先量出自己的尺寸再定位，所以四向翻转、贴边、避让都准。'
              '桌面跟随鼠标；移动端摆在触点上方（手指和手掌都在触点下方，菜单压在下面会被挡），'
              '水平按触点在哪半屏定方向 —— 右半屏贴着触点往左铺、左半屏往右铺，上下不额外限制。'
              '子菜单点父条目展开（桌面悬停 400ms 也会展开），能一直往下挂。'
              '下面这块按上下左右切成四份，每份的条目数与文案都不一样：换位置右键时，'
              '开着「同级菜单移动过去」就是同一个面板一边滑过去一边换内容、尺寸跟着变。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionButton(
                    icon: const Icon(Icons.smartphone),
                    content: const Text('移动端定位'),
                    selected: _menuMobilePosition,
                    onTap: () => setState(
                      () => _menuMobilePosition = !_menuMobilePosition,
                    ),
                    hint: '移动端：摆在触点上方并居中，让开手指；桌面：跟随鼠标四向翻转',
                  ),
                  ActionButton(
                    icon: const Icon(Icons.open_with),
                    content: const Text('同级菜单移动过去'),
                    selected: _menuRelocate,
                    onTap: () => setState(() => _menuRelocate = !_menuRelocate),
                    hint: '开：同一个面板平移到新位置并换内容；关：旧面板原地播退场，新面板在新位置入场',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildMenuTriggerArea('在这四块里分别右键（触屏长按），看面板怎么移动与换内容'),
              const SizedBox(height: 12),
              _buildMenuStatusRow(),
              const SizedBox(height: 8),
              Text(
                '最近一次动作：$_menuLastAction（共 $_menuHits 次）',
                style: TextStyle(color: colors.itemSecondary),
              ),
              const SizedBox(height: 12),
              IconTextButton(
                icon: Icons.open_in_new,
                content: '在屏幕中间弹一个（全局 ContextMenu.show）',
                onTap: () {
                  final size = MediaQuery.sizeOf(context);
                  ContextMenu.show(
                    context: context,
                    position: Offset(size.width / 2, size.height / 2),
                    entries: _buildDemoMenuEntries(),
                    relocateOnReopen: _menuRelocate,
                    positionDelegate: _demoPositionDelegate,
                  );
                },
              ),
            ],
          ),
        ),
        _card(
          title: '列表里的用法：条目各包一层 ContextMenuField',
          desc:
              '每一条都有自己的菜单，内容按当时的页面状态算（这里带上了版本名）。'
              '右键另一条时，旧菜单要么平移过去换内容，要么原地退场、新菜单在新位置入场 —— '
              '同一个全局控制器下同时最多只有一个活跃菜单链，退场中的旧实例只为把动画播完。',
          child: Column(
            children: [
              for (final name in const ['阿尔法版本', '贝塔版本', '伽马版本'])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.related),
                  child: _buildMenuListTile(name),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 21. P2P 打洞诊断 ════════

  void _p2pAppend(String line) {
    if (!mounted) return;
    final time = DateTime.now().toString().substring(11, 19);
    setState(() => _p2pLog = '$time  $line\n$_p2pLog');
  }

  Future<void> _p2pDiscover() async {
    setState(() {
      _p2pBusy = true;
      _p2pLog = '';
    });
    try {
      _p2pProbe ??= P2pProbe();
      final discovery = await _p2pProbe!.discover();
      if (!mounted) return;
      setState(() {
        _p2pMine = discovery.ok
            ? discovery.endpoints
                  .map((endpoint) => '${endpoint.server} → ${endpoint.text}')
                  .join('\n')
            : '一个 STUN 都没返回';
      });
      if (!discovery.ok) {
        _p2pAppend('STUN 全部失败：检查 UDP 出网 / 防火墙');
      } else {
        if (discovery.multipleAddresses) {
          _p2pAppend('⚠ 不同 STUN 看到的公网 IP 不同：多出口 / 负载均衡');
        }
        if (discovery.symmetric) {
          _p2pAppend('⚠ 不同 STUN 看到的端口不同：大概率是对称 NAT');
        } else if (discovery.undetermined) {
          _p2pAppend('只拿到一个结果，判断不了 NAT 类型');
        } else {
          _p2pAppend('✓ 多个 STUN 端点一致：锥形 NAT，打洞有希望');
        }
      }
    } on Object catch (error) {
      _p2pAppend('查询失败：$error');
    } finally {
      if (mounted) setState(() => _p2pBusy = false);
    }
  }

  Future<void> _p2pPunch() async {
    final peer = _peerController.text.trim();
    final parts = peer.split(':');
    if (parts.length != 2 || int.tryParse(parts[1]) == null) {
      _p2pAppend('对方端点要填 ip:port');
      return;
    }
    setState(() => _p2pBusy = true);
    try {
      _p2pProbe ??= P2pProbe();
      final result = await _p2pProbe!.punch(
        peerHost: parts[0],
        peerPort: int.parse(parts[1]),
        log: _p2pAppend,
      );
      _p2pAppend(
        result.ok
            ? '✅ 双向打通：${result.peer}，RTT ${result.rtt?.inMilliseconds} ms'
            : '❌ 失败：${result.message}',
      );
    } on Object catch (error) {
      _p2pAppend('打洞失败：$error');
    } finally {
      if (mounted) setState(() => _p2pBusy = false);
    }
  }

  Widget _p2pSection() {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('22. P2P 打洞诊断'),
        _card(
          title: 'STUN + UDP 打洞',
          desc:
              '不碰联机代码：先查本机公网端点，再和另一台机器互发探测。'
              '两边都拿到对方端点后，同时点「开始打洞」。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Wrap(
                spacing: AppSpacing.related,
                runSpacing: AppSpacing.related,
                children: [
                  IconTextButton(
                    pressedScale: 0.96,
                    icon: Icons.public,
                    content: '1. 查我的公网端点',
                    onTap: _p2pBusy ? null : _p2pDiscover,
                  ),
                  IconTextButton(
                    pressedScale: 0.96,
                    icon: Icons.copy,
                    content: '复制',
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: _p2pMine));
                    },
                  ),
                ],
              ),
              Text(
                _p2pMine,
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
              OutlinedTextField(
                controller: _peerController,
                label: '对方公网端点（ip:port）',
              ),
              IconTextButton(
                pressedScale: 0.96,
                icon: Icons.wifi_tethering,
                content: '2. 开始打洞（20 秒）',
                onTap: _p2pBusy ? null : _p2pPunch,
              ),
              if (_p2pLog.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.related),
                  decoration: BoxDecoration(
                    color: colors.cardBackground,
                    borderRadius: BorderRadius.circular(AppRadius.item),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    _p2pLog,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 23. 输入框多高度 / 图标交互 / 搜索下拉（CuTextField / CuSearchSelect） ════════

  /// 输入框被撑高时正文 / hint / 前后缀都垂直居中；前后缀可点击且不抢焦点；
  /// 下面是搜索下拉：输入过滤、推荐优先、结果上限、键盘选择
  Widget _inputDropdownSection() {
    final colors = AppColors.of(context);
    Widget icon(IconData data) =>
        Icon(data, size: AppIconSize.inline, color: colors.itemSecondary);
    const searchOptions = [
      CuSearchSelectOption(value: 'stable', label: 'Copper 正式版'),
      CuSearchSelectOption(value: 'snapshot', label: 'Copper 快照版'),
      CuSearchSelectOption(value: 'original', label: '原版 1.0'),
      CuSearchSelectOption(value: 'original11', label: '原版 1.1'),
      CuSearchSelectOption(value: 'original12', label: '原版 1.2'),
      CuSearchSelectOption(value: 'mindustry', label: '原版 2.0'),
      CuSearchSelectOption(value: 'miner', label: '矿工版'),
      CuSearchSelectOption(value: 'test', label: '测试版'),
      CuSearchSelectOption(value: 'lab', label: '实验版'),
      CuSearchSelectOption(value: 'copperLab', label: 'Copper 实验版'),
      CuSearchSelectOption(value: 'legacy', label: '旧版 0.9'),
      CuSearchSelectOption(value: 'guide', label: '指南版'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('23. CuTextField 多高度 / 图标点击 / CuSearchSelect'),
        _card(
          title: '38 / 44 / 48 三高度：文字与图标垂直居中',
          desc:
              '外层把输入框撑高时，正文、hint、前后缀都按整框居中；'
              '后缀的放大镜是点击触发搜索的图标（不抢焦点、不改输入）',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              CuTextField(
                height: 38,
                hint: '38 高：搜索版本名称',
                suffix: icon(Icons.search_rounded),
                onSuffixTap: () => setState(() => _inputIconHits++),
              ),
              CuTextField(
                height: 44,
                hint: '44 高：搜索版本名称',
                prefix: icon(Icons.tune_rounded),
                suffix: icon(Icons.search_rounded),
                onPrefixTap: () => setState(() => _inputIconHits++),
                onSuffixTap: () => setState(() => _inputIconHits++),
              ),
              SizedBox(
                height: 48,
                child: CuTextField(
                  hint: '48 高（外层撑高）：搜索版本名称',
                  suffix: icon(Icons.search_rounded),
                  onSuffixTap: () => setState(() => _inputIconHits++),
                ),
              ),
              Text(
                '图标点击 $_inputIconHits 次：点击不抢焦点、不触发输入',
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        _card(
          title: '多行：maxLines / minLines',
          desc: 'maxLines > 1 时高度按行数自适应（minLines 2 → 56 高），圆角与内衬不破',
          child: const CuTextField(
            hint: '多行备注（最多 4 行）',
            maxLines: 4,
            minLines: 2,
          ),
        ),
        _card(
          title: '外部点击拦截（consumeTapOutside）',
          desc: '开：点面板外只收菜单、不触发背后按钮；关：照常透传给页面',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Wrap(
                spacing: AppSpacing.related,
                runSpacing: AppSpacing.related,
                children: [
                  IconTextButton(
                    pressedScale: 0.96,
                    icon: _interceptOutside
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    content: _interceptOutside ? '拦截：开' : '拦截：关',
                    onTap: () =>
                        setState(() => _interceptOutside = !_interceptOutside),
                  ),
                  IconTextButton(
                    pressedScale: 0.96,
                    icon: Icons.touch_app_rounded,
                    content: '页面按钮（$_pageButtonHits）',
                    onTap: () => setState(() => _pageButtonHits++),
                  ),
                ],
              ),
              SizedBox(
                width: 240,
                child: CuSelect<String>(
                  consumeTapOutside: _interceptOutside,
                  options: const [
                    CuSelectOption(value: 'a', label: '选项甲'),
                    CuSelectOption(value: 'b', label: '选项乙'),
                  ],
                  value: _interceptSelectValue,
                  onChanged: (value) =>
                      setState(() => _interceptSelectValue = value),
                ),
              ),
              Text(
                '先展开下拉，再点「页面按钮」：拦截开时计数不变，拦截关时 +1',
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        _card(
          title: 'CuSearchSelect：检索 + 推荐优先 + 结果上限',
          desc:
              '备选很多时用它：聚焦即展开，只显示前 6 条，推荐值在检索前后都排最前；'
              '上下键移动、Enter 选中',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              SizedBox(
                width: 320,
                child: CuSearchSelect<String>(
                  options: searchOptions,
                  recommended: const ['stable', 'snapshot'],
                  maxResults: 6,
                  value: _searchDemoValue,
                  onChanged: (value) =>
                      setState(() => _searchDemoValue = value),
                ),
              ),
              Text(
                '当前选择：${_searchDemoValue ?? '（还没选）'}',
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 24. 页内侧边栏（CuPageRail，页内导航规范手段 1） ════════

  /// 页内导航规范（2026-11-27 用户定）手段 1 的落地组件：
  /// - 宽屏自动展开（图标 + 文字）
  /// - 标准自动折叠成 56px 图标栏，悬停出 tooltip，**拖动右缘**展开 / 收起并记住宽度
  /// - 窄屏不渲染零尺寸，由「内容区内嵌切换」接管（试点页尚未接，见遗留）
  /// 选中 / 悬停 / 按压 / 水波都走 NavigationTile（CuPressable）那套 token。
  Widget _pageRailSection() {
    final colors = AppColors.of(context);
    final items = [
      CuPageRailItem(
        icon: const Icon(Icons.rocket_launch_outlined),
        label: '启动项',
        selected: _railIndex == 0,
        onTap: () => setState(() => _railIndex = 0),
      ),
      CuPageRailItem(
        icon: const Icon(Icons.gamepad_outlined),
        label: '游戏内设置',
        selected: _railIndex == 1,
        onTap: () => setState(() => _railIndex = 1),
      ),
      CuPageRailItem(
        icon: const Icon(Icons.download),
        label: '下载设置',
        selected: _railIndex == 2,
        onTap: () => setState(() => _railIndex = 2),
      ),
      CuPageRailItem(
        icon: const Icon(Icons.info_outline),
        label: '关于',
        selected: _railIndex == 3,
        onTap: () => setState(() => _railIndex = 3),
      ),
    ];
    final selected = items[_railIndex].label;
    Widget body(String hint) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.related),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('当前子页：$selected', style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 8),
            Text(
              hint,
              style: TextStyle(color: colors.itemSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('24. CuPageRail（页内侧边栏：宽展开 / 标准 56 折叠 / 窄屏隐藏）'),
        _card(
          title: '标准档：56px 折叠，悬停出 tooltip，拖动右缘展开',
          desc: '只显示图标；鼠标悬停看名称；拖右缘实时变宽，松手吸附到折叠 / 展开两档并记住宽度',
          child: SizedBox(
            height: 240,
            child: Row(
              children: [
                CuPageRail(
                  tier: MainLayoutTier.standard,
                  persistenceKey: 'demo-page-rail-standard',
                  items: items,
                ),
                VerticalDivider(width: 1, color: colors.border),
                body('折叠态不挤压正文；把右缘往右拖过一半就会吸附到展开态，再拖回来可收起。'),
              ],
            ),
          ),
        ),
        _card(
          title: '宽屏档：自动展开（图标 + 文字）',
          desc: '宽屏工作台自动展开，保持「左导航右内容」；同一 persistenceKey 的宽度会被沿用',
          child: SizedBox(
            height: 240,
            child: Row(
              children: [
                CuPageRail(
                  tier: MainLayoutTier.wide,
                  persistenceKey: 'demo-page-rail-wide',
                  items: items,
                ),
                VerticalDivider(width: 1, color: colors.border),
                body('宽屏下侧栏常驻展开；窄屏（竖屏）时组件返回零尺寸，由内容区内嵌切换接管。'),
              ],
            ),
          ),
        ),
        _card(
          title: '三档口径 / 适合接入的页面',
          desc:
              '设置页、社区资源页都是「左导航右内容」的多子页结构，最符合手段 1；'
              '它们目前还挂在旧的 PageNavigationRail + 壳层顶栏收起开关上，'
              '接入需和壳层顶栏一起改（另一条线），本轮先以演示页验证组件。',
          child: Text(
            '宽屏：展开；标准：56 折叠 + 拖动右缘；窄屏：隐藏（零尺寸）\n'
            '键盘：Tab 遍历条目，Enter / Space 激活；选中态沿用 NavigationTile 语言',
            style: TextStyle(color: colors.itemSecondary, fontSize: 12),
          ),
        ),
      ],
    );
  }

  // ════════ 25. 输入框对齐对照（CuTextField / TemplateTextField / 裸 TextField） ════════

  /// 同一段汉字在 38 / 44 / 48 高度下三种输入实现并排：
  /// 虚线 = 控件盒中心线，实线 = 量出来的字形 ink 上下沿，右侧是上 / 下留白数值
  Widget _inputAlignSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('25. 输入框对齐对照（38 / 44 / 48 × 内核 / 设计层 / 裸 TextField）'),
        _card(
          title: '同一段文字的「上留白 / 下留白」并排对照',
          desc:
              '虚线 = 盒中心；实线 = 4x 光栅量出的字形 ink 上下沿。'
              '两条实线关于虚线对称才是视觉居中；裸 Material TextField 的默认内衬会把文字顶偏',
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.section,
            children: [InputKernelHeightGuard(), InputAlignCompare()],
          ),
        ),
      ],
    );
  }

  // ════════ 26. 轻量二次确认（CuInlineConfirm 悬停气泡） ════════

  /// 危险图标按钮悬停出气泡：一句后果说明 + 确认按钮，点确认才执行
  Widget _inlineConfirmSection() {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('26. 轻量二次确认（CuInlineConfirm 悬停气泡）'),
        _card(
          title: '悬停 → 气泡 → 确认',
          desc:
              '桌面悬停触发按钮 320ms 出气泡；触摸单击触发按钮出气泡；'
              '点气泡确认才执行，移开鼠标 / 点空白收起；普通按钮不弹气泡',
          child: Wrap(
            spacing: 24,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CuInlineConfirm(
                hint: '删除后无法恢复',
                confirmLabel: '确认删除',
                onConfirm: () => setState(() => _inlineConfirmHits++),
                child: CuIconButton(icon: Icons.delete_outline, onTap: () {}),
              ),
              Text(
                '确认执行次数：$_inlineConfirmHits',
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
              CuButton(
                label: '普通按钮（直接执行）',
                kind: CuButtonKind.plain,
                onTap: () => setState(() => _inlineConfirmHits++),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 27. 底部滑出菜单（CuBottomSheetMenu） ════════

  /// 窄屏二级菜单的替代形态：从底部滑出，选中即收起
  Widget _bottomSheetSection() {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('27. 底部滑出菜单（CuBottomSheetMenu）'),
        _card(
          title: '二级菜单 → 底部菜单',
          desc:
              '从底部滑入；点外部 / Esc 收起；选中项自动收起并回调；'
              '危险项红字；窄屏 / 触摸优先，桌面宽屏的右键菜单仍用 ContextMenu',
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CuButton(
                label: '打开底部菜单',
                icon: Icons.menu_open_rounded,
                onTap: () => unawaited(
                  CuBottomSheetMenu.show(
                    context,
                    title: '版本操作',
                    actions: [
                      CuBottomSheetAction(
                        label: '启动游戏',
                        icon: Icons.play_arrow_rounded,
                        onTap: () => setState(() => _bottomSheetLast = '启动游戏'),
                      ),
                      CuBottomSheetAction(
                        label: '打开数据目录',
                        icon: Icons.folder_outlined,
                        dividerAbove: true,
                        onTap: () =>
                            setState(() => _bottomSheetLast = '打开数据目录'),
                      ),
                      CuBottomSheetAction(
                        label: '删除这个版本',
                        icon: Icons.delete_outline,
                        danger: true,
                        dividerAbove: true,
                        onTap: () =>
                            setState(() => _bottomSheetLast = '删除这个版本'),
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                '上次选择：$_bottomSheetLast',
                style: TextStyle(color: colors.itemSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════ 28. 新手引导基建（CuGuideOverlay） ════════

  void _startDemoGuideTour() {
    _guideDemoController.start(
      CuGuideFlow(
        id: 'test.guide.tour',
        onFinished: (reason) {
          if (!mounted) return;
          setState(() => _guideLastResult = reason.name);
        },
        steps: [
          const CuGuideStep(
            title: '导览聚焦步',
            description: '高亮目标并自动挑选空间最充裕的一侧摆放一体尖角气泡卡；点暗罩会轻晃提示而不会误关',
            targetIds: ['demo.guide.observe'],
            badgeText: '键盘 ← / → / Esc 可控',
          ),
          const CuGuideStep(
            title: '实操穿透步',
            description: '镂空区域放行真实点击，直接点击高亮按钮即可触发原回调并自动推进到下一步',
            targetIds: ['demo.guide.interactive'],
            allowTargetInteraction: true,
            completeActionId: 'demo.guide.interactive_tapped',
          ),
          const CuGuideStep(
            title: '无暗罩自由操作步',
            description: '不锁定页面，只保留目标脉冲描边与轻提示条，适合需要自由翻选列表的场景',
            targetIds: ['demo.guide.soft'],
            softFollow: true,
          ),
          const CuGuideStep(
            title: '居中降级收尾',
            description: '不指定锚点或锚点不可见时自动居中展示并隐藏尖角，避免气泡溢出窗口',
            primaryLabel: '完成体验',
          ),
        ],
      ),
    );
  }

  void _startDemoSingleTip() {
    _guideDemoController.start(
      CuGuideFlow(
        id: 'test.guide.tip',
        lightScrim: true,
        onFinished: (reason) {
          if (!mounted) return;
          setState(() => _guideLastResult = 'tip:${reason.name}');
        },
        steps: const [
          CuGuideStep(
            title: '单步轻提示',
            description: '使用更浅的暗罩，用于低打断的场景微提示',
            targetIds: ['demo.guide.observe'],
            primaryLabel: '知道了',
          ),
        ],
      ),
    );
  }

  Widget _guideSection() {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('28. 新手引导基建（CuGuideOverlay）'),
        _card(
          title: '聚光灯漫游 / 实操穿透 / 无暗罩浮标',
          desc:
              '独立沙盒舞台展示 [CuGuideOverlay] 与 [CuGuideTarget]；零 saveLayer 挖洞、'
              '同心圆角聚焦框、一体尖角气泡与跨步连续形变',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [
              Wrap(
                spacing: AppSpacing.group,
                runSpacing: AppSpacing.related,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CuButton(
                    label: '完整 4 步体验',
                    icon: Icons.play_arrow_rounded,
                    onTap: _startDemoGuideTour,
                  ),
                  CuButton(
                    label: '单步轻提示',
                    icon: Icons.lightbulb_outline_rounded,
                    kind: CuButtonKind.plain,
                    onTap: _startDemoSingleTip,
                  ),
                  Text(
                    '实操命中：$_guideInteractiveHits · 自由区命中：$_guideFreeHits · 上次结束：$_guideLastResult',
                    style: TextStyle(color: colors.itemSecondary, fontSize: 12),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: AppRadius.panelShape,
                child: Container(
                  height: 360,
                  decoration: BoxDecoration(
                    color: colors.pageBackground,
                    borderRadius: AppRadius.panelShape,
                    border: Border.all(color: colors.border),
                  ),
                  child: CuGuideOverlay(
                    controller: _guideDemoController,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.block),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CuGuideTarget(
                                id: 'demo.guide.observe',
                                borderRadius: AppRadius.control,
                                child: CuButton(
                                  label: '下载版本',
                                  icon: Icons.download_rounded,
                                  onTap: () {},
                                ),
                              ),
                              CuGuideTarget(
                                id: 'demo.guide.interactive',
                                borderRadius: AppRadius.control,
                                child: CuButton(
                                  label: '实操穿透按钮',
                                  icon: Icons.touch_app_rounded,
                                  kind: CuButtonKind.plain,
                                  onTap: () {
                                    setState(() => _guideInteractiveHits++);
                                    _guideDemoController.notifyAction(
                                      'demo.guide.interactive_tapped',
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CuGuideTarget(
                                id: 'demo.guide.soft',
                                borderRadius: AppRadius.item,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.section,
                                    vertical: AppSpacing.group,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.cardBackground,
                                    borderRadius: AppRadius.itemShape,
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Text(
                                    '自由操作高亮区',
                                    style: TextStyle(color: colors.itemPrimary),
                                  ),
                                ),
                              ),
                              CuButton(
                                label: '普通自由按钮',
                                icon: Icons.add_rounded,
                                kind: CuButtonKind.plain,
                                onTap: () => setState(() => _guideFreeHits++),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
