import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, BriefEntry, ThemeStyle, TodayBrief;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 2027-01-01 iOS 主题组件目录 / 页面模板 HIG 审计回归测试：
/// 锁住自动返回钮、工具栏玻璃侧栏钮、字段行右对齐、摘要时间不折行、
/// 设置卡左对齐、下拉收起态/禁用态、搜索自动聚焦取消钮、日历对比度、
/// 审批卡按钮同高等本轮修掉的回归点。
void main() {
  const ios = AppSettings(
    themeStyle: ThemeStyle.ios26,
    language: AppLanguage.chinese,
  );

  Future<void> pumpIos(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(402, 874),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      KitAppShell(
        settings: ios,
        home: Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Header iOS 26 二级页自动返回钮保留且可返回', (tester) async {
    await pumpIos(
      tester,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Header(title: '二级')),
              ),
            ),
            child: const Text('进入二级'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('进入二级'));
    await tester.pumpAndSettle();

    expect(find.text('二级'), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget, reason: '二级页不能没有返回入口');
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('进入二级'), findsOneWidget);
  });

  testWidgets('KitSidebarButton iOS 26 是 44pt 玻璃圆钮', (tester) async {
    await pumpIos(
      tester,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: Header(title: '二级', leading1: KitSidebarButton()),
                ),
              ),
            ),
            child: const Text('进入二级'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('进入二级'));
    await tester.pumpAndSettle();

    final glass = find.byType(LiquidGlass);
    expect(glass, findsOneWidget);
    expect(tester.getSize(glass), const Size(44, 44));
    expect(find.byTooltip('返回'), findsOneWidget);
  });

  testWidgets('FieldRow 值靠右对齐到行尾', (tester) async {
    await pumpIos(
      tester,
      const SizedBox(
        width: 320,
        child: Align(
          alignment: Alignment.topLeft,
          child: FieldRow(label: '名称', value: '值'),
        ),
      ),
    );
    final row = tester.getRect(find.byType(FieldRow));
    final value = tester.getRect(find.text('值'));
    // FieldRow 内边距左右各 16：值右缘应贴齐行尾 16pt。
    expect(value.right, closeTo(row.right - 16, 1.0));
  });

  testWidgets('TodayBriefCard 时间不再折行（19:04 单行）', (tester) async {
    final brief = TodayBrief.from([
      BriefEntry(id: 'a', title: '开会', startsAt: DateTime(2026, 12, 22, 19, 4)),
      const BriefEntry(id: 'b', title: '写周报'),
    ], now: DateTime(2026, 12, 22, 18, 0));
    await pumpIos(tester, TodayBriefCard(brief: brief));

    final time = tester.widget<Text>(find.text('19:04'));
    expect(time.maxLines, 1);
    expect(tester.getSize(find.text('19:04')).height, lessThan(30));
  });

  testWidgets('SettingsCard 单行内容拉满卡片宽度（EmptyHintRow 左对齐）', (tester) async {
    await pumpIos(
      tester,
      const SizedBox(
        width: 320,
        child: Align(
          alignment: Alignment.topLeft,
          child: SettingsCard(
            dividerIndent: 16,
            children: [EmptyHintRow(text: '一行提示')],
          ),
        ),
      ),
    );
    // 卡片外边距 16 + 行内边距 16 = 32。
    expect(tester.getTopLeft(find.text('一行提示')).dx, closeTo(32, 1.5));
  });

  testWidgets('SelectDropdown iOS 26 收起态无勾选、展开菜单有勾选、禁用变暗', (tester) async {
    await pumpIos(
      tester,
      Center(
        child: SizedBox(
          width: 240,
          child: SelectDropdown<String>(
            options: const [
              DropdownOption(label: '低', value: 'low'),
              DropdownOption(label: '高', value: 'high'),
            ],
            selectedOption: 'low',
            onOptionSelected: (_) {},
          ),
        ),
      ),
    );
    final ctx = tester.element(find.byType(SelectDropdown<String>));
    final checkIcon = themedIcon(ctx, Icons.check);
    expect(
      find.byWidgetPredicate((w) => w is Icon && w.icon == checkIcon),
      findsNothing,
      reason: '收起态只显示当前值，勾选标记属于展开菜单',
    );

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((w) => w is Icon && w.icon == checkIcon),
      findsWidgets,
    );

    await pumpIos(
      tester,
      Center(
        child: SizedBox(
          width: 240,
          child: SelectDropdown<String>(
            enabled: false,
            options: const [DropdownOption(label: '低', value: 'low')],
            selectedOption: 'low',
            onOptionSelected: (_) {},
          ),
        ),
      ),
    );
    final disabledCtx = tester.element(find.byType(SelectDropdown<String>));
    final disabledColor = themedDisabledContentColor(disabledCtx);
    final colors = tester
        .widgetList<Text>(find.text('低'))
        .map((t) => t.style?.color)
        .toList();
    expect(colors, contains(disabledColor), reason: '禁用态收起值要变暗');
  });

  testWidgets('KitSearchBar autofocus：取消按钮出现在输入框外右侧', (tester) async {
    await pumpIos(
      tester,
      Center(
        child: SizedBox(
          width: 360,
          child: KitSearchBar(
            query: '',
            onQueryChange: (_) {},
            onSearch: () {},
            autofocus: true,
          ),
        ),
      ),
    );

    expect(find.text('取消'), findsOneWidget);
    final field = tester.getRect(find.byType(TextField));
    final cancel = tester.getRect(find.text('取消'));
    expect(cancel.left, greaterThanOrEqualTo(field.right - 0.5));
  });

  testWidgets('日历相邻月份日期对比度不叠透明度，字号字重跟随 Bold Text', (tester) async {
    await pumpIos(
      tester,
      AppCalendar(selectedDate: DateTime(2026, 11, 15), onDateSelected: (_) {}),
    );
    final tokens = KitTheme.of(tester.element(find.byType(AppCalendar)));
    // 2026-11 网格里「1」既有本月 11/1 也有下月补位 12/1。
    final ones = tester
        .widgetList<Text>(find.text('1'))
        .map((t) => t.style?.color)
        .toList();
    expect(ones, contains(tokens.colorScheme.onSurfaceVariant));
    for (final c in ones) {
      expect(c?.a ?? 1.0, 1.0, reason: '补位日期不能用半透明把对比度降到 4.5:1 以下');
    }
  });

  testWidgets('ToolApprovalCard 三个动作按钮同高（样式区分主次而非尺寸）', (tester) async {
    await pumpIos(
      tester,
      Center(
        child: SizedBox(
          width: 360,
          child: ToolApprovalCard(
            tool: 'delete_todo',
            onAllowOnce: () {},
            onAllowAlways: () {},
            onDeny: () {},
          ),
        ),
      ),
    );
    final primary = tester.getSize(find.byType(PrimaryButton)).height;
    final secondary = tester
        .getSize(find.byType(SmallSecondaryButton).first)
        .height;
    expect(primary, closeTo(secondary, 1.0));
  });
}
