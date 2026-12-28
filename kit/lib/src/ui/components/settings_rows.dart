import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// iOS 设置图标的彩色圆角方块底衬色相（Apple 官方系统色，四态解析）。
///
/// 浅色默认下对白卡不足 3:1 的色相由 [Ios26Colors.adaptive] 自动换成同色系
/// Accessible 加深色，满足 HIG「非文本图标 ≥3:1」；深色用系统深色变体，
/// 增强对比度进一步切换 Apple Accessible 色。
const List<Ios26SystemHue> _iosSettingsBadgeHues = [
  Ios26SystemHue.blue,
  Ios26SystemHue.green,
  Ios26SystemHue.orange,
  Ios26SystemHue.indigo,
  Ios26SystemHue.pink,
  Ios26SystemHue.cyan,
  Ios26SystemHue.purple,
  Ios26SystemHue.red,
];

/// 常用设置图标的固定色相（贴近 iOS 设置 App 的配色直觉），未列出的按 codePoint 取色板。
final Map<int, Ios26SystemHue> _iosSemanticIconHues = {
  Icons.palette_outlined.codePoint: Ios26SystemHue.purple,
  Icons.palette.codePoint: Ios26SystemHue.purple,
  Icons.dark_mode_outlined.codePoint: Ios26SystemHue.indigo,
  Icons.dark_mode.codePoint: Ios26SystemHue.indigo,
  Icons.brightness_6_outlined.codePoint: Ios26SystemHue.blue,
  Icons.animation_outlined.codePoint: Ios26SystemHue.orange,
  Icons.language_outlined.codePoint: Ios26SystemHue.blue,
  Icons.language.codePoint: Ios26SystemHue.blue,
  Icons.notifications_none.codePoint: Ios26SystemHue.red,
  Icons.notifications.codePoint: Ios26SystemHue.red,
  Icons.person_outline.codePoint: Ios26SystemHue.blue,
  Icons.person.codePoint: Ios26SystemHue.blue,
  Icons.lock_outline.codePoint: Ios26SystemHue.gray2,
  Icons.lock.codePoint: Ios26SystemHue.gray2,
  Icons.star_outline.codePoint: Ios26SystemHue.orange,
  Icons.star.codePoint: Ios26SystemHue.orange,
  Icons.delete_outline.codePoint: Ios26SystemHue.red,
  Icons.delete.codePoint: Ios26SystemHue.red,
  Icons.info_outline.codePoint: Ios26SystemHue.gray2,
  Icons.info.codePoint: Ios26SystemHue.blue,
  Icons.settings_outlined.codePoint: Ios26SystemHue.gray2,
  Icons.settings.codePoint: Ios26SystemHue.gray2,
};

/// 符号与彩色底的对比色：优先 iOS 原生白符号，白符号对比不足 3:1（亮橙/亮绿等）时换黑，
/// 满足 HIG「非文字图标 ≥3:1」且保留设置 App 的观感。
Color _bestIconContrast(Color background) {
  final luminance = background.computeLuminance();
  final whiteContrast = 1.05 / (luminance + 0.05);
  return whiteContrast >= 3.0 ? Colors.white : Colors.black;
}

/// 设置行图标：其余主题为裸 24 图标；iOS 26 为 29×29 彩色圆角方块 + 高对比 SF 图标。
class AppSettingsIcon extends StatelessWidget {
  const AppSettingsIcon({
    super.key,
    required this.icon,
    required this.contentColor,
  });

  final IconData icon;
  final Color contentColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      final explicit = contentColor;
      final useExplicit = explicit != tokens.colorScheme.onSurfaceVariant;
      final hue = _iosSemanticIconHues[icon.codePoint] ??
          _iosSettingsBadgeHues[icon.codePoint.abs() %
              _iosSettingsBadgeHues.length];
      final badgeColor = useExplicit
          ? explicit
          : Ios26Colors.adaptive(
              hue,
              isDark: tokens.isDark,
              highContrast: ios26HighContrastOf(context),
            );
      return Container(
        width: 29,
        height: 29,
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(29 * 0.225),
        ),
        alignment: Alignment.center,
        // 29pt 徽章是固定尺寸色块，符号不跟随 Dynamic Type 放大（避免撑爆方块）。
        child: Icon(
          themedIcon(context, icon),
          size: 17,
          color: _bestIconContrast(badgeColor),
          applyTextScaling: false,
        ),
      );
    }
    return Icon(themedIcon(context, icon), size: 24, color: contentColor);
  }
}

