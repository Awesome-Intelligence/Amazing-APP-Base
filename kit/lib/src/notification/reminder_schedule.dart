/// 每日提醒计划（纯 Dart，只管「哪几个时间点」，不碰平台通知 API）。
///
/// 行为对齐 iOS 版 `ReminderScheduler.swift`：
/// - 多个每天重复的提醒时间点，按分钟升序、去重；
/// - 每个时间点对应稳定的通知 ID（`[idPrefix]HH:mm`），重排时先按前缀清旧、再排新；
/// - 删除时间可 [restoreTime] 撤销；
/// - 可序列化到 `Map<String, Object?>` 落盘。
///
/// 真正的系统通知调度（UNCalendarNotificationTrigger / flutter_local_notifications）
/// 归 app 层，见 `rules/KIT-NOTES.md` 〇.k。
class ReminderSchedule {
  ReminderSchedule({
    this.enabled = true,
    Iterable<int>? minutesOfDay,
    this.idPrefix = 'kit.reminder.',
  }) : _minutes = _normalize(minutesOfDay ?? const []);

  /// 总开关。
  bool enabled;

  /// 通知 ID 前缀（重排时用来识别「自己排的」，不误删别人的通知）。
  final String idPrefix;

  final List<int> _minutes;

  /// 每天提醒的时间点（当天分钟数 0..1439，升序）。
  List<int> get minutesOfDay => List.unmodifiable(_minutes);

  /// 这些时间点对应的通知 ID（与 [minutesOfDay] 同序）。
  List<String> get notificationIds => _minutes
      .map((m) => '$idPrefix${_pad(m ~/ 60)}:${_pad(m % 60)}')
      .toList();

  /// 增加一个时间点；越界或重复返回 false。
  bool addTime(int hour, int minute) {
    final m = _minutesOf(hour, minute);
    if (m == null || _minutes.contains(m)) return false;
    _minutes.add(m);
    _minutes.sort();
    return true;
  }

  /// 删除一个时间点；不存在返回 false。
  bool removeTime(int hour, int minute) {
    final m = _minutesOf(hour, minute);
    if (m == null) return false;
    return _minutes.remove(m);
  }

  /// 撤销删除：加回原来的时间点（重复会被忽略）。
  bool restoreTime(int hour, int minute) => addTime(hour, minute);

  /// 序列化（供 app 落盘）。
  Map<String, Object?> toMap() => {
        'enabled': enabled,
        'minutes': _minutes,
      };

  /// 反序列化；脏数据忽略非法值、去重排序。
  factory ReminderSchedule.fromMap(
    Map<String, Object?> map, {
    String idPrefix = 'kit.reminder.',
  }) {
    final raw = map['minutes'];
    final minutes = raw is List
        ? raw
            .whereType<num>()
            .map((e) => e.toInt())
            .where((m) => m >= 0 && m < 24 * 60)
        : const <int>[];
    return ReminderSchedule(
      enabled: map['enabled'] != false,
      minutesOfDay: minutes,
      idPrefix: idPrefix,
    );
  }

  static int? _minutesOf(int hour, int minute) {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  static List<int> _normalize(Iterable<int> minutes) {
    final set = <int>{
      for (final m in minutes)
        if (m >= 0 && m < 24 * 60) m,
    };
    final list = set.toList()..sort();
    return list;
  }

  static String _pad(int n) => n.toString().padLeft(2, '0');
}
