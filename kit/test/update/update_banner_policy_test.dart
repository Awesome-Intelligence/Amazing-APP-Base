import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

class _FakeSource implements UpdateSource {
  @override
  Future<UpdateManifest> fetch() async =>
      const UpdateManifest(latestVersion: '1.4.0');
}

void main() {
  const hour = Duration.millisecondsPerHour;
  const policy = UpdateBannerPolicy(dismissCooldown: Duration(hours: 24));

  group('UpdateBannerPolicy', () {
    test('没关闭过 → 显示', () {
      expect(
        policy.shouldShow(
          const UpdateState(),
          latestVersion: '1.4.0',
          nowMillis: 1000,
        ),
        isTrue,
      );
    });

    test('关闭同一版本后冷却期内不显示，冷却结束重新显示', () {
      final state = UpdateState(
        bannerDismissedVersion: '1.4.0',
        bannerDismissedAtMillis: 1000,
      );
      expect(
        policy.shouldShow(
          state,
          latestVersion: '1.4.0',
          nowMillis: 1000 + 23 * hour,
        ),
        isFalse,
      );
      expect(
        policy.shouldShow(
          state,
          latestVersion: '1.4.0',
          nowMillis: 1000 + 24 * hour,
        ),
        isTrue,
      );
    });

    test('关闭旧版本后出现更新的版本 → 立刻显示', () {
      final state = UpdateState(
        bannerDismissedVersion: '1.4.0',
        bannerDismissedAtMillis: 1000,
      );
      expect(
        policy.shouldShow(
          state,
          latestVersion: '1.5.0',
          nowMillis: 1001,
        ),
        isTrue,
      );
    });

    test('时钟回拨时保守地继续冷却', () {
      final state = UpdateState(
        bannerDismissedVersion: '1.4.0',
        bannerDismissedAtMillis: 10_000,
      );
      expect(
        policy.shouldShow(
          state,
          latestVersion: '1.4.0',
          nowMillis: 5_000,
        ),
        isFalse,
      );
    });
  });

  test('UpdateChecker.dismissBanner 落盘，shouldShowBanner 按注入时钟冷却', () async {
    final store = MemoryUpdateStateStore();
    var now = 1_000_000;
    final checker = UpdateChecker(
      source: _FakeSource(),
      stateStore: store,
      nowMillis: () => now,
    );

    expect(await checker.shouldShowBanner('1.4.0'), isTrue);
    await checker.dismissBanner('1.4.0');
    expect(await checker.shouldShowBanner('1.4.0'), isFalse);
    expect((await store.load()).bannerDismissedVersion, '1.4.0');

    now += 24 * hour;
    expect(await checker.shouldShowBanner('1.4.0'), isTrue);
  });

  test('UpdateState 序列化保留提示条关闭状态（向后兼容旧文件）', () {
    final legacy = UpdateState.fromJson({'lastCheckedAtMillis': 123});
    expect(legacy.bannerDismissedVersion, isNull);
    expect(legacy.bannerDismissedAtMillis, 0);

    final next = UpdateState(
      lastCheckedAtMillis: 123,
      skippedVersion: '1.3.0',
      bannerDismissedVersion: '1.4.0',
      bannerDismissedAtMillis: 456,
    );
    final roundTrip = UpdateState.fromJson(next.toJson());
    expect(roundTrip.lastCheckedAtMillis, 123);
    expect(roundTrip.skippedVersion, '1.3.0');
    expect(roundTrip.bannerDismissedVersion, '1.4.0');
    expect(roundTrip.bannerDismissedAtMillis, 456);
  });
}
