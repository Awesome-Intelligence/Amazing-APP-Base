import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../notification/notification.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_theme.dart';
import '../format/date_display.dart';
import 'empty_state.dart';

/// 通知列表 —— 消息中心的一屏。
///
/// 行自己画而不用 `AppListItem`：那个组件的未读小圆点跟 40px 的圆形 leading 绑在一起，
/// 通知行不需要大圆头像，只要一个小点。
class AppNotificationList extends StatelessWidget {
  const AppNotificationList({
    super.key,
    required this.notifications,
    this.onTap,
  });

  final List<AppNotification> notifications;

  /// 点一行（一般是「点开即已读」）。
  final ValueChanged<AppNotification>? onTap;

  @override
  Widget build(BuildContext context) {
    if (notifications.isEmpty) {
      final s = KitStringsScope.of(context);
      return IllustratedEmptyState(
        icon: Icons.notifications_none,
        title: s.notificationEmptyTitle,
        subtitle: s.notificationEmptySubtitle,
      );
    }
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: notifications.length,
      separatorBuilder: (context, index) => Divider(
        // iOS 26 分组列表发丝分隔线：0.5pt，缩进对齐标题左缘（16 + 9 + 12）。
        height: ios26 ? 0.5 : 1,
        thickness: ios26 ? 0.5 : 1,
        indent: ios26 ? 37 : 0,
        color: tokens.colorScheme.outlineVariant,
      ),
      itemBuilder: (context, i) => _row(context, notifications[i]),
    );
  }

  Widget _row(BuildContext context, AppNotification n) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final unread = !n.read;

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return InkWell(
      onTap: onTap == null ? null : () => onTap!(n),
      highlightColor: ios26
          ? tokens.colorScheme.onSurface.withValues(
              alpha: tokens.isDark ? 0.14 : 0.08,
            )
          : null,
      splashColor: ios26 ? Colors.transparent : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 未读点。宽度固定 —— 读过的那条不跳。
              SizedBox(
                width: 9,
                height: 9,
                child: unread
                    ? Semantics(
                        label: strings.notificationUnread,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tokens.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
              SizedBox(width: themedSpace(context, 12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      maxLines: ios26 ? 1 : null,
                      overflow: ios26 ? TextOverflow.ellipsis : null,
                      style: tokens.themeStyle == ThemeStyle.ios26
                          ? tokens.textTheme.bodyLarge?.copyWith(
                              fontWeight: unread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: tokens.colorScheme.onSurface,
                            )
                          : tokens.textTheme.titleSmall,
                    ),
                    if (n.body.isNotEmpty) ...[
                      SizedBox(height: themedSpace(context, 4)),
                      Text(
                        n.body,
                        style: tokens.textTheme.bodySmall?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: themedSpace(context, 12)),
              Text(
                formatRelativeTime(context, n.createdAt.millisecondsSinceEpoch),
                style: tokens.textTheme.bodySmall?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
