import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  List<OnboardingPage> pages() => const [
        OnboardingPage(icon: Icons.star, title: '第一页', body: '第一页说明'),
        OnboardingPage(icon: Icons.rocket_launch, title: '第二页', body: '第二页说明'),
      ];

  Future<void> pumpFlow(
    WidgetTester tester, {
    required VoidCallback onFinish,
    VoidCallback? onSkip,
    bool skip = true,
    AppLanguage language = AppLanguage.chinese,
    bool reducedMotion = false,
  }) {
    return tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(language: language, reducedMotion: reducedMotion),
        home: Scaffold(
          body: OnboardingFlow(
            pages: pages(),
            onFinish: onFinish,
            onSkip: skip ? (onSkip ?? () {}) : null,
          ),
        ),
      ),
    );
  }

  testWidgets('首屏：第一页内容 + 跳过 + 继续，没有圆点语义之外的第二页', (tester) async {
    await pumpFlow(tester, onFinish: () {});

    expect(find.text('第一页'), findsOneWidget);
    expect(find.text('第一页说明'), findsOneWidget);
    expect(find.text('跳过'), findsOneWidget);
    expect(find.text('继续'), findsOneWidget);
    expect(find.text('开始使用'), findsNothing);
  });

  testWidgets('点继续翻到第二页，按钮变「开始使用」', (tester) async {
    await pumpFlow(tester, onFinish: () {});

    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();

    expect(find.text('第二页'), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget);
    expect(find.text('继续'), findsNothing);
  });

  testWidgets('最后一页点「开始使用」触发 onFinish', (tester) async {
    var finished = 0;
    await pumpFlow(tester, onFinish: () => finished++);

    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始使用'));

    expect(finished, 1);
  });

  testWidgets('跳过按钮触发 onSkip', (tester) async {
    var skipped = 0;
    await pumpFlow(tester, onFinish: () {}, onSkip: () => skipped++);
    await tester.tap(find.text('跳过'));
    expect(skipped, 1);
  });

  testWidgets('不传 onSkip 时没有跳过按钮', (tester) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(),
        home: Scaffold(
          body: OnboardingFlow(pages: pages(), onFinish: () {}),
        ),
      ),
    );
    expect(find.text('跳过'), findsNothing);
  });

  testWidgets('英文文案跟随 KitStrings', (tester) async {
    await pumpFlow(tester, onFinish: () {}, language: AppLanguage.english);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('减动效下翻页仍能到第二页', (tester) async {
    await pumpFlow(tester, onFinish: () {}, reducedMotion: true);
    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();
    expect(find.text('第二页'), findsOneWidget);
  });

  testWidgets('自定义插画替代默认图标区', (tester) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        home: Scaffold(
          body: OnboardingFlow(
            pages: [
              OnboardingPage(
                icon: Icons.star,
                title: '自定义',
                body: '说明',
                illustration: const Text('我的插画'),
              ),
            ],
            onFinish: () {},
          ),
        ),
      ),
    );
    expect(find.text('我的插画'), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget);
    expect(find.text('继续'), findsNothing);
  });
}
