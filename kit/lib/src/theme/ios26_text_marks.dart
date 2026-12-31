import 'dart:ui' show Color;

import 'ios26_palette.dart';

/// 选字 / 标注三态的统一 token（按品牌强调色 + 明暗解析，组件只读字段）。
///
/// 四类视觉全部由强调色派生，克制不花哨（同色系透明度分层，不引入额外色相）：
/// - 系统选区填充 [selectionFill] 与选区把手 [selectionHandle]：对齐 iOS 系统
///   选字（tint 色半透明底 + 实色把手），`TextSelectionThemeData` 直接用这两项；
/// - 待确认选区 [pendingFill]：与系统选区同一档填充，提问框打开期间原文保持
///   「被选中」观感；
/// - 已标注 [annotatedFill] + [annotatedUnderline]：极浅底 + 细下划线，安静可读；
/// - 当前展开 [focusedFill] + [focusedUnderline]：略深底 + 较粗下划线强调。
///
/// `system` / `mono` 色板同一套透明度阶梯，颜色由调用方传入的 `accent` 决定
/// （DayGet 为品牌黑白双色，demo 为系统蓝），不自造第二套灰阶。
class Ios26TextMarks {
  const Ios26TextMarks({
    required this.palette,
    required this.isDark,
    required this.highContrast,
    required this.selectionFill,
    required this.selectionHandle,
    required this.pendingFill,
    required this.annotatedFill,
    required this.annotatedUnderline,
    required this.dimmedUnderline,
    required this.dimmedFill,
    required this.focusedFill,
    required this.focusedFlashFill,
    required this.focusedUnderline,
  });

  final IosPalette palette;
  final bool isDark;
  final bool highContrast;

  /// 系统选区填充（半透明，文字保持可读）。
  final Color selectionFill;

  /// 选区拖动手柄 / 光标（实色）。
  final Color selectionHandle;

  /// 待确认选区底（与系统选区同档）。
  final Color pendingFill;

  /// 已标注高亮底（极浅）。
  final Color annotatedFill;

  /// 已标注细下划线。
  final Color annotatedUnderline;

  /// 其他标注展开时，其余标注的弱化下划线。
  final Color dimmedUnderline;

  /// 其他标注展开时，其余标注的弱化底。
  final Color dimmedFill;

  /// 当前展开/聚焦高亮底（比已标注深一档）。
  final Color focusedFill;

  /// 当前展开/聚焦闪烁峰值底（在 [focusedFill] 上略提一档）。
  final Color focusedFlashFill;

  /// 当前展开/聚焦下划线（强调）。
  final Color focusedUnderline;

  /// 已标注下划线粗细（pt）。
  static const double annotatedUnderlineWidth = 0.9;

  /// 当前展开下划线粗细（pt）。
  static const double focusedUnderlineWidth = 1.6;

  factory Ios26TextMarks.resolve({
    required IosPalette palette,
    required Color accent,
    required bool isDark,
    bool highContrast = false,
  }) {
    final boost = highContrast ? 0.08 : 0.0;
    double a(double base) => (base + boost).clamp(0.0, 1.0).toDouble();
    return Ios26TextMarks(
      palette: palette,
      isDark: isDark,
      highContrast: highContrast,
      selectionFill: accent.withValues(alpha: a(isDark ? 0.28 : 0.20)),
      selectionHandle: accent,
      pendingFill: accent.withValues(alpha: a(isDark ? 0.28 : 0.20)),
      annotatedFill: accent.withValues(alpha: a(isDark ? 0.10 : 0.06)),
      annotatedUnderline: accent.withValues(alpha: isDark ? 0.55 : 0.50),
      dimmedUnderline: accent.withValues(alpha: 0.25),
      dimmedFill: accent.withValues(alpha: a(isDark ? 0.05 : 0.03)),
      focusedFill: accent.withValues(alpha: a(isDark ? 0.22 : 0.14)),
      focusedFlashFill: accent.withValues(alpha: a(isDark ? 0.34 : 0.24)),
      focusedUnderline: accent.withValues(alpha: 0.95),
    );
  }
}
