import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:kit_membership/membership.dart';

/// 回执校验钩子 —— 真接入时要换成服务端验签（Play Developer API / 自有网关）。
///
/// 不注入时默认信任商店本地回调（`purchased` / `restored`）；这只能当 S2 的
/// 本地通道基线，生产环境必须注入，否则无法防伪造回执。
typedef PurchaseReceiptVerifier = Future<bool> Function(
  PurchaseDetails purchase,
);

/// Google Play 的真支付通道 —— 用官方 `in_app_purchase` 插件实现
/// [BillingProvider]。
///
/// 为什么放在 `kit` 的 Flutter 层（`package:kit/kit_billing.dart`）而不是
/// `kit-membership`：Play Billing 是平台插件，`kit-membership` 必须保持纯 Dart
/// 零依赖（Web / 小程序工具链要能编）；底座把平台适配放在 Flutter 层，
/// app 只注入商品目录与包名。S3 的 StoreKit 实现并列放在这里。
///
/// 这个 provider 只负责跟商店通道打交道；商品 id ↔ 逻辑商品 ↔ 档位仍由
/// `kit_membership` 的 [ProductCatalog] 与 [resolveEntitlement] 负责。
class GooglePlayBillingProvider implements BillingProvider {
  /// 商品目录（按 [StorePlatform.googlePlay] 查商店 id）。
  final ProductCatalog catalog;

  /// 档位表 —— 恢复购买时把多条商店状态喂给 [resolveEntitlement] 选最高档。
  final PlanCatalog planCatalog;

  /// 应用包名（管理订阅页 URL 用，按 app 参数化，不写死）。
  final String packageName;

  final InAppPurchase? _injectedIap;
  final PurchaseReceiptVerifier? _verifyReceipt;
  final TargetPlatform _platform;
  final Duration _restoreSettle;
  final int Function() _now;

  InAppPurchase? _resolvedIap;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  /// 当前商店返回的持有购买：商店商品 id → 最近一条 PurchaseDetails。
  final Map<String, PurchaseDetails> _active = <String, PurchaseDetails>{};

  /// 最近一次查价拿到的 ProductDetails：完整商店 id → 详情（购买时取 offerToken）。
  final Map<String, ProductDetails> _detailsByStoreId =
      <String, ProductDetails>{};

  _PendingPurchase? _pending;
  bool _restoring = false;
  Timer? _restoreTimer;
  Completer<PurchaseResult>? _restoreCompleter;
  bool _disposed = false;

  GooglePlayBillingProvider({
    required this.catalog,
    required this.planCatalog,
    required this.packageName,
    InAppPurchase? iap,
    PurchaseReceiptVerifier? verifyReceipt,
    TargetPlatform? platform,
    Duration restoreSettle = const Duration(milliseconds: 300),
    int Function()? now,
  }) : assert(packageName != ''),
       _injectedIap = iap,
       _verifyReceipt = verifyReceipt,
       _platform = platform ?? defaultTargetPlatform,
       _restoreSettle = restoreSettle,
       _now = now ?? _systemNow {
    // 插件要求尽早订阅 purchaseStream，否则会漏掉上次会话未确认的发货。
    // 非 Android 平台不碰插件（`InAppPurchase.instance` 会按平台注册实现）。
    if (_isAndroid) {
      _purchaseSubscription = _iap.purchaseStream.listen((updates) {
        unawaited(_onPurchaseUpdates(updates));
      });
    }
  }

  /// 当前平台是否是 Android（非 Android 上各入口降级为不可用，不崩）。
  bool get isSupported => _isAndroid;

  bool get _isAndroid => _platform == TargetPlatform.android;

  InAppPurchase get _iap =>
      _resolvedIap ??= _injectedIap ?? InAppPurchase.instance;

  /// 查 Google Play 本地化商品。
  ///
  /// 查不到的商品（`notFoundIDs`）**不报错**，直接从结果缺席 —— 付费墙四态
  /// 靠「返回了哪些」区分 `partial` / `noneAvailable`。只有商店自身报错
  /// （无网络 / 服务不可用）才抛异常，交给 `queryPaywallState` 归成
  /// `storeUnavailable`。
  @override
  Future<List<Product>> products() async {
    _ensureAndroid();
    final detailsById = await _queryProductDetails();
    final result = <Product>[];
    for (final product in catalog.productsFor(StorePlatform.googlePlay)) {
      final storeId = product.googlePlayId;
      if (storeId == null) continue;
      final details = detailsById[storeId];
      if (details == null) continue;
      result.add(
        Product(
          id: storeId,
          title: details.title,
          price: details.price,
          description: details.description,
        ),
      );
    }
    return result;
  }

