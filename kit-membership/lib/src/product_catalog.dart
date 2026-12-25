/// 付费周期 —— 同一个档位可以按月、按年卖，也可以是一次性买断的终身版。
///
/// 月付 / 年付在商店里是**两个独立商品**（Google Play 里是同一个订阅产品的
/// 两个 base plan；App Store 里是同一个订阅组下的两个产品），不能只存一个
/// `planId` 就当成同一个东西 —— 升降档策略要靠周期来区分。
enum BillingPeriod { monthly, yearly, lifetime }

/// 商品上架的平台商店。
///
/// 底座不绑任何平台 SDK，只把「这个商品在哪个商店叫什么」集中声明出来，
/// S2 / S3 的 `BillingProvider` 按平台查表即可。
enum StorePlatform { googlePlay, appStore }

/// 商品目录里的一项 —— **逻辑商品**，不是某个商店里的那一条。
///
/// [id] 是业务侧的逻辑 id（同一套目录跨平台不变），商店里的真实商品 id
/// 放在 [googlePlayId] / [appStoreId]：传 null 表示该平台不上架这个商品
/// （各地区目录、双端审核进度不同，这是常态，不是错误）。
///
/// Google Play 订阅的 [googlePlayId] 用 `订阅产品id:basePlanId` 的形式
/// （例如 `premium:monthly` / `premium:yearly`）—— Play 的月付/年付是
/// 同一个订阅产品下的两个 base plan，拼成完整 id 才不会把两个月付周期
/// 当成同一个商品。终身版在 Play 是一次性商品，没有 base plan，直接写商品 id。
class StoreProduct {
  /// 业务侧逻辑 id（"premium_monthly"）。
  final String id;

  /// 对应 [PlanCatalog] 里的档位 id（"premium"）。
  final String planId;

  /// 档位等级（和 [Plan.tier] 对齐，数字越大权益越高）。
  final int tier;

  /// 付费周期。
  final BillingPeriod period;

  /// Google Play 商品 id；null = 该平台不上架。
  final String? googlePlayId;

  /// App Store 商品 id；null = 该平台不上架。
  final String? appStoreId;

  /// 是否参与升降档（订阅替换 / 跨档切换）。
  ///
  /// 月付/年付、跨档升级/降级都要求当前商品和目标商品都允许变更；
  /// 终身版通常设为 false —— 买断后没有「升降档」一说。
  /// 「订阅转终身」是独立的一次性购买流程，不看这个开关。
  final bool changeable;

  const StoreProduct({
    required this.id,
    required this.planId,
    required this.tier,
    required this.period,
    this.googlePlayId,
    this.appStoreId,
    this.changeable = true,
  })  : assert(id != ''),
        assert(planId != '');

  /// 这个商品在 [platform] 上的商店商品 id；null = 该平台不上架。
  String? storeId(StorePlatform platform) => switch (platform) {
        StorePlatform.googlePlay => googlePlayId,
        StorePlatform.appStore => appStoreId,
      };

  /// 这个商品在 [platform] 上是否上架。
  bool availableOn(StorePlatform platform) => storeId(platform) != null;

  /// 是否终身买断（永久生效、没有到期时间）。
  bool get isLifetime => period == BillingPeriod.lifetime;

  @override
  String toString() => 'StoreProduct($id, $planId, ${period.name})';
}

/// 商品目录 —— 一处声明全部商品，按平台 / 档位 / 周期查。
///
/// 构造时就做一致性校验（重复逻辑 id、重复档位+周期、同一平台重复商店 id），
/// 目录配错会在启动时直接炸掉，而不是等用户点购买才发现查不到商品。
class ProductCatalog {
  /// 全部逻辑商品（保持声明顺序 —— 付费墙展示顺序由它决定）。
  final List<StoreProduct> all;

  final Map<String, StoreProduct> _byId;
  final Map<String, StoreProduct> _byPlanPeriod;
  final Map<StorePlatform, Map<String, StoreProduct>> _byStoreId;

  ProductCatalog(Iterable<StoreProduct> products)
      : all = List.unmodifiable(products),
        _byId = {},
        _byPlanPeriod = {},
        _byStoreId = {} {
    for (final p in all) {
      if (_byId.containsKey(p.id)) {
        throw StateError('ProductCatalog 里逻辑商品 id 重复：${p.id}');
      }
      _byId[p.id] = p;

      final planPeriodKey = '${p.planId}|${p.period.name}';
      if (_byPlanPeriod.containsKey(planPeriodKey)) {
        throw StateError(
          'ProductCatalog 里档位 ${p.planId} 的 ${p.period.name} 周期重复声明',
        );
      }
      _byPlanPeriod[planPeriodKey] = p;

      for (final platform in StorePlatform.values) {
        final storeId = p.storeId(platform);
        if (storeId == null) continue;
        final index = _byStoreId.putIfAbsent(platform, () => {});
        if (index.containsKey(storeId)) {
          throw StateError(
            'ProductCatalog 里 ${platform.name} 商店商品 id 重复：$storeId'
            '（${index[storeId]!.id} 与 ${p.id}）',
          );
        }
        index[storeId] = p;
      }
    }
  }

  /// 按逻辑 id 查商品；找不到返回 null。
  StoreProduct? byId(String id) => _byId[id];

  /// 按档位 + 周期查商品；找不到返回 null。
  StoreProduct? byPlanAndPeriod(String planId, BillingPeriod period) =>
      _byPlanPeriod['$planId|${period.name}'];

  /// 某个档位下的全部商品（按声明顺序）。
  List<StoreProduct> byPlan(String planId) =>
      [for (final p in all) if (p.planId == planId) p];

  /// [platform] 上实际上架的商品（按声明顺序）。
  ///
  /// 没填该平台商店 id 的商品不会出现在列表里 —— 付费墙查商品、状态判断
  /// 都以这份列表为准，不会把「这个平台本来就不卖」误报成「查不到」。
  List<StoreProduct> productsFor(StorePlatform platform) =>
      [for (final p in all) if (p.availableOn(platform)) p];

  /// 按商店商品 id 反查逻辑商品；找不到返回 null。
  ///
  /// 商店回执 / 订阅状态里带的是商店 id（Play 是 `订阅id:basePlanId`），
  /// 权益解析靠它认得回是哪一项逻辑商品。
  StoreProduct? byStoreId(StorePlatform platform, String storeProductId) =>
      _byStoreId[platform]?[storeProductId];
}
