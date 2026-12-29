import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, AppearanceMode, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// `ThemeOptions` 主题开关配置层回归测试：
/// 每个开关至少覆盖「默认开 = 原行为」与「关 = 回退表现」。
void main() {
  Future<BuildContext> pumpShell(
    WidgetTester tester, {
    required Widget child,
    ThemeOptions options = const ThemeOptions(),
    ThemeStyle style = ThemeStyle.ios26,
    AppearanceMode mode = AppearanceMode.light,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          themeStyle: style,
          appearanceMode: mode,
          language: AppLanguage.chinese,
        ),
        themeOptions: options,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              captured = context;
              return child;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return captured;
  }

  group('默认配置向后兼容', () {
    test('默认值 = 当前默认主题行为，copyWith/相等性可靠', () {
      const d = ThemeOptions();
      expect(d.themeStyles, containsAll(ThemeStyle.values));
      expect(d.glassEffects, isTrue);
      expect(d.glassBackdrop, isTrue);
      expect(d.paperTexture, isTrue);
      expect(d.darkMode, isTrue);
      expect(d.brandFooter, isTrue);
      expect(d.accentColor, isNull);
      expect(d.accentColorDark, isNull);
      expect(d.roundedCorners, isTrue);
      expect(d.fontScaling, isTrue);
      expect(d.animations, isTrue);
      expect(d.sfSymbols, isTrue);
      expect(d, const ThemeOptions());
      expect(
        d.copyWith(accentColor: const Color(0xFF00695C)).accentColor,
        const Color(0xFF00695C),
      );
      // accentColor 可以显式清回 null（copyWith 用哨兵区分「不改」与「清空」）。
      expect(
        d.copyWith(accentColor: const Color(0xFF00695C))
            .copyWith(accentColor: null)
            .accentColor,
        isNull,
      );
      // accentColorDark 同样支持哨兵清空与相等性比较。
      final dual = d.copyWith(
        accentColor: const Color(0xFF00695C),
        accentColorDark: const Color(0xFF80CBC4),
      );
      expect(dual.accentColorDark, const Color(0xFF80CBC4));
      expect(dual, isNot(d.copyWith(accentColor: const Color(0xFF00695C))));
      expect(dual.copyWith(accentColorDark: null).accentColorDark, isNull);
    });

    test('无强调色/保留圆角时 applyToTokens 原样返回', () {
      final tokens = tokensFor(ThemeStyle.ios26, false);
      expect(const ThemeOptions().applyToTokens(tokens), same(tokens));
    });
  });

  group('themeStyles', () {
    testWidgets('默认全部可用；关掉当前风格回退第一个启用风格', (tester) async {
      final context = await pumpShell(
        tester,
        child: const SizedBox(),
        style: ThemeStyle.ios26,
      );
      expect(KitTheme.of(context).themeStyle, ThemeStyle.ios26);

      final fallbackContext = await pumpShell(
        tester,
        child: const SizedBox(),
        style: ThemeStyle.ios26,
        options: const ThemeOptions(
          themeStyles: {ThemeStyle.swiss, ThemeStyle.eInk},
        ),
      );
      expect(KitTheme.of(fallbackContext).themeStyle, ThemeStyle.swiss);
      expect(
        const ThemeOptions(themeStyles: {ThemeStyle.eInk}).resolveStyle(
          ThemeStyle.ios26,
        ),
        ThemeStyle.eInk,
      );
    });

    testWidgets('设置页只列出启用风格，darkMode 关闭时隐藏深浅入口', (tester) async {
      await pumpShell(
        tester,
        options: const ThemeOptions(
          themeStyles: {ThemeStyle.swiss, ThemeStyle.eInk},
          darkMode: false,
        ),
        child: SettingsScreen(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          onSettingsChange: (_) {},
          onBackClick: () {},
        ),
      );
      expect(find.text('瑞士'), findsOneWidget);
      expect(find.text('深浅模式'), findsNothing);

      await tester.tap(find.text('主题风格'));
      await tester.pumpAndSettle();
      expect(find.text('瑞士'), findsWidgets);
      expect(find.text('电子纸'), findsOneWidget);
      expect(find.text('iOS 26'), findsNothing);
    });
  });

  group('glassEffects', () {
    testWidgets('开：LiquidGlass 挂 BackdropFilter；关：不挂模糊且实色 alpha=1', (
      tester,
    ) async {
      await pumpShell(
        tester,
        child: const Center(
          child: LiquidGlass(child: SizedBox(width: 80, height: 44)),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);

      await pumpShell(
        tester,
        options: const ThemeOptions(glassEffects: false),
        child: const Center(
          child: LiquidGlass(child: SizedBox(width: 80, height: 44)),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final solid = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(LiquidGlass),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(solid.color.a, 1.0);
    });

    testWidgets('关掉玻璃同样作用于 VibrancyBackdrop / ScrollEdgeEffect', (
      tester,
    ) async {
      await pumpShell(
        tester,
        options: const ThemeOptions(glassEffects: false),
        child: const Column(
          children: [
            Expanded(child: VibrancyBackdrop(child: SizedBox.expand())),
            SizedBox(
              width: 300,
              height: 40,
              child: ScrollEdgeEffect(visible: true),
            ),
          ],
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('glassBackdrop', () {
    bool hasGradient(WidgetTester tester, Type scope) {
      return tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(scope),
              matching: find.byType(DecoratedBox),
            ),
          )
          .any(
            (d) =>
                d.decoration is BoxDecoration &&
                (d.decoration as BoxDecoration).gradient != null,
          );
    }

    testWidgets('开：LiquidGlassBackdrop 画渐变壁纸；关：回退主题纯底色', (
      tester,
    ) async {
      await pumpShell(
        tester,
        style: ThemeStyle.ios26,
        child: const LiquidGlassBackdrop(child: SizedBox.expand()),
      );
      expect(hasGradient(tester, LiquidGlassBackdrop), isTrue);

      await pumpShell(
        tester,
        style: ThemeStyle.ios26,
        options: const ThemeOptions(glassBackdrop: false),
        child: const LiquidGlassBackdrop(child: SizedBox.expand()),
      );
      expect(hasGradient(tester, LiquidGlassBackdrop), isFalse);
      final bg = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(LiquidGlassBackdrop),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(bg.color, const Color(0xFFF2F2F7));
    });
  });

  group('paperTexture', () {
    testWidgets('开：PaperTexture 画网点；关：不画、只留 child', (tester) async {
      await pumpShell(
        tester,
        style: ThemeStyle.eInk,
        child: const PaperTexture(child: SizedBox(width: 80, height: 80)),
      );
      expect(
        // 统一外壳在 E-Ink 下也会铺一层纸纹底；取最内层（测试传入的那个）验证组件行为。
        find.descendant(
          of: find.byType(PaperTexture).last,
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );

      await pumpShell(
        tester,
        style: ThemeStyle.eInk,
        options: const ThemeOptions(paperTexture: false),
        child: const PaperTexture(child: SizedBox(width: 80, height: 80)),
      );
      expect(
        find.descendant(
          of: find.byType(PaperTexture).last,
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });

  group('darkMode', () {
    testWidgets('开：跟随 AppearanceMode.dark；关：强制浅色', (tester) async {
      final darkContext = await pumpShell(
        tester,
        mode: AppearanceMode.dark,
        child: const SizedBox(),
      );
      expect(KitTheme.of(darkContext).isDark, isTrue);
      expect(Theme.of(darkContext).brightness, Brightness.dark);

      final forcedLight = await pumpShell(
        tester,
        mode: AppearanceMode.dark,
        options: const ThemeOptions(darkMode: false),
        child: const SizedBox(),
      );
      expect(KitTheme.of(forcedLight).isDark, isFalse);
      expect(Theme.of(forcedLight).brightness, Brightness.light);
    });
  });

  group('brandFooter', () {
    testWidgets('开：渲染品牌页脚（公司 logo）；关：不占位', (tester) async {
      await pumpShell(
        tester,
        child: const SingleChildScrollView(child: BrandFooter()),
      );
      expect(
        find.descendant(
          of: find.byType(BrandFooter),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );

      await pumpShell(
        tester,
        options: const ThemeOptions(brandFooter: false),
        child: const SingleChildScrollView(child: BrandFooter()),
      );
      expect(
        find.descendant(
          of: find.byType(BrandFooter),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(BrandFooter),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(find.byType(BrandFooter), findsOneWidget);
    });
  });

  group('accentColor', () {
    testWidgets('默认用风格预置强调色；设置后覆盖 primary/onPrimary', (
      tester,
    ) async {
      const accent = Color(0xFF00695C);
      final defaultContext = await pumpShell(tester, child: const SizedBox());
      expect(
        KitTheme.of(defaultContext).colorScheme.primary,
        const Color(0xFF007AFF),
      );

      final accentContext = await pumpShell(
        tester,
        options: const ThemeOptions(accentColor: accent),
        child: const SizedBox(),
      );
      expect(KitTheme.of(accentContext).colorScheme.primary, accent);
      expect(KitTheme.of(accentContext).colorScheme.onPrimary, Colors.white);
      expect(themedAccentTextColor(accentContext), accent);

      // 关掉（null）回到预置强调色。
      final offContext = await pumpShell(
        tester,
        options: const ThemeOptions(accentColor: accent).copyWith(
          accentColor: null,
        ),
        child: const SizedBox(),
      );
      expect(
        KitTheme.of(offContext).colorScheme.primary,
        const Color(0xFF007AFF),
      );
    });
  });

  group('accentColor 浅/深双色', () {
    testWidgets('双色声明：浅色用 accentColor，深色用 accentColorDark', (
      tester,
    ) async {
      const light = Color(0xFF00695C);
      const dark = Color(0xFF80CBC4);
      const options = ThemeOptions(
        accentColor: light,
        accentColorDark: dark,
      );

      final lightContext = await pumpShell(
        tester,
        options: options,
        mode: AppearanceMode.light,
        child: const SizedBox(),
      );
      expect(KitTheme.of(lightContext).colorScheme.primary, light);
      expect(KitTheme.of(lightContext).colorScheme.onPrimary, Colors.white);
      expect(themedAccentTextColor(lightContext), light);

      final darkContext = await pumpShell(
        tester,
        options: options,
        mode: AppearanceMode.dark,
        child: const SizedBox(),
      );
      expect(KitTheme.of(darkContext).isDark, isTrue);
      expect(KitTheme.of(darkContext).colorScheme.primary, dark);
      expect(KitTheme.of(darkContext).colorScheme.onPrimary, Colors.black);
      expect(themedAccentTextColor(darkContext), dark);
    });

    testWidgets('向后兼容：只写 accentColor 时浅/深都沿用同一个色', (
      tester,
    ) async {
      const accent = Color(0xFF00695C);
      final lightContext = await pumpShell(
        tester,
        options: const ThemeOptions(accentColor: accent),
        mode: AppearanceMode.light,
        child: const SizedBox(),
      );
      final darkContext = await pumpShell(
        tester,
        options: const ThemeOptions(accentColor: accent),
        mode: AppearanceMode.dark,
        child: const SizedBox(),
      );
      expect(KitTheme.of(lightContext).colorScheme.primary, accent);
      expect(KitTheme.of(darkContext).colorScheme.primary, accent);
      expect(themedAccentTextColor(darkContext), accent);
    });

    testWidgets('只写深色强调色：浅色不动，深色覆盖', (tester) async {
      const dark = Color(0xFF80CBC4);
      const options = ThemeOptions(accentColorDark: dark);
      final lightContext = await pumpShell(
        tester,
        options: options,
        mode: AppearanceMode.light,
        child: const SizedBox(),
      );
      expect(
        KitTheme.of(lightContext).colorScheme.primary,
        const Color(0xFF007AFF),
        reason: '浅色仍用主题预置强调色',
      );
      final darkContext = await pumpShell(
        tester,
        options: options,
        mode: AppearanceMode.dark,
        child: const SizedBox(),
      );
      expect(KitTheme.of(darkContext).colorScheme.primary, dark);
    });

    test('effectiveAccentColor 按深浅选色', () {
      const options = ThemeOptions(
        accentColor: Color(0xFF00695C),
        accentColorDark: Color(0xFF80CBC4),
      );
      expect(options.effectiveAccentColor(isDark: false), const Color(0xFF00695C));
      expect(options.effectiveAccentColor(isDark: true), const Color(0xFF80CBC4));
      expect(
        const ThemeOptions(accentColor: Color(0xFF00695C))
            .effectiveAccentColor(isDark: true),
        const Color(0xFF00695C),
      );
    });
  });

  group('roundedCorners', () {
    testWidgets('开：保留主题圆角与胶囊；关：全直角（tokens/helper/LiquidGlass）', (
      tester,
    ) async {
      final rounded = await pumpShell(tester, child: const SizedBox());
      expect(KitTheme.of(rounded).shapes.medium.topLeft.x, 26);
      expect(KitTheme.of(rounded).cornerStyle, CornerStyle.rounded);
      expect(themedCorner(rounded, 12), BorderRadius.circular(12));
      expect(themedPill(rounded), KitShapes.pill);

      final square = await pumpShell(
        tester,
        options: const ThemeOptions(roundedCorners: false),
        child: const Center(
          child: LiquidGlass(child: SizedBox(width: 80, height: 44)),
        ),
      );
      expect(KitTheme.of(square).shapes.medium, BorderRadius.zero);
      expect(KitTheme.of(square).cornerStyle, CornerStyle.square);
      expect(themedCorner(square, 12), BorderRadius.zero);
      expect(themedPill(square), BorderRadius.zero);

      final clip = tester.widget<ClipRRect>(
        find
            .descendant(
              of: find.byType(LiquidGlass),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(clip.borderRadius, BorderRadius.zero);
    });
  });

  group('fontScaling', () {
    testWidgets('开：跟随系统 textScaler；关：固定 1×', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final on = await pumpShell(tester, child: const SizedBox());
      expect(MediaQuery.textScalerOf(on).scale(10), 20);

      final off = await pumpShell(
        tester,
        options: const ThemeOptions(fontScaling: false),
        child: const SizedBox(),
      );
      expect(MediaQuery.textScalerOf(off).scale(10), 10);
    });
  });

  group('animations', () {
    testWidgets('开：允许主题动效；关：强制减动效、时长归零', (tester) async {
      final on = await pumpShell(tester, child: const SizedBox());
      expect(motionDisabled(on), isFalse);
      expect(
        motionDuration(on, const Duration(milliseconds: 300)),
        const Duration(milliseconds: 300),
      );

      final off = await pumpShell(
        tester,
        options: const ThemeOptions(animations: false),
        child: const SizedBox(),
      );
      expect(motionDisabled(off), isTrue);
      expect(motionDisabled(off), isTrue);
      expect(
        motionDuration(off, const Duration(milliseconds: 300)),
        Duration.zero,
      );
    });
  });

  group('sfSymbols', () {
    testWidgets('开：iOS 26 用 SF Symbols；关：回退基础图标，其它主题不变', (
      tester,
    ) async {
      final iosOn = await pumpShell(tester, child: const SizedBox());
      expect(
        themedIcon(iosOn, Icons.check).fontFamily,
        kSfSymbolsFontFamily,
      );

      final iosOff = await pumpShell(
        tester,
        options: const ThemeOptions(sfSymbols: false),
        child: const SizedBox(),
      );
      expect(themedIcon(iosOff, Icons.check), Icons.check);

      // 其它主题的图标变体规则与 Android 既有行为不因该 iOS 开关回退。
      final swissOff = await pumpShell(
        tester,
        style: ThemeStyle.swiss,
        options: const ThemeOptions(sfSymbols: false),
        child: const SizedBox(),
      );
      expect(themedIcon(swissOff, Icons.check), Icons.check_sharp);
    });
  });
}
