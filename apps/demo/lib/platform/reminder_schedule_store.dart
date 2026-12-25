import 'dart:convert';

import 'package:kit/kit.dart' show ReminderSchedule, StorageBackend;

/// 提醒计划的落盘格式版本。版本对不上就整份丢弃，回默认计划。
const int reminderScheduleFormatVersion = 1;

/// `ReminderSchedule` ↔ 单文件 JSON。
///
/// 坏 JSON / 版本不符都回默认计划（不抛异常）—— 提醒计划丢一次最多是
/// 用户重新设一遍时间，不能让 app 启动崩。
class ReminderScheduleStore {
  const ReminderScheduleStore(this._backend, {this.idPrefix = 'kit.reminder.'});

  final StorageBackend _backend;
  final String idPrefix;

  Future<ReminderSchedule> load() async {
    final empty = ReminderSchedule(idPrefix: idPrefix);
    String? raw;
    try {
      raw = await _backend.read();
    } catch (_) {
      return empty;
    }
    if (raw == null || raw.trim().isEmpty) return empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return empty;
      if (decoded['version'] != reminderScheduleFormatVersion) return empty;
      return ReminderSchedule.fromMap(
        Map<String, Object?>.from(decoded),
        idPrefix: idPrefix,
      );
    } catch (_) {
      return empty;
    }
  }

  Future<void> save(ReminderSchedule schedule) async {
    final payload = {
      'version': reminderScheduleFormatVersion,
      ...schedule.toMap(),
    };
    try {
      await _backend.write(jsonEncode(payload));
    } catch (_) {
      // 写盘失败不拦用户继续用；下次改计划再试。
    }
  }
}
