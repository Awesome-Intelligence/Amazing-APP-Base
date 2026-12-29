import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 表面层级 token（D）、字阶/段距 token（E）、统一语义图标集（F）。
/// 数值逐项对照 Apple HIG 原文（Typography iOS 表 / Color 分组背景语义 /
/// SF Symbols weights & scales）与打包的 SF Symbols 字体映射。
Widget _wrap(Widget child, {bool dark = false, ThemeTokens? tokens}) {
  final t =
      tokens ??
      tokensFor(
        ThemeStyle.ios26,
        dark,
        iosPalette: IosPalette.system,
      );
  return MaterialApp(
    theme: kitThemeData(t),
    home: KitTheme(
      tokens: t,
      child: KitStringsScope(
        strings: KitStrings.forLanguage(AppLanguage.chinese),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('D：iOS 26 表面层级 token', () {
    test('分组背景语义对齐 HIG（整页 / 分组卡 / 嵌套 / 分隔线）', () {
      final light = Ios26Surfaces.resolve(
        palette: IosPalette.system,
        isDark: false,
      );
      expect(light.pageBackground, Ios26Colors.groupedBackgroundLight);
      expect(light.cardBackground, Ios26Colors.secondaryGroupedBackgroundLight);
      expect(
        light.nestedBackground,
        Ios26Colors.tertiaryGroupedBackgroundLight,
      );
      expect(light.separator, Ios26Colors.separatorLight);
      expect(light.opaqueSeparator, Ios26Colors.opaqueSeparatorLight);
      expect(light.fill, Ios26Colors.fillLight);

      final dark = Ios26Surfaces.resolve(
        palette: IosPalette.system,
        isDark: true,
      );
      expect(dark.pageBackground, Ios26Colors.groupedBackgroundDark);
      expect(dark.cardBackground, Ios26Colors.secondaryGroupedBackgroundDark);
      expect(dark.nestedBackground, Ios26Colors.tertiaryGroupedBackgroundDark);
      expect(dark.separator, Ios26Colors.separatorDark);
      expect(dark.fill, Ios26Colors.fillDark);
    });

    test('高亮半透明、明暗可读，mono 走中性灰（只换颜色 token）', () {
      final light = Ios26Surfaces.resolve(
        palette: IosPalette.system,
        isDark: false,
      );
      final dark = Ios26Surfaces.resolve(
        palette: IosPalette.system,
        isDark: true,
      );
      // 荧光高亮是半透明底（alpha < 1），不是压字的不透明灰块。
      expect(light.highlight.a, lessThan(1));
      expect(dark.highlight.a, lessThan(1));
      expect(light.highlightPending.a, greaterThan(light.highlight.a));
      expect(dark.highlightPending.a, greaterThan(dark.highlight.a));
      // 系统色板：偏黄（红绿高、蓝低）。
      expect(light.highlight.r, greaterThan(light.highlight.b));
      expect(light.highlight.g, greaterThan(light.highlight.b));
      // mono：中性灰（RGB 通道相等）。
      final monoLight = Ios26Surfaces.resolve(
        palette: IosPalette.mono,
        isDark: false,
      );
      expect(monoLight.highlight.r, monoLight.highlight.g);
      expect(monoLight.highlight.g, monoLight.highlight.b);
      expect(monoLight.pageBackground, light.pageBackground);
      expect(monoLight.cardBackground, light.cardBackground);
    });

    test('tokensFor / applyToTokens 带上表面层级与排版 token', () {
      final light = tokensFor(ThemeStyle.ios26, false);
      expect(light.ios26Surfaces.cardBackground, isNot(Colors.transparent));
      expect(light.typography, KitTypography.ios26);
      final mono = tokensFor(
        ThemeStyle.ios26,
        false,
        iosPalette: IosPalette.mono,
      );
      expect(mono.ios26Surfaces.highlight, isNot(light.ios26Surfaces.highlight));
      final applied = const ThemeOptions(
        iosPalette: IosPalette.mono,
      ).applyToTokens(light);
      expect(
        applied.ios26Surfaces.palette,
        IosPalette.mono,
      );
    });

    testWidgets('GroupedSection 禁止卡中套卡；分隔线在 3x 屏为 1 物理像素', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) {
              return Column(
                children: [
                  GroupedSection(
                    header: '分组',
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('第一行'),
                      ),
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('第二行'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const HairlineSeparator(),
                ],
              );
            },
          ),
        ),
      );
      expect(find.text('分组'), findsOneWidget);
      expect(find.byType(HairlineSeparator), findsNWidgets(2));
      final box = tester.renderObject<RenderBox>(find.byType(HairlineSeparator).last);
      final dpr = tester.view.devicePixelRatio;
      expect(box.size.height, closeTo(1 / dpr, 1e-6));

      // 嵌套：不套卡 —— 内层退化为平铺内容，整棵树只有外层的分组卡底色。
      final tokens = tokensFor(ThemeStyle.ios26, false);
      await tester.pumpWidget(
        _wrap(
          GroupedSection(
            children: [
              GroupedSection(children: const [Text('内层')]),
            ],
          ),
          tokens: tokens,
        ),
      );
      expect(find.text('内层'), findsOneWidget);
      final cards = tester
          .widgetList<Material>(find.byType(Material))
          .where((m) => m.color == tokens.ios26Surfaces.cardBackground)
          .length;
      expect(cards, 1);
    });

    testWidgets('QuoteIndent / GlassFloatingBar / SurfacePanel 在 iOS 26 渲染', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              const QuoteIndent(child: Text('引用句')),
              GlassFloatingBar(
                padding: const EdgeInsets.all(8),
                child: const Text('浮层'),
              ),
              const SurfacePanel(child: Text('卡')),
            ],
          ),
        ),
      );
      expect(find.text('引用句'), findsOneWidget);
      expect(find.byType(LiquidGlass), findsOneWidget);
      expect(find.text('卡'), findsOneWidget);
    });

    testWidgets('AppCard 在 iOS 26 用 cardBackground token', (tester) async {
      await tester.pumpWidget(_wrap(const AppCard(child: Text('卡片'))));
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(AppCard),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(
        material.color,
        tokensFor(ThemeStyle.ios26, false).ios26Surfaces.cardBackground,
      );
    });
  });

  group('E：iOS 26 字阶与排版 token（对照 HIG 原文表）', () {
    test('11 档字号 / 行高 / 字距 / 字重逐项一致', () {
      const expected = <Ios26TextStyle, List<double>>{
        // size, leading, tracking, weight, emphasizedWeight
        Ios26TextStyle.largeTitle: [34, 41, 0.40, 400, 700],
        Ios26TextStyle.title1: [28, 34, 0.38, 400, 700],
        Ios26TextStyle.title2: [22, 28, -0.26, 400, 700],
        Ios26TextStyle.title3: [20, 25, -0.45, 400, 600],
        Ios26TextStyle.headline: [17, 22, -0.43, 600, 600],
        Ios26TextStyle.body: [17, 22, -0.43, 400, 600],
        Ios26TextStyle.callout: [16, 21, -0.31, 400, 600],
        Ios26TextStyle.subhead: [15, 20, -0.23, 400, 600],
        Ios26TextStyle.footnote: [13, 18, -0.08, 400, 600],
        Ios26TextStyle.caption1: [12, 16, 0.0, 400, 600],
        Ios26TextStyle.caption2: [11, 13, 0.06, 400, 600],
      };
      expect(expected.keys.toSet(), Ios26TextStyle.values.toSet());
      for (final entry in expected.entries) {
        final v = entry.value;
        final style = ios26TypeStyle(entry.key);
        expect(style.fontSize, v[0], reason: '${entry.key} size');
        expect(style.height, closeTo(v[1] / v[0], 1e-6), reason: '${entry.key} leading');
        expect(style.letterSpacing, closeTo(v[2], 1e-6), reason: '${entry.key} tracking');
        expect(style.fontWeight?.value, v[3].toInt(), reason: '${entry.key} weight');
        final em = ios26TypeStyle(entry.key, emphasized: true);
        expect(em.fontWeight?.value, v[4].toInt(), reason: '${entry.key} emphasized');
        expect(style.fontFamily, kSfProFamily);
        expect(style.color, isNull);
      }
    });

    test('Bold Text 在所选字重上再加粗一档；颜色可注入', () {
      final regular = ios26TypeStyle(Ios26TextStyle.body);
      final bold = ios26TypeStyle(
        Ios26TextStyle.body,
        boldText: true,
        color: const Color(0xFF112233),
      );
      expect(bold.fontWeight!.value, greaterThan(regular.fontWeight!.value));
      expect(bold.color, const Color(0xFF112233));
      expect(bold.fontSize, regular.fontSize);
      expect(bold.letterSpacing, regular.letterSpacing);
    });

    test('段距 token：iOS 26 走 8pt 网格，M3 保持自身节奏', () {
      expect(KitTypography.ios26.paragraphSpacing, 8);
      expect(KitTypography.ios26.headingSpacing, 6);
      expect(KitTypography.ios26.listItemSpacing, 4);
      expect(KitTypography.m3.paragraphSpacing, 12);
      expect(KitTypography.ios26, isNot(KitTypography.m3));
      expect(tokensFor(ThemeStyle.ios26, false).typography, KitTypography.ios26);
      expect(tokensFor(ThemeStyle.swiss, false).typography, KitTypography.m3);
    });
  });

  group('F：统一 SF 风格语义图标集', () {
    test('每个语义图标都进 SF 映射表且共用同一字体族', () {
      expect(KitSymbols.all.length, greaterThanOrEqualTo(30));
      for (final symbol in KitSymbols.all) {
        final mapped = kSfSymbolIcons[symbol.fallback];
        expect(mapped, isNotNull, reason: '${symbol.key} 缺 SF 映射');
        expect(mapped!.fontFamily, kSfSymbolsFontFamily, reason: symbol.key);
        expect(mapped.fontPackage, kSfSymbolsFontPackage, reason: symbol.key);
      }
      // 场景内 5 个易走样的图标（回形针 / 书签 / 灯泡 / 手势 / 麦克风）
      // 映射到 5 个不同字形（同一字体、同一 Medium 比例线宽）。
      final glyphs = {
        KitSymbols.attach,
        KitSymbols.bookmark,
        KitSymbols.lightbulb,
        KitSymbols.handTap,
        KitSymbols.mic,
      }.map((s) => kSfSymbolIcons[s.fallback]!.codePoint).toSet();
      expect(glyphs.length, 5);
    });

    test('尺寸档对齐 HIG 字阶（13 / 17 / 22 / 28）', () {
      expect(KitIconSize.small.points, 13);
      expect(KitIconSize.medium.points, 17);
      expect(KitIconSize.large.points, 22);
      expect(KitIconSize.extraLarge.points, 28);
    });

    testWidgets('KitIcon 在 iOS 26 用 SF 字形，其它主题回落 Material 变体', (
      tester,
    ) async {
      late IconData iosIcon;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) {
              iosIcon = kitSymbolIcon(context, KitSymbols.attach);
              return const KitIcon(KitSymbols.attach, size: KitIconSize.small);
            },
          ),
        ),
      );
      expect(iosIcon.fontFamily, kSfSymbolsFontFamily);
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.size, 13);

      late IconData swissIcon;
      await tester.pumpWidget(
        AppTheme(
          style: ThemeStyle.swiss,
          darkTheme: false,
          child: Builder(
            builder: (context) {
              swissIcon = kitSymbolIcon(context, KitSymbols.attach);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(swissIcon.fontFamily, isNot(kSfSymbolsFontFamily));
    });
  });
}
