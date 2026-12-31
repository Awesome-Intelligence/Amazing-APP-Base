import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 路由转场回归：
/// - 页面带 `KitPageBackdrop` 不透明底衬，转场不把旧页/旧玻璃层透出来；
/// - 时长取 `Ios26Motion.standard`（320ms），旧页 28% 视差后退；
/// - 减少动态效果时改无位移溶解，旧页透明度归零。
void main() {
  ThemeTokens tokens([bool dark = false]) =>
      tokensFor(ThemeStyle.ios26, dark);

  Future<void> pumpWithTheme(
    WidgetTester tester,
    Widget child, {
    bool reducedMotion = false,
    bool dark = false,
  }) {
    final t = tokens(dark);
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: KitTheme(
          tokens: t,
          reducedMotion: reducedMotion,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: child,
          ),
        ),
      ),
    );
  }

  group('KitPageBackdrop', () {
    testWidgets('iOS 26 铺流光壁纸；其它风格铺主题底色', (tester) async {
      await pumpWithTheme(
        tester,
        const KitPageBackdrop(child: SizedBox.expand()),
      );
      expect(find.byType(LiquidGlassBackdrop), findsOneWidget);

      for (final style in [ThemeStyle.swiss, ThemeStyle.eInk]) {
        final t = tokensFor(style, false);
        await pumpWithTheme(
          tester,
          const KitPageBackdrop(child: SizedBox.expand()),
          dark: false,
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: KitTheme(
              tokens: t,
              child: const KitPageBackdrop(child: SizedBox.expand()),
            ),
          ),
        );
        expect(find.byType(LiquidGlassBackdrop), findsNothing);
        expect(find.byType(ColoredBox), findsWidgets);
      }
    });
  });

  group('Ios26PageTransitionsBuilder', () {
    test('时长取 Ios26Motion.standard（320ms），不再拖 500ms 尾段', () {
      const builder = Ios26PageTransitionsBuilder();
      expect(builder.transitionDuration, Ios26Motion.standard);
      expect(builder.reverseTransitionDuration, Ios26Motion.standard);
    });

    testWidgets('旧页按 28% 视差后退（Ios26Motion.smooth）', (tester) async {
      const builder = Ios26PageTransitionsBuilder();
      late BuildContext captured;
      await pumpWithTheme(
        tester,
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      );
      final transition = builder.delegatedTransition!(
        captured,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(0.5),
        false,
        const Text('旧页'),
      );
      await pumpWithTheme(tester, transition!);
      final slide = tester.widget<SlideTransition>(
        find.byType(SlideTransition),
      );
      expect(
        slide.position.value.dx,
        closeTo(-0.28 * Ios26Motion.smooth.transform(0.5), 1e-6),
      );
      expect(find.text('旧页'), findsOneWidget);
    });

    testWidgets('减动效时旧页用无位移溶解，透明度 1→0', (tester) async {
      const builder = Ios26PageTransitionsBuilder();
      late BuildContext captured;
      await pumpWithTheme(
        tester,
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
        reducedMotion: true,
      );
      final transition = builder.delegatedTransition!(
        captured,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(0.5),
        false,
        const Text('旧页'),
      );
      await pumpWithTheme(tester, transition!, reducedMotion: true);
      expect(find.byType(FadeTransition), findsOneWidget);
      final fade = tester.widget<FadeTransition>(
        find.byType(FadeTransition),
      );
      expect(
        fade.opacity.value,
        closeTo(1 - Ios26Motion.smooth.transform(0.5), 1e-6),
      );
      expect(find.byType(SlideTransition), findsNothing);
    });

    testWidgets('新页包 KitPageBackdrop；转场结束旧页离场', (tester) async {
      final t = tokens();
      await tester.pumpWidget(
        MaterialApp(
          theme: kitThemeData(t),
          builder: (context, navigator) => KitTheme(
            tokens: t,
            child: navigator ?? const SizedBox.shrink(),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(
                        body: Center(child: Text('新页')),
                      ),
                    ),
                  ),
                  child: const Text('打开'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // 转场途中：新页自带不透明底衬，且旧页开始视差后退。
      expect(find.byType(KitPageBackdrop), findsWidgets);
      expect(
        find.ancestor(
          of: find.text('新页'),
          matching: find.byType(KitPageBackdrop),
        ),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(find.text('新页'), findsOneWidget);
      expect(find.text('打开'), findsNothing);
    });
  });
}
