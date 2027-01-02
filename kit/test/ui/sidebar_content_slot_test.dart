import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 侧边栏自定义主体槽位（`sidebarContentBuilder`）：
/// 默认 null 保持既有 destinations 列表；提供时替代目的地列表
/// （窄屏底部标签栏仍按 destinations 渲染），宽屏 / 推挤 / 抽屉三种形态共用。
void main() {
  const destinations = [
    KitNavDestination(
      label: '工作台',
      icon: Icons.dashboard_outlined,
      group: '常用',
    ),
    KitNavDestination(
      label: '对话',
      icon: Icons.chat_bubble_outline,
      group: '常用',
    ),
  ];

  Future<void> pumpShell(
    WidgetTester tester, {
    required double width,
    Widget Function(BuildContext context, bool collapsed)? contentBuilder,
    Widget? header,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KitShell(
        settings: const AppSettings(themeStyle: ThemeStyle.ios26),
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        navigation: KitShellNavigation(
          destinations: destinations,
          sidebarHeader: header,
          sidebarContentBuilder: contentBuilder,
          body: Builder(
            builder: (context) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('正文内容'),
                  const KitSidebarButton(key: ValueKey('open_sidebar')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('默认不传：侧边栏照旧按 destinations 渲染（向后兼容）', (tester) async {
    await pumpShell(tester, width: 1024);
    final sidebar = find.byType(KitSidebar);
    expect(sidebar, findsOneWidget);
    expect(
      find.descendant(of: sidebar, matching: find.text('工作台')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sidebar, matching: find.text('对话')),
      findsOneWidget,
    );
  });

  testWidgets('宽屏：自定义主体替代 destinations 列表，header 保留', (tester) async {
    await pumpShell(
      tester,
      width: 1024,
      header: const Text('侧栏顶部'),
      contentBuilder: (context, collapsed) => ListView(
        children: [
          Text('自定义列表 collapsed=$collapsed'),
          const Text('没有目的地的导航行'),
        ],
      ),
    );
    final sidebar = find.byType(KitSidebar);
    expect(
      find.descendant(of: sidebar, matching: find.text('自定义列表 collapsed=false')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sidebar, matching: find.text('侧栏顶部')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sidebar, matching: find.text('工作台')),
      findsNothing,
    );
    expect(
      find.descendant(of: sidebar, matching: find.text('对话')),
      findsNothing,
    );
  });

  testWidgets('窄屏推挤：自定义主体在侧栏里；底栏仍按 destinations；点条目可经 KitShellScope 收起', (
    tester,
  ) async {
    await pumpShell(
      tester,
      width: 390,
      contentBuilder: (context, collapsed) => ListView(
        children: [
          const Text('历史记录行'),
          Builder(
            builder: (context) => TextButton(
              key: const ValueKey('custom-close'),
              onPressed: KitShellScope.of(context).closeSidebar,
              child: const Text('收起侧栏'),
            ),
          ),
        ],
      ),
    );
    // 底栏仍按 destinations 渲染。
    expect(find.byType(AppBottomNavigation), findsOneWidget);
    expect(find.text('工作台'), findsOneWidget, reason: '底部标签栏照旧显示目的地');

    final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
    await tester.tap(find.byKey(const ValueKey('open_sidebar')));
    await tester.pumpAndSettle();
    // 窄屏推挤侧栏宽走底座统一口径（0.82 屏宽，夹 288–360，右侧露出 ≥64）。
    expect(
      tester.getTopLeft(content).dx,
      closeTo(KitSidebar.resolveNarrowWidth(390), 0.5),
    );
    expect(
      find.descendant(
        of: find.byType(KitSidebar),
        matching: find.text('历史记录行'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(KitSidebar),
        matching: find.text('工作台'),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('custom-close')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(content).dx, closeTo(0, 0.5));
  });

  testWidgets('宽屏折叠成窄 Rail：builder 收到 collapsed=true，可渲染紧凑版', (tester) async {
    await pumpShell(
      tester,
      width: 1024,
      contentBuilder: (context, collapsed) =>
          Center(child: Text(collapsed ? 'RAIL' : 'FULL')),
    );
    expect(find.text('FULL'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(KitSidebar)).width,
      closeTo(KitSidebar.defaultCollapsedWidth, 0.5),
    );
    expect(find.text('RAIL'), findsOneWidget);
  });
}
