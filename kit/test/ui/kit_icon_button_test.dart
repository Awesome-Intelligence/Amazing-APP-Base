import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {bool dark = false}) async {
    final tokens = tokensFor(ThemeStyle.ios26, dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      ),
    );
  }


  Semantics labeledSemantics(WidgetTester tester, String label) {
    final all = tester.widgetList<Semantics>(
      find.descendant(
        of: find.byKey(const ValueKey('btn')),
        matching: find.byType(Semantics),
      ),
    );
    return all.firstWhere((s) => s.properties.label == label);
  }

  testWidgets('KitIconButton：点击回调、tooltip 与无障碍标签、热区 ≥ 44pt', (tester) async {
    var taps = 0;
    await pump(
      tester,
      KitIconButton(
        key: const ValueKey('btn'),
        icon: Icons.settings_outlined,
        tooltip: '设置',
        onPressed: () => taps++,
      ),
    );
    expect(find.byTooltip('设置'), findsOneWidget);
    final semantics = labeledSemantics(tester, '设置');
    expect(semantics.properties.button, isTrue);
    expect(semantics.properties.enabled, isTrue);

    final size = tester.getSize(find.byType(IconButton));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(find.byKey(const ValueKey('btn')));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('KitIconButton：禁用态压暗 + 不触发回调 + 读屏 enabled=false', (tester) async {
    var taps = 0;
    await pump(
      tester,
      KitIconButton(
        key: const ValueKey('btn'),
        icon: Icons.attach_file,
        tooltip: '导入文件',
        onPressed: null,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('btn')));
    await tester.pump();
    expect(taps, 0);
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('btn')),
        matching: find.byType(Icon),
      ),
    );
    final tokens = tokensFor(ThemeStyle.ios26, false);
    // 禁用态不沿用启用态 onSurface，走主题压暗色。
    expect(icon.color, isNot(tokens.colorScheme.onSurface));
    final semantics = labeledSemantics(tester, '导入文件');
    expect(semantics.properties.enabled, isFalse);
  });

  testWidgets('KitIconButton：只用主题 token（深浅色随主题变化，自定义颜色可覆盖）', (
    tester,
  ) async {
    await pump(
      tester,
      KitIconButton(
        icon: Icons.arrow_back,
        tooltip: '返回',
        onPressed: () {},
      ),
      dark: true,
    );
    final darkTokens = tokensFor(ThemeStyle.ios26, true);
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.color, darkTokens.colorScheme.onSurface);

    await pump(
      tester,
      KitIconButton(
        icon: Icons.arrow_back,
        tooltip: '返回',
        color: darkTokens.colorScheme.error,
        onPressed: () {},
      ),
      dark: true,
    );
    expect(tester.widget<Icon>(find.byType(Icon)).color, darkTokens.colorScheme.error);
  });
}
