import 'package:kit_membership/membership.dart';
import 'package:test/test.dart';

void main() {
  const now = 1000000;

  final plans = PlanCatalog([
    const Plan(id: 'free', tier: 0, limits: {'ai': QuotaLimit(3, QuotaPeriod.daily)}),
    const Plan(
      id: 'premium',
      tier: 1,
      entitlements: {'export'},
      limits: {'ai': QuotaLimit(100, QuotaPeriod.daily)},
    ),
    const Plan(
      id: 'pro',
      tier: 2,
      entitlements: {'export', 'themes'},
      limits: {'ai': QuotaLimit(300, QuotaPeriod.daily)},
    ),
  ]);

  final products = ProductCatalog([
    const StoreProduct(
      id: 'premium_monthly',
      planId: 'premium',
      tier: 1,
      period: BillingPeriod.monthly,
      googlePlayId: 'premium:monthly',
      appStoreId: 'ios.premium.monthly',
    ),
    const StoreProduct(
      id: 'premium_lifetime',
      planId: 'premium',
      tier: 1,
      period: BillingPeriod.lifetime,
      googlePlayId: 'premium_lifetime',
      appStoreId: 'ios.premium.lifetime',
    ),
    const StoreProduct(
      id: 'pro_monthly',
      planId: 'pro',
      tier: 2,
      period: BillingPeriod.monthly,
      googlePlayId: 'pro:monthly',
      appStoreId: 'ios.pro.monthly',
    ),
    const StoreProduct(
      id: 'pro_yearly',
      planId: 'pro',
      tier: 2,
      period: BillingPeriod.yearly,
      googlePlayId: 'pro:yearly',
      appStoreId: 'ios.pro.yearly',
    ),
    // 指向一个档位表里不存在的档位 —— 解析时该忽略而不是崩。
    const StoreProduct(
      id: 'ghost',
      planId: 'missing_plan',
      tier: 9,
      period: BillingPeriod.monthly,
      googlePlayId: 'ghost',
    ),
  ]);

  EffectiveEntitlement resolve(
    List<StorePurchase> purchases, {
    StorePlatform? platform,
  }) =>
      resolveEntitlement(
        purchases: purchases,
        productCatalog: products,
        planCatalog: plans,
        now: now,
        platform: platform,
      );

  group('resolveEntitlement 单订阅', () {
    test('没有购买 → 免费档', () {
      final e = resolve(const []);
      expect(e.planId, 'free');
      expect(e.isPaid, isFalse);
      expect(e.product, isNull);
      expect(e.purchase, isNull);
      expect(e.expiresAt, isNull);
      expect(e.activeProducts, isEmpty);
    });

    test('生效中的订阅 → 对应档位与权益', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'premium_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
          autoRenewing: true,
        ),
      ]);
      expect(e.planId, 'premium');
      expect(e.tier, 1);
      expect(e.entitlements, {'export'});
      expect(e.product?.id, 'premium_monthly');
      expect(e.expiresAt, now + 1000);
      expect(e.autoRenewing, isTrue);
      expect(e.inGracePeriod, isFalse);
    });

    test('已取消但仍未到期 → 到期前仍有权益', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'premium_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
          autoRenewing: false,
        ),
      ]);
      expect(e.planId, 'premium');
      expect(e.autoRenewing, isFalse);
    });

    test('到期时间正好等于 now → 不再生效', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'premium_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now,
        ),
      ]);
      expect(e.planId, 'free');
    });

    test('过期 / 退款 / 暂停 → 降回免费档', () {
      for (final status in [
        StorePurchaseStatus.expired,
        StorePurchaseStatus.refunded,
        StorePurchaseStatus.onHold,
      ]) {
        final e = resolve([
          StorePurchase(
            productId: 'pro_monthly',
            status: status,
            expiresAt: now + 1000,
            autoRenewing: true,
          ),
        ]);
        expect(e.planId, 'free', reason: '$status 不该保留权益');
        expect(e.activeProducts, isEmpty, reason: '$status');
      }
    });

    test('宽限期内权益保留，过了宽限期回退免费', () {
      final inGrace = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.gracePeriod,
          expiresAt: now + 1000,
          autoRenewing: true,
        ),
      ]);
      expect(inGrace.planId, 'pro');
      expect(inGrace.inGracePeriod, isTrue);
      expect(inGrace.entitlements, {'export', 'themes'});

      final graceOver = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.gracePeriod,
          expiresAt: now - 1,
          autoRenewing: true,
        ),
      ]);
      expect(graceOver.planId, 'free');
    });

    test('终身版永久生效（expiresAt 为空）', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now - 1,
        ),
        StorePurchase(productId: 'premium_lifetime', status: StorePurchaseStatus.active),
      ]);
      expect(e.planId, 'premium');
      expect(e.isLifetime, isTrue);
      expect(e.expiresAt, isNull);
      expect(e.product?.period, BillingPeriod.lifetime);
    });
  });

  group('resolveEntitlement 多订阅并存', () {
    test('取档位最高的订阅', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'premium_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 500,
        ),
      ]);
      expect(e.planId, 'pro');
      expect(e.product?.id, 'pro_monthly');
      expect(e.activeProducts.map((p) => p.id),
          ['premium_monthly', 'pro_monthly']);
    });

    test('同档取到期更晚的', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 100,
        ),
        StorePurchase(
          productId: 'pro_yearly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 9999,
        ),
      ]);
      expect(e.product?.id, 'pro_yearly');
      expect(e.expiresAt, now + 9999);
    });

    test('同档同到期时间：生效中优先于宽限期', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.gracePeriod,
          expiresAt: now + 1000,
        ),
        StorePurchase(
          productId: 'pro_yearly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
      ]);
      expect(e.product?.id, 'pro_yearly');
      expect(e.inGracePeriod, isFalse);
    });

    test('终身版压过更高档的订阅', () {
      // 终身版是 tier 1，订阅是 tier 2 —— 仍然终身版胜出（买断永久生效）。
      final e = resolve(const [
        StorePurchase(
          productId: 'pro_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 99999,
          autoRenewing: true,
        ),
        StorePurchase(
          productId: 'premium_lifetime',
          status: StorePurchaseStatus.active,
        ),
      ]);
      expect(e.planId, 'premium');
      expect(e.isLifetime, isTrue);
      expect(e.autoRenewing, isFalse);
    });
  });

  group('resolveEntitlement 商店 id 与未知数据', () {
    test('按平台把商店 id 映射回逻辑商品', () {
      final e = resolve(
        const [
          StorePurchase(
            productId: 'pro:monthly',
            status: StorePurchaseStatus.active,
            expiresAt: now + 1000,
          ),
        ],
        platform: StorePlatform.googlePlay,
      );
      expect(e.planId, 'pro');
      expect(e.product?.id, 'pro_monthly');

      final ios = resolve(
        const [
          StorePurchase(
            productId: 'ios.pro.monthly',
            status: StorePurchaseStatus.active,
            expiresAt: now + 1000,
          ),
        ],
        platform: StorePlatform.appStore,
      );
      expect(ios.product?.id, 'pro_monthly');

      // 平台对不上就不该认这条商店 id。
      final wrongPlatform = resolve(
        const [
          StorePurchase(
            productId: 'ios.pro.monthly',
            status: StorePurchaseStatus.active,
            expiresAt: now + 1000,
          ),
        ],
        platform: StorePlatform.googlePlay,
      );
      expect(wrongPlatform.planId, 'free');
    });

    test('未知商品 id / 未知档位被忽略，不影响其他有效订阅', () {
      final e = resolve(const [
        StorePurchase(
          productId: 'unknown_product_that_store_returned',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
        StorePurchase(
          productId: 'ghost',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
        StorePurchase(
          productId: 'premium_monthly',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
      ]);
      expect(e.planId, 'premium');
      expect(e.product?.id, 'premium_monthly');
      expect(e.activeProducts.map((p) => p.id), ['premium_monthly']);
    });

    test('全是未知商品也不崩，回免费档', () {
      final e = resolve(const [
        StorePurchase(
          productId: '???',
          status: StorePurchaseStatus.active,
          expiresAt: now + 1000,
        ),
      ]);
      expect(e.planId, 'free');
      expect(e.activeProducts, isEmpty);
    });
  });
}
