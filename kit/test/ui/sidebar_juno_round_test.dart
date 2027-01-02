import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Juno 侧栏轮（2027-01-02）底座 5 条：
/// 1. 推挤侧栏主界面压暗遮罩（默认 0.20，随动画 t 渐入、透传参数/显式 0 可关、宽屏不加）；
/// 2. 搜索页「取消」文字按钮替代右侧 ×，清除叉只清字；
/// 3. 底部栏新建钮改「图标 + 可见文字」胶囊（紧凑档不溢出、守住搜索最小宽、rail 不渲染）；
/// 4. 搜索页不渲染设置齿轮，侧栏底部齿轮保留；
/// 6. KitSidebarProfile 无 subtitle 自动走紧凑形态。
void main() {
  const destinations = [
    KitNavDestination(label: '首页', icon: Icons.home_outlined),
    KitNavDestination(label: '历史', icon: Icons.chat_bubble_outline),
  ];

  Widget shell({
    required double width,
    double? scrimOpacity,
    Widget? header,
    Widget? bottomBar,
    KitSidebarController? controller,
    AppLanguage language = AppLanguage.chinese,
    bool dark = false,
    Widget body = const ColoredBox(color: Colors.white),
  }) {
    return KitShell(
      settings: AppSettings(
        themeStyle: ThemeStyle.ios26,
        language: language,
        appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
      ),
      themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
      navigation: KitShellNavigation(
        destinations: destinations,
        sidebarHeader: header,
        bottomBar: bottomBar,
        sidebarController: controller,
        sidebarContentScrimOpacity: scrimOpacity,
        body: body,
      ),
    );
  }

  void setView(WidgetTester tester, double width, {double height = 800}) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Color? dimColor(WidgetTester tester) {
    final dim = find.byKey(const ValueKey('kit_push_sidebar_scrim_dim'));
    if (dim.evaluate().isEmpty) return null;
    final box = tester.widget<ColoredBox>(
      find.descendant(of: dim, matching: find.byType(ColoredBox)),
    );
    return box.color;
  }

  group('① 推挤侧栏压暗遮罩', () {
    test('默认口径为 0.20 产品取值（非零）', () {
      expect(KitPushSidebar.defaultContentScrimOpacity, 0.20);
      const push = KitPushSidebar(
        sidebar: SizedBox.shrink(),
        child: SizedBox.shrink(),
      );
      expect(push.contentScrimOpacity, 0.20);
    });

    testWidgets('打开后露出区域盖黑色 0.20 遮罩；点遮罩仍关闭；侧栏内点击不被拦截', (tester) async {
      setView(tester, 390);
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      var settingsTaps = 0;
      await tester.pumpWidget(
        shell(
          width: 390,
          controller: controller,
          bottomBar: KitSidebarBottomBar(
            onSettings: () => settingsTaps++,
            onNew: () {},
            search: KitSidebarSearch(
              builder: (context, query) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(dimColor(tester), isNull, reason: '收起态不挂遮罩');

      controller.open();
      await tester.pumpAndSettle();
      final color = dimColor(tester);
      expect(color, isNotNull);
      expect(color!.a, closeTo(0.20, 0.001));
      expect(color.r, 0.0);
      expect(color.g, 0.0);
      expect(color.b, 0.0);
      // 侧栏内点击不被遮罩拦截：设置圆钮照常响应。
      await tester.tap(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
      );
      expect(settingsTaps, 1);
      // 点侧栏动作会先收起侧栏（既有语义）；重新打开验证点右侧露出区域仍关闭。
      controller.open();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      await tester.tap(
        find.byKey(const ValueKey('kit_push_sidebar_scrim_tap')),
      );
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('深色模式同样纯黑压暗（不发灰）', (tester) async {
      setView(tester, 390);
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        shell(
          width: 390,
          controller: controller,
          dark: true,
          body: const ColoredBox(color: Colors.black),
        ),
      );
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      final color = dimColor(tester)!;
      expect(color.a, closeTo(0.20, 0.001));
      expect(color.r, 0.0);
      expect(color.g, 0.0);
      expect(color.b, 0.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('拖动跟手：遮罩不透明度 = 0.20 × 动画进度 t', (tester) async {
      setView(tester, 390);
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(shell(width: 390, controller: controller));
      await tester.pumpAndSettle();

      final drag = await tester.startGesture(const Offset(5, 300));
      await drag.moveBy(const Offset(20, 0));
      await tester.pump();
      await drag.moveBy(const Offset(120, 0));
      await tester.pump();
      final contentLeft = tester
          .getTopLeft(find.byKey(const ValueKey('kit_push_sidebar_content')))
          .dx;
      final sidebarWidth = KitSidebar.resolveNarrowWidth(390);
      final t = (contentLeft / sidebarWidth).clamp(0.0, 1.0);
      expect(t, greaterThan(0.2));
      final color = dimColor(tester)!;
      expect(color.a, closeTo(0.20 * t, 0.01));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('显式传 0 可关闭压暗；宽屏常驻侧栏不加遮罩', (tester) async {
      setView(tester, 390);
      final controller = KitSidebarController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        shell(width: 390, controller: controller, scrimOpacity: 0),
      );
      await tester.pumpAndSettle();
      controller.open();
      await tester.pumpAndSettle();
      final color = dimColor(tester);
      expect(color, isNotNull);
      expect(color!.a, 0.0);

      // 宽屏（≥840）：常驻侧栏没有遮罩层。
      setView(tester, 1100);
      await tester.pumpWidget(shell(width: 1100));
      await tester.pumpAndSettle();
      expect(find.byType(KitPushSidebar), findsNothing);
      expect(dimColor(tester), isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('②④ 搜索页：取消文字按钮 + 无设置齿轮', () {
    for (final (language, cancelText) in [
      (AppLanguage.chinese, '取消'),
      (AppLanguage.traditionalChinese, '取消'),
      (AppLanguage.english, 'Cancel'),
      (AppLanguage.japanese, 'キャンセル'),
    ]) {
      testWidgets('${language.name}：搜索页无 × 钮、有「$cancelText」、无设置齿轮', (
        tester,
      ) async {
        setView(tester, 1100);
        await tester.pumpWidget(
          shell(
            width: 1100,
            language: language,
            bottomBar: KitSidebarBottomBar(
              onSettings: () {},
              search: KitSidebarSearch(
                builder: (context, query) => Center(child: Text('q=$query')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        );
        await tester.pumpAndSettle();

        final cancel = find.byKey(const ValueKey('kit_sidebar_search_cancel'));
        expect(cancel, findsOneWidget);
        expect(find.text(cancelText), findsOneWidget);
        expect(
          find.byKey(const ValueKey('kit_sidebar_search_close')),
          findsNothing,
        );
        expect(find.byTooltip('设置'), findsNothing);
        expect(find.byIcon(Icons.settings_outlined), findsNothing);
        expect(
          find.byKey(const ValueKey('kit_sidebar_search_clear')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('清除叉与取消不同屏打架：有字才出清除，清除只清字，取消退出', (tester) async {
      setView(tester, 1100);
      final searchController = KitSidebarSearchController();
      addTearDown(searchController.dispose);
      await tester.pumpWidget(
        shell(
          width: 1100,
          bottomBar: KitSidebarBottomBar(
            onSettings: () {},
            search: KitSidebarSearch(
              controller: searchController,
              builder: (context, query) => Center(child: Text('q=$query')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('kit_sidebar_bottom_search')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('kit_sidebar_search_field'));
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_clear')),
        findsNothing,
      );

      await tester.enterText(
        find.descendant(of: field, matching: find.byType(TextField)),
        '历史',
      );
      await tester.pumpAndSettle();
      expect(find.text('q=历史'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_clear')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('kit_sidebar_search_clear')));
      await tester.pumpAndSettle();
      expect(searchController.query, isEmpty);
      expect(searchController.isPresented, isTrue);
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_clear')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('kit_sidebar_search_cancel')));
      await tester.pumpAndSettle();
      expect(searchController.isPresented, isFalse);
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
        findsOneWidget,
        reason: '侧栏底部齿轮保留',
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('③ 底部栏新建胶囊（图标 + 可见文字）', () {
    testWidgets('默认标签走 KitStrings.sidebarNew，可见文字 / tooltip / 语义同源', (
      tester,
    ) async {
      setView(tester, 1100);
      final handle = tester.ensureSemantics();
      var newTaps = 0;
      await tester.pumpWidget(
        shell(
          width: 1100,
          bottomBar: KitSidebarBottomBar(
            onNew: () => newTaps++,
            search: KitSidebarSearch(
              builder: (context, query) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final newBtn = find.byKey(const ValueKey('kit_sidebar_bottom_new'));
      expect(newBtn, findsOneWidget);
      expect(
        find.descendant(of: newBtn, matching: find.text('新建')),
        findsOneWidget,
      );
      final addIcon = tester
          .widget<Icon>(
            find.descendant(of: newBtn, matching: find.byType(Icon)),
          )
          .icon!;
      expect(addIcon, themedIcon(tester.element(newBtn), Icons.add));
      // 胶囊形态：高 48，宽 > 48（图标 + 文字，不是 48 圆钮）。
      final size = tester.getSize(newBtn);
      expect(size.height, closeTo(48, 0.5));
      expect(size.width, greaterThan(60));
      // 语义标签与可见文字一致且不重复朗读。
      final byLabel = find.bySemanticsLabel('新建');
      expect(byLabel, findsOneWidget);
      expect(
        tester.getSemantics(byLabel),
        isSemantics(label: '新建', isButton: true),
      );
      expect(find.byTooltip('新建'), findsOneWidget);

      await tester.tap(newBtn);
      expect(newTaps, 1);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('自定义 newTooltip（如「新建对话」）：可见标签同源、点击生效', (tester) async {
      setView(tester, 1100);
      var newTaps = 0;
      await tester.pumpWidget(
        shell(
          width: 1100,
          bottomBar: KitSidebarBottomBar(
            newTooltip: '新建对话',
            onNew: () => newTaps++,
            search: KitSidebarSearch(
              builder: (context, query) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final newBtn = find.byKey(const ValueKey('kit_sidebar_bottom_new'));
      expect(
        find.descendant(of: newBtn, matching: find.text('新建对话')),
        findsOneWidget,
      );
      expect(find.byTooltip('新建对话'), findsOneWidget);
      await tester.tap(newBtn);
      expect(newTaps, 1);
      expect(tester.takeException(), isNull);
    });

    for (final width in [360.0, 375.0, 390.0, 430.0]) {
      testWidgets('屏宽 $width 推挤侧栏：三槽位同行不溢出，搜索胶囊守住最小可用宽', (tester) async {
        setView(tester, width);
        final controller = KitSidebarController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          shell(
            width: width,
            controller: controller,
            bottomBar: KitSidebarBottomBar(
              newTooltip: '新建对话',
              onSettings: () {},
              onNew: () {},
              search: KitSidebarSearch(
                builder: (context, query) => Center(child: Text('q=$query')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        controller.open();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final searchRect = tester.getRect(
          find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        );
        expect(searchRect.width, greaterThanOrEqualTo(84));
        final settingsRect = tester.getRect(
          find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
        );
        final newRect = tester.getRect(
          find.byKey(const ValueKey('kit_sidebar_bottom_new')),
        );
        // 三槽位同一行、居中对齐且互不重叠。
        expect(searchRect.center.dy, closeTo(newRect.center.dy, 1.0));
        expect(settingsRect.center.dy, closeTo(newRect.center.dy, 1.0));
        expect(settingsRect.right, lessThanOrEqualTo(searchRect.left + 0.5));
        expect(searchRect.right, lessThanOrEqualTo(newRect.left + 0.5));
        // 360/375 紧凑档标签完整可读（不被省略）。
        if (width <= 375) {
          final label = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(const ValueKey('kit_sidebar_bottom_new')),
              matching: find.text('新建对话'),
            ),
          );
          expect(label.didExceedMaxLines, isFalse);
        }
        // 搜索胶囊仍可点开。
        await tester.tap(
          find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('kit_sidebar_search_page')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('宽屏 288 常驻侧栏：紧凑档不溢出；超长标签单行省略且不挤压搜索', (tester) async {
      setView(tester, 1100);
      await tester.pumpWidget(
        shell(
          width: 1100,
          bottomBar: KitSidebarBottomBar(
            newTooltip: '创建一段全新的对话记录',
            onSettings: () {},
            onNew: () {},
            search: KitSidebarSearch(
              builder: (context, query) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final searchRect = tester.getRect(
        find.byKey(const ValueKey('kit_sidebar_bottom_search')),
      );
      expect(searchRect.width, greaterThanOrEqualTo(84));
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const ValueKey('kit_sidebar_bottom_new')),
          matching: find.text('创建一段全新的对话记录'),
        ),
      );
      expect(label.didExceedMaxLines, isTrue);
      expect(label.maxLines, 1);
    });

    testWidgets('横屏 iPhone 宽屏（前沿安全区 62 → 侧栏内容 226）：极窄档三槽位不溢出、新建标签可见、搜索可点', (
      tester,
    ) async {
      setView(tester, 956, height: 440);
      tester.view.padding = const FakeViewPadding(
        left: 62,
        right: 62,
        bottom: 21,
      );
      await tester.pumpWidget(
        shell(
          width: 956,
          bottomBar: KitSidebarBottomBar(
            newTooltip: '新建对话',
            onSettings: () {},
            onNew: () {},
            search: KitSidebarSearch(
              builder: (context, query) => Center(child: Text('q=$query')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final search = find.byKey(const ValueKey('kit_sidebar_bottom_search'));
      final searchRect = tester.getRect(search);
      expect(searchRect.width, greaterThanOrEqualTo(48));
      expect(searchRect.height, closeTo(48, 0.5));
      final newBtn = find.byKey(const ValueKey('kit_sidebar_bottom_new'));
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(of: newBtn, matching: find.text('新建对话')),
      );
      expect(label.didExceedMaxLines, isFalse, reason: '极窄档新建标签仍完整显示');
      final settingsRect = tester.getRect(
        find.byKey(const ValueKey('kit_sidebar_bottom_settings')),
      );
      final newRect = tester.getRect(newBtn);
      expect(settingsRect.right, lessThanOrEqualTo(searchRect.left + 0.5));
      expect(searchRect.right, lessThanOrEqualTo(newRect.left + 0.5));
      expect(newRect.right, lessThanOrEqualTo(KitSidebar.defaultExpandedWidth));
      // 图标胶囊仍可点开搜索页。
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('kit_sidebar_search_page')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('宽屏折叠 rail 72：底部栏不渲染（图标态不溢出，由侧栏主体承载）', (tester) async {
      setView(tester, 1100);
      await tester.pumpWidget(
        shell(
          width: 1100,
          bottomBar: KitSidebarBottomBar(
            newTooltip: '新建对话',
            onSettings: () {},
            onNew: () {},
            search: KitSidebarSearch(
              builder: (context, query) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_new')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('kit_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(KitSidebar)).width,
        closeTo(KitSidebar.defaultCollapsedWidth, 0.5),
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_new')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('kit_sidebar_bottom_search')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('⑥ KitSidebarProfile 无副标题紧凑形态', () {
    Future<void> pumpProfile(
      WidgetTester tester, {
      required double width,
      String? subtitle,
      String title = 'DayGet',
    }) async {
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(themeStyle: ThemeStyle.ios26),
          home: Center(
            child: SizedBox(
              width: width,
              child: KitSidebarProfile(title: title, subtitle: subtitle),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('无 subtitle 自动紧凑（约 56）< 有 subtitle（约 72），下游零改动', (
      tester,
    ) async {
      await pumpProfile(tester, width: 288);
      final compactHeight = tester
          .getSize(find.byType(KitSidebarProfile))
          .height;
      expect(compactHeight, closeTo(56, 1.0));

      await pumpProfile(tester, width: 288, subtitle: '底座示例');
      final fullHeight = tester.getSize(find.byType(KitSidebarProfile)).height;
      expect(fullHeight, closeTo(72, 1.0));
      expect(compactHeight, lessThan(fullHeight));
      expect(tester.takeException(), isNull);
    });

    testWidgets('长标题单行省略不溢出（紧凑 / 标准两态）', (tester) async {
      const longTitle = '一个非常非常非常非常非常非常长的应用名称用于测试单行省略';
      await pumpProfile(tester, width: 180, title: longTitle);
      expect(tester.takeException(), isNull);
      final compactText = tester.renderObject<RenderParagraph>(
        find.text(longTitle),
      );
      expect(compactText.maxLines, 1);
      expect(compactText.didExceedMaxLines, isTrue);

      await pumpProfile(
        tester,
        width: 180,
        title: longTitle,
        subtitle: '带副标题时同样单行省略',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
