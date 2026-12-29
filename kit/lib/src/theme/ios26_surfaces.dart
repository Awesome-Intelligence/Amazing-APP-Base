import 'package:material_ui/material_ui.dart' show Color;

import 'ios26_colors.dart';
import 'ios26_palette.dart';

/// iOS 26 表面层级 token —— 页面分组底色 / 分组卡 / 嵌套层 / 发丝分隔线 /
/// 输入填充 / 荧光高亮 / 浮层玻璃的统一出口。
///
/// 为什么单独成一层：HIG「Color → iOS/iPadOS」规定动态背景色按层级语义使用
/// （`systemGroupedBackground` 整页、`secondarySystemGroupedBackground` 分组卡、
/// `tertiarySystemGroupedBackground` 组内再分组），「Materials」规定 Liquid Glass
/// 只属于浮在内容之上的功能层。下游只读这里的语义槽，禁止自己调灰底
/// （`scripts/checks/layer_guard.py` 规则 8 会拦原始色值）：
///
/// - 整页：`pageBackground`（demo / 页面外壳铺底）
/// - 分组卡：`cardBackground`（`GroupedSection` / `AppCard`）
/// - 组内嵌套（不套卡，用缩进/引用线）：`nestedBackground` + `separator`
/// - 分隔线：`separator`（发丝线，宽度见 `HairlineSeparator`）/ `opaqueSeparator`
/// - 输入填充：`fill`（三级填充，字段/胶囊底）
/// - 荧光高亮：`highlight` / `highlightPending`（半透明，文字保持可读）
/// - 浮层玻璃：`glassBarTint` / `glassBarSolid`（降低透明度回退）/ `glassBarBorder`
///
/// 与 [Ios26Chrome] 一样按 `IosPalette` + 明暗 + 增强对比度解析好，组件只读字段、
/// 不判断色板。
class Ios26Surfaces {
  const Ios26Surfaces({
    required this.palette,
    required this.isDark,
    required this.highContrast,
    required this.pageBackground,
    required this.cardBackground,
    required this.nestedBackground,
    required this.separator,
    required this.opaqueSeparator,
    required this.fill,
    required this.highlight,
    required this.highlightPending,
    required this.glassBarTint,
    required this.glassBarSolid,
    required this.glassBarBorder,
  });

  final IosPalette palette;
  final bool isDark;
  final bool highContrast;

  /// 整页分组背景（`systemGroupedBackground`）。
  final Color pageBackground;

  /// 分组卡背景（`secondarySystemGroupedBackground`）。
  final Color cardBackground;

  /// 组内再分组背景（`tertiarySystemGroupedBackground`）；嵌套默认不用卡，
  /// 用分隔线 + 缩进/引用线，这个槽留给确实需要一层更浅底色的子区域。
  final Color nestedBackground;

  /// 发丝分隔线（`separator`）。
  final Color separator;

  /// 不透明分隔线（`opaqueSeparator`，增强对比度时替代 `separator`）。
  final Color opaqueSeparator;

  /// 三级填充（输入框 / 搜索框 / 中性胶囊底）。
  final Color fill;

  /// 荧光笔高亮底（已含透明度，圆角由 `AnnotatableRichText` 绘制）。
  final Color highlight;

  /// 待确认选区高亮底（比 `highlight` 更实一档，仍保持文字可读）。
  final Color highlightPending;

  /// 浮层玻璃中性染色（`LiquidGlass` 的 tint）。
  final Color glassBarTint;

  /// 降低透明度 / 关闭玻璃时的实色回退底。
  final Color glassBarSolid;

  /// 浮层玻璃边缘发丝描边。
  final Color glassBarBorder;

  /// 按色板 + 明暗 + 增强对比度解析整套表面层级。
  ///
  /// system 色板荧光高亮取系统黄（浅 `#FFE066` 45%、深 `#FFD60A` 30%）；
  /// mono 色板对应改成中性灰半透明（保持「一套几何两套色板」约定）。
  factory Ios26Surfaces.resolve({
    required IosPalette palette,
    required bool isDark,
    bool highContrast = false,
  }) {
    final mono = palette == IosPalette.mono;
    final separator = highContrast
        ? (isDark
              ? Ios26Colors.opaqueSeparatorDark
              : Ios26Colors.opaqueSeparatorLight)
        : (isDark ? Ios26Colors.separatorDark : Ios26Colors.separatorLight);
    final fill = highContrast
        ? (isDark ? const Color(0x52EBEBF5) : const Color(0x2E767680))
        : (isDark ? Ios26Colors.fillDark : Ios26Colors.fillLight);
    final highlight = mono
        ? (isDark ? const Color(0x33FFFFFF) : const Color(0x29000000))
        : (isDark ? const Color(0x4DFFD60A) : const Color(0x73FFE066));
    final pending = mono
        ? (isDark ? const Color(0x59FFFFFF) : const Color(0x4A000000))
        : (isDark ? const Color(0x66FFD60A) : const Color(0x99FFE066));
    final card = isDark
        ? Ios26Colors.secondaryGroupedBackgroundDark
        : Ios26Colors.secondaryGroupedBackgroundLight;
    return Ios26Surfaces(
      palette: palette,
      isDark: isDark,
      highContrast: highContrast,
      pageBackground: isDark
          ? Ios26Colors.groupedBackgroundDark
          : Ios26Colors.groupedBackgroundLight,
      cardBackground: card,
      nestedBackground: isDark
          ? Ios26Colors.tertiaryGroupedBackgroundDark
          : Ios26Colors.tertiaryGroupedBackgroundLight,
      separator: separator,
      opaqueSeparator: isDark
          ? Ios26Colors.opaqueSeparatorDark
          : Ios26Colors.opaqueSeparatorLight,
      fill: fill,
      highlight: highlight,
      highlightPending: pending,
      glassBarTint: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
      glassBarSolid: card,
      glassBarBorder: separator,
    );
  }
}
