import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 侧边栏顶部资料行（对齐 iOS「Apple 账户」表头形态）。
///
/// 结构：圆形头像 + 名称（semibold）+ 可选说明 + 可选右端 chevron，
/// 整行落在一张分组卡里；颜色 / 圆角 / 间距全部取自 `KitTheme` tokens，
/// 不按色板分支（system / mono 由 token 层解析）。
///
/// 两种密度自动判定（下游零改动）：有 `subtitle` 时走标准形态（48pt 头像 +
/// 纵向 12pt 内边距，约 72pt 高）；没有 `subtitle` 时走紧凑形态（40pt 头像 +
/// 纵向 8pt 内边距，约 56pt 高），避免单行名称卡片上下留出大片空白。
///
/// 可直接作为 `KitSidebar.header` / `KitSidebarNavigation.header` 传入；
/// 只要 app 名时 `subtitle` 留空即可。文案由调用方传入（业务名归下游）。
class KitSidebarProfile extends StatelessWidget {
  const KitSidebarProfile({
    super.key,
    required this.title,
    this.subtitle,
    this.avatar,
    this.onTap,
  });

  /// 标准形态头像直径 / 紧凑形态头像直径（无 subtitle 时收一档）。
  static const double avatarSize = 48;
  static const double compactAvatarSize = 40;

  /// 名称（通常是 app 名或用户昵称）。
  final String title;

  /// 可选说明（副标题，单行省略）。
  final String? subtitle;

  /// 自定义头像；null 时画默认头像圆。
  final Widget? avatar;

  /// 整行可点（进入资料 / 设置）；给了才会显示右端 chevron。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final cardColor = ios26
        ? tokens.ios26Surfaces.cardBackground
        : tokens.colorScheme.surface;
    final radius = tokens.shapes.medium;
    final chevronColor = ios26
        ? tokens.ios26Chrome.settingsChevron
        : tokens.colorScheme.onSurfaceVariant;
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;
    // 无副标题 = 紧凑形态（自动判定，不新增必填参数）。
    final avatarDiameter = hasSubtitle ? avatarSize : compactAvatarSize;

    final avatarWidget =
        avatar ??
        Container(
          width: avatarDiameter,
          height: avatarDiameter,
          decoration: BoxDecoration(
            color: tokens.colorScheme.surfaceContainerHigh,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            themedIcon(context, Icons.person_outline),
            size: hasSubtitle ? 26 : 22,
            color: tokens.colorScheme.onSurfaceVariant,
          ),
        );

    final row = Padding(
      padding: themedInsets(
        context,
        EdgeInsets.symmetric(horizontal: 16, vertical: hasSubtitle ? 12 : 8),
      ),
      child: Row(
        children: [
          avatarWidget,
          SizedBox(width: themedSpace(context, hasSubtitle ? 14 : 12)),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.textTheme.bodyLarge?.copyWith(
                    color: tokens.colorScheme.onSurface,
                    fontWeight: accessibleFontWeight(context, FontWeight.w600),
                  ),
                ),
                if (hasSubtitle) ...[
                  SizedBox(height: themedSpace(context, 2)),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.textTheme.bodySmall?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null) ...[
            SizedBox(width: themedSpace(context, 8)),
            Icon(
              themedIcon(context, Icons.chevron_right),
              size: 18,
              color: chevronColor,
            ),
          ],
        ],
      ),
    );

    return Material(
      color: cardColor,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? row
          : InkWell(
              onTap: onTap,
              highlightColor: ios26
                  ? tokens.colorScheme.onSurface.withValues(
                      alpha: tokens.isDark ? 0.14 : 0.08,
                    )
                  : null,
              splashColor: ios26 ? Colors.transparent : null,
              child: row,
            ),
    );
  }
}
