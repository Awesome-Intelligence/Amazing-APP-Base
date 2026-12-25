import 'package:demo/demo_billing.dart';
import 'package:demo/demo_membership.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_membership/membership.dart'
    show BillingProvider, Product, PurchaseCancelled, PurchaseResult;
import 'package:material_ui/material_ui.dart' show Key;

import 'support.dart';

/// 付费流程的端到端验证：页头额度徽章 → 升级面板 → 买一单 → 档位和额度真的变。
///
/// 走的是真实路径（真实 `MembershipManager` + 假商店 `DemoBilling`），
/// 只把「平台支付通道」换成假的 —— 这和真机的差别只在网络那一段。
void main() {
  Future<void> pumpShell(WidgetTester tester, {BillingProvider? billing}) =>
      pumpDemoApp(tester, billing: billing, initialLocation: '/todo');

  /// 假商店有两处 `Future.delayed(300ms)`，pump 到足够长再 settle。
  Future<void> settlePurchase(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  /// 页头的额度徽章就是升级入口（免费/付费都在同一个地方）。
  Future<void> openUpgrade(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('membership-badge')));
    await tester.pumpAndSettle();
  }

  testWidgets('点额度徽章弹出档位面板，价格来自商店而不是本地拼的', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    expect(find.byType(UpgradeSheet), findsOneWidget);
    expect(find.text('高级版'), findsOneWidget);
    expect(find.text('¥28 / 月'), findsOneWidget);
    expect(find.text('专业版'), findsOneWidget);
    expect(find.text('¥68 / 月'), findsOneWidget);
    // 免费档没有商品，不该出现在升级页里
    expect(find.text('免费版'), findsNothing);
  });

  testWidgets('买高级版：面板关闭、档位变高级、额度涨到 100', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('剩 3 次'), findsOneWidget, reason: '页头显示当前额度');

    await openUpgrade(tester);
    // 两个档位都能买，点第一个（高级版）
    await tester.tap(find.text('购买').first);
    await settlePurchase(tester);

    expect(find.byType(UpgradeSheet), findsNothing, reason: '买完面板应收起');
    expect(find.textContaining('剩 100 次'), findsOneWidget, reason: '页头额度应更新');
    expect(find.textContaining('已开通 高级版'), findsOneWidget);
    expect(find.textContaining('已解锁导出'), findsOneWidget);

    // 方案名在升级面板顶部那行说明里。
    await openUpgrade(tester);
    expect(find.textContaining('当前方案：高级版'), findsOneWidget);
  });

  testWidgets('再打开面板时已买档位显示「当前方案」且点不动', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    await openUpgrade(tester);
    await tester.tap(find.text('购买').first);
    await settlePurchase(tester);

    // 买完之后页头徽章变成「剩 100 次」，再点它开面板。
    await tester.tap(find.byKey(const Key('membership-badge')));
    await tester.pumpAndSettle();

    expect(find.byType(UpgradeSheet), findsOneWidget);
    expect(find.text('当前方案'), findsOneWidget);
    // 专业版仍可买
    expect(find.text('购买'), findsOneWidget);

    await tester.tap(find.text('当前方案'), warnIfMissed: false);
    await settlePurchase(tester);
    // 点当前方案不会关面板，也不会再买一次 —— 聊天里那条「已开通」还是**一**条。
    // 重买会多出一条，所以数量本身就是断言。
    expect(find.byType(UpgradeSheet), findsOneWidget);
    expect(find.textContaining('已开通'), findsOneWidget);
  });

  testWidgets('没买过时恢复购买走失败分支，原因说清楚', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    await tester.tap(find.text('恢复购买'));
    await settlePurchase(tester);

    expect(find.byType(UpgradeSheet), findsNothing);
    expect(find.textContaining('恢复失败'), findsOneWidget);
    expect(find.textContaining('没有可恢复的购买'), findsOneWidget);
    expect(find.textContaining('剩 3 次'), findsOneWidget, reason: '失败不该改额度');
  });

  testWidgets('升级面板盖在底部页签之上：点「恢复购买」不会误触页签', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    await tester.tap(find.text('恢复购买'));
    await settlePurchase(tester);

    // 面板收起 ✓，但页面还在 —— 说明这一下点的是面板的按钮，不是底下的页签。
    expect(find.byType(UpgradeSheet), findsNothing);
    expect(find.text('待办助手'), findsOneWidget);
  });

  testWidgets('买过之后恢复购买能把档位拿回来', (tester) async {
    await pumpShell(tester);
    await tester.pumpAndSettle();
    await openUpgrade(tester);
    await tester.tap(find.text('购买').first);
    await settlePurchase(tester);

    await tester.tap(find.byKey(const Key('membership-badge')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢复购买'));
    await settlePurchase(tester);

    expect(find.textContaining('已恢复购买：高级版'), findsOneWidget);
  });

  test('假商店商品与 demo 商品目录的当前平台条目一一对齐', () async {
    final products = await DemoBilling().products();
    final expected = [
      for (final p in demoProductCatalog.productsFor(demoStorePlatform))
        p.storeId(demoStorePlatform)!,
    ];

    expect(products.map((p) => p.id).toList(), expected);
    expect(products.map((p) => p.id), contains('premium:monthly'));
    expect(products.every((p) => p.title.isNotEmpty), isTrue);
    expect(products.every((p) => p.price.isNotEmpty), isTrue);
  });

  testWidgets('partial：只展示查得到的档位并提示部分方案不可售', (tester) async {
    await pumpShell(
      tester,
      billing: _FakeBilling(
        storeProducts: const [
          Product(id: 'premium:monthly', title: '高级版', price: '¥28 / 月'),
          Product(id: 'premium:yearly', title: '高级版', price: '¥268 / 年'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    expect(find.byType(UpgradeSheet), findsOneWidget);
    expect(find.text('高级版'), findsOneWidget);
    expect(find.text('¥28 / 月'), findsOneWidget);
    // 专业版在假商店里查不到 → 不展示这一行，也不重复出月付/年付两行。
    expect(find.text('专业版'), findsNothing);
    expect(find.textContaining('部分方案当前地区不可售'), findsOneWidget);
  });

  testWidgets('noneAvailable：提示当前地区暂不可购买，不弹空面板', (tester) async {
    await pumpShell(tester, billing: _FakeBilling(storeProducts: const []));
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    expect(find.byType(UpgradeSheet), findsNothing);
    expect(find.text('当前地区暂不可购买'), findsOneWidget);
    expect(find.textContaining('稍后重试'), findsNothing);
  });

  testWidgets('storeUnavailable：提示稍后重试，和地区不卖区分', (tester) async {
    await pumpShell(tester, billing: _FakeBilling(throwOnProducts: true));
    await tester.pumpAndSettle();
    await openUpgrade(tester);

    expect(find.byType(UpgradeSheet), findsNothing);
    expect(find.text('商店暂时不可用，请稍后重试'), findsOneWidget);
    expect(find.text('当前地区暂不可购买'), findsNothing);
  });
}

/// 可注入的假商店：只控商品查询结果（空列表 = 地区没商品，抛异常 = 商店不可用）。
class _FakeBilling implements BillingProvider {
  _FakeBilling({this.storeProducts = const [], this.throwOnProducts = false});

  final List<Product> storeProducts;
  final bool throwOnProducts;

  @override
  Future<List<Product>> products() async {
    if (throwOnProducts) throw StateError('商店不可用');
    return storeProducts;
  }

  @override
  Future<PurchaseResult> purchase(String productId) async =>
      const PurchaseCancelled();

  @override
  Future<PurchaseResult> restorePurchases() async => const PurchaseCancelled();
}
