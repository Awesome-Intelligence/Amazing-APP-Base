import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// E1 UI 范式锁定：
/// - 字段行：名称次级色 / 值正常色；大字号上下排；标题只分组；
/// - 空状态两级：整页原生控件（无大图标）、分组一行次级提示；
/// - 搜索无结果与筛选无结果分开，文案走 KitStrings。
void main() {
  Future<void> pumpShell(
    WidgetTester tester,
    Widget child, {
    AppSettings settings = const AppSettings(language: AppLanguage.chinese),
    double textScale = 1.0,
  }) {
    final media = MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: child,
    );
    return tester.pumpWidget(
      KitAppShell(
        settings: settings,
        tokens: themeTokens(
          colorScheme: const ColorScheme.light(),
          isDark: false,
        ),
        home: Scaffold(body: media),
      ),
    );
  }

  group('FieldRow 字段行范式', () {
    testWidgets('名称次级色、值正常色，普通字号横排', (tester) async {
      await pumpShell(tester, const FieldRow(label: '主题风格', value: 'iOS 26'));
      await tester.pumpAndSettle();

      final tokens = KitTheme.of(tester.element(find.byType(FieldRow)));
      final label = tester.widget<Text>(find.text('主题风格'));
      final value = tester.widget<Text>(find.text('iOS 26'));
      expect(label.style?.color, tokens.colorScheme.onSurfaceVariant);
      expect(value.style?.color, tokens.colorScheme.onSurface);
      expect(value.textAlign, TextAlign.end);

      final labelPos = tester.getTopLeft(find.text('主题风格'));
      final valuePos = tester.getTopLeft(find.text('iOS 26'));
      expect(labelPos.dy, closeTo(valuePos.dy, 1));
      expect(labelPos.dx, lessThan(valuePos.dx));
    });

    testWidgets('大字号上下排：名称在上、值在下，不再横向挤压', (tester) async {
      await pumpShell(
        tester,
        const FieldRow(label: '主题风格', value: 'iOS 26'),
        textScale: 2.0,
      );
      await tester.pumpAndSettle();

      final labelPos = tester.getTopLeft(find.text('主题风格'));
      final valuePos = tester.getTopLeft(find.text('iOS 26'));
      expect(valuePos.dy, greaterThan(labelPos.dy));
      expect(valuePos.dx, closeTo(labelPos.dx, 1));
    });

    testWidgets('FieldGroup 标题只分组，字段装进分组卡', (tester) async {
      await pumpShell(
        tester,
        const FieldGroup(
          title: '环境 / 版本',
          children: [
            FieldRow(label: '应用版本', value: '1.2.0'),
            FieldRow(label: '平台', value: 'iOS'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('环境 / 版本'), findsOneWidget);
      expect(find.byType(SettingsSectionHeader), findsOneWidget);
      expect(find.byType(SettingsCard), findsOneWidget);
      expect(find.byType(FieldRow), findsNWidgets(2));
    });
  });

  group('空状态两级', () {
    testWidgets('整页空态不再有大图标：图标收紧为 24 次级色', (tester) async {
      await pumpShell(tester, EmptyStates.goals());
      await tester.pumpAndSettle();

      expect(find.text('暂无目标'), findsOneWidget);
      expect(find.text('开始设定你的第一个目标吧'), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(Icons.flag_outlined));
      expect(icon.size, 24);
      // 装饰性图标排除读屏语义。
      expect(
        find.ancestor(
          of: find.byIcon(Icons.flag_outlined),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });

    testWidgets('搜索无结果与筛选无结果文案分开（四语言走词表）', (tester) async {
      await pumpShell(
        tester,
        Column(
          children: [
            EmptyStates.noSearchResults('关键词'),
            EmptyStates.noFilterResults(),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('未找到结果'), findsOneWidget);
      expect(find.text('试试其他关键词'), findsOneWidget);
      expect(find.text('当前筛选条件下没有内容'), findsOneWidget);
      expect(find.text('换个筛选条件试试'), findsOneWidget);

      await pumpShell(
        tester,
        Column(
          children: [
            EmptyStates.noSearchResults('keyword'),
            EmptyStates.noFilterResults(),
          ],
        ),
        settings: const AppSettings(language: AppLanguage.english),
      );
      await tester.pumpAndSettle();
      expect(find.text('No results found'), findsOneWidget);
      expect(find.text('No items match this filter'), findsOneWidget);
    });

    testWidgets('分组一行次级提示 EmptyHintRow 走次级色', (tester) async {
      await pumpShell(
        tester,
        const SettingsCard(children: [EmptyHintRow(text: '还没有设置提醒时间')]),
      );
      await tester.pumpAndSettle();

      expect(find.text('还没有设置提醒时间'), findsOneWidget);
      final tokens = KitTheme.of(tester.element(find.byType(EmptyHintRow)));
      final text = tester.widget<Text>(find.text('还没有设置提醒时间'));
      expect(text.style?.color, tokens.colorScheme.onSurfaceVariant);
    });
  });

  group('KitListScreen 空态分流', () {
    Widget screen({
      required String query,
      required int filter,
      Widget? filterState,
    }) => KitListScreen<KitListItem>(
      title: '模板',
      onSearchClick: () {},
      isSearchActive: false,
      onSearchActiveChange: (_) {},
      searchQuery: query,
      onSearchQueryChange: (_) {},
      selectedFilterIndex: filter,
      onFilterSelected: (_) {},
      filterOptions: const ['全部', '家人'],
      items: const [],
      itemContent: (c, item) => const SizedBox.shrink(),
      emptyState: EmptyStates.contacts(),
      noResultsState: EmptyStates.noSearchResults(query),
      noFilterResultsState: filterState,
    );

    testWidgets('无搜索无筛选 → 空数据态', (tester) async {
      await pumpShell(tester, screen(query: '', filter: 0));
      await tester.pumpAndSettle();
      expect(find.text('暂无联系人'), findsOneWidget);
    });

    testWidgets('有搜索词 → 搜索无结果态', (tester) async {
      await pumpShell(tester, screen(query: '阿猫', filter: 0));
      await tester.pumpAndSettle();
      expect(find.text('未找到结果'), findsOneWidget);
      expect(find.text('当前筛选条件下没有内容'), findsNothing);
    });

    testWidgets('有筛选 → 筛选无结果态（与搜索分开）', (tester) async {
      await pumpShell(
        tester,
        screen(
          query: '',
          filter: 1,
          filterState: EmptyStates.noFilterResults(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('当前筛选条件下没有内容'), findsOneWidget);
      expect(find.text('未找到结果'), findsNothing);
    });

    testWidgets('未传 noFilterResultsState 时回退到 noResultsState（兼容旧调用）', (
      tester,
    ) async {
      await pumpShell(tester, screen(query: '', filter: 1));
      await tester.pumpAndSettle();
      expect(find.text('未找到结果'), findsOneWidget);
    });
  });
}
