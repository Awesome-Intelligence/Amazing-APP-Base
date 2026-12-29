import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, AppearanceMode, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 26 双配色（system 系统彩 / mono 简约黑白）回归测试：
/// - 默认 system 与引入前完全一致（backward compatible）；
/// - 两套色板只在颜色 token 层不同，几何/排版/动效/玻璃共用；
/// - mono 语义色保留危险红最小语义，其余状态灰阶 + 图标可辨，对比度达标；
/// - 组件代码零 palette 分支（守卫测试）。
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

bool _isReddish(Color c) => c.r > c.g * 1.5 && c.r > c.b * 1.5;

/// 粗略判定中性灰：RGB 通道最大差 ≤ 6（#1C1C1E 这类近黑灰允许微小色偏）。
bool _isNeutral(Color c) {
  final maxC = [c.r, c.g, c.b].reduce((a, b) => a > b ? a : b);
  final minC = [c.r, c.g, c.b].reduce((a, b) => a < b ? a : b);
  return (maxC - minC).abs() <= 0.03;
}

void main() {
  group('ThemeOptions.iosPalette', () {
    test('默认 system，copyWith / 相等性 / hashCode 可靠', () {
      const d = ThemeOptions();
      expect(d.iosPalette, IosPalette.system);
      expect(d, const ThemeOptions(iosPalette: IosPalette.system));
      final mono = d.copyWith(iosPalette: IosPalette.mono);
      expect(mono.iosPalette, IosPalette.mono);
      expect(mono, isNot(d));
      expect(mono.hashCode, isNot(d.hashCode));
      expect(mono.copyWith(iosPalette: IosPalette.system), d);
    });

    test('applyToTokens 保留 ios26Chrome（强调色覆盖不丢色板）', () {
      final mono = tokensFor(
        ThemeStyle.ios26,
        false,
        iosPalette: IosPalette.mono,
      );
      final resolved = const ThemeOptions(
        iosPalette: IosPalette.mono,
        accentColor: Color(0xFF00695C),
      ).applyToTokens(mono);
      expect(resolved.ios26Chrome.palette, IosPalette.mono);
      expect(resolved.ios26Chrome.settingsTile, const Color(0xFF000000));
      expect(resolved.colorScheme.primary, const Color(0xFF00695C));
    });

    test('applyToTokens 会把色板不一致的 iOS 26 tokens 按开关重解析', () {
      final system = tokensFor(ThemeStyle.ios26, false);
      final resolved = const ThemeOptions(
        iosPalette: IosPalette.mono,
      ).applyToTokens(system);
      expect(resolved.ios26Chrome.palette, IosPalette.mono);
      expect(resolved.colorScheme.primary, const Color(0xFF000000));
      // 反向：mono tokens + 默认 system 开关 → 回到系统彩。
      final back = const ThemeOptions().applyToTokens(
        tokensFor(ThemeStyle.ios26, false, iosPalette: IosPalette.mono),
      );
      expect(back.ios26Chrome.palette, IosPalette.system);
      expect(back.colorScheme.primary, Ios26Colors.blueLight);
    });
  });

  group('token 层：system 默认不变 + mono 只换颜色', () {
    test('默认 system 与原有 iOS 26 色板逐项一致', () {
      final light = tokensFor(ThemeStyle.ios26, false);
      final dark = tokensFor(ThemeStyle.ios26, true);
      expect(light.colorScheme.primary, Ios26Colors.blueLight);
      expect(dark.colorScheme.primary, Ios26Colors.blueDark);
      expect(light.ios26Chrome.palette, IosPalette.system);
      expect(light.ios26Chrome.settingsTile, Ios26Colors.settingsTileLight);
      expect(dark.ios26Chrome.settingsTile, Ios26Colors.settingsTileDark);
      expect(
        light.ios26Chrome.settingsSymbol(Ios26SystemHue.blue),
        Ios26Colors.blueDark,
      );
      expect(light.ios26Chrome.switchTrackOn, Ios26Colors.greenLight);
      expect(dark.ios26Chrome.switchTrackOn, Ios26Colors.greenDark);
      expect(
        light.ios26Chrome.badgeBackground,
        Ios26Colors.badgeRed(isDark: false),
      );
      expect(light.ios26Chrome.accentTextColor(smallText: true),
          Ios26Colors.blueTextLight);
      expect(light.ios26Chrome.wallpaperColors.first,
          const Color(0xFFF3F5FC));
    });

    test('mono：明暗反转的黑白灰阶 token', () {
      final light = tokensFor(
        ThemeStyle.ios26,
        false,
        iosPalette: IosPalette.mono,
      );
      final dark = tokensFor(
        ThemeStyle.ios26,
        true,
        iosPalette: IosPalette.mono,
      );
      expect(light.colorScheme.primary, const Color(0xFF000000));
      expect(light.colorScheme.onPrimary, const Color(0xFFFFFFFF));
      expect(dark.colorScheme.primary, const Color(0xFFFFFFFF));
      expect(dark.colorScheme.onPrimary, const Color(0xFF000000));
      // 页面底色 / 卡片仍与 system 一致（共用风格，只换强调与镀铬色）。
      expect(light.extras.background, const Color(0xFFF2F2F7));
      expect(dark.extras.background, const Color(0xFF000000));
      expect(light.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(dark.colorScheme.surface, const Color(0xFF1C1C1E));
      // 图标砖：浅色黑砖白符号，深色反转白砖黑符号。
      expect(light.ios26Chrome.settingsTile, const Color(0xFF000000));
      expect(dark.ios26Chrome.settingsTile, const Color(0xFFFFFFFF));
      for (final hue in Ios26SystemHue.values) {
        expect(
          light.ios26Chrome.settingsSymbol(hue),
          const Color(0xFFFFFFFF),
          reason: 'mono 浅色符号统一白 $hue',
        );
        expect(
          dark.ios26Chrome.settingsSymbol(hue),
          const Color(0xFF000000),
          reason: 'mono 深色符号统一黑 $hue',
        );
      }
      // 开关：浅色黑轨白钮，深色反转白轨黑钮；关闭态保留系统灰轨道。
      expect(light.ios26Chrome.switchTrackOn, const Color(0xFF000000));
      expect(light.ios26Chrome.switchThumbOn, const Color(0xFFFFFFFF));
      expect(dark.ios26Chrome.switchTrackOn, const Color(0xFFFFFFFF));
      expect(dark.ios26Chrome.switchThumbOn, const Color(0xFF000000));
      expect(
        light.ios26Chrome.switchTrackOff,
        Ios26Colors.switchTrackOffColor(isDark: false),
      );
      // 角标：黑白反转。
      expect(light.ios26Chrome.badgeBackground, const Color(0xFF000000));
      expect(light.ios26Chrome.badgeForeground, const Color(0xFFFFFFFF));
      expect(dark.ios26Chrome.badgeBackground, const Color(0xFFFFFFFF));
      expect(dark.ios26Chrome.badgeForeground, const Color(0xFF000000));
      // 标签六键全灰阶且互相一致。
      expect(light.tagColors.values.toSet().length, 1);
      expect(dark.tagColors.values.toSet().length, 1);
      expect(light.tagColors.values.first, const Color(0xFF1C1C1E));
      expect(dark.tagColors.values.first, const Color(0xFFF2F2F7));
      // 壁纸 / 扩展语义色去彩。
      for (final c in light.ios26Chrome.wallpaperColors) {
        expect(_isNeutral(c), isTrue, reason: 'mono 浅色壁纸应中性灰 $c');
      }
      for (final c in dark.ios26Chrome.wallpaperColors) {
        expect(_isNeutral(c), isTrue, reason: 'mono 深色壁纸应中性灰 $c');
      }
      expect(_isNeutral(light.extendedColors.success), isTrue);
      expect(_isNeutral(light.extendedColors.warning), isTrue);
      expect(_isNeutral(dark.extendedColors.aiAccent), isTrue);
    });

    test('mono 保留最小语义：危险/错误红仍在，成功/警告转灰靠图标文案区分', () {
      for (final dark in [false, true]) {
        final system = tokensFor(ThemeStyle.ios26, dark);
        final mono = tokensFor(
          ThemeStyle.ios26,
          dark,
          iosPalette: IosPalette.mono,
        );
        // 危险红：与 system 同一套红色（未悄悄全灰）。
        expect(mono.ios26Chrome.statusError, system.ios26Chrome.statusError);
        expect(_isReddish(mono.ios26Chrome.statusError), isTrue);
        expect(_isReddish(mono.colorScheme.error), isTrue);
        // 成功/警告：系统彩 → 灰阶，且与 system 不同。
        expect(mono.ios26Chrome.statusSuccess, isNot(system.ios26Chrome.statusSuccess));
        expect(mono.ios26Chrome.statusWarning, isNot(system.ios26Chrome.statusWarning));
        expect(_isNeutral(mono.ios26Chrome.statusSuccess), isTrue);
        expect(_isNeutral(mono.ios26Chrome.statusWarning), isTrue);
      }
    });

    test('mono 与 system 共用几何 / 圆角 / 排版 / 间距 / 风格', () {
      for (final dark in [false, true]) {
        final system = tokensFor(ThemeStyle.ios26, dark);
        final mono = tokensFor(
          ThemeStyle.ios26,
          dark,
          iosPalette: IosPalette.mono,
        );
        expect(mono.themeStyle, system.themeStyle);
        expect(mono.isDark, system.isDark);
        expect(mono.shapes.medium, system.shapes.medium);
        expect(mono.shapes.extraLarge, system.shapes.extraLarge);
        expect(mono.spacing.density, system.spacing.density);
        expect(mono.cornerStyle, system.cornerStyle);
        expect(mono.textTheme.displayLarge?.fontSize,
            system.textTheme.displayLarge?.fontSize);
        expect(mono.textTheme.bodyLarge?.fontFamily,
            system.textTheme.bodyLarge?.fontFamily);
        expect(mono.textTheme.bodyLarge?.fontWeight,
            system.textTheme.bodyLarge?.fontWeight);
      }
    });

    test('mono 四态对比度达标（正文/主操作/图标砖/角标/标签/状态）', () {
      for (final dark in [false, true]) {
        for (final hc in [false, true]) {
          final t = tokensFor(
            ThemeStyle.ios26,
            dark,
            highContrast: hc,
            iosPalette: IosPalette.mono,
          );
          final s = t.colorScheme;
          final c = t.ios26Chrome;
          expect(_contrast(s.onSurface, s.surface), greaterThanOrEqualTo(7));
          expect(_contrast(s.onPrimary, s.primary), greaterThanOrEqualTo(7));
          for (final hue in Ios26SystemHue.values) {
            expect(
              _contrast(c.settingsSymbol(hue), c.settingsTile),
              greaterThanOrEqualTo(7),
              reason: 'tile symbol dark=$dark hc=$hc $hue',
            );
          }
          expect(
            _contrast(c.badgeForeground, c.badgeBackground),
            greaterThanOrEqualTo(7),
          );
          expect(
            _contrast(c.statusError, s.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(c.statusWarning, s.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(c.statusSuccess, s.surface),
            greaterThanOrEqualTo(7),
          );
          final tag = t.tagColor('rose');
          final tagBg = Color.lerp(s.surface, tag, 0.12)!;
          expect(
            _contrast(tag, tagBg),
            greaterThanOrEqualTo(4.5),
            reason: 'tag dark=$dark hc=$hc',
          );
          expect(
            _contrast(c.accentTextColor(smallText: true), s.surface),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });
  });

  group('组件零 palette 分支（守卫）', () {
    test('UI 组件不引用 IosPalette / iosPalette / Ios26Colors，分支只在 token 组装处', () {
      final root = Directory('lib/src/ui');
      expect(root.existsSync(), isTrue);
      final offenders = <String>[];
      final banned = [
        RegExp(r'\bIosPalette\b'),
        RegExp(r'\biosPalette\b'),
        RegExp(r'\bIos26Colors\b'),
      ];
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        // shell/ 是主题入口组装层（把 ThemeOptions.iosPalette 传给 tokensFor），
        // 其余 UI 目录都是组件，不得出现色板分支。
        if (entity.path.contains('/ui/shell/')) continue;
        final raw = entity.readAsStringSync();
        final code = raw
            .split('\n')
            .map((l) => l.replaceFirst(RegExp(r'//.*$'), ''))
            .join('\n');
        for (final re in banned) {
          if (re.hasMatch(code)) {
            offenders.add('${entity.path}: ${re.pattern}');
          }
        }
      }
      expect(offenders, isEmpty, reason: '组件代码禁止出现 palette 分支/直取系统色');
    });

    test('色板分支集中在 token 组装文件 ios26_palette.dart', () {
      final palette = File('lib/src/theme/ios26_palette.dart');
      expect(palette.existsSync(), isTrue);
      final src = palette.readAsStringSync();
      expect(src.contains('enum IosPalette'), isTrue);
      expect(src.contains('IosPalette.mono'), isTrue);
      final tokens =
          File('lib/src/theme/theme_tokens.dart').readAsStringSync();
      expect(tokens.contains('iosPalette'), isTrue);
    });
  });

  group('组件在 mono 下的实际渲染', () {
    Future<BuildContext> pump(
      WidgetTester tester, {
      required Widget child,
      IosPalette palette = IosPalette.mono,
      bool dark = false,
      bool hc = false,
    }) async {
      late BuildContext captured;
      await tester.pumpWidget(
        KitAppShell(
          settings: AppSettings(
            themeStyle: ThemeStyle.ios26,
            appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
            language: AppLanguage.chinese,
          ),
          themeOptions: ThemeOptions(iosPalette: palette),
          home: Builder(
            builder: (context) {
              captured = context;
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(highContrast: hc),
                child: Scaffold(body: child),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return captured;
    }

    testWidgets('主按钮/强调色随 mono 变黑白，图标砖黑白反转，深色反转', (
      tester,
    ) async {
      final light = await pump(
        tester,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSettingsIcon(
              icon: Icons.wifi,
              contentColor: const Color(0xFF6C6C70),
            ),
            PrimaryButton(text: '主按钮', onPressed: () {}),
          ],
        ),
      );
      expect(KitTheme.of(light).colorScheme.primary, const Color(0xFF000000));
      final lightIcon = tester.widget<Icon>(find.byType(Icon).first);
      expect(lightIcon.color, const Color(0xFFFFFFFF));
      final tile = tester.widget<Container>(
        find
            .ancestor(of: find.byType(Icon).first, matching: find.byType(Container))
            .first,
      );
      expect(
        (tile.decoration! as BoxDecoration).color,
        const Color(0xFF000000),
      );

      final dark = await pump(
        tester,
        dark: true,
        child: AppSettingsIcon(
          icon: Icons.wifi,
          contentColor: const Color(0xFF9E9EA4),
        ),
      );
      expect(KitTheme.of(dark).colorScheme.primary, const Color(0xFFFFFFFF));
      final darkIcon = tester.widget<Icon>(find.byType(Icon).first);
      expect(darkIcon.color, const Color(0xFF000000));
      final darkTile = tester.widget<Container>(
        find
            .ancestor(of: find.byType(Icon).first, matching: find.byType(Container))
            .first,
      );
      expect(
        (darkTile.decoration! as BoxDecoration).color,
        const Color(0xFFFFFFFF),
      );
    });

    testWidgets('提示条 mono：成功灰、错误红；system 仍为彩色', (tester) async {
      await pump(
        tester,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppNotice(message: '已保存', severity: NoticeSeverity.success),
            AppNotice(message: '失败', severity: NoticeSeverity.error),
          ],
        ),
      );
      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      expect(_isNeutral(icons[0].color!), isTrue, reason: 'mono success 灰阶');
      expect(_isReddish(icons[1].color!), isTrue, reason: 'mono error 保留红');

      await pump(
        tester,
        palette: IosPalette.system,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppNotice(message: '已保存', severity: NoticeSeverity.success),
            AppNotice(message: '失败', severity: NoticeSeverity.error),
          ],
        ),
      );
      final sysIcons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      expect(_isNeutral(sysIcons[0].color!), isFalse, reason: 'system success 彩');
    });

    testWidgets('ToggleRow mono 开关：开=黑轨白钮，深色=白轨黑钮', (tester) async {
      await pump(
        tester,
        child: ToggleRow(
          title: '开关',
          isChecked: true,
          onCheckedChange: (_) {},
        ),
      );
      final track = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer).first,
      );
      expect(
        ((track.decoration! as BoxDecoration).color),
        const Color(0xFF000000),
      );

      await pump(
        tester,
        dark: true,
        child: ToggleRow(
          title: '开关',
          isChecked: true,
          onCheckedChange: (_) {},
        ),
      );
      final darkTrack = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer).first,
      );
      expect(
        ((darkTrack.decoration! as BoxDecoration).color),
        const Color(0xFFFFFFFF),
      );
    });

    testWidgets('壁纸 mono 灰阶 / system 微冷色（壁纸色调来自 token）', (
      tester,
    ) async {
      await pump(
        tester,
        child: const LiquidGlassBackdrop(child: SizedBox.expand()),
      );
      final monoGradient = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((d) => d.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>()
          .first;
      for (final c in monoGradient.colors) {
        expect(_isNeutral(c), isTrue);
      }

      await pump(
        tester,
        palette: IosPalette.system,
        child: const LiquidGlassBackdrop(child: SizedBox.expand()),
      );
      final sysGradient = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((d) => d.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<LinearGradient>()
          .first;
      expect(sysGradient.colors.first, const Color(0xFFF3F5FC));
    });
  });
}
