import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';
import 'paper_texture.dart';

/// 路由页的不透明底衬 —— 与 `KitAppShell` / `Ios26AppShell` 的外壳底同一套质感。
///
/// 为什么需要它：iOS 26 外壳把壁纸铺在 Navigator **外侧**，页面 Scaffold 统一透明
/// 才能透出壁纸。可路由本身若没有底，转场时新页的透明缝隙会直接露出底下的旧页
/// （跨淡入淡出、Cupertino 滑动弹簧尾段尤其明显），旧页的玻璃/浮层也会从新页后面
/// 透出来，看起来像「新页出来了旧元素还在」。
///
/// 路由转场把每一页包一层这个底衬：底色/壁纸与外壳完全一致，静止时视觉无变化；
/// 转场时新页从一开始就不透明，旧页被盖住后不会透出，玻璃层也只折射自己的壁纸。
class KitPageBackdrop extends StatelessWidget {
  const KitPageBackdrop({super.key, required this.child});

  /// 路由页内容（通常是透明 Scaffold）。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return switch (tokens.themeStyle) {
      ThemeStyle.ios26 => LiquidGlassBackdrop(child: child),
      ThemeStyle.eInk => ColoredBox(
        color: tokens.extras.background,
        child: PaperTexture(child: child),
      ),
      _ => ColoredBox(color: tokens.extras.background, child: child),
    };
  }
}
