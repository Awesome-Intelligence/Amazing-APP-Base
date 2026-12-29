import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 设置图标砖（新版 iOS 系统设置）：近黑深色砖 + 彩色 SF 符号。
///
/// 第一版是彩色砖 + 白符号（老版），第二批改成中性灰砖 + 白符号又减色过头；
/// 用户参考图（新版系统设置）是**近黑砖 + 语义彩色符号**（橙色飞行模式、
/// 蓝色 Wi‑Fi、绿色电池、灰色通用齿轮）。砖统一走 [Ios26Colors.settingsTileColor]，
/// 符号按图标语义给系统色（克制：蓝/绿/橙/灰为主，其余中性灰）；
/// 调用方显式传 [AppSettingsIcon.contentColor] 时仍按该色做语义强调（如破坏性红）。

/// 图标 → 语义色相。只给有明确语义关联的常见图标上色，未收录的走中性灰，
/// 避免整屏彩虹；新增图标按语义往对应分支加即可。
Ios26SystemHue? settingsIconHue(IconData icon) {
  // 橙：飞行模式 / 提醒 / 警示。
  if (icon == Icons.airplanemode_active ||
      icon == Icons.flight ||
      icon == Icons.flight_takeoff ||
      icon == Icons.alarm ||
      icon == Icons.alarm_outlined ||
      icon == Icons.alarm_add ||
      icon == Icons.notifications_active ||
      icon == Icons.warning_amber_outlined ||
      icon == Icons.warning_outlined) {
    return Ios26SystemHue.orange;
  }
  // 绿：蜂窝 / 热点 / 电池 / 成功。
  if (icon == Icons.cell_tower ||
      icon == Icons.network_cell ||
      icon == Icons.signal_cellular_alt ||
      icon == Icons.wifi_tethering ||
      icon == Icons.battery_full ||
      icon == Icons.battery_std ||
      icon == Icons.battery_charging_full ||
      icon == Icons.check_circle_outline ||
      icon == Icons.check_circle) {
    return Ios26SystemHue.green;
  }
  // 黄：评分 / 灯泡 / 符号。
  if (icon == Icons.star ||
      icon == Icons.star_outline ||
      icon == Icons.star_border ||
      icon == Icons.lightbulb_outline ||
      icon == Icons.light_mode_outlined ||
      icon == Icons.emoji_symbols ||
      icon == Icons.sunny) {
    return Ios26SystemHue.yellow;
  }
  // 紫：AI / 主题风格类。
  if (icon == Icons.auto_awesome ||
      icon == Icons.auto_awesome_outlined ||
      icon == Icons.brush ||
      icon == Icons.brush_outlined) {
    return Ios26SystemHue.purple;
  }
  // 靛：深浅模式 / 壁纸。
  if (icon == Icons.dark_mode ||
      icon == Icons.dark_mode_outlined ||
      icon == Icons.brightness_6 ||
      icon == Icons.brightness_6_outlined ||
      icon == Icons.wallpaper ||
      icon == Icons.wallpaper_outlined) {
    return Ios26SystemHue.indigo;
  }
  // 红：收藏 / 删除 / 错误。
  if (icon == Icons.favorite ||
      icon == Icons.favorite_border ||
      icon == Icons.delete ||
      icon == Icons.delete_outline ||
      icon == Icons.error ||
      icon == Icons.error_outline) {
    return Ios26SystemHue.red;
  }
  // 蓝：网络 / 语言 / 辅助功能 / 分享 / 数据 / 通用入口。
  if (icon == Icons.wifi ||
      icon == Icons.wifi_outlined ||
      icon == Icons.bluetooth ||
      icon == Icons.bluetooth_outlined ||
      icon == Icons.vpn_key ||
      icon == Icons.vpn_key_outlined ||
      icon == Icons.lock ||
      icon == Icons.lock_outline ||
      icon == Icons.accessibility ||
      icon == Icons.accessibility_new ||
      icon == Icons.language ||
      icon == Icons.language_outlined ||
      icon == Icons.ios_share ||
      icon == Icons.ios_share_outlined ||
      icon == Icons.share ||
      icon == Icons.share_outlined ||
      icon == Icons.file_open ||
      icon == Icons.file_open_outlined ||
      icon == Icons.info ||
      icon == Icons.info_outline ||
      icon == Icons.palette ||
      icon == Icons.palette_outlined ||
      icon == Icons.tour ||
      icon == Icons.tour_outlined ||
      icon == Icons.tune ||
      icon == Icons.tune_outlined ||
      icon == Icons.blur_on ||
      icon == Icons.blur_on_outlined ||
      icon == Icons.layers ||
      icon == Icons.layers_outlined ||
      icon == Icons.format_size ||
      icon == Icons.badge ||
      icon == Icons.badge_outlined ||
      icon == Icons.notifications_none ||
      icon == Icons.notifications_outlined ||
      icon == Icons.animation ||
      icon == Icons.animation_outlined) {
    return Ios26SystemHue.blue;
  }
  return null;
}

