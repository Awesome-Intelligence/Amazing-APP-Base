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

  testWidgets('长标题：与两侧按钮组各留 ≥8pt 间距、仍单行省略（swiss / ios26）', (
    tester,
  ) async {
    const longTitle = '光合作用发生在叶绿体的哪个部位以及需要哪些条件才能顺利进行？';
    for (final style in [ThemeStyle.swiss, ThemeStyle.ios26]) {
      await pumpHeader(
        tester,
        title: longTitle,
        style: style,
        leading: IconButton(
          onPressed: () {},
          tooltip: '侧边栏',
          icon: const Icon(Icons.menu),
        ),
        trailing: IconButton(
          onPressed: () {},
          tooltip: '新建对话',
          icon: const Icon(Icons.add_comment_outlined),
        ),
      );
      final header = tester.getRect(find.byType(Header));
      final titleFinder = find.text(longTitle);
      final title = tester.getRect(titleFinder);
      final text = tester.widget<Text>(titleFinder);
      expect(text.maxLines, 1, reason: '$style');
      expect(text.overflow, TextOverflow.ellipsis, reason: '$style');
      // ios26 下图标按钮被包成 44pt 玻璃圆钮；swiss 下就是 IconButton 本身。
      final buttons = style == ThemeStyle.ios26
          ? find.byType(LiquidGlass)
          : find.byType(IconButton);
      expect(buttons, findsNWidgets(2), reason: '$style');
      final leading = tester.getRect(buttons.at(0));
      final trailing = tester.getRect(buttons.at(1));
      expect(leading.center.dx, lessThan(header.center.dx), reason: '$style');
      expect(trailing.center.dx, greaterThan(header.center.dx), reason: '$style');
      // 标题与左右两侧按钮矩形都至少留 8pt，不贴边。
      expect(
        title.left - leading.right,
        greaterThanOrEqualTo(8.0 - 0.01),
        reason: '$style 标题与左侧按钮间距',
      );
      expect(
        trailing.left - title.right,
        greaterThanOrEqualTo(8.0 - 0.01),
        reason: '$style 标题与右侧按钮间距',
      );
      // 标题被挤到单行省略（宽度受剩余空当约束，不溢出屏外）。
      expect(title.left, greaterThanOrEqualTo(header.left));
      expect(title.right, lessThanOrEqualTo(header.right));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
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

  testWidgets('iOS 26 玻璃图标钮保留调用方 IconButton 的 Key（单颗与相邻多颗分组都给回）', (
    tester,
  ) async {
    var leadingTaps = 0;
    var actionTaps = 0;
    await pumpHeader(
      tester,
      title: '对话',
      style: ThemeStyle.ios26,
      leading: IconButton(
        key: const ValueKey('hdr-leading'),
        onPressed: () => leadingTaps++,
        tooltip: '返回',
        icon: const Icon(Icons.arrow_back),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('hdr-action'),
            onPressed: () => actionTaps++,
            tooltip: '新建',
            icon: const Icon(Icons.add_comment_outlined),
          ),
          IconButton(
            key: const ValueKey('hdr-menu-btn'),
            onPressed: () {},
            tooltip: '更多',
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
    );
    expect(find.byKey(const ValueKey('hdr-leading')), findsOneWidget);
    expect(find.byKey(const ValueKey('hdr-action')), findsOneWidget);
    expect(find.byKey(const ValueKey('hdr-menu-btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hdr-leading')));
    await tester.tap(find.byKey(const ValueKey('hdr-action')));
    await tester.pump();
    expect(leadingTaps, 1);
    expect(actionTaps, 1);
  });
}
