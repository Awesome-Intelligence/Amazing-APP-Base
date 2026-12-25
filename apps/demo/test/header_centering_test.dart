import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// 页头标题的排版验收：标题要相对屏幕居中，右边有按钮时也不能被盖住。
///
/// 用真实页面（组件目录页 = 标题 + 一个设置图标）来量，
/// 免得只看组件、忘了页面里的实际排布。
void main() {
  testWidgets('组件目录页的标题相对屏幕居中', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpDemoApp(tester, initialLocation: '/todo');

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    // 首页：标题 + 额度徽章 + 设置按钮。
    final home = tester.getRect(find.text('待办助手'));
    expect(
      (home.center.dx - screen.width / 2).abs(),
      lessThan(1.5),
      reason: '首页标题中心 ${home.center.dx}，屏幕中心 ${screen.width / 2}',
    );

    // 组件目录不再是页签：从「目录」页点进去。
    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('组件目录'));
    await tester.pumpAndSettle();

    final title = tester.getRect(find.text('组件目录').last);
    expect(
      (title.center.dx - screen.width / 2).abs(),
      lessThan(1.5),
      reason: '标题中心 ${title.center.dx}，屏幕中心 ${screen.width / 2}',
    );
  });
}
