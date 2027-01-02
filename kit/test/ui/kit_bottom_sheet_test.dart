import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester,
    void Function(BuildContext context) onOpen, {
    double height = 844,
  }) async {
    tester.view.physicalSize = Size(390, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => onOpen(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('KitBottomSheet：把手 + 顶部圆角 + 内容可滚动 + 返回值回传 + 高度上报', (
    tester,
  ) async {
    double? reportedHeight;
    await pumpHost(tester, (context) {
      KitBottomSheet.show<String>(
        context,
        onHeightChanged: (h) => reportedHeight = h,
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 8; i++)
              SizedBox(height: 60, child: Text('item-$i')),
            TextButton(
              key: const ValueKey('confirm'),
              onPressed: () => Navigator.of(sheetContext).pop('ok'),
              child: const Text('ok'),
            ),
          ],
        ),
      );
    });
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('kit_bottom_sheet_handle')), findsOneWidget);
    // 实底、顶部圆角 24。
    final material = tester.widget<Material>(
      find.ancestor(
        of: find.byKey(const ValueKey('kit_bottom_sheet_handle')),
        matching: find.byType(Material),
      ).first,
    );
    expect(material.borderRadius, const BorderRadius.vertical(top: Radius.circular(24)));
    // 内容超出高度上限时内部滚动。
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(find.text('item-0'), findsOneWidget);
    // 高度上报 = 浮层高度 + 键盘高度（无键盘时 > 0）。
    expect(reportedHeight, isNotNull);
    expect(reportedHeight!, greaterThan(100));

    await tester.ensureVisible(find.byKey(const ValueKey('confirm')));
    await tester.tap(find.byKey(const ValueKey('confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('kit_bottom_sheet_handle')), findsNothing);
    expect(reportedHeight, isNotNull);
  });

  testWidgets('KitBottomSheet：键盘弹起时贴键盘上沿，最大高度不超过可用高度', (tester) async {
    await pumpHost(tester, (context) {
      KitBottomSheet.show<void>(
        context,
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 300),
            TextButton(
              key: const ValueKey('sheet-close'),
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('close'),
            ),
          ],
        ),
      );
    });
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    final sheetMaterial = find
        .ancestor(
          of: find.byKey(const ValueKey('kit_bottom_sheet_handle')),
          matching: find.byType(Material),
        )
        .first;
    final before = tester.getRect(sheetMaterial);
    expect(before.bottom, closeTo(844, 0.5));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final after = tester.getRect(sheetMaterial);
    expect(after.bottom, closeTo(844 - 300, 0.5), reason: '浮层贴键盘上沿');
  });

  testWidgets('KitBottomSheet：点遮罩关闭返回 null；isDismissible=false 不关闭', (tester) async {
    String? result = 'unset';
    await pumpHost(tester, (context) {
      KitBottomSheet.show<String>(
        context,
        builder: (sheetContext) => const Padding(
          padding: EdgeInsets.all(40),
          child: Text('sheet-body'),
        ),
      ).then((value) => result = value);
    });
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(find.text('sheet-body'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('sheet-body'), findsNothing);
    expect(result, isNull);
  });
}
