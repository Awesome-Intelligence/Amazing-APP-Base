import 'package:demo/main.dart';
import 'package:demo/settings/theme_options_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart'
    show AppSettingsRow, BrandFooter, IosPalette, KitTheme, ThemeOptions;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  const iosSettings = AppSettings(
    themeStyle: ThemeStyle.ios26,
    language: AppLanguage.chinese,
  );

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.dragUntilVisible(
      finder,
      find.byType(ListView).last,
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('入口常量默认开启全部主题特性', (tester) async {
    expect(demoThemeOptions, const ThemeOptions());
  });

  testWidgets('设置页有主题选项入口，点击进入主题选项页', (tester) async {
    await pumpDemoApp(tester, initialLocation: '/settings');
    final entry = find.widgetWithText(AppSettingsRow, '主题选项');
    await scrollTo(tester, entry);

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(ThemeOptionsPage), findsOneWidget);
    expect(find.text('主题选项'), findsOneWidget);
  });

  testWidgets('主题选项页逐项拨动实时预览：强调色 / 玻璃 / 品牌页脚', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = await pumpDemoApp(
      tester,
      settings: iosSettings,
      initialLocation: '/settings/theme-options',
    );
    expect(store.themeOptions, const ThemeOptions());

    // 强调色：拨开后整棵树的 tokens.primary 立即变成演示强调色。
    await scrollTo(tester, find.text('自定义强调色'));
    await tester.tap(find.text('自定义强调色'));
    await tester.pumpAndSettle();
    expect(store.themeOptions.accentColor, ThemeOptionsPage.demoAccent);
    final pageContext = tester.element(find.byType(ThemeOptionsPage));
    expect(
      KitTheme.of(pageContext).colorScheme.primary,
      ThemeOptionsPage.demoAccent,
    );

    // 玻璃浮层：拨掉后不挂 BackdropFilter（实色回退）。
    await scrollTo(tester, find.text('玻璃浮层'));
    await tester.tap(find.text('玻璃浮层'));
    await tester.pumpAndSettle();
    expect(store.themeOptions.glassEffects, isFalse);
    expect(find.byType(BackdropFilter), findsNothing);

    // 品牌页脚：拨掉后预览区与设置页页脚都不渲染。
    await scrollTo(tester, find.text('品牌页脚'));
    expect(find.byType(BrandFooter), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('品牌页脚'));
    await tester.pumpAndSettle();
    expect(store.themeOptions.brandFooter, isFalse);
    expect(find.byType(BrandFooter), findsNothing);
  });

  testWidgets('主题选项页可切换简约黑白 iOS 配色并即时生效', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = await pumpDemoApp(
      tester,
      settings: iosSettings,
      initialLocation: '/settings/theme-options',
    );
    expect(store.themeOptions.iosPalette, IosPalette.system);

    await scrollTo(tester, find.text('简约黑白 iOS 配色'));
    await tester.tap(find.text('简约黑白 iOS 配色'));
    await tester.pumpAndSettle();
    expect(store.themeOptions.iosPalette, IosPalette.mono);
    final pageContext = tester.element(find.byType(ThemeOptionsPage));
    expect(KitTheme.of(pageContext).colorScheme.primary, const Color(0xFF000000));
  });

  testWidgets('入口声明 brandFooter: false 时设置页不显示 BrandFooter', (tester) async {
    await pumpDemoApp(
      tester,
      initialLocation: '/settings',
      themeOptions: const ThemeOptions(brandFooter: false),
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(find.text('关于'), findsNothing);
    expect(find.byType(BrandFooter), findsNothing);
    expect(find.text('Awesome Intelligence'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });
}