  /// 发起购买。
  ///
  /// 目录里只有订阅（月 / 年）和终身买断，两者在 Play 都是非消耗型商品：
  /// 订阅由 base plan 自动续订，终身是一次性 `inapp` 商品，都走
  /// `buyNonConsumable`；消耗型商品不进会员目录。
  ///
  /// 已有订阅时按 `planChangeStrategy` 的矩阵决定替换模式，只传新 API 的
  /// `replacementMode`（配 `oldPurchaseDetails` 里的 purchaseToken）。
  /// **新旧两套替换参数不能同传**：旧 `prorationMode` 与新 `replacementMode`
  /// 同时设置会让 Play 抛 `IllegalArgumentException`，升级直接失败。
  @override
  Future<PurchaseResult> purchase(String productId) async {
    if (!_isAndroid) {
      return const PurchaseFailed('Google Play 支付仅支持 Android');
    }
    if (_pending != null) {
      return const PurchaseFailed('已有一笔购买正在处理中');
    }
    if (_restoring) {
      return const PurchaseFailed('正在恢复购买，请稍候再试');
    }

    final product = _resolveProduct(productId);
    if (product == null) {
      return PurchaseFailed('商品目录里找不到：$productId');
    }
    final storeId = product.googlePlayId;
    if (storeId == null) {
      return PurchaseFailed('该商品未在 Google Play 上架：${product.id}');
    }

    var details = _detailsByStoreId[storeId];
    if (details == null) {
      try {
        final mapped = await _queryProductDetails();
        details = mapped[storeId];
      } catch (error) {
        return PurchaseFailed('查询商品失败：$error');
      }
    }
    if (details == null) {
      return PurchaseFailed('Google Play 查不到商品：$storeId');
    }

    final current = _currentEntitlement();
    final strategy = planChangeStrategy(
      current: current.product,
      target: product,
    );
    if (!strategy.allowed) {
      return PurchaseFailed(_blockerReason(strategy.blocker));
    }

    ChangeSubscriptionParam? changeSubscriptionParam;
    final replacementMode = strategy.playReplacementMode;
    if (replacementMode != null) {
      final oldProduct = current.product;
      final oldDetails = oldProduct == null
          ? null
          : _oldPurchaseDetails(oldProduct);
      if (oldDetails == null) {
        return const PurchaseFailed('缺少当前订阅凭据，无法变更订阅');
      }
      changeSubscriptionParam = ChangeSubscriptionParam(
        oldPurchaseDetails: oldDetails,
        replacementMode: _mapReplacementMode(replacementMode),
      );
    }

    final param = GooglePlayPurchaseParam(
      productDetails: details,
      changeSubscriptionParam: changeSubscriptionParam,
    );

    final pending = _PendingPurchase(
      storeId: storeId,
      replacesStoreId: replacementMode == null
          ? null
          : current.product?.googlePlayId,
    );
    _pending = pending;

    bool started;
    try {
      started = await _iap.buyNonConsumable(purchaseParam: param);
    } catch (error) {
      _clearPending(pending);
      return PurchaseFailed('发起购买失败：$error');
    }
    if (!started) {
      _clearPending(pending);
      return const PurchaseFailed('Google Play 拒绝发起购买');
    }
    return pending.completer.future;
  }

  /// 恢复购买：清空本地已跟踪状态，让 Play 重新返回当前持有的购买，
  /// 全部走完后再喂给 [resolveEntitlement] 选出有效档位。
  ///
  /// 商店插件不提供「恢复结束」回调（Android 一次推一批、iOS 逐条推），
  /// 这里用 `_restoreSettle` 做短暂去抖：最后一条 restored 之后静默一小段
  /// 再结算；没有任何 restored 也按失败「没有可恢复的购买」返回。
  @override
  Future<PurchaseResult> restorePurchases() async {
    if (!_isAndroid) {
      return const PurchaseFailed('Google Play 支付仅支持 Android');
    }
    if (_pending != null) {
      return const PurchaseFailed('已有一笔购买正在处理中');
    }
    if (_restoring) {
      return const PurchaseFailed('正在恢复购买，请稍候');
    }

    _restoring = true;
    _active.clear();
    final completer = Completer<PurchaseResult>();
    _restoreCompleter = completer;
    try {
      await _iap.restorePurchases();
    } catch (error) {
      _finishRestore(PurchaseFailed('恢复购买失败：$error'));
      return completer.future;
    }

    _restoreTimer?.cancel();
    _restoreTimer = Timer(_restoreSettle, () {
      _finishRestore(_resultFromActive());
    });
    return completer.future;
  }

