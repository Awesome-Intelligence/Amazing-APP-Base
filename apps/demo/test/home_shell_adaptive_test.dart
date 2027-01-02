import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  testWidgets('窄屏默认底栏不露出侧栏文字，宽屏切为常驻侧边栏并能切分支、折叠和打开设置', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpDemoApp(tester);

    // 手机竖屏：底栏在 Scaffold 底部；push 侧栏收起态完全移出可访问树（Offstage）。
    expect(find.byType(AppBottomNavigation), findsOneWidget);
    expect(find.byType(KitPushSidebar), findsOneWidget);
    expect(find.byType(KitSidebar), findsNothing);
    expect(find.text('Amazing Demo'), findsNothing);

    // 拉宽到桌面 / 平板宽度：自动切到常驻侧栏。
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    expect(find.byType(KitPushSidebar), findsNothing);
    expect(find.byType(KitSidebar), findsOneWidget);
    expect(find.byType(AppBottomNavigation), findsNothing);
    expect(find.text('工作区'), findsOneWidget);
    expect(find.text('资源'), findsOneWidget);
    expect(find.text('Amazing Demo'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(KitSidebar),
        matching: find.byTooltip('设置'),
      ),
      findsOneWidget,
    );

    // 点侧栏「目录」：映射到 go_router 分支 3（可见导航项索引 2）。
    final shellFinder = find.byType(KitAdaptiveShell);
    expect(tester.widget<KitAdaptiveShell>(shellFinder).selectedIndex, 0);
    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<KitAdaptiveShell>(shellFinder).selectedIndex,
      2,
      reason: '点侧栏目录应切到 _visibleBranches[2] = 分支 3',
    );
    expect(tester.takeException(), isNull);

    // 折叠成窄 Rail 再展开。
    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsNothing);
    expect(find.text('Amazing Demo'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
  });

  testWidgets('示例页「侧边栏」按钮：窄屏把页面顶开并能点露出区域收回，宽屏切换折叠', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpDemoApp(tester);
    final sidebarButton = find.byKey(const ValueKey('demo_sidebar_button'));
    expect(sidebarButton, findsOneWidget);

    final contentKey = find.byKey(const ValueKey('kit_push_sidebar_content'));

    // 窄屏：点按钮把当前页面（含底栏）往右顶开窄屏 resolver 宽
    // （402 屏 → 0.82×402），左侧露出侧栏。
    final narrowWidth = KitSidebar.resolveNarrowWidth(402);
    await tester.tap(sidebarButton);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(contentKey).dx, closeTo(narrowWidth, 0.5));
    expect(
      tester.getTopLeft(find.byType(AppBottomNavigation)).dx,
      closeTo(narrowWidth, 0.5),
    );
    expect(find.text('工作区'), findsOneWidget);
    expect(find.text('Amazing Demo'), findsOneWidget);

    // 点击右侧露出的页面区域：侧栏收回，示例页回到原位。
    await tester.tap(find.byKey(const ValueKey('kit_push_sidebar_scrim_tap')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(contentKey).dx, closeTo(0, 0.5));

    // 再次顶开，在侧栏里点「对话」：切到对话分支并自动收回侧栏。
    await tester.tap(sidebarButton);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(KitSidebar), matching: find.text('对话')),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(contentKey).dx, closeTo(0, 0.5));

    // 宽屏：按钮切换常驻侧栏折叠 / 展开。
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    await tester.tap(find.text('示例'));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('demo_sidebar_button')));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsNothing, reason: '宽屏点按钮应收起常驻侧栏文字');

    await tester.tap(find.byKey(const ValueKey('demo_sidebar_button')));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
