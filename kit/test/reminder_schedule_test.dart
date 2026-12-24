import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('ReminderSchedule', () {
    test('时间点有序去重，通知 ID 稳定', () {
      final s = ReminderSchedule(idPrefix: 'demo.reminder.');
      expect(s.addTime(21, 0), true);
      expect(s.addTime(9, 30), true);
      expect(s.addTime(9, 30), false);
      expect(s.addTime(24, 0), false);
      expect(s.minutesOfDay, [570, 1260]);
      expect(s.notificationIds, ['demo.reminder.09:30', 'demo.reminder.21:00']);
    });

    test('删除可撤销，重排不影响其他 ID', () {
      final s = ReminderSchedule(minutesOfDay: [540, 1080]);
      expect(s.removeTime(9, 0), true);
      expect(s.minutesOfDay, [1080]);
      expect(s.restoreTime(9, 0), true);
      expect(s.restoreTime(9, 0), false);
      expect(s.minutesOfDay, [540, 1080]);
    });

    test('序列化往返，脏数据被忽略', () {
      final s = ReminderSchedule(
        enabled: false,
        minutesOfDay: [60, 600, 600, -1, 99999],
      );
      final restored = ReminderSchedule.fromMap(s.toMap());
      expect(restored.enabled, false);
      expect(restored.minutesOfDay, [60, 600]);
    });
  });
}
