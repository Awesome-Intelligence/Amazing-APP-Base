import 'plan.dart';
import 'product_catalog.dart';

/// 商店返回的一笔订阅 / 购买的状态。
///
/// 各平台状态机不同（Play 的 grace period / account hold，StoreKit 的
/// billing retry / grace period），这里收成五个业务态 —— 会员判定只认这五个：
/// - [active]：生效中；
/// - [gracePeriod]：宽限期（扣款失败但商店还在宽限，**权益保留**）；
/// - [onHold]：已暂停（Play 的 account hold / StoreKit 的 billing retry 结束，
///   权益**不保留**）；
/// - [expired]：已过期；
/// - [refunded]：已退款。
enum StorePurchaseStatus {
  active,
  gracePeriod,
  onHold,
  expired,
  refunded,
}

/// 从商店拿回来的一条购买 / 订阅状态。
class StorePurchase {
  /// 商店商品 id。
  ///
  /// 传平台商店 id（Play 的 `订阅id:basePlanId`、App Store 的商品 id）或
  /// 逻辑 id 都可以；解析时先按 [StorePlatform] 查商店 id，再兜底查逻辑 id。
  final String productId;

  /// 当前状态。
  final StorePurchaseStatus status;

  /// 该状态下的权益到期时间（毫秒时间戳）。
  ///
  /// 终身版传 null（永久生效）；宽限期传**宽限期结束时间**。
  final int? expiresAt;

  /// 是否会自动续订。已取消但还没到期（[status] 仍为 active）时这里为 false，
  /// 用户到期前仍有权益。
  final bool autoRenewing;

  const StorePurchase({
    required this.productId,
    required this.status,
    this.expiresAt,
    this.autoRenewing = false,
  });

  @override
  String toString() =>
      'StorePurchase($productId, ${status.name}, expiresAt=$expiresAt)';
}

/// 权益解析结果 —— 当前真正生效的档位与权益。
///
/// 没有有效购买时回落到 [PlanCatalog.free]（[product] / [purchase] 为 null）。
class EffectiveEntitlement {
  /// 当前生效档位（免费档也在这里）。
  final Plan plan;

  /// 胜出的逻辑商品；免费档为 null。
  final StoreProduct? product;

  /// 胜出的那条商店状态；免费档为 null。
  final StorePurchase? purchase;

  /// 当前所有仍有效的商品（按输入顺序）。多订阅并存时它们都在这里，
  /// [product] 是其中档位最高的那一个。
  final List<StoreProduct> activeProducts;

  const EffectiveEntitlement({
    required this.plan,
    this.product,
    this.purchase,
    this.activeProducts = const [],
  });

  String get planId => plan.id;
  int get tier => plan.tier;
  Set<String> get entitlements => plan.entitlements;

  /// 是否付费档。
  bool get isPaid => plan.tier > 0;

  /// 是否终身买断（永久生效，不参与续订/到期）。
  bool get isLifetime => product?.isLifetime ?? false;

  /// 胜出的购买是否在宽限期（权益保留，UI 可以提示「请更新支付方式」）。
  bool get inGracePeriod => purchase?.status == StorePurchaseStatus.gracePeriod;

  /// 胜出的购买是否会自动续订。
  bool get autoRenewing => purchase?.autoRenewing ?? false;

  /// 到期时间；终身版 / 免费档为 null。
  int? get expiresAt => isLifetime ? null : purchase?.expiresAt;
}

