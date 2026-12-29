import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppNotification, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 第三轮「iOS 26/27 最新 HIG 全组件目录」回归测试：
/// 锁定 Liquid Glass 透明度滑块、减少明亮效果、深色系统色、
/// 内容层与列表类组件的触控热区、分隔线、语义与对比度。
void main() {
  Future<void> pumpIos(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    bool reduceBrightness = false,
    LiquidGlassTintLevel tintLevel = LiquidGlassTintLevel.regular,
  }) {
    final tokens = tokensFor(ThemeStyle.ios26, dark);
    return tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: Builder(
          builder: (context) => KitTheme(
            tokens: tokens,
            reduceBrightness: reduceBrightness,
            glassTintLevel: tintLevel,
            child: KitStringsScope(
              strings: KitStrings.forLanguage(AppLanguage.chinese),
              child: Scaffold(body: child),
            ),
          ),
        ),
      ),
    );
  }

  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// 取 LiquidGlass 内底部填充ColoredBox 的 alpha（第一层即 fillColor）。
  double glassFillAlpha(WidgetTester tester) {
    final boxes = tester.widgetList<ColoredBox>(
      find.descendant(
        of: find.byType(LiquidGlass).first,
        matching: find.byType(ColoredBox),
      ),
    );
    return boxes.first.color.a;
  }

  group('iOS 27 Liquid Glass 材质演进', () {
    testWidgets('透明度滑块三档：clear < regular < tinted 的染色强度递增', (tester) async {
      await pumpIos(
        tester,
        const LiquidGlass(child: SizedBox(width: 60, height: 44)),
        tintLevel: LiquidGlassTintLevel.clear,
      );
      final clearAlpha = glassFillAlpha(tester);
      expect(find.byType(BackdropFilter), findsOneWidget);

      await pumpIos(
        tester,
        const LiquidGlass(child: SizedBox(width: 60, height: 44)),
        tintLevel: LiquidGlassTintLevel.regular,
      );
      final regularAlpha = glassFillAlpha(tester);

      await pumpIos(
        tester,
        const LiquidGlass(child: SizedBox(width: 60, height: 44)),
        tintLevel: LiquidGlassTintLevel.tinted,
      );
      final tintedAlpha = glassFillAlpha(tester);

      expect(regularAlpha, greaterThan(clearAlpha));
      expect(tintedAlpha, greaterThan(regularAlpha));
      expect(tintedAlpha, greaterThanOrEqualTo(0.55));
    });

    testWidgets('减少明亮效果开启时按压不产生亮度闪动', (tester) async {
      await pumpIos(
        tester,
        LiquidGlass(
          onTap: () {},
          semanticLabel: '按钮',
          child: const SizedBox(width: 60, height: 44),
        ),
        reduceBrightness: true,
      );
      final detector = tester.widget<GestureDetector>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(GestureDetector),
        ),
      );
      detector.onTapDown!(TapDownDetails());
      await tester.pump();
      final opacity = tester.widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 1.0);
    });
  });

  group('iOS 26/27 组件目录 HIG 第三轮', () {
    testWidgets('AppSettingsIcon 近黑砖 + 语义彩色符号且符号对比 ≥3:1', (tester) async {
      for (final dark in [false, true]) {
        final tokens = tokensFor(ThemeStyle.ios26, dark);
        await pumpIos(
          tester,
          AppSettingsIcon(
            icon: Icons.wifi,
            contentColor: tokens.colorScheme.onSurfaceVariant,
          ),
          dark: dark,
        );
        final icon = tester.widget<Icon>(find.byType(Icon));
        final container = tester.widget<Container>(
          find.ancestor(
            of: find.byType(Icon),
            matching: find.byType(Container),
          ),
        );
        final bg = (container.decoration! as BoxDecoration).color!;
        // 新版 iOS 系统设置：近黑砖 + 语义彩色符号（Wi‑Fi 蓝）。
        expect(
          bg,
          dark ? Ios26Colors.settingsTileDark : Ios26Colors.settingsTileLight,
        );
        expect(icon.color, Ios26Colors.blueDark);
        expect(contrast(icon.color!, bg), greaterThanOrEqualTo(3.0));
        expect(container.constraints?.maxWidth, 27);
      }

      // 未收录语义的图标走中性灰符号，仍保持 ≥3:1。
      await pumpIos(
        tester,
        AppSettingsIcon(
          icon: Icons.person_outline,
          contentColor: tokensFor(
            ThemeStyle.ios26,
            true,
          ).colorScheme.onSurfaceVariant,
        ),
        dark: true,
      );
      final grayIcon = tester.widget<Icon>(find.byType(Icon));
      expect(grayIcon.color, Ios26Colors.grayLight);
      expect(
        contrast(grayIcon.color!, Ios26Colors.settingsTileDark),
        greaterThanOrEqualTo(3.0),
      );
    });

    testWidgets('AppSettingsRow 与 AppIconTile 具备 44pt 热区与按压高亮', (tester) async {
      await pumpIos(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSettingsRow(
              title: '外观',
              icon: Icons.palette_outlined,
              onClick: () {},
            ),
            AppIconTile(icon: Icons.star_outline, label: '收藏', onClick: () {}),
          ],
        ),
      );
      final settingsInk = tester.widget<InkWell>(
        find.ancestor(of: find.text('外观'), matching: find.byType(InkWell)),
      );
      expect(settingsInk.highlightColor, isNotNull);
      expect(
        tester.getSize(find.byType(AppSettingsRow)).height,
        greaterThanOrEqualTo(44),
      );

      final tileInk = tester.widget<InkWell>(
        find.ancestor(of: find.text('收藏'), matching: find.byType(InkWell)),
      );
      expect(tileInk.highlightColor, isNotNull);
      expect(
        tester.getSize(find.byType(AppIconTile)).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.label == '收藏',
        ),
        findsOneWidget,
      );
    });

    testWidgets('SelectDropdown 菜单项 ≥44pt 且选中勾选在标题左侧', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: SizedBox(
            width: 240,
            child: SelectDropdown<String>(
              options: const [
                DropdownOption(label: '全部', value: 'all'),
                DropdownOption(label: '工作', value: 'work'),
              ],
              selectedOption: 'all',
              onOptionSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      // 展开后字段显示项与菜单项都有 DropdownMenuItem，取最后一个（下拉菜单中的）。
      final item = find.widgetWithText(DropdownMenuItem<String>, '全部').last;
      expect(tester.getSize(item).height, greaterThanOrEqualTo(44));
      final itemIcon = find.descendant(of: item, matching: find.byType(Icon));
      expect(itemIcon, findsOneWidget);
      expect(
        tester.getTopLeft(itemIcon).dx,
        lessThan(tester.getTopLeft(find.text('全部').last).dx),
      );
    });

    testWidgets('SelectDropdown 未选中时提示文字只绘制一次', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: SizedBox(
            width: 240,
            child: SelectDropdown<String>(
              options: const [DropdownOption(label: '全部', value: 'all')],
              selectedOption: null,
              onOptionSelected: (_) {},
            ),
          ),
        ),
      );
      expect(
        find.text(
          KitStrings.forLanguage(AppLanguage.chinese).selectPlaceholder,
        ),
        findsOneWidget,
      );
    });

    testWidgets('AppListItem 进度条走 LinearProgressBar 且有按压高亮', (tester) async {
      await pumpIos(
        tester,
        SizedBox(
          width: 320,
          child: AppListItem(headlineText: '整理相册', progress: 0.4, onTap: () {}),
        ),
      );
      expect(find.byType(LinearProgressBar), findsOneWidget);
      expect(
        tester.getSize(find.byType(LinearProgressBar)).height,
        closeTo(6, 0.5),
      );
      final ink = tester.widget<InkWell>(find.byType(InkWell));
      expect(ink.highlightColor, isNotNull);
    });

    testWidgets('AppNotificationList 0.5pt 缩进分隔线且行高 ≥44pt', (tester) async {
      await pumpIos(
        tester,
        SizedBox(
          width: 360,
          child: AppNotificationList(
            notifications: [
              AppNotification(
                id: 'n1',
                title: '提醒',
                body: '下午三点开会',
                createdAt: DateTime(2026, 12, 26, 10),
              ),
              AppNotification(
                id: 'n2',
                title: '系统',
                body: '备份完成',
                createdAt: DateTime(2026, 12, 26, 9),
                read: true,
              ),
            ],
            onTap: (_) {},
          ),
        ),
      );
      final divider = tester.widget<Divider>(find.byType(Divider).first);
      expect(divider.thickness, 0.5);
      expect(divider.indent, 37);
      final ink = tester.widget<InkWell>(find.byType(InkWell).first);
      expect(ink.highlightColor, isNotNull);
      expect(
        tester.getSize(find.byType(InkWell).first).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('OfflineBanner / UpdateBanner 提供实时播报语义', (tester) async {
      await pumpIos(tester, const OfflineBanner(offline: true));
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
        findsOneWidget,
      );

      await pumpIos(
        tester,
        UpdateBanner(latestVersion: '2.0.0', onUpdate: () {}, onDismiss: () {}),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
        findsOneWidget,
      );
    });

    testWidgets('IllustratedEmptyState 装饰图标排除读屏语义', (tester) async {
      await pumpIos(
        tester,
        const IllustratedEmptyState(icon: Icons.inbox_outlined, title: '还没有记录'),
      );
      expect(
        find.ancestor(
          of: find.byType(Icon),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ScrollEdgeEffect 加强边缘漫射（靠栏侧雾度 ≥0.8）', (tester) async {
      await pumpIos(tester, const ScrollEdgeEffect(visible: true));
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(ScrollEdgeEffect),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final gradient = (box.decoration as BoxDecoration).gradient!;
      expect(gradient.colors.first.a, greaterThanOrEqualTo(0.8));
    });

    testWidgets('AppCard 可点态有系统按压高亮', (tester) async {
      await pumpIos(tester, AppCard(onTap: () {}, child: const Text('内容')));
      final ink = tester.widget<InkWell>(find.byType(InkWell));
      expect(ink.highlightColor, isNotNull);
      expect(ink.splashColor, Colors.transparent);
    });
  });
}