  /// 跳 Google Play「订阅管理」页的 URL（用本 provider 的包名）。
  ///
  /// [productId] 可传逻辑商品 id 或商店商品 id；Play 的 `sku` 参数用订阅
  /// 产品 id（不含 `:basePlanId`）。
  Uri subscriptionManagementUri({String? productId}) {
    String? sku;
    if (productId != null && productId.isNotEmpty) {
      final product = _resolveProduct(productId);
      final storeId = product?.googlePlayId ?? productId;
      final colon = storeId.indexOf(':');
      sku = colon == -1 ? storeId : storeId.substring(0, colon);
    }
    return googlePlaySubscriptionManagementUri(
      packageName: packageName,
      sku: sku,
    );
  }

  /// 释放流订阅与挂起的请求（app 退出 / 页面销毁时调用）。
  Future<void> dispose() async {
    _disposed = true;
    _restoreTimer?.cancel();
    _restoreTimer = null;
    await _purchaseSubscription?.cancel();
    _purchaseSubscription = null;

    final pending = _pending;
    _pending = null;
    if (pending != null && !pending.completer.isCompleted) {
      pending.completer.complete(const PurchaseFailed('已关闭支付通道'));
    }
    _finishRestore(const PurchaseFailed('已关闭支付通道'));
  }

  Future<Map<String, ProductDetails>> _queryProductDetails() async {
    final identifiers = _queryProductIds;
    if (identifiers.isEmpty) return <String, ProductDetails>{};

    if (!await _iap.isAvailable()) {
      throw StateError('Google Play 商店当前不可用');
    }
    final response = await _iap.queryProductDetails(identifiers);
    final error = response.error;
    if (error != null) {
      final message = error.message.trim().isNotEmpty
          ? error.message
          : (error.code.trim().isNotEmpty ? error.code : '未知错误');
      throw StateError('Google Play 查询商品失败：$message');
    }

    final mapped = _mapProductDetails(response.productDetails);
    _detailsByStoreId
      ..clear()
      ..addAll(mapped);
    return mapped;
  }

  /// 查价时传给 Play 的 id：订阅用产品 id（去掉 `:basePlanId`），
  /// 一次性商品用完整商品 id。Play 不认识 `订阅id:basePlanId` 作为查询入参。
  Set<String> get _queryProductIds {
    final ids = <String>{};
    for (final product in catalog.productsFor(StorePlatform.googlePlay)) {
      final storeId = product.googlePlayId!;
      final colon = storeId.indexOf(':');
      ids.add(colon == -1 ? storeId : storeId.substring(0, colon));
    }
    return ids;
  }

  Map<String, ProductDetails> _mapProductDetails(Iterable<ProductDetails> raw) {
    final mapped = <String, ProductDetails>{};
    for (final pd in raw) {
      final fullId = _fullStoreId(pd);
      if (fullId == null) continue;
      if (catalog.byStoreId(StorePlatform.googlePlay, fullId) == null) {
        continue; // 目录里没声明的商品忽略
      }
      final existing = mapped[fullId];
      // 同一 base plan 可能有多个 offer（优惠价 / 基础价），付费墙展示基础价。
      if (existing == null || (!_isBaseOffer(existing) && _isBaseOffer(pd))) {
        mapped[fullId] = pd;
      }
    }
    return mapped;
  }

  /// 把插件返回的 ProductDetails 还原成目录里的完整商店 id
  /// （`订阅id:basePlanId` 或一次性商品 id）。
  String? _fullStoreId(ProductDetails pd) {
    if (pd is GooglePlayProductDetails) {
      final index = pd.subscriptionIndex;
      if (index == null) return pd.id;
      final offers = pd.productDetails.subscriptionOfferDetails;
      if (offers == null || index >= offers.length) return null;
      return '${pd.id}:${offers[index].basePlanId}';
    }
    if (catalog.byStoreId(StorePlatform.googlePlay, pd.id) != null) {
      return pd.id;
    }
    // 简化假平台只回订阅产品 id 时，若该订阅只有一个 base plan 可以唯一对上；
    // 多个 base plan（月 / 年）不能猜，留给上层按缺失处理。
    final matches = [
      for (final p in catalog.productsFor(StorePlatform.googlePlay))
        if (p.googlePlayId!.startsWith('${pd.id}:')) p.googlePlayId!,
    ];
    return matches.length == 1 ? matches.single : null;
  }

  bool _isBaseOffer(ProductDetails pd) {
    if (pd is! GooglePlayProductDetails) return true;
    final index = pd.subscriptionIndex;
    if (index == null) return true;
    final offers = pd.productDetails.subscriptionOfferDetails;
    if (offers == null || index >= offers.length) return false;
    return offers[index].offerId == null;
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> updates) async {
    if (_disposed) return;
    for (final details in updates) {
      await _handlePurchaseDetails(details);
    }
  }

