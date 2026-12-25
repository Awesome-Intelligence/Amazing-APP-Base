import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:kit_membership/membership.dart';

import 'google_play_billing_provider.dart' show PurchaseReceiptVerifier;

/// App Store 的真支付通道 —— 用官方 `in_app_purchase` 的 StoreKit 侧实现
/// [BillingProvider]。
///
/// 与 [GooglePlayBillingProvider] 同层放在 `kit` 的 Flutter 层
/// （`package:kit/kit_billing.dart`）：`kit-membership` 必须保持纯 Dart
/// 零依赖（Web / 小程序工具链要能编），平台插件只挂在底座 Flutter 层。
/// 商品 id ↔ 逻辑商品 ↔ 档位仍由 `kit_membership` 的 [ProductCatalog] 与
/// [resolveEntitlement] 负责；这里只跟 StoreKit 通道打交道。
///
/// ## 沙盒 / 生产环境
/// - 沙盒：用 App Store Connect 的沙盒测试账号（或 Xcode 的 StoreKit
///   Configuration 本地测试）走同一套代码，购买弹窗不产生真实扣款。
/// - 交易环境字段：StoreKit 2 的交易 JWS / JSON 里带 `environment`
///   （`Sandbox` / `Production` / `Xcode`），App Store Server API 也按它区分；
///   当前插件的 Dart wrapper 没有直接暴露这个字段。服务端验签时要读 JWS
///   里的 environment，**不要**靠客户端 receipt 猜环境 —— 沙盒与生产共用
///   本 provider，环境差异由商店和服务端处理。
/// - 到期时间：StoreKit 2 的 `SK2PurchaseDetails.expirationDate` 给出毫秒
///   时间戳；StoreKit 1 的 `AppStorePurchaseDetails` 本地不暴露到期时间，
///   需要在服务端核对（App Store Server API）。
class AppStoreBillingProvider implements BillingProvider {
  /// 商品目录（按 [StorePlatform.appStore] 查商店 id）。
  final ProductCatalog catalog;

  /// 档位表 —— 恢复购买时把多条交易喂给 [resolveEntitlement] 选最高档。
  final PlanCatalog planCatalog;

  final InAppPurchase? _injectedIap;
  final PurchaseReceiptVerifier? _verifyReceipt;
  final TargetPlatform _platform;
  final Duration _restoreSettle;
  final int Function() _now;

  InAppPurchase? _resolvedIap;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  /// 当前商店返回的持有交易：商店商品 id → 最近一条 PurchaseDetails。
  final Map<String, PurchaseDetails> _active = <String, PurchaseDetails>{};

  /// 最近一次查价拿到的 ProductDetails：商店商品 id → 详情。
  final Map<String, ProductDetails> _detailsByStoreId =
      <String, ProductDetails>{};

  _PendingPurchase? _pending;
  bool _restoring = false;
  Timer? _restoreTimer;
  Completer<PurchaseResult>? _restoreCompleter;
  bool _disposed = false;

  AppStoreBillingProvider({
    required this.catalog,
    required this.planCatalog,
    InAppPurchase? iap,
    PurchaseReceiptVerifier? verifyReceipt,
    TargetPlatform? platform,
    Duration restoreSettle = const Duration(milliseconds: 300),
    int Function()? now,
  }) : _injectedIap = iap,
       _verifyReceipt = verifyReceipt,
       _platform = platform ?? defaultTargetPlatform,
       _restoreSettle = restoreSettle,
       _now = now ?? _systemNow {
    // 插件要求尽早订阅 purchaseStream，否则会漏掉上次会话未 finish 的交易
    // （StoreKit 会重复投递未确认的 transaction）。非 Apple 平台不碰插件。
    if (_isApple) {
      _purchaseSubscription = _iap.purchaseStream.listen((updates) {
        unawaited(_onPurchaseUpdates(updates));
      });
    }
  }

  /// 当前平台是否是 iOS / macOS（其余平台降级为不可用，不崩）。
  bool get isSupported => _isApple;

