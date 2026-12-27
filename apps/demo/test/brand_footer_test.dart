import 'package:demo/main.dart' show demoAppVersion;
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart' show ListView, Offset;

import 'support.dart';

void main() {
  testWidgets('设置页底部展示品牌页脚：demo 名称/版本号 + 公司字标', (tester) async {
    await pumpDemoApp(tester, initialLocation: '/settings');

    await tester.dragUntilVisible(
      find.text('Awesome Intelligence'),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BrandFooter), findsOneWidget);
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('待办助手'), findsOneWidget);
    expect(find.text('版本 $demoAppVersion'), findsOneWidget);
    expect(find.text('Awesome Intelligence'), findsOneWidget);
  });
}
