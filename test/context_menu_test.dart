import 'dart:async';

import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpHost(
  WidgetTester tester, {
  required Widget child,
  Brightness brightness = Brightness.dark,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        brightness: brightness,
        extensions: [
          brightness == Brightness.dark ? AppColors.dark : AppColors.light,
        ],
      ),
      home: Scaffold(body: child),
    ),
  );
}

/// 菜单面板本身的矩形：面板壳是 ContextMenuPanel 内最外层的 DecoratedBox
Rect _panelRect(WidgetTester tester, String label) => tester.getRect(
  find
      .descendant(
        of: find
            .ancestor(of: find.text(label), matching: find.byType(ContextMenuPanel))
            .first,
        matching: find.byType(DecoratedBox),
      )
      .first,
);

/// 条目行的矩形
Rect _itemRect(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(ReboundButton))
      .first,
);

Future<void> _openAt(WidgetTester tester, Offset position) async {
  await tester.tapAt(position, buttons: kSecondaryButton);
  await tester.pumpAndSettle();
}

/// 在指定位置发一次滚轮事件
Future<void> _sendScroll(WidgetTester tester, Offset position) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse);
  pointer.hover(position);
  await tester.sendEventToBinding(pointer.scroll(const Offset(0, 40)));
  await tester.pump();
}

/// 悬停用的小宿主：一个带子菜单的条目 + 一个普通条目
class _TwoItemHost extends StatelessWidget {
  const _TwoItemHost();

  @override
  Widget build(BuildContext context) {
    return ContextMenuField(
      menuBuilder: (context) => [
        ContextMenuSubmenu(
          label: '更多',
          entries: [ContextMenuAction(label: '子项', onSelected: () {})],
        ),
        ContextMenuAction(label: '普通条目', onSelected: () {}),
      ],
      child: const SizedBox.expand(),
    );
  }
}

/// 三级链路的宿主：一级 → 二级 → 三级，另带一个普通条目
class _ChainHost extends StatelessWidget {
  const _ChainHost();

  @override
  Widget build(BuildContext context) {
    return ContextMenuField(
      menuBuilder: (context) => [
        ContextMenuSubmenu(
          label: '一级',
          entries: [
            ContextMenuSubmenu(
              label: '二级项',
              entries: [ContextMenuAction(label: '三级项', onSelected: () {})],
            ),
          ],
        ),
        ContextMenuAction(label: '普通条目', onSelected: () {}),
      ],
      child: const SizedBox.expand(),
    );
  }
}

