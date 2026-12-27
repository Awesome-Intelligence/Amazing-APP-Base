import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26/27 HIG「Motion」回归测试：
/// 锁定 Apple spring(duration:bounce:) 曲线、Liquid Glass 即时按压与光学完整性、
/// 单一悬浮平面形变、以及 Reduced Motion 下承载信息状态变化的无位移 dissolve。
void main() {
  Future<void> pumpTheme(
    WidgetTester tester,
    Widget child, {
    ThemeStyle style = ThemeStyle.ios26,
    bool reducedMotion = false,
    bool reduceBrightness = false,
  }) {
    final tokens = tokensFor(style, false);
    return tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: Builder(
          builder: (context) => KitTheme(
            tokens: tokens,
            reducedMotion: reducedMotion,
            reduceBrightness: reduceBrightness,
            child: KitStringsScope(
              strings: KitStrings.forLanguage(AppLanguage.chinese),
              child: Scaffold(body: child),
            ),
          ),
        ),
      ),
    );
  }

  ({double max, double at}) maxSample(Curve curve) {
    var max = 0.0;
    var at = 0.0;
    for (var i = 0; i <= 200; i++) {
      final v = curve.transform(i / 200);
      if (v > max) {
        max = v;
        at = i / 200;
      }
    }
    return (max: max, at: at);
  }

  group('Apple spring 曲线', () {
    test('端点精确归零归一，弹性小于 Apple 上限 0.4', () {
      for (final curve in <Curve>[
        Ios26Motion.snappy,
        Ios26Motion.morphCurve,
        Ios26Motion.interactive,
      ]) {
        expect(curve.transform(0), 0);
        expect(curve.transform(1), 1);
        final sample = maxSample(curve);
        expect(sample.max, greaterThan(1.0),
            reason: 'spring 允许轻过冲（max=${sample.max} @ t=${sample.at}）');
        expect(sample.max, lessThan(1.1), reason: 'bounce 不得超过 Apple 上限 0.4');
      }
    });

    test('smooth 曲线单调无过冲，可用于透明度与颜色插值', () {
      expect(Ios26Motion.smooth, isA<Cubic>());
      var previous = 0.0;
      for (var i = 0; i <= 100; i++) {
        final v = Ios26Motion.smooth.transform(i / 100);
        expect(v, greaterThanOrEqualTo(previous - 1e-9));
        expect(v, lessThanOrEqualTo(1.0));
        previous = v;
      }
    });

    testWidgets('iOS 26 走 Apple 曲线与节奏，其它主题保持原样', (tester) async {
      late Curve resolvedCurve;
      late Curve springCurve;
      late Duration resolvedDuration;
      await pumpTheme(
        tester,
        Builder(builder: (context) {
          resolvedCurve = motionCurve(context, M3Motion.emphasized);
          springCurve = ios26Spring(context, Curves.easeOutCubic);
          resolvedDuration = ios26MotionDuration(
            context,
            Ios26Motion.press,
            fallback: const Duration(milliseconds: 200),
          );
          return const SizedBox.shrink();
        }),
      );
      expect(resolvedCurve, Ios26Motion.smooth);
      expect(springCurve, Ios26Motion.snappy);
      expect(resolvedDuration, Ios26Motion.press);

      for (final style in [ThemeStyle.swiss, ThemeStyle.eInk]) {
        await pumpTheme(
          tester,
          Builder(builder: (context) {
            resolvedCurve = motionCurve(context, M3Motion.emphasized);
            springCurve = ios26Spring(context, Curves.easeOutCubic);
            resolvedDuration = ios26MotionDuration(
              context,
              Ios26Motion.press,
              fallback: const Duration(milliseconds: 200),
            );
            return const SizedBox.shrink();
          }),
          style: style,
        );
        expect(resolvedCurve, M3Motion.emphasized);
        expect(springCurve, Curves.easeOutCubic);
        expect(resolvedDuration, Duration.zero);
      }
    });
  });

  group('Reduced Motion 无位移溶解', () {
    testWidgets('仅 iOS 26 减动效开启 dissolve，其它主题硬切', (tester) async {
      for (final style in ThemeStyle.values) {
        await pumpTheme(
          tester,
          Builder(builder: (context) {
            expect(
              ios26ReducedDissolveDuration(context),
              style == ThemeStyle.ios26 ? Ios26Motion.dissolve : Duration.zero,
            );
            return const SizedBox.shrink();
          }),
          style: style,
          reducedMotion: true,
        );
      }
    });

    testWidgets('AnimatedContentSwitch 减动效下只淡入淡出，不缩放', (tester) async {
      var showA = true;
      StateSetter? update;
      await pumpTheme(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return AnimatedContentSwitch<bool>(
              target: showA,
              builder: (_, target) => Center(
                child: Text(target ? 'A' : 'B'),
              ),
            );
          },
        ),
        reducedMotion: true,
      );
      update!(() => showA = false);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(AnimatedContentSwitch<bool>),
          matching: find.byType(FadeTransition),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AnimatedContentSwitch<bool>),
          matching: find.byType(ScaleTransition),
        ),
        findsNothing,
      );
      await tester.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);
      expect(find.text('A'), findsNothing);

      // Swiss 硬切风格：连淡入淡出也没有。
      await pumpTheme(
        tester,
        AnimatedContentSwitch<bool>(
          target: true,
          builder: (_, target) => Center(child: Text(target ? 'A' : 'B')),
        ),
        style: ThemeStyle.swiss,
      );
      await pumpTheme(
        tester,
        AnimatedContentSwitch<bool>(
          target: false,
          builder: (_, target) => Center(child: Text(target ? 'A' : 'B')),
        ),
        style: ThemeStyle.swiss,
      );
      expect(find.byType(FadeTransition), findsNothing);
    });

    testWidgets('CollapsibleSection 减动效下高度直达、只留溶解', (tester) async {
      var visible = false;
      StateSetter? update;
      await pumpTheme(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return CollapsibleSection(
              isVisible: visible,
              child: const SizedBox(height: 40, child: Text('详情')),
            );
          },
        ),
        reducedMotion: true,
      );
      expect(find.text('详情'), findsNothing);
      update!(() => visible = true);
      await tester.pump();
      final size = tester.widget<SizeTransition>(find.byType(SizeTransition));
      expect(size.sizeFactor.value, 1.0, reason: '减动效下无高度位移');
      expect(find.byType(FadeTransition), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('详情'), findsOneWidget);
    });
  });

  group('Liquid Glass 与形变', () {
    testWidgets('iOS 26 按压用 interactive 弹簧且不改变整体透明度', (tester) async {
      await pumpTheme(
        tester,
        Center(
          child: LiquidGlass(
            onTap: () {},
            borderRadius: KitShapes.pill,
            child: const SizedBox(width: 80, height: 44),
          ),
        ),
      );
      final detector = tester.widget<GestureDetector>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(GestureDetector),
        ),
      );
      detector.onTapDown!(TapDownDetails());
      await tester.pump();
      final scale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(scale.duration, Ios26Motion.press);
      expect(scale.curve, Ios26Motion.interactive);
      expect(scale.scale, 0.97);
      final opacity = tester.widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 1.0, reason: '玻璃显隐靠折射而非整体 alpha');
    });

    testWidgets('标签栏选中泡跨标签形变走 morph 弹簧且可中断', (tester) async {
      var selected = 0;
      await pumpTheme(
        tester,
        StatefulBuilder(
          builder: (context, setState) => AppBottomNavigation(
            items: const [
              BottomNavItem(label: '首页', icon: Icons.home_outlined),
              BottomNavItem(label: '组件', icon: Icons.widgets_outlined),
            ],
            selectedIndex: selected,
            onItemSelected: (i) => setState(() => selected = i),
          ),
        ),
      );
      final pos = tester.widget<AnimatedPositioned>(
        find.byType(AnimatedPositioned),
      );
      expect(pos.duration, Ios26Motion.morph);
      expect(pos.curve, Ios26Motion.morphCurve);
      await tester.tap(find.text('组件'));
      await tester.pump();
      // 中途再次点击：动画可被新目标中断，不必等待结束。
      await tester.tap(find.text('首页'));
      await tester.pumpAndSettle();
      expect(selected, 0);
    });

    testWidgets('开关旋钮纯位移用 snappy 弹簧，轨道颜色用 smooth', (tester) async {
      await pumpTheme(
        tester,
        Center(
          child: ToggleRow(
            title: '开关',
            isChecked: true,
            onCheckedChange: (_) {},
          ),
        ),
      );
      final track = tester.widget<AnimatedContainer>(
        find.ancestor(
          of: find.byType(AnimatedAlign),
          matching: find.byType(AnimatedContainer),
        ).first,
      );
      expect(track.curve, Ios26Motion.smooth);
      final thumb = tester.widget<AnimatedAlign>(find.byType(AnimatedAlign));
      expect(thumb.curve, Ios26Motion.snappy);
      expect(thumb.duration, Ios26Motion.standard);
    });

    testWidgets('Toast 退场期间 IgnorePointer 不拦截点击', (tester) async {
      ActionToastCenter.shared.dismiss();
      await pumpTheme(tester, const SizedBox.expand());
      await tester.pumpAndSettle();
      showActionToast(
        tester.element(find.byType(SizedBox)),
        message: '已保存',
        duration: const Duration(seconds: 30),
      );
      await tester.pump();
      final pointerFinder = find.ancestor(
        of: find.byType(AnimatedSlide),
        matching: find.byType(IgnorePointer),
      );
      expect(pointerFinder, findsOneWidget);
      expect(
        tester.widget<IgnorePointer>(pointerFinder).ignoring,
        isFalse,
        reason: '展示期间提示条可交互',
      );
      ActionToastCenter.shared.dismiss();
      await tester.pump();
      expect(
        tester.widget<IgnorePointer>(pointerFinder).ignoring,
        isTrue,
        reason: '退场期间点击应穿透底层界面',
      );
      // 等退场入口移除，避免遗留 pending timer。
      await tester.pump(Ios26Motion.quick + const Duration(milliseconds: 60));
    });

    testWidgets('骨架屏 iOS 26 脉动幅度收敛，减动效下静止全亮', (tester) async {
      await pumpTheme(
        tester,
        const Center(child: SkeletonTextLine(width: 120)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final fade = tester.widget<FadeTransition>(find.byType(FadeTransition));
      expect(fade.opacity.value, greaterThanOrEqualTo(0.7),
          reason: 'iOS 26 幅度收敛到 1.0 ↔ 0.72');

      await pumpTheme(
        tester,
        const Center(child: SkeletonTextLine(width: 120)),
        reducedMotion: true,
      );
      await tester.pump(const Duration(milliseconds: 600));
      final quiet = tester.widget<FadeTransition>(find.byType(FadeTransition));
      expect(quiet.opacity.value, 1.0);
    });
  });
}