  Future<void> _handlePurchaseDetails(PurchaseDetails details) async {
    switch (details.status) {
      case PurchaseStatus.pending:
        // 待处理（现金支付 / 家长确认等）：不激活权益，也不确认发货；
        // Play 会在用户完成付款后再推一条 purchased。
        _completePendingIfMatched(details, const PurchasePending());
        return;
      case PurchaseStatus.canceled:
        _completePendingIfMatched(details, const PurchaseCancelled());
        if (_restoring) {
          _finishRestore(const PurchaseFailed('恢复购买已取消'));
        }
        return;
      case PurchaseStatus.error:
        final reason = _errorReason(details);
        _completePendingIfMatched(details, PurchaseFailed(reason));
        if (_restoring) {
          _finishRestore(PurchaseFailed(reason));
        }
        return;
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        final verified = await _verify(details);
        if (!verified) {
          _completePendingIfMatched(details, const PurchaseFailed('购买回执未通过校验'));
          // 未验签不确认发货：Play 会自动退款撤销，避免白送权益。
          return;
        }
        try {
          // 确认发货：不调 completePurchase，Play 3 天后自动退款并撤销购买。
          // Android 实现里已确认过的购买会直接返回成功，重复调用安全。
          await _iap.completePurchase(details);
        } catch (error) {
          _completePendingIfMatched(details, PurchaseFailed('确认发货失败：$error'));
          return;
        }

        final storeId = _resolveStoreIdForDetails(details);
        _active[storeId] = details;
        if (_restoring && details.status == PurchaseStatus.restored) {
          _restoreTimer?.cancel();
          _restoreTimer = Timer(_restoreSettle, () {
            _finishRestore(_resultFromActive());
          });
        }

        final pending = _pending;
        if (pending != null && _matchesPending(details)) {
          if (pending.replacesStoreId != null &&
              pending.replacesStoreId != storeId) {
            // Play 订阅替换成功后旧订阅立即失效，别让旧购买继续占着权益。
            _active.remove(pending.replacesStoreId);
          }
          _clearPending(pending);
          if (!pending.completer.isCompleted) {
            pending.completer.complete(
              PurchaseSuccess(
                productId: storeId,
                expiresAt: _expiresAtFor(storeId),
                verified: true,
              ),
            );
          }
        }
        return;
    }
  }

  void _completePendingIfMatched(
    PurchaseDetails details,
    PurchaseResult result,
  ) {
    final pending = _pending;
    if (pending == null || !_matchesPending(details)) return;
    _clearPending(pending);
    if (!pending.completer.isCompleted) {
      pending.completer.complete(result);
    }
  }

  void _clearPending(_PendingPurchase pending) {
    if (identical(_pending, pending)) _pending = null;
  }

  bool _matchesPending(PurchaseDetails details) {
    final pending = _pending;
    if (pending == null) return false;
    // Play 在用户取消 / 出错且没有购买对象时，回调里的 productID 可能是空串。
    if (details.productID.isEmpty) return true;
    if (details.productID == pending.storeId) return true;
    final colon = pending.storeId.indexOf(':');
    return colon != -1 &&
        details.productID == pending.storeId.substring(0, colon);
  }

  String _resolveStoreIdForDetails(PurchaseDetails details) {
    final raw = details.productID;
    final pending = _pending;
    if (pending != null && raw.isNotEmpty && _matchesPending(details)) {
      return pending.storeId;
    }
    if (catalog.byStoreId(StorePlatform.googlePlay, raw) != null) {
      return raw;
    }
    // Play 的 purchase.products 只带订阅产品 id，不带 base plan；优先从
    // 回执 JSON 找 basePlanId，找不到时若目录里该订阅只有一个 base plan 则唯一匹配。
    final basePlan = _basePlanFromJson(
      details.verificationData.localVerificationData,
    );
    if (basePlan != null) {
      final candidate = '$raw:$basePlan';
      if (catalog.byStoreId(StorePlatform.googlePlay, candidate) != null) {
        return candidate;
      }
    }
    final matches = [
      for (final p in catalog.productsFor(StorePlatform.googlePlay))
        if (p.googlePlayId!.startsWith('$raw:')) p.googlePlayId!,
    ];
    return matches.length == 1 ? matches.single : raw;
  }

  String? _basePlanFromJson(String raw) {
    if (raw.isEmpty) return null;
    final match = RegExp(r'"basePlanId"\s*:\s*"([^"]+)"').firstMatch(raw);
    return match?.group(1);
  }

