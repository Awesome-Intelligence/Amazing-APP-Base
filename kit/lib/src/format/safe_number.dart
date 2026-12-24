/// 安全数值转换 —— 脏数据不把 UI / 存储打崩。
///
/// 来源参考 iOS 版的 `SafeNumber.swift`：Markdown 文件对用户可见、能被手改，
/// 归档 JSON 也能从外部导入，`"nan"` / `"Infinity"` / `"1e308"` 都会被解析成
/// 非有限 double，一旦流到百分比或 epoch 毫秒就会崩（或写出越界日期）。
///
/// 所有外部数值进模型前先过这里，展示层一律走 [safePercentInt] 这类安全入口。
class SafeNumber {
  /// epoch 毫秒的合法上限：公历 9999-12-31。
  static const int maxEpochMillis = 253402300799999;

  /// epoch 毫秒的合法下限：公历 1-01-01。
  static const int minEpochMillis = -62167219200000;

  /// 2^53：JS 侧 double 能精确表示的最大整数边界。
  static const double _safeIntLimit = 9007199254740992.0;

  /// 夹到 0...1；NaN / 正负无穷一律回落 0。
  static double unitClamped(double value) => clamped(value, 0, 1);

  /// 夹到 [min, max]；NaN / 正负无穷回落到 [fallback]（默认 [min]）。
  static double clamped(
    double value,
    double min,
    double max, {
    double? fallback,
  }) {
    if (value.isNaN || value.isInfinite) return fallback ?? min;
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  /// 百分比整数（0...100）；NaN / 正负无穷回落 0，越界先夹再四舍五入。
  static int safePercentInt(double value) =>
      (unitClamped(value) * 100).round();

  /// 从任意 double 安全取整；NaN / 正负无穷回落 0，越界夹到 ±2^53。
  ///
  /// 不直接用 double.maxFinite 当上界：Web 编译目标下 int 是 53 位双精度，
  /// 超过 2^53 的数转 int 会丢精度或直接溢出。
  static int safeIntFrom(double value) {
    if (value.isNaN || value.isInfinite) return 0;
    return clamped(value, -_safeIntLimit, _safeIntLimit).toInt();
  }

  /// [DateTime] 转 epoch 毫秒；越界 / 非有限时夹到合法区间，不抛。
  static int epochMillis(DateTime date) {
    final millis = date.millisecondsSinceEpoch;
    if (millis.isNaN || millis.isInfinite) return 0;
    if (millis > maxEpochMillis) return maxEpochMillis;
    if (millis < minEpochMillis) return minEpochMillis;
    return millis;
  }

  /// epoch 毫秒转 [DateTime]；null / 越界 / 非法值返回 null。
  static DateTime? dateFromEpochMillis(int? millis) {
    if (millis == null) return null;
    if (millis < minEpochMillis || millis > maxEpochMillis) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
}
