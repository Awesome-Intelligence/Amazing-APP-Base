// 图标轴：按主题风格在 Material Icons 的变体里挑一个。
//
// Material Icons 同一套图标有四种字形：默认（filled）/ outlined（细线）/
// rounded（圆润）/ sharp（硬朗）。底座按风格挑：
//
// | 风格    | 变体      | 观感                     |
// |---------|-----------|--------------------------|
// | Swiss   | sharp     | 直角硬朗，配全直角版式   |
// | E-Ink   | outlined  | 细线，配纸面印刷感       |
// | iOS 26  | SF Symbols| 打包的官方 SF Symbols 矢量字形（KitSfSymbols 字体） |
// | 自定义  | 原样      | 不干预                   |
//
// iOS 26 以外的风格只覆盖底座自己用到的图标（见上面两张变体表）；iOS 26 查
// `kSfSymbolIcons`（含常见变体）。表里没有的图标原样返回，app 想让自己的图标
// 跟着主题变，用 `themedIcon(context, Icons.xxx)` 包一下，并把对应映射加进表里
// （加错名字编译期就会报出来）。

import 'package:flutter/widgets.dart' show BuildContext;
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../settings/theme_enums.dart' show ThemeStyle;
import 'kit_theme.dart';
import 'sf_symbol_icons.dart';

final Map<IconData, IconData> _sharp = <IconData, IconData>{
  Icons.add: Icons.add_sharp,
  Icons.arrow_back: Icons.arrow_back_sharp,
  Icons.arrow_drop_down: Icons.arrow_drop_down_sharp,
  Icons.check: Icons.check_sharp,
  Icons.check_circle: Icons.check_circle_sharp,
  Icons.chevron_left: Icons.chevron_left_sharp,
  Icons.chevron_right: Icons.chevron_right_sharp,
  Icons.clear: Icons.clear_sharp,
  Icons.close: Icons.close_sharp,
  Icons.delete: Icons.delete_sharp,
  Icons.error: Icons.error_sharp,
  Icons.expand_less: Icons.expand_less_sharp,
  Icons.expand_more: Icons.expand_more_sharp,
  Icons.info: Icons.info_sharp,
  Icons.keyboard_arrow_up: Icons.keyboard_arrow_up_sharp,
  Icons.more_vert: Icons.more_vert_sharp,
  Icons.search: Icons.search_sharp,
  Icons.search_off: Icons.search_off_sharp,
  Icons.swap_vert: Icons.swap_vert_sharp,
};

final Map<IconData, IconData> _outlined = <IconData, IconData>{
  Icons.add: Icons.add_outlined,
  Icons.arrow_back: Icons.arrow_back_outlined,
  Icons.arrow_drop_down: Icons.arrow_drop_down_outlined,
  Icons.check: Icons.check_outlined,
  Icons.check_circle: Icons.check_circle_outlined,
  Icons.chevron_left: Icons.chevron_left_outlined,
  Icons.chevron_right: Icons.chevron_right_outlined,
  Icons.clear: Icons.clear_outlined,
  Icons.close: Icons.close_outlined,
  Icons.delete: Icons.delete_outlined,
  Icons.error: Icons.error_outlined,
  Icons.expand_less: Icons.expand_less_outlined,
  Icons.expand_more: Icons.expand_more_outlined,
  Icons.info: Icons.info_outlined,
  Icons.keyboard_arrow_up: Icons.keyboard_arrow_up_outlined,
  Icons.more_vert: Icons.more_vert_outlined,
  Icons.search: Icons.search_outlined,
  Icons.search_off: Icons.search_off_outlined,
  Icons.swap_vert: Icons.swap_vert_outlined,
};

/// 按当前主题风格取图标变体；表里没有的图标原样返回。
///
/// 只改**字形**，不改颜色和尺寸 —— 颜色照旧由调用方按 tokens 传。
IconData themedIcon(BuildContext context, IconData base) {
  if (KitTheme.of(context).themeStyle == ThemeStyle.ios26) {
    if (!KitTheme.optionsOf(context).sfSymbols) return base;
    return kSfSymbolIcons[base] ?? base;
  }
  final table = switch (KitTheme.of(context).themeStyle) {
    ThemeStyle.swiss => _sharp,
    ThemeStyle.eInk => _outlined,
    ThemeStyle.ios26 || null => null, // ios26 上面已提前返回
  };
  return table?[base] ?? base;
}
