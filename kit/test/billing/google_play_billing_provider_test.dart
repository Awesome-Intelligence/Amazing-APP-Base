import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show InAppPurchase;
import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show PurchaseStateWrapper, PurchaseWrapper, ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:kit/kit_billing.dart';
import 'package:kit_membership/membership.dart'
    show
        MembershipManager,
        MembershipStore,
        MemoryStorageBackend,
        QuotaLimit,
        QuotaPeriod,
        UsageTracker;

const _packageName = 'com.example.test';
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

final _productCatalog = ProductCatalog([
  const StoreProduct(
    id: 'premium_monthly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.monthly,
    googlePlayId: 'premium:monthly',
  ),
  const StoreProduct(
    id: 'premium_yearly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.yearly,
    googlePlayId: 'premium:yearly',
  ),
  const StoreProduct(
    id: 'pro_monthly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.monthly,
    googlePlayId: 'pro:monthly',
  ),
  const StoreProduct(
    id: 'pro_yearly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.yearly,
    googlePlayId: 'pro:yearly',
  ),
  const StoreProduct(
    id: 'pro_lifetime',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.lifetime,
    googlePlayId: 'pro_lifetime',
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
);

PurchaseDetails _event({
  required String productId,
  required PurchaseStatus status,
  String token = 'token',
  IAPError? error,
}) {
  final details = PurchaseDetails(
    purchaseID: 'order-$productId',
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: '',
      serverVerificationData: token,
      source: 'google_play',
    ),
    transactionDate: '1700000000000',
    status: status,
  );
  details.error = error;
  details.pendingCompletePurchase = status == PurchaseStatus.purchased;
  return details;
}

GooglePlayPurchaseDetails _googlePurchase({
  required String productId,
  required String token,
  PurchaseStatus status = PurchaseStatus.purchased,
  bool acknowledged = false,
}) {
  return GooglePlayPurchaseDetails(
    purchaseID: 'order-$token',
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: '{}',
      serverVerificationData: token,
      source: kIAPSource,
    ),
    transactionDate: '1700000000000',
    billingClientPurchase: PurchaseWrapper(
      orderId: 'order-$token',
      packageName: _packageName,
      purchaseTime: 1700000000000,
      purchaseToken: token,
      signature: '',
      products: [productId],
      isAutoRenewing: true,
      originalJson: '{}',
      isAcknowledged: acknowledged,
      purchaseState: PurchaseStateWrapper.purchased,
    ),
    status: status,
  );
}

/// 官方平台接口的假实现 —— 只覆盖 provider 用到的通道方法。
class _FakePlayPlatform extends InAppPurchasePlatform {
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
  late _FakePlayPlatform fake;

  GooglePlayBillingProvider newProvider({
    TargetPlatform platform = TargetPlatform.android,
    String packageName = _packageName,
  }) {
    return GooglePlayBillingProvider(
      catalog: _productCatalog,
      planCatalog: _planCatalog,
      packageName: packageName,
      platform: platform,
      restoreSettle: _restoreSettle,
    );
  }

  MembershipManager newManager() => MembershipManager(
    catalog: _planCatalog,
    store: MembershipStore(MemoryStorageBackend()),
    usage: UsageTracker(MemoryStorageBackend()),
    productCatalog: _productCatalog,
    platform: StorePlatform.googlePlay,
  );

  setUp(() {
    // 先让 InAppPurchase 单例完成初始化（它会按平台注册实现）；用 linux
    // 临时绕开 Android / StoreKit 注册，再把平台接口替换成假实现 ——
    // 之后 provider 走的就是假通道，不会碰平台通道。
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
    fake = _FakePlayPlatform();
    InAppPurchasePlatform.instance = fake;
  });

  tearDown(() async {
    await fake.close();
  });

