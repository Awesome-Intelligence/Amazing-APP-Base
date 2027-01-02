import 'dart:async';

import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import '../platform/notification_permission.dart';
import 'notification_permission_card.dart';

/// demo 的消息中心页：通知列表 +「全部已读」+「清空」+ 通知权限引导。
///
/// 数据由外壳持有（真实 `NotificationStore`，移动端 / 桌面已落盘）—— 它也管着
/// 底栏角标那份未读数。**不含远程推送本身**（ntfy / FCM 仍需 `--dart-define`）；
/// 本地提醒通知由 `NotificationService` 负责，这里只展示权限状态。
class NotificationPage extends StatefulWidget {
  const NotificationPage({
    super.key,
    required this.notifications,
    required this.onOpen,
    required this.onMarkAll,
    this.onClear,
    this.permission,
  });

  final List<AppNotification> notifications;

  /// 点一条（一般是「点开即已读」）。
  final ValueChanged<AppNotification> onOpen;

  /// 「全部已读」。
  final VoidCallback onMarkAll;

  /// 「清空」全部通知。
  final VoidCallback? onClear;

  /// 通知权限控制器；给了就在页顶显示未授权 / 被拒的状态与引导。
  final NotificationPermissionController? permission;

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  @override
  void initState() {
    super.initState();
    // 进页面只查询状态，不弹系统权限框；用户换了系统设置回来由外壳刷新。
    final permission = widget.permission;
    if (permission != null) unawaited(permission.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final permission = widget.permission;
    return Scaffold(
      body: ui.KitHeaderScaffold(
        header: ui.KitHeader(
          title: '通知',
          action1: ui.TextActionButton(
            text: '全部已读',
            onPressed: widget.onMarkAll,
          ),
          action2: widget.onClear == null
              ? null
              : ui.TextActionButton(
                  text: '清空',
                  onPressed: widget.notifications.isEmpty
                      ? null
                      : widget.onClear,
                ),
        ),
        bodyBuilder: (context) => Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            if (permission != null)
              Padding(
                padding: ui.themedInsets(
                  context,
                  const EdgeInsets.only(top: 8),
                ),
                child: NotificationPermissionCard(
                  permission: permission,
                  hideWhenGranted: true,
                ),
              ),
            Expanded(
              child: ui.AppNotificationList(
                notifications: widget.notifications,
                onTap: widget.onOpen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
