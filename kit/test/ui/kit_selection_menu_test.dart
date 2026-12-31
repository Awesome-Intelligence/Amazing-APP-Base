import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    ThemeStyle style = ThemeStyle.ios26,
  }) async {
    final tokens = tokensFor(style, dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(body: child),
          ),
        ),
      ),
    );
  }

  TextSelectionToolbarAnchors anchorsAt(Offset topLeft, double height) {
    return TextSelectionToolbarAnchors(
      primaryAnchor: topLeft,
      secondaryAnchor: topLeft + Offset(80, height),
    );
  }

  group('KitSelectionMenu', () {
    testWidgets('横排胶囊菜单：三项可见、顺序与文字、44pt 触控高、点击回调', (tester) async {
      var asked = 0;
      var copied = 0;
      await pump(
        tester,
        Center(
          child: KitSelectionMenu(
            anchors: anchorsAt(const Offset(120, 300), 16),
            items: [
              KitSelectionMenuItem(
                key: const ValueKey('m-ask'),
                label: '标注提问',
                onPressed: () => asked++,
              ),
              KitSelectionMenuItem(
                key: const ValueKey('m-hl'),
                label: '高亮',
                onPressed: () {},
              ),
              KitSelectionMenuItem(
                key: const ValueKey('m-copy'),
                label: '复制',
                onPressed: () => copied++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ask = find.byKey(const ValueKey('m-ask'));
      final hl = find.byKey(const ValueKey('m-hl'));
      final copy = find.byKey(const ValueKey('m-copy'));
      expect(ask, findsOneWidget);
      expect(hl, findsOneWidget);
      expect(copy, findsOneWidget);
      // 横排：同一行从左到右，不换行。
      final askRect = tester.getRect(ask);
      final hlRect = tester.getRect(hl);
      final copyRect = tester.getRect(copy);
      expect(hlRect.left, greaterThanOrEqualTo(askRect.right - 0.5));
      expect(copyRect.left, greaterThanOrEqualTo(hlRect.right - 0.5));
      expect((askRect.top - hlRect.top).abs(), lessThan(1));
      // 触控目标 ≥ 44pt 高。
      for (final rect in [askRect, hlRect, copyRect]) {
        expect(rect.height, greaterThanOrEqualTo(44 - 0.5));
        expect(rect.width, greaterThanOrEqualTo(44 - 0.5));
      }
      expect(find.byType(LiquidGlass), findsOneWidget);

      await tester.tap(ask);
      await tester.tap(copy);
      await tester.pump();
      expect(asked, 1);
      expect(copied, 1);
    });

    testWidgets('禁用项不响应点击且标为 disabled', (tester) async {
      var hits = 0;
      await pump(
        tester,
        Center(
          child: KitSelectionMenu(
            anchors: anchorsAt(const Offset(100, 300), 16),
            items: [
              KitSelectionMenuItem(
                key: const ValueKey('m-off'),
                label: '标注提问',
                enabled: false,
                onPressed: () => hits++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('m-off')));
      await tester.pump();
      expect(hits, 0);
      expect(find.text('标注提问'), findsOneWidget);
    });

    testWidgets('锚点贴近底部：菜单在选区上方；贴近顶部：翻到选区下方', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // 底部锚点：选区在屏幕下方 → 菜单底边在锚点上方。
      await pump(
        tester,
        Stack(
          children: [
            KitSelectionMenu(
              key: const ValueKey('menu-low'),
              anchors: anchorsAt(const Offset(100, 780), 16),
              items: [
                KitSelectionMenuItem(label: '复制', onPressed: () {}),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final lowRect = tester.getRect(find.byType(LiquidGlass));
      expect(lowRect.bottom, lessThanOrEqualTo(780));
      expect(lowRect.height, greaterThanOrEqualTo(44 - 0.5));

      // 顶部锚点：选区在屏幕最上方 → 下方放不下上方 → 菜单在锚点下方。
      await pump(
        tester,
        Stack(
          children: [
            KitSelectionMenu(
              key: const ValueKey('menu-high'),
              anchors: anchorsAt(const Offset(100, 6), 16),
              items: [
                KitSelectionMenuItem(label: '复制', onPressed: () {}),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final highRect = tester.getRect(find.byType(LiquidGlass));
      expect(highRect.top, greaterThanOrEqualTo(6));
      expect(highRect.top, lessThan(200));
    });

    testWidgets('空 items 不渲染任何东西；复制文案四语言齐备', (tester) async {
      await pump(
        tester,
        Center(
          child: KitSelectionMenu(
            anchors: anchorsAt(const Offset(100, 300), 16),
            items: const [],
          ),
        ),
      );
      expect(find.byType(LiquidGlass), findsNothing);
      expect(KitStrings.chinese.selectionMenuCopyAction, '复制');
      expect(KitStrings.traditionalChinese.selectionMenuCopyAction, '複製');
      expect(KitStrings.english.selectionMenuCopyAction, 'Copy');
      expect(KitStrings.japanese.selectionMenuCopyAction, 'コピー');
    });
  });
}
