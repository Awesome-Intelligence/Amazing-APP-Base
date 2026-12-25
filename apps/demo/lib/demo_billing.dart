import 'package:kit/kit_billing.dart';

import 'demo_membership.dart';

/// demo 用的假商店 —— 真机上是 Play Billing / StoreKit。
///
/// 三件事要跟真商店对齐，否则接真的时候会露馅：
/// 1. **价格文案由商店给**（`Product.price`），业务别自己拼 —— 各地区的
///    币种、含税与否、折扣档位都在商店那边定。
/// 2. **买成功要验签**（`PurchaseSuccess.verified`）。没验过的结果
///    `MembershipManager` 会拒掉，直接按免费档算。
/// 3. **恢复购买是独立入口**，换设备/重装后靠它把已买的拿回来。
///
/// 商品列表从 [demoProductCatalog] 的当前平台条目（[demoStorePlatform]）派生，
/// id 用平台商店 id（Play 是 `订阅id:basePlanId`，App Store 是反向域名 id）——
/// 和商品目录对齐，付费墙查商品时默认就是 `available`，不会因为 id 对不上
/// 全变 `noneAvailable`。
///
/// dev tools 页可以直接切 [outcome]（下一次购买的结果场景）和假商店购买记录，
/// 不另造一套商店状态。
enum FakeStoreOutcome { success, cancelled, failed, unverified }

class DemoBilling implements BillingProvider {
  DemoBilling({
    StorePlatform? platform,
    this.outcome = FakeStoreOutcome.success,
  }) : platform = platform ?? demoStorePlatform;

  /// 假商店模拟的平台（按运行时平台自动选；测试可显式指定）。
  final StorePlatform platform;

  /// 下一次购买 / 恢复购买的结果场景（dev tools 切换用）。
  FakeStoreOutcome outcome;

  /// 假商店「已经买过」的商店商品 id —— 恢复购买读它。
  String? _owned;

  /// 当前假商店里的购买记录（dev tools 展示用）。
  String? get ownedProductId => _owned;

  /// 直接设置假商店的购买记录（dev tools 切换状态用）。
  void setOwned(String? productId) => _owned = productId;

  /// 清掉假商店的购买记录（相当于假商店侧「未购买」）。
  void resetStore() => _owned = null;

  /// 商店侧的本地化文案，按**逻辑商品 id** 索引。
  ///
  /// 列表本身跟着目录走；这里只补「这个商品叫什么、卖多少钱」。逻辑 id
  /// 跨平台不变，卖出的商店 id 按当前平台从目录取。
  static const _offers =
      <String, ({String title, String price, String description})>{
        'premium_monthly': (
          title: '高级版',
          price: '¥28 / 月',
          description: '每天 100 次 AI，解锁导出',
        ),
        'premium_yearly': (
          title: '高级版',
          price: '¥268 / 年',
          description: '每天 100 次 AI，解锁导出，按年付费',
        ),
        'pro_monthly': (
          title: '专业版',
          price: '¥68 / 月',
          description: '每天 300 次 AI，解锁导出与全部主题',
        ),
        'pro_yearly': (
          title: '专业版',
          price: '¥648 / 年',
          description: '每天 300 次 AI，解锁导出与全部主题，按年付费',
        ),
        'pro_lifetime': (
          title: '专业版',
          price: '¥1298 买断',
          description: '永久解锁专业版权益',
        ),
      };

  @override
  Future<List<Product>> products() async => [
    for (final product in demoProductCatalog.productsFor(platform))
      _productFor(product),
  ];

  Product _productFor(StoreProduct product) {
    final offer = _offers[product.id]!;
    return Product(
      id: product.storeId(platform)!,
      title: offer.title,
      price: offer.price,
      description: offer.description,
    );
  }

  @override
  Future<PurchaseResult> purchase(String productId) async {
    // 假装走了一趟支付 —— 真实现这里 await 平台通道，几秒到几十秒。
    await Future<void>.delayed(const Duration(milliseconds: 300));
    switch (outcome) {
      case FakeStoreOutcome.cancelled:
        return const PurchaseCancelled();
      case FakeStoreOutcome.failed:
        return const PurchaseFailed('假商店：支付失败');
      case FakeStoreOutcome.unverified:
        return PurchaseSuccess(
          productId: productId,
          expiresAt: _expiresAtFor(productId),
          verified: false,
        );
      case FakeStoreOutcome.success:
        _owned = productId;
        return PurchaseSuccess(
          // 回执带的是商店商品 id（如 `premium:monthly`），由 MembershipManager
          // 经商品目录 + 权益解析映射到档位；商店实现不代劳。
          productId: productId,
          // 订阅一年；终身买断没有到期时间。真实现用商店返回的到期时间。
          expiresAt: _expiresAtFor(productId),
          // 真实现是回执验签 / 服务端核对。这里恒真。
          verified: true,
        );
    }
  }

  @override
  Future<PurchaseResult> restorePurchases() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    switch (outcome) {
      case FakeStoreOutcome.cancelled:
        return const PurchaseCancelled();
      case FakeStoreOutcome.failed:
        return const PurchaseFailed('假商店：支付失败');
      case FakeStoreOutcome.unverified:
        final owned = _owned;
        if (owned == null) return const PurchaseFailed('没有可恢复的购买');
        return PurchaseSuccess(
          productId: owned,
          expiresAt: _expiresAtFor(owned),
          verified: false,
        );
      case FakeStoreOutcome.success:
        final owned = _owned;
        if (owned == null) return const PurchaseFailed('没有可恢复的购买');
        return PurchaseSuccess(
          productId: owned,
          expiresAt: _expiresAtFor(owned),
          verified: true,
        );
    }
  }

  int? _expiresAtFor(String storeId) {
    final product = demoProductCatalog.byStoreId(platform, storeId);
    if (product?.isLifetime ?? false) return null;
    return DateTime.now().add(const Duration(days: 365)).millisecondsSinceEpoch;
  }
}


/// 是否启用真实支付通道（`--dart-define=USE_REAL_BILLING=true`）。
///
/// dev tools 页也读它，口径只有一处。
const bool demoUseRealBilling = bool.fromEnvironment(
  'USE_REAL_BILLING',
  defaultValue: false,
);

/// 创建 demo 当前使用的支付通道。
///
/// `--dart-define=USE_REAL_BILLING=true` 时按平台切真通道（Android → Google Play，
/// iOS / macOS → App Store）；默认仍是 [DemoBilling] 假商店。
/// [onDispose] 拿到真 provider 的释放钩子，由持有方在退出时调用。
BillingProvider createDemoBilling({
  void Function(Future<void> Function())? onDispose,
}) {
  if (!demoUseRealBilling) return DemoBilling();
  if (demoStorePlatform == StorePlatform.appStore) {
    final provider = AppStoreBillingProvider(
      catalog: demoProductCatalog,
      planCatalog: demoPlanCatalog,
    );
    onDispose?.call(provider.dispose);
    return provider;
  }
  final provider = GooglePlayBillingProvider(
    catalog: demoProductCatalog,
    planCatalog: demoPlanCatalog,
    packageName: demoAndroidPackageName,
  );
  onDispose?.call(provider.dispose);
  return provider;
}
