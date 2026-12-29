import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_tokens.dart';

/// 卡片容器 —— M3 Card 的等价物（无点击 / 有点击两用）。
///
/// 规格：圆角走主题的 medium 桶、内边距 16、surfaceContainer 背景、0 elevation
/// （M3 用色阶分层不用阴影；Swiss / E-Ink 更是明确禁阴影）。
///
/// 「无点击 / 有点击」两种形态用可空 [onTap] 合并。
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.border,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// 自定义描边；不传时默认无描边。
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final side = border ?? BorderSide.none;

    final content = Padding(
      padding: themedInsets(context, padding),
      child: child,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: tokens.shapes.medium,
      side: side,
    );

    return Material(
      color: _containerColor(context, tokens),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              borderRadius: tokens.shapes.medium,
              // iOS 26 关闭水波纹，改系统按压高亮（HIG 可点内容需有反馈）。
              highlightColor: tokens.themeStyle == ThemeStyle.ios26
                  ? tokens.colorScheme.onSurface.withValues(
                      alpha: tokens.isDark ? 0.14 : 0.08,
                    )
                  : null,
              splashColor: tokens.themeStyle == ThemeStyle.ios26
                  ? Colors.transparent
                  : null,
              child: content,
            ),
    );
  }
}

/// 小卡片 —— 内边距 12，用于密集列表。
class SmallCard extends StatelessWidget {
  const SmallCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) =>
      // padding 交给 AppCard 换算 —— 在这里先换一遍会被叠乘两次。
      AppCard(onTap: onTap, padding: padding, child: child);
}

/// 卡片标题：图标 + 文本。详情页各卡片顶部统一用它。
class CardTitle extends StatelessWidget {
  const CardTitle({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;

  /// 尾部操作（按钮/徽标），可空。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // 尾部内容最多占一半宽度：Dynamic Type 放大时长金额等文字自动换行，
        // 不会把标题挤没，也不会让整行向右溢出。
        final maxTrailing = constraints.maxWidth * 0.5;
        return Row(
          children: [
            Icon(
              themedIcon(context, icon),
              // iOS 26 内容层减色：卡片标题图标走中性墨色，强调蓝只留给主操作。
              size: 20,
              color: tokens.themeStyle == ThemeStyle.ios26
                  ? tokens.colorScheme.onSurfaceVariant
                  : tokens.colorScheme.primary,
            ),
            SizedBox(width: themedSpace(context, 8)),
            Expanded(child: Text(title, style: tokens.textTheme.titleMedium)),
            if (trailing != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxTrailing),
                child: trailing,
              ),
          ],
        );
      },
    );
  }
}

/// Swiss 的卡片是「白底 + 黑边」而不是灰块 —— 只用黑白原色。
Color _containerColor(BuildContext context, ThemeTokens tokens) {
  if (tokens.themeStyle == ThemeStyle.ios26) {
    // iOS 26 内容层用普通材质：分组列表白卡（深色系为 #1C1C1E），不套玻璃。
    return tokens.ios26Surfaces.cardBackground;
  }
  return tokens.themeStyle == ThemeStyle.swiss
      ? tokens.extras.background
      : tokens.colorScheme.surfaceContainer;
}
