import 'package:demo/theme/ios26_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show ThemeStyle;

void main() {
  group('iOS26 tokens', () {
    test('明暗两套是独立的 colorScheme', () {
      final light = ios26Tokens(false);
      final dark = ios26Tokens(true);

      expect(light.isDark, isFalse);
      expect(dark.isDark, isTrue);
      expect(light.colorScheme.brightness, isNot(dark.colorScheme.brightness));
      // 系统蓝：浅 #007AFF，深 #0A84FF —— 两套不能相同。
      expect(light.colorScheme.primary, isNot(dark.colorScheme.primary));
      // 分组灰底：浅 #F2F2F7，深 #000000。
      expect(light.extras.background, isNot(dark.extras.background));
    });

    test('风格位挂在 macOS，沿用底座毛玻璃色调分发', () {
      expect(ios26Tokens(false).themeStyle, ThemeStyle.macOS);
      expect(ios26Tokens(true).themeStyle, ThemeStyle.macOS);
    });

    test('圆角桶走 iOS 连续圆角，标签色板齐全', () {
      final t = ios26Tokens(false);
      expect(t.shapes.extraSmall, ios26Shapes.extraSmall);
      expect(t.tagColor('neutral'), ios26LightTagColors['neutral']);
      // 未知标签回落到 neutral，不能抛异常。
      expect(t.tagColor('unknown'), ios26LightTagColors['neutral']);
    });

    test('扩展色明暗各自取值', () {
      expect(ios26Tokens(false).extendedColors.success,
          isNot(ios26Tokens(true).extendedColors.success));
    });
  });
}
