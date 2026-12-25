import 'package:kit_membership/membership.dart';
import 'package:test/test.dart';

void main() {
  const premiumMonthly = StoreProduct(
    id: 'premium_monthly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.monthly,
    googlePlayId: 'premium:monthly',
    appStoreId: 'ios.premium.monthly',
  );
  const premiumYearly = StoreProduct(
    id: 'premium_yearly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.yearly,
    googlePlayId: 'premium:yearly',
    appStoreId: 'ios.premium.yearly',
  );
  const proMonthly = StoreProduct(
    id: 'pro_monthly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.monthly,
    googlePlayId: 'pro:monthly',
    appStoreId: 'ios.pro.monthly',
  );
  const proYearly = StoreProduct(
    id: 'pro_yearly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.yearly,
    googlePlayId: 'pro:yearly',
    appStoreId: 'ios.pro.yearly',
  );
  const proLifetime = StoreProduct(
    id: 'pro_lifetime',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.lifetime,
    googlePlayId: 'pro_lifetime',
    appStoreId: 'ios.pro.lifetime',
    changeable: false,
  );

  PlanChangeStrategy strategy(StoreProduct? current, StoreProduct target) =>
      planChangeStrategy(current: current, target: target);

  group('新购', () {
    test('免费档买月付订阅：标准购买流程，不带替换模式', () {
      final s = strategy(null, premiumMonthly);
      expect(s.type, PlanChangeType.newPurchase);
      expect(s.timing, ChangeTiming.immediate);
      expect(s.playReplacementMode, isNull);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.newSubscription);
      expect(s.allowed, isTrue);
    });

    test('免费档买终身版：独立非消耗型商品', () {
      final s = strategy(null, proLifetime);
      expect(s.type, PlanChangeType.newPurchase);
      expect(s.timing, ChangeTiming.immediate);
      expect(s.playReplacementMode, isNull);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.nonConsumableLifetime);
      expect(s.allowed, isTrue);
    });
  });

  group('同商品续订', () {
    test('月付点同一个商品：不重复购买', () {
      final s = strategy(premiumMonthly, premiumMonthly);
      expect(s.type, PlanChangeType.renewSame);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, isNull);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.sameProductRenewal);
      expect(s.blocker, ChangeBlocker.sameProduct);
      expect(s.allowed, isFalse);
    });

    test('年付点同一个商品', () {
      final s = strategy(proYearly, proYearly);
      expect(s.type, PlanChangeType.renewSame);
      expect(s.allowed, isFalse);
    });
  });

  group('同档月升年', () {
    test('高级月付 → 高级年付：立即生效，Play 按差额折算', () {
      final s = strategy(premiumMonthly, premiumYearly);
      expect(s.type, PlanChangeType.periodUpgrade);
      expect(s.timing, ChangeTiming.immediate);
      expect(s.playReplacementMode, PlayReplacementMode.chargeProratedPrice);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.upgradeImmediateProrated);
      expect(s.allowed, isTrue);
    });

    test('专业月付 → 专业年付', () {
      final s = strategy(proMonthly, proYearly);
      expect(s.type, PlanChangeType.periodUpgrade);
      expect(s.playReplacementMode, PlayReplacementMode.chargeProratedPrice);
      expect(s.timing, ChangeTiming.immediate);
    });
  });

  group('跨档升级', () {
    test('高级月付 → 专业月付：立即生效，Play 按差额折算', () {
      final s = strategy(premiumMonthly, proMonthly);
      expect(s.type, PlanChangeType.tierUpgrade);
      expect(s.timing, ChangeTiming.immediate);
      expect(s.playReplacementMode, PlayReplacementMode.chargeProratedPrice);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.upgradeImmediateProrated);
      expect(s.allowed, isTrue);
    });

    test('高级月付 → 专业年付：仍是跨档升级', () {
      final s = strategy(premiumMonthly, proYearly);
      expect(s.type, PlanChangeType.tierUpgrade);
      expect(s.playReplacementMode, PlayReplacementMode.chargeProratedPrice);
      expect(s.timing, ChangeTiming.immediate);
    });

    test('高级年付 → 专业年付：立即生效，Play 按差额折算', () {
      final s = strategy(premiumYearly, proYearly);
      expect(s.type, PlanChangeType.tierUpgrade);
      expect(s.playReplacementMode, PlayReplacementMode.chargeProratedPrice);
      expect(s.timing, ChangeTiming.immediate);
    });

    test('高级年付 → 专业月付：新周期总价可能更低，Play 折时长更稳', () {
      final s = strategy(premiumYearly, proMonthly);
      expect(s.type, PlanChangeType.tierUpgrade);
      expect(s.timing, ChangeTiming.immediate);
      expect(s.playReplacementMode, PlayReplacementMode.withTimeProration);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.upgradeImmediateProrated);
      expect(s.allowed, isTrue);
    });
  });

  group('降级', () {
    test('专业月付 → 高级月付：下周期生效，Play DEFERRED', () {
      final s = strategy(proMonthly, premiumMonthly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.downgradeNextRenewal);
      expect(s.allowed, isTrue);
    });

    test('专业月付 → 高级年付：降档位，下周期生效', () {
      final s = strategy(proMonthly, premiumYearly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
    });

    test('专业年付 → 高级月付：降档位，下周期生效', () {
      final s = strategy(proYearly, premiumMonthly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
    });

    test('专业年付 → 高级年付', () {
      final s = strategy(proYearly, premiumYearly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
    });

    test('同档年付 → 月付：降级，下周期生效（不吞剩余年付时间）', () {
      final s = strategy(premiumYearly, premiumMonthly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
      expect(s.appStoreBehavior, AppStoreChangeBehavior.downgradeNextRenewal);
    });

    test('专业年付 → 专业月付', () {
      final s = strategy(proYearly, proMonthly);
      expect(s.type, PlanChangeType.downgrade);
      expect(s.timing, ChangeTiming.nextRenewal);
      expect(s.playReplacementMode, PlayReplacementMode.deferred);
    });
  });

  group('订阅转终身', () {
    for (final current in [premiumMonthly, premiumYearly, proMonthly, proYearly]) {
      test('${current.id} → 终身版：独立一次性购买', () {
        final s = strategy(current, proLifetime);
        expect(s.type, PlanChangeType.subscriptionToLifetime);
        expect(s.timing, ChangeTiming.immediate);
        // 一次性商品不能用订阅替换模式。
        expect(s.playReplacementMode, isNull);
        expect(s.appStoreBehavior, AppStoreChangeBehavior.nonConsumableLifetime);
        expect(s.allowed, isTrue, reason: '终身版 changeable=false 不影响转终身');
      });
    }
  });

  group('不可变更', () {
    test('终身版 → 任意订阅：不可变更', () {
      for (final target in [premiumMonthly, premiumYearly, proMonthly, proYearly]) {
        final s = strategy(proLifetime, target);
        expect(s.type, PlanChangeType.notAllowed, reason: 'target=${target.id}');
        expect(s.blocker, ChangeBlocker.alreadyLifetime);
        expect(s.allowed, isFalse);
        expect(s.playReplacementMode, isNull);
        expect(s.appStoreBehavior, AppStoreChangeBehavior.notApplicable);
      }
    });

    test('终身版 → 同一个终身版：不可重复购买', () {
      final s = strategy(proLifetime, proLifetime);
      expect(s.type, PlanChangeType.notAllowed);
      expect(s.blocker, ChangeBlocker.alreadyLifetime);
      expect(s.allowed, isFalse);
    });

    test('任一方标记不可升降档：类型照算，但不放行', () {
      const locked = StoreProduct(
        id: 'locked_yearly',
        planId: 'premium',
        tier: 1,
        period: BillingPeriod.yearly,
        googlePlayId: 'locked:yearly',
        changeable: false,
      );
      final s = strategy(premiumMonthly, locked);
      expect(s.type, PlanChangeType.periodUpgrade);
      expect(s.blocker, ChangeBlocker.notChangeable);
      expect(s.allowed, isFalse);
    });
  });

  test('完整矩阵：所有当前/目标组合都有确定结果', () {
    final targets = [
      premiumMonthly,
      premiumYearly,
      proMonthly,
      proYearly,
      proLifetime,
    ];
    final currents = <StoreProduct?>[null, ...targets];

    for (final current in currents) {
      for (final target in targets) {
        final s = strategy(current, target);
        expect(
          s.allowed,
          s.blocker == null,
          reason: '${current?.id ?? 'free'} -> ${target.id}',
        );
        if (s.type == PlanChangeType.downgrade) {
          expect(s.timing, ChangeTiming.nextRenewal,
              reason: '降级不能立即生效：${current?.id} -> ${target.id}');
          expect(s.playReplacementMode, PlayReplacementMode.deferred);
        }
        if (current != null &&
            !current.isLifetime &&
            !target.isLifetime &&
            s.type != PlanChangeType.renewSame) {
          expect(s.playReplacementMode, isNotNull,
              reason: '订阅变更必须有替换模式：${current.id} -> ${target.id}');
        }
      }
    }
  });

  test('Play 枚举值可原样映射到 SDK 常量名', () {
    expect(
      PlayReplacementMode.values.map((m) => m.apiName).toSet(),
      {
        'WITH_TIME_PRORATION',
        'CHARGE_PRORATED_PRICE',
        'WITHOUT_PRORATION',
        'DEFERRED',
      },
    );
  });
}
