import 'package:flutter/services.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const destinations = [
    KitNavDestination(
      label: '工作台',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      group: '常用',
    ),
    KitNavDestination(
      label: '对话',
      icon: Icons.chat_bubble_outline,
      badgeCount: 128,
      group: '常用',
    ),
    KitNavDestination(label: '目录', icon: Icons.widgets_outlined, group: '其它'),
  ];

  Future<void> pumpShell(
    WidgetTester tester, {
    required double width,
    double height = 800,
    bool wrapBodyInColumn = false,
    List<KitNavDestination> items = destinations,
    int selectedIndex = 1,
    ValueChanged<int>? onSelected,
    ValueChanged<bool>? onCollapsedChanged,
    bool? collapsed,
    bool collapsible = true,
    List<KitSidebarAction> footerActions = const [],
    Widget? footer,
    Widget? body,
    ThemeStyle themeStyle = ThemeStyle.ios26,
    AppLanguage language = AppLanguage.chinese,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(themeStyle: themeStyle, language: language),
        home: KitAdaptiveShell(
          destinations: items,
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected ?? (_) {},
          collapsed: collapsed,
          initialCollapsed: false,
          collapsible: collapsible,
          onCollapsedChanged: onCollapsedChanged,
          sidebarFooterActions: footerActions,
          sidebarFooter: footer,
          body: body ?? const Center(child: Text('正文内容')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('窄屏显示底部标签栏、不显示侧栏，点击回调分支索引', (tester) async {
    final tapped = <int>[];
    await pumpShell(tester, width: 600, onSelected: tapped.add);

    expect(find.byType(AppBottomNavigation), findsOneWidget);
    expect(find.byType(KitSidebar), findsNothing);
    expect(find.text('工作台'), findsOneWidget);

    await tester.tap(find.text('目录'));
    expect(tapped, [2]);
  });

  testWidgets('目的地少于 2 个时窄屏不挂底栏（避免 NavigationBar 断言）', (tester) async {
    await pumpShell(
      tester,
      width: 500,
      items: const [KitNavDestination(label: '唯一', icon: Icons.home)],
    );
    expect(find.byType(AppBottomNavigation), findsNothing);
    expect(find.text('正文内容'), findsOneWidget);
  });

  testWidgets('宽屏显示侧边栏与分组标题，连续同组合并、底栏隐藏', (tester) async {
    final tapped = <int>[];
    await pumpShell(tester, width: 1024, onSelected: tapped.add);

    expect(find.byType(KitSidebar), findsOneWidget);
    expect(find.byType(AppBottomNavigation), findsNothing);
    expect(find.text('常用'), findsOneWidget);
    expect(find.text('其它'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);

    await tester.tap(find.text('工作台'));
    expect(tapped, [0]);
  });

  testWidgets('折叠开关切换为窄 Rail：隐藏文字与 footer，保留图标和底部操作', (tester) async {
    final collapsedStates = <bool>[];
    var footerTaps = 0;
    await pumpShell(
      tester,
      width: 1024,
      footer: const Text('会员额度卡'),
      footerActions: [
        KitSidebarAction(
          label: '设置',
          icon: Icons.settings_outlined,
          onPressed: () => footerTaps++,
        ),
      ],
      onCollapsedChanged: collapsedStates.add,
    );

    expect(find.text('工作台'), findsOneWidget);
    expect(find.text('会员额度卡'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();

    expect(collapsedStates, [true]);
    expect(find.text('工作台'), findsNothing);
    expect(find.text('常用'), findsNothing);
    expect(find.text('会员额度卡'), findsNothing);
    expect(
      find.byKey(const ValueKey('kit_sidebar_item_1')),
      findsOneWidget,
      reason: '折叠成 Rail 后目的地图标行必须还在',
    );

    await tester.tap(find.byTooltip('设置'));
    expect(footerTaps, 1);

    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();
    expect(collapsedStates, [true, false]);
    expect(find.text('工作台'), findsOneWidget);
  });

  testWidgets('受控 collapsed 不自改内部状态，只向外部发变更请求', (tester) async {
    final requested = <bool>[];
    await pumpShell(
      tester,
      width: 1024,
      collapsed: false,
      onCollapsedChanged: requested.add,
    );

    await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
    await tester.pumpAndSettle();

    expect(requested, [true]);
    expect(find.text('工作台'), findsOneWidget, reason: '外部没改 collapsed，仍保持展开');
  });

  testWidgets('collapsible=false 时不显示折叠开关也不响应 Ctrl+B', (tester) async {
    await pumpShell(tester, width: 1024, collapsible: false);
    expect(find.byKey(const ValueKey('kit_sidebar_toggle')), findsNothing);

    await tester.tap(find.text('正文内容'));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.text('工作台'), findsOneWidget);
  });

  testWidgets('快捷键：Ctrl+B 折叠、Ctrl+2 切目的地；输入框聚焦时不抢按键', (tester) async {
    final tapped = <int>[];
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await pumpShell(
      tester,
      width: 1200,
      onSelected: tapped.add,
      body: Column(
        children: [
          const Text('正文内容'),
          Expanded(
            child: Center(
              child: TextField(focusNode: focusNode, autofocus: true),
            ),
          ),
        ],
      ),
    );

    // 输入框自动聚焦时按 Ctrl+2 不应触发导航。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(tapped, isEmpty, reason: '输入框聚焦时快捷键要让位');

    // 把焦点移出输入框，快捷键恢复生效。
    focusNode.unfocus();
    await tester.tap(find.text('正文内容'));
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.text('工作台'), findsNothing, reason: '非输入态 Ctrl+B 应折叠侧栏');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(tapped, [2]);
  });

  testWidgets('折叠态带 tooltip（英文文案），越界 selectedIndex 不炸', (tester) async {
    await pumpShell(
      tester,
      width: 1024,
      collapsed: true,
      selectedIndex: 99,
      language: AppLanguage.english,
    );
    expect(find.text('工作台'), findsNothing);
    expect(tester.widgetList<Tooltip>(find.byType(Tooltip)), isNotEmpty);
    final tooltip = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .firstWhere((t) => t.message == '工作台');
    expect(tooltip.message, '工作台');
  });

  testWidgets('四语言侧栏开关文案各不相同', (tester) async {
    for (final entry in {
      AppLanguage.chinese: ('收起侧栏', '展开侧栏'),
      AppLanguage.traditionalChinese: ('收起側邊欄', '展開側邊欄'),
      AppLanguage.english: ('Collapse sidebar', 'Expand sidebar'),
      AppLanguage.japanese: ('サイドバーを折りたたむ', 'サイドバーを展開'),
    }.entries) {
      await pumpShell(
        tester,
        width: 1024,
        language: entry.key,
        collapsed: false,
      );
      expect(find.byTooltip(entry.value.$1), findsOneWidget);
      expect(find.byTooltip(entry.value.$2), findsNothing);
    }
  });

  testWidgets('根 Navigator push 页面盖住外壳后，底层快捷键不响应', (tester) async {
    final tapped = <int>[];
    final navKey = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(themeStyle: ThemeStyle.ios26),
        home: Navigator(
          key: navKey,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            builder: (_) => KitAdaptiveShell(
              destinations: destinations,
              selectedIndex: 0,
              onDestinationSelected: tapped.add,
              body: const Center(child: Text('外壳正文')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    navKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('上层设置页')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(tapped, isEmpty, reason: '被上层全屏页盖住时不应触发底层导航');
  });

  testWidgets('三套预设主题下侧栏渲染均无异常、无溢出', (tester) async {
    for (final style in ThemeStyle.values) {
      await pumpShell(tester, width: 1000, themeStyle: style);
      expect(tester.takeException(), isNull);
      await pumpShell(tester, width: 1000, themeStyle: style, collapsed: true);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('窄屏 narrowSidebarMode=drawer 时可拉出抽屉，点条目或底部操作先关抽屉再回调', (
    tester,
  ) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    final selected = <int>[];
    var settingsTaps = 0;
    var order = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: KitAdaptiveShell(
          scaffoldKey: scaffoldKey,
          narrowSidebarMode: KitNarrowSidebarMode.drawer,
          selectedIndex: 0,
          onDestinationSelected: (i) {
            selected.add(i);
            order.add('select:$i');
          },
          sidebarFooterActions: [
            KitSidebarAction(
              label: '设置',
              icon: Icons.settings_outlined,
              onPressed: () {
                settingsTaps++;
                order.add('settings');
              },
            ),
          ],
          destinations: destinations,
          body: const Text('内容'),
        ),
      ),
    );
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();

    // drawer 模式下窄屏抽屉待命。
    expect(find.byType(AppBottomNavigation), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.drawer, isNotNull);

    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('常用'), findsOneWidget);

    // 点抽屉里的「目录」（分组「其它」最后一个）：触发 onSelected(2) 并关闭抽屉。
    // 限定在 DrawerController 内查找，避免命中背后的底部标签栏。
    final drawerItem = find.descendant(
      of: find.byType(DrawerController),
      matching: find.text('目录'),
    );
    await tester.tap(drawerItem);
    await tester.pumpAndSettle();
    expect(selected, [2]);
    expect(
      find
          .descendant(
            of: find.byType(DrawerController),
            matching: find.text('目录'),
          )
          .evaluate()
          .isEmpty,
      isTrue,
      reason: '抽屉关闭后内部目的地不再处于可见态',
    );

    // 再开抽屉点底部「设置」：回调执行且抽屉关闭。
    order = <String>[];
    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(settingsTaps, 1);
    expect(order, ['settings']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏 narrowSidebarMode=push 时侧栏把页面和底栏往右顶开，点露出区域或条目收回', (
    tester,
  ) async {
    final controller = KitSidebarController();
    addTearDown(controller.dispose);
    final selected = <int>[];
    var settingsTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: KitAdaptiveShell(
          narrowSidebarMode: KitNarrowSidebarMode.push,
          sidebarController: controller,
          selectedIndex: 0,
          onDestinationSelected: selected.add,
          sidebarFooterActions: [
            KitSidebarAction(
              label: '设置',
              icon: Icons.settings_outlined,
              onPressed: () => settingsTaps++,
            ),
          ],
          destinations: destinations,
          body: const ColoredBox(
            color: Colors.white,
            child: Align(alignment: Alignment.topLeft, child: Text('正文内容')),
          ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();

    final contentKey = find.byKey(const ValueKey('kit_push_sidebar_content'));
    expect(tester.getTopLeft(contentKey).dx, 0);
    expect(controller.isOpen, isFalse);
    // 底栏包含在被顶开的 child 内，而不是留在 Scaffold 底部。
    expect(
      find.descendant(
        of: contentKey,
        matching: find.byType(AppBottomNavigation),
      ),
      findsOneWidget,
    );

    // 1. 打开：内容往右移动窄屏 resolver 宽（400 屏 → 0.82×400 = 328），
    //    底栏也跟着移动；左侧露出侧栏，三处宽度同一个数。
    final narrowWidth = KitSidebar.resolveNarrowWidth(400);
    controller.open();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(contentKey).dx, closeTo(narrowWidth, 0.5));
    final sidebarRect = tester.getRect(
      find.byWidgetPredicate((w) => w is KitSidebar),
    );
    expect(sidebarRect.left, closeTo(0, 0.5));
    expect(sidebarRect.right, closeTo(narrowWidth, 0.5));
    expect(
      tester.getTopLeft(find.byType(AppBottomNavigation)).dx,
      closeTo(narrowWidth, 0.5),
    );

    // 2. 点击右侧露出的内容区域：侧栏收回，内容回到原位。
    await tester.tap(find.byKey(const ValueKey('kit_push_sidebar_scrim_tap')));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
    expect(tester.getTopLeft(contentKey).dx, 0);

    // 3. 再顶开，点侧栏里的「目录」：先收回侧栏再回调 onSelected(2)。
    controller.open();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(KitSidebar), matching: find.text('目录')),
    );
    await tester.pumpAndSettle();
    expect(selected, [2]);
    expect(controller.isOpen, isFalse);
    expect(tester.getTopLeft(contentKey).dx, 0);

    // 4. 底部固定操作同样先收回再执行回调。
    controller.open();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(KitSidebar), matching: find.text('设置')),
    );
    await tester.pumpAndSettle();
    expect(settingsTaps, 1);
    expect(controller.isOpen, isFalse);
    expect(tester.takeException(), isNull);
  });

  group('侧栏专属目的地（showInBottomNavigation: false）', () {
    const mixedDestinations = [
      KitNavDestination(
        label: '工作台',
        icon: Icons.dashboard_outlined,
        group: '常用',
      ),
      KitNavDestination(
        label: '设置',
        icon: Icons.settings_outlined,
        group: '应用',
        showInBottomNavigation: false,
      ),
      KitNavDestination(
        label: '对话',
        icon: Icons.chat_bubble_outline,
        group: '常用',
      ),
    ];

    bool tabSelected(WidgetTester tester, String label) {
      final matches = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => s.properties.label == label)
          .toList();
      expect(matches, isNotEmpty, reason: '找不到标签为「$label」的 tab 语义节点');
      return matches.first.properties.selected ?? false;
    }

    testWidgets('默认兼容：不标 showInBottomNavigation 的目的地照常全部进底栏', (tester) async {
      await pumpShell(tester, width: 600, selectedIndex: 0);
      final bar = tester.widget<AppBottomNavigation>(
        find.byType(AppBottomNavigation),
      );
      expect(bar.items.map((e) => e.label).toList(), ['工作台', '对话', '目录']);
      expect(
        find.byKey(const ValueKey('kit_bottom_nav_indicator')),
        findsOneWidget,
      );
      expect(tabSelected(tester, '工作台'), isTrue);
      expect(tabSelected(tester, '对话'), isFalse);
    });

    testWidgets('窄屏底栏过滤掉侧栏专属项；宽屏侧栏仍列出它', (tester) async {
      await pumpShell(
        tester,
        width: 600,
        items: mixedDestinations,
        selectedIndex: 0,
      );
      expect(find.byType(AppBottomNavigation), findsOneWidget);
      expect(find.byType(KitSidebar), findsNothing);
      expect(find.text('设置'), findsNothing, reason: '设置是侧栏专属项，不进窄屏底栏');
      expect(find.text('工作台'), findsOneWidget);
      expect(find.text('对话'), findsOneWidget);
      final bar = tester.widget<AppBottomNavigation>(
        find.byType(AppBottomNavigation),
      );
      expect(bar.items.map((e) => e.label).toList(), ['工作台', '对话']);

      // 宽屏：侧栏目的地列表原样包含「设置」，底栏不出现。
      await pumpShell(
        tester,
        width: 1024,
        items: mixedDestinations,
        selectedIndex: 0,
      );
      expect(find.byType(AppBottomNavigation), findsNothing);
      expect(
        find.descendant(of: find.byType(KitSidebar), matching: find.text('设置')),
        findsOneWidget,
      );
    });

    testWidgets('当前页为侧栏专属项时底栏仍在但不高亮任何一项；侧栏选中态正常', (tester) async {
      await pumpShell(
        tester,
        width: 600,
        items: mixedDestinations,
        selectedIndex: 1,
      );
      expect(find.byType(AppBottomNavigation), findsOneWidget);
      expect(
        find.byKey(const ValueKey('kit_bottom_nav_indicator')),
        findsNothing,
        reason: '设置页打开时底栏不应有选中泡',
      );
      expect(tabSelected(tester, '工作台'), isFalse);
      expect(tabSelected(tester, '对话'), isFalse);

      // 选中普通项时选中泡回来。
      await pumpShell(
        tester,
        width: 600,
        items: mixedDestinations,
        selectedIndex: 2,
      );
      expect(
        find.byKey(const ValueKey('kit_bottom_nav_indicator')),
        findsOneWidget,
      );
      expect(tabSelected(tester, '对话'), isTrue);
      expect(tabSelected(tester, '工作台'), isFalse);

      // 宽屏侧栏：选中态按原始索引指向「设置」。
      await pumpShell(
        tester,
        width: 1024,
        items: mixedDestinations,
        selectedIndex: 1,
      );
      final sidebar = tester.widget<KitSidebar>(find.byType(KitSidebar));
      expect(sidebar.selectedIndex, 1);
      expect(sidebar.items[1].label, '设置');
    });

    testWidgets('点底栏项回调 destinations 原始索引（过滤后映射正确）', (tester) async {
      final tapped = <int>[];
      await pumpShell(
        tester,
        width: 600,
        items: mixedDestinations,
        selectedIndex: 1,
        onSelected: tapped.add,
      );
      // 底栏只显示 工作台(原 0) / 对话(原 2)。
      expect(find.text('设置'), findsNothing);
      await tester.tap(find.text('对话'));
      expect(tapped, [2]);
      await tester.tap(find.text('工作台'));
      expect(tapped, [2, 0]);
    });

    testWidgets('三套主题下「无选中项」都不抛异常', (tester) async {
      for (final style in ThemeStyle.values) {
        await pumpShell(
          tester,
          width: 600,
          items: mixedDestinations,
          selectedIndex: 1,
          themeStyle: style,
        );
        expect(find.byType(AppBottomNavigation), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$style 主题无选中项不应抛异常');
      }
    });
  });
}
