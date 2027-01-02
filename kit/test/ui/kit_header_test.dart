import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 统一页头 `KitHeader` + 页面骨架 `KitHeaderScaffold` 回归测试：
/// - 四类形态：大标题 / 小标题 / 返回 / 操作区；
/// - 滚动切换：顶部透明 → 滚动后磨砂 + 0.5pt 分隔线（含回顶恢复）；
/// - 材质参数：模糊 20、底雾半透明浅 0.70 / 深 0.74（内容透出）、分隔线 0.5pt，
///   降低透明度/关玻璃时退回不透明底且不挂 BackdropFilter；
/// - 内容从页头下方穿过（不被截断）；安全区（刘海）内边距合理；
/// - 点击热区 ≥44pt、无障碍标签保留；
/// - 非 iOS 26 主题不回退（64pt 实色顶栏、大标题忽略）；
/// - 旧入口 `Header` 与 `KitHeader` 同源兼容；
/// - 模板页不再有散装 header 残留（静态检查）。
void main() {
  Widget wrap(
    Widget child, {
    ThemeStyle style = ThemeStyle.ios26,
    bool dark = false,
    double topInset = 0,
    bool reduceTransparency = false,
    ThemeOptions options = const ThemeOptions(),
  }) {
    final tokens = tokensFor(style, dark);
    final zh = KitStrings.forLanguage(AppLanguage.chinese);
    return MaterialApp(
      theme: kitThemeData(tokens),
      // 放在 builder 里：Navigator（含后续 push 的页面）都在 KitTheme 作用域内。
      builder: (context, navigator) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            padding: base.padding.copyWith(top: topInset),
            viewPadding: base.viewPadding.copyWith(top: topInset),
          ),
          child: KitTheme(
            tokens: tokens,
            options: options,
            reduceTransparency: reduceTransparency,
            child: KitStringsScope(
              strings: zh,
              child: navigator ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: Scaffold(body: child),
    );
  }

  /// 一个够长的列表，用来触发滚动。
  Widget longList({int count = 40}) => Builder(
    builder: (context) => ListView.builder(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      itemCount: count,
      itemBuilder: (_, i) =>
          SizedBox(height: 72, child: Text('条目 $i', key: ValueKey('row_$i'))),
    ),
  );

  group('KitHeader 形态', () {
    testWidgets('iOS 26 小标题：内联标题 17pt Semibold、操作区玻璃钮 44pt、无障碍标签保留', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final dark in [false, true]) {
        var taps = 0;
        await tester.pumpWidget(
          wrap(
            KitHeaderScaffold(
              header: KitHeader(
                title: '待办助手',
                action1: IconButton(
                  key: const ValueKey('hdr-add'),
                  onPressed: () => taps++,
                  tooltip: '新建',
                  icon: const Icon(Icons.add),
                ),
                menu: IconButton(
                  key: const ValueKey('hdr-settings'),
                  onPressed: () {},
                  tooltip: '设置',
                  icon: const Icon(Icons.settings_outlined),
                ),
              ),
              bodyBuilder: (_) => const SizedBox.expand(),
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();

        final title = tester.widget<Text>(
          find.descendant(
            of: find.byKey(KitHeader.inlineTitleKey),
            matching: find.byType(Text),
          ),
        );
        expect(
          title.style?.fontSize,
          17,
          reason: 'HIG Headline 17pt / dark=$dark',
        );
        expect(title.style?.fontWeight, FontWeight.w600);
        // 相邻两个图标按钮合成一颗玻璃胶囊，每个热区 44×44。
        expect(find.byKey(const ValueKey('hdr-add')), findsOneWidget);
        expect(find.byKey(const ValueKey('hdr-settings')), findsOneWidget);
        expect(find.byTooltip('新建'), findsOneWidget);
        expect(find.byTooltip('设置'), findsOneWidget);
        final addRect = tester.getRect(find.byKey(const ValueKey('hdr-add')));
        final setRect = tester.getRect(
          find.byKey(const ValueKey('hdr-settings')),
        );
        expect(addRect.width, greaterThanOrEqualTo(44));
        expect(addRect.height, greaterThanOrEqualTo(44));
        expect(setRect.width, greaterThanOrEqualTo(44));
        expect(setRect.height, greaterThanOrEqualTo(44));
        // 语义标签（VoiceOver）：玻璃胶囊内每个按钮都带 label。
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.button == true &&
                w.properties.label == '新建',
          ),
          findsWidgets,
          reason: '按钮无语义标签 dark=$dark',
        );
        await tester.tap(find.byKey(const ValueKey('hdr-add')));
        await tester.pump();
        expect(taps, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      semantics.dispose();
    });

    testWidgets('返回形态：二级页无 leading 时自动补返回钮（44pt + 语义标签 + 可返回）', (tester) async {
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: KitHeaderScaffold(
                        header: const KitHeader(title: '二级页'),
                        bodyBuilder: (_) => const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                child: const Text('进入二级'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('进入二级'));
      await tester.pumpAndSettle();

      final back = find.byKey(const ValueKey('kit_header_back'));
      expect(back, findsOneWidget);
      expect(find.byTooltip('返回'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.label == '返回',
        ),
        findsWidgets,
      );
      final rect = tester.getRect(back);
      expect(rect.width, greaterThanOrEqualTo(44));
      expect(rect.height, greaterThanOrEqualTo(44));
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('进入二级'), findsOneWidget);
    });

    testWidgets('大标题形态：顶部 34pt 大标题、滚动收起并淡入 17pt 内联标题、回顶恢复', (tester) async {
      await tester.pumpWidget(
        wrap(
          KitHeaderScaffold(
            header: const KitHeader(title: '组件目录', largeTitle: true),
            bodyBuilder: (context) => longList(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 顶部：大标题 34pt（HIG Large Title 34/41）在场，内联标题透明（opacity 0），磨砂透明。
      final large = tester.widget<Text>(find.byKey(KitHeader.largeTitleKey));
      expect(large.style?.fontSize, 34);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        0,
      );
      expect(find.byKey(KitHeader.inlineTitleKey), findsNothing);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.inlineOpacityKey))
            .opacity,
        0,
      );

      // 滚动：大标题收起（从树里移除）、内联标题淡入、磨砂 + 分隔线出现。
      await tester.drag(find.byType(ListView), const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(find.byKey(KitHeader.largeTitleKey), findsNothing);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        1,
      );
      expect(find.byKey(KitHeader.dividerKey), findsOneWidget);
      final inlineTitle = tester.widget<Opacity>(
        find.byKey(KitHeader.inlineOpacityKey),
      );
      expect(inlineTitle.opacity, 1);
      final inlineText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(KitHeader.inlineTitleKey),
          matching: find.byType(Text),
        ),
      );
      expect(inlineText.style?.fontSize, 17);
      expect(inlineText.style?.fontWeight, FontWeight.w600);

      // 回顶：恢复透明 + 大标题。
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        0,
      );
      expect(find.byKey(KitHeader.largeTitleKey), findsOneWidget);
    });

    testWidgets('prominent 主操作：iOS 26 强调色胶囊 / 其它主题按钮热区均 ≥44pt', (tester) async {
      for (final style in [ThemeStyle.ios26, ThemeStyle.swiss]) {
        var saves = 0;
        await tester.pumpWidget(
          wrap(
            KitHeaderScaffold(
              header: KitHeader(
                title: '记一笔',
                prominentLabel: '保存',
                onProminentTap: () => saves++,
              ),
              bodyBuilder: (_) => const SizedBox.expand(),
            ),
            style: style,
          ),
        );
        await tester.pumpAndSettle();
        final save = find.text('保存');
        expect(save, findsOneWidget, reason: '$style');
        final rect = tester.getRect(
          style == ThemeStyle.ios26
              ? find.ancestor(of: save, matching: find.byType(LiquidGlass))
              : find.byType(FilledButton),
        );
        expect(rect.height, greaterThanOrEqualTo(44), reason: '$style 高度');
        expect(rect.width, greaterThanOrEqualTo(44), reason: '$style 宽度');
        await tester.tap(save);
        await tester.pump();
        expect(saves, 1, reason: '$style');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });
  });

  group('iOS 26 磨砂材质与滚动状态', () {
    testWidgets('顶部透明；滚动后磨砂层挂背景模糊 20 + 半透明底雾（浅 0.70 / 深 0.74）+ 0.5pt 分隔线', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          wrap(
            KitHeaderScaffold(
              header: const KitHeader(title: '设置', largeTitle: true),
              bodyBuilder: (_) => longList(),
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();

        // 顶部：透明度 0（透明）。
        expect(
          tester
              .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
              .opacity,
          0,
          reason: '顶部应透明 dark=$dark',
        );

        await tester.drag(find.byType(ListView), const Offset(0, -220));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
              .opacity,
          1,
          reason: '滚动后磨砂应显现 dark=$dark',
        );
        final frost = tester.widget<KitHeaderFrost>(
          find.byKey(KitHeader.frostKey),
        );
        expect(frost.blurSigma, kKitHeaderFrostBlurSigma);
        expect(frost.blurSigma, 20);
        // 底雾是半透明底色（浅 0.70 / 深 0.74）：下层内容能隐约透出，不是实底遮住。
        final fogBox = tester.widget<ColoredBox>(
          find.descendant(
            of: find.descendant(
              of: find.byKey(KitHeader.frostKey),
              matching: find.byType(BackdropFilter),
            ),
            matching: find.byType(ColoredBox),
          ),
        );
        expect(
          fogBox.color.a,
          closeTo(
            dark ? kKitHeaderFrostAlphaDark : kKitHeaderFrostAlphaLight,
            0.005,
          ),
          reason: 'dark=$dark',
        );
        expect(
          find.descendant(
            of: find.byKey(KitHeader.frostKey),
            matching: find.byType(BackdropFilter),
          ),
          findsOneWidget,
          reason: '磨砂材质必须挂 BackdropFilter（背景模糊）',
        );
        // 必须裁到栏高：否则 BackdropFilter 会把整页内容一起模糊。
        expect(
          find.ancestor(
            of: find.descendant(
              of: find.byKey(KitHeader.frostKey),
              matching: find.byType(BackdropFilter),
            ),
            matching: find.descendant(
              of: find.byKey(KitHeader.frostKey),
              matching: find.byType(ClipRect),
            ),
          ),
          findsOneWidget,
          reason: 'BackdropFilter 必须裁在栏高范围内（ClipRect）',
        );
        // 分隔线 0.5pt。
        final dividerBox = tester.getSize(find.byKey(KitHeader.dividerKey));
        expect(dividerBox.height, 0.5);
        expect(kKitHeaderDividerThickness, 0.5);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      // 底雾半透明（深浅色都 < 1.0，内容能透出而不是实底遮住）。
      expect(kKitHeaderFrostAlphaLight, lessThan(1));
      expect(kKitHeaderFrostAlphaLight, greaterThanOrEqualTo(0.5));
      expect(kKitHeaderFrostAlphaDark, lessThan(1));
      expect(kKitHeaderFrostAlphaDark, greaterThanOrEqualTo(0.5));
    });

    testWidgets('降低透明度 / 关掉玻璃效果：不挂 BackdropFilter，退回不透明底 + 分隔线', (
      tester,
    ) async {
      final cases = <(bool, ThemeOptions)>[
        (true, const ThemeOptions()),
        (false, const ThemeOptions(glassEffects: false)),
      ];
      for (final (reduce, options) in cases) {
        await tester.pumpWidget(
          wrap(
            KitHeaderScaffold(
              header: const KitHeader(title: '设置', largeTitle: true),
              bodyBuilder: (_) => longList(),
            ),
            reduceTransparency: reduce,
            options: options,
          ),
        );
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(find.byKey(KitHeader.frostKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(KitHeader.frostKey),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
          reason: '回退时不得挂 BackdropFilter',
        );
        expect(find.byKey(KitHeader.dividerKey), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('内容从页头下方穿过且不被截断（顶部留白=安全区+栏高+大标题，滚动后条目进到栏下）', (tester) async {
      const safeTop = 59.0; // iPhone 刘海/灵动岛安全区示例
      await tester.pumpWidget(
        wrap(
          KitHeaderScaffold(
            header: const KitHeader(title: '目录', largeTitle: true),
            bodyBuilder: (_) => longList(),
          ),
          topInset: safeTop,
        ),
      );
      await tester.pumpAndSettle();

      // 首个条目初始在 安全区 + 56 栏高 + 56 大标题 之下。
      final firstRow = find.byKey(const ValueKey('row_0'));
      expect(
        tester.getTopLeft(firstRow).dy,
        greaterThanOrEqualTo(safeTop + 56 + 56),
      );
      // 页头高度包含安全区。
      final headerRect = tester.getRect(find.byType(KitHeader));
      expect(headerRect.top, 0);
      expect(headerRect.bottom, safeTop + 56 + 56);

      // 滚动后条目从栏下穿过（entry 顶边进入页头栏区域，但仍在树里、内容完整）。
      await tester.drag(find.byType(ListView), const Offset(0, -260));
      await tester.pumpAndSettle();
      final rowTop = tester
          .getTopLeft(find.byKey(const ValueKey('row_2'), skipOffstage: false))
          .dy;
      expect(rowTop, lessThan(safeTop + 56));
      expect(
        find.byKey(const ValueKey('row_2'), skipOffstage: false),
        findsOneWidget,
      );
      // 页头磨砂层只盖状态栏 + 56pt 栏高，不增加额外实底块。
      final frostSize = tester.getSize(find.byKey(KitHeader.frostKey));
      expect(frostSize.height, safeTop + 56);
    });

    testWidgets('非 iOS 26 主题不回退：64pt 实色顶栏、标题居中、大标题忽略', (tester) async {
      await tester.pumpWidget(
        wrap(
          KitHeaderScaffold(
            header: const KitHeader(
              title: '组件目录',
              largeTitle: true,
              menu: IconButton(onPressed: null, icon: Icon(Icons.settings)),
            ),
            bodyBuilder: (_) => const SizedBox.expand(),
          ),
          style: ThemeStyle.swiss,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(KitHeader.largeTitleKey), findsNothing);
      expect(find.byKey(KitHeader.frostKey), findsNothing);
      final headerRect = tester.getRect(find.byType(KitHeader));
      expect(headerRect.height, 64);
      // 标题在栏内居中。
      final title = tester.widget<Text>(
        find.descendant(
          of: find.byKey(KitHeader.inlineTitleKey),
          matching: find.byType(Text),
        ),
      );
      expect(title.style?.fontSize, greaterThan(17));
      final rect = tester.getRect(find.text('组件目录'));
      expect((rect.center.dx - headerRect.center.dx).abs(), lessThan(1.5));
    });

    testWidgets('Header 兼容入口与 KitHeader 同源（is KitHeader），旧参数照常可用', (
      tester,
    ) async {
      const legacy = Header(title: '旧标题', glassBackdrop: false, leading1: null);
      expect(legacy, isA<KitHeader>());
      expect(legacy.title, '旧标题');
      // 旧调用方在 iOS 26 下显式 glassBackdrop: true 仍能打开磨砂底。
      await tester.pumpWidget(
        wrap(
          const KitHeaderScaffold(
            header: Header(title: '旧页', glassBackdrop: true),
            bodyBuilder: _emptyBody,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(KitHeader.frostKey), findsOneWidget);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        1,
      );
    });
  });

  group('静态检查：模板页/设置页无散装 header 残留', () {
    test('kit 模板（KitListScreen / KitFormScreen / SettingsScreen）只用 KitHeader + KitHeaderScaffold', () {
      final files = [
        File('lib/src/ui/templates/list_screen.dart'),
        File('lib/src/ui/templates/form_screen.dart'),
        File('lib/src/ui/settings/settings_screen.dart'),
      ];
      for (final f in files) {
        expect(f.existsSync(), isTrue, reason: '${f.path} 不存在');
        final src = f.readAsStringSync();
        expect(src, contains('KitHeader('), reason: '${f.path} 应使用 KitHeader');
        expect(
          src,
          contains('KitHeaderScaffold('),
          reason: '${f.path} 应使用 KitHeaderScaffold',
        );
        expect(
          src,
          isNot(contains('ScrollEdgeEffect(')),
          reason: '${f.path} 仍有散装 ScrollEdgeEffect',
        );
        expect(
          src,
          isNot(contains('_scrolled')),
          reason: '${f.path} 仍有页面自管的 _scrolled 状态',
        );
        expect(
          src,
          isNot(contains('glassBackdrop: ios26')),
          reason: '${f.path} 仍手动传 glassBackdrop',
        );
      }
    });
  });
  testWidgets('iOS 26 页头：KitIconButton 与 raw IconButton 同口径玻璃圆钮（保留 Key / tooltip / 44pt / 点击）', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        KitHeaderScaffold(
          header: KitHeader(
            title: 'DayGet',
            leading1: KitIconButton(
              key: const ValueKey('hdr-kit-back'),
              icon: Icons.arrow_back,
              tooltip: '返回',
              onPressed: () => taps++,
            ),
          ),
          bodyBuilder: (_) => const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final header = find.byType(KitHeader);
    expect(
      find.descendant(of: header, matching: find.byType(LiquidGlass)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('hdr-kit-back')), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);
    final rect = tester.getRect(find.byTooltip('返回'));
    expect(rect.width, greaterThanOrEqualTo(44));
    expect(rect.height, greaterThanOrEqualTo(44));
    await tester.tap(find.byKey(const ValueKey('hdr-kit-back')));
    await tester.pump();
    expect(taps, 1);
  });

}

Widget _emptyBody(BuildContext context) => const SizedBox.expand();
