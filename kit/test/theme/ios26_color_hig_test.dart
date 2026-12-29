import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 HIG「Color / Dark Mode / Accessibility」回归测试：
/// 锁定系统色四态（浅/深 × 默认/增强对比度）、语义背景与前景层级、
/// 标签/徽章/状态色对比度门槛，以及 KitTheme 与系统增强对比度的联动。
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

/// 把前景色按 alpha 叠到背景色上（用于近似同色系淡胶囊底）。
Color over(Color fg, Color bg, double alpha) => Color.fromARGB(
  255,
  (fg.r * 255 * alpha + bg.r * 255 * (1 - alpha)).round(),
  (fg.g * 255 * alpha + bg.g * 255 * (1 - alpha)).round(),
  (fg.b * 255 * alpha + bg.b * 255 * (1 - alpha)).round(),
);

void main() {
  Future<void> pumpIos(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    bool highContrast = false,
  }) {
    final tokens = tokensFor(
      ThemeStyle.ios26,
      dark,
      highContrast: highContrast,
    );
    return tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: highContrast),
            child: KitTheme(
              tokens: tokens,
              child: KitStringsScope(
                strings: KitStrings.forLanguage(AppLanguage.chinese),
                child: Scaffold(body: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('HIG Color：系统色四态与语义层级', () {
    test('全部系统色在四态下对所在卡片底色 ≥3:1（非文本图标门槛）', () {
      for (final dark in [false, true]) {
        final card = dark ? Ios26Colors.cardDark : Ios26Colors.cardLight;
        for (final hc in [false, true]) {
          for (final hue in Ios26SystemHue.values) {
            final color = Ios26Colors.adaptive(
              hue,
              isDark: dark,
              highContrast: hc,
            );
            expect(
              contrast(color, card),
              greaterThanOrEqualTo(3.0),
              reason: '$hue dark=$dark highContrast=$hc',
            );
          }
        }
      }
    });

    test('增强对比度变体与默认色区分明显', () {
      for (final hue in Ios26SystemHue.values) {
        final light = Ios26Colors.adaptive(
          hue,
          isDark: false,
          highContrast: false,
        );
        final lightHc = Ios26Colors.adaptive(
          hue,
          isDark: false,
          highContrast: true,
        );
        final dark = Ios26Colors.adaptive(
          hue,
          isDark: true,
          highContrast: false,
        );
        final darkHc = Ios26Colors.adaptive(
          hue,
          isDark: true,
          highContrast: true,
        );
        expect(lightHc, isNot(light), reason: '$hue 浅色高对比应换色');
        expect(darkHc, isNot(dark), reason: '$hue 深色高对比应换色');
        expect(
          contrast(lightHc, Colors.white),
          greaterThan(contrast(light, Colors.white)),
          reason: '$hue 浅色增强对比度后与白卡区分度应更高',
        );
      }
    });

    test('分组背景三级与前景四级语义齐备且层级方向正确', () {
      expect(Ios26Colors.groupedBackgroundLight, Ios26Colors.backgroundLight);
      expect(
        Ios26Colors.secondaryGroupedBackgroundLight,
        Ios26Colors.cardLight,
      );
      expect(Ios26Colors.groupedBackgroundDark, Ios26Colors.backgroundDark);
      expect(Ios26Colors.secondaryGroupedBackgroundDark, Ios26Colors.cardDark);
      expect(
        Ios26Colors.tertiaryGroupedBackgroundDark,
        Ios26Colors.elevatedDark,
      );
      // 浅色下 label → quaternary 逐渐变浅；深色下逐渐变暗。
      expect(
        Ios26Colors.tertiaryLabelLight.computeLuminance(),
        greaterThan(Ios26Colors.secondaryLabelLight.computeLuminance()),
      );
      expect(
        Ios26Colors.quaternaryLabelLight.computeLuminance(),
        greaterThan(Ios26Colors.tertiaryLabelLight.computeLuminance()),
      );
      expect(
        Ios26Colors.tertiaryLabelDark.computeLuminance(),
        lessThan(Ios26Colors.secondaryLabelDark.computeLuminance()),
      );
      expect(
        Ios26Colors.quaternaryLabelDark.computeLuminance(),
        lessThan(Ios26Colors.tertiaryLabelDark.computeLuminance()),
      );
      expect(Ios26Colors.linkLight, Ios26Colors.blueLight);
      expect(Ios26Colors.linkDark, Ios26Colors.blueDark);
      expect(
        Ios26Colors.linkHighContrastLight,
        Ios26Colors.blueHighContrastLight,
      );
      expect(
        Ios26Colors.linkHighContrastDark,
        Ios26Colors.blueHighContrastDark,
      );
    });
  });

  group('HIG Accessibility：对比度门槛', () {
    test('四态标签色在对应淡胶囊底上 ≥4.5:1', () {
      final sets = <String, Map<String, Color>>{
        'L': ios26LightTagColors,
        'LHC': ios26LightHighContrastTagColors,
        'D': ios26DarkTagColors,
        'DHC': ios26DarkHighContrastTagColors,
      };
      for (final entry in sets.entries) {
        final dark = entry.key.startsWith('D');
        final base = dark ? Ios26Colors.cardDark : Ios26Colors.cardLight;
        final alpha = dark ? 0.20 : 0.12;
        for (final tag in entry.value.entries) {
          final capsule = over(tag.value, base, alpha);
          expect(
            contrast(tag.value, capsule),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} 标签 ${tag.key} 在淡胶囊底上应 ≥4.5:1',
          );
        }
      }
    });

    test('四态破坏性文字、alert 胶囊与角标数字 ≥4.5:1', () {
      for (final dark in [false, true]) {
        for (final hc in [false, true]) {
          final red = Ios26Colors.destructiveText(
            isDark: dark,
            highContrast: hc,
          );
          final capsule = Ios26Colors.neutralCapsule(
            isDark: dark,
            highContrast: hc,
          );
          expect(
            contrast(red, capsule),
            greaterThanOrEqualTo(4.5),
            reason: '破坏性文字 dark=$dark hc=$hc 在中性胶囊上应 ≥4.5:1',
          );

          final badgeBg = Ios26Colors.badgeRed(isDark: dark, highContrast: hc);
          final badgeFg = Ios26Colors.badgeForeground(
            isDark: dark,
            highContrast: hc,
          );
          if (hc) {
            expect(
              contrast(badgeFg, badgeBg),
              greaterThanOrEqualTo(4.5),
              reason: '增强对比度下角标数字 dark=$dark 应 ≥4.5:1',
            );
          }
        }
      }
    });

    test('四态成功/警告强调色 ≥4.5:1；选中蓝符号 ≥3:1', () {
      for (final dark in [false, true]) {
        final card = dark ? Ios26Colors.cardDark : Ios26Colors.cardLight;
        for (final hc in [false, true]) {
          for (final color in [
            Ios26Colors.successAccent(isDark: dark, highContrast: hc),
            Ios26Colors.warningAccent(isDark: dark, highContrast: hc),
          ]) {
            expect(
              contrast(color, card),
              greaterThanOrEqualTo(4.5),
              reason: '状态强调色 dark=$dark hc=$hc 应 ≥4.5:1',
            );
          }
          // 选中态蓝用于符号/选中泡；浅色默认保持系统蓝（≥3:1，HIG 符号门槛）。
          expect(
            contrast(
              Ios26Colors.selectedBlue(isDark: dark, highContrast: hc),
              card,
            ),
            greaterThanOrEqualTo(3.0),
          );
        }
      }
      // 浅色小字强调蓝走 blueTextLight（≥4.5:1）。
      expect(
        contrast(Ios26Colors.blueTextLight, Ios26Colors.cardLight),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('增强对比度下 prominent 按钮前景在染色底上 ≥4.5:1', () {
      for (final isDark in [false, true]) {
        final scheme = tokensFor(
          ThemeStyle.ios26,
          isDark,
          highContrast: true,
        ).colorScheme;
        expect(
          contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(4.5),
          reason: '增强对比度 dark=$isDark 主按钮文字应 ≥4.5:1',
        );
      }
    });
  });

  group('高对比联动与组件落地', () {
    testWidgets('Ios26KitThemeScope 跟随 MediaQuery.highContrast 同步色板', (
      tester,
    ) async {
      late ThemeTokens resolved;
      late bool hc;
      late bool reduceTrans;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(highContrast: true),
          child: Ios26KitThemeScope(
            tokens: tokensFor(ThemeStyle.ios26, false),
            child: Builder(
              builder: (context) {
                resolved = KitTheme.of(context);
                hc = ios26HighContrastOf(context);
                reduceTrans = reduceTransparencyOf(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(resolved.colorScheme.primary, Ios26Colors.blueHighContrastLight);
      expect(resolved.highContrast, isTrue);
      expect(
        resolved.tagColor('clay'),
        ios26LightHighContrastTagColors['clay'],
      );
      expect(hc, isTrue);
      expect(reduceTrans, isTrue);
    });

    testWidgets('AppSettingsIcon 近黑砖上语义符号对比 ≥3:1，浅色砖与白卡 ≥3:1', (tester) async {
      final icons = [
        Icons.palette_outlined,
        Icons.dark_mode_outlined,
        Icons.brightness_6_outlined,
        Icons.animation_outlined,
        Icons.language_outlined,
        Icons.notifications_none,
        Icons.person_outline,
        Icons.lock_outline,
        Icons.star_outline,
        Icons.delete_outline,
        Icons.info_outline,
        Icons.settings_outlined,
        Icons.home_outlined,
        Icons.calendar_today_outlined,
        Icons.chat_bubble_outline,
        Icons.favorite_border,
      ];
      for (final dark in [false, true]) {
        final card = dark ? Ios26Colors.cardDark : Ios26Colors.cardLight;
        for (final icon in icons) {
          for (final hc in [false, true]) {
            final tokens = tokensFor(ThemeStyle.ios26, dark, highContrast: hc);
            await tester.pumpWidget(
              MaterialApp(
                theme: kitThemeData(tokens),
                home: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(highContrast: hc),
                    child: KitTheme(
                      tokens: tokens,
                      child: AppSettingsIcon(
                        icon: icon,
                        contentColor: tokens.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            );
            final box =
                tester
                        .widget<Container>(find.byType(Container).first)
                        .decoration!
                    as BoxDecoration;
            final bg = box.color!;
            final glyph = tester.widget<Icon>(find.byType(Icon));
            expect(
              bg,
              dark
                  ? Ios26Colors.settingsTileDark
                  : Ios26Colors.settingsTileLight,
              reason: '设置图标砖应为近黑底色',
            );
            expect(
              contrast(glyph.color!, bg),
              greaterThanOrEqualTo(3.0),
              reason: '设置图标 $icon dark=$dark hc=$hc 符号与砖底应 ≥3:1',
            );
            if (!dark) {
              expect(
                contrast(bg, card),
                greaterThanOrEqualTo(3.0),
                reason: '浅色近黑砖与白卡应 ≥3:1',
              );
            }
          }
        }
      }
    });

    testWidgets('Ios26AlertButtonBar 增强对比度破坏性文字达标', (tester) async {
      await pumpIos(
        tester,
        Ios26AlertButtonBar(
          cancelText: '取消',
          confirmText: '删除',
          onCancel: () {},
          onConfirm: () {},
          destructive: true,
        ),
        highContrast: true,
      );
      final text = tester.widget<Text>(find.text('删除'));
      final fg = text.style!.color!;
      final capsule = Ios26Colors.neutralCapsule(
        isDark: false,
        highContrast: true,
      );
      expect(
        fg,
        Ios26Colors.destructiveText(isDark: false, highContrast: true),
      );
      expect(contrast(fg, capsule), greaterThanOrEqualTo(4.5));
    });

    testWidgets('ToggleRow 高对比轨道与白旋钮 ≥4.5:1', (tester) async {
      await pumpIos(
        tester,
        ToggleRow(title: '开关', isChecked: true, onCheckedChange: (_) {}),
        highContrast: true,
      );
      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(ToggleRow),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final track = (container.decoration! as BoxDecoration).color!;
      expect(
        track,
        Ios26Colors.successAccent(isDark: false, highContrast: true),
      );
      expect(contrast(Colors.white, track), greaterThanOrEqualTo(4.5));
    });
  });
}
