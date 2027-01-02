import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('KitSwipeDelete：左滑触发 onDelete', (tester) async {
    var deleted = 0;
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(
              body: ListView(
                children: [
                  KitSwipeDelete(
                    dismissKey: const ValueKey('dismiss-item'),
                    backgroundKey: const ValueKey('swipe-bg'),
                    label: '删除',
                    onDelete: () => deleted++,
                    child: const SizedBox(height: 60, child: Text('row')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(
      find.byKey(const ValueKey('dismiss-item')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('KitSwipeDeleteBackground：error 底色 + 图标 + 文案', (tester) async {
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: const Scaffold(
              body: SizedBox(
                height: 60,
                child: KitSwipeDeleteBackground(label: '删除'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('删除'), findsOneWidget);
    expect(find.byType(Icon), findsOneWidget);
    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(KitSwipeDeleteBackground),
        matching: find.byType(Container),
      ),
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, tokens.colorScheme.error);
  });

  testWidgets('KitRemovableChip：标签 + 前置图标 + 删除钮（44pt 热区；禁用态不可点）', (
    tester,
  ) async {
    var deletes = 0;
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(
              body: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KitRemovableChip(
                    key: const ValueKey('chip'),
                    label: '光合作用.txt · 1,200 字',
                    leadingIcon: Icons.description_outlined,
                    deleteTooltip: '移除参考资料',
                    deleteKey: const ValueKey('chip-delete'),
                    onDeleted: () => deletes++,
                  ),
                  const KitRemovableChip(
                    key: ValueKey('chip-disabled'),
                    label: '只读',
                    deleteTooltip: '移除',
                    deleteKey: ValueKey('chip-delete-disabled'),
                    onDeleted: null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('光合作用.txt · 1,200 字'), findsOneWidget);
    expect(find.byTooltip('移除参考资料'), findsOneWidget);
    final deleteSize = tester.getSize(
      find.byKey(const ValueKey('chip-delete')),
    );
    expect(deleteSize.width, greaterThanOrEqualTo(44));
    expect(deleteSize.height, greaterThanOrEqualTo(44));
    await tester.tap(find.byKey(const ValueKey('chip-delete')));
    await tester.pump();
    expect(deletes, 1);

    await tester.tap(find.byKey(const ValueKey('chip-delete-disabled')));
    await tester.pump();
    expect(deletes, 1, reason: '禁用态删除钮不触发');
  });

  testWidgets('KitSwipeDelete：confirmDismiss 返回 false 弹回不删除，true 才触发 onDelete', (
    tester,
  ) async {
    var deleted = 0;
    var allow = false;
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(
              body: ListView(
                children: [
                  KitSwipeDelete(
                    dismissKey: const ValueKey('dismiss-confirm'),
                    label: '删除',
                    confirmDismiss: () async => allow,
                    onDelete: () => deleted++,
                    child: const SizedBox(height: 60, child: Text('row-confirm')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(
      find.byKey(const ValueKey('dismiss-confirm')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(deleted, 0);
    expect(find.text('row-confirm'), findsOneWidget, reason: '取消确认后弹回保留');

    allow = true;
    await tester.drag(
      find.byKey(const ValueKey('dismiss-confirm')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });
}
