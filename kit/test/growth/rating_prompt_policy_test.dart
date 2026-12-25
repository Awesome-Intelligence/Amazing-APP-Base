import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  const day = Duration.millisecondsPerDay;
  const t0 = 1_700_000_000_000;

  group('RatingPromptPolicy', () {
    const policy = RatingPromptPolicy(
      minUsageDays: 3,
      minKeyActions: 5,
      cooldown: Duration(days: 90),
    );

    RatingPromptState state({
      int firstSeen = t0,
      int actions = 5,
      int lastPrompted = 0,
      String? version,
    }) => RatingPromptState(
      firstSeenAtMillis: firstSeen,
      keyActionCount: actions,
      lastPromptedAtMillis: lastPrompted,
      promptedVersion: version,
    );

    test('使用天数不够 → 不弹', () {
      expect(
        policy.shouldPrompt(
          state(),
          version: '1.0.0',
          nowMillis: t0 + 2 * day,
        ),
        isFalse,
      );
      expect(
        policy.shouldPrompt(
          state(),
          version: '1.0.0',
          nowMillis: t0 + 3 * day,
        ),
        isTrue,
      );
    });

    test('关键动作次数不够 → 不弹；达标后弹', () {
      final now = t0 + 10 * day;
      expect(
        policy.shouldPrompt(
          state(actions: 4),
          version: '1.0.0',
          nowMillis: now,
        ),
        isFalse,
      );
      expect(
        policy.shouldPrompt(
          state(actions: 5),
          version: '1.0.0',
          nowMillis: now,
        ),
        isTrue,
      );
    });

    test('启动时间未知 / 异常 → 不弹', () {
      expect(
        policy.shouldPrompt(
          state(firstSeen: 0),
          version: '1.0.0',
          nowMillis: t0 + 100 * day,
        ),
        isFalse,
      );
    });

    test('每个版本最多弹一次：同版本冷却后也不再弹', () {
      final now = t0 + 100 * day;
      expect(
        policy.shouldPrompt(
          state(lastPrompted: t0 + 5 * day, version: '1.0.0'),
          version: '1.0.0',
          nowMillis: now,
        ),
        isFalse,
      );
      // 换了新版本、冷却也过了 → 可以再弹
      expect(
        policy.shouldPrompt(
          state(lastPrompted: t0 + 5 * day, version: '1.0.0'),
          version: '1.1.0',
          nowMillis: now,
        ),
        isTrue,
      );
    });

    test('冷却期内不弹（即使版本变了）', () {
      final now = t0 + 100 * day;
      expect(
        policy.shouldPrompt(
          state(lastPrompted: t0 + 95 * day, version: '1.0.0'),
          version: '1.1.0',
          nowMillis: now,
        ),
        isFalse,
      );
      expect(
        policy.shouldPrompt(
          state(lastPrompted: t0 + 95 * day, version: '1.0.0'),
          version: '1.1.0',
          nowMillis: t0 + 185 * day,
        ),
        isTrue,
      );
    });

    test('时钟回拨时不弹（保守处理）', () {
      expect(
        policy.shouldPrompt(
          state(lastPrompted: t0 + 100 * day, version: '1.0.0'),
          version: '1.1.0',
          nowMillis: t0 + 99 * day,
        ),
        isFalse,
      );
    });
  });

  group('RatingPromptTracker', () {
    test('首次 load 记下开始时间；关键动作累计；标记后落盘并在新实例恢复', () async {
      final backend = MemoryStorageBackend();
      var now = DateTime(2026, 1, 1).millisecondsSinceEpoch;
      const policy = RatingPromptPolicy(
        minUsageDays: 3,
        minKeyActions: 2,
        cooldown: Duration(days: 30),
      );

      final tracker = RatingPromptTracker(
        backend: backend,
        policy: policy,
        nowMillis: () => now,
      );
      await tracker.load();
      expect(await tracker.shouldPrompt('1.0.0'), isFalse);

      await tracker.recordKeyAction();
      await tracker.recordKeyAction();
      now += const Duration(days: 3).inMilliseconds;

      expect(await tracker.shouldPrompt('1.0.0'), isTrue);
      await tracker.markPrompted('1.0.0');
      expect(await tracker.shouldPrompt('1.0.0'), isFalse);

      // 杀掉重开：同一份 backend，新实例应读回冷却与「本版本已弹」。
      final reopened = RatingPromptTracker(
        backend: backend,
        policy: policy,
        nowMillis: () => now,
      );
      expect(await reopened.shouldPrompt('1.0.0'), isFalse);
      expect(await reopened.shouldPrompt('1.1.0'), isFalse, reason: '冷却期内');

      now += const Duration(days: 31).inMilliseconds;
      expect(await reopened.shouldPrompt('1.1.0'), isTrue);
    });

    test('backend 内容损坏 / 读取抛错 → 退回初始状态，不崩', () async {
      final backend = MemoryStorageBackend();
      await backend.write('{not json');
      final tracker = RatingPromptTracker(
        backend: backend,
        nowMillis: () => 1000,
      );
      await tracker.load();
      expect(await tracker.shouldPrompt('1.0.0'), isFalse);
    });
  });
}
