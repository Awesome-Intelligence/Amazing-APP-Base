/// kit 的 **支付平台适配层**（Flutter 层，独立于纯 Dart 的 `kit.dart`）。
///
/// 为什么不放进 `kit-membership`：会员框架是纯 Dart、零依赖，不能引
/// `in_app_purchase` 这类平台插件；也不用混进 `kit_ui.dart`（支付不是 UI）。
/// 各端 app 按需 `import 'package:kit/kit_billing.dart'` 并注入自己的
/// 商品目录与包名。
///
/// 当前实现：
/// - `GooglePlayBillingProvider` —— Google Play Billing（S2）；
/// - `googlePlaySubscriptionManagementUri` —— Play 订阅管理页 URL 构造；
/// - `AppStoreBillingProvider` —— App Store StoreKit（S3）；
/// - `appStoreSubscriptionManagementUri` —— App Store 订阅管理页 URL 构造。
///
/// 类型（`BillingProvider` / `ProductCatalog` / `PlanCatalog` 等）来自
/// `kit_membership`，这里只导出适配层本身。
library kit_billing;

export 'package:kit_membership/membership.dart'
    show
        BillingPeriod,
        BillingProvider,
        Plan,
        PlanCatalog,
        Product,
        ProductCatalog,
        PurchaseCancelled,
        PurchaseFailed,
        PurchasePending,
        PurchaseResult,
        PurchaseSuccess,
        StorePlatform,
        StoreProduct;

export 'src/billing/app_store_billing_provider.dart';
export 'src/billing/google_play_billing_provider.dart';
