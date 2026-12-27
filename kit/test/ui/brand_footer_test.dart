import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpFooter(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    AppLanguage language = AppLanguage.chinese,
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          language: language,
          appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
        ),
        home: Scaffold(body: Center(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('渲染 App 名称、logo、版本号与公司字标', (tester) async {
    await pumpFooter(
      tester,
      BrandFooter(
        appName: '待办助手',
        appLogo: Icon(Icons.check_circle_outline),
        version: '1.2.0',
        onOpenWebsite: _noop,
      ),
    );

    expect(find.text('待办助手'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.text('版本 1.2.0'), findsOneWidget);
    expect(find.text('Awesome Intelligence'), findsOneWidget);
    expect(BrandFooter.defaultWebsiteUrl, 'https://awesomeintelligence.top');
  });

  testWidgets('点击字标用默认官网地址触发回调；可自定义字标与地址', (tester) async {
    String? opened;
    await pumpFooter(
      tester,
      BrandFooter(onOpenWebsite: (url) async => opened = url),
    );

    await tester.tap(find.text('Awesome Intelligence'));
    await tester.pump();
    expect(opened, BrandFooter.defaultWebsiteUrl);

    opened = null;
    await pumpFooter(
      tester,
      BrandFooter(
        brandName: 'Acme Labs',
        websiteUrl: 'https://example.com',
        onOpenWebsite: (url) async => opened = url,
      ),
    );

    expect(find.text('Acme Labs'), findsOneWidget);
    await tester.tap(find.text('Acme Labs'));
    await tester.pump();
    expect(opened, 'https://example.com');
  });

  testWidgets('不传回调时只展示，点击不报错', (tester) async {
    await pumpFooter(tester, const BrandFooter(appName: '待办助手'));

    expect(find.text('Awesome Intelligence'), findsOneWidget);
    await tester.tap(find.text('Awesome Intelligence'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('英文文案：版本号与无障碍标签走 KitStrings', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFooter(
      tester,
      BrandFooter(version: '1.2.0', onOpenWebsite: _noop),
      language: AppLanguage.english,
    );

    expect(find.text('Version 1.2.0'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Open Awesome Intelligence website'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('深色模式保持黑字白底', (tester) async {
    await pumpFooter(tester, BrandFooter(onOpenWebsite: _noop), dark: true);

    final text = tester.widget<Text>(find.text('Awesome Intelligence'));
    expect(text.style?.color, Colors.black);

    final pill = tester.widget<Material>(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Material),
      ),
    );
    expect(pill.color, Colors.white);
  });
}

Future<void> _noop(String url) async {}
