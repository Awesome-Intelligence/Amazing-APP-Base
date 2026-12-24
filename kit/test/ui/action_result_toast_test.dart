import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() {
    ActionToastCenter.shared.reset();
  });

  testWidgets('写操作结果弹提示，文案与工具返回给模型的是同一句', (tester) async {
    final registry = UndoRegistry();
    var undone = 0;
    final result = registry.record('已删除「买牛奶」', () async {
      undone++;
      return '已恢复「买牛奶」';
    });

    await tester.pumpWidget(
      KitApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showUndoableResult(context, result, registry),
                child: const Text('删除'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('删除'));
    await tester.pump();
    expect(find.text('已删除「买牛奶」'), findsOneWidget);
    expect(find.text('撤销'), findsOneWidget);

    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(undone, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('已恢复「买牛奶」'), findsOneWidget);
    // 等提示条自己消失，别把定时器留给测试框架。
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('没有退路的结果只弹提示，不给「撤销」', (tester) async {
    final registry = UndoRegistry();

    await tester.pumpWidget(
      KitApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showUndoableResult(
                  context,
                  const ActionResult.text('已保存'),
                  registry,
                ),
                child: const Text('保存'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(find.text('已保存'), findsOneWidget);
    expect(find.text('撤销'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
  });
}
