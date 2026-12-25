import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:kit_membership/membership.dart';

/// demo 的档位表：免费档每天 3 次 AI；高级 / 专业档解锁更多次数与权益。
///
/// 档位表写在代码里而不是从服务器下发 —— 下发的话额度上限能被随便改。
final PlanCatalog demoPlanCatalog = PlanCatalog([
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

/// demo 的商品目录：免费档在档位表里（不占商店商品），付费侧五个商品。
///
/// - 标准（premium）/ 专业（pro）各有月付、年付两个订阅；
/// - 终身版是专业档的一次性买断商品（Google Play 用一次性商品，App Store 用非消耗型）；
/// - Google Play 的 `订阅id:basePlanId` 把月付 / 年付 base plan 分开，
///   只写订阅 id 的话两个月付周期在 Play 里会被当成同一个商品。
final ProductCatalog demoProductCatalog = ProductCatalog([
  const StoreProduct(
    id: 'premium_monthly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.monthly,
    googlePlayId: 'premium:monthly',
    appStoreId: 'com.example.todo.premium.monthly',
  ),
  const StoreProduct(
    id: 'premium_yearly',
    planId: 'premium',
    tier: 1,
    period: BillingPeriod.yearly,
    googlePlayId: 'premium:yearly',
    appStoreId: 'com.example.todo.premium.yearly',
  ),
  const StoreProduct(
    id: 'pro_monthly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.monthly,
    googlePlayId: 'pro:monthly',
    appStoreId: 'com.example.todo.pro.monthly',
  ),
  const StoreProduct(
    id: 'pro_yearly',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.yearly,
    googlePlayId: 'pro:yearly',
    appStoreId: 'com.example.todo.pro.yearly',
  ),
  // 终身版买断后不可升降档；订阅转终身走独立购买流程（见计划变更策略）。
  const StoreProduct(
    id: 'pro_lifetime',
    planId: 'pro',
    tier: 2,
    period: BillingPeriod.lifetime,
    googlePlayId: 'pro_lifetime',
    appStoreId: 'com.example.todo.pro.lifetime',
    changeable: false,
  ),
]);

/// 按运行时平台选商店：Android → Google Play；iOS / macOS → App Store。
///
/// 其余平台（桌面 / Web / 测试默认）继续走 Google Play 目录，保持现有
/// 假商店流程与测试不变。
StorePlatform demoStorePlatformFor(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
        ? StorePlatform.appStore
        : StorePlatform.googlePlay;

/// demo 当前运行平台对应的商店（测试环境默认返回 Google Play）。
StorePlatform get demoStorePlatform => demoStorePlatformFor(defaultTargetPlatform);

/// Android 应用包名（与 `apps/demo/android/app/build.gradle.kts` 的
/// `applicationId` 对齐）—— Google Play 管理订阅页 URL 要用。
const String demoAndroidPackageName = 'com.androidkit.demo';
