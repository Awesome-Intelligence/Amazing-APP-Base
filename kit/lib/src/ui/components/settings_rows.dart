import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// iOS 设置图标的彩色圆角方块底衬色板（Apple 官方系统色）。
const List<Color> _iosSettingsBadgeColors = [
  Ios26Colors.blueLight,
  Ios26Colors.greenLight,
  Ios26Colors.orangeLight,
  Ios26Colors.indigoLight,
  Ios26Colors.pinkLight,
  Ios26Colors.tealLight,
  Ios26Colors.purpleLight,
  Ios26Colors.redLight,
];

/// 常用设置图标的固定底衬色（贴近 iOS 设置 App 的配色直觉），未列出的按 codePoint 取色板。
final Map<int, Color> _iosSemanticIconColors = {
  Icons.palette_outlined.codePoint: Ios26Colors.purpleLight,
  Icons.palette.codePoint: Ios26Colors.purpleLight,
  Icons.dark_mode_outlined.codePoint: Ios26Colors.indigoLight,
  Icons.dark_mode.codePoint: Ios26Colors.indigoLight,
  Icons.brightness_6_outlined.codePoint: Ios26Colors.blueLight,
  Icons.animation_outlined.codePoint: Ios26Colors.orangeLight,
  Icons.language_outlined.codePoint: Ios26Colors.blueLight,
  Icons.language.codePoint: Ios26Colors.blueLight,
  Icons.notifications_none.codePoint: Ios26Colors.redLight,
  Icons.notifications.codePoint: Ios26Colors.redLight,
  Icons.person_outline.codePoint: Ios26Colors.blueLight,
  Icons.person.codePoint: Ios26Colors.blueLight,
  Icons.lock_outline.codePoint: Ios26Colors.grayLight,
  Icons.lock.codePoint: Ios26Colors.grayLight,
  Icons.star_outline.codePoint: Ios26Colors.orangeLight,
  Icons.star.codePoint: Ios26Colors.orangeLight,
  Icons.delete_outline.codePoint: Ios26Colors.redLight,
  Icons.delete.codePoint: Ios26Colors.redLight,
  Icons.info_outline.codePoint: Ios26Colors.grayLight,
  Icons.info.codePoint: Ios26Colors.blueLight,
  Icons.settings_outlined.codePoint: Ios26Colors.grayLight,
  Icons.settings.codePoint: Ios26Colors.grayLight,
};

/// 设置行图标：其余主题为裸 24 图标；iOS 26 为 29×29 彩色圆角方块 + 白色 SF 图标。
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
      final badgeColor = useExplicit
          ? explicit
          : (_iosSemanticIconColors[icon.codePoint] ??
                _iosSettingsBadgeColors[icon.codePoint.abs() %
                    _iosSettingsBadgeColors.length]);
      return Container(
        width: 29,
        height: 29,
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(29 * 0.225),
        ),
        alignment: Alignment.center,
        child: Icon(themedIcon(context, icon), size: 17, color: Colors.white),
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
                        fontWeight: ios26 ? FontWeight.w400 : null,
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
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onClick,
          borderRadius: tokens.shapes.small,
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
                    semanticLabel: label,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: tokens.textTheme.labelMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tokens.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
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
