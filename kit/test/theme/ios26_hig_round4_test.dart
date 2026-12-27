import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 第四轮「iOS 26/27 组件目录 HIG 收尾」回归测试：
/// 锁定内容层关闭水波纹、按压态与「减少明亮效果」、玻璃 44pt 热区、
/// 菜单不可用项与子菜单层级、标签栏只做导航、以及动效 token 统一。
void main() {
  Future<void> pumpIos(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    bool reduceBrightness = false,
    bool reducedMotion = false,
    bool reduceTransparency = false,
  }) {
    final tokens = tokensFor(ThemeStyle.ios26, dark);
    return tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: Builder(
          builder: (context) => KitTheme(
            tokens: tokens,
            reduceBrightness: reduceBrightness,
            reducedMotion: reducedMotion,
            reduceTransparency: reduceTransparency,
            child: KitStringsScope(
              strings: KitStrings.forLanguage(AppLanguage.chinese),
              child: Scaffold(body: child),
            ),
          ),
        ),
      ),
    );
  }

  /// 断言当前树里所有 InkWell 都关闭了 Material 水波纹、保留系统按压高亮。
  void expectNoRipple(WidgetTester tester) {
    final wells = tester.widgetList<InkWell>(find.byType(InkWell));
    expect(wells, isNotEmpty);
    for (final well in wells) {
      expect(
        well.splashColor,
        Colors.transparent,
        reason: 'iOS 26 内容层控件应关闭 Material 水波纹',
      );
      expect(
        well.highlightColor,
        isNotNull,
        reason: 'HIG Buttons 要求自定义控件始终有按压状态',
      );
    }
  }

  group('iOS 26 内容层按压反馈', () {
    testWidgets('内容与表单可点控件关闭水波纹、改系统按压高亮', (tester) async {
      final cases = <String, Widget>{
        'SmallSecondaryButton': SmallSecondaryButton(
          text: '稍后',
          onPressed: () {},
        ),
        'TagText': TagText(
          text: '工作',
          color: Colors.blue,
          onTap: () {},
        ),
        'KitFilterChip': KitFilterChip(
          title: '今天',
          isSelected: false,
          onTap: () {},
        ),
        'ToggleRow': ToggleRow(
          title: '提醒',
          isChecked: false,
          onCheckedChange: (_) {},
        ),
        'AddListItem': AddListItem(text: '添加', onTap: () {}),
        'AppCard': AppCard(onTap: () {}, child: const Text('卡片')),
        'AppSettingsRow': AppSettingsRow(
          title: '设置',
          icon: Icons.settings_outlined,
          onClick: () {},
        ),
        'Header 标题': Header(title: '标题', onTitleClick: () {}),
        'Header 按钮组': Header(
          title: '标题',
          action1: IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {},
          ),
          action2: IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {},
          ),
        ),
      };

      for (final entry in cases.entries) {
        await pumpIos(tester, entry.value);
        expectNoRipple(tester);
      }
    });

    testWidgets('alert 主按钮在「减少明亮效果」下收敛按压闪亮', (tester) async {
      Widget bar() => Center(
            child: Ios26AlertButtonBar(
              cancelText: '取消',
              confirmText: '删除',
              onCancel: () {},
              onConfirm: () {},
              destructive: false,
            ),
          );
      // 用同一个树结构分别取 prominent 与非 prominent 的按压高亮。
      await pumpIos(tester, bar());
      final normal = tester
          .widgetList<InkWell>(find.byType(InkWell))
          .map((w) => w.highlightColor!)
          .toList();
      expect(normal.length, 2);
      expect(normal.any((c) => c == Colors.white.withValues(alpha: 0.18)), isTrue);

      await pumpIos(
        tester,
        bar(),
        reduceBrightness: true,
      );
      final quiet = tester
          .widgetList<InkWell>(find.byType(InkWell))
          .map((w) => w.highlightColor!)
          .toList();
      expect(
        quiet.any((c) => c == Colors.white.withValues(alpha: 0.18)),
        isFalse,
        reason: '减少明亮效果开启时不得出现白色按压闪亮',
      );
      expect(quiet.every((c) => c.r == 0), isTrue);
    });

    testWidgets('ComposerField 发送按钮有按压态且点击只触发一次', (tester) async {
      var sent = 0;
      await pumpIos(
        tester,
        ComposerField(
          value: '',
          onValueChange: (_) {},
          placeholder: '输入消息',
          onMicTap: () {},
          micContentDescription: '语音输入',
          onSubmit: () => sent++,
        ),
      );
      await tester.enterText(find.byType(TextField), '你好');
      await tester.pump();
      final sendInk = find.ancestor(
        of: find.byIcon(kSfSymbolIcons[Icons.arrow_upward]!),
        matching: find.byType(InkWell),
      );
      expect(sendInk, findsOneWidget);
      final well = tester.widget<InkWell>(sendInk);
      expect(well.splashColor, Colors.transparent);
      expect(well.highlightColor, isNotNull);

      await tester.tap(sendInk);
      await tester.pump();
      expect(sent, 1);
    });
  });

  group('iOS 26/27 控件规范收尾', () {
    testWidgets('可点击 LiquidGlass 保底 44×44pt 触控热区', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: LiquidGlass(
            onTap: () {},
            semanticLabel: '小按钮',
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      );
      final rect = tester.getRect(find.byType(LiquidGlass).first);
      expect(rect.width, greaterThanOrEqualTo(44));
      expect(rect.height, greaterThanOrEqualTo(44));
    });

    testWidgets('菜单不可用项显示变暗且不可点', (tester) async {
      var tapped = -1;
      await pumpIos(
        tester,
        Center(
          child: SimpleMenuButton(
            items: [
              SimpleMenuItem(title: '可用'),
              SimpleMenuItem(title: '不可用', enabled: false),
            ],
            onItemSelected: (parent, sub) => tapped = parent,
          ),
        ),
      );
      await tester.tap(find.byType(SimpleMenuButton));
      await tester.pumpAndSettle();
      expect(find.text('不可用'), findsOneWidget);
      await tester.tap(find.text('不可用'));
      await tester.pumpAndSettle();
      expect(tapped, -1);
    });

    testWidgets('菜单子菜单最多一层', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: SimpleMenuButton(
            items: [
              SimpleMenuItem(
                title: '一级',
                subItems: [
                  SimpleMenuItem(
                    title: '二级',
                    subItems: [SimpleMenuItem(title: '三级')],
                  ),
                ],
              ),
            ],
            onItemSelected: (parent, sub) {},
          ),
        ),
      );
      await tester.tap(find.byType(SimpleMenuButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('一级'));
      await tester.pumpAndSettle();
      expect(find.text('二级'), findsOneWidget);
      await tester.tap(find.text('二级'));
      await tester.pumpAndSettle();
      expect(find.text('三级'), findsNothing, reason: 'HIG Menus 要求子菜单最多一层');
    });

    testWidgets('iOS 26 标签栏忽略 alwaysFilled 动作项，保留文字标签', (tester) async {
      await pumpIos(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNavigation(
            selectedIndex: 0,
            onItemSelected: (_) {},
            items: const [
              BottomNavItem(label: '首页', icon: Icons.home_outlined),
              BottomNavItem(
                label: '添加',
                icon: Icons.add,
                alwaysFilled: true,
              ),
            ],
          ),
        ),
      );
      expect(find.text('首页'), findsOneWidget);
      expect(find.text('添加'), findsOneWidget,
          reason: 'HIG Tab bars 只做导航，动作按钮不能挤占标签栏');
    });

    testWidgets('减动效下骨架屏不脉动', (tester) async {
      await pumpIos(
        tester,
        const Center(child: SkeletonTextLine(width: 120)),
        reducedMotion: true,
      );
      final opacity = tester.widget<FadeTransition>(find.byType(FadeTransition));
      expect(opacity.opacity.value, 1.0);
      await tester.pump(const Duration(milliseconds: 600));
      expect(opacity.opacity.value, 1.0);
    });
  });
}
