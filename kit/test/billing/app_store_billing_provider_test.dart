import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show InAppPurchase;
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_wrappers.dart';
import 'package:kit/kit_billing.dart';
import 'package:kit_membership/membership.dart'
    show
        MembershipManager,
        MembershipStore,
        MemoryStorageBackend,
        QuotaLimit,
        QuotaPeriod,
        UsageTracker;

const _restoreSettle = Duration(milliseconds: 10);

final _planCatalog = PlanCatalog([
  const Plan(
    id: 'free',
    tier: 0,
    limits: {'ai': QuotaLimit(3, QuotaPeriod.daily)},
  ),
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

const _premiumMonthly = 'com.example.todo.premium.monthly';
const _premiumYearly = 'com.example.todo.premium.yearly';
const _proMonthly = 'com.example.todo.pro.monthly';
const _proYearly = 'com.example.todo.pro.yearly';
const _proLifetime = 'com.example.todo.pro.lifetime';

final _productCatalog = ProductCatalog([
  const StoreProduct(
    id: 'premium_monthly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.monthly,
    appStoreId: _premiumMonthly,
  ),
  const StoreProduct(
    id: 'premium_yearly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.yearly,
    appStoreId: _premiumYearly,
  ),
  const StoreProduct(
    id: 'pro_monthly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.monthly,
    appStoreId: _proMonthly,
  ),
  const StoreProduct(
    id: 'pro_yearly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.yearly,
    appStoreId: _proYearly,
  ),
  const StoreProduct(
    id: 'pro_lifetime',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.lifetime,
    appStoreId: _proLifetime,
    changeable: false,
  ),
]);

ProductDetails _details(
  String id, {
  String title = '商品',
  String price = '¥28 / 月',
  String description = '',
}) => ProductDetails(
  id: id,
  title: title,
  description: description,
  price: price,
  rawPrice: 28,
  currencyCode: 'CNY',
  currencySymbol: '¥',
);

/// StoreKit 1 风格的交易事件（带 SKPaymentTransaction，pendingCompletePurchase
/// 对非 pending 状态为真）。
PurchaseDetails _appleEvent({
  required String productId,
  required PurchaseStatus status,
  IAPError? error,
}) {
  final transactionState = switch (status) {
    PurchaseStatus.pending => SKPaymentTransactionStateWrapper.deferred,
    PurchaseStatus.purchased => SKPaymentTransactionStateWrapper.purchased,
    PurchaseStatus.restored => SKPaymentTransactionStateWrapper.restored,
    PurchaseStatus.canceled || PurchaseStatus.error =>
      SKPaymentTransactionStateWrapper.failed,
  };
  final details = AppStorePurchaseDetails(
    purchaseID: 'tx-$productId',
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: 'receipt-data',
      serverVerificationData: 'receipt-data',
      source: kIAPSource,
    ),
    transactionDate: '1700000000000',
    skPaymentTransaction: SKPaymentTransactionWrapper(
      payment: SKPaymentWrapper(productIdentifier: productId),
      transactionState: transactionState,
    ),
    status: status,
  );
  details.error = error;
  return details;
}

/// StoreKit 2 风格的交易事件（带 expirationDate）。
PurchaseDetails _sk2Event({
  required String productId,
  required PurchaseStatus status,
  String? expirationDate,
}) => SK2PurchaseDetails(
  purchaseID: 'tx-$productId',
  productID: productId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '{}',
    serverVerificationData: '{}',
    source: kIAPSource,
  ),
  transactionDate: '1700000000000',
  status: status,
  expirationDate: expirationDate,
);

/// 假平台接口 —— 只覆盖 provider 用到的 StoreKit 通道方法。
class _FakeStoreKitPlatform extends InAppPurchasePlatform {
  final StreamController<List<PurchaseDetails>> _controller =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool available = true;
  ProductDetailsResponse? queryResponse;
  Set<String>? lastQueryIds;
  bool buyResult = true;
  List<PurchaseDetails>? buyEvents;
  List<PurchaseDetails>? restoreEvents;
  final List<PurchaseParam> buyCalls = [];
  final List<PurchaseDetails> completed = [];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    lastQueryIds = identifiers;
    return queryResponse ??
        ProductDetailsResponse(
          productDetails: const [],
          notFoundIDs: identifiers.toList(),
        );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyCalls.add(purchaseParam);
    final events = buyEvents;
    if (events != null) {
      scheduleMicrotask(() => _controller.add(events));
    }
    return buyResult;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    final events = restoreEvents ?? const <PurchaseDetails>[];
    scheduleMicrotask(() => _controller.add(events));
  }

  void emit(List<PurchaseDetails> events) => _controller.add(events);

  Future<void> close() => _controller.close();
}

