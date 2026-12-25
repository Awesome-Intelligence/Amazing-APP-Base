import 'package:demo/platform/local_notification_gateway.dart';

/// 测试用假通知网关：记录排程 / 取消 / 权限交互，不碰平台通道。
class FakeLocalNotificationGateway implements LocalNotificationGateway {
  NotificationPermissionStatus permission =
      NotificationPermissionStatus.notDetermined;
  NotificationPermissionStatus requestResult =
      NotificationPermissionStatus.granted;
  bool exactAllowed = true;
  bool openSettingsResult = true;
  NotificationTapEvent? launchEvent;

  bool initialized = false;
  int checkPermissionCount = 0;
  int requestPermissionCount = 0;
  int openSettingsCount = 0;

  final Map<int, ScheduledNotificationRequest> scheduled = {};
  final Map<int, PendingNotification> pendingMap = {};
  final List<int> canceledIds = [];
  final List<int> shownIds = [];

  void Function(NotificationTapEvent event)? _onResponse;

  @override
  Future<void> initialize({
    required void Function(NotificationTapEvent event) onResponse,
  }) async {
    initialized = true;
    _onResponse = onResponse;
  }

  @override
  Future<NotificationTapEvent?> launchTap() async => launchEvent;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
    List<NotificationActionSpec> actions = const [],
  }) async {
    shownIds.add(id);
    pendingMap[id] = PendingNotification(
      id: id,
      title: title,
      body: body,
      payload: payload,
    );
  }

  @override
  Future<void> zonedSchedule(ScheduledNotificationRequest request) async {
    scheduled[request.id] = request;
    pendingMap[request.id] = PendingNotification(
      id: request.id,
      title: request.title,
      body: request.body,
      payload: request.payload,
    );
  }

  @override
  Future<void> cancel(int id) async {
    canceledIds.add(id);
    scheduled.remove(id);
    pendingMap.remove(id);
  }

  @override
  Future<List<PendingNotification>> pending() async =>
      pendingMap.values.toList();

  @override
  Future<NotificationPermissionStatus> checkPermission() async {
    checkPermissionCount++;
    return permission;
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    requestPermissionCount++;
    permission = requestResult;
    return permission;
  }

  @override
  Future<bool> canScheduleExact() async => exactAllowed;

  @override
  Future<bool> openSettings() async {
    openSettingsCount++;
    return openSettingsResult;
  }

  /// 模拟用户点通知 / 点动作按钮 / 划掉通知。
  void emitTap(NotificationTapEvent event) => _onResponse?.call(event);
}
