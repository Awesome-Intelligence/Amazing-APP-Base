import 'package:demo/main.dart' show demoAppVersion;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  testWidgets('设置页底部展示品牌页脚：demo 名称/版本号 + 公司 logo', (tester) async {
    await pumpDemoApp(tester, initialLocation: '/settings');

    await tester.dragUntilVisible(
      find.byType(BrandFooter),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BrandFooter), findsOneWidget);
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('待办助手'), findsOneWidget);
    expect(find.text('版本 $demoAppVersion'), findsOneWidget);

    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Image),
      ),
    );
    final provider = image.image as AssetImage;
    expect(provider.assetName, BrandFooter.brandLogoAsset);
    expect(provider.package, BrandFooter.brandLogoPackage);
    // 默认是公司 logo，不再渲染原生文字字标。
    expect(find.text('Awesome Intelligence'), findsNothing);
  });

  testWidgets('公司 logo 明暗两版资产随 kit 打进 demo 应用包', (tester) async {
    await tester.runAsync(() async {
      for (final asset in [
        BrandFooter.brandLogoAsset,
        BrandFooter.brandLogoDarkAsset,
      ]) {
        final data = await rootBundle.load('packages/kit/$asset');
        expect(data.lengthInBytes, greaterThan(0), reason: asset);
      }
    });
  });

  testWidgets('showBrandLogo: false 只留文字字标，不加载公司 logo 图', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: BrandFooter(showBrandLogo: false))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Awesome Intelligence'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BrandFooter),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
  });
}
