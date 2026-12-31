import 'package:demo/route_transition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart'
    show
        Ios26Motion,
        KitPageBackdrop,
        KitStrings,
        KitStringsScope,
        KitTheme,
        tokensFor;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  Future<Duration> resolveDuration(
    WidgetTester tester, {
    required ThemeStyle style,
    bool reducedMotion = false,
  }) async {
    late Duration duration;
    final tokens = tokensFor(style, false);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: KitTheme(
          tokens: tokens,
          reducedMotion: reducedMotion,
          child: Builder(
            builder: (context) {
              duration = routeTransitionDuration(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return duration;
  }

  Widget themed(Widget child, {bool reducedMotion = false}) {
    final tokens = tokensFor(ThemeStyle.ios26, false);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: KitTheme(
        tokens: tokens,
        reducedMotion: reducedMotion,
        child: KitStringsScope(
          strings: KitStrings.forLanguage(AppLanguage.chinese),
          child: child,
        ),
      ),
    );
  }

  group('routeTransitionDuration', () {
    testWidgets('iOS 26 取 Ios26Motion.standard（320ms）', (tester) async {
      expect(
        await resolveDuration(tester, style: ThemeStyle.ios26),
        Ios26Motion.standard,
      );
    });

    testWidgets('iOS 26 减动效取 150ms 溶解；Swiss 直接归零', (tester) async {
      expect(
        await resolveDuration(
          tester,
          style: ThemeStyle.ios26,
          reducedMotion: true,
        ),
        Ios26Motion.dissolve,
      );
      expect(
        await resolveDuration(tester, style: ThemeStyle.swiss),
        Duration.zero,
      );
    });
  });

  group('buildRouteTransition iOS 26', () {
    testWidgets('新页自带不透明底衬，从右侧整屏滑入', (tester) async {
      await tester.pumpWidget(
        themed(
          Builder(
            builder: (context) => buildRouteTransition(
              context,
              const AlwaysStoppedAnimation<double>(0.5),
              const AlwaysStoppedAnimation<double>(0.0),
              const Text('新页'),
            ),
          ),
        ),
      );
      expect(find.byType(KitPageBackdrop), findsOneWidget);
      final slide = tester.widget<FractionalTranslation>(
        find.byType(FractionalTranslation),
      );
      expect(
        slide.translation.dx,
        closeTo(1 - Ios26Motion.smooth.transform(0.5), 1e-6),
      );
    });

    testWidgets('被覆盖的旧页按 28% 视差后退', (tester) async {
      await tester.pumpWidget(
        themed(
          Builder(
            builder: (context) => buildRouteTransition(
              context,
              const AlwaysStoppedAnimation<double>(1),
              const AlwaysStoppedAnimation<double>(0.5),
              const Text('旧页'),
            ),
          ),
        ),
      );
      final slide = tester.widget<FractionalTranslation>(
        find.byType(FractionalTranslation),
      );
      expect(
        slide.translation.dx,
        closeTo(-0.28 * Ios26Motion.smooth.transform(0.5), 1e-6),
      );
    });

    testWidgets('减动效：无位移，旧页透明度随覆盖归零', (tester) async {
      await tester.pumpWidget(
        themed(
          Builder(
            builder: (context) => buildRouteTransition(
              context,
              const AlwaysStoppedAnimation<double>(1),
              const AlwaysStoppedAnimation<double>(0.5),
              const Text('旧页'),
            ),
          ),
          reducedMotion: true,
        ),
      );
      expect(find.byType(FractionalTranslation), findsNothing);
      final opacity = tester.widget<Opacity>(
        find.ancestor(
          of: find.text('旧页'),
          matching: find.byType(Opacity),
        ),
      );
      expect(
        opacity.opacity,
        closeTo(1 - Ios26Motion.smooth.transform(0.5), 1e-6),
      );
    });
  });

  group('完整 app 导航（iOS 26）', () {
    testWidgets('推进设置页：新页不透明盖住旧页；返回后旧页离场', (tester) async {
      await pumpDemoApp(
        tester,
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        initialLocation: '/showcase',
      );
      expect(find.text('我的账本'), findsOneWidget);

      await tester.tap(find.byTooltip('设置'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // 转场途中新页已包不透明底衬；旧页仍在左侧视差后退。
      expect(
        find.ancestor(
          of: find.text('设置'),
          matching: find.byType(KitPageBackdrop),
        ),
        findsWidgets,
      );
      await tester.pumpAndSettle();
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('我的账本'), findsNothing);

      await tester.tap(find.byTooltip('返回'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('我的账本'), findsOneWidget);
      expect(find.text('设置'), findsNothing);
    });

    testWidgets('MaterialPageRoute 路径（目录→模板）同样带底衬且旧页离场', (tester) async {
      await pumpDemoApp(
        tester,
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        initialLocation: '/catalog',
      );
      await tester.tap(find.text('页面模板'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        find.ancestor(
          of: find.text('模板屏'),
          matching: find.byType(KitPageBackdrop),
        ),
        findsWidgets,
      );
      await tester.pumpAndSettle();
      expect(find.text('模板屏'), findsOneWidget);
      expect(find.text('组件与模板'), findsNothing);
    });
  });
}