  EffectiveEntitlement _currentEntitlement() {
    final purchases = <StorePurchase>[
      for (final entry in _active.entries)
        StorePurchase(
          productId: entry.key,
          status: StorePurchaseStatus.active,
          expiresAt: _expiresAtFor(entry.key),
          autoRenewing: _autoRenewing(entry.value),
        ),
    ];
    return resolveEntitlement(
      purchases: purchases,
      productCatalog: catalog,
      planCatalog: planCatalog,
      now: _now(),
      platform: StorePlatform.googlePlay,
    );
  }

  PurchaseResult _resultFromActive() {
    final effective = _currentEntitlement();
    final product = effective.product;
    if (!effective.isPaid || product == null) {
      return const PurchaseFailed('没有可恢复的购买');
    }
    final storeId = product.googlePlayId ?? effective.purchase?.productId;
    if (storeId == null) {
      return const PurchaseFailed('没有可恢复的购买');
    }
    return PurchaseSuccess(
      productId: storeId,
      expiresAt: effective.expiresAt,
      verified: true,
    );
  }

  void _finishRestore(PurchaseResult result) {
    _restoreTimer?.cancel();
    _restoreTimer = null;
    _restoring = false;
    final completer = _restoreCompleter;
    _restoreCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  Future<bool> _verify(PurchaseDetails details) async {
    final verifier = _verifyReceipt;
    if (verifier == null) return true;
    try {
      return await verifier(details);
    } catch (_) {
      return false;
    }
  }

  String _errorReason(PurchaseDetails details) {
    final error = details.error;
    if (error == null) return '购买失败';
    final message = error.message.trim();
    if (message.isNotEmpty) return message;
    final code = error.code.trim();
    return code.isEmpty ? '购买失败' : code;
  }

  int? _expiresAtFor(String storeId) {
    // Play 本地 Billing 回调不返回到期时间；终身版本来就没有到期时间。
    // 订阅到期 / grace / account hold 需要服务端核对（Play Developer API / RDN）。
    return null;
  }

  bool _autoRenewing(PurchaseDetails details) {
    if (details is GooglePlayPurchaseDetails) {
      return details.billingClientPurchase.isAutoRenewing;
    }
    return false;
  }

  GooglePlayPurchaseDetails? _oldPurchaseDetails(StoreProduct current) {
    final storeId = current.googlePlayId;
    if (storeId == null) return null;
    final details = _active[storeId];
    return details is GooglePlayPurchaseDetails ? details : null;
  }

  StoreProduct? _resolveProduct(String productId) =>
      catalog.byStoreId(StorePlatform.googlePlay, productId) ??
      catalog.byId(productId);

  String _blockerReason(ChangeBlocker? blocker) => switch (blocker) {
    ChangeBlocker.alreadyLifetime => '当前已是终身版，无需再次购买',
    ChangeBlocker.sameProduct => '当前已拥有该商品',
    ChangeBlocker.notChangeable => '当前商品不支持升降档',
    null => '当前变更不可执行',
  };

  ReplacementMode _mapReplacementMode(
    PlayReplacementMode mode,
  ) => switch (mode) {
    PlayReplacementMode.withTimeProration => ReplacementMode.withTimeProration,
    PlayReplacementMode.chargeProratedPrice =>
      ReplacementMode.chargeProratedPrice,
    PlayReplacementMode.withoutProration => ReplacementMode.withoutProration,
    PlayReplacementMode.deferred => ReplacementMode.deferred,
  };

  void _ensureAndroid() {
    if (!_isAndroid) {
      throw UnsupportedError(
        'GooglePlayBillingProvider 仅支持 Android（当前平台：${_platform.name}）',
      );
    }
  }
}

/// 构造 Google Play「订阅管理」页 URL。
///
/// [packageName] 由调用方传入（各 app 自己的包名）；[sku] 可选，传订阅产品 id。
Uri googlePlaySubscriptionManagementUri({
  required String packageName,
  String? sku,
}) {
  return Uri.https('play.google.com', '/store/account/subscriptions', {
    'package': packageName,
    if (sku != null && sku.isNotEmpty) 'sku': sku,
  });
}

class _PendingPurchase {
  final String storeId;

  /// 订阅替换时要被替换掉的旧商店商品 id（新购买成交后移除旧状态）。
  final String? replacesStoreId;

  final Completer<PurchaseResult> completer = Completer<PurchaseResult>();

  _PendingPurchase({required this.storeId, required this.replacesStoreId});
}

int _systemNow() => DateTime.now().millisecondsSinceEpoch;
