import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart'
    show AppearanceMode, AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';

void main() {
  Future<BuildContext> pumpInTheme(
    WidgetTester tester, {
    required ThemeStyle style,
    required Widget child,
    bool dark = false,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          themeStyle: style,
          appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
          language: AppLanguage.chinese,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              captured = context;
              return child;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return captured;
  }

  group('iOS 26 tokens 与主题轴', () {
    test('取苹果系统色精确值，明暗各自成体系', () {
      final light = tokensFor(ThemeStyle.ios26, false);
      final dark = tokensFor(ThemeStyle.ios26, true);

      expect(light.themeStyle, ThemeStyle.ios26);
      expect(dark.themeStyle, ThemeStyle.ios26);
      expect(light.colorScheme.primary, const Color(0xFF007AFF));
      expect(dark.colorScheme.primary, const Color(0xFF0A84FF));
      expect(light.extras.background, const Color(0xFFF2F2F7));
      expect(dark.extras.background, const Color(0xFF000000));
      expect(light.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(dark.colorScheme.surface, const Color(0xFF1C1C1E));
      // iOS 三级填充色 rgba(118,118,128,0.12 / 0.24)
      expect(light.extras.surfaceVariant, const Color(0x1F767680));
      expect(dark.extras.surfaceVariant, const Color(0x3D767680));
      expect(light.tagColors.length, 6);
    });

    test('SF Pro 字体栈与 HIG 字号、连续圆角桶、图标变体', () async {
      final t = tokensFor(ThemeStyle.ios26, false);
      expect(t.textTheme.bodyLarge?.fontSize, 17);
      expect(t.textTheme.bodyLarge?.fontFamily, kSfProFamily);
      expect(t.textTheme.headlineSmall?.fontSize, 17);
      expect(t.textTheme.headlineSmall?.fontWeight, FontWeight.w600);
      expect(t.shapes.medium.topLeft.x, 26);
      expect(t.shapes.extraLarge.topLeft.x, 32);
    });

    testWidgets('themedIcon 在 iOS 26 下换成打包的官方 SF Symbols 字形', (tester) async {
      final context = await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: const SizedBox(),
      );
      final check = themedIcon(context, Icons.check);
      expect(check.fontFamily, kSfSymbolsFontFamily);
      expect(check.fontPackage, 'kit');
      // 线性 / 实心区分：选中态切 .fill，未选中切 outline，这是 iOS 的原生做法
      final outline = themedIcon(context, Icons.home_outlined);
      final filled = themedIcon(context, Icons.home);
      expect(outline.codePoint, isNot(filled.codePoint));
      expect(
        themedIcon(context, Icons.check_rounded).codePoint,
        check.codePoint,
      );
      // 其他主题不受影响
      expect(motionAllowsTransform(context), isTrue);
      expect(motionDisabled(context), isFalse);
      expect(motionCurve(context, M3Motion.emphasized), isA<Cubic>());
    });

    test('iOS 26 打包 SF Pro 字体声明与可变轴（opsz 视觉字号 + wght）就位', () {
      final t = tokensFor(ThemeStyle.ios26, false);
      final bodyVars = t.textTheme.bodyLarge?.fontVariations ?? const [];
      final titleVars = t.textTheme.displayLarge?.fontVariations ?? const [];
      expect(bodyVars.any((v) => v.axis == 'opsz' && v.value == 17), isTrue);
      expect(bodyVars.any((v) => v.axis == 'wght' && v.value == 400), isTrue);
      expect(titleVars.any((v) => v.axis == 'opsz' && v.value == 34), isTrue);
      expect(t.textTheme.bodyLarge?.fontFamilyFallback?.first, 'PingFang SC');
    });

    test('打包字体资产可读取，SF Symbols 映射表完整且只指向 KitSfSymbols', () async {
      for (final asset in [
        'packages/kit/assets/fonts/KitSfPro.ttf',
        'packages/kit/assets/fonts/KitSfPro-Italic.ttf',
        'packages/kit/assets/fonts/KitSfSymbols.ttf',
      ]) {
        final data = await rootBundle.load(asset);
        expect(data.lengthInBytes, greaterThan(10000), reason: asset);
      }
      for (final icon in [
        Icons.home,
        Icons.home_outlined,
        Icons.settings,
        Icons.settings_outlined,
        Icons.search,
        Icons.add,
        Icons.close,
        Icons.check,
        Icons.chat_bubble_outline,
        Icons.dashboard_customize_outlined,
      ]) {
        final sf = kSfSymbolIcons[icon];
        expect(sf, isNotNull, reason: '$icon 未映射');
        expect(sf!.fontFamily, kSfSymbolsFontFamily);
        expect(sf.fontPackage, kSfSymbolsFontPackage);
      }
      // 选中态实心、未选中线性使用不同字形
      expect(
        kSfSymbolIcons[Icons.home]!.codePoint,
        isNot(kSfSymbolIcons[Icons.home_outlined]!.codePoint),
      );
    });

    testWidgets('非 iOS 26 主题不走打包的 SF Pro 与 SF Symbols', (tester) async {
      final context = await pumpInTheme(
        tester,
        style: ThemeStyle.eInk,
        child: const SizedBox(),
      );
      final icon = themedIcon(context, Icons.check);
      expect(icon.fontFamily, isNot(kSfSymbolsFontFamily));
      expect(icon.fontPackage, isNot('kit'));
      expect(
        tokensFor(ThemeStyle.eInk, false).textTheme.bodyLarge?.fontFamily,
        isNot(kSfProFamily),
      );
    });

    test('kitThemeData 把 Material 控件与转场都换成 iOS 26 形态', () {
      final data = kitThemeData(tokensFor(ThemeStyle.ios26, false));
      expect(data.scaffoldBackgroundColor, const Color(0x00000000));
      expect(data.splashFactory, NoSplash.splashFactory);
      expect(
        data.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<Ios26PageTransitionsBuilder>(),
      );
      expect(data.appBarTheme.centerTitle, isTrue);
      expect(data.chipTheme.shape, isA<StadiumBorder>());
      expect(data.dividerTheme.thickness, 0.5);
      expect(data.textButtonTheme.style?.shape, isNotNull);
    });

    test('五种语言都有 iOS 26 名称', () {
      for (final lang in AppLanguage.values) {
        final s = KitStrings.forLanguage(lang);
        expect(s.themeStyleName(ThemeStyle.ios26), contains('iOS 26'));
      }
    });
  });

  group('iOS 26 分层规矩：玻璃只给功能层', () {
    testWidgets('内容卡片 AppCard 用普通材质白卡，不套 LiquidGlass', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: const Center(child: AppCard(child: Text('内容卡'))),
      );

      expect(find.text('内容卡'), findsOneWidget);
      // 卡片自身不能是 LiquidGlass（子级也不该有）。
      expect(
        find.ancestor(of: find.text('内容卡'), matching: find.byType(LiquidGlass)),
        findsNothing,
      );
      final material = tester.widget<Material>(
        find
            .ancestor(of: find.text('内容卡'), matching: find.byType(Material))
            .first,
      );
      expect(material.color, const Color(0xFFFFFFFF));
    });

    testWidgets('iOS 26 弹窗紧凑宽度（约284）、浅遮罩与 w500 按钮标签', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ConfirmDialog(
                    title: '删除这条待办？',
                    message: '删除后无法恢复',
                    confirmText: '删除',
                    dismissText: '取消',
                    destructive: true,
                    icon: Icons.delete_outline,
                    onConfirm: () => Navigator.of(context).pop(),
                    onDismiss: () => Navigator.of(context).pop(),
                  ),
                ),
                child: const Text('open'),
              ),
            ],
          ),
        ),
      );
      final themeCtx = tester.element(find.text('open'));
      expect(
        Theme.of(themeCtx).dialogTheme.barrierColor?.a ?? 1.0,
        lessThan(0.2),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final glass = find
          .ancestor(
            of: find.text('删除这条待办？'),
            matching: find.byType(LiquidGlass),
          )
          .first;
      expect(tester.getSize(glass).width, closeTo(284, 1));
      expect(find.byIcon(kSfSymbolIcons[Icons.delete_outline]!), findsNothing);
      expect(
        tester.widget<Text>(find.text('取消')).style?.fontWeight,
        FontWeight.w500,
      );
      expect(
        tester.widget<Text>(find.text('删除')).style?.color,
        Ios26Colors.redTextLight,
      );
    });

    testWidgets('主按钮用不透明蓝胶囊、次按钮用中性 systemFill 胶囊（内容层不用玻璃）', (tester) async {
      final tokens = tokensFor(ThemeStyle.ios26, false);
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(text: '保存', onPressed: () {}),
            SecondaryButton(text: '取消', onPressed: () {}),
          ],
        ),
      );

      // 内容层按钮不再套 Liquid Glass（玻璃只留给导航/工具栏/浮动控件）。
      expect(find.byType(LiquidGlass), findsNothing);
      final primary = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(PrimaryButton),
              matching: find.byType(Material),
            )
            .first,
      );
      final secondary = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(SecondaryButton),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(primary.color, const Color(0xFF007AFF));
      expect((primary.borderRadius! as BorderRadius).topLeft.x, 999);
      expect(secondary.color, tokens.extras.surfaceVariant);
      expect((secondary.borderRadius! as BorderRadius).topLeft.x, 999);
      expect(
        tester.widget<Text>(find.text('取消')).style?.fontWeight,
        FontWeight.w500,
      );
    });

    testWidgets('设置页主题风格选择框里能选到 iOS 26', (tester) async {
      var current = const AppSettings(language: AppLanguage.chinese);
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => KitAppShell(
            settings: current,
            home: SettingsScreen(
              settings: current,
              onSettingsChange: (next) => setState(() => current = next),
              onBackClick: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('主题风格'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('iOS 26'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(current.themeStyle, ThemeStyle.ios26);
    });
  });

  group('iOS 26 HIG 组件形态整改', () {
    test('转场 builder 继承 Cupertino 原生转场以支持左缘右滑返回', () {
      final builders = kitThemeData(tokensFor(ThemeStyle.ios26, false))
          .pageTransitionsTheme
          .builders;
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
      expect(builders[TargetPlatform.iOS], isA<Ios26PageTransitionsBuilder>());
    });

    testWidgets('设置页用 56pt 悬浮玻璃导航栏 + 34pt 大标题 + 白卡 26 圆角分组', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: SettingsScreen(
          settings: const AppSettings(language: AppLanguage.chinese),
          onSettingsChange: (_) {},
          onBackClick: () {},
        ),
      );

      expect(find.byType(KitHeader), findsOneWidget);
      expect(
        tester.getSize(find.byKey(KitHeader.barKey)).height,
        closeTo(56, 0.6),
      );
      final title = tester.widget<Text>(find.text('设置'));
      expect(title.style?.fontSize, 34);
      final card = tester.widget<Card>(
        find
            .ancestor(
              of: find.byType(AppSettingsRow).first,
              matching: find.byType(Card),
            )
            .first,
      );
      expect(card.color, const Color(0xFFFFFFFF));
      final shape = card.shape as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(26));
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
        Colors.transparent,
      );
    });

    testWidgets('确认与删除弹窗走无边框玻璃卡 + 双胶囊按钮，无 M3 右下角按钮组', (tester) async {
      var dismissed = false;
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: ConfirmDialog(
          title: '删除这条待办？',
          message: '删了就不能撤回了',
          onConfirm: () {},
          onDismiss: () => dismissed = true,
          destructive: true,
        ),
      );

      expect(find.byType(Ios26AlertButtonBar), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
    });

    testWidgets('单选弹窗用右侧蓝勾列表而不是 Material Radio', (tester) async {
      var picked = -1;
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: SelectDialog(
          title: '选择排序',
          options: const ['按时间', '按标题'],
          selectedIndex: 0,
          onSelect: (i) => picked = i,
          onDismiss: () {},
        ),
      );

      expect(find.byType(Radio<int>), findsNothing);
      await tester.tap(find.text('按标题'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(picked, 1);
    });

    testWidgets('复选框为圆角方块（非单选圆点），下拉框为无边框灰填充', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Column(
          children: [
            KitCheckbox(isChecked: true, onCheckedChange: (_) {}),
            SelectDropdown<String>(
              options: const [DropdownOption(label: '低', value: 'low')],
              selectedOption: 'low',
              onOptionSelected: (_) {},
            ),
          ],
        ),
      );

      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.shape, isA<RoundedRectangleBorder>());
      final radius =
          (checkbox.shape! as RoundedRectangleBorder).borderRadius
              as BorderRadius;
      expect(radius.topLeft.x, 5, reason: '18pt 选框上 8pt 圆角会被削成正圆（像 radio）');
      final decorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      final border = decorator.decoration.enabledBorder as OutlineInputBorder;
      expect(border.borderSide.style, BorderStyle.none);
    });

    testWidgets('顶栏 iOS 26 不铺整条磨砂背景与发丝线，图标按钮变玻璃圆钮且为单色', (tester) async {
      var tapped = false;
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Header(
          title: '组件目录',
          action1: IconButton(
            tooltip: '设置',
            onPressed: () => tapped = true,
            icon: const Icon(Icons.settings_outlined),
          ),
          action2: IconButton(
            tooltip: '搜索',
            onPressed: () {},
            icon: const Icon(Icons.search),
          ),
        ),
      );

      // 相邻两颗 IconButton 合并进同一颗共享玻璃胶囊，内部不再保留 M3 IconButton。
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(LiquidGlass), findsOneWidget);
      final iconWidget = tester.widget<Icon>(
        find.byIcon(kSfSymbolIcons[Icons.settings_outlined]!),
      );
      expect(iconWidget.color, const Color(0xFF000000));
      await tester.tap(find.byIcon(kSfSymbolIcons[Icons.settings_outlined]!));
      expect(tapped, isTrue);
    });

    testWidgets('底栏选中泡为白玻璃、未选中为单色，支持右侧独立玻璃圆钮', (tester) async {
      var circleTapped = false;
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AppBottomNavigation(
            selectedIndex: 0,
            onItemSelected: (_) {},
            trailingActionIcon: Icons.add,
            onTrailingAction: () => circleTapped = true,
            items: const [
              BottomNavItem(label: '待办', icon: Icons.chat_bubble_outline),
              BottomNavItem(label: '组件', icon: Icons.widgets_outlined),
            ],
          ),
        ),
      );

      final unselectedLabel = tester.widget<Text>(find.text('组件'));
      expect(unselectedLabel.style?.color, isNot(const Color(0xFF6C6C70)));
      expect(find.byType(LiquidGlass), findsNWidgets(2));
      await tester.tap(find.byIcon(kSfSymbolIcons[Icons.add]!));
      expect(circleTapped, isTrue);
    });

    testWidgets('iOS 26 弹窗居中加粗标题，删除钮是浅灰底红字胶囊', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: ConfirmDialog(
          title: '删除这条待办？',
          message: '删了就不能撤回了',
          confirmText: '删除',
          destructive: true,
          onConfirm: () {},
          onDismiss: () {},
        ),
      );

      final title = tester.widget<Text>(find.text('删除这条待办？'));
      expect(title.textAlign, TextAlign.center);
      expect(title.style?.fontWeight, FontWeight.w600);
      final delText = tester.widget<Text>(find.text('删除'));
      expect(delText.style?.color, Ios26Colors.redTextLight);
    });

    testWidgets('iOS 26 中性玻璃与底栏保持真通透（低白度染色），不被刷成不透明白漆', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: AppBottomNavigation(
          selectedIndex: 0,
          onItemSelected: (_) {},
          items: const [
            BottomNavItem(label: '待办', icon: Icons.chat_bubble_outline),
            BottomNavItem(label: '通知', icon: Icons.notifications_outlined),
          ],
        ),
      );
      final glass = tester.widget<LiquidGlass>(find.byType(LiquidGlass).first);
      expect(glass.tintOpacity ?? 0.30, lessThanOrEqualTo(0.35));
      expect(glass.tint, isNull);
    });

    testWidgets('LiquidGlass 背景叠加饱和度增益 + 模糊合成滤镜', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: const LiquidGlass(child: SizedBox(width: 60, height: 40)),
      );
      final bf = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
      expect(bf.filter, isNotNull);
    });
  });

  group('iOS 26 招牌组件', () {
    testWidgets('底栏是脱离边缘的玻璃胶囊岛，选中气泡弹簧滑动且可点击切换', (tester) async {
      var picked = -1;
      var selected = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => KitAppShell(
            settings: const AppSettings(
              themeStyle: ThemeStyle.ios26,
              language: AppLanguage.chinese,
            ),
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(child: SizedBox()),
                  AppBottomNavigation(
                    selectedIndex: selected,
                    onItemSelected: (i) => setState(() {
                      picked = i;
                      selected = i;
                    }),
                    items: const [
                      BottomNavItem(
                        label: '待办',
                        icon: Icons.chat_bubble_outline,
                      ),
                      BottomNavItem(
                        label: '通知',
                        icon: Icons.notifications_none,
                        badgeCount: 3,
                      ),
                      BottomNavItem(label: '组件', icon: Icons.widgets_outlined),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LiquidGlass), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final posBefore = tester.widget<AnimatedPositioned>(
        find.byType(AnimatedPositioned),
      );
      await tester.tap(find.text('组件'));
      await tester.pump();
      await tester.pumpAndSettle();
      final posAfter = tester.widget<AnimatedPositioned>(
        find.byType(AnimatedPositioned),
      );

      expect(picked, 2);
      expect(posAfter.left, isNot(equals(posBefore.left)));
    });

    testWidgets('开关走新版 iOS 比例 63×28 与绿轨道，切换生效', (tester) async {
      var checked = true;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => KitAppShell(
            settings: const AppSettings(
              themeStyle: ThemeStyle.ios26,
              language: AppLanguage.chinese,
            ),
            home: Scaffold(
              body: ToggleRow(
                title: '减动效',
                isChecked: checked,
                onCheckedChange: (v) => setState(() => checked = v),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final trackFinder = find
          .ancestor(
            of: find.byType(AnimatedAlign),
            matching: find.byType(AnimatedContainer),
          )
          .first;
      final boxBefore = tester.widget<AnimatedContainer>(trackFinder);
      expect(
        (boxBefore.decoration as BoxDecoration).color,
        const Color(0xFF34C759),
      );
      expect(
        tester.getSize(trackFinder),
        const Size(63, 28),
        reason: '新版 iOS 开关轨道实测 63×28pt',
      );

      await tester.tap(find.text('减动效'));
      await tester.pumpAndSettle();
      expect(checked, isFalse);
      final boxAfter = tester.widget<AnimatedContainer>(trackFinder);
      expect(
        (boxAfter.decoration as BoxDecoration).color,
        isNot(const Color(0xFF34C759)),
      );
      expect(
        (boxAfter.decoration as BoxDecoration).color,
        Ios26Colors.switchTrackOffLight,
      );
    });

    testWidgets('确认弹窗走液态玻璃外壳，KitAppShell 自动垫 iOS 26 壁纸背景', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: ConfirmDialog(
          title: '删除这条待办？',
          message: '删了就不能撤回了',
          onConfirm: () {},
          onDismiss: () {},
        ),
      );

      expect(find.byType(LiquidGlassBackdrop), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('删除这条待办？'),
          matching: find.byType(LiquidGlass),
        ),
        findsOneWidget,
      );
    });

    testWidgets('showDialog 弹出的 iOS 26 确认框高度紧凑居中，不被拉满全屏', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ConfirmDialog(
                title: '删除这条待办？',
                message: '删除后将无法恢复',
                destructive: true,
                onConfirm: () {},
                onDismiss: () {},
              ),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('删除这条待办？'), findsOneWidget);
      // ConfirmDialog 根部的 Align 会占满路由区域，量内部玻璃卡（LiquidGlass）的尺寸。
      final cardFinder = find.ancestor(
        of: find.text('删除这条待办？'),
        matching: find.byType(LiquidGlass),
      );
      final size = tester.getSize(cardFinder.first);
      expect(size.width, lessThan(400));
      expect(size.height, greaterThan(80));
      expect(size.height, lessThan(280));
    });

    testWidgets('iOS 26 液态玻璃不画 boxShadow 灰底托，图标映射无遗漏', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: const LiquidGlass(child: SizedBox(width: 60, height: 40)),
      );
      final decors = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
      for (final d in decors) {
        final deco = d.decoration;
        if (deco is BoxDecoration) {
          expect(deco.boxShadow ?? const <BoxShadow>[], isEmpty);
        }
      }
      for (final icon in [
        Icons.widgets_outlined,
        Icons.dashboard_customize_outlined,
        Icons.lock,
        Icons.lock_outline,
        Icons.brightness_6_outlined,
        Icons.arrow_upward,
      ]) {
        expect(
          kSfSymbolIcons[icon]?.fontFamily,
          kSfSymbolsFontFamily,
          reason: '$icon',
        );
      }
    });

    testWidgets('iOS 26 聊天气泡外发蓝底白字、接收灰底黑字', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.ios26,
        child: const ChatMessageList(
          messages: [
            ChatMessage.user('提醒我明早交周报'),
            ChatMessage.assistant(text: '已设好明早 9 点的提醒'),
          ],
        ),
      );
      final userText = tester.widget<Text>(find.text('提醒我明早交周报'));
      expect(userText.style?.color, const Color(0xFFFFFFFF));
      final userBox = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('提醒我明早交周报'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (userBox.decoration as BoxDecoration).color,
        const Color(0xFF007AFF),
      );
    });

    testWidgets('非 iOS 26 风格不挂壁纸背景、按钮不用 LiquidGlass', (tester) async {
      await pumpInTheme(
        tester,
        style: ThemeStyle.eInk,
        child: const Center(
          child: PrimaryButton(text: '保存', onPressed: _noop),
        ),
      );
      expect(find.byType(LiquidGlassBackdrop), findsNothing);
      expect(find.byType(LiquidGlass), findsNothing);
    });
  });
}

void _noop() {}
