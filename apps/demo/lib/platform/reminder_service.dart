import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:kit/kit.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../deep_link_routes.dart';

/// 每日提醒的系统调度（**app 层** —— 平台能力归 app，见 `rules/KIT-NOTES.md` 〇.k）。
///
/// 计划本身（时间点、去重、撤销、ID）在 kit 的 [ReminderSchedule] 里，
/// 这里只负责把它翻译成系统的每日重复通知：
/// - `zonedSchedule` + `DateTimeComponents.time` 等价 iOS 的
///   `UNCalendarNotificationTrigger(repeats: true)`；
/// - 重排前先按 ID 区间取消自己之前排的，删掉时间点不留残留；
/// - Web 上不支持系统定时，异常被兜住，不影响 App 其余功能。
class ReminderService {
  ReminderService({
    required this.schedule,
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// 通知 ID 区间：1000 + 当天分钟数（0..1439），与时间点一一对应。
  static const int idBase = 1000;

  final ReminderSchedule schedule;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  /// 按当前 [schedule] 重建系统通知。
  Future<void> reschedule() async {
    try {
      await _ensureInitialized();
      final pending = await _plugin.pendingNotificationRequests();
      final stale = pending
          .where((r) => r.id >= idBase && r.id < idBase + 24 * 60)
          .map((r) => r.id)
          .toList();
      for (final id in stale) {
        await _plugin.cancel(id: id);
      }
      if (!schedule.enabled) return;

      final now = DateTime.now();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          '每日提醒',
          channelDescription: '每天定时提醒查看待办',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      );
      for (final minutes in schedule.minutesOfDay) {
        var at = DateTime(
          now.year,
          now.month,
          now.day,
          minutes ~/ 60,
          minutes % 60,
        );
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
        await _plugin.zonedSchedule(
          id: idBase + minutes,
          title: '待办助手',
          body: '记得看看今天的待办',
          payload: demoDeepLinkPayloadFor(demoHomeRoute),
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: details,
          matchDateTimeComponents: DateTimeComponents.time,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      }
    } catch (e) {
      KitLog.app.warning('每日提醒重排失败：${KitLog.redact(e.toString())}');
    }
  }
}
