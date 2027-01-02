import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 通用槽位小改：
/// 1. `ComposerField.leading` 输入框前置槽位（附件按钮）；
/// 2. `SimpleMenuButton.label` 文字触发器（工具栏模型名 / 排序胶囊菜单）。
void main() {
  Future<void> pumpInApp(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      KitApp(
        style: ThemeStyle.ios26,
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        home: Scaffold(body: Center(child: home)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ComposerField.leading 渲染在输入框左侧并可点；不传不占位', (tester) async {
    var attach = 0;
    await pumpInApp(
      tester,
      ComposerField(
        value: '',
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        leading: IconButton(
          key: const ValueKey('attach'),
          onPressed: () => attach++,
          tooltip: '附件',
          icon: const Icon(Icons.attach_file),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('attach')), findsOneWidget);
    final attachCenter = tester.getCenter(find.byKey(const ValueKey('attach')));
    final fieldCenter = tester.getCenter(find.byType(TextField));
    expect(attachCenter.dx, lessThan(fieldCenter.dx), reason: '附件在输入框左侧');
    await tester.tap(find.byKey(const ValueKey('attach')));
    expect(attach, 1);

    // 不传 leading：不出现附件键。
    await pumpInApp(
      tester,
      ComposerField(
        value: '',
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
      ),
    );
    expect(find.byKey(const ValueKey('attach')), findsNothing);
  });

  testWidgets('SimpleMenuButton.label 文字触发：显示标签与当前项勾选，点选回调', (tester) async {
    final picked = <int>[];
    await pumpInApp(
      tester,
      SimpleMenuButton(
        key: const ValueKey('model-menu'),
        label: 'model-a',
        icon: Icons.expand_more,
        contentDescription: '切换模型',
        items: const [
          SimpleMenuItem(title: 'model-a', selected: true),
          SimpleMenuItem(title: 'model-b'),
        ],
        onItemSelected: (parent, _) => picked.add(parent),
      ),
    );
    expect(find.text('model-a'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('model-menu')));
    await tester.pumpAndSettle();
    expect(find.text('model-b'), findsOneWidget);
    await tester.tap(find.text('model-b'));
    await tester.pumpAndSettle();
    expect(picked, [1]);
  });

  testWidgets('SimpleMenuButton.compact：小字更省宽，热区仍 ≥44pt，可正常切换', (tester) async {
    final picked = <int>[];
    Widget build({required bool compact}) => SimpleMenuButton(
      key: const ValueKey('model-menu'),
      label: 'gpt-5-mini',
      icon: Icons.expand_more,
      contentDescription: '切换模型',
      compact: compact,
      maxLabelWidth: 72,
      items: const [
        SimpleMenuItem(title: 'gpt-5-mini', selected: true),
        SimpleMenuItem(title: 'gpt-4.1'),
      ],
      onItemSelected: (parent, _) => picked.add(parent),
    );
    await pumpInApp(tester, build(compact: false));
    final regularSize = tester.getSize(find.byKey(const ValueKey('model-menu')));
    await pumpInApp(tester, build(compact: true));
    final compactSize = tester.getSize(find.byKey(const ValueKey('model-menu')));
    expect(compactSize.width, lessThan(regularSize.width), reason: '紧凑形态更窄');
    expect(compactSize.height, greaterThanOrEqualTo(44), reason: '热区不小于 44pt');
    expect(compactSize.width, greaterThanOrEqualTo(44));
    await tester.tap(find.byKey(const ValueKey('model-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('gpt-4.1'));
    await tester.pumpAndSettle();
    expect(picked, [1]);
  });
}
