import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import 'liquid_glass.dart';

/// 弹窗外壳 —— 非 iOS 26 用 `tokens.shapes.extraLarge` 圆角、surface 底、0 阴影；
/// iOS 26 用 `extraLarge`（32）连续圆角的 Liquid Glass 外壳（blur 40、 tint 高不透明），
/// 宽度对齐原生 alert 约 270~284pt，限制最大高度并支持键盘弹起时滚动避让。
///
/// M3 的对话框用色阶分层，不叠阴影；Swiss / E-Ink 更是明确禁阴影。
Widget kitDialogShell(BuildContext context, Widget child) {
  final tokens = KitTheme.of(context);
  if (tokens.themeStyle == ThemeStyle.ios26) {
    // 不套 Dialog 自带的 Material 壳；但必须像 Dialog 一样自带 Align 居中，
    // 否则 showDialog 路由给的是全屏紧凑约束，外壳会被拉满全屏高度。
    final media = MediaQuery.of(context);
    // 苹果 iOS 原生 alert 宽约 270~284pt，不是 328pt 宽卡片。
    final cardWidth = media.size.width - 80 > 284
        ? 284.0
        : media.size.width - 80;
    final maxHeight = (media.size.height - media.viewInsets.bottom - 96).clamp(
      160.0,
      800.0,
    );
    return Align(
      alignment: Alignment.center,
      child: AnimatedPadding(
        duration: ios26MotionDuration(
          context,
          Ios26Motion.standard,
          fallback: const Duration(milliseconds: 200),
        ),
        curve: motionCurve(context, Curves.easeOutCubic),
        padding: EdgeInsets.fromLTRB(32, 32, 32, 32 + media.viewInsets.bottom),
        child: SizedBox(
          width: cardWidth,
          child: Material(
            type: MaterialType.transparency,
            child: LiquidGlass(
              borderRadius: tokens.shapes.extraLarge,
              blurSigma: 40,
              // HIG Dark Mode：弹窗/表单使用「提升色」（比基础背景更亮）以表达层级；
              // 增强对比度换更高区分度的表面并收敛透明度。
              tint: Ios26Colors.elevatedSurface(
                isDark: tokens.isDark,
                highContrast: ios26HighContrastOf(context),
              ),
              tintOpacity: ios26HighContrastOf(context)
                  ? 0.96
                  : (tokens.isDark ? 0.84 : 0.86),
              shadow: true,
              // 小屏或键盘弹起时允许整体滚动，避免内容溢出或按钮被键盘盖住。
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: SingleChildScrollView(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
  return Dialog(
    backgroundColor: tokens.colorScheme.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: tokens.shapes.extraLarge),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Padding(
        padding: themedInsets(context, const EdgeInsets.all(24)),
        child: child,
      ),
    ),
  );
}
