import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_membership/membership.dart';
import 'package:material_ui/material_ui.dart';

import '../demo_membership.dart';

/// 档位显示名（demo 业务文案）。
String demoPlanLabel(String planId) => switch (planId) {
      'premium' => '高级版',
      'pro' => '专业版',
      _ => '免费版',
    };

/// 打开现有的升级面板（档位对比 + 购买 + 恢复购买）。
///
/// 页头额度徽章、导出 / 主题权益拦截共用这一份 —— 被权益挡住时直接弹它，
/// 不另造一套付费墙。
Future<void> showDemoUpgradePanel(
  BuildContext context, {
  required MembershipManager membership,
  required BillingProvider billing,
  required void Function(String message) onNotice,
  required void Function(String message) onResult,
  VoidCallback? onChanged,
}) async {
  final remaining = await membership.remaining('ai');
  final paywall = await queryPaywallState(
    catalog: demoProductCatalog,
    platform: demoStorePlatform,
    provider: billing,
  );
  if (!context.mounted) return;

  switch (paywall.availability) {
    case PaywallAvailability.noneAvailable:
      onNotice('当前地区暂不可购买');
      return;
    case PaywallAvailability.storeUnavailable:
      onNotice('商店暂时不可用，请稍后重试');
      return;
    case PaywallAvailability.available:
    case PaywallAvailability.partial:
      break;
  }

  final options = _planOptionsFromPaywall(paywall);
  if (options.isEmpty) {
    onNotice('商店里没有可购买的档位');
    return;
  }

  final note = [
    '当前方案：${demoPlanLabel(membership.plan.id)} · '
        '${remaining == null ? '不限次' : '今天还剩 $remaining 次'}',
    if (paywall.showPartialNotice) '部分方案当前地区不可售',
  ].join('\n');

  await ui.UpgradeSheet.show(
    context,
    options: options,
    currentPlanId: membership.plan.id,
    note: note,
    onPurchase: (planId) async {
      final item = _representativeItem(paywall, planId);
      final productId = item?.storeProduct?.id ?? planId;
      final result = await membership.purchase(billing, productId);
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      onChanged?.call();
      onResult(switch (result) {
        PurchaseSuccess() => '已开通 ${demoPlanLabel(membership.plan.id)}：AI 额度提升到每天 '
            '${membership.plan.limits['ai']?.limit} 次'
            '${membership.has('export') ? '，已解锁导出' : ''}',
        PurchaseCancelled() => '已取消购买',
        PurchasePending() => '购买处理中，稍后会到账',
        PurchaseFailed(:final reason) => '购买失败：$reason',
      });
    },
    onRestore: () async {
      final result = await membership.restore(billing);
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      onChanged?.call();
      onResult(switch (result) {
        PurchaseSuccess() => '已恢复购买：${demoPlanLabel(membership.plan.id)}',
        PurchaseCancelled() => '已取消恢复',
        PurchasePending() => '恢复处理中',
        PurchaseFailed(:final reason) => '恢复失败：$reason',
      });
    },
  );
}

/// 从可选商品里为某个档位挑一个代表商品（月付 > 年付 > 终身）。
PaywallItem? _representativeItem(PaywallState state, String planId) {
  int rank(BillingPeriod period) => switch (period) {
        BillingPeriod.monthly => 0,
        BillingPeriod.yearly => 1,
        BillingPeriod.lifetime => 2,
      };
  PaywallItem? best;
  var bestRank = 3;
  for (final item in state.selectableItems) {
    if (item.product.planId != planId) continue;
    final r = rank(item.product.period);
    if (best == null || r < bestRank) {
      best = item;
      bestRank = r;
    }
  }
  return best;
}

/// 把付费墙状态里的可买商品翻成档位级选项：每个档位一行。
List<PlanOption> _planOptionsFromPaywall(PaywallState state) {
  final options = <PlanOption>[];
  for (final plan in demoPlanCatalog.paid) {
    final item = _representativeItem(state, plan.id);
    if (item == null) continue;
    final storeProduct = item.storeProduct!;
    options.add(
      PlanOption(
        plan: plan,
        title: storeProduct.title,
        price: storeProduct.price,
        features: defaultFeatures(plan),
      ),
    );
  }
  return options;
}
