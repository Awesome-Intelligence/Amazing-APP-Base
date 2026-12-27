import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 一条统计：图标 + 数值 + 标签。
@immutable
class StatItemData {
  const StatItemData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.iconContentDescription,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? iconContentDescription;
}

/// 单条统计（图标 + 上下两行：数值大、标签小）。
class StatItem extends StatelessWidget {
  const StatItem({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: ios26 ? 56 : 48),
      child: Row(
        children: [
          if (ios26)
            ExcludeSemantics(
              child: Icon(themedIcon(context, icon), size: 18, color: color),
            )
          else
            Icon(themedIcon(context, icon), size: 16, color: color),
          SizedBox(width: themedSpace(context, 8)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ios26
                      ? tokens.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: tokens.colorScheme.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )
                      : tokens.textTheme.labelMedium,
                ),
                SizedBox(height: themedSpace(context, 2)),
                Text(
                  title,
                  style: tokens.textTheme.labelSmall?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 统计卡片：一行平分几条统计，底色 surfaceVariant、无阴影。
class StatsCard extends StatelessWidget {
  const StatsCard({super.key, required this.stats});

  final List<StatItemData> stats;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    return Material(
      color: tokens.themeStyle == ThemeStyle.ios26
          ? tokens.colorScheme.surface
          : tokens.extras.surfaceVariant,
      borderRadius: tokens.shapes.medium,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: themedInsets(context, const EdgeInsets.all(16)),
        child: Row(
          children: [
            for (var i = 0; i < stats.length; i++)
              Expanded(
                child: StatItem(
                  title: stats[i].title,
                  value: stats[i].value,
                  icon: stats[i].icon,
                  color: stats[i].color,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
