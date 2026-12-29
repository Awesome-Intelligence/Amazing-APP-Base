import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 页头排版的两个硬要求：
/// 1. 右边没挤的时候，标题**相对屏幕居中**（不是相对剩余空间居中）；
/// 2. 右边挤的时候，标题被挤开，**绝不能被按钮盖住**。
/// 另：RTL 时 leading 在右、trailing 在左（标题仍居中 / 不重叠）。
void main() {
  Future<void> pumpHeader(
    WidgetTester tester, {
    required String title,
    Widget? trailing,
    Widget? leading,
    double width = 402,
    bool rtl = false,
    ThemeStyle? style,
  }) async {
    // 跟真实页面一致：页头直接放在 Scaffold 的 Column 里（不加 SizedBox）。
    tester.view.physicalSize = Size(width, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget body = Scaffold(
      body: Column(
        children: [Header(title: title, leading1: leading, menu: trailing)],
      ),
    );
    if (rtl) {
      body = Directionality(textDirection: TextDirection.rtl, child: body);
    }
    await tester.pumpWidget(KitApp(style: style, home: body));
    await tester.pumpAndSettle();
  }

  Rect titleRect(WidgetTester tester, String title) =>
      tester.getRect(find.text(title));

  testWidgets('右侧只有一个图标时，标题相对屏幕居中', (tester) async {
    await pumpHeader(
      tester,
      title: '组件目录',
      trailing: IconButton(onPressed: () {}, icon: const Icon(Icons.settings)),
    );

    final rect = titleRect(tester, '组件目录');
    final header = tester.getRect(find.byType(Header));
    // 标题中心应该落在页头中心上（留 1px 误差）。
    expect((rect.center.dx - header.center.dx).abs(), lessThan(1.5));
  });

  testWidgets('右侧塞满时，标题被挤开但不被盖住', (tester) async {
    await pumpHeader(
      tester,
      title: '待办助手',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppBadge(text: '免费版 · 剩 3 次'),
          const SizedBox(width: 8),
          IconButton(onPressed: () {}, icon: const Icon(Icons.settings)),
        ],
      ),
    );

    final title = titleRect(tester, '待办助手');
    final button = tester.getRect(find.byIcon(Icons.settings));

    // 标题右边缘不能进到按钮左边 —— 盖住了就是 bug。
    expect(title.right, lessThanOrEqualTo(button.left + 0.5));
    // 也不能被挤到屏幕外。
    expect(title.left, greaterThanOrEqualTo(0));
  });

  testWidgets('RTL：trailing 在左、leading 在右，标题居中不重叠（swiss / ios26）', (
    tester,
  ) async {
    for (final style in [ThemeStyle.swiss, ThemeStyle.ios26]) {
      await pumpHeader(
        tester,
        title: '目录',
        style: style,
        rtl: true,
        leading: IconButton(
          onPressed: () {},
          icon: const Icon(Icons.arrow_back),
        ),
        trailing: IconButton(
          onPressed: () {},
          icon: const Icon(Icons.settings),
        ),
      );
      final header = tester.getRect(find.byType(Header));
      final title = titleRect(tester, '目录');
      // 页头里只有两个 Icon：树序第一个是 leading（返回）、第二个是 trailing（设置）；
      // 实际字形随主题变体 / SF Symbols 不同，所以按位置断言而不是按 IconData。
      final icons = find.byType(Icon);
      expect(icons, findsNWidgets(2), reason: '$style');
      final leading = tester.getRect(icons.at(0));
      final trailing = tester.getRect(icons.at(1));

      expect(trailing.center.dx, lessThan(header.center.dx), reason: '$style');
      expect(
        leading.center.dx,
        greaterThan(header.center.dx),
        reason: '$style',
      );
      // 标题居中且夹在两组按钮之间，不重叠。
      expect((title.center.dx - header.center.dx).abs(), lessThan(1.5));
      expect(title.left, greaterThanOrEqualTo(trailing.right - 0.5));
      expect(title.right, lessThanOrEqualTo(leading.left + 0.5));

      // 换一种风格前先卸载，避免状态复用。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
