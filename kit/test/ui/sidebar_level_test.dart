import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 侧边栏入口层级：一级页（分组根页）显示侧边栏入口，二级页自动隐藏入口只留返回；
/// 推挤 / 抽屉两种窄屏形态一致；二级页左缘右滑（侧栏唤出）让位给返回手势。
void main() {
  const destinations = [
    KitNavDestination(label: '首页', icon: Icons.home_outlined),
    KitNavDestination(label: '目录', icon: Icons.widgets_outlined),
  ];

  Future<GlobalKey<NavigatorState>> pumpLevelShell(
    WidgetTester tester, {
    required KitNarrowSidebarMode mode,
  }) async {
    tester.view.physicalSize = const Size(402, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      KitShell(
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        navigation: KitShellNavigation(
          destinations: destinations,
          narrowSidebarMode: mode,
          body: Navigator(
            key: navKey,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                body: Header(
                  title: '一级',
                  leading1: const KitSidebarButton(
                    key: ValueKey('sidebar_entry'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return navKey;
  }

  for (final mode in [KitNarrowSidebarMode.push, KitNarrowSidebarMode.drawer]) {
    testWidgets('${mode.name}：一级页显示侧栏入口，二级页隐藏只留返回', (tester) async {
      final navKey = await pumpLevelShell(tester, mode: mode);

      expect(find.text('一级'), findsOneWidget);
      expect(find.byTooltip('侧边栏'), findsOneWidget, reason: '一级页应有侧栏入口');
      expect(find.byTooltip('返回'), findsNothing);

      navKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Header(
              title: '二级',
              leading1: const KitSidebarButton(key: ValueKey('sidebar_entry')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('二级'), findsOneWidget);
      expect(find.byTooltip('侧边栏'), findsNothing, reason: '二级页不再显示侧栏入口');
      expect(find.byTooltip('返回'), findsOneWidget, reason: '二级页只留返回按钮');
      if (mode == KitNarrowSidebarMode.push) {
        expect(
          find.byKey(const ValueKey('kit_push_sidebar_edge_drag')),
          findsNothing,
          reason: '二级页左缘右滑归返回手势，推挤侧栏不抢边缘唤出',
        );
      }

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.text('一级'), findsOneWidget);
      expect(find.byTooltip('侧边栏'), findsOneWidget);
      expect(find.byTooltip('返回'), findsNothing);
    });
  }

  testWidgets('一级页上压着对话框路由时仍显示侧边栏入口（不误判成二级页返回钮）', (
    tester,
  ) async {
    final navKey = await pumpLevelShell(
      tester,
      mode: KitNarrowSidebarMode.push,
    );
    expect(find.byTooltip('侧边栏'), findsOneWidget);
    final context = tester.element(find.text('一级'));
    navKey.currentState!.push(
      DialogRoute<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('截断确认弹窗')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('截断确认弹窗'), findsOneWidget);
    expect(find.byTooltip('侧边栏'), findsOneWidget, reason: '一级页弹窗不把侧栏入口变成返回钮');
    expect(find.byTooltip('返回'), findsNothing);

    // 二级页上再压弹窗：仍按二级页显示返回。
    navKey.currentState!.pop();
    await tester.pumpAndSettle();
    navKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: Header(title: '二级', leading1: KitSidebarButton()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('返回'), findsOneWidget);
  });
}
