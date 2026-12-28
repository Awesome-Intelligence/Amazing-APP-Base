import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 27 主题对齐（2026-12-28）回归测试：
/// 锁定减少透明度不透明回退、粗体文本、Dynamic Type 200% 布局、
/// SF Symbols 随文字缩放，以及长数字不再被省略号截断。
void main() {
  Widget wrapIos(
    Widget child, {
    double textScale = 1.0,
    bool dark = false,
    bool reduceTransparency = false,
    bool highContrast = false,
    bool boldText = false,
  }) {
    final tokens = tokensFor(
      ThemeStyle.ios26,
      dark,
      highContrast: highContrast,
      boldText: boldText,
    );
    return MaterialApp(
      theme: kitThemeData(tokens),
      home: Builder(
        builder: (context) {
          final base = MediaQuery.of(context);
          return MediaQuery(
            data: base.copyWith(
              textScaler: TextScaler.linear(textScale),
              highContrast: highContrast,
              boldText: boldText,
            ),
            child: KitTheme(
              tokens: tokens,
              reduceTransparency: reduceTransparency,
              child: KitStringsScope(
                strings: KitStrings.forLanguage(AppLanguage.chinese),
                child: Scaffold(body: child),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> setPhoneViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Reduce Transparency 回退完全不透明', () {
    testWidgets('LiquidGlass 降低透明度：不挂模糊、实色 alpha=1.0', (tester) async {
      await tester.pumpWidget(
        wrapIos(
          const Center(
            child: LiquidGlass(child: SizedBox(width: 80, height: 44)),
          ),
          reduceTransparency: true,
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final box = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(LiquidGlass),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(box.color.a, 1.0);

      await tester.pumpWidget(
        wrapIos(
          const Center(
            child: LiquidGlass(child: SizedBox(width: 80, height: 44)),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('VibrancyBackdrop 降低透明度：无模糊、底色 alpha=1.0', (tester) async {
      await tester.pumpWidget(
        wrapIos(
          const VibrancyBackdrop(child: SizedBox.expand()),
          reduceTransparency: true,
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final box = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(VibrancyBackdrop),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(box.color.a, 1.0);
    });

    testWidgets('ScrollEdgeEffect 降低透明度：无模糊，栏缘雾色不透明起步', (tester) async {
      await tester.pumpWidget(
        wrapIos(
          const SizedBox(
            width: 402,
            height: 120,
            child: ScrollEdgeEffect(visible: true),
          ),
          reduceTransparency: true,
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final decorated = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(ScrollEdgeEffect),
          matching: find.byType(DecoratedBox),
        ),
      );
      final gradientBox = decorated.firstWhere(
        (d) =>
            d.decoration is BoxDecoration &&
            (d.decoration as BoxDecoration).gradient is LinearGradient,
      );
      final gradient =
          (gradientBox.decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(gradient.colors.first.a, 1.0);
    });
  });

  group('粗体文本（Bold Text）', () {
    test('ios26ThemeTokens(boldText: true) 字重加一档且同步可变字体 wght', () {
      final regular = tokensFor(ThemeStyle.ios26, false);
      final bold = tokensFor(ThemeStyle.ios26, false, boldText: true);
      expect(bold.boldText, isTrue);
      expect(regular.textTheme.bodyLarge?.fontWeight, FontWeight.w400);
      expect(bold.textTheme.bodyLarge?.fontWeight, FontWeight.w600);
      expect(bold.textTheme.headlineSmall?.fontWeight, FontWeight.w700);
      expect(bold.textTheme.displayLarge?.fontWeight, FontWeight.w800);
      expect(
        bold.textTheme.bodyLarge?.fontVariations
            ?.where((v) => v.axis == 'wght')
            .first
            .value,
        600,
      );
      // 字号/行高/字距保持不变，光学字号轴保留。
      expect(bold.textTheme.bodyLarge?.fontSize, 17);
      expect(
        bold.textTheme.displayLarge?.fontVariations
            ?.where((v) => v.axis == 'opsz')
            .first
            .value,
        34,
      );
      // 其它主题不受 boldText 参数影响。
      expect(
        tokensFor(ThemeStyle.swiss, false, boldText: true).boldText,
        isFalse,
      );
    });

    testWidgets('KitAppShell 跟随系统 Bold Text 切换 tokens 与 Theme 字重', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(boldText: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      late BuildContext captured;
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(KitTheme.of(captured).boldText, isTrue);
      expect(
        KitTheme.of(captured).textTheme.bodyLarge?.fontWeight,
        FontWeight.w600,
      );
      expect(
        Theme.of(captured).textTheme.bodyLarge?.fontWeight,
        FontWeight.w600,
      );
    });

    testWidgets('Bold Text 下组件显式字重也跟随加粗', (tester) async {
      await tester.pumpWidget(
        wrapIos(
          SettingsScreen(
            settings: const AppSettings(
              themeStyle: ThemeStyle.ios26,
              language: AppLanguage.chinese,
            ),
            onSettingsChange: (_) {},
            onBackClick: () {},
          ),
          boldText: true,
        ),
      );
      await tester.pumpAndSettle();
      final title = tester.widget<Text>(find.text('主题风格'));
      expect(title.style?.fontWeight, FontWeight.w600);
    });

    testWidgets('KitFloatingActionButton iOS 26 走 Liquid Glass，其它主题保持 M3', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapIos(
          Center(
            child: KitFloatingActionButton(
              onPressed: () {},
              icon: Icons.add,
              label: '记一笔',
            ),
          ),
        ),
      );
      expect(find.byType(LiquidGlass), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      final swiss = tokensFor(ThemeStyle.swiss, false);
      await tester.pumpWidget(
        MaterialApp(
          theme: kitThemeData(swiss),
          home: KitTheme(
            tokens: swiss,
            child: KitStringsScope(
              strings: KitStrings.forLanguage(AppLanguage.chinese),
              child: Scaffold(
                body: Center(
                  child: KitFloatingActionButton(
                    onPressed: () {},
                    icon: Icons.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byType(LiquidGlass), findsNothing);
    });
  });

  group('Dynamic Type 200% 与 SF Symbols 缩放', () {
    testWidgets('图标随文字缩放（applyTextScaling 开启）', (tester) async {
      await tester.pumpWidget(
        wrapIos(
          const Center(child: Icon(Icons.check, size: 20)),
          textScale: 2.0,
        ),
      );
      expect(tester.getSize(find.byType(Icon)).width, closeTo(40, 0.01));
    });

    testWidgets('StatsCard 长数字完整显示；200% 时改为纵向排列不溢出', (tester) async {
      await setPhoneViewport(tester);
      const stats = [
        StatItemData(
          title: '支出',
          value: '¥866.10',
          icon: Icons.arrow_downward,
          color: Colors.red,
        ),
        StatItemData(
          title: '收入',
          value: '¥11,540.00',
          icon: Icons.arrow_upward,
          color: Colors.green,
        ),
        StatItemData(
          title: '笔数',
          value: '5',
          icon: Icons.event,
          color: Colors.blue,
        ),
      ];
      await tester.pumpWidget(
        wrapIos(
          const Padding(
            padding: EdgeInsets.all(16),
            child: StatsCard(stats: stats),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      // 长数字不允许回退成省略号：用 FittedBox 等比兜底。
      expect(find.byType(FittedBox), findsNWidgets(3));

      await tester.pumpWidget(
        wrapIos(
          const Padding(
            padding: EdgeInsets.all(16),
            child: StatsCard(stats: stats),
          ),
          textScale: 2.0,
        ),
      );
      expect(tester.takeException(), isNull);
      final items = tester.widgetList<StatItem>(find.byType(StatItem)).toList();
      final xs = items.map((e) => tester.getTopLeft(find.byWidget(e)).dx);
      expect(xs.toSet().length, 1, reason: '200% 时应纵向单列排列');
    });

    testWidgets('PrimaryButton / SecondaryButton 200% 不裁切', (tester) async {
      await setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapIos(
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(text: '保存修改', onPressed: () {}),
                const SizedBox(height: 12),
                SecondaryButton(text: '取消操作', onPressed: () {}),
                const SizedBox(height: 12),
                SmallSecondaryButton(text: '小号按钮', onPressed: () {}),
              ],
            ),
          ),
          textScale: 2.0,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PrimaryButton)).height,
        greaterThan(50),
      );
    });

    testWidgets('悬浮标签栏 200% 时胶囊长高、标签不溢出', (tester) async {
      await setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapIos(
          const Align(
            alignment: Alignment.bottomCenter,
            child: AppBottomNavigation(
              selectedIndex: 0,
              onItemSelected: _noop,
              items: [
                BottomNavItem(label: '示例', icon: Icons.widgets_outlined),
                BottomNavItem(label: '对话', icon: Icons.chat_bubble_outline),
                BottomNavItem(label: '目录', icon: Icons.folder_outlined),
              ],
            ),
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final capsule = tester.getSize(find.byType(LiquidGlass).first);
      expect(capsule.height, greaterThan(64));
    });

    testWidgets('Header 200% 工具栏不溢出', (tester) async {
      await setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapIos(
          Align(
            alignment: Alignment.topCenter,
            child: Header(
              title: '设置',
              leading1: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.chevron_left),
              ),
              action1: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.search),
              ),
              menu: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.settings_outlined),
              ),
            ),
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('设置页 200% 不溢出', (tester) async {
      await setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapIos(
          SettingsScreen(
            settings: const AppSettings(
              themeStyle: ThemeStyle.ios26,
              language: AppLanguage.chinese,
            ),
            onSettingsChange: (_) {},
            onBackClick: () {},
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('搜索框 200% 不裁切（内联 / 工具栏两种形态）', (tester) async {
      await setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapIos(
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                KitSearchBar(query: '', onQueryChange: (_) {}, onSearch: () {}),
                const SizedBox(height: 12),
                KitSearchBar(
                  query: '',
                  onQueryChange: (_) {},
                  onSearch: () {},
                  inToolbar: true,
                ),
              ],
            ),
          ),
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

void _noop(int _) {}