void main() {
  late _FakeStoreKitPlatform fake;

  AppStoreBillingProvider newProvider({
    TargetPlatform platform = TargetPlatform.iOS,
  }) {
    return AppStoreBillingProvider(
      catalog: _productCatalog,
      planCatalog: _planCatalog,
      platform: platform,
      restoreSettle: _restoreSettle,
    );
  }

  MembershipManager newManager() => MembershipManager(
    catalog: _planCatalog,
    store: MembershipStore(MemoryStorageBackend()),
    usage: UsageTracker(MemoryStorageBackend()),
    productCatalog: _productCatalog,
    platform: StorePlatform.appStore,
  );

  setUp(() {
    // 先让 InAppPurchase 单例完成初始化（按平台注册实现），再用假平台替换；
    // 之后 provider 走的就是假通道，不会碰真实 StoreKit 平台通道。
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
    fake = _FakeStoreKitPlatform();
    InAppPurchasePlatform.instance = fake;
  });

  tearDown(() async {
    await fake.close();
  });

  group('AppStoreBillingProvider', () {
    test('查价：按目录 appStore 商品 id 查询，查不到的缺席且不报错', () async {
      fake.queryResponse = ProductDetailsResponse(
        productDetails: [
          _details(_premiumMonthly, title: '高级版', price: '¥28 / 月'),
          _details(_proLifetime, title: '专业版', price: '¥1298 买断'),
        ],
        notFoundIDs: [
          _premiumYearly,
          _proMonthly,
          _proYearly,
        ],
      );
      final provider = newProvider();

      final products = await provider.products();

      expect(provider.isSupported, isTrue);
      expect(fake.lastQueryIds, {
        _premiumMonthly,
        _premiumYearly,
        _proMonthly,
        _proYearly,
        _proLifetime,
      });
      expect(products.map((p) => p.id), [_premiumMonthly, _proLifetime]);
      expect(products.first.price, '¥28 / 月');
      expect(products.last.title, '专业版');
    });

    test('查价：商店报错或不可用时抛异常（上层归 storeUnavailable）', () async {
      fake.queryResponse = ProductDetailsResponse(
        productDetails: const [],
        notFoundIDs: const [],
        error: IAPError(source: kIAPSource, code: 'network', message: '无网络'),
      );
      final provider = newProvider();
      await expectLater(provider.products(), throwsA(isA<StateError>()));

      fake
        ..available = false
        ..queryResponse = null;
      await expectLater(provider.products(), throwsA(isA<StateError>()));
    });

    test('非 iOS / macOS 平台：构造不崩，查价抛明确错误，购买/恢复返回失败', () async {
      final provider = newProvider(platform: TargetPlatform.android);

      expect(provider.isSupported, isFalse);
      await expectLater(provider.products(), throwsA(isA<UnsupportedError>()));
      expect(await provider.purchase('premium_monthly'), isA<PurchaseFailed>());
      expect(await provider.restorePurchases(), isA<PurchaseFailed>());
      expect(newProvider(platform: TargetPlatform.macOS).isSupported, isTrue);
    });

    test('购买成功：调 completePurchase 确认交易，返回商店商品 id', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_premiumMonthly, price: '¥28 / 月')],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(
            productId: _premiumMonthly,
            status: PurchaseStatus.purchased,
          ),
        ];
      final provider = newProvider();

      final result = await provider.purchase('premium_monthly');

      expect(result, isA<PurchaseSuccess>());
      final success = result as PurchaseSuccess;
      expect(success.productId, _premiumMonthly);
      expect(success.verified, isTrue);
      expect(fake.completed, hasLength(1));
      expect(fake.completed.single.productID, _premiumMonthly);
      final param = fake.buyCalls.single as AppStorePurchaseParam;
      expect(param.productDetails.id, _premiumMonthly);
    });

    test('购买订阅（StoreKit 2）：透传交易到期时间', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_proYearly)],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _sk2Event(
            productId: _proYearly,
            status: PurchaseStatus.purchased,
            expirationDate: '1900000000000',
          ),
        ];
      final provider = newProvider();

      final result = await provider.purchase('pro_yearly');

      expect(result, isA<PurchaseSuccess>());
      final success = result as PurchaseSuccess;
      expect(success.productId, _proYearly);
      expect(success.expiresAt, 1900000000000);
      expect(fake.completed, hasLength(1));
    });

    test('购买终身版：非消耗型购买成功、无到期时间', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_proLifetime, price: '¥1298 买断')],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(
            productId: _proLifetime,
            status: PurchaseStatus.purchased,
          ),
        ];
      final provider = newProvider();

      final result = await provider.purchase('pro_lifetime');

      expect(result, isA<PurchaseSuccess>());
      expect((result as PurchaseSuccess).expiresAt, isNull);
      expect(fake.completed.single.productID, _proLifetime);
    });

    test('pending：返回处理中，不激活权益、不确认交易', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_premiumMonthly)],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(
            productId: _premiumMonthly,
            status: PurchaseStatus.pending,
          ),
        ];
      final provider = newProvider();
      final manager = newManager();

      final result = await manager.purchase(provider, 'premium_monthly');

      expect(result, isA<PurchasePending>());
      expect(manager.plan.id, 'free');
      expect(fake.completed, isEmpty);
    });

    test('取消映射为 PurchaseCancelled，不开会员，并 finish 交易', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_premiumMonthly)],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(productId: '', status: PurchaseStatus.canceled),
        ];
      final provider = newProvider();
      final manager = newManager();

      final result = await manager.purchase(provider, 'premium_monthly');

      expect(result, isA<PurchaseCancelled>());
      expect(manager.plan.id, 'free');
      // StoreKit 的失败 / 取消交易也要 finish，否则下次启动会重复投递。
      expect(fake.completed, hasLength(1));
    });

    test('错误映射为 PurchaseFailed，原因取商店错误信息', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details(_premiumMonthly)],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(
            productId: '',
            status: PurchaseStatus.error,
            error: IAPError(
              source: kIAPSource,
              code: 'payment_declined',
              message: '支付被拒绝',
            ),
          ),
        ];
      final provider = newProvider();
      final manager = newManager();

      final result = await manager.purchase(provider, 'premium_monthly');

      expect(result, isA<PurchaseFailed>());
      expect((result as PurchaseFailed).reason, '支付被拒绝');
      expect(manager.plan.id, 'free');
      expect(fake.completed, hasLength(1));
    });

    test('降级：订阅组内降级走 StoreKit 下周期生效，不删除当前订阅', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [
            _details(_premiumMonthly),
            _details(_proYearly),
          ],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _appleEvent(
            productId: _premiumMonthly,
            status: PurchaseStatus.purchased,
          ),
        ];
      final provider = newProvider();

      // 先让 provider 跟踪一条已持有的专业年付订阅。
      fake.emit([
        _appleEvent(productId: _proYearly, status: PurchaseStatus.purchased),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final result = await provider.purchase('premium_monthly');

      expect(result, isA<PurchaseSuccess>());
      // 当前周期仍是专业年付（高级月付下个续订日才生效）：再次买高级月付
      // 仍按「降级」处理而不是被当成已拥有，说明旧订阅没被移除。
      final again = await provider.purchase('premium_monthly');
      expect(again, isA<PurchaseSuccess>());
      expect(fake.buyCalls, hasLength(2));
    });

    test('同商品重复购买：被策略拦下，不发起商店购买', () async {
      fake.queryResponse = ProductDetailsResponse(
        productDetails: [_details(_premiumMonthly)],
        notFoundIDs: const [],
      );
      final provider = newProvider();
      fake.emit([
        _appleEvent(productId: _premiumMonthly, status: PurchaseStatus.purchased),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final result = await provider.purchase('premium_monthly');

      expect(result, isA<PurchaseFailed>());
      expect((result as PurchaseFailed).reason, '当前已拥有该商品');
      expect(fake.buyCalls, isEmpty);
    });

    test('恢复购买：所有交易喂权益解析层，取最高档返回', () async {
      fake.restoreEvents = [
        _appleEvent(productId: _premiumMonthly, status: PurchaseStatus.restored),
        _appleEvent(productId: _proYearly, status: PurchaseStatus.restored),
        _appleEvent(productId: 'unknown.sku', status: PurchaseStatus.restored),
      ];
      final provider = newProvider();

      final result = await provider.restorePurchases();

      expect(result, isA<PurchaseSuccess>());
      expect((result as PurchaseSuccess).productId, _proYearly);
      expect(fake.completed, hasLength(3));
    });

    test('恢复购买：一条都没有时返回失败', () async {
      fake.restoreEvents = const [];
      final provider = newProvider();

      final result = await provider.restorePurchases();

      expect(result, isA<PurchaseFailed>());
    });

    test('订阅管理页 URL 指向 App Store 账号订阅页', () {
      final provider = newProvider();

      final uri = provider.subscriptionManagementUri(
        productId: 'premium_monthly',
      );

      expect(uri.host, 'apps.apple.com');
      expect(uri.path, '/account/subscriptions');
      expect(appStoreSubscriptionManagementUri(), uri);
    });
  });
}
