import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 字体轴 + 图标轴 + 质感组件的行为验证。
///
/// 三者都是「按主题风格分发」的，断言写死期望值 —— 哪天有人把字体栈或图标变体
/// 改了，这里立刻红，而不是等切主题时才发现「怎么还是老样子」。
void main() {
  /// 在指定风格下读一次 context 里的取值。
  Future<T> readIn<T>(
    WidgetTester tester,
    ThemeStyle style,
    T Function(BuildContext context) read,
  ) async {
    late T result;
    await tester.pumpWidget(
      AppTheme(
        style: style,
        darkTheme: false,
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

  group('字体轴', () {
    test('各套预设字体栈符合预期', () {
      expect(
        tokensFor(ThemeStyle.swiss, false).textTheme.bodyMedium?.fontFamily,
        kGroteskFamily,
      );
      expect(
        tokensFor(ThemeStyle.eInk, false).textTheme.bodyMedium?.fontFamily,
        kSerifFamily,
      );
    });

    test('fallback 列表跟着字体族走', () {
      expect(
        tokensFor(ThemeStyle.swiss, false).textTheme.bodyMedium?.fontFamilyFallback,
        kGroteskFallback,
      );
      expect(
        tokensFor(ThemeStyle.eInk, false).textTheme.bodyMedium?.fontFamilyFallback,
        kSerifFallback,
      );
    });

    test('品牌 tokens 不传排版时不受字体栈影响', () {
      final tokens = themeTokens(
        colorScheme: const ColorScheme.light(),
        isDark: false,
      );
      expect(tokens.textTheme.bodyMedium?.fontFamily, isNull);
    });
  });

  group('图标轴', () {
    testWidgets('按风格挑变体', (tester) async {
      expect(
        await readIn(tester, ThemeStyle.swiss, (c) => themedIcon(c, Icons.check)),
        Icons.check_sharp,
      );
      expect(
        await readIn(tester, ThemeStyle.eInk, (c) => themedIcon(c, Icons.check)),
        Icons.check_outlined,
      );
    });

    testWidgets('表里没有的图标原样返回', (tester) async {
      expect(
        await readIn(tester, ThemeStyle.swiss, (c) => themedIcon(c, Icons.settings_outlined)),
        Icons.settings_outlined,
      );
    });
  });

  group('质感组件', () {
    testWidgets('毛玻璃背景铺一层模糊', (tester) async {
      await tester.pumpWidget(
        AppTheme(
          style: ThemeStyle.swiss,
          darkTheme: false,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: VibrancyBackdrop(child: SizedBox.shrink()),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('电子纸底纹画一层网点', (tester) async {
      await tester.pumpWidget(
        AppTheme(
          style: ThemeStyle.eInk,
          darkTheme: false,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: PaperTexture(child: SizedBox.shrink()),
          ),
        ),
      );
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}
