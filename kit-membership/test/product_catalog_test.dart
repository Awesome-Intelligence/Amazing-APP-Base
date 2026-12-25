import 'package:kit_membership/membership.dart';
import 'package:test/test.dart';

void main() {
  StoreProduct product(
    String id, {
    String planId = 'premium',
    int tier = 1,
    BillingPeriod period = BillingPeriod.monthly,
    String? googlePlayId,
    String? appStoreId,
    bool changeable = true,
  }) =>
      StoreProduct(
        id: id,
        planId: planId,
        tier: tier,
        period: period,
        googlePlayId: googlePlayId,
        appStoreId: appStoreId,
        changeable: changeable,
      );

  group('ProductCatalog 查询', () {
    final catalog = ProductCatalog([
      product('premium_monthly',
          googlePlayId: 'premium:monthly', appStoreId: 'ios.premium.monthly'),
      product('premium_yearly',
          period: BillingPeriod.yearly,
          googlePlayId: 'premium:yearly',
          appStoreId: 'ios.premium.yearly'),
      product('pro_monthly',
          planId: 'pro',
          tier: 2,
          googlePlayId: 'pro:monthly',
          appStoreId: 'ios.pro.monthly'),
      // 只在 App Store 上架 —— Google Play 缺省即表示该平台不卖这个商品。
      product('pro_lifetime',
          planId: 'pro',
          tier: 2,
          period: BillingPeriod.lifetime,
          appStoreId: 'ios.pro.lifetime',
          changeable: false),
    ]);

    test('按平台取商品：只返回该平台填了商店 id 的', () {
      final play = catalog.productsFor(StorePlatform.googlePlay);
      expect(play.map((p) => p.id), [
        'premium_monthly',
        'premium_yearly',
        'pro_monthly',
      ]);
      final ios = catalog.productsFor(StorePlatform.appStore);
      expect(ios.map((p) => p.id), [
        'premium_monthly',
        'premium_yearly',
        'pro_monthly',
        'pro_lifetime',
      ]);
    });

    test('按档位 + 周期查商品', () {
      expect(
        catalog.byPlanAndPeriod('pro', BillingPeriod.monthly)?.id,
        'pro_monthly',
      );
      expect(
        catalog.byPlanAndPeriod('premium', BillingPeriod.yearly)?.id,
        'premium_yearly',
      );
      expect(catalog.byPlanAndPeriod('premium', BillingPeriod.lifetime), isNull);
      expect(catalog.byPlanAndPeriod('free', BillingPeriod.monthly), isNull);
    });

    test('按逻辑 id / 商店 id 反查', () {
      expect(catalog.byId('pro_monthly')?.tier, 2);
      expect(catalog.byId('nope'), isNull);
      expect(
        catalog.byStoreId(StorePlatform.googlePlay, 'pro:monthly')?.id,
        'pro_monthly',
      );
      expect(
        catalog.byStoreId(StorePlatform.appStore, 'ios.pro.lifetime')?.id,
        'pro_lifetime',
      );
      // 同一条商店 id 在另一个平台下不该被认出来。
      expect(
        catalog.byStoreId(StorePlatform.appStore, 'pro:monthly'),
        isNull,
      );
    });

    test('按档位取全部商品，保持声明顺序', () {
      expect(catalog.byPlan('premium').map((p) => p.id), [
        'premium_monthly',
        'premium_yearly',
      ]);
      expect(catalog.byPlan('pro').map((p) => p.id), [
        'pro_monthly',
        'pro_lifetime',
      ]);
    });

    test('storeId / availableOn / isLifetime', () {
      final lifetime = catalog.byId('pro_lifetime')!;
      expect(lifetime.availableOn(StorePlatform.googlePlay), isFalse);
      expect(lifetime.availableOn(StorePlatform.appStore), isTrue);
      expect(lifetime.storeId(StorePlatform.googlePlay), isNull);
      expect(lifetime.isLifetime, isTrue);
      expect(lifetime.changeable, isFalse);
      expect(catalog.byId('premium_monthly')!.isLifetime, isFalse);
    });
  });

  group('ProductCatalog 校验', () {
    test('逻辑 id 重复直接报错', () {
      expect(
        () => ProductCatalog([
          product('dup', googlePlayId: 'a'),
          product('dup', period: BillingPeriod.yearly, googlePlayId: 'b'),
        ]),
        throwsStateError,
      );
    });

    test('同档位 + 同周期重复声明直接报错', () {
      expect(
        () => ProductCatalog([
          product('a', googlePlayId: 'a'),
          product('b', googlePlayId: 'b'),
        ]),
        throwsStateError,
      );
    });

    test('同一平台商店 id 重复直接报错', () {
      expect(
        () => ProductCatalog([
          product('a', googlePlayId: 'same'),
          product('b',
              period: BillingPeriod.yearly, googlePlayId: 'same'),
        ]),
        throwsStateError,
      );
    });

    test('两个平台分别用各自的 id 不算重复', () {
      final catalog = ProductCatalog([
        product('monthly', googlePlayId: 'shared', appStoreId: 'a'),
        product('yearly',
            period: BillingPeriod.yearly,
            googlePlayId: 'b',
            appStoreId: 'shared'),
      ]);
      expect(catalog.all.length, 2);
    });
  });
}