void main() {
  tearDown(() => ContextMenu.dismiss(immediate: true));

  group('位置策略', () {
    const overlay = Size(400, 800);
    const safeArea = EdgeInsets.all(8);

    test('移动端：摆在触点上方，右半屏贴着触点往左铺', () {
      const delegate = ContextMenuMobilePosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(300, 600)),
        panelSize: const Size(180, 200),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: false,
      );
      // 竖直还是让开手指：菜单底边在触点上方 touchGap 处
      expect(placement.offset.dy, 600 - 24 - 200);
      // 水平往左铺：菜单右边缘 = 触点
      expect(placement.offset.dx + 180, 300);
    });

    test('移动端：左半屏贴着触点往右铺', () {
      const delegate = ContextMenuMobilePosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(100, 600)),
        panelSize: const Size(180, 200),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: false,
      );
      expect(placement.offset.dy, 600 - 24 - 200);
      // 水平往右铺：菜单左边缘 = 触点
      expect(placement.offset.dx, 100);
    });

    test('移动端子菜单：父条目在右半往左展开，左半往右展开', () {
      const delegate = ContextMenuMobilePosition();
      // 父条目在右半：子菜单右边缘贴着父条目左边
      final leftwards = delegate.place(
        anchor: const ContextMenuAnchor.item(Rect.fromLTWH(280, 600, 100, 48)),
        panelSize: const Size(160, 120),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: true,
      );
      expect(leftwards.offset.dx + 160, 280 - delegate.submenuGap);

      // 父条目在左半：子菜单左边缘贴着父条目右边
      final rightwards = delegate.place(
        anchor: const ContextMenuAnchor.item(Rect.fromLTWH(20, 600, 100, 48)),
        panelSize: const Size(160, 120),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: true,
      );
      expect(rightwards.offset.dx, 120 + delegate.submenuGap);
    });

    test('移动端子菜单：两侧都放不下时按半屏定方向，再贴安全区', () {
      const delegate = ContextMenuMobilePosition();
      // 父条目在右半 → 优先往左；300 宽的子菜单两侧都放不下，
      // 仍按「往左」定方向，再由贴边收进安全区
      final placement = delegate.place(
        anchor: const ContextMenuAnchor.item(Rect.fromLTWH(210, 600, 40, 48)),
        panelSize: const Size(300, 120),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: true,
      );
      expect(placement.offset.dx, safeArea.left);
      expect(placement.offset.dx + 300, lessThanOrEqualTo(400));
    });

    test('移动端：右半屏但往左铺也放不下时贴安全区', () {
      const delegate = ContextMenuMobilePosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(210, 600)),
        panelSize: const Size(260, 200),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: false,
      );
      expect(placement.offset.dx, safeArea.left);
      expect(placement.offset.dx + 260, lessThanOrEqualTo(400));
    });

    test('移动端：上方放不下就落到触点下方', () {
      const delegate = ContextMenuMobilePosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(200, 60)),
        panelSize: const Size(180, 200),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: false,
      );
      expect(placement.offset.dy, 60 + 24);
    });

    test('移动端：上下都不够时贴住安全区，不越界', () {
      const delegate = ContextMenuMobilePosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(20, 400)),
        panelSize: const Size(180, 700),
        overlaySize: overlay,
        safeArea: safeArea,
        isSubmenu: false,
      );
      expect(placement.offset.dy, greaterThanOrEqualTo(safeArea.top));
      expect(
        placement.offset.dy + 700,
        lessThanOrEqualTo(800 - safeArea.bottom),
      );
      expect(placement.offset.dx, greaterThanOrEqualTo(safeArea.left));
    });

    test('桌面：右下放不下就翻到鼠标左上方', () {
      const delegate = ContextMenuDesktopPosition();
      final placement = delegate.place(
        anchor: ContextMenuAnchor.point(const Offset(380, 580)),
        panelSize: const Size(180, 120),
        overlaySize: const Size(400, 600),
        safeArea: safeArea,
        isSubmenu: false,
      );
      expect(placement.offset.dx + 180, lessThanOrEqualTo(380));
      expect(placement.offset.dy + 120, lessThanOrEqualTo(580));
    });

    test('子菜单：默认挂在父条目右侧，右边放不下翻左侧', () {
      const delegate = ContextMenuDesktopPosition();
      final right = delegate.place(
        anchor: const ContextMenuAnchor.item(Rect.fromLTWH(40, 40, 160, 32)),
        panelSize: const Size(160, 120),
        overlaySize: const Size(600, 600),
        safeArea: safeArea,
        isSubmenu: true,
      );
      expect(right.offset.dx, 40 + 160 + delegate.gap);

      final left = delegate.place(
        anchor: const ContextMenuAnchor.item(Rect.fromLTWH(420, 40, 160, 32)),
        panelSize: const Size(160, 120),
        overlaySize: const Size(600, 600),
        safeArea: safeArea,
        isSubmenu: true,
      );
      expect(left.offset.dx + 160, lessThanOrEqualTo(420));
    });
  });

  group('面板与交互', () {
    testWidgets('右键弹出菜单，点条目执行回调并整条收起', (tester) async {
      var selected = 0;
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            const ContextMenuHeader('分组'),
            ContextMenuAction(
              label: '复制',
              icon: Icons.copy,
              onSelected: () => selected++,
            ),
            const ContextMenuDivider(),
            const ContextMenuAction(label: '不可用', enabled: false),
          ],
          child: const SizedBox.expand(),
        ),
      );

      await _openAt(tester, const Offset(200, 150));
      expect(find.byType(ContextMenuPanel), findsOneWidget);
      expect(find.text('分组'), findsOneWidget);
      expect(find.text('复制'), findsOneWidget);

      // 桌面策略：菜单落在鼠标右下方
      final menu = _panelRect(tester, '复制');
      expect(menu.left, greaterThan(200));
      expect(menu.top, greaterThan(150));

      await tester.tap(find.text('复制'));
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(find.byType(ContextMenuPanel), findsNothing);
    });

    testWidgets('禁用条目不触发回调', (tester) async {
      var selected = 0;
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(
              label: '不可用',
              enabled: false,
              onSelected: () => selected++,
            ),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(200, 150));
      await tester.tap(find.text('不可用'));
      await tester.pumpAndSettle();
      expect(selected, 0);
      expect(find.byType(ContextMenuPanel), findsOneWidget);
    });

    testWidgets('点多级菜单：子菜单挂在父条目右侧，能继续点中', (tester) async {
      var exported = 0;
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuSubmenu(
              label: '导出',
              icon: Icons.save_alt,
              entries: [
                ContextMenuAction(
                  label: '导出为 PNG',
                  onSelected: () => exported++,
                ),
                ContextMenuSubmenu(
                  label: '导出为更多格式',
                  entries: [
                    ContextMenuAction(label: '导出为 SVG', onSelected: () {}),
                  ],
                ),
              ],
            ),
          ],
          child: const SizedBox.expand(),
        ),
      );

      await _openAt(tester, const Offset(120, 120));
      await tester.tap(find.text('导出'));
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNWidgets(2));
      expect(ContextMenu.depth, 2);

      final parent = _itemRect(tester, '导出');
      final childPanel = _panelRect(tester, '导出为 PNG');
      expect(childPanel.left, greaterThanOrEqualTo(parent.right - 1));

      // 三级：子菜单的子菜单
      await tester.tap(find.text('导出为更多格式'));
      await tester.pumpAndSettle();
      expect(find.text('导出为 SVG'), findsOneWidget);
      expect(ContextMenu.depth, 3);

      await tester.tap(find.text('导出为 SVG'));
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNothing);
      expect(exported, 0);
    });

    testWidgets('同级菜单替换：旧面板留在原地播退场，同时存在两个实例', (tester) async {
      late BuildContext pageContext;
      await _pumpHost(
        tester,
        child: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      );

      // 这条测的是「不位移」那条路径：关掉时旧面板留在原地播退场
      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          relocateOnReopen: false,
          entries: [ContextMenuAction(label: '第一处', onSelected: () {})],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsOneWidget);

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(500, 400),
          relocateOnReopen: false,
          entries: [ContextMenuAction(label: '第二处', onSelected: () {})],
        ),
      );
      await tester.pump();
      // 旧的还在播退场动画，所以这一刻有两个菜单实例
      expect(find.byType(ContextMenuPanel), findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsOneWidget);
      expect(find.text('第一处'), findsNothing);
      expect(find.text('第二处'), findsOneWidget);
    });

    testWidgets('组合组件右键另一行：同一个面板移动过去（默认跟宿主设置走）', (tester) async {
      ContextMenuHost.relocateOnReopenOf = () => true;
      addTearDown(() => ContextMenuHost.relocateOnReopenOf = () => true);
      // 两行各自包一层组合组件，都不点名 relocateOnReopen
      await _pumpHost(
        tester,
        child: Column(
          children: [
            for (final label in ['第一行', '第二行'])
              Expanded(
                child: ContextMenuActionField(
                  menuBuilder: (context) => [
                    ContextMenuAction(label: label, onSelected: () {}),
                  ],
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      );

      await _openAt(tester, const Offset(200, 150));
      expect(find.text('第一行'), findsOneWidget);
      final firstPanel = tester.state(find.byType(ContextMenuPanel));

      // 第二处右键：位移时同一个面板继续用（State 是同一个对象），
      // 关掉位移则是旧面板退场、新面板入场（换了个 State）
      await _openAt(tester, const Offset(600, 450));
      expect(find.text('第二行'), findsOneWidget);
      expect(
        identical(tester.state(find.byType(ContextMenuPanel)), firstPanel),
        isTrue,
        reason: '该是同一个面板移过去，而不是关掉重开',
      );
    });

    testWidgets('默认是否位移由宿主设置说了算', (tester) async {
      late BuildContext pageContext;
      await _pumpHost(
        tester,
        child: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      );
      addTearDown(() => ContextMenuHost.relocateOnReopenOf = () => true);

      // 宿主关掉：同级菜单重复出现就是关掉重开（退场那几帧有两个实例）
      ContextMenuHost.relocateOnReopenOf = () => false;
      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          entries: [ContextMenuAction(label: '甲', onSelected: () {})],
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(500, 400),
          entries: [ContextMenuAction(label: '乙', onSelected: () {})],
        ),
      );
      await tester.pump();
      expect(find.byType(ContextMenuPanel), findsNWidgets(2));
      await tester.pumpAndSettle();
      ContextMenu.dismiss(immediate: true);
      await tester.pumpAndSettle();

      // 宿主打开：同一个面板移动过去换内容
      ContextMenuHost.relocateOnReopenOf = () => true;
      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          entries: [ContextMenuAction(label: '甲', onSelected: () {})],
        ),
      );
      await tester.pumpAndSettle();
      final before = _panelRect(tester, '甲').left;
      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(500, 400),
          entries: [ContextMenuAction(label: '乙', onSelected: () {})],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsOneWidget);
      expect(_panelRect(tester, '乙').left, greaterThan(before));
      ContextMenu.dismiss(immediate: true);
    });

    testWidgets('同级菜单替换时，旧菜单销毁自己的子菜单', (tester) async {
      late BuildContext pageContext;
      await _pumpHost(
        tester,
        child: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      );

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(80, 80),
          entries: [
            ContextMenuSubmenu(
              label: '更多',
              entries: [ContextMenuAction(label: '子项', onSelected: () {})],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('更多'));
      await tester.pumpAndSettle();
      expect(find.text('子项'), findsOneWidget);

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(500, 400),
          entries: [ContextMenuAction(label: '另一处', onSelected: () {})],
        ),
      );
      await tester.pump();
      expect(find.text('子项'), findsNothing);
      expect(find.text('另一处'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('relocateOnReopen：同一个面板移动过去换内容', (tester) async {
      late BuildContext pageContext;
      await _pumpHost(
        tester,
        child: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      );

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          entries: [ContextMenuAction(label: '第一处', onSelected: () {})],
          relocateOnReopen: true,
        ),
      );
      await tester.pumpAndSettle();
      final before = _panelRect(tester, '第一处');

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(500, 400),
          entries: [ContextMenuAction(label: '第二处', onSelected: () {})],
          relocateOnReopen: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsOneWidget);
      expect(find.text('第一处'), findsNothing);
      final after = _panelRect(tester, '第二处');
      expect(after.left, greaterThan(before.left));
      expect(after.top, greaterThan(before.top));
      expect(after.left, greaterThan(400));
    });

    testWidgets('移动端策略：长按弹出的菜单让开手指，并按半屏选方向', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpHost(
        tester,
        child: ContextMenuField(
          positionDelegate: const ContextMenuMobilePosition(),
          menuBuilder: (context) => [
            ContextMenuAction(label: '动作', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );

      // 右半屏：菜单在触点上方，且贴着触点往左铺
      await _openAt(tester, const Offset(320, 600));
      final rightHalf = _panelRect(tester, '动作');
      expect(rightHalf.bottom, lessThan(600 - 20));
      expect(rightHalf.right, closeTo(320, 1));

      // 左半屏：改为贴着触点往右铺
      ContextMenu.dismiss(immediate: true);
      await tester.pumpAndSettle();
      await _openAt(tester, const Offset(80, 600));
      final leftHalf = _panelRect(tester, '动作');
      expect(leftHalf.bottom, lessThan(600 - 20));
      expect(leftHalf.left, closeTo(80, 1));
    });

    testWidgets('连续右键两处（真实路径）：relocate 时同一个面板移动过去', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          relocateOnReopen: true,
          menuBuilder: (context) => [
            ContextMenuAction(label: '动作', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );

      await _openAt(tester, const Offset(100, 100));
      final before = _panelRect(tester, '动作');

      await tester.tapAt(const Offset(500, 400), buttons: kSecondaryButton);
      await tester.pump();
      // 关掉的是「同一个面板」：这一刻不该多出一个正在退场的旧实例
      expect(find.byType(ContextMenuPanel), findsOneWidget);

      await tester.pumpAndSettle();
      final after = _panelRect(tester, '动作');
      expect(after.left, greaterThan(before.left));
      expect(after.top, greaterThan(before.top));
    });

    testWidgets('右键落在没有触发区的地方：菜单收起', (tester) async {
      await _pumpHost(
        tester,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 80,
            child: ContextMenuField(
              menuBuilder: (context) => [
                ContextMenuAction(label: '动作', onSelected: () {}),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      await _openAt(tester, tester.getCenter(find.byType(ContextMenuField)));
      expect(find.byType(ContextMenuPanel), findsOneWidget);

      await tester.tapAt(const Offset(700, 500), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNothing);
    });

    testWidgets('开着菜单缩小窗口：面板重新定位，不越出窗口', (tester) async {
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(label: '动作', onSelected: () {}),
            ContextMenuAction(label: '动作二', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(840, 560));
      expect(_panelRect(tester, '动作').right, lessThanOrEqualTo(900));

      tester.view.physicalSize = const Size(420, 300);
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(ContextMenuPanel).first);
      final panel = _panelRect(tester, '动作');
      expect(rect.right, lessThanOrEqualTo(420));
      expect(panel.right, lessThanOrEqualTo(420 - 7));
      expect(panel.bottom, lessThanOrEqualTo(300 - 7));
    });

    testWidgets('面板宽度跟着内容走，最长 248', (tester) async {
      const long = '一个相当长的菜单条目名称用来把面板撑宽一点';
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(label: long, onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(200, 150));
      final panel = _panelRect(tester, long);
      expect(panel.width, greaterThan(168));
      expect(panel.width, lessThanOrEqualTo(248));
    });

    testWidgets('窗口窄过面板最小宽度：面板跟着缩，不溢出窗口', (tester) async {
      tester.view.physicalSize = const Size(150, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(label: '一条挺长的菜单条目', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(30, 200));
      final panel = _panelRect(tester, '一条挺长的菜单条目');
      expect(panel.width, lessThanOrEqualTo(150));
      expect(panel.left, greaterThanOrEqualTo(0));
      expect(panel.right, lessThanOrEqualTo(150));
    });

    testWidgets('换内容时面板尺寸是动画过去的，不是一跳', (tester) async {
      late BuildContext pageContext;
      await _pumpHost(
        tester,
        child: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      );

      List<ContextMenuEntry> many() => [
        for (var i = 0; i < 6; i++)
          ContextMenuAction(label: '条目 $i', onSelected: () {}),
      ];
      List<ContextMenuEntry> few() => [
        ContextMenuAction(label: '只剩一条', onSelected: () {}),
      ];

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          entries: many(),
          relocateOnReopen: true,
        ),
      );
      await tester.pumpAndSettle();
      final tall = _panelRect(tester, '条目 0').height;

      unawaited(
        ContextMenu.show(
          context: pageContext,
          position: const Offset(100, 100),
          entries: few(),
          relocateOnReopen: true,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = _panelRect(tester, '只剩一条').height;
      await tester.pumpAndSettle();
      final short = _panelRect(tester, '只剩一条').height;

      expect(short, lessThan(tall));
      expect(mid, greaterThan(short));
      expect(mid, lessThan(tall));
    });

    testWidgets('入场退场动画作用在整个面板（含外框）上', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(label: '动作', onSelected: () {}),
            ContextMenuAction(label: '动作二', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );

      await tester.tapAt(const Offset(200, 150), buttons: kSecondaryButton);
      await tester.pump();
      // 入场中途：外框也应该是缩小 / 半透明的（缩放会改变 getRect 量到的矩形）
      await tester.pump(const Duration(milliseconds: 40));
      final entering = _panelRect(tester, '动作');
      await tester.pumpAndSettle();
      final settled = _panelRect(tester, '动作');
      expect(entering.width, lessThan(settled.width));
      expect(entering.height, lessThan(settled.height));

      // 退场中途同理：先 pump 一帧让 reverse 起跑（didUpdateWidget 里才调），再推进 40ms
      ContextMenu.dismiss();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final exiting = _panelRect(tester, '动作');
      expect(exiting.width, lessThan(settled.width));
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNothing);
    });

    testWidgets('条目行是 Windows 形制：文字同列、行尾标记贴右', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(
              label: '带图标的条目',
              icon: Icons.play_arrow,
              onSelected: () {},
            ),
            ContextMenuAction(label: '不带图标', onSelected: () {}),
            ContextMenuSubmenu(
              label: '二级',
              entries: [ContextMenuAction(label: '子项', onSelected: () {})],
            ),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(120, 120));

      // 有没有图标，文字都从同一列起笔
      final withIcon = tester.getTopLeft(find.text('带图标的条目')).dx;
      final withoutIcon = tester.getTopLeft(find.text('不带图标')).dx;
      expect(withoutIcon, closeTo(withIcon, 0.5));

      // 二级箭头钉在条目右边缘（面板内衬 4 + 条目内衬 8）
      final panel = _panelRect(tester, '二级');
      final arrow = tester.getRect(find.byIcon(CuIcons.chevronRight));
      expect(arrow.right, closeTo(panel.right - 12, 1.5));
    });

    testWidgets('面板宽度跟着最长条目走，不超上限', (tester) async {
      Future<double> widthOf(String label) async {
        await _pumpHost(
          tester,
          child: ContextMenuField(
            menuBuilder: (context) => [
              ContextMenuAction(label: label, onSelected: () {}),
            ],
            child: const SizedBox.expand(),
          ),
        );
        await _openAt(tester, const Offset(120, 120));
        final width = _panelRect(tester, label).width;
        ContextMenu.dismiss(immediate: true);
        await tester.pumpAndSettle();
        return width;
      }

      final short = await widthOf('短的');
      final long = await widthOf('一条相当长的菜单条目名称用来把面板撑宽一点');
      expect(short, lessThan(long));
      expect(long, lessThanOrEqualTo(248));
    });

    testWidgets('条目可放任意前导组件，图标槽尺寸由样式定', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          style: const ContextMenuStyle(iconSize: 32),
          menuBuilder: (context) => [
            ContextMenuAction(
              leading: const ColoredBox(
                key: ValueKey('brand'),
                color: Colors.purple,
              ),
              label: '带品牌图',
              onSelected: () {},
            ),
            ContextMenuAction(label: '纯文字', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(120, 120));

      // 前导组件按这条菜单的 iconSize 铺
      final brand = tester.getRect(find.byKey(const ValueKey('brand')));
      expect(brand.width, 32);
      expect(brand.height, 32);
      // 行要跟着撑开，图标上下才留得出边距（不然会顶满整行）
      final row = tester.getRect(
        find
            .ancestor(
              of: find.text('带品牌图'),
              matching: find.byType(ReboundButton),
            )
            .first,
      );
      expect(row.height, greaterThan(32));
      expect(brand.top - row.top, greaterThanOrEqualTo(4));
      // 有没有前导，文字仍从同一列起笔
      expect(
        tester.getTopLeft(find.text('纯文字')).dx,
        closeTo(tester.getTopLeft(find.text('带品牌图')).dx, 0.5),
      );
    });

    testWidgets('条目可以自带颜色', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(
              label: '收藏',
              icon: Icons.star_border,
              color: Colors.purple,
              onSelected: () {},
            ),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(120, 120));

      final text = tester.widget<Text>(find.text('收藏'));
      expect(text.style?.color, Colors.purple);
      // 图标颜色是经 IconTheme 传的（Icon 自己不写 color）
      final iconTheme = tester.widget<IconTheme>(
        find
            .ancestor(
              of: find.byIcon(Icons.star_border),
              matching: find.byType(IconTheme),
            )
            .first,
      );
      expect(iconTheme.data.color, Colors.purple);
    });

    testWidgets('Esc 收起菜单', (tester) async {
      await _pumpHost(
        tester,
        child: ContextMenuField(
          menuBuilder: (context) => [
            ContextMenuAction(label: '动作', onSelected: () {}),
          ],
          child: const SizedBox.expand(),
        ),
      );
      await _openAt(tester, const Offset(200, 150));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNothing);
    });

    testWidgets('桌面：悬停临时展开子菜单，指针移开就收', (tester) async {
      await _pumpHost(tester, child: const _TwoItemHost());
      await _openAt(tester, const Offset(120, 120));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(find.text('更多')));
      // 悬停展开要等满 hoverOpenDelay（400ms）
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('子项'), findsOneWidget);

      // 指向普通条目：临时子菜单当场收掉
      await mouse.moveTo(tester.getCenter(find.text('普通条目')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('子项'), findsNothing);
    });

    testWidgets('桌面：鼠标扫过子菜单条目不会顺手展开', (tester) async {
      await _pumpHost(tester, child: const _TwoItemHost());
      await _openAt(tester, const Offset(120, 120));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      // 扫过「更多」只停 150ms 就走到普通条目：不该展开
      await mouse.moveTo(tester.getCenter(find.text('更多')));
      await tester.pump(const Duration(milliseconds: 150));
      await mouse.moveTo(tester.getCenter(find.text('普通条目')));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('子项'), findsNothing);
    });

    testWidgets('桌面：点击展开的子菜单常驻，指针移开也不收', (tester) async {
      await _pumpHost(tester, child: const _TwoItemHost());
      await _openAt(tester, const Offset(120, 120));
      await tester.tap(find.text('更多'));
      await tester.pumpAndSettle();
      expect(find.text('子项'), findsOneWidget);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('子项')));
      await tester.pump(const Duration(milliseconds: 50));
      await mouse.moveTo(const Offset(700, 550));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('子项'), findsOneWidget);

      // 再点一次父条目才收
      await tester.tap(find.text('更多'));
      await tester.pumpAndSettle();
      expect(find.text('子项'), findsNothing);
    });

    testWidgets('桌面：常驻子菜单在指针移出主菜单后仍然在', (tester) async {
      await _pumpHost(tester, child: const _ChainHost());
      await _openAt(tester, const Offset(80, 80));
      await tester.tap(find.text('一级'));
      await tester.pumpAndSettle();
      expect(find.text('二级项'), findsOneWidget);

      // 指到主菜单另一个条目，再移出主菜单：常驻的不该被这两步收掉
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('普通条目')));
      await tester.pump(const Duration(milliseconds: 100));
      await mouse.moveTo(const Offset(700, 550));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('二级项'), findsOneWidget);
    });

    testWidgets('桌面：从二级移到三级不会把整条链收掉', (tester) async {
      await _pumpHost(tester, child: const _ChainHost());
      await _openAt(tester, const Offset(80, 80));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      // 悬停二级项 → 三级展开
      await mouse.moveTo(tester.getCenter(find.text('一级')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('二级项'), findsOneWidget);

      await mouse.moveTo(tester.getCenter(find.text('二级项')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('三级项'), findsOneWidget);

      // 移进三级菜单：途中会离开二级面板，但三级不能跟着被收掉
      await mouse.moveTo(tester.getCenter(find.text('三级项')));
      // 先把 240ms 的收起定时器烧掉，再让退场动画播完 ——
      // 只 pump 一次大时长的话定时器虽然烧了，退场还没播完，看不出被收掉
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('二级项'), findsOneWidget);
      expect(find.text('三级项'), findsOneWidget);
    });

    testWidgets('菜单外滚动收起，菜单里滚动不收', (tester) async {
      await _pumpHost(tester, child: _ChainHost());
      await _openAt(tester, const Offset(120, 120));
      expect(find.byType(ContextMenuPanel), findsOneWidget);

      // 在菜单里滚：面板的滚动视图接走，菜单留着
      final inPanel = tester.getCenter(find.text('一级'));
      await _sendScroll(tester, inPanel);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ContextMenuPanel), findsOneWidget);

      // 菜单外滚：收起
      await _sendScroll(tester, const Offset(700, 550));
      await tester.pumpAndSettle();
      expect(find.byType(ContextMenuPanel), findsNothing);
    });
  });

  group('渲染验证', () {
    testWidgets('渲染桌面与移动端菜单', (tester) async {
      List<ContextMenuEntry> entries() => [
        const ContextMenuHeader('版本'),
        ContextMenuAction(
          label: '启动游戏',
          icon: Icons.play_arrow,
          onSelected: () {},
        ),
        ContextMenuAction(
          label: '固定到首页',
          icon: Icons.push_pin_outlined,
          checked: true,
          onSelected: () {},
        ),
        const ContextMenuDivider(),
        ContextMenuSubmenu(
          label: '更多操作',
          icon: Icons.more_horiz,
          entries: [
            ContextMenuAction(
              label: '导出存档',
              icon: Icons.save_alt,
              onSelected: () {},
            ),
            ContextMenuAction(
              label: '重命名',
              icon: Icons.drive_file_rename_outline,
              onSelected: () {},
            ),
            const ContextMenuDivider(),
            ContextMenuAction(
              label: '删除版本',
              icon: Icons.delete_outline,
              danger: true,
              onSelected: () {},
            ),
          ],
        ),
        const ContextMenuAction(label: '打开目录（未接）', enabled: false),
      ];

      // 桌面：右键弹出，再展开子菜单
      tester.view.physicalSize = const Size(900, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext desktopContext;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeData(
              brightness: Brightness.dark,
              extensions: const [AppColors.dark],
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  desktopContext = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      unawaited(
        ContextMenu.show(
          context: desktopContext,
          position: const Offset(220, 180),
          entries: entries(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('更多操作'));
      await tester.pumpAndSettle();
      expect(find.text('导出存档'), findsOneWidget);

      // 移动端：右半屏长按（贴着触点往左铺）与左半屏（往右铺）
      ContextMenu.dismiss(immediate: true);
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      late BuildContext mobileContext;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeData(
              brightness: Brightness.dark,
              extensions: const [AppColors.dark],
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  mobileContext = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      for (final position in const [
        Offset(320, 560),
        Offset(70, 560),
      ]) {
        ContextMenu.dismiss(immediate: true);
        await tester.pumpAndSettle();
        unawaited(
          ContextMenu.show(
            context: mobileContext,
            position: position,
            entries: entries(),
            positionDelegate: const ContextMenuMobilePosition(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ContextMenuPanel), findsOneWidget);
      }
      ContextMenu.dismiss(immediate: true);
    });
  });
}
