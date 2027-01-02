import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 悬浮胶囊底栏在推挤式侧栏外壳（`KitNarrowSidebarMode.push`，手机默认）
/// 里的形态、透出滚动、安全区、键盘共存，以及非 iOS 26 主题的向后兼容。
void main() {
  const destinations = [
    KitNavDestination(label: '首页', icon: Icons.home_outlined),
    KitNavDestination(
      label: '对话',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
    ),
    KitNavDestination(label: '标注清单', icon: Icons.bookmarks_outlined),
  ];

  Finder bottomNav() => find.byType(AppBottomNavigation);

  Finder capsule() => find
      .descendant(of: bottomNav(), matching: find.byType(LiquidGlass))
      .first;

  double capturedBottom = 0;

  Future<void> pumpPhone(
    WidgetTester tester, {
    required Widget body,
    ThemeStyle themeStyle = ThemeStyle.ios26,
    double safeBottom = 34,
    double keyboard = 0,
    int selectedIndex = 0,
  }) async {
    capturedBottom = 0;
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    if (safeBottom > 0) {
      tester.view.viewPadding = FakeViewPadding(bottom: safeBottom * 3);
    }
    if (keyboard > 0) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
      final visibleBottom = safeBottom - keyboard;
      if (visibleBottom > 0) {
        tester.view.padding = FakeViewPadding(bottom: visibleBottom * 3);
      }
    } else if (safeBottom > 0) {
      tester.view.padding = FakeViewPadding(bottom: safeBottom * 3);
    }
    addTearDown(tester.view.reset);
    var current = selectedIndex;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => KitShell(
          settings: AppSettings(themeStyle: themeStyle),
          themeOptions: ThemeOptions(themeStyles: {themeStyle}),
          navigation: KitShellNavigation(
            destinations: destinations,
            selectedIndex: current,
            onDestinationSelected: (i) => setState(() => current = i),
            body: body,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget longList() => Builder(
    builder: (context) {
      capturedBottom = MediaQuery.paddingOf(context).bottom;
      return ListView.builder(
        itemCount: 40,
        itemExtent: 60,
        padding: EdgeInsets.only(bottom: capturedBottom),
        itemBuilder: (context, i) =>
            SizedBox(key: ValueKey('list-item-$i'), child: Text('行 $i')),
      );
    },
  );

  testWidgets('悬浮胶囊覆盖在内容之上：边距/高度/圆角/材质/选中态/热区/语义', (tester) async {
    await pumpPhone(
      tester,
      body: Builder(
        builder: (context) {
          capturedBottom = MediaQuery.paddingOf(context).bottom;
          return const Center(child: Text('正文内容'));
        },
      ),
    );

    const screenW = 390.0;
    const screenH = 844.0;

    // 形态：胶囊脱离屏幕左右边缘 20pt、底距 34+8=42pt、胶囊高度 ≥64、胶囊形圆角。
    final capsuleRect = tester.getRect(capsule());
    expect(capsuleRect.left, closeTo(20, 0.5), reason: '左侧悬浮边距 20pt');
    expect(screenW - capsuleRect.right, closeTo(20, 0.5), reason: '右侧悬浮边距 20pt');
    expect(screenH - capsuleRect.bottom, closeTo(42, 0.5), reason: '安全区 34 + 悬浮间距 8');
    expect(capsuleRect.height, greaterThanOrEqualTo(64));

    final glass = tester.widget<LiquidGlass>(capsule());
    expect(
      glass.borderRadius.topLeft.x,
      greaterThanOrEqualTo(capsuleRect.height / 2),
      reason: '胶囊形圆角（半径 ≥ 高度一半）',
    );
    expect(glass.blurSigma, isNotNull, reason: 'Liquid Glass 半透明背景模糊');
    expect(glass.tintOpacity, lessThan(0.5), reason: '透出下层内容，不是实底');
    expect(
      find.descendant(of: capsule(), matching: find.byType(BackdropFilter)),
      findsOneWidget,
      reason: '材质走背景模糊（Liquid Glass）',
    );

    // 选中态：选中泡存在；选中项语义 selected=true 且用墨色，未选中弱化为次级灰。
    expect(
      find.byKey(const ValueKey('kit_bottom_nav_indicator')),
      findsOneWidget,
    );
    final semantics = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .where(
          (s) => const {'首页', '对话', '标注清单'}.contains(s.properties.label),
        )
        .toList();
    final selected = semantics.singleWhere((s) => s.properties.label == '首页');
    expect(selected.properties.selected, isTrue);
    expect(selected.properties.button, isTrue);
    expect(
      semantics.where((s) => s.properties.selected == true).length,
      1,
      reason: '只有当前 tab 是选中态',
    );

    final textStyles = tester
        .widgetList<AnimatedDefaultTextStyle>(
          find.descendant(
            of: bottomNav(),
            matching: find.byType(AnimatedDefaultTextStyle),
          ),
        )
        .toList();
    expect(textStyles, hasLength(3));
    final selectedStyle = textStyles[0].style;
    final unselectedStyle = textStyles[1].style;
    expect(selectedStyle.color, const Color(0xFF000000));
    expect(unselectedStyle.color, const Color(0xFF6C6C70), reason: '未选中项弱化');
    expect(selectedStyle.fontWeight, FontWeight.w600);

    // 点击热区 ≥ 44pt（HIG Accessibility 默认控件尺寸）。
    for (final label in ['首页', '对话', '标注清单']) {
      final rect = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == label,
        ),
      );
      expect(rect.width, greaterThanOrEqualTo(44), reason: '$label 热区宽');
      expect(rect.height, greaterThanOrEqualTo(44), reason: '$label 热区高');
    }

    // 内容底部留白 = 胶囊占用高度（64 胶囊 + 42 底距 = 106）。
    expect(capturedBottom, closeTo(106, 0.5));
    expect(capsuleRect.top, closeTo(screenH - 106, 0.5));
  });

  testWidgets('列表内容铺到胶囊下方并可完整滚到胶囊上方（不被永久遮挡）', (tester) async {
    await pumpPhone(tester, body: longList());

    expect(capturedBottom, closeTo(106, 0.5));
    // 未滚动时：列表视口铺满整屏，内容确实在胶囊下方（列表底 = 屏幕底）。
    expect(tester.getRect(find.byType(ListView)).bottom, closeTo(844, 0.5));

    // 滚到底：最后一项底边 ≤ 胶囊顶边（完整露出，不被胶囊遮挡）。
    final scrollable = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    final lastRect = tester.getRect(find.byKey(const ValueKey('list-item-39')));
    final capsuleTop = tester.getRect(capsule()).top;
    expect(lastRect.bottom, lessThanOrEqualTo(capsuleTop + 0.5));
    expect(lastRect.bottom, closeTo(capsuleTop, 0.5));

    // 滚动过程中胶囊始终悬浮可见。
    expect(bottomNav(), findsOneWidget);
    expect(tester.getRect(capsule()).top, closeTo(capsuleTop, 0.5));
  });

  testWidgets('点击切换 tab：选中泡平滑过渡不跳变，切换后选中态/语义跟随', (tester) async {
    await pumpPhone(tester, body: const Center(child: Text('正文内容')));

    final indicator = find.byKey(const ValueKey('kit_bottom_nav_indicator'));
    final startLeft = tester.getRect(indicator).left;

    await tester.tap(
      find.descendant(of: bottomNav(), matching: find.text('标注清单')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final midLeft = tester.getRect(indicator).left;
    await tester.pumpAndSettle();
    final endLeft = tester.getRect(indicator).left;

    expect(midLeft, greaterThan(startLeft + 1), reason: '动画中途已在移动，不是硬切');
    expect(midLeft, lessThan(endLeft - 1), reason: '120ms 时尚未到位');
    expect(endLeft, greaterThan(startLeft + 40));

    final selected = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .where((s) => s.properties.label == '标注清单')
        .single;
    expect(selected.properties.selected, isTrue);
  });

  testWidgets('键盘弹起：胶囊被键盘盖住（不顶到键盘上方），内容底部不再双重避让', (tester) async {
    await pumpPhone(
      tester,
      safeBottom: 34,
      keyboard: 300,
      body: Builder(
        builder: (context) {
          capturedBottom = MediaQuery.paddingOf(context).bottom;
          return Column(
            children: [
              const Expanded(child: Center(child: Text('消息列表'))),
              const SafeArea(
                top: false,
                child: SizedBox(
                  key: ValueKey('composer-probe'),
                  height: 56,
                  child: Text('输入框'),
                ),
              ),
            ],
          );
        },
      ),
    );

    // 底部留白归零：键盘避让由外壳 Scaffold 统一完成，内层不再叠加胶囊高度。
    expect(capturedBottom, 0);
    final barRect = tester.getRect(bottomNav());
    const keyboardTop = 844.0 - 300.0;
    expect(
      barRect.top,
      greaterThanOrEqualTo(keyboardTop),
      reason: '胶囊整体位于键盘上沿之下（被键盘盖住），不会顶在输入框下面',
    );

    final composerRect = tester.getRect(
      find.byKey(const ValueKey('composer-probe')),
    );
    expect(
      composerRect.bottom,
      closeTo(keyboardTop, 0.5),
      reason: '输入框紧贴键盘上方（仅自己的留白）',
    );
    expect(composerRect.bottom, lessThanOrEqualTo(barRect.top));
  });

  testWidgets('安全区：不同底部安全区下胶囊都位于 Home Indicator 之上且底距一致', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      body: const Center(child: Text('正文内容')),
      safeBottom: 0,
    );
    var capsuleRect = tester.getRect(capsule());
    expect(844 - capsuleRect.bottom, closeTo(12, 0.5), reason: '无安全区时底距 12');

    await pumpPhone(
      tester,
      body: const Center(child: Text('正文内容')),
      safeBottom: 21,
    );
    capsuleRect = tester.getRect(capsule());
    expect(844 - capsuleRect.bottom, closeTo(29, 0.5), reason: '安全区 21 + 8');

    await pumpPhone(
      tester,
      body: const Center(child: Text('正文内容')),
      safeBottom: 34,
    );
    capsuleRect = tester.getRect(capsule());
    expect(844 - capsuleRect.bottom, closeTo(42, 0.5), reason: '安全区 34 + 8');
  });

  testWidgets('非 iOS 26 主题推挤模式不回退：底栏不透明在页面下方、不叠加内容底部留白', (
    tester,
  ) async {
    var bodyBottom = -1.0;
    await pumpPhone(
      tester,
      themeStyle: ThemeStyle.swiss,
      safeBottom: 0,
      body: Builder(
        builder: (context) {
          bodyBottom = MediaQuery.paddingOf(context).bottom;
          return const SizedBox(key: ValueKey('probe-body'), child: Text('正文内容'));
        },
      ),
    );

    final bodyRect = tester.getRect(find.byKey(const ValueKey('probe-body')));
    final barRect = tester.getRect(bottomNav());
    expect(bodyBottom, 0, reason: '非 iOS 26 不注入悬浮胶囊留白');
    expect(
      bodyRect.bottom,
      lessThanOrEqualTo(barRect.top + 0.5),
      reason: '页面在底栏上方，底栏不覆盖内容',
    );
    expect(
      find.descendant(of: bottomNav(), matching: find.byType(LiquidGlass)),
      findsNothing,
      reason: '其他主题仍是既有不透明导航栏',
    );
  });

  testWidgets('隐藏/恢复底部导航：页面子树不重建（State 保留），底部留白随底栏显隐切换', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(bottom: 34 * 3);
    tester.view.padding = const FakeViewPadding(bottom: 34 * 3);
    addTearDown(tester.view.reset);
    final probeKey = GlobalKey<_OverlayProbeState>();
    var showBottomNavigation = true;
    var bodyBottom = -1.0;
    late StateSetter setOuter;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return KitShell(
            settings: const AppSettings(themeStyle: ThemeStyle.ios26),
            themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
            navigation: KitShellNavigation(
              destinations: destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              showBottomNavigation: showBottomNavigation,
              body: _OverlayProbe(
                key: probeKey,
                onBottom: (value) => bodyBottom = value,
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(bottomNav(), findsOneWidget);
    expect(bodyBottom, closeTo(106, 0.5), reason: '有底栏时注入胶囊占用高度');
    probeKey.currentState!.bump();
    expect(probeKey.currentState!.count, 1);

    // 隐藏底栏（如对话进入编辑态）：底栏消失、留白回落到系统安全区，页面 State 不重建。
    setOuter(() => showBottomNavigation = false);
    await tester.pumpAndSettle();
    expect(bottomNav(), findsNothing);
    expect(bodyBottom, closeTo(34, 0.5), reason: '隐藏底栏后还原系统安全区留白');
    expect(probeKey.currentState, isNotNull);
    expect(probeKey.currentState!.initCount, 1, reason: '结构稳定，页面未重建');
    expect(probeKey.currentState!.count, 1, reason: '页面 State 保留');

    // 恢复底栏：回到原样，State 仍不重建。
    setOuter(() => showBottomNavigation = true);
    await tester.pumpAndSettle();
    expect(bottomNav(), findsOneWidget);
    expect(bodyBottom, closeTo(106, 0.5));
    expect(probeKey.currentState!.initCount, 1);
    expect(probeKey.currentState!.count, 1);
  });
}

class _OverlayProbe extends StatefulWidget {
  const _OverlayProbe({super.key, required this.onBottom});

  final ValueChanged<double> onBottom;

  @override
  State<_OverlayProbe> createState() => _OverlayProbeState();
}

class _OverlayProbeState extends State<_OverlayProbe> {
  int count = 0;
  int initCount = 0;

  @override
  void initState() {
    super.initState();
    initCount++;
  }

  void bump() => setState(() => count++);

  @override
  Widget build(BuildContext context) {
    widget.onBottom(MediaQuery.paddingOf(context).bottom);
    return const Center(child: Text('正文内容'));
  }
}
