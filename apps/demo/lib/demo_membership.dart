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