/// 把显式语义色调整到近黑砖上 ≥3:1（HIG 非文字图标下限）。
Color _legibleOnTile(Color color, Color tile) {
  final tileLum = tile.computeLuminance();
  double contrast(Color c) {
    final l = c.computeLuminance();
    final hi = l > tileLum ? l : tileLum;
    final lo = l > tileLum ? tileLum : l;
    return (hi + 0.05) / (lo + 0.05);
  }

  if (contrast(color) >= 3.0) return color;
  for (var t = 0.1; t <= 1.0; t += 0.1) {
    final candidate = Color.lerp(color, Colors.white, t)!;
    if (contrast(candidate) >= 3.0) return candidate;
  }
  return Colors.white;
}

/// 设置行图标：其余主题为裸 24 图标；iOS 26 为 27×27 近黑圆角方块 + 语义彩色 SF 图标
/// （27pt 对齐 iOS 27 系统设置页实测图标砖尺寸；砖底见 [Ios26Colors.settingsTileColor]）。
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
      final hc = ios26HighContrastOf(context);
      final tileColor = Ios26Colors.settingsTileColor(isDark: tokens.isDark);
      final explicit = contentColor;
      final useExplicit = explicit != tokens.colorScheme.onSurfaceVariant;
      final hue = settingsIconHue(icon);
      final symbolColor = useExplicit
          ? _legibleOnTile(explicit, tileColor)
          : Ios26Colors.settingsSymbolColor(
              hue ?? Ios26SystemHue.gray,
              highContrast: hc,
            );
      return Container(
        width: 27,
        height: 27,
        decoration: BoxDecoration(
          color: tileColor,
          borderRadius: BorderRadius.circular(27 * 0.24),
        ),
        alignment: Alignment.center,
        // 27pt 徽章是固定尺寸色块，符号不跟随 Dynamic Type 放大（避免撑爆方块）。
        child: Icon(
          themedIcon(context, icon),
          size: 16,
          color: symbolColor,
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
    this.value,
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

  /// 说明性副标题（仅确有说明必要时保留，如无障碍说明）；默认单行。
  final String? subtitle;

  /// 右侧同行灰色状态值（如「iOS 26」「未连接」）—— 新版 iOS 设置行是
  /// 单行标题 + 右侧灰色值 + chevron；值不再堆在标题下面把行撑高。
  final String? value;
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
          // iOS 27 系统设置页实测单行行距 52pt；带副标题保持 58pt。
          minHeight: ios26 ? (subtitle == null ? 52 : 58) : 56,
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
              SizedBox(width: themedSpace(context, ios26 ? 14 : 16)),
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
              if (value != null) ...[
                SizedBox(width: themedSpace(context, 8)),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    value!,
                    style: tokens.textTheme.bodyLarge?.copyWith(
                      fontWeight: ios26
                          ? accessibleFontWeight(context, FontWeight.w400)
                          : null,
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
              if (showChevron) ...[
                SizedBox(
                  width: themedSpace(
                    context,
                    ios26 ? (value != null ? 4 : 10) : 16,
                  ),
                ),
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
