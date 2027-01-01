import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 设置页的少量互斥选项走下拉菜单（点行弹出、点选即生效），不再弹
/// 带「取消 / 确认」的模态选择框；非 iOS 主题仍保留原 SelectDialog 流程。
void main() {
  Future<AppSettings Function()> pumpSettings(WidgetTester tester) async {
    var current = const AppSettings(
      themeStyle: ThemeStyle.ios26,
      language: AppLanguage.chinese,
    );
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => KitAppShell(
          settings: current,
          home: SettingsScreen(
            settings: current,
            onSettingsChange: (s) => setState(() => current = s),
            onBackClick: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return () => current;
  }

  testWidgets('主题风格：点行弹菜单，点选即生效，不弹 SelectDialog', (tester) async {
    final read = await pumpSettings(tester);

    await tester.tap(find.text('主题风格'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectDialog), findsNothing, reason: '应走菜单而不是模态选择框');
    expect(find.text('瑞士'), findsOneWidget);

    await tester.tap(find.text('瑞士'));
    await tester.pumpAndSettle();
    expect(read().themeStyle, ThemeStyle.swiss);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('瑞士'), findsOneWidget, reason: '行右侧的值应更新为当前风格');
  });

  testWidgets('深浅模式：点行弹菜单，点选即生效并整棵树变深色', (tester) async {
    final read = await pumpSettings(tester);

    await tester.tap(find.text('深浅模式'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectDialog), findsNothing);
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(read().appearanceMode, AppearanceMode.dark);
    final context = tester.element(find.byType(SettingsScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(KitTheme.of(context).isDark, isTrue);
  });

  testWidgets('界面语言：点行弹菜单，点选 English 后文案切成英文', (tester) async {
    final read = await pumpSettings(tester);

    await tester.tap(find.text('界面语言'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectDialog), findsNothing);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(read().language, AppLanguage.english);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Theme style'), findsOneWidget);
  });
}
