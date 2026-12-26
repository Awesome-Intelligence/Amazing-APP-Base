import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  const day = Duration.millisecondsPerDay;
  final t0 = DateTime(2026, 1, 1, 12).millisecondsSinceEpoch;

  group('RatingPromptPolicy', () {
    const policy = RatingPromptPolicy(
      minUsageDays: 3,
      minKeyActions: 5,
      cooldown: Duration(days: 90),
    );

    RatingPromptState state({
      int? firstSeen,
      int actions = 5,
      int lastPrompted = 0,
      String? version,
      int activeDays = 3,
    }) => RatingPromptState(
      firstSeenAtMillis: firstSeen ?? t0,
      keyActionCount: actions,
      lastPromptedAtMillis: lastPrompted,
      promptedVersion: version,
      activeDayCount: activeDays,
      requestTimestampsMillis: lastPrompted > 0 ? [lastPrompted] : const [],
    );

    test('使用天数不够 → 不弹；达标 → 放行', () {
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

    test('跨自然日活跃天数不够 → 不弹（防同一天刷动作次数）', () {
      final now = t0 + 10 * day;
      final result = policy.evaluate(
        state(activeDays: 1),
        version: '1.0.0',
        nowMillis: now,
      );
      expect(result.allowed, isFalse);
      expect(
        result.blockReason,
        RatingPromptBlockReason.insufficientActiveDays,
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
      final result = policy.evaluate(
        state(firstSeen: 0),
        version: '1.0.0',
        nowMillis: t0 + 100 * day,
      );
      expect(result.allowed, isFalse);
      expect(result.blockReason, RatingPromptBlockReason.notInitialized);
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
      final result = policy.evaluate(
        state(lastPrompted: t0 + 100 * day, version: '1.0.0'),
        version: '1.1.0',
        nowMillis: t0 + 99 * day,
      );
      expect(result.allowed, isFalse);
      expect(result.blockReason, RatingPromptBlockReason.cooldown);
    });

    test('365 天滚动预算：即便每版本只弹一次、冷却也过了，也不能超年度上限', () {
      // 冷却 20 天、预算 3 次/年：一年发 5 个版本也不能弹第 4 次。
      const budgetPolicy = RatingPromptPolicy(
        minUsageDays: 3,
        minActiveDays: 2,
        minKeyActions: 5,
        cooldown: Duration(days: 20),
        maxRequestsPerYear: 3,
      );
      final base = t0;
      var now = base;
      final timestamps = <int>[];
      String? lastVersion;
      for (var i = 0; i < 3; i++) {
        now = base + (10 + i * 30) * day;
        timestamps.add(now);
        lastVersion = '1.0.$i';
        final nextNow = now + 30 * day;
        // 下一个版本在冷却结束后应该能弹。
        if (i < 2) {
          expect(
            budgetPolicy.shouldPrompt(
              RatingPromptState(
                firstSeenAtMillis: base,
                keyActionCount: 20,
                activeDayCount: 10,
                lastPromptedAtMillis: now,
                promptedVersion: lastVersion,
                requestTimestampsMillis: List.of(timestamps),
              ),
              version: '1.0.${i + 1}',
              nowMillis: nextNow,
            ),
            isTrue,
          );
        }
      }
      final afterThird = now + 60 * day;
      final decision = budgetPolicy.evaluate(
        RatingPromptState(
          firstSeenAtMillis: base,
          keyActionCount: 50,
          activeDayCount: 20,
          lastPromptedAtMillis: now,
          promptedVersion: lastVersion,
          requestTimestampsMillis: List.of(timestamps),
        ),
        version: '1.2.0',
        nowMillis: afterThird,
      );
      expect(decision.allowed, isFalse);
      expect(
        decision.blockReason,
        RatingPromptBlockReason.yearlyBudgetExceeded,
      );

      // 最早一次滚出 365 天窗口后恢复资格。
      final afterYear = timestamps.first + 366 * day;
      expect(
        budgetPolicy.shouldPrompt(
          RatingPromptState(
            firstSeenAtMillis: base,
            keyActionCount: 50,
            activeDayCount: 20,
            lastPromptedAtMillis: now,
            promptedVersion: lastVersion,
            requestTimestampsMillis: List.of(timestamps),
          ),
          version: '1.3.0',
          nowMillis: afterYear,
        ),
        isTrue,
      );
    });

    test('兼容没有 requestTimestampsMillis 的旧存档：lastPromptedAtMillis 计入预算', () {
      const budgetPolicy = RatingPromptPolicy(
        cooldown: Duration(days: 1),
        maxRequestsPerYear: 1,
      );
      final result = budgetPolicy.evaluate(
        RatingPromptState(
          firstSeenAtMillis: t0,
          keyActionCount: 10,
          activeDayCount: 5,
          lastPromptedAtMillis: t0 + 10 * day,
          promptedVersion: '1.0.0',
        ),
        version: '1.1.0',
        nowMillis: t0 + 20 * day,
      );
      expect(result.blockReason, RatingPromptBlockReason.yearlyBudgetExceeded);
    });
  });

  group('RatingPromptTracker', () {
    test('首次 load 记下开始时间；关键动作累计；标记后落盘并在新实例恢复', () async {
      final backend = MemoryStorageBackend();
      var now = DateTime(2026, 1, 1, 10).millisecondsSinceEpoch;
      const policy = RatingPromptPolicy(
        minUsageDays: 3,
        minActiveDays: 2,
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
      // 只过时间不做新动作：活跃天数仍是 1，不该弹。
      now += const Duration(days: 3).inMilliseconds;
      expect(await tracker.shouldPrompt('1.0.0'), isFalse);

      await tracker.recordKeyAction();
      expect(await tracker.shouldPrompt('1.0.0'), isTrue);
      await tracker.markPrompted('1.0.0');
      expect(await tracker.shouldPrompt('1.0.0'), isFalse);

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

    test('同一天多次 recordKeyAction 只算一个活跃日；recordActiveDay 幂等', () async {
      var now = DateTime(2026, 3, 1, 9).millisecondsSinceEpoch;
      final tracker = RatingPromptTracker(
        backend: MemoryStorageBackend(),
        nowMillis: () => now,
      );
      await tracker.recordKeyAction();
      now += const Duration(hours: 5).inMilliseconds;
      await tracker.recordKeyAction();
      await tracker.recordActiveDay();
      expect((await tracker.current()).activeDayCount, 1);
      expect((await tracker.current()).keyActionCount, 2);

      now += const Duration(days: 1).inMilliseconds;
      await tracker.recordActiveDay();
      await tracker.recordActiveDay();
      final state = await tracker.current();
      expect(state.activeDayCount, 2);
      expect(state.keyActionCount, 2);
    });

    test('并发 recordKeyAction 不丢计数；并发 tryClaimPrompt 只有一个成功', () async {
      var now = DateTime(2026, 1, 1, 10).millisecondsSinceEpoch;
      final tracker = RatingPromptTracker(
        backend: MemoryStorageBackend(),
        policy: const RatingPromptPolicy(
          minUsageDays: 0,
          minActiveDays: 1,
          minKeyActions: 20,
          cooldown: Duration(days: 30),
        ),
        nowMillis: () => now,
      );
      await Future.wait([
        for (var i = 0; i < 20; i++) tracker.recordKeyAction(),
      ]);
      expect((await tracker.current()).keyActionCount, 20);
      expect(await tracker.shouldPrompt('1.0.0'), isTrue);

      final claims = await Future.wait([
        tracker.tryClaimPrompt('1.0.0'),
        tracker.tryClaimPrompt('1.0.0'),
        tracker.tryClaimPrompt('1.0.0'),
      ]);
      expect(claims.where((ok) => ok).length, 1);
      final state = await tracker.current();
      expect(state.requestTimestampsMillis, hasLength(1));
      expect(state.promptedVersion, '1.0.0');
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

    test('旧格式 JSON（只有四字段）正常读取并迁移活跃日', () async {
      final backend = MemoryStorageBackend();
      await backend.write(
        '{"firstSeenAtMillis":1000,"keyActionCount":8,'
        '"lastPromptedAtMillis":2000,"promptedVersion":"0.9.0"}',
      );
      final tracker = RatingPromptTracker(
        backend: backend,
        nowMillis: () => 5000,
      );
      final state = await tracker.current();
      expect(state.firstSeenAtMillis, 1000);
      expect(state.keyActionCount, 8);
      expect(state.promptedVersion, '0.9.0');
      expect(state.activeDayCount, 1);
    });
  });
}