/// M3 列表行：最小高 56（≥48 触控目标），标题 bodyLarge + 副文本 bodyMedium。
///
/// 左侧 24 图标 + 16 间距，右侧可选箭头。
///
/// [contentPadding] 让同一个组件既能放进「无内边距」的分组卡片（设置页），
/// 也能放进自带 16 内边距的卡片（我的页）—— 不然涟漪铺不到卡片边。
class AppSettingsRow extends StatelessWidget {
  const AppSettingsRow({
    super.key,
    required this.title,
    required this.icon,
    required this.onClick,
    this.subtitle,
    this.titleColor,
    this.iconContentColor,
    this.showChevron = true,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 12,
    ),
  });

  final String title;
  final IconData icon;
  final VoidCallback onClick;
  final String? subtitle;
  final Color? titleColor;
  final Color? iconContentColor;
  final bool showChevron;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    return InkWell(
      onTap: onClick,
      // iOS 26 关闭 M3 水波纹，改用系统按压高亮反馈。
      highlightColor: ios26
          ? tokens.colorScheme.onSurface.withValues(
              alpha: tokens.isDark ? 0.14 : 0.08,
            )
          : null,
      splashColor: ios26 ? Colors.transparent : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: ios26 ? (subtitle == null ? 46 : 58) : 56,
        ),
        child: Padding(
          padding: themedInsets(
            context,
            ios26
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 9)
                : contentPadding,
          ),
          child: Row(
            children: [
              AppSettingsIcon(
                icon: icon,
                contentColor:
                    iconContentColor ?? tokens.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: themedSpace(context, ios26 ? 12 : 16)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: tokens.textTheme.bodyLarge?.copyWith(
                        fontWeight: ios26
                            ? accessibleFontWeight(context, FontWeight.w400)
                            : null,
                        color: titleColor ?? tokens.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style:
                            (ios26
                                    ? tokens.textTheme.bodySmall
                                    : tokens.textTheme.bodyMedium)
                                ?.copyWith(
                                  color: tokens.colorScheme.onSurfaceVariant,
                                ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (showChevron) ...[
                SizedBox(width: themedSpace(context, ios26 ? 10 : 16)),
                Icon(
                  themedIcon(context, Icons.chevron_right),
                  size: ios26 ? 16 : 24,
                  color: ios26
                      ? (tokens.isDark
                            ? Ios26Colors.gray2Dark
                            : Ios26Colors.gray2Light)
                      : tokens.colorScheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 图标 + 文案的入口块（「我的」页的功能入口）：24 主色图标 + labelSmall 文案，整块可点。
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onClick,
  });

  final IconData icon;
  final String label;
  final VoidCallback onClick;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    if (tokens.themeStyle == ThemeStyle.ios26) {
      // 内容卡片内的功能入口不套玻璃（HIG：玻璃只用于导航/控件浮层，避免 glass-on-glass）。
      final fg = themedAccentTextColor(context, smallText: false);
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onClick,
            borderRadius: tokens.shapes.small,
            highlightColor: tokens.colorScheme.onSurface.withValues(
              alpha: tokens.isDark ? 0.14 : 0.08,
            ),
            splashColor: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: tokens.colorScheme.primary.withValues(
                          alpha: tokens.isDark ? 0.22 : 0.12,
                        ),
                        borderRadius: tokens.shapes.small,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        themedIcon(context, icon),
                        size: 22,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: tokens.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: accessibleFontWeight(
                          context,
                          FontWeight.w500,
                        ),
                        color: tokens.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onClick,
      borderRadius: tokens.shapes.small,
      child: Padding(
        padding: themedInsets(context, const EdgeInsets.symmetric(vertical: 8)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              themedIcon(context, icon),
              size: 24,
              color: tokens.colorScheme.primary,
              semanticLabel: label,
            ),
            SizedBox(height: themedSpace(context, 4)),
            Text(
              label,
              style: tokens.textTheme.labelMedium?.copyWith(
                color: tokens.colorScheme.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
