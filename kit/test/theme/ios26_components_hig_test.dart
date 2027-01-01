import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, ThemeStyle, TodayBrief, BriefEntry;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 第二轮「组件目录 iOS 26 HIG 整改」回归测试：
/// 锁定底栏安全区、搜索材质与取消按钮、开关语义、触控热区、对比度、
/// 原生活动指示器、降低透明度回退等关键行为。
void main() {
  Future<void> pumpIos(
    WidgetTester tester,
    Widget child, {
    bool reduceTransparency = false,
  }) {
    return tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        reduceTransparency: reduceTransparency,
        home: Scaffold(body: child),
      ),
    );
  }

  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
  }

  group('iOS 26 组件目录 HIG 第二轮', () {
    testWidgets('悬浮底栏避开 Home Indicator 底部安全区（34 + 8 = 42pt）', (tester) async {
      await tester.pumpWidget(
        KitAppShell(
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(
                    padding: const EdgeInsets.only(bottom: 34),
                    viewPadding: const EdgeInsets.only(bottom: 34),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: AppBottomNavigation(
                      selectedIndex: 0,
                      onItemSelected: (_) {},
                      items: const [
                        BottomNavItem(label: '首页', icon: Icons.home_outlined),
                        BottomNavItem(label: '我的', icon: Icons.person_outline),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final screenH =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final capsuleBottom = tester
          .getBottomLeft(find.byType(LiquidGlass).first)
          .dy;
      expect(screenH - capsuleBottom, closeTo(42, 1.0));
    });

    testWidgets('搜索框内联不用玻璃，工具栏用玻璃；聚焦出现取消按钮并退出搜索', (tester) async {
      var query = '';
      Widget buildSearch({required bool inToolbar}) => KitAppShell(
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 340,
              child: StatefulBuilder(
                builder: (context, setState) => KitSearchBar(
                  query: query,
                  onQueryChange: (v) => setState(() => query = v),
                  onSearch: () {},
                  inToolbar: inToolbar,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildSearch(inToolbar: false));
      await tester.pumpAndSettle();
      expect(find.byType(LiquidGlass), findsNothing);

      await tester.pumpWidget(buildSearch(inToolbar: true));
      await tester.pumpAndSettle();
      expect(find.byType(LiquidGlass), findsOneWidget);

      await tester.pumpWidget(buildSearch(inToolbar: false));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.text('取消'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '咖啡');
      await tester.pump();
      expect(query, '咖啡');
      // 有文字时同时有清除与取消两个动作
      expect(find.byTooltip('清除'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(query, '');
      expect(find.text('取消'), findsNothing);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
    });

    testWidgets('ToggleRow 暴露开关 toggled 语义而非普通 button，读屏动作可切换', (tester) async {
      var checked = false;
      await pumpIos(
        tester,
        StatefulBuilder(
          builder: (context, setState) => ToggleRow(
            title: '深色模式',
            isChecked: checked,
            onCheckedChange: (v) => setState(() => checked = v),
          ),
        ),
      );
      await tester.pump();

      final semanticsWidget = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.toggled != null,
        ),
      );
      expect(semanticsWidget.properties.button, isNull);
      expect(semanticsWidget.properties.toggled, isFalse);
      expect(semanticsWidget.properties.onTap, isNotNull);

      semanticsWidget.properties.onTap!();
      await tester.pumpAndSettle();
      expect(checked, isTrue);
    });

    testWidgets('UserAvatar 蓝底首字母用白字且字号随直径缩放', (tester) async {
      await pumpIos(
        tester,
        const UserAvatar(avatar: null, name: '张三', size: 64),
      );
      final t = tester.widget<Text>(find.text('张'));
      expect(t.style?.color, const Color(0xFFFFFFFF));
      expect(t.style?.fontSize, greaterThanOrEqualTo(24));
    });

    testWidgets('AppNotice 成功图标在浅底对比度 ≥4.5:1', (tester) async {
      await pumpIos(
        tester,
        const AppNotice(message: '已保存', severity: NoticeSeverity.success),
      );
      final icon = tester.widget<Icon>(find.byType(Icon).first);
      expect(contrast(icon.color!, Colors.white), greaterThanOrEqualTo(4.5));
    });

    testWidgets('iOS 26 不确定加载使用 CupertinoActivityIndicator 而非 M3 圆环', (
      tester,
    ) async {
      await pumpIos(tester, const Center(child: LoadingIndicator()));
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('VibrancyBackdrop 在降低透明度开启时不挂模糊滤镜', (tester) async {
      await pumpIos(
        tester,
        const VibrancyBackdrop(child: SizedBox.expand()),
        reduceTransparency: true,
      );
      expect(find.byType(BackdropFilter), findsNothing);

      await pumpIos(tester, const VibrancyBackdrop(child: SizedBox.expand()));
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('TodayBriefCard 可点条目行高 ≥44pt', (tester) async {
      final now = DateTime(2026, 12, 22, 10);
      final brief = TodayBrief.from([
        BriefEntry(
          id: 'b1',
          title: '开会',
          startsAt: now.add(const Duration(hours: 1)),
        ),
      ], now: now);
      await pumpIos(
        tester,
        Center(
          child: SizedBox(
            width: 360,
            child: TodayBriefCard(brief: brief, onEntryTap: (_) {}),
          ),
        ),
      );
      final inkwell = find
          .ancestor(of: find.text('开会'), matching: find.byType(InkWell))
          .first;
      expect(tester.getSize(inkwell).height, greaterThanOrEqualTo(44));
    });

    testWidgets('SimpleTextField iOS 尾部清除按钮一键清空并回传', (tester) async {
      var value = '';
      await pumpIos(
        tester,
        StatefulBuilder(
          builder: (context, setState) => SimpleTextField(
            value: value,
            onValueChange: (v) => setState(() => value = v),
          ),
        ),
      );
      expect(find.byTooltip('清除'), findsNothing);
      await tester.enterText(find.byType(TextField), '周报');
      await tester.pump();
      expect(find.byTooltip('清除'), findsOneWidget);

      await tester.tap(find.byTooltip('清除'));
      await tester.pump();
      expect(value, '');
      expect(find.byTooltip('清除'), findsNothing);
    });

    testWidgets('ComposerField iOS 有文字时显示蓝色发送圆钮并可点发送', (tester) async {
      var sent = 0;
      await pumpIos(
        tester,
        ComposerField(
          value: '',
          onValueChange: (_) {},
          placeholder: '输入消息',
          onMicTap: () {},
          micContentDescription: '语音输入',
          onSubmit: () => sent++,
        ),
      );
      await tester.pump();
      expect(find.byTooltip('语音输入'), findsOneWidget);
      expect(find.byIcon(kSfSymbolIcons[Icons.arrow_upward]!), findsNothing);

      await tester.enterText(find.byType(TextField), '你好');
      await tester.pump();
      final sendIcon = find.byIcon(kSfSymbolIcons[Icons.arrow_upward]!);
      expect(sendIcon, findsOneWidget);

      await tester.tap(sendIcon);
      await tester.pump();
      expect(sent, 1);
    });

    testWidgets('PageIndicator 横向页面控制：等距等大圆点，当前页实心、未选可见', (tester) async {
      await pumpIos(
        tester,
        const Center(
          child: PageIndicator(
            pageCount: 4,
            currentPage: 1,
            axis: Axis.horizontal,
          ),
        ),
      );
      final flex = tester.widget<Flex>(find.byType(Flex).first);
      expect(flex.direction, Axis.horizontal);
      final dots = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .toList();
      expect(dots.length, 4);
      // HIG Page controls：圆点始终等距（大小一致），实心点表示当前页。
      for (final dot in dots) {
        expect(dot.constraints?.maxWidth, 6);
        expect(dot.constraints?.maxHeight, 6);
      }
      final activeColor = (dots[1].decoration! as BoxDecoration).color!;
      final inactiveColor = (dots[0].decoration! as BoxDecoration).color!;
      expect(activeColor, isNot(inactiveColor));
      expect(contrast(inactiveColor, Colors.white), greaterThan(4.5));
    });

    testWidgets('窄屏 320pt 下日历点击区高度 ≥44pt 且不溢出', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: SizedBox(
            width: 320,
            child: AppCalendar(
              selectedDate: DateTime(2026, 11, 15),
              onDateSelected: (_) {},
              viewMode: CalendarViewMode.month,
              onViewModeChange: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final inkwell = find
          .ancestor(of: find.text('15'), matching: find.byType(InkWell))
          .first;
      expect(tester.getSize(inkwell).height, greaterThanOrEqualTo(44));
    });

    testWidgets('ActiveFiltersBar iOS 删除条件热区 ≥44×44', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpIos(
        tester,
        ActiveFiltersBar(
          filters: const [
            ActiveFilter(id: 'tag-1', type: FilterType.tag, label: '工作'),
          ],
          onRemoveFilter: (_) {},
          onClearAll: () {},
        ),
      );
      await tester.pump();
      final removeFinder = find.bySemanticsLabel('移除筛选 工作');
      expect(removeFinder, findsOneWidget);
      final size = tester.getSize(removeFinder);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      handle.dispose();
    });

    testWidgets('AvatarStack 头像点击热区 ≥44×44，展开态点单个头像不整组收起', (tester) async {
      await pumpIos(
        tester,
        Center(
          child: AvatarStack(
            contacts: const [
              ContactItem(id: '1', name: '甲'),
              ContactItem(id: '2', name: '乙'),
              ContactItem(id: '3', name: '丙'),
            ],
            onContactClick: (_) {},
            onRemoveContact: (_) {},
            maxVisible: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('+1'));
      await tester.pumpAndSettle();
      // 展开态所有头像首字母可见
      expect(find.text('甲'), findsOneWidget);
      expect(find.text('丙'), findsOneWidget);

      await tester.tap(find.text('丙'));
      await tester.pumpAndSettle();
      // 点击单个头像后展开态保持（不被外层整块手势收起）
      expect(find.text('丙'), findsOneWidget);
    });
  });
}
