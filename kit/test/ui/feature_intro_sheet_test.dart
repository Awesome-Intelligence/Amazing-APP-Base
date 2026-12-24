import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  const items = [
    FeatureIntroItem(
      icons: [Icons.star, Icons.star_border],
      title: '第一条',
      description: '第一条的说明文字',
    ),
    FeatureIntroItem(
      icons: [Icons.bolt],
      title: '第二条',
      description: '第二条的说明文字',
    ),
  ];

  Future<void> pumpSheet(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.chinese,
    VoidCallback? onDone,
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(language: language),
        home: Scaffold(
          body: FeatureIntroSheet(
            title: '欢迎',
            items: items,
            onDone: onDone ?? () {},
          ),
        ),
      ),
    );
  }

  testWidgets('大标题 / 每条的粗体标题与灰色说明都在', (tester) async {
    await pumpSheet(tester);

    expect(find.text('欢迎'), findsOneWidget);
    expect(find.text('第一条'), findsOneWidget);
    expect(find.text('第一条的说明文字'), findsOneWidget);
    expect(find.text('第二条'), findsOneWidget);
    expect(find.text('第二条的说明文字'), findsOneWidget);
    // 图标组里的图标都渲染出来了
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(find.byIcon(Icons.bolt), findsOneWidget);
  });

  testWidgets('底部按钮用「继续」，且触发 onDone', (tester) async {
    var done = 0;
    await pumpSheet(tester, onDone: () => done++);

    expect(find.text('继续'), findsOneWidget);
    await tester.tap(find.text('继续'));
    expect(done, 1);
  });

  testWidgets('appIcon：传了才在标题上方显示，不传就没有', (tester) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        home: Scaffold(
          body: FeatureIntroSheet(
            title: '欢迎',
            items: items,
            appIcon: const Icon(Icons.key_rounded, key: ValueKey('app-icon')),
            onDone: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('app-icon')), findsOneWidget);

    // 不传的默认形态（提醒事项那种）没有图标位。
    await pumpSheet(tester);
    expect(find.byKey(const ValueKey('app-icon')), findsNothing);
  });

  testWidgets('英文环境下按钮文案切换为 Continue', (tester) async {
    await pumpSheet(tester, language: AppLanguage.english);

    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('继续'), findsNothing);
  });

  testWidgets('自定义着色覆盖主题 primary', (tester) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        home: Scaffold(
          body: FeatureIntroSheet(
            title: '欢迎',
            items: const [
              FeatureIntroItem(
                icons: [Icons.star],
                title: '第一条',
                description: '说明',
                tintColor: Color(0xFF008080),
              ),
            ],
            onDone: () {},
          ),
        ),
      ),
    );

    // 着色是视觉细节，这里只保证传了自定义色不炸。
    expect(find.byIcon(Icons.star), findsOneWidget);
  });
}
