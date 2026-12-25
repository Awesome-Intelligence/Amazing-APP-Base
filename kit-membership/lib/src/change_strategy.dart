import 'product_catalog.dart';

/// 一次购买 / 变更属于哪一类。
enum PlanChangeType {
  /// 新购：当前没有付费订阅（免费档），直接买目标商品。
  newPurchase,

  /// 同档月升年：同一档位从月付换到年付（立即生效）。
  periodUpgrade,

  /// 跨档升级：目标档位高于当前档位（立即生效）。
  tierUpgrade,

  /// 降级：目标档位低于当前，或同档年付转月付。
  downgrade,

  /// 订阅转终身：从订阅换成一次性买断的终身版。
  subscriptionToLifetime,

  /// 同商品续订：当前已经是这个商品，不需要再走变更/购买流程。
  renewSame,

  /// 不可变更：例如已买终身版后不能再买订阅 / 再买终身版。
  notAllowed,
}

/// 变更什么时候生效。
enum ChangeTiming {
  /// 立即生效。
  immediate,

  /// 下个续订日生效（当前周期继续享受原权益）。
  nextRenewal,
}

/// Google Play 的 `ReplacementMode`（旧版 SDK 里叫 `ProrationMode`）。
///
/// S2 接入 Play Billing 时，把 [apiName] 传给
/// `SubscriptionUpdateParams.Builder.setReplacementMode(...)`。
///
/// **关键教训：新旧两套替换参数不能同传。**
/// Play Billing 5.x 起把 `setOldSKUReplaceProrationMode`（旧）换成了
/// `setReplacementMode`（新）；两者同时调会抛 `IllegalArgumentException`，
/// 升级直接失败。S2 只传新 API 的这一个值，再配 `oldPurchaseToken`，
/// 别再顺手带旧参数。
///
/// 另一个坑：`CHARGE_PRORATED_PRICE` 只适用于「新订阅价格更高」的升级；
/// 当前年付换到更低总价的月付新档时可能被商店拒绝，所以那种情况选
/// [withTimeProration] 更稳（把剩余年付时间折成新档时长）。
enum PlayReplacementMode {
  /// 剩余时间折算成新订阅时长，立即切换、不立刻扣差价。
  /// 用于「新周期总价可能不高于旧周期」的跨档升级。
  withTimeProration('WITH_TIME_PRORATION'),

  /// 立即按剩余时间折算差价并扣款，立即生效。
  /// 用于新周期价格确实更高的升级（月付→年付、普通跨档升级）。
  chargeProratedPrice('CHARGE_PRORATED_PRICE'),

  /// 新订阅立即生效、按全价扣款，旧订阅剩余时间**直接作废**。
  /// 对用户不划算，本框架不推荐；保留枚举是为了在 S2 映射全量 Play 取值。
  withoutProration('WITHOUT_PRORATION'),

  /// 旧订阅继续到本周期结束，新订阅下个续订日才生效。
  /// 降级必须用它 —— 降级不要立即生效（用户已经为当前周期付过钱，
  /// 立即降级等于吞掉剩余权益，也容易触发退款/客诉）。
  deferred('DEFERRED');

  /// Play Billing SDK 里的常量名。
  final String apiName;

  const PlayReplacementMode(this.apiName);
}

/// App Store 订阅组里的变更行为（StoreKit 自己处理，这里写给接入方看）。
enum AppStoreChangeBehavior {
  /// 新订阅：走订阅组内普通购买。
  newSubscription,

  /// 订阅组内升级（档位更高，或同档位时长更长）：立即生效，
  /// StoreKit 按剩余时间比例退款 / 抵扣。
  upgradeImmediateProrated,

  /// 订阅组内降级：**下个续订日生效**，当前周期继续保留原权益。
  downgradeNextRenewal,

  /// 已经是同一订阅：不要重复下单，刷新 / 恢复购买即可。
  sameProductRenewal,

  /// 非消耗型商品（终身版）：独立购买，立即永久生效。
  /// 注意 App Store **不会自动取消**原订阅，要提示用户去「管理订阅」取消，
  /// 否则会继续被扣月费/年费。
  nonConsumableLifetime,

  /// 该操作在 App Store 没有对应行为（例如已买终身版后的变更）。
  notApplicable,
}

/// 为什么这次变更不能做（null = 可以做）。文案由 UI 层按这个枚举取。
enum ChangeBlocker {
  /// 当前已是终身版，不需要也不能再变更。
  alreadyLifetime,

  /// 当前已经是同一商品，无需重复购买。
  sameProduct,

  /// 当前商品或目标商品标了不可升降档。
  notChangeable,
}

/// 升降档策略 —— UI 按钮状态、S2/S3 商店调用参数都从这一份读。
class PlanChangeStrategy {
  final PlanChangeType type;
  final ChangeTiming timing;

  /// Google Play 的替换模式；null = 不走订阅替换（新购 / 同商品 / 转终身 / 不可变更）。
  final PlayReplacementMode? playReplacementMode;

  /// App Store 行为说明。
  final AppStoreChangeBehavior appStoreBehavior;

  /// 不能执行的原因；null 表示可执行。
  final ChangeBlocker? blocker;

  const PlanChangeStrategy({
    required this.type,
    required this.timing,
    required this.appStoreBehavior,
    this.playReplacementMode,
    this.blocker,
  });

