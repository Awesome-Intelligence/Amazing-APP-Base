import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 侧边栏宽度口径（2027-01-02 整改）：
/// - 宽屏常驻展开 288（建议可调带 min 240 / ideal 288 / max 320）、折叠 rail 72；
/// - 窄屏临时（推挤 / 抽屉）按 0.82 屏宽，夹 288–360，右侧至少露出 64；
/// - 显式 `sidebarExpandedWidth` 保持旧语义精确宽度（三形态共用）；
/// - 自定义 `sidebarNarrowWidthFraction` 生效，非法值不崩布局；
/// - 推挤容器 / 抽屉 / 侧栏本体的宽度三处同一个数。
void main() {
  const destinations = [
    KitNavDestination(label: '首页', icon: Icons.home_outlined),
    KitNavDestination(label: '目录', icon: Icons.widgets_outlined),
  ];

  group('KitSidebar.resolveNarrowWidth 数值表', () {
    // 屏宽 → 侧栏宽（fraction = 0.82）→ 占比 → 右侧露出。
    test('参考值：下限 / 比例 / 上限 / 露出 64 三个钳制点', () {
      const cases = <(double, double)>[
        (320, 256), // 露出 64 优先于下限 288 → 320 - 64
        (360, 295.2), // 0.82 × 360
        (375, 307.5),
        (390, 319.8),
        (393, 322.26),
        (430, 352.6),
        (440, 360), // 上限 360
        (600, 360), // 上限 360
        (839, 360), // 宽屏断点前仍是窄屏口径，上限 360
      ];
      for (final (available, expected) in cases) {
        expect(
          KitSidebar.resolveNarrowWidth(available),
          closeTo(expected, 0.001),
          reason: 'available=$available',
        );
      }
    });

    test('下限 288：分数很小时钳到 288，不被右侧露出再压小', () {
      // 0.5 × 400 = 200 → clamp 到下限 288；右侧露出上限 400-64=336 → 288。
      expect(KitSidebar.resolveNarrowWidth(400, fraction: 0.5), 288);
      // 3/4 屏宽也钳在下限内。
      expect(KitSidebar.resolveNarrowWidth(390, fraction: 0.3), 288);
    });

    test('右侧露出 64 优先于下限：320 → 256、300 → 236、极窄 → 120 保底', () {
      expect(KitSidebar.resolveNarrowWidth(320), 256);
      expect(KitSidebar.resolveNarrowWidth(300), 236);
      // available-64 = 56 < 120 → 侧栏硬下限 120（与旧显式宽钳制一致）。
      expect(KitSidebar.resolveNarrowWidth(184), 120);
      expect(KitSidebar.resolveNarrowWidth(184.0, fraction: 0.99), 120);
    });

    test('自定义 fraction 生效', () {
      // 480 宽：默认 0.82 → 393.6 → 上限 360；0.7 → 336 落在带内。
      expect(KitSidebar.resolveNarrowWidth(480), 360);
      expect(KitSidebar.resolveNarrowWidth(480, fraction: 0.7), 336);
      // 0.9 × 430 = 387 → 上限 360；右侧露出上限 366 → 360。
      expect(KitSidebar.resolveNarrowWidth(430, fraction: 0.9), 360);
    });

    test('非法 fraction / 非法宽度不崩布局', () {
      // 非有限分数按默认 0.82。
      expect(
        KitSidebar.resolveNarrowWidth(390, fraction: double.nan),
        closeTo(319.8, 0.001),
      );
      expect(
        KitSidebar.resolveNarrowWidth(390, fraction: double.infinity),
        closeTo(319.8, 0.001),
      );
      // 越界分数钳在 (0,1) 内：0 → 下限 288；2 → 0.99 → 满分 360
      // （390 屏右侧露出上限 326 再压到 326）。
      expect(KitSidebar.resolveNarrowWidth(390, fraction: 0), 288);
      expect(KitSidebar.resolveNarrowWidth(390, fraction: 2), 326);
      expect(KitSidebar.resolveNarrowWidth(390, fraction: -1), 288);
      // 非正 / 非有限可用宽度回退到宽屏默认展开宽。
      expect(
        KitSidebar.resolveNarrowWidth(0),
        KitSidebar.defaultExpandedWidth,
      );
      expect(
        KitSidebar.resolveNarrowWidth(double.nan),
        KitSidebar.defaultExpandedWidth,
      );
    });

    test('显式宽度的窄屏钳制保留旧语义', () {
      expect(KitSidebar.resolveExplicitNarrowWidth(256, 390), 256);
      expect(KitSidebar.resolveExplicitNarrowWidth(400, 390), 326);
      expect(KitSidebar.resolveExplicitNarrowWidth(100, 390), 100);
      expect(KitSidebar.resolveExplicitNarrowWidth(256, 200), 136);
      expect(KitSidebar.resolveExplicitNarrowWidth(256, 100), 120);
    });
  });

  group('三形态宽度（推挤 / 抽屉 / 宽屏常驻）', () {
    Future<void> pumpShell(
      WidgetTester tester, {
      required double width,
      double? expandedWidth,
      double? narrowFraction,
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
            sidebarExpandedWidth: expandedWidth,
            sidebarNarrowWidthFraction:
                narrowFraction ?? KitSidebar.defaultNarrowWidthFraction,
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('窄屏 push 390 屏：内容位移 / 侧栏宽 / 底栏位移都 = resolver 宽（约 320，不再 256）', (
      tester,
    ) async {
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarController: controller,
            body: const ColoredBox(color: Colors.white),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expected = KitSidebar.resolveNarrowWidth(390);
      expect(expected, closeTo(320, 0.5));

      controller.open();
      await tester.pumpAndSettle();

      final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
      expect(tester.getTopLeft(content).dx, closeTo(expected, 0.5));
      final sidebar = find.byWidgetPredicate((w) => w is KitSidebar);
      final rect = tester.getRect(sidebar);
      expect(rect.left, closeTo(0, 0.5));
      expect(rect.right, closeTo(expected, 0.5));
      expect(
        tester.getTopLeft(find.byType(AppBottomNavigation)).dx,
        closeTo(expected, 0.5),
      );
      // 右侧露出条 = 屏宽 - 侧栏宽（约 70pt），可点按关闭。
      final scrim = tester.getRect(
        find.byKey(const ValueKey('kit_push_sidebar_scrim_tap')),
      );
      expect(scrim.width, closeTo(390 - expected, 0.5));
      expect(scrim.left, closeTo(expected, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('窄屏 drawer 390 屏：Drawer 宽与 KitSidebar 内部宽同口径', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final scaffoldKey = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          home: KitAdaptiveShell(
            scaffoldKey: scaffoldKey,
            narrowSidebarMode: KitNarrowSidebarMode.drawer,
            destinations: destinations,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expected = KitSidebar.resolveNarrowWidth(390);
      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();

      expect(tester.widget<Drawer>(find.byType(Drawer)).width, expected);
      final sidebar = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(KitSidebar),
      );
      expect(tester.getSize(sidebar).width, closeTo(expected, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('宽屏（≥840）：常驻展开 288、折叠 rail 72、往返切换不跳', (tester) async {
      await pumpShell(tester, width: 1024);
      final sidebar = find.byType(KitSidebar);
      expect(
        tester.getSize(sidebar).width,
        closeTo(KitSidebar.defaultExpandedWidth, 0.5),
      );
      expect(KitSidebar.defaultExpandedWidth, 288);
      // 840 断点处内容仍剩 552 以上（840 - 288 = 552）。
      expect(
        tester.widget<KitAdaptiveShell>(find.byType(KitAdaptiveShell))
            .breakpoint,
        840,
      );

      await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(sidebar).width,
        closeTo(KitSidebar.defaultCollapsedWidth, 0.5),
      );
      expect(KitSidebar.defaultCollapsedWidth, 72);

      await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(sidebar).width,
        closeTo(KitSidebar.defaultExpandedWidth, 0.5),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('显式 sidebarExpandedWidth=256：宽屏 / 推挤 / 抽屉三形态仍 256（兼容旧语义）', (
      tester,
    ) async {
      // 宽屏常驻。
      await pumpShell(tester, width: 1024, expandedWidth: 256);
      expect(
        tester.getSize(find.byType(KitSidebar)).width,
        closeTo(256, 0.5),
      );

      // 窄屏推挤。
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarController: controller,
            sidebarExpandedWidth: 256,
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
      expect(tester.getTopLeft(content).dx, closeTo(256, 0.5));
      expect(
        tester.getRect(find.byType(KitSidebar)).right,
        closeTo(256, 0.5),
      );

      // 窄屏抽屉。
      final scaffoldKey = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          home: KitAdaptiveShell(
            scaffoldKey: scaffoldKey,
            narrowSidebarMode: KitNarrowSidebarMode.drawer,
            sidebarExpandedWidth: 256,
            destinations: destinations,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();
      expect(tester.widget<Drawer>(find.byType(Drawer)).width, 256);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(Drawer),
                matching: find.byType(KitSidebar),
              ),
            )
            .width,
        closeTo(256, 0.5),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('自定义 sidebarNarrowWidthFraction（0.7）：窄屏推挤按新比例（480 屏 → 336）', (
      tester,
    ) async {
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(480, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarController: controller,
            sidebarNarrowWidthFraction: 0.7,
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      // 0.7 × 480 = 336（默认 0.82 会到上限 360）。
      expect(KitSidebar.resolveNarrowWidth(480, fraction: 0.7), 336);
      final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
      expect(tester.getTopLeft(content).dx, closeTo(336, 0.5));
      expect(
        tester.getRect(find.byType(KitSidebar)).right,
        closeTo(336, 0.5),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('显式宽优先于 fraction；非法 fraction 不崩布局', (tester) async {
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarController: controller,
            sidebarExpandedWidth: 256,
            sidebarNarrowWidthFraction: 0.5,
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('kit_push_sidebar_content'))).dx,
        closeTo(256, 0.5),
      );

      // 非法 fraction（0 / 2 / NaN）不抛异常。
      for (final fraction in [0.0, 2.0, double.nan]) {
        await tester.pumpWidget(
          KitShell(
            settings: const AppSettings(themeStyle: ThemeStyle.ios26),
            themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
            navigation: KitShellNavigation(
              destinations: destinations,
              sidebarController: controller,
              sidebarNarrowWidthFraction: fraction,
              body: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'fraction=$fraction');
      }
    });
  });

  group('横屏 iPhone 安全区（左右各 62pt）', () {
    testWidgets('宽屏展开 288 只让前沿 62（内容 226，底栏搜索胶囊不被压扁）；窄 Rail 只让 8（内容 64，图标不被裁）', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(956 * 3, 440 * 3);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(
        left: 62 * 3,
        right: 62 * 3,
        bottom: 21 * 3,
      );
      addTearDown(tester.view.reset);

      double? contentWidth;
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            bottomBar: KitSidebarBottomBar(
              onSettings: () {},
              onNew: () {},
              search: KitSidebarSearch(builder: (context, query) => const SizedBox()),
            ),
            sidebarContentBuilder: (context, collapsed) => LayoutBuilder(
              builder: (context, constraints) {
                contentWidth = constraints.maxWidth;
                return Center(child: Text(collapsed ? 'RAIL' : 'FULL'));
              },
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 展开态：288 - 前沿安全区 62 = 226（不再扣右侧 62 变成 164）。
      expect(
        tester.getSize(find.byType(KitSidebar)).width,
        closeTo(288, 0.5),
      );
      expect(contentWidth, closeTo(226, 0.5));
      final capsule = tester.getSize(
        find.byKey(const ValueKey('kit_sidebar_bottom_search')),
      );
      expect(capsule.width, greaterThan(60), reason: '底栏搜索胶囊不被安全区压扁');
      expect(tester.takeException(), isNull);

      // 折叠 rail：72 - 8 = 64（放得下 8 + 48 + 8，图标不裁没）。
      await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(contentWidth, closeTo(64, 0.5));
      expect(find.text('RAIL'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('KitPushSidebar 独立用法', () {
    Future<void> pumpStandalone(
      WidgetTester tester, {
      required double width,
      double? sidebarWidth,
      bool open = true,
    }) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = KitSidebarController(initiallyOpen: open);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          home: KitPushSidebar(
            controller: controller,
            width: sidebarWidth,
            sidebar: const SizedBox.expand(key: ValueKey('standalone_sidebar')),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('width=null：按 constraints 宽度走 resolver（390 屏 → 319.8）', (
      tester,
    ) async {
      await pumpStandalone(tester, width: 390);
      expect(
        tester.getSize(find.byKey(const ValueKey('standalone_sidebar'))).width,
        closeTo(KitSidebar.resolveNarrowWidth(390), 0.5),
      );
    });

    testWidgets('显式 width：保持精确值 + 右侧露出 64 钳制（400 宽在 390 屏 → 326）', (
      tester,
    ) async {
      await pumpStandalone(tester, width: 390, sidebarWidth: 300);
      expect(
        tester.getSize(find.byKey(const ValueKey('standalone_sidebar'))).width,
        closeTo(300, 0.5),
      );

      await pumpStandalone(tester, width: 390, sidebarWidth: 400);
      expect(
        tester.getSize(find.byKey(const ValueKey('standalone_sidebar'))).width,
        closeTo(326, 0.5),
      );
    });
  });
}
