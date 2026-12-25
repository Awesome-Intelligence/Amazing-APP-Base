import 'billing.dart';
import 'product_catalog.dart';

/// 付费墙查商品后的整体状态（四态）。
///
/// 真实商店里「查不到商品」不是异常，而是常见情况：
/// - 商品在某个地区没上架（Play / App Store 按地区配置）；
/// - 后台刚建好商品还没生效 / 审核中；
/// - 设备没网或商店服务连不上。
///
/// 这四种情况 UI 的处理完全不同，所以别用「列表空不空」一个布尔代替：
/// - [available]：目录里本平台该上的商品全查到了，正常可售；
/// - [partial]：只查到一部分 —— 查到的可买，查不到的置灰；
/// - [noneAvailable]：一个都没查到 —— 整体提示「当前地区暂不可购买」，别让用户点空按钮；
/// - [storeUnavailable]：商店不可用（无网络 / 无服务）—— 整体提示稍后重试，
///   和「地区不卖」区分开（网络恢复刷新即可）。
///
/// 归类优先级（[buildPaywallState]）：调用方已标 `storeUnavailable` 时一律归
/// [storeUnavailable]（查询本身失败，结果不可信）；否则目录为空或本平台没有
/// 上架商品（[ProductCatalog.productsFor] 为空）归 [noneAvailable] —— 没有可卖的
/// 东西，不是「查不到某个商品」；其余按查到的数量分 available / partial / noneAvailable。
enum PaywallAvailability { available, partial, noneAvailable, storeUnavailable }

/// 付费墙里的一行商品。
class PaywallItem {
  /// 目录里的逻辑商品。
  final StoreProduct product;

  /// 商店返回的本地化信息（标题 / 价格）；null = 这次查询没查到，
  /// 或商店整体不可用（此时即使拿到了数据也一律视为没查到）。
  final Product? storeProduct;

  const PaywallItem({required this.product, this.storeProduct});

  /// 是否可点（查到了商店商品才可买）。
  bool get selectable => storeProduct != null;

  /// 是否该置灰（查不到 / 商店不可用）。
  bool get disabled => storeProduct == null;

  /// 商店给的本地化价格；查不到时为 null。
  String? get price => storeProduct?.price;
}

/// 付费墙状态 —— UI 直接照这个渲染，不用自己再拼「空列表怎么办」。
class PaywallState {
  final PaywallAvailability availability;

  /// 目录里本平台该上的**全部**商品（查到的 + 查不到的都在这里）。
  ///
  /// 构造时复制成只读列表：调用方之后再改传入的 list 不会影响状态，
  /// UI 也不能往 [items] 里塞商品。
  final List<PaywallItem> items;

  PaywallState({required this.availability, required List<PaywallItem> items})
    : items = List.unmodifiable(items);

  /// 可购买的商品（可点）。
  List<PaywallItem> get selectableItems => [
    for (final i in items)
      if (i.selectable) i,
  ];

  /// 查不到的商品（置灰）。
  List<PaywallItem> get unavailableItems => [
    for (final i in items)
      if (i.disabled) i,
  ];

  /// 整体是否显示不可购买提示。
  ///
  /// [PaywallAvailability.noneAvailable]（当前地区不卖）与
  /// [PaywallAvailability.storeUnavailable]（商店不可用、稍后重试）都算整体提示，
  /// 但具体文案由 UI 按 [availability] 区分，别混成一句。
  bool get showUnavailableNotice =>
      availability == PaywallAvailability.noneAvailable ||
      availability == PaywallAvailability.storeUnavailable;

  /// 是否只缺了一部分商品（提示「部分方案当前地区不可售」）。
  bool get showPartialNotice => availability == PaywallAvailability.partial;

  /// 按逻辑 id 找一行。
  PaywallItem? byLogicalId(String logicalId) {
    for (final i in items) {
      if (i.product.id == logicalId) return i;
    }
    return null;
  }

  /// 某个逻辑商品现在能不能点。
  bool isSelectable(String logicalId) =>
      byLogicalId(logicalId)?.selectable ?? false;
}

/// 把「目录里该有的商品」和「商店这次返回的商品」合成付费墙状态。**纯函数**。
///
/// 匹配规则：先按 [ProductCatalog.productsFor] 的平台商店 id 匹配
/// （Play 是 `订阅id:basePlanId`，App Store 是商品 id）；再兜底按逻辑 id 匹配
/// （给还没接真实商店的简化 `BillingProvider` 用）。
/// 商店多返回的未知商品忽略 —— 目录里没声明的商品不该出现在付费墙。
///
/// [storeUnavailable] 为 true 时（调用方捕获了查询异常）直接是
/// [PaywallAvailability.storeUnavailable]，商品全部置灰 —— **即使调用方同时传了
/// 非空的 [storeProducts]**：查询失败时拿到的列表不可信，一个都不让点。
///
/// 空目录 / 本平台无商品（[ProductCatalog.productsFor] 为空）且商店可用时归
/// [PaywallAvailability.noneAvailable]（items 为空）—— 目录里根本没有可卖的东西，
/// 不是「商品查不到」；平台未上架的商品（商店 id 为 null）不会进 expected，
/// 因此也不会被误报成查不到。
PaywallState buildPaywallState({
  required ProductCatalog catalog,
  required StorePlatform platform,
  required List<Product> storeProducts,
  bool storeUnavailable = false,
}) {
  final expected = catalog.productsFor(platform);

  // 商店不可用时先把结果短路掉：所有条目都不带商店商品，保证「全部置灰」
  // 和 selectableItems / isSelectable 在所有调用方式下都一致。
  if (storeUnavailable) {
    return PaywallState(
      availability: PaywallAvailability.storeUnavailable,
      items: [for (final product in expected) PaywallItem(product: product)],
    );
  }

  final byStoreId = <String, Product>{for (final p in storeProducts) p.id: p};

  final items = <PaywallItem>[];
  var found = 0;
  for (final product in expected) {
    final storeId = product.storeId(platform);
    final matched =
        (storeId == null ? null : byStoreId[storeId]) ?? byStoreId[product.id];
    if (matched != null) found++;
    items.add(PaywallItem(product: product, storeProduct: matched));
  }

  final PaywallAvailability availability;
  if (expected.isEmpty || found == 0) {
    availability = PaywallAvailability.noneAvailable;
  } else if (found < expected.length) {
    availability = PaywallAvailability.partial;
  } else {
    availability = PaywallAvailability.available;
  }

  return PaywallState(availability: availability, items: items);
}

/// 向 [BillingProvider] 查商品并产出付费墙状态。
///
/// 查商品抛异常（无网络 / 商店服务不可用）在这里统一收成
/// [PaywallAvailability.storeUnavailable] —— UI 不需要写 try/catch。
Future<PaywallState> queryPaywallState({
  required ProductCatalog catalog,
  required StorePlatform platform,
  required BillingProvider provider,
}) async {
  try {
    final storeProducts = await provider.products();
    return buildPaywallState(
      catalog: catalog,
      platform: platform,
      storeProducts: storeProducts,
    );
  } catch (_) {
    return buildPaywallState(
      catalog: catalog,
      platform: platform,
      storeProducts: const [],
      storeUnavailable: true,
    );
  }
}
