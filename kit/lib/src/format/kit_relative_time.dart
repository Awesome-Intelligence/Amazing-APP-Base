import '../settings/app_language.dart';
import 'kit_date_format.dart';
import 'kit_plural.dart';

/// 相对时间格式化（纯 Dart，不依赖 intl / Flutter）。
///
/// 口径与 UI 层 `formatRelativeTime` 对齐：
/// - 不到 1 分钟：刚刚；
/// - 不到 1 小时：N 分钟前；
/// - 不到 1 天：N 小时前；
/// - 不到 [maxDays] 天：N 天前；
/// - 更早：回落 [KitDateFormat.shortDate]（`10月14日` / `Oct 14, 2026`）。
///
/// 未来时间镜像成「N 分钟后 / in N minutes / N分後」。英文按 [KitPluralRules]
/// 选单复数（1 minute ago / 2 minutes ago）；中日文无屈折。
/// [AppLanguage.system] 落简中。
class KitRelativeTime {
  const KitRelativeTime._();

  static const int _minute = 60 * 1000;
  static const int _hour = 60 * _minute;
  static const int _day = 24 * _hour;

  static String format(
    DateTime time, {
    required AppLanguage language,
    DateTime? now,
    int maxDays = 7,
  }) {
    final current = now ?? DateTime.now();
    final diff = current.difference(time).inMilliseconds;
    final resolved = language == AppLanguage.system
        ? AppLanguage.chinese
        : language;

    if (diff.abs() < _minute) return _justNow(resolved);

    final future = diff < 0;
    final magnitude = diff.abs();
    if (magnitude < _hour) {
      final n = magnitude ~/ _minute;
      return future ? _futureMinutes(n, resolved) : _pastMinutes(n, resolved);
    }
    if (magnitude < _day) {
      final n = magnitude ~/ _hour;
      return future ? _futureHours(n, resolved) : _pastHours(n, resolved);
    }
    if (magnitude < maxDays * _day) {
      final n = magnitude ~/ _day;
      return future ? _futureDays(n, resolved) : _pastDays(n, resolved);
    }
    return KitDateFormat.shortDate(time, resolved);
  }

  static String _justNow(AppLanguage l) => switch (l) {
    AppLanguage.english => 'just now',
    AppLanguage.japanese => 'たった今',
    AppLanguage.traditionalChinese => '剛剛',
    AppLanguage.chinese || AppLanguage.system => '刚刚',
  };

  static String _enUnit(int n, String one, String other) =>
      KitPluralRules.select(n, AppLanguage.english, one: one, other: other);

  static String _pastMinutes(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => '${_enUnit(n, '1 minute', '$n minutes')} ago',
    AppLanguage.japanese => '$n分前',
    AppLanguage.traditionalChinese => '$n 分鐘前',
    AppLanguage.chinese || AppLanguage.system => '$n 分钟前',
  };

  static String _pastHours(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => '${_enUnit(n, '1 hour', '$n hours')} ago',
    AppLanguage.japanese => '$n時間前',
    AppLanguage.traditionalChinese => '$n 小時前',
    AppLanguage.chinese || AppLanguage.system => '$n 小时前',
  };

  static String _pastDays(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => '${_enUnit(n, '1 day', '$n days')} ago',
    AppLanguage.japanese => '$n日前',
    AppLanguage.traditionalChinese => '$n 天前',
    AppLanguage.chinese || AppLanguage.system => '$n 天前',
  };

  static String _futureMinutes(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => 'in ${_enUnit(n, '1 minute', '$n minutes')}',
    AppLanguage.japanese => '$n分後',
    AppLanguage.traditionalChinese => '$n 分鐘後',
    AppLanguage.chinese || AppLanguage.system => '$n 分钟后',
  };

  static String _futureHours(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => 'in ${_enUnit(n, '1 hour', '$n hours')}',
    AppLanguage.japanese => '$n時間後',
    AppLanguage.traditionalChinese => '$n 小時後',
    AppLanguage.chinese || AppLanguage.system => '$n 小时后',
  };

  static String _futureDays(int n, AppLanguage l) => switch (l) {
    AppLanguage.english => 'in ${_enUnit(n, '1 day', '$n days')}',
    AppLanguage.japanese => '$n日後',
    AppLanguage.traditionalChinese => '$n 天後',
    AppLanguage.chinese || AppLanguage.system => '$n 天后',
  };
}
