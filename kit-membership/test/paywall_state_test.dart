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
  }) => StoreProduct(
    id: id,
    planId: planId,
    tier: tier,
    period: period,
    googlePlayId: googlePlayId,
    appStoreId: appStoreId,
    changeable: changeable,
  );

  Product storeProduct(
    String id, {
    String title = '商店商品',
    String price = '¥28 / 月',
  }) => Product(id: id, title: title, price: price);

  /// Play 有两条订阅；终身版只在 App Store 上架（Play 的 storeId 为 null）。
  ProductCatalog catalog() => ProductCatalog([
    product(
      'premium_monthly',
      googlePlayId: 'premium:monthly',
      appStoreId: 'ios.premium.monthly',
    ),
    product(
      'premium_yearly',
      period: BillingPeriod.yearly,
      googlePlayId: 'premium:yearly',
      appStoreId: 'ios.premium.yearly',
    ),
    product(
      'pro_lifetime',
      planId: 'pro',
      tier: 2,
      period: BillingPeriod.lifetime,
      appStoreId: 'ios.pro.lifetime',
      changeable: false,
    ),
  ]);

  group('buildPaywallState 四态', () {
    test('available：本平台目录商品全查到', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium:monthly', title: '高级版', price: '¥28 / 月'),
          storeProduct('premium:yearly', title: '高级版', price: '¥268 / 年'),
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      expect(state.items.map((i) => i.product.id), [
        'premium_monthly',
        'premium_yearly',
      ]);
      expect(state.selectableItems.length, 2);
      expect(state.unavailableItems, isEmpty);
      expect(state.showUnavailableNotice, isFalse);
      expect(state.showPartialNotice, isFalse);
      expect(state.isSelectable('premium_monthly'), isTrue);
      expect(state.isSelectable('premium_yearly'), isTrue);
      expect(state.byLogicalId('premium_monthly')?.price, '¥28 / 月');
      expect(state.byLogicalId('premium_yearly')?.price, '¥268 / 年');
      expect(state.byLogicalId('nope'), isNull);
    });

    test('partial：查到的可点、查不到的置灰，并给出部分不可售提示', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium:monthly', title: '高级版', price: '¥28 / 月'),
        ],
      );

      expect(state.availability, PaywallAvailability.partial);
      expect(state.showPartialNotice, isTrue);
      expect(state.showUnavailableNotice, isFalse);
      expect(state.selectableItems.map((i) => i.product.id), [
        'premium_monthly',
      ]);
      expect(state.unavailableItems.map((i) => i.product.id), [
        'premium_yearly',
      ]);
      expect(state.isSelectable('premium_monthly'), isTrue);
      expect(state.isSelectable('premium_yearly'), isFalse);

      final missing = state.byLogicalId('premium_yearly')!;
      expect(missing.disabled, isTrue);
      expect(missing.storeProduct, isNull);
      expect(missing.price, isNull);
    });

    test('noneAvailable：一个都没查到，整体不可购买（不让点空按钮）', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: const [],
      );

      expect(state.availability, PaywallAvailability.noneAvailable);
      expect(state.selectableItems, isEmpty);
      expect(state.unavailableItems.length, 2);
      expect(state.showUnavailableNotice, isTrue);
      expect(state.showPartialNotice, isFalse);
      expect(state.items.every((i) => i.disabled), isTrue);
      expect(state.isSelectable('premium_monthly'), isFalse);
      expect(state.isSelectable('premium_yearly'), isFalse);
    });

    test('storeUnavailable：即使传了非空商品也全部置灰', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium:monthly', title: '高级版', price: '¥28 / 月'),
          storeProduct('premium:yearly', title: '高级版', price: '¥268 / 年'),
        ],
        storeUnavailable: true,
      );

      expect(state.availability, PaywallAvailability.storeUnavailable);
      expect(state.showUnavailableNotice, isTrue);
      expect(state.showPartialNotice, isFalse);
      expect(state.items.length, 2);
      expect(state.items.every((i) => i.disabled), isTrue);
      expect(state.items.every((i) => i.storeProduct == null), isTrue);
      expect(state.items.every((i) => i.price == null), isTrue);
      expect(state.selectableItems, isEmpty);
      expect(state.unavailableItems.length, 2);
      expect(state.isSelectable('premium_monthly'), isFalse);
      expect(state.isSelectable('premium_yearly'), isFalse);
    });
  });

  group('平台与目录边界', () {
    test('平台未上架的商品不进 expected，不误报成查不到', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium:monthly'),
          storeProduct('premium:yearly'),
          // 只给 App Store 的商品，不算 Play 的缺货。
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      expect(state.items.map((i) => i.product.id), [
        'premium_monthly',
        'premium_yearly',
      ]);
      expect(state.byLogicalId('pro_lifetime'), isNull);
      expect(state.unavailableItems, isEmpty);
    });

    test('App Store 上架的商品在 App Store 查询里正常计入', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.appStore,
        storeProducts: [
          storeProduct('ios.premium.monthly'),
          storeProduct('ios.premium.yearly'),
          storeProduct('ios.pro.lifetime'),
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      expect(state.items.map((i) => i.product.id), [
        'premium_monthly',
        'premium_yearly',
        'pro_lifetime',
      ]);
      expect(state.isSelectable('pro_lifetime'), isTrue);
    });

    test('空目录归 noneAvailable（有明确语义，不是 storeUnavailable）', () {
      final state = buildPaywallState(
        catalog: ProductCatalog(const []),
        platform: StorePlatform.googlePlay,
        storeProducts: const [],
      );

      expect(state.availability, PaywallAvailability.noneAvailable);
      expect(state.items, isEmpty);
      expect(state.selectableItems, isEmpty);
      expect(state.unavailableItems, isEmpty);
      expect(state.showUnavailableNotice, isTrue);
      expect(state.showPartialNotice, isFalse);
      expect(state.byLogicalId('premium_monthly'), isNull);
      expect(state.isSelectable('premium_monthly'), isFalse);
    });

    test('本平台一个商品都没上架归 noneAvailable，items 为空', () {
      // 只有 App Store 商品，查 Play 时 expected 为空。
      final onlyAppStore = ProductCatalog([
        product('ios_only', appStoreId: 'ios.premium.monthly'),
      ]);
      final state = buildPaywallState(
        catalog: onlyAppStore,
        platform: StorePlatform.googlePlay,
        storeProducts: [storeProduct('ios.premium.monthly')],
      );

      expect(state.availability, PaywallAvailability.noneAvailable);
      expect(state.items, isEmpty);
      expect(state.showUnavailableNotice, isTrue);
      expect(state.selectableItems, isEmpty);
    });

    test('商店不可用时即使目录为空也归 storeUnavailable（查询失败优先）', () {
      final state = buildPaywallState(
        catalog: ProductCatalog(const []),
        platform: StorePlatform.googlePlay,
        storeProducts: const [],
        storeUnavailable: true,
      );

      expect(state.availability, PaywallAvailability.storeUnavailable);
      expect(state.items, isEmpty);
      expect(state.showUnavailableNotice, isTrue);
    });
  });

  group('匹配规则', () {
    test('平台商店 id 优先于逻辑 id 兜底', () {
      final catalog = ProductCatalog([
        product('premium', googlePlayId: 'premium:monthly'),
      ]);
      final state = buildPaywallState(
        catalog: catalog,
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium', title: '逻辑 id 兜底', price: '¥1'),
          storeProduct('premium:monthly', title: '商店 id 命中', price: '¥28 / 月'),
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      final item = state.byLogicalId('premium')!;
      expect(item.storeProduct?.id, 'premium:monthly');
      expect(item.storeProduct?.title, '商店 id 命中');
      expect(item.price, '¥28 / 月');
    });

    test('商店 id 查不到时按逻辑 id 兜底（简化 BillingProvider）', () {
      final catalog = ProductCatalog([
        product('premium_monthly', googlePlayId: 'premium:monthly'),
      ]);
      final state = buildPaywallState(
        catalog: catalog,
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium_monthly', title: '高级版', price: '¥28 / 月'),
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      expect(state.byLogicalId('premium_monthly')?.price, '¥28 / 月');
    });

    test('商店多返回的未知商品被忽略，不进付费墙', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          storeProduct('premium:monthly'),
          storeProduct('premium:yearly'),
          storeProduct('unknown:product', title: '不在目录里'),
          storeProduct('pro', title: '档位 id 也不在目录里'),
        ],
      );

      expect(state.availability, PaywallAvailability.available);
      expect(state.items.map((i) => i.product.id), [
        'premium_monthly',
        'premium_yearly',
      ]);
      expect(
        state.items.any((i) => i.storeProduct?.id == 'unknown:product'),
        isFalse,
      );
    });

    test('items 保持目录声明顺序', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [
          // 商店返回顺序反过来。
          storeProduct('premium:yearly'),
          storeProduct('premium:monthly'),
        ],
      );

      expect(state.items.map((i) => i.product.id), [
        'premium_monthly',
        'premium_yearly',
      ]);
    });
  });

  group('queryPaywallState', () {
    test('成功路径：向 provider 查商品并产出状态', () async {
      var queries = 0;
      final provider = _FakeBilling(
        loadProducts: () async {
          queries++;
          return [
            storeProduct('premium:monthly', title: '高级版', price: '¥28 / 月'),
            storeProduct('premium:yearly', title: '高级版', price: '¥268 / 年'),
          ];
        },
      );

      final state = await queryPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        provider: provider,
      );

      expect(queries, 1);
      expect(state.availability, PaywallAvailability.available);
      expect(state.selectableItems.length, 2);
      expect(state.byLogicalId('premium_monthly')?.price, '¥28 / 月');
      expect(state.showUnavailableNotice, isFalse);
    });

    test('查商品返回空列表归 noneAvailable', () async {
      final state = await queryPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        provider: _FakeBilling(loadProducts: () async => const []),
      );

      expect(state.availability, PaywallAvailability.noneAvailable);
      expect(state.selectableItems, isEmpty);
      expect(state.showUnavailableNotice, isTrue);
    });

    test('查询抛异常收成 storeUnavailable，不往外抛', () async {
      final state = await queryPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        provider: _FakeBilling(
          loadProducts: () async => throw StateError('无网络'),
        ),
      );

      expect(state.availability, PaywallAvailability.storeUnavailable);
      expect(state.items.length, 2);
      expect(state.items.every((i) => i.disabled), isTrue);
      expect(state.selectableItems, isEmpty);
      expect(state.showUnavailableNotice, isTrue);
    });
  });

  group('items 不可变', () {
    test('buildPaywallState 返回的 items 只读', () {
      final state = buildPaywallState(
        catalog: catalog(),
        platform: StorePlatform.googlePlay,
        storeProducts: [storeProduct('premium:monthly')],
      );

      expect(
        () => state.items.add(PaywallItem(product: state.items.first.product)),
        throwsUnsupportedError,
      );
      expect(() => state.items.clear(), throwsUnsupportedError);
      expect(state.items.length, 2);
    });

    test('构造 PaywallState 时复制传入列表，外部改动不影响状态', () {
      final source = [
        PaywallItem(
          product: product('premium_monthly', googlePlayId: 'premium:monthly'),
          storeProduct: storeProduct('premium:monthly'),
        ),
      ];
      final state = PaywallState(
        availability: PaywallAvailability.available,
        items: source,
      );

      final extra = source.first;
      source.clear();
      expect(state.items.length, 1);
      expect(() => state.items.add(extra), throwsUnsupportedError);
    });
  });
}

class _FakeBilling implements BillingProvider {
  final Future<List<Product>> Function() loadProducts;

  _FakeBilling({required this.loadProducts});

  @override
  Future<List<Product>> products() => loadProducts();

  @override
  Future<PurchaseResult> purchase(String productId) async =>
      const PurchaseFailed('测试假商店不支持购买');

  @override
  Future<PurchaseResult> restorePurchases() async =>
      const PurchaseFailed('测试假商店不支持恢复');
}
