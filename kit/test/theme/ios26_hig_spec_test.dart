import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final zh = KitStrings.forLanguage(AppLanguage.chinese);

  Widget wrap(
    Widget child, {
    bool dark = false,
    bool reduceTransparency = false,
    bool highContrast = false,
    bool disableAnimations = false,
  }) {
    final tokens = tokensFor(
      ThemeStyle.ios26,
      dark,
      highContrast: highContrast,
    );
    return MaterialApp(
      theme: kitThemeData(tokens),
      home: Builder(
        builder: (context) {
          final base = MediaQuery.of(context);
          return MediaQuery(
            data: base.copyWith(
              highContrast: highContrast,
              disableAnimations: disableAnimations,
            ),
            child: KitTheme(
              tokens: tokens,
              reduceTransparency: reduceTransparency,
              child: KitStringsScope(
                strings: zh,
                child: Scaffold(body: child),
              ),
            ),
          );
        },
      ),
    );
  }

  group('iOS 26 HIG 排版 Tracking 与对比度', () {
    test('字号、行高与官方 Tracking（pt）表逐项一致', () {
      expect(ios26TextTheme.displayLarge?.fontSize, 34);
      expect(ios26TextTheme.displayLarge?.letterSpacing, closeTo(0.40, 1e-6));
      expect(ios26TextTheme.displayLarge?.height, closeTo(41 / 34, 1e-6));
      expect(ios26TextTheme.displayMedium?.fontSize, 28);
      expect(ios26TextTheme.displayMedium?.letterSpacing, closeTo(0.38, 1e-6));
      expect(ios26TextTheme.displaySmall?.fontSize, 22);
      expect(ios26TextTheme.displaySmall?.letterSpacing, closeTo(-0.26, 1e-6));
      expect(ios26TextTheme.headlineSmall?.fontSize, 17);
      expect(ios26TextTheme.headlineSmall?.fontWeight, FontWeight.w600);
      expect(ios26TextTheme.headlineSmall?.letterSpacing, closeTo(-0.43, 1e-6));
      expect(ios26TextTheme.titleLarge?.fontSize, 20);
      expect(ios26TextTheme.titleLarge?.letterSpacing, closeTo(-0.45, 1e-6));
      expect(ios26TextTheme.bodyLarge?.fontSize, 17);
      expect(ios26TextTheme.bodyLarge?.letterSpacing, closeTo(-0.43, 1e-6));
      expect(ios26TextTheme.bodyMedium?.fontSize, 15);
      expect(ios26TextTheme.bodyMedium?.letterSpacing, closeTo(-0.23, 1e-6));
      expect(ios26TextTheme.bodySmall?.fontSize, 13);
      expect(ios26TextTheme.bodySmall?.letterSpacing, closeTo(-0.08, 1e-6));
    });

    test('小号蓝字 / 破坏性红字在系统底色上满足 WCAG 4.5:1', () {
      const white = Colors.white;
      const groupedBg = Color(0xFFF2F2F7);
      const capsuleBg = Color(0xFFE5E5EA);
      const darkCapsule = Color(0xFF3A3A3E);

      // 原生 #007AFF 在白底只有 4.02:1，小号文字必须换加深蓝。
      expect(_contrast(Ios26Colors.blueLight, white), lessThan(4.5));
      expect(
        _contrast(Ios26Colors.blueTextLight, white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(Ios26Colors.blueTextLight, groupedBg),
        greaterThanOrEqualTo(4.5),
      );

      // #FF3B30 白字 / 浅灰底不足 4.5:1。
      expect(_contrast(Ios26Colors.redLight, white), lessThan(4.5));
      expect(
        _contrast(Ios26Colors.redTextLight, white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(Ios26Colors.redTextLight, capsuleBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(Ios26Colors.redTextDark, darkCapsule),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('增强对比度色板与 tokensFor(highContrast:) 生效且对比度更高', () {
      final regular = tokensFor(ThemeStyle.ios26, false);
      final hc = tokensFor(ThemeStyle.ios26, false, highContrast: true);
      expect(hc.colorScheme.primary, Ios26Colors.blueHighContrastLight);
      expect(hc.colorScheme.primary, isNot(regular.colorScheme.primary));
      expect(
        _contrast(hc.colorScheme.primary, Colors.white),
        greaterThan(_contrast(regular.colorScheme.primary, Colors.white)),
      );
      expect(ios26LightHighContrastColorScheme.primary, hc.colorScheme.primary);
      expect(
        ios26DarkHighContrastColorScheme.primary,
        Ios26Colors.blueHighContrastDark,
      );
    });

    testWidgets('MediaQuery 高对比 / 减动效与 KitTheme 降低透明度联动', (tester) async {
      late bool reduceTrans;
      late bool highContrast;
      late bool motionOff;
      late Color accentText;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              reduceTrans = reduceTransparencyOf(context);
              highContrast = highContrastOf(context);
              motionOff = motionDisabled(context);
              accentText = themedAccentTextColor(context);
              return const SizedBox();
            },
          ),
          highContrast: true,
          disableAnimations: true,
        ),
      );
      await tester.pump();
      expect(reduceTrans, isTrue, reason: '增强对比度应自动触发降低透明度回退');
      expect(highContrast, isTrue);
      expect(motionOff, isTrue);
      // 高对比模式下小号蓝字直接用 HC primary，对比度更高。
      expect(accentText, Ios26Colors.blueHighContrastLight);

      await tester.pumpWidget(wrap(const SizedBox(), reduceTransparency: true));
      await tester.pump();
      expect(reduceTrans, isTrue);
    });
  });

  group('LiquidGlass 材质层规范', () {
    testWidgets('regular 默认模糊玻璃；clear 无色时叠 35% 暗层', (tester) async {
      await tester.pumpWidget(
        wrap(const LiquidGlass(child: SizedBox(width: 40, height: 40))),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const LiquidGlass(
            variant: LiquidGlassVariant.clear,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BackdropFilter), findsOneWidget);
      final boxes = tester.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(ColoredBox),
        ),
      );
      final hasDimming = boxes.any(
        (b) =>
            (b.color.r - Colors.black.r).abs() < 0.001 &&
            (b.color.a - 0.35).abs() < 0.01,
      );
      expect(hasDimming, isTrue, reason: 'clear 无色玻璃应叠 35% 暗层保证前景可读');
    });

    testWidgets('降低透明度开启时不挂 BackdropFilter、改高不透明实色底', (tester) async {
      await tester.pumpWidget(
        wrap(
          const LiquidGlass(
            reduceTransparency: true,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final solid = tester.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(LiquidGlass),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(solid.any((b) => b.color.a >= 0.9), isTrue);

      // 上下文 KitTheme.reduceTransparency 同样生效。
      await tester.pumpWidget(
        wrap(
          const LiquidGlass(child: SizedBox(width: 40, height: 40)),
          reduceTransparency: true,
        ),
      );
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('严禁 glass on glass：嵌套玻璃自动降级为填充材质', (tester) async {
      await tester.pumpWidget(
        wrap(
          const LiquidGlass(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: LiquidGlass(child: SizedBox(width: 40, height: 40)),
            ),
          ),
        ),
      );
      expect(find.byType(LiquidGlass), findsNWidgets(2));
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('可点击玻璃具备 button 语义、无障碍标签并响应点击', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrap(
          Center(
            child: LiquidGlass(
              onTap: () => taps++,
              semanticLabel: '关闭',
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.close),
              ),
            ),
          ),
        ),
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.label == '关闭',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byType(LiquidGlass));
      expect(taps, 1);
    });
  });

  group('iOS 26 组件层 HIG 规范', () {
    testWidgets('Header：相邻图标合并玻璃分组、prominent 主操作与 loading 禁用', (tester) async {
      var saves = 0;
      await tester.pumpWidget(
        wrap(
          Header(
            title: '记一笔',
            action1: IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {},
            ),
            action2: IconButton(
              icon: const Icon(Icons.share),
              onPressed: () {},
            ),
            prominentLabel: zh.save,
            onProminentTap: () => saves++,
          ),
        ),
      );
      await tester.pump();
      // 两个相邻 action IconButton 合成一颗玻璃胶囊 + prominent 独立胶囊 = 2。
      expect(find.byType(LiquidGlass), findsNWidgets(2));
      await tester.tap(find.text(zh.save));
      expect(saves, 1);

      await tester.pumpWidget(
        wrap(
          Header(
            title: '记一笔',
            prominentLabel: zh.save,
            onProminentTap: () => saves++,
            prominentLoading: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.text(zh.save), findsNothing);
      await tester.tap(find.byType(LiquidGlass));
      expect(saves, 1, reason: 'loading 中点击不得重复触发');

      // 不可用态：tint 退回中性，文字用 onSurfaceVariant 而非低对比蓝底白字。
      await tester.pumpWidget(
        wrap(
          const Header(
            title: '记一笔',
            prominentLabel: '保存',
            onProminentTap: null,
          ),
        ),
      );
      await tester.pump();
      final glass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
      expect(glass.tint, isNull);
    });

    testWidgets('内容层小按钮、筛选 Chip、标签与文字动作不用玻璃且热区 ≥44', (tester) async {
      await tester.pumpWidget(
        wrap(
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SmallSecondaryButton(text: '拒绝', onPressed: () {}),
              KitFilterChip(title: '全部', isSelected: true, onTap: () {}),
              TagText(
                text: '工作',
                color: Ios26Colors.blueTextLight,
                onTap: () {},
              ),
              TextActionButton(text: '编辑', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LiquidGlass), findsNothing);
      for (final type in [
        SmallSecondaryButton,
        KitFilterChip,
        TagText,
        TextActionButton,
      ]) {
        final size = tester.getSize(find.byType(type));
        expect(size.height, greaterThanOrEqualTo(44), reason: '$type 高度');
        expect(size.width, greaterThanOrEqualTo(44), reason: '$type 宽度');
      }
      // 小号文字动作使用加深蓝文字保证对比度。
      final textBtn = tester.widget<TextButton>(
        find.widgetWithText(TextButton, '编辑'),
      );
      final fg = textBtn.style?.foregroundColor?.resolve({});
      expect(fg, Ios26Colors.blueTextLight);
    });

    testWidgets('底栏 badge 为系统红椭圆白字，支持最小化状态切换', (tester) async {
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: AppBottomNavigation(
              selectedIndex: 0,
              onItemSelected: (_) {},
              items: const [
                BottomNavItem(
                  label: '首页',
                  icon: Icons.home_outlined,
                  badgeCount: 3,
                ),
                BottomNavItem(label: '设置', icon: Icons.settings_outlined),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final badge = tester.widget<Badge>(find.byType(Badge).first);
      expect(badge.backgroundColor, const Color(0xFFFF3B30));
      expect(badge.textColor, Colors.white);
    });

    testWidgets('弹窗：ios26 弹窗外壳 32 连续圆角，破坏性按钮用高对比红字', (tester) async {
      await tester.pumpWidget(
        wrap(
          Ios26AlertButtonBar(
            cancelText: zh.cancel,
            confirmText: zh.delete,
            destructive: true,
            onCancel: () {},
            onConfirm: () {},
          ),
        ),
      );
      final deleteText = tester.widget<Text>(find.text(zh.delete));
      expect(deleteText.style?.color, Ios26Colors.redTextLight);

      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.center,
            child: ConfirmDialog(
              title: '删除',
              message: '确定删除这条记录吗？',
              confirmText: zh.delete,
              dismissText: zh.cancel,
              destructive: true,
              onConfirm: () {},
              onDismiss: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final shellGlass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
      expect(shellGlass.borderRadius.topLeft.x, 32);
      final delText = tester.widget<Text>(find.text(zh.delete).last);
      expect(delText.style?.color, Ios26Colors.redTextLight);
    });

    testWidgets('菜单项图标在标题左侧、破坏性项为红色且行高 ≥44', (tester) async {
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.topLeft,
            child: SimpleMenuButton(
              items: const [
                SimpleMenuItem(title: '重命名', icon: Icons.edit),
                SimpleMenuItem(
                  title: '删除',
                  icon: Icons.delete_outline,
                  destructive: true,
                ),
              ],
              onItemSelected: (_, _) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byType(SimpleMenuButton));
      await tester.pumpAndSettle();
      final delItem = find.ancestor(
        of: find.text('删除'),
        matching: find.byType(MenuItemButton),
      );
      expect(delItem, findsOneWidget);
      final text = tester.widget<Text>(find.text('删除'));
      expect(text.style?.color, Ios26Colors.redTextLight);
      final iconFinder = find.descendant(
        of: delItem,
        matching: find.byType(Icon),
      );
      final icon = tester.widget<Icon>(iconFinder.first);
      expect(icon.color, Ios26Colors.redTextLight);
      final iconLeft = tester.getTopLeft(iconFinder.first).dx;
      final labelLeft = tester.getTopLeft(find.text('删除')).dx;
      expect(iconLeft, lessThan(labelLeft), reason: 'HIG 菜单符号应放在标题左侧');
      expect(tester.getSize(delItem).height, greaterThanOrEqualTo(44));
    });
  });

  group('iOS 26 模板与页面规范', () {
    testWidgets('KitFormScreen：trailing prominent 保存、关闭用符号、表单分组白卡', (
      tester,
    ) async {
      var saves = 0;
      var closes = 0;
      await tester.pumpWidget(
        wrap(
          KitFormScreen(
            title: '记一笔',
            isEditMode: false,
            onCloseClick: () => closes++,
            onSaveClick: () => saves++,
            content: const FormSection(title: '金额', children: [Text('字段内容')]),
          ),
        ),
      );
      await tester.pump();
      expect(find.byTooltip(zh.close), findsOneWidget);
      expect(find.text(zh.save), findsOneWidget);
      await tester.tap(find.text(zh.save));
      expect(saves, 1);

      await tester.pumpWidget(
        wrap(
          KitFormScreen(
            title: '记一笔',
            isEditMode: false,
            saveEnabled: false,
            onCloseClick: () => closes++,
            onSaveClick: () => saves++,
            content: const SizedBox(height: 120),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(zh.save));
      expect(saves, 1, reason: 'saveEnabled=false 时保存按钮禁用');
      expect(closes, 0);
    });

    testWidgets('KitListScreen：34pt 大标题随滚动切换为内联标题并切换磨砂底', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          KitListScreen<String>(
            title: '我的账本',
            onSearchClick: () {},
            isSearchActive: false,
            onSearchActiveChange: (_) {},
            searchQuery: '',
            onSearchQueryChange: (_) {},
            selectedFilterIndex: 0,
            onFilterSelected: (_) {},
            filterOptions: const ['全部', '支出'],
            items: List.generate(40, (i) => '条目 $i'),
            itemContent: (_, item) => ListTile(title: Text(item)),
            emptyState: const SizedBox.shrink(),
            noResultsState: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = tester.widget<KitHeader>(find.byType(KitHeader));
      expect(header.title, '我的账本');
      expect(header.largeTitle, isTrue);
      // 顶部：磨砂层透明（opacity 0），34pt 大标题在场。
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        0,
      );
      final largeTitle = tester.widget<Text>(
        find.byKey(KitHeader.largeTitleKey),
      );
      expect(largeTitle.style?.fontSize, 34);

      await tester.drag(find.byType(ListView).first, const Offset(0, -220));
      await tester.pumpAndSettle();
      // 滚动后：磨砂层淡入 + 分隔线，大标题收起、17pt 内联标题显示。
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        1,
      );
      expect(find.byKey(KitHeader.dividerKey), findsOneWidget);
      final inlineTitle = tester.widget<Text>(
        find.descendant(
          of: find.byKey(KitHeader.inlineTitleKey),
          matching: find.byType(Text),
        ),
      );
      expect(inlineTitle.style?.fontWeight, FontWeight.w600);
      expect(inlineTitle.style?.fontSize, 17);
    });

    testWidgets('SettingsScreen：SettingsCard 自动插入 0.5pt 分隔线且滚动后切内联标题', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.topCenter,
            child: SettingsCard(
              children: const [
                SizedBox(height: 48, child: Text('第一行')),
                SizedBox(height: 48, child: Text('第二行')),
                Divider(height: 1),
                SizedBox(height: 48, child: Text('第三行')),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final dividers = tester
          .widgetList<Divider>(find.byType(Divider))
          .toList();
      // 第一、二行之间自动补 1 条；第三行前已有显式 Divider 不重复插入。
      expect(dividers, hasLength(2));
      expect(dividers.first.indent, 57);

      await tester.pumpWidget(
        wrap(
          SettingsScreen(
            settings: const AppSettings(themeStyle: ThemeStyle.ios26),
            onSettingsChange: (_) {},
            onBackClick: () {},
            extraSections: [
              SettingsCard(
                children: List.generate(
                  8,
                  (i) => SizedBox(height: 56, child: Text('扩展项 $i')),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = tester.widget<KitHeader>(find.byType(KitHeader));
      expect(header.title, zh.settings);
      expect(header.largeTitle, isTrue);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        0,
        reason: '顶部（未滚动）透明',
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        1,
        reason: '滚动后磨砂 + 分隔',
      );
      expect(find.byKey(KitHeader.dividerKey), findsOneWidget);
      final inlineTitle = tester.widget<Text>(
        find.descendant(
          of: find.byKey(KitHeader.inlineTitleKey),
          matching: find.byType(Text),
        ),
      );
      expect(inlineTitle.style?.fontWeight, FontWeight.w600);
      expect(inlineTitle.style?.fontSize, 17);
    });

    testWidgets('ToolApprovalCard：内容层标准白卡 + 主次分明 Wrap 操作区', (tester) async {
      await tester.pumpWidget(
        wrap(
          Center(
            child: ToolApprovalCard(
              tool: 'delete_file',
              args: '{"path": "/tmp/a.txt"}',
              onAllowOnce: () {},
              onAllowAlways: () {},
              onDeny: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      final tokens = tokensFor(ThemeStyle.ios26, false);
      final root = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('delete_file'),
              matching: find.byType(Container),
            )
            .first,
      );
      final deco = root.decoration as BoxDecoration;
      expect(deco.color, tokens.colorScheme.surface);
      expect(deco.borderRadius, tokens.shapes.medium);
      expect(find.byType(Wrap), findsWidgets);
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(find.byType(SmallSecondaryButton), findsNWidgets(2));
      // 内容层（卡片/小按钮/主按钮）按 HIG 一律不套 Liquid Glass；
      // 主操作 PrimaryButton 用不透明系统蓝胶囊，颜色只给它一处。
      expect(find.byType(LiquidGlass), findsNothing);
      final primary = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(PrimaryButton),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(primary.color, tokens.colorScheme.primary);
    });
  });
}
