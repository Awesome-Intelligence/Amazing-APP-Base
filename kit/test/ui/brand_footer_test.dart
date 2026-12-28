import 'package:flutter/services.dart';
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
    ThemeOptions options = const ThemeOptions(),
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          language: language,
          appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
        ),
        themeOptions: options,
        home: Scaffold(body: Center(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Image brandLogoImage(WidgetTester tester) => tester.widget<Image>(
        find.descendant(
          of: find.byType(BrandFooter),
          matching: find.byType(Image),
        ),
      );

  InkWell brandMark(WidgetTester tester) => tester.widget<InkWell>(
        find.descendant(
          of: find.byType(BrandFooter),
          matching: find.byType(InkWell),
        ),
      );

  testWidgets('默认展示公司 logo + App 名称/logo/版本号', (tester) async {
    final handle = tester.ensureSemantics();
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

    // 公司品牌默认用 logo 资产，不再渲染原生文字字标。
    final image = brandLogoImage(tester);
    final provider = image.image as AssetImage;
    expect(provider.assetName, BrandFooter.brandLogoAsset);
    expect(provider.package, BrandFooter.brandLogoPackage);
    expect(find.text('Awesome Intelligence'), findsNothing);
    expect(
      find.bySemanticsLabel('打开 Awesome Intelligence 官网'),
      findsOneWidget,
    );
    expect(BrandFooter.defaultWebsiteUrl, 'https://awesomeintelligence.top');
    handle.dispose();
  });

  testWidgets('公司 logo 明暗两版资产都随 kit 打包', (tester) async {
    await tester.runAsync(() async {
      for (final asset in [
        BrandFooter.brandLogoAsset,
        BrandFooter.brandLogoDarkAsset,
      ]) {
        final data = await rootBundle.load(asset);
        expect(data.lengthInBytes, greaterThan(0), reason: asset);
        // PNG 魔数：89 50 4E 47。
        expect(
          [
            data.getUint8(0),
            data.getUint8(1),
            data.getUint8(2),
            data.getUint8(3),
          ],
          [0x89, 0x50, 0x4E, 0x47],
          reason: asset,
        );
      }
    });
  });

  testWidgets('点击公司 logo 用默认官网地址触发回调', (tester) async {
    String? opened;
    await pumpFooter(
      tester,
      BrandFooter(onOpenWebsite: (url) async => opened = url),
    );

    expect(find.byType(Image), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pump();
    expect(opened, BrandFooter.defaultWebsiteUrl);
  });

  testWidgets('showBrandLogo: false 只留文字字标，可自定义文案与地址', (tester) async {
    String? opened;
    await pumpFooter(
      tester,
      BrandFooter(
        showBrandLogo: false,
        brandName: 'Acme Labs',
        websiteUrl: 'https://example.com',
        onOpenWebsite: (url) async => opened = url,
      ),
    );

    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(find.text('Acme Labs'), findsOneWidget);
    expect(find.text('Awesome Intelligence'), findsNothing);
    await tester.tap(find.text('Acme Labs'));
    await tester.pump();
    expect(opened, 'https://example.com');
  });

  testWidgets('不传回调时只展示，点击不报错', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFooter(tester, const BrandFooter(appName: '待办助手'));

    expect(find.byType(Image), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(InkWell),
      ),
      findsOneWidget,
    );
    expect(brandMark(tester).onTap, isNull);
    await tester.tap(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Awesome Intelligence'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'showBrandLogo: false 时不传回调只展示文字，点击不报错',
    (tester) async {
      await pumpFooter(
        tester,
        const BrandFooter(showBrandLogo: false, appName: '待办助手'),
      );

      expect(find.text('Awesome Intelligence'), findsOneWidget);
      expect(brandMark(tester).onTap, isNull);
      await tester.tap(find.text('Awesome Intelligence'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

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

  testWidgets('深色模式公司 logo 仍用白底衬垫', (tester) async {
    await pumpFooter(tester, BrandFooter(onOpenWebsite: _noop), dark: true);

    expect(brandLogoImage(tester).image, isA<AssetImage>());
    final pill = tester.widget<Material>(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Material),
      ),
    );
    expect(pill.color, Colors.white);
  });

  testWidgets('深色模式文字字标（showBrandLogo: false）保持黑字白底', (
    tester,
  ) async {
    await pumpFooter(
      tester,
      BrandFooter(showBrandLogo: false, onOpenWebsite: _noop),
      dark: true,
    );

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

  testWidgets('ThemeOptions.brandFooter 开=显示 logo；关=整块不占位', (
    tester,
  ) async {
    await pumpFooter(tester, const BrandFooter());
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(find.byType(BrandFooter)), isNot(Size.zero));

    await pumpFooter(
      tester,
      const BrandFooter(),
      options: const ThemeOptions(brandFooter: false),
    );
    expect(find.byType(BrandFooter), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
    expect(tester.getSize(find.byType(BrandFooter)), Size.zero);
  });
}

Future<void> _noop(String url) async {}
