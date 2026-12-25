import 'package:kit_membership/membership.dart';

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
/// id 用平台商店 id（Play 是 `订阅id:basePlanId`）—— 和商品目录对齐，
/// 付费墙查商品时默认就是 `available`，不会因为 id 对不上全变 `noneAvailable`。
class DemoBilling implements BillingProvider {
  /// 假商店「已经买过」的档位 id —— 恢复购买读它。
  String? _owned;

  /// 商店侧的本地化文案，按商店商品 id 索引。
  ///
  /// 列表本身跟着目录走；这里只补「这个商店商品叫什么、卖多少钱」。
  static const _offers =
      <String, ({String title, String price, String description})>{
        'premium:monthly': (
          title: '高级版',
          price: '¥28 / 月',
          description: '每天 100 次 AI，解锁导出',
        ),
        'premium:yearly': (
          title: '高级版',
          price: '¥268 / 年',
          description: '每天 100 次 AI，解锁导出，按年付费',
        ),
        'pro:monthly': (
          title: '专业版',
          price: '¥68 / 月',
          description: '每天 300 次 AI，解锁导出与全部主题',
        ),
        'pro:yearly': (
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
    for (final product in demoProductCatalog.productsFor(demoStorePlatform))
      _productFor(product.storeId(demoStorePlatform)!),
  ];

  Product _productFor(String storeId) {
    final offer = _offers[storeId]!;
    return Product(
      id: storeId,
      title: offer.title,
      price: offer.price,
      description: offer.description,
    );
  }

  /// 把商店商品 id 映射回档位 id。
  ///
  /// **假商店简化**：真实回执带的是商店商品 id（`premium:monthly`），应由
  /// `resolveEntitlement` / `ProductCatalog` 反查回逻辑商品再取 `planId`；
  /// 但 `MembershipManager` 目前直接把 `PurchaseSuccess.productId` 当 planId
  /// 激活（`catalog.byId(productId)`）。所以这里在假商店边界先映射回 planId，
  /// 让购买 / 恢复购买能驱动 demo 的档位与额度。接真实商店时这是权益解析层的活，
  /// 不该由商店实现代劳。
  String _planIdFor(String productId) {
    final hit = demoProductCatalog.byStoreId(demoStorePlatform, productId);
    return hit?.planId ?? productId;
  }

  @override
  Future<PurchaseResult> purchase(String productId) async {
    // 假装走了一趟支付 —— 真实现这里 await 平台通道，几秒到几十秒。
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final planId = _planIdFor(productId);
    _owned = planId;
    return PurchaseSuccess(
      productId: planId,
      // 订阅一年。真实现用商店返回的到期时间。
      expiresAt: DateTime.now()
          .add(const Duration(days: 365))
          .millisecondsSinceEpoch,
      // 真实现是回执验签 / 服务端核对。这里恒真。
      verified: true,
    );
  }

  @override
  Future<PurchaseResult> restorePurchases() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final owned = _owned;
    if (owned == null) return const PurchaseFailed('没有可恢复的购买');
    return PurchaseSuccess(
      productId: owned,
      expiresAt: DateTime.now()
          .add(const Duration(days: 365))
          .millisecondsSinceEpoch,
      verified: true,
    );
  }
}
