import 'package:demo/onboarding/onboarding_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  const items = [
    FeatureIntroItem(
      icons: [Icons.star],
      title: '功能一',
      description: '功能一的说明',
    ),
  ];

  Future<void> pumpGate(
    WidgetTester tester, {
    required OnboardingStore store,
    String version = '1.0.0',
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        home: OnboardingGate(
          store: store,
          title: '欢迎',
          items: items,
          version: version,
          child: const Scaffold(body: Center(child: Text('业务页面'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('第一次启动：主界面可见，同时弹出半屏 sheet', (tester) async {
    await pumpGate(tester, store: MemoryOnboardingStore());

    // sheet 模式的语义：主界面就在底下，不像全屏引导那样把整个 app 替换掉。
    expect(find.text('业务页面'), findsOneWidget);
    expect(find.byType(FeatureIntroSheet), findsOneWidget);
    expect(find.text('欢迎'), findsOneWidget);
  });

  testWidgets('看过之后：直接进主界面，不弹 sheet', (tester) async {
    final store = MemoryOnboardingStore();
    await store.complete('1.0.0');
    await pumpGate(tester, store: store);

    expect(find.text('业务页面'), findsOneWidget);
    expect(find.byType(FeatureIntroSheet), findsNothing);
  });

  testWidgets('换版本：又会重新弹 sheet', (tester) async {
    final store = MemoryOnboardingStore();
    await store.complete('1.0.0');
    await pumpGate(tester, store: store, version: '2.0.0');

    expect(find.byType(FeatureIntroSheet), findsOneWidget);
  });

  testWidgets('点「继续」→ 落盘，sheet 关掉', (tester) async {
    final store = MemoryOnboardingStore();
    await pumpGate(tester, store: store);

    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();

    expect((await store.load()).isCompleted('1.0.0'), true);
    expect(find.byType(FeatureIntroSheet), findsNothing);
    expect(find.text('业务页面'), findsOneWidget);
  });
}
