import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_tokens.dart';

/// 毛玻璃背景（macOS vibrancy）。
///
/// tokens 表达不了「模糊」这件事（ADR-0003 写明的代价），所以这是一个**可选组件**：
/// 它是独立于主题枚举的可选组件：app 需要毛玻璃背景时把它垫在页面最底层，再让页面底色透明。
///
/// ```dart
/// Stack(children: [
///   VibrancyBackdrop(child: const SizedBox.shrink()),  // 或直接当背景层
///   Scaffold(backgroundColor: Colors.transparent, body: ...),
/// ])
/// ```
///
/// 背后那层「桌面」不传 [wallpaper] 时，用主题色拼几团柔光 —— 真机上要更像
/// 桌面壁纸，直接把图片传给 [wallpaper]。
class VibrancyBackdrop extends StatelessWidget {
  const VibrancyBackdrop({
    super.key,
    required this.child,
    this.blurSigma = 28,
    this.tintOpacity = 0.5,
    this.wallpaper,
  });

  /// 盖在模糊层上面的内容（一般是整页内容）。
  final Widget child;

  /// 模糊强度（sigma）。越大越糊，28 左右接近桌面系统侧栏的质感。
  final double blurSigma;

  /// 主题底色盖在模糊层上的不透明度 —— 越小越透，越大越接近普通底色。
  final double tintOpacity;

  /// 背后那层内容；不传用主题色拼的柔光。
  final Widget? wallpaper;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    // 降低透明度 / 高对比开启时不挂 BackdropFilter，回退到高不透明实色底。
    if (reduceTransparencyOf(context)) {
      return Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: tokens.extras.background.withValues(alpha: 0.96),
            ),
          ),
          child,
        ],
      );
    }
    return Stack(
      children: [
        Positioned.fill(child: wallpaper ?? _Wallpaper(tokens: tokens)),
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: ColoredBox(
              color: tokens.extras.background.withValues(alpha: tintOpacity),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 背后那层「桌面」：主题色渐变 + 两团柔光，交给 [VibrancyBackdrop] 模糊掉。
class _Wallpaper extends StatelessWidget {
  const _Wallpaper({required this.tokens});

  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    final scheme = tokens.colorScheme;
    // iOS 26/27 底层保持干净的系统分组灰底 + 中性柔光，不让彩色容器色污染玻璃折射。
    final isIos26 = tokens.themeStyle == ThemeStyle.ios26;
    final colors = isIos26
        ? [
            tokens.extras.background,
            scheme.surfaceContainerLow,
            tokens.extras.background,
          ]
        : [
            scheme.primaryContainer,
            scheme.secondaryContainer,
            scheme.tertiaryContainer,
          ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            left: -60,
            child: _Blob(
              color: (isIos26 ? scheme.onSurface : scheme.primary).withValues(
                alpha: isIos26 ? 0.06 : 0.35,
              ),
              size: 280,
            ),
          ),
          Positioned(
            bottom: -100,
            right: -40,
            child: _Blob(
              color: (isIos26 ? scheme.onSurface : scheme.tertiary).withValues(
                alpha: isIos26 ? 0.05 : 0.3,
              ),
              size: 320,
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