/// 把一组商店状态解析成当前有效档位与权益。**纯函数** —— 不读时钟、不碰 IO。
///
/// 规则（顺序即优先级）：
/// 1. 未知商品 id、商品指向的档位不在 [planCatalog] 里 → 忽略，不抛异常；
/// 2. [StorePurchaseStatus.expired] / [StorePurchaseStatus.refunded] /
///    [StorePurchaseStatus.onHold] → 无效；
/// 3. [StorePurchaseStatus.gracePeriod] → 宽限期内权益保留（按 [expiresAt]
///    判断是否已出宽限期）；[StorePurchaseStatus.active] 按 [expiresAt] 判断；
/// 4. 终身版永久生效（[expiresAt] 为 null 或未到），且**压过任何订阅**；
/// 5. 多个订阅并存取 [Plan.tier] 最高的；同档取到期时间更晚的，再同则
///    active 优先于 gracePeriod；
/// 6. 一个有效购买都没有 → 回落到免费档。
EffectiveEntitlement resolveEntitlement({
  required Iterable<StorePurchase> purchases,
  required ProductCatalog productCatalog,
  required PlanCatalog planCatalog,
  required int now,
  StorePlatform? platform,
}) {
  _Candidate? best;
  final active = <StoreProduct>[];

  for (final purchase in purchases) {
    final product = _resolveProduct(purchase.productId, productCatalog, platform);
    if (product == null) continue; // 未知商品 id：忽略
    final plan = planCatalog.byId(product.planId);
    if (plan == null) continue; // 目录与档位表对不上：忽略
    if (!_isEntitled(purchase, product, now)) continue;

    active.add(product);
    final candidate = _Candidate(product: product, plan: plan, purchase: purchase);
    if (best == null || _beats(candidate, best)) best = candidate;
  }

  if (best == null) {
    return EffectiveEntitlement(
      plan: planCatalog.free,
      activeProducts: const [],
    );
  }
  return EffectiveEntitlement(
    plan: best.plan,
    product: best.product,
    purchase: best.purchase,
    activeProducts: List.unmodifiable(active),
  );
}

class _Candidate {
  final StoreProduct product;
  final Plan plan;
  final StorePurchase purchase;

  const _Candidate({
    required this.product,
    required this.plan,
    required this.purchase,
  });
}

StoreProduct? _resolveProduct(
  String id,
  ProductCatalog catalog,
  StorePlatform? platform,
) {
  if (platform != null) {
    final hit = catalog.byStoreId(platform, id);
    if (hit != null) return hit;
  } else {
    for (final p in StorePlatform.values) {
      final hit = catalog.byStoreId(p, id);
      if (hit != null) return hit;
    }
  }
  return catalog.byId(id);
}

bool _isEntitled(StorePurchase p, StoreProduct product, int now) {
  switch (p.status) {
    case StorePurchaseStatus.expired:
    case StorePurchaseStatus.refunded:
    case StorePurchaseStatus.onHold:
      return false;
    case StorePurchaseStatus.active:
    case StorePurchaseStatus.gracePeriod:
      // 终身版没有到期时间 → 永久；其余按到期时间判断。
      // 宽限期的 expiresAt 约定为宽限期结束时间，过了宽限期就不再保留权益。
      return p.expiresAt == null || p.expiresAt! > now;
  }
}

/// [a] 是否比 [b] 更该胜出。
bool _beats(_Candidate a, _Candidate b) {
  // 1) 终身版压过任何订阅（就算订阅档位更高，买断也是永久的）。
  if (a.product.isLifetime != b.product.isLifetime) {
    return a.product.isLifetime;
  }
  // 2) 档位高者胜。
  if (a.plan.tier != b.plan.tier) return a.plan.tier > b.plan.tier;
  // 3) 同档取到期更晚的；null（永久）最晚。
  final aExp = a.purchase.expiresAt;
  final bExp = b.purchase.expiresAt;
  if (aExp != bExp) {
    if (aExp == null) return true;
    if (bExp == null) return false;
    return aExp > bExp;
  }
  // 4) 同到期时间，正常生效优先于宽限期。
  final aActive = a.purchase.status == StorePurchaseStatus.active;
  final bActive = b.purchase.status == StorePurchaseStatus.active;
  if (aActive != bActive) return aActive;
  return false; // 完全打平：保留先出现的那条
}