  bool get _isApple =>
      _platform == TargetPlatform.iOS || _platform == TargetPlatform.macOS;

  InAppPurchase get _iap =>
      _resolvedIap ??= _injectedIap ?? InAppPurchase.instance;

  /// 查 App Store 本地化商品。
  ///
  /// 查不到的商品（`notFoundIDs`）**不报错**，直接从结果缺席 —— 付费墙四态
  /// 靠「返回了哪些」区分 `partial` / `noneAvailable`。只有商店自身报错
  /// （无网络 / 商店不可用）才抛异常，交给 `queryPaywallState` 归成
  /// `storeUnavailable`。
  @override
  Future<List<Product>> products() async {
    _ensureApple();
    final detailsById = await _queryProductDetails();
    final result = <Product>[];
    for (final product in catalog.productsFor(StorePlatform.appStore)) {
      final storeId = product.appStoreId;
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
  /// 目录里只有订阅（月 / 年）和终身买断，在 StoreKit 里都是非消耗型商品，
  /// 统一走 `buyNonConsumable`（订阅由系统自动续订，终身版是一次性非消耗型）。
  ///
  /// **与 Play 的差异**：Play 换订阅必须在购买参数里显式带旧 purchaseToken
  /// 和 `replacementMode`（由 app 选折算方式）；App Store 同一订阅组内的
  /// 升级 / 降级由 StoreKit 自己判定 —— 升级立即生效并按剩余时间比例退款 /
  /// 抵扣，降级下个续订日生效（当前周期继续保留原权益）。所以这里不构造
  /// 任何替换参数，只用 `planChangeStrategy` 做「允许 / 阻塞」判定。
  ///
  /// 另外买终身版（含订阅转终身）时 App Store **不会自动取消**原订阅，
  /// 要提示用户去「管理订阅」手动取消，否则原订阅会继续扣费。
  @override
  Future<PurchaseResult> purchase(String productId) async {
    if (!_isApple) {
      return const PurchaseFailed('App Store 支付仅支持 iOS / macOS');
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
    final storeId = product.appStoreId;
    if (storeId == null) {
      return PurchaseFailed('该商品未在 App Store 上架：${product.id}');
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
      return PurchaseFailed('App Store 查不到商品：$storeId');
    }

    final current = _currentEntitlement();
    final strategy = planChangeStrategy(
      current: current.product,
      target: product,
    );
    if (!strategy.allowed) {
      return PurchaseFailed(_blockerReason(strategy.blocker));
    }

    // 订阅组内升级（立即生效）成功后旧订阅被 StoreKit 替换，成交后从本地
    // 持有状态移除；降级下个续订日才生效，旧订阅当前周期仍有效，不能移除。
    final replacedStoreId =
        strategy.appStoreBehavior == AppStoreChangeBehavior.upgradeImmediateProrated
        ? current.product?.appStoreId
        : null;
    final pending = _PendingPurchase(
      storeId: storeId,
      replacesStoreId: replacedStoreId,
    );
    _pending = pending;

    bool started;
    try {
      started = await _iap.buyNonConsumable(
        purchaseParam: AppStorePurchaseParam(productDetails: details),
      );
    } catch (error) {
      _clearPending(pending);
      return PurchaseFailed('发起购买失败：$error');
    }
    if (!started) {
      _clearPending(pending);
      return const PurchaseFailed('App Store 拒绝发起购买');
    }
    return pending.completer.future;
  }

  /// 恢复购买：清空本地已跟踪状态，让 StoreKit 重新投递当前持有的交易，
  /// 全部走完后再喂给 [resolveEntitlement] 选出有效档位。
  ///
  /// StoreKit 的恢复同样是逐条推送，没有业务级「恢复结束」事件（StoreKit 1
  /// 推完空列表、StoreKit 2 直接返回），这里用 `_restoreSettle` 做短暂去抖：
  /// 最后一条 restored 之后静默一小段再结算；没有任何 restored 也按失败
  /// 「没有可恢复的购买」返回。
  @override
  Future<PurchaseResult> restorePurchases() async {
    if (!_isApple) {
      return const PurchaseFailed('App Store 支付仅支持 iOS / macOS');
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

  /// App Store「订阅管理」页 URL。
  ///
  /// [productId] 可传逻辑商品 id 或商店商品 id，但 App Store 的管理页 URL
  /// 不支持按商品定位（没有 Play 的 `sku` 参数），统一跳到账号的订阅管理页。
  Uri subscriptionManagementUri({String? productId}) =>
      appStoreSubscriptionManagementUri();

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
      throw StateError('App Store 当前不可用');
    }
    final response = await _iap.queryProductDetails(identifiers);
    final error = response.error;
    if (error != null) {
      final message = error.message.trim().isNotEmpty
          ? error.message
          : (error.code.trim().isNotEmpty ? error.code : '未知错误');
      throw StateError('App Store 查询商品失败：$message');
    }

    final mapped = <String, ProductDetails>{};
    for (final pd in response.productDetails) {
      // 目录里没声明的商品忽略；StoreKit 1/2 的 ProductDetails 都用 id 对位。
      if (catalog.byStoreId(StorePlatform.appStore, pd.id) == null) continue;
      mapped[pd.id] = pd;
    }
    _detailsByStoreId
      ..clear()
      ..addAll(mapped);
    return mapped;
  }

  Set<String> get _queryProductIds => {
    for (final product in catalog.productsFor(StorePlatform.appStore))
      product.appStoreId!,
  };

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> updates) async {
    if (_disposed) return;
    for (final details in updates) {
      await _handlePurchaseDetails(details);
    }
  }

  Future<void> _handlePurchaseDetails(PurchaseDetails details) async {
    switch (details.status) {
      case PurchaseStatus.pending:
        // 待处理（Ask to Buy 家长确认 / 支付处理中）：不激活权益，也**不**
        // finish 交易 —— StoreKit 在用户确认后会再推一条 purchased。
        _completePendingIfMatched(details, const PurchasePending());
        return;
      case PurchaseStatus.canceled:
        // StoreKit 失败 / 取消的交易也要 finish，否则下次启动会重复投递。
        await _finishTransaction(details);
        _completePendingIfMatched(details, const PurchaseCancelled());
        if (_restoring) {
          _finishRestore(const PurchaseFailed('恢复购买已取消'));
        }
        return;
      case PurchaseStatus.error:
        await _finishTransaction(details);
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
          // 未验签不 finish 交易：留着让 StoreKit 下次启动重新投递，等
          // 服务端恢复校验后再确认，避免白送权益。
          return;
        }
        try {
          // StoreKit 交易确认（finishTransaction / Transaction.finish）。
          // 不 finish 的交易会一直被系统重复投递；已 finish 的重复调用安全。
          await _iap.completePurchase(details);
        } catch (error) {
          _completePendingIfMatched(details, PurchaseFailed('确认交易失败：$error'));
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
            // App Store 订阅组内升级立即生效：旧订阅已被 StoreKit 替换。
            // （降级是下周期生效，不会进这里，旧订阅继续保留到续订日。）
            _active.remove(pending.replacesStoreId);
          }
          _clearPending(pending);
          if (!pending.completer.isCompleted) {
            pending.completer.complete(
              PurchaseSuccess(
                productId: storeId,
                expiresAt: _expiresAtFor(storeId, details),
                verified: true,
              ),
            );
          }
        }
        return;
    }
  }