  group('GooglePlayBillingProvider', () {
    test('查价：按订阅产品 id 查询，查不到的商品缺席且不报错', () async {
      fake.queryResponse = ProductDetailsResponse(
        productDetails: [
          _details('premium:monthly', title: '高级版', price: '¥28 / 月'),
          _details('pro_lifetime', title: '专业版', price: '¥1298 买断'),
        ],
        notFoundIDs: ['premium', 'pro', 'pro:yearly'],
      );
      final provider = newProvider();

      final products = await provider.products();

      expect(provider.isSupported, isTrue);
      expect(fake.lastQueryIds, {'premium', 'pro', 'pro_lifetime'});
      expect(products.map((p) => p.id), ['premium:monthly', 'pro_lifetime']);
      expect(products.first.price, '¥28 / 月');
      expect(products.last.title, '专业版');
    });

    test('查价：商店报错或不可用时抛异常（上层归 storeUnavailable）', () async {
      fake.queryResponse = ProductDetailsResponse(
        productDetails: const [],
        notFoundIDs: const [],
        error: IAPError(source: 'google_play', code: 'network', message: '无网络'),
      );
      final provider = newProvider();
      await expectLater(provider.products(), throwsA(isA<StateError>()));

      fake
        ..available = false
        ..queryResponse = null;
      await expectLater(provider.products(), throwsA(isA<StateError>()));
    });

    test('非 Android 平台：构造不崩，查价抛明确错误，购买/恢复返回失败', () async {
      final provider = newProvider(platform: TargetPlatform.iOS);

      expect(provider.isSupported, isFalse);
      await expectLater(provider.products(), throwsA(isA<UnsupportedError>()));
      expect(await provider.purchase('premium_monthly'), isA<PurchaseFailed>());
      expect(await provider.restorePurchases(), isA<PurchaseFailed>());
    });

    test('购买成功：调 completePurchase 确认发货，返回商店商品 id', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details('premium:monthly', price: '¥28 / 月')],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _event(
            productId: 'premium:monthly',
            status: PurchaseStatus.purchased,
            token: 'tok-1',
          ),
        ];
      final provider = newProvider();

      final result = await provider.purchase('premium_monthly');

      expect(result, isA<PurchaseSuccess>());
      final success = result as PurchaseSuccess;
      expect(success.productId, 'premium:monthly');
      expect(success.verified, isTrue);
      expect(fake.completed, hasLength(1));
      expect(fake.completed.single.productID, 'premium:monthly');
      final param = fake.buyCalls.single as GooglePlayPurchaseParam;
      expect(param.changeSubscriptionParam, isNull);
    });

    test('pending：返回处理中，不激活权益、不确认发货', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details('premium:monthly')],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _event(productId: 'premium:monthly', status: PurchaseStatus.pending),
        ];
      final provider = newProvider();
      final manager = newManager();

      final result = await manager.purchase(provider, 'premium_monthly');

      expect(result, isA<PurchasePending>());
      expect(manager.plan.id, 'free');
      expect(fake.completed, isEmpty);
    });

    test('取消映射为 PurchaseCancelled，不开会员', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details('premium:monthly')],
          notFoundIDs: const [],
        )
        ..buyEvents = [_event(productId: '', status: PurchaseStatus.canceled)];
      final provider = newProvider();
      final manager = newManager();

      final result = await manager.purchase(provider, 'premium_monthly');

      expect(result, isA<PurchaseCancelled>());
      expect(manager.plan.id, 'free');
      expect(fake.completed, isEmpty);
    });

    test('错误映射为 PurchaseFailed，原因取商店错误信息', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [_details('premium:monthly')],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _event(
            productId: '',
            status: PurchaseStatus.error,
            error: IAPError(
              source: 'google_play',
              code: 'card_declined',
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
      expect(fake.completed, isEmpty);
    });

    test('升档：只传新 API 的 replacementMode 一套替换参数', () async {
      fake
        ..queryResponse = ProductDetailsResponse(
          productDetails: [
            _details('premium:monthly'),
            _details('pro:monthly'),
          ],
          notFoundIDs: const [],
        )
        ..buyEvents = [
          _event(
            productId: 'pro:monthly',
            status: PurchaseStatus.purchased,
            token: 'tok-new',
          ),
        ];

      final provider = newProvider();

      // 先让 provider 跟踪一条已持有的高级月付订阅（模拟上次购买已到账）。
      fake.emit([
        _googlePurchase(productId: 'premium:monthly', token: 'old-token'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final result = await provider.purchase('pro_monthly');

      expect(result, isA<PurchaseSuccess>());
      final param = fake.buyCalls.single as GooglePlayPurchaseParam;
      final change = param.changeSubscriptionParam;
      expect(change, isNotNull);
      // 只设置 replacementMode（新 API），不碰旧 prorationMode（旧版同传会抛异常）。
      expect(change!.replacementMode, ReplacementMode.chargeProratedPrice);
      expect(change.oldPurchaseDetails.productID, 'premium:monthly');
      expect(
        change.oldPurchaseDetails.verificationData.serverVerificationData,
        'old-token',
      );
    });

    test('恢复购买：所有回执喂权益解析层，取最高档返回', () async {
      fake.restoreEvents = [
        _event(
          productId: 'premium:monthly',
          status: PurchaseStatus.restored,
          token: 'tok-a',
        ),
        _event(
          productId: 'pro:yearly',
          status: PurchaseStatus.restored,
          token: 'tok-b',
        ),
        _event(
          productId: 'unknown:sku',
          status: PurchaseStatus.restored,
          token: 'tok-c',
        ),
      ];
      final provider = newProvider();

      final result = await provider.restorePurchases();

      expect(result, isA<PurchaseSuccess>());
      expect((result as PurchaseSuccess).productId, 'pro:yearly');
      expect(fake.completed, hasLength(3));
    });

    test('恢复购买：一条都没有时返回失败', () async {
      fake.restoreEvents = const [];
      final provider = newProvider();

      final result = await provider.restorePurchases();

      expect(result, isA<PurchaseFailed>());
    });

    test('订阅管理页 URL 按包名构造，sku 去掉 basePlan', () {
      final provider = newProvider(packageName: 'com.foo.app');

      final uri = provider.subscriptionManagementUri(
        productId: 'premium_monthly',
      );

      expect(uri.host, 'play.google.com');
      expect(uri.path, '/store/account/subscriptions');
      expect(uri.queryParameters['package'], 'com.foo.app');
      expect(uri.queryParameters['sku'], 'premium');

      final withoutSku = googlePlaySubscriptionManagementUri(
        packageName: 'com.bar.app',
      );
      expect(withoutSku.queryParameters['package'], 'com.bar.app');
      expect(withoutSku.queryParameters.containsKey('sku'), isFalse);
    });
  });
}
