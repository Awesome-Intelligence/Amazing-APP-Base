import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const destinations = [
    KitNavDestination(
      label: '示例',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      group: '工作区',
    ),
    KitNavDestination(
      label: '对话',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
      badgeCount: 128,
      group: '工作区',
    ),
    KitNavDestination(
      label: '目录',
      icon: Icons.widgets_outlined,
      group: '资源',
      trailingLabel: '12',
    ),
  ];

  Future<void> pumpShell(
    WidgetTester tester, {
    required double width,
    double height = 800,
    int selectedIndex = 0,
    ValueChanged<int>? onSelected,
    KitNarrowSidebarMode? mode,
    bool showBottomNavigation = true,
    IosPalette palette = IosPalette.system,
    AppLanguage language = AppLanguage.chinese,
    Widget? bottomBar,
    Widget? header,
    Widget? body,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KitShell(
        settings: AppSettings(themeStyle: ThemeStyle.ios26, language: language),
        themeOptions: ThemeOptions(
          themeStyles: const {ThemeStyle.ios26},
          iosPalette: palette,
        ),
        navigation: KitShellNavigation(
          destinations: destinations,
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected ?? (_) {},
          narrowSidebarMode: mode ?? KitNarrowSidebarMode.push,
          showBottomNavigation: showBottomNavigation,
          sidebarHeader: header,
          bottomBar: bottomBar,
          body: body ?? const Center(child: Text('正文内容')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('KitShell 统一入口', () {
    testWidgets('手机宽度默认就是推挤式侧边栏（可见可开），入口按钮经 KitShellScope 控制', (tester) async {
      await pumpShell(
        tester,
        width: 402,
        body: Builder(
          builder: (context) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('正文内容'),
                const KitSidebarButton(key: ValueKey('open_sidebar')),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () {
                      final scope = KitShellScope.of(context);
                      Text('${scope.sidebarAvailable}:${scope.isWide}');
                    },
                    child: const Text('probe'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // 默认 narrowSidebarMode = push：页面在 KitPushSidebar 里，侧栏收起时 Offstage。
      expect(find.byType(KitPushSidebar), findsOneWidget);
      expect(find.byType(KitSidebar), findsNothing);
      expect(find.byType(AppBottomNavigation), findsOneWidget);

      final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
      expect(tester.getTopLeft(content).dx, closeTo(0, 0.5));

      await tester.tap(find.byKey(const ValueKey('open_sidebar')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(content).dx,
        closeTo(KitSidebar.resolveNarrowWidth(402), 0.5),
      );
      expect(find.text('工作区'), findsOneWidget);
      expect(find.text('资源'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(KitSidebar),
          matching: find.text('99+'),
        ),
        findsOneWidget,
      );
      expect(find.text('12'), findsOneWidget);

      // 点右侧露出区域收回。
      await tester.tap(
        find.byKey(const ValueKey('kit_push_sidebar_scrim_tap')),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(content).dx, closeTo(0, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('要关闭侧边栏必须显式声明 none；关闭后入口按钮不可用', (tester) async {
      await pumpShell(
        tester,
        width: 402,
        mode: KitNarrowSidebarMode.none,
        body: Builder(
          builder: (context) => Column(
            children: [
              const KitSidebarButton(key: ValueKey('open_sidebar')),
              Text('${KitShellScope.of(context).sidebarAvailable}'),
            ],
          ),
        ),
      );
      expect(find.byType(KitPushSidebar), findsNothing);
      expect(find.text('false'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('open_sidebar')));
      await tester.pumpAndSettle();
      expect(find.byType(KitSidebar), findsNothing);
    });

    testWidgets('宽屏常驻侧边栏：分组/计数/选中态 + 侧栏底部栏三槽位，点设置不折叠', (tester) async {
      final selected = <int>[];
      var settingsTaps = 0;
      var newTaps = 0;
      await pumpShell(
        tester,
        width: 1100,
        selectedIndex: 1,
        onSelected: selected.add,
        header: const KitSidebarProfile(
          title: 'Amazing Demo',
          subtitle: '底座示例',
        ),
        bottomBar: KitSidebarBottomBar(
          onSettings: () => settingsTaps++,
          onNew: () => newTaps++,
          search: KitSidebarSearch(
            builder: (context, query) => const SizedBox(),
          ),
        ),
      );

      expect(find.byType(KitPushSidebar), findsNothing);
      expect(find.byType(KitSidebar), findsOneWidget);
      expect(find.byType(AppBottomNavigation), findsNothing);
      expect(find.text('Amazing Demo'), findsOneWidget);
      expect(find.text('底座示例'), findsOneWidget);

      // 侧栏底部栏三槽位：设置圆钮 / 搜索胶囊 / 新建圆钮。
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_new')),
        findsOneWidget,
      );

      // 选中项（对话）的选中态：祖先语义节点里应有一条 selected=true。
      final semantics = tester.widgetList<Semantics>(
        find.ancestor(of: find.text('对话'), matching: find.byType(Semantics)),
      );
      expect(
        semantics.any((s) => s.properties.selected == true),
        isTrue,
        reason: '对话行应带选中语义',
      );

      await tester.tap(find.text('目录'));
      expect(selected, [2]);

      await tester.tap(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
      );
      expect(settingsTaps, 1);
      await tester.tap(find.byKey(const ValueKey('kit_sidebar_bottom_new')));
      expect(newTaps, 1);
      // 宽屏点底部栏动作不折叠侧栏。
      expect(find.text('目录'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showBottomNavigation=false 时手机宽度不挂底栏', (tester) async {
      await pumpShell(tester, width: 402, showBottomNavigation: false);
      expect(find.byType(AppBottomNavigation), findsNothing);
      expect(find.byType(KitPushSidebar), findsOneWidget);
    });

    testWidgets('system / mono × 明暗 四种组合渲染无异常', (tester) async {
      for (final palette in IosPalette.values) {
        for (final style in [
          ThemeStyle.swiss,
          ThemeStyle.eInk,
          ThemeStyle.ios26,
        ]) {
          tester.view.physicalSize = const Size(1100, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            KitShell(
              settings: AppSettings(
                themeStyle: style,
                language: AppLanguage.chinese,
              ),
              themeOptions: ThemeOptions(
                themeStyles: {style},
                iosPalette: palette,
              ),
              navigation: const KitShellNavigation(
                destinations: destinations,
                sidebarHeader: KitSidebarProfile(title: 'Amazing Demo'),
                bottomBar: KitSidebarBottomBar(),
                body: Center(child: Text('正文内容')),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('KitSidebarBottomBar 搜索展开态', () {
    testWidgets('点搜索胶囊全屏展开：胶囊变输入框、内容由下游注入、关闭后收起', (tester) async {
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final searchController = KitSidebarSearchController();
      addTearDown(searchController.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarHeader: const KitSidebarProfile(title: 'Demo'),
            bottomBar: KitSidebarBottomBar(
              onSettings: () {},
              search: KitSidebarSearch(
                controller: searchController,
                builder: (context, query) => Center(child: Text('结果:$query')),
                onChanged: changes.add,
              ),
            ),
            body: const Center(child: Text('正文内容')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('kit_sidebar_bottom_search')));
      await tester.pumpAndSettle();

      expect(searchController.isPresented, isTrue);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_page')),
        findsOneWidget,
      );
      expect(find.text('结果:'), findsOneWidget);
      // 底栏原地：搜索页不再渲染设置齿轮；右侧是文字「取消」按钮（旧 × 已移除）。
      expect(find.byTooltip('设置'), findsNothing);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_close')),
        findsNothing,
      );
      final cancel = find.byKey(const ValueKey('kit_sidebar_search_cancel'));
      expect(cancel, findsOneWidget);
      expect(find.text('取消'), findsOneWidget);
      // 无输入时只有取消，没有清除叉。
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_clear')),
        findsNothing,
      );
      // 取消热区 ≥ 44pt，与输入胶囊等高居中对齐。
      final cancelSize = tester.getSize(cancel);
      expect(cancelSize.height, greaterThanOrEqualTo(44));
      expect(cancelSize.width, greaterThanOrEqualTo(44));
      final field = find.byKey(const ValueKey('kit_sidebar_search_field'));
      expect(
        tester.getCenter(cancel).dy,
        closeTo(tester.getCenter(field).dy, 1.0),
      );
      expect(
        tester.getSize(cancel).height,
        closeTo(tester.getSize(field).height, 1.0),
      );

      await tester.enterText(
        find.descendant(of: field, matching: find.byType(TextField)),
        '目录',
      );
      await tester.pumpAndSettle();
      expect(find.text('结果:目录'), findsOneWidget);
      expect(changes.last, '目录');
      final clear = find.byKey(const ValueKey('kit_sidebar_search_clear'));
      expect(clear, findsOneWidget);
      // 清除叉只清字：留在搜索页、查询归空、取消仍在（不同屏打架）。
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(searchController.query, isEmpty);
      expect(searchController.isPresented, isTrue);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_page')),
        findsOneWidget,
      );
      expect(clear, findsNothing);
      expect(cancel, findsOneWidget);

      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(searchController.isPresented, isFalse);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_page')),
        findsNothing,
      );
      expect(find.byType(KitSidebar), findsOneWidget);
      // 退出搜索后侧栏底部设置齿轮仍在（双保险之一）。
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('槽位按回调显隐：全空时不出任何按钮', (tester) async {
      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          navigation: const KitShellNavigation(
            destinations: destinations,
            bottomBar: KitSidebarBottomBar(),
            body: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_new')),
        findsNothing,
      );
    });
  });

  group('KitPushSidebar 手势', () {
    testWidgets('左缘右拖 1:1 跟手，松手超过阈值打开；在侧栏左拖可关闭', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = KitSidebarController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KitShell(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          navigation: KitShellNavigation(
            destinations: destinations,
            sidebarController: controller,
            body: const ColoredBox(
              color: Colors.white,
              child: Align(alignment: Alignment.topLeft, child: Text('正文内容')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final content = find.byKey(const ValueKey('kit_push_sidebar_content'));
      expect(tester.getTopLeft(content).dx, closeTo(0, 0.5));

      // 从屏幕左缘（页头下方）往右拖：先跨过触摸 slop，再拖 150px。
      final drag = await tester.startGesture(const Offset(5, 300));
      await drag.moveBy(const Offset(20, 0));
      await tester.pump();
      await drag.moveBy(const Offset(150, 0));
      await tester.pump();
      expect(
        tester.getTopLeft(content).dx,
        closeTo(150, 22.0),
        reason: '拖拽应 1:1 跟手',
      );
      await drag.up();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      final narrowWidth = KitSidebar.resolveNarrowWidth(400);
      expect(tester.getTopLeft(content).dx, closeTo(narrowWidth, 0.5));

      // 在侧栏上向左拖约 3/4 侧栏宽再松手：关闭。
      final closeDrag = await tester.startGesture(const Offset(200, 400));
      await closeDrag.moveBy(const Offset(-20, 0));
      await tester.pump();
      await closeDrag.moveBy(Offset(-narrowWidth * 0.75, 0));
      await tester.pump();
      expect(tester.getTopLeft(content).dx, lessThan(100), reason: '关闭拖拽也应跟手');
      await closeDrag.up();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(tester.getTopLeft(content).dx, closeTo(0, 0.5));
      expect(tester.takeException(), isNull);
    });
  });

  group('KitShellRoute', () {
    testWidgets('脱离统一入口时退化直接显示子内容（旧两层入口向后兼容）', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: KitShellRoute(
            selectedIndex: 0,
            onDestinationSelected: _noop,
            child: Text('路由内容'),
          ),
        ),
      );
      expect(find.text('路由内容'), findsOneWidget);
      expect(find.byType(KitSidebar), findsNothing);
    });
  });
}

void _noop(int _) {}
