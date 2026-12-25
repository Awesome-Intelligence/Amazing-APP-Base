import 'dart:async';

import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../platform/local_notification_gateway.dart';
import '../platform/notification_permission.dart';

/// 通知权限状态卡：明确显示当前状态；未授权 / 被拒时给请求与去系统设置的入口。
class NotificationPermissionCard extends StatelessWidget {
  const NotificationPermissionCard({
    super.key,
    required this.permission,
    this.hideWhenGranted = false,
    this.onGranted,
  });

  final NotificationPermissionController permission;

  /// 通知页上已授权时不占地方；提醒设置页则一直显示状态。
  final bool hideWhenGranted;

  /// 用户重新授权成功后回调（让提醒重新排程）。
  final VoidCallback? onGranted;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return ListenableBuilder(
      listenable: permission,
      builder: (context, _) {
        final status = permission.status;
        if (hideWhenGranted && status == NotificationPermissionStatus.granted) {
          return const SizedBox.shrink();
        }

        final (icon, title, subtitle, color) = switch (status) {
          NotificationPermissionStatus.granted => (
            Icons.notifications_active_outlined,
            '通知权限已开启',
            '到点会收到系统提醒',
            tokens.colorScheme.primary,
          ),
          NotificationPermissionStatus.denied => (
            Icons.notifications_off_outlined,
            '通知权限已被关闭',
            '系统提醒不会出现；请重新授权，或到系统设置里开启本应用的通知',
            tokens.colorScheme.error,
          ),
          NotificationPermissionStatus.notDetermined => (
            Icons.notifications_none,
            '还没有开启通知权限',
            '开启后才能在到点收到系统提醒',
            tokens.colorScheme.onSurfaceVariant,
          ),
          NotificationPermissionStatus.unsupported => (
            Icons.notifications_off_outlined,
            '当前平台不支持系统通知',
            '提醒仍会保存，但不会弹系统通知',
            tokens.colorScheme.onSurfaceVariant,
          ),
        };

        return Padding(
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: Card(
            elevation: 0,
            color: tokens.colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
            child: Padding(
              padding: themedInsets(context, const EdgeInsets.all(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(themedIcon(context, icon), color: color, size: 22),
                      SizedBox(width: themedSpace(context, 10)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: tokens.textTheme.titleSmall),
                            SizedBox(height: themedSpace(context, 2)),
                            Text(
                              subtitle,
                              style: tokens.textTheme.bodySmall?.copyWith(
                                color: tokens.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (status == NotificationPermissionStatus.notDetermined) ...[
                    SizedBox(height: themedSpace(context, 8)),
                    SmallSecondaryButton(
                      text: '开启通知',
                      enabled: !permission.isBusy,
                      onPressed: () => _request(context),
                    ),
                  ],
                  if (status == NotificationPermissionStatus.denied) ...[
                    SizedBox(height: themedSpace(context, 8)),
                    Wrap(
                      spacing: themedSpace(context, 8),
                      runSpacing: themedSpace(context, 8),
                      children: [
                        SmallSecondaryButton(
                          text: '重新授权',
                          enabled: !permission.isBusy,
                          onPressed: () => _request(context),
                        ),
                        SmallSecondaryButton(
                          text: '去系统设置',
                          onPressed: () => _openSettings(context),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _request(BuildContext context) async {
    final status = await permission.request();
    if (status == NotificationPermissionStatus.granted) onGranted?.call();
  }

  Future<void> _openSettings(BuildContext context) async {
    final ok = await permission.openSettings();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('请到系统设置 → 应用 → 通知里手动开启')));
    }
  }
}
