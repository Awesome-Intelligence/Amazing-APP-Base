import 'package:demo/reminder/reminder_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() {
    ActionToastCenter.shared.reset();
  });

  testWidgets('提醒时间点可删除，并能从全局提示里撤销回来', (tester) async {
    final schedule = ReminderSchedule(minutesOfDay: [540]);
    var changed = 0;
    await tester.pumpWidget(
      KitApp(
        home: ReminderPage(
          schedule: schedule,
          onChanged: () => changed++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('还没有设置提醒时间'), findsNothing);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.text('09:00'), findsNothing);
    expect(find.text('已移除 09:00 的提醒'), findsOneWidget);
    expect(changed, 1);

    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(find.text('09:00'), findsOneWidget);
    expect(changed, 2);
    await tester.pump(const Duration(seconds: 6));
  });
}
