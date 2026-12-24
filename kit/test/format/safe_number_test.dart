import 'package:kit/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SafeNumber', () {
    test('NaN / 无穷不崩，一律回落安全值', () {
      expect(SafeNumber.unitClamped(double.nan), 0);
      expect(SafeNumber.unitClamped(double.infinity), 0);
      expect(SafeNumber.unitClamped(double.negativeInfinity), 0);
      expect(SafeNumber.safePercentInt(double.nan), 0);
      expect(SafeNumber.safePercentInt(1.5), 100);
      expect(SafeNumber.safePercentInt(-0.2), 0);
      expect(SafeNumber.safePercentInt(0.655), 66);
      expect(SafeNumber.clamped(double.nan, 10, 20), 10);
      expect(SafeNumber.clamped(double.nan, 10, 20, fallback: 15), 15);
    });

    test('safeIntFrom 夹到 2^53 以内，避免 Web 侧 int 溢出', () {
      expect(SafeNumber.safeIntFrom(double.nan), 0);
      expect(SafeNumber.safeIntFrom(double.infinity), 0);
      expect(SafeNumber.safeIntFrom(-double.infinity), 0);
      expect(SafeNumber.safeIntFrom(1e30), 9007199254740992);
      expect(SafeNumber.safeIntFrom(-1e30), -9007199254740992);
      expect(SafeNumber.safeIntFrom(42.9), 42);
    });

    test('epoch 毫秒越界夹到合法日期，反解拒绝非法值', () {
      expect(
        SafeNumber.dateFromEpochMillis(SafeNumber.maxEpochMillis)?.toUtc().year,
        9999,
      );
      expect(SafeNumber.dateFromEpochMillis(null), isNull);
      expect(
        SafeNumber.dateFromEpochMillis(SafeNumber.maxEpochMillis + 1),
        isNull,
      );
      expect(
        SafeNumber.dateFromEpochMillis(SafeNumber.minEpochMillis - 1),
        isNull,
      );
      expect(SafeNumber.epochMillis(DateTime.utc(2026, 12, 22)), isA<int>());
    });
  });
}