  /// 这次变更是否允许执行。
  bool get allowed => blocker == null;

  /// 是否立即生效。
  bool get immediate => timing == ChangeTiming.immediate;
}

/// 给定当前订阅与目标商品，算出变更策略。**纯函数**，不依赖平台 SDK。
///
/// [current] 为 null 表示当前没有付费订阅（免费档；可以用
/// [resolveEntitlement] 的 `product` 传进来）。
///
/// 矩阵要点：
/// - 没有当前订阅 → 新购（`playReplacementMode` 为 null，标准购买流程）；
/// - 同档月付 → 年付 → 同档升级，立即生效；
/// - 跨档升级 → 立即生效（Play 用 `CHARGE_PRORATED_PRICE`；年付换月付新档时
///   新周期价格可能更低，改用 `WITH_TIME_PRORATION`）；
/// - 跨档降级 / 年付转月付 → 下周期生效（Play 用 `DEFERRED`，App Store 自动下周期）；
/// - 订阅 → 终身 → 独立的一次性购买（Play 不走订阅替换，也不支持用一次性商品
///   替换订阅；App Store 买断后要提醒用户取消旧订阅）；
/// - 同商品 → 不重复购买；
/// - 已买终身版后再买订阅 / 终身 → 不可变更；
/// - 订阅之间的变更要求当前与目标商品都 `changeable == true`。
PlanChangeStrategy planChangeStrategy({
  required StoreProduct? current,
  required StoreProduct target,
}) {
  // 1) 免费档 / 没有当前订阅 → 新购。
  if (current == null) {
    return PlanChangeStrategy(
      type: PlanChangeType.newPurchase,
      timing: ChangeTiming.immediate,
      appStoreBehavior: target.isLifetime
          ? AppStoreChangeBehavior.nonConsumableLifetime
          : AppStoreChangeBehavior.newSubscription,
    );
  }

  // 2) 当前已是终身版 —— 永久生效，没有可变更的余地。
  if (current.isLifetime) {
    return const PlanChangeStrategy(
      type: PlanChangeType.notAllowed,
      timing: ChangeTiming.immediate,
      appStoreBehavior: AppStoreChangeBehavior.notApplicable,
      blocker: ChangeBlocker.alreadyLifetime,
    );
  }

  // 3) 订阅 → 终身：独立的一次性商品购买，不是订阅替换。
  //    Play 的一次性商品无法用替换模式接替订阅；App Store 买断也不会自动
  //    取消订阅。两边都要提示用户去商店取消原订阅。
  if (target.isLifetime) {
    return const PlanChangeStrategy(
      type: PlanChangeType.subscriptionToLifetime,
      timing: ChangeTiming.immediate,
      appStoreBehavior: AppStoreChangeBehavior.nonConsumableLifetime,
    );
  }

  // 4) 当前与目标都是订阅。先处理同商品（同逻辑 id；或同档同周期等价商品）。
  if (current.id == target.id ||
      (current.tier == target.tier && current.period == target.period)) {
    return const PlanChangeStrategy(
      type: PlanChangeType.renewSame,
      timing: ChangeTiming.nextRenewal,
      appStoreBehavior: AppStoreChangeBehavior.sameProductRenewal,
      blocker: ChangeBlocker.sameProduct,
    );
  }

  // 5) 分类：档位优先，其次周期（同为月付/年付，剩下的只可能是月↔年）。
  final PlanChangeType type;
  if (target.tier > current.tier) {
    type = PlanChangeType.tierUpgrade;
  } else if (target.tier < current.tier) {
    type = PlanChangeType.downgrade;
  } else if (current.period == BillingPeriod.monthly &&
      target.period == BillingPeriod.yearly) {
    type = PlanChangeType.periodUpgrade;
  } else {
    type = PlanChangeType.downgrade; // 同档年付 → 月付
  }

  final isDowngrade = type == PlanChangeType.downgrade;

  // 6) Play 替换模式：
  //    - 降级用 DEFERRED（下周期才生效）；
  //    - 年付 → 更高档月付：新周期总价可能低于旧年付，CHARGE_PRORATED_PRICE
  //      可能被 Play 拒绝，改用 WITH_TIME_PRORATION 把剩余时间折过去；
  //    - 其余升级（月→年、月→更高档月/年）：新周期价格更高，用
  //      CHARGE_PRORATED_PRICE 立即折算差价。
  final PlayReplacementMode playMode;
  if (isDowngrade) {
    playMode = PlayReplacementMode.deferred;
  } else if (type == PlanChangeType.tierUpgrade &&
      current.period == BillingPeriod.yearly &&
      target.period == BillingPeriod.monthly) {
    playMode = PlayReplacementMode.withTimeProration;
  } else {
    playMode = PlayReplacementMode.chargeProratedPrice;
  }

  // 7) 商品本身是否允许被升降档（当前与目标都允许才放行）。
  final blocker =
      (!current.changeable || !target.changeable) ? ChangeBlocker.notChangeable : null;

  return PlanChangeStrategy(
    type: type,
    timing: isDowngrade ? ChangeTiming.nextRenewal : ChangeTiming.immediate,
    playReplacementMode: playMode,
    appStoreBehavior: isDowngrade
        ? AppStoreChangeBehavior.downgradeNextRenewal
        : AppStoreChangeBehavior.upgradeImmediateProrated,
    blocker: blocker,
  );
}
