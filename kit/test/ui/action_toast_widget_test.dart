import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() {
    ActionToastCenter.shared.reset();
  });

  testWidgets('全局撤销提示能点「撤销」并执行回调', (tester) async {
    var undone = 0;
    await tester.pumpWidget(
      KitApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showUndoableActionToast(
                  context,
                  '已归档「完成马拉松」',
                  onUndo: () => undone++,
                ),
                child: const Text('归档'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('归档'));
    await tester.pump();
    expect(find.text('已归档「完成马拉松」'), findsOneWidget);
    expect(find.text('撤销'), findsOneWidget);

    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(undone, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('已归档「完成马拉松」'), findsNothing);
  });

  testWidgets('提示条浮在对话框之上仍然可见', (tester) async {
    await tester.pumpWidget(
      KitApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(
                      content: Text('确认框'),
                    ),
                  );
                  showActionToast(
                    context,
                    message: '后台已更新',
                    duration: const Duration(milliseconds: 100),
                  );
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pump();
    expect(find.text('确认框'), findsOneWidget);
    expect(find.text('后台已更新'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
  });
}