  /// StoreKit 要求所有终态交易都 finish；pending 不能 finish。
  /// 插件在 StoreKit 1 上把非 pending 状态的 `pendingCompletePurchase` 置真，
  /// StoreKit 2 只对 purchased 置真 —— 两边都按这个标记决定。
  Future<void> _finishTransaction(PurchaseDetails details) async {
    if (!details.pendingCompletePurchase) return;
    try {
      await _iap.completePurchase(details);
    } catch (_) {
      // 失败 / 取消交易的 finish 失败不阻塞结果映射；系统会再次投递。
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
    // 取消 / 出错且没有交易对象时，回调里的 productID 可能是空串。
    if (details.productID.isEmpty) return true;
    return details.productID == pending.storeId;
  }

  String _resolveStoreIdForDetails(PurchaseDetails details) {
    final raw = details.productID;
    final pending = _pending;
    if (pending != null && raw.isNotEmpty && _matchesPending(details)) {
      return pending.storeId;
    }
    if (catalog.byStoreId(StorePlatform.appStore, raw) != null) return raw;
    return raw;
  }

  EffectiveEntitlement _currentEntitlement() {
    final purchases = <StorePurchase>[
      for (final entry in _active.entries)
        StorePurchase(
          productId: entry.key,
          status: StorePurchaseStatus.active,
          expiresAt: _expiresAtFor(entry.key, entry.value),
          autoRenewing: _autoRenewing(entry.value),
        ),
    ];
    return resolveEntitlement(
      purchases: purchases,
      productCatalog: catalog,
      planCatalog: planCatalog,
      now: _now(),
      platform: StorePlatform.appStore,
    );
  }

  PurchaseResult _resultFromActive() {
    final effective = _currentEntitlement();
    final product = effective.product;
    if (!effective.isPaid || product == null) {
      return const PurchaseFailed('没有可恢复的购买');
    }
    final storeId = product.appStoreId ?? effective.purchase?.productId;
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

  int? _expiresAtFor(String storeId, PurchaseDetails details) {
    final product = catalog.byStoreId(StorePlatform.appStore, storeId);
    if (product?.isLifetime ?? false) return null;
    // StoreKit 2 的交易对象带到期时间（毫秒时间戳字符串）；StoreKit 1 的
    // AppStorePurchaseDetails 本地不暴露，留给服务端核验补齐。
    if (details is SK2PurchaseDetails) {
      final raw = details.expirationDate;
      if (raw != null) return int.tryParse(raw);
    }
    return null;
  }

  bool _autoRenewing(PurchaseDetails details) {
    // StoreKit 2 的订阅交易带 expirationDate；StoreKit 1 本地拿不到续订标记。
    if (details is SK2PurchaseDetails) {
      return details.expirationDate != null;
    }
    return false;
  }

  StoreProduct? _resolveProduct(String productId) =>
      catalog.byStoreId(StorePlatform.appStore, productId) ??
      catalog.byId(productId);

  String _blockerReason(ChangeBlocker? blocker) => switch (blocker) {
    ChangeBlocker.alreadyLifetime => '当前已是终身版，无需再次购买',
    ChangeBlocker.sameProduct => '当前已拥有该商品',
    ChangeBlocker.notChangeable => '当前商品不支持升降档',
    null => '当前变更不可执行',
  };

  void _ensureApple() {
    if (!_isApple) {
      throw UnsupportedError(
        'AppStoreBillingProvider 仅支持 iOS / macOS（当前平台：${_platform.name}）',
      );
    }
  }
}

/// 构造 App Store「订阅管理」页 URL。
///
/// App Store 没有按商品 id 定位的查询参数，统一打开账号的订阅管理页
/// （iOS / macOS 的「设置 → Apple ID → 订阅」同一入口）。
Uri appStoreSubscriptionManagementUri({String? productId}) {
  return Uri.https('apps.apple.com', '/account/subscriptions');
}

class _PendingPurchase {
  final String storeId;

  /// 升级时被 StoreKit 替换掉的旧商店商品 id（新交易成交后移除旧状态）。
  final String? replacesStoreId;

  final Completer<PurchaseResult> completer = Completer<PurchaseResult>();

  _PendingPurchase({required this.storeId, required this.replacesStoreId});
}

int _systemNow() => DateTime.now().millisecondsSinceEpoch;
