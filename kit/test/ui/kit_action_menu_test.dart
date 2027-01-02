import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 长按锚点横排胶囊菜单 `KitAnchoredMenu`：
/// - 锚点上方弹出、点菜单项执行并收起、禁用项不响应；
/// - 点别处（遮罩）收起且不执行动作；
/// - 上方放不下自动翻到下方、水平夹在安全区内；热区 ≥ 44pt；
/// - 不走 Navigator 路由（不触发 canPop），宿主销毁自动移除。
void main() {
  late KitAnchoredMenuController controller;
  late List<String> taps;

  Future<void> pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    controller = KitAnchoredMenuController();
    addTearDown(controller.dispose);
    taps = <String>[];
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        home: Scaffold(
          body: Stack(
            children: [
              const Positioned.fill(child: SizedBox.expand()),
              KitAnchoredMenu(controller: controller),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<KitSelectionMenuItem> items() => [
    KitSelectionMenuItem(
      key: const ValueKey('am-copy'),
      label: '复制整答',
      onPressed: () => taps.add('copy'),
    ),
    KitSelectionMenuItem(
      key: const ValueKey('am-regen'),
      label: '重新生成',
      onPressed: () => taps.add('regen'),
    ),
    KitSelectionMenuItem(
      key: const ValueKey('am-speak'),
      label: '朗读',
      enabled: false,
      onPressed: () => taps.add('speak'),
    ),
  ];

  testWidgets('锚点唤出：默认贴在锚点上方，点动作执行并收起，禁用项不响应；热区 ≥ 44pt', (
    tester,
  ) async {
    await pumpHost(tester);
    expect(find.byKey(KitAnchoredMenu.menuKey), findsNothing);

    controller.open(anchor: const Offset(200, 420), items: items());
    await tester.pumpAndSettle();
    final menu = find.byKey(KitAnchoredMenu.menuKey);
    expect(menu, findsOneWidget);
    expect(find.text('复制整答'), findsOneWidget);
    expect(find.text('重新生成'), findsOneWidget);
    expect(find.text('朗读'), findsOneWidget);

    final rect = tester.getRect(menu);
    expect(rect.bottom, lessThanOrEqualTo(420), reason: '优先贴在锚点上方');
    expect(rect.top, greaterThanOrEqualTo(8), reason: '在安全区内');
    expect(rect.left, greaterThanOrEqualTo(8 - 0.01));
    expect(rect.right, lessThanOrEqualTo(390 - 8 + 0.01));

    for (final key in const ['am-copy', 'am-regen', 'am-speak']) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.height, greaterThanOrEqualTo(44), reason: '$key 热区高');
      expect(size.width, greaterThanOrEqualTo(44), reason: '$key 热区宽');
    }

    // 禁用项：不执行、不收起。
    await tester.tap(find.byKey(const ValueKey('am-speak')));
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
    expect(menu, findsOneWidget, reason: '禁用项点击不收菜单');

    // 可用项：先执行，菜单收起。
    await tester.tap(find.byKey(const ValueKey('am-copy')));
    await tester.pumpAndSettle();
    expect(taps, ['copy']);
    expect(menu, findsNothing);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('点别处收起，不执行任何动作', (tester) async {
    await pumpHost(tester);
    controller.open(anchor: const Offset(200, 420), items: items());
    await tester.pumpAndSettle();
    expect(find.byKey(KitAnchoredMenu.menuKey), findsOneWidget);

    await tester.tapAt(const Offset(20, 800));
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
    expect(find.byKey(KitAnchoredMenu.menuKey), findsNothing);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('贴近顶部自动翻到锚点下方，贴近右缘水平夹在屏内', (tester) async {
    await pumpHost(tester);
    controller.open(anchor: const Offset(384, 16), items: items());
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(KitAnchoredMenu.menuKey));
    expect(rect.top, greaterThanOrEqualTo(16), reason: '上方放不下 → 翻到锚点下方');
    expect(rect.right, lessThanOrEqualTo(390 - 8 + 0.01));
    expect(rect.left, greaterThanOrEqualTo(8 - 0.01));
  });

  testWidgets('不进 Navigator 路由（不增 canPop）；宿主销毁时自动移除', (tester) async {
    await pumpHost(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(nav.canPop(), isFalse);
    controller.open(anchor: const Offset(200, 420), items: items());
    await tester.pumpAndSettle();
    expect(find.byKey(KitAnchoredMenu.menuKey), findsOneWidget);
    expect(nav.canPop(), isFalse, reason: '锚点菜单不压路由栈');

    // 宿主销毁 → OverlayPortal 自动移除菜单。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(find.byKey(KitAnchoredMenu.menuKey), findsNothing);
    expect(find.byKey(KitAnchoredMenu.barrierKey), findsNothing);
  });
}
