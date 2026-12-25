import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 间距轴 + 动效轴的行为验证。
///
/// 这两轴都是「按主题风格分发」的，断言写死期望值 —— 哪天有人把密度或
/// 动画策略改了，这里立刻红，而不是等切主题时才发现节奏没变。
void main() {
  /// 在指定风格下读一次 context 里的取值。
  Future<T> readIn<T>(
    WidgetTester tester,
    ThemeStyle style,
    T Function(BuildContext context) read, {
    bool reducedMotion = false,
  }) async {
    late T result;
    await tester.pumpWidget(
      AppTheme(
        style: style,
        darkTheme: false,
        reducedMotion: reducedMotion,
        child: Builder(
          builder: (context) {
            result = read(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return result;
  }

  group('间距轴', () {
    test('三套预设各带自己的密度', () {
      expect(tokensFor(ThemeStyle.swiss, false).spacing.density, 0.75);
      expect(tokensFor(ThemeStyle.eInk, false).spacing.density, 1.25);
      expect(tokensFor(ThemeStyle.ios26, false).spacing.density, 1);
    });

    test('品牌 tokens 不传间距时走 M3 默认', () {
      final tokens = themeTokens(
        colorScheme: const ColorScheme.light(),
        isDark: false,
      );
      expect(tokens.spacing.density, 1);
      expect(tokens.spacing.lg, 16);
    });

    testWidgets('themedSpace 按密度换算', (tester) async {
      expect(await readIn(tester, ThemeStyle.ios26, (c) => themedSpace(c, 16)), 16);
      expect(await readIn(tester, ThemeStyle.swiss, (c) => themedSpace(c, 16)), 12);
      expect(await readIn(tester, ThemeStyle.eInk, (c) => themedSpace(c, 16)), 20);
    });

    testWidgets('themedInsets 换算 EdgeInsets 与 EdgeInsetsDirectional', (tester) async {
      final swiss = await readIn(
        tester,
        ThemeStyle.swiss,
        (c) => themedInsets(c, const EdgeInsets.fromLTRB(4, 8, 16, 24)),
      );
      expect(swiss, const EdgeInsets.fromLTRB(3, 6, 12, 18));

      final eInk = await readIn(
        tester,
        ThemeStyle.eInk,
        (c) => themedInsets(
          c,
          const EdgeInsetsDirectional.fromSTEB(8, 16, 8, 16),
        ),
      );
      expect(eInk, const EdgeInsetsDirectional.fromSTEB(10, 20, 10, 20));
    });

    testWidgets('密度为 1 时原样返回同一个对象', (tester) async {
      const source = EdgeInsets.all(16);
      final result = await readIn(
        tester,
        ThemeStyle.ios26,
        (c) => themedInsets(c, source),
      );
      expect(identical(result, source), isTrue);
    });
  });

  group('动效轴', () {
    testWidgets('Swiss / E-Ink 禁动画，其余放行', (tester) async {
      for (final style in ThemeStyle.values) {
        final disabled = await readIn(tester, style, motionDisabled);
        expect(
          disabled,
          style == ThemeStyle.swiss || style == ThemeStyle.eInk,
          reason: '$style 的禁动画判定',
        );
      }
    });

    testWidgets('减动效开关在所有风格下都禁动画', (tester) async {
      for (final style in ThemeStyle.values) {
        final disabled = await readIn(
          tester,
          style,
          motionDisabled,
          reducedMotion: true,
        );
        expect(disabled, isTrue, reason: '$style 下减动效应禁动画');
      }
    });

    testWidgets('iOS 26 允许位移 / 缩放类动画，Swiss / E-Ink 禁动画', (tester) async {
      for (final style in ThemeStyle.values) {
        final allows = await readIn(tester, style, motionAllowsTransform);
        final expected = style == ThemeStyle.ios26;
        expect(allows, expected, reason: '$style 的位移许可');
      }
    });

    testWidgets('motionDuration：禁动画时归零，否则原样', (tester) async {
      const d = Duration(milliseconds: 300);
      expect(await readIn(tester, ThemeStyle.ios26, (c) => motionDuration(c, d)), d);
      expect(
        await readIn(tester, ThemeStyle.swiss, (c) => motionDuration(c, d)),
        Duration.zero,
      );
      expect(
        await readIn(tester, ThemeStyle.eInk, (c) => motionDuration(c, d)),
        Duration.zero,
      );
    });
  });
}
