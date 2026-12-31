import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// 通知权限状态（可查询）。
enum NotificationPermissionStatus {
  granted,
  denied,
  notDetermined,
  unsupported,
}

/// 一次通知点击 / 动作响应。
class NotificationTapEvent {
  const NotificationTapEvent({this.id, this.payload, this.actionId});

  final int? id;
  final String? payload;
  final String? actionId;

  bool get isAction => actionId != null && actionId!.isNotEmpty;
}

/// 通知动作按钮的声明（平台无关）。
class NotificationActionSpec {
  const NotificationActionSpec({required this.id, required this.title});

  final String id;
  final String title;
}

/// 已排程 / 已展示的通知摘要（用于判断哪些是自己的、要取消哪些）。
class PendingNotification {
  const PendingNotification({required this.id, this.title, this.body, this.payload});

  final int id;
  final String? title;
  final String? body;
  final String? payload;
}

/// 一条排程请求。
class ScheduledNotificationRequest {
  const ScheduledNotificationRequest({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    this.payload,
    this.repeatDaily = false,
    this.exact = true,
    this.actions = const [],
    required this.channelId,
    required this.channelName,
    this.channelDescription,
  });

  final int id;
  final String title;
  final String body;
  final String? payload;
  final tz.TZDateTime scheduledAt;
  final bool repeatDaily;

  /// 希望精确触发（Android 精确闹钟）。权限不可用时 service 会传 false 并降级。
  final bool exact;
  final List<NotificationActionSpec> actions;
  final String channelId;
  final String channelName;
  final String? channelDescription;
}

/// 动作 ID：动作按钮与处理器共用这一处。
abstract final class NotificationActionIds {
  static const String complete = 'complete';
  static const String snooze = 'snooze';
}

/// 通知动作按钮（「完成」「稍后提醒」）。
const List<NotificationActionSpec> demoNotificationActions = [
  NotificationActionSpec(id: NotificationActionIds.complete, title: '完成'),
  NotificationActionSpec(id: NotificationActionIds.snooze, title: '稍后提醒'),
];

/// 本地系统通知的平台接口 —— 抽出来让调度/权限/动作逻辑能单测（不碰平台通道）。
abstract class LocalNotificationGateway {
  Future<void> initialize({
    required void Function(NotificationTapEvent event) onResponse,
  });

  /// 应用是被通知冷启动时的首次点击；没有返回 null。
  Future<NotificationTapEvent?> launchTap();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
    List<NotificationActionSpec> actions = const [],
  });

  Future<void> zonedSchedule(ScheduledNotificationRequest request);

  Future<void> cancel(int id);

  Future<List<PendingNotification>> pending();

  Future<NotificationPermissionStatus> checkPermission();

  Future<NotificationPermissionStatus> requestPermission();

  /// Android 精确闹钟权限当前是否可用（非 Android 平台恒 true）。
  Future<bool> canScheduleExact();

  /// 打开系统设置里本应用的通知页；打不开返回 false。
  Future<bool> openSettings();
}

/// `flutter_local_notifications` 的真实实现。
///
/// 初始化**不请求权限**（Darwin 的 request*Permission 全关）—— 请求时机由 UI
/// 在用户主动开启提醒 / 点「开启通知」时决定，不在冷启动弹窗。
class PluginLocalNotificationGateway implements LocalNotificationGateway {
  PluginLocalNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Darwin 通知分类（动作按钮靠 category 挂到通知上）。
  static const String actionCategoryId = 'demo_reminder_actions';

  static InitializationSettings _settings() {
    final darwinActions = <DarwinNotificationAction>[
      DarwinNotificationAction.plain(
        NotificationActionIds.complete,
        '完成',
        options: const {DarwinNotificationActionOption.foreground},
      ),
      DarwinNotificationAction.plain(
        NotificationActionIds.snooze,
        '稍后提醒',
        options: const {DarwinNotificationActionOption.foreground},
      ),
    ];
    return InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
        notificationCategories: [
          DarwinNotificationCategory(actionCategoryId, actions: darwinActions),
        ],
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
        notificationCategories: [
          DarwinNotificationCategory(actionCategoryId, actions: darwinActions),
        ],
      ),
      linux: const LinuxInitializationSettings(defaultActionName: '打开'),
      windows: const WindowsInitializationSettings(
        appName: '待办助手',
        appUserModelId: 'com.awesomeintelligence.basekit',
        guid: '9f8c2a1e-6b3d-4f5a-9c8e-1d2b3a4c5d6e',
      ),
    );
  }

  NotificationTapEvent _eventOf(NotificationResponse response) =>
      NotificationTapEvent(
        id: response.id,
        payload: response.payload,
        actionId: response.actionId,
      );

  @override
  Future<void> initialize({
    required void Function(NotificationTapEvent event) onResponse,
  }) async {
    await _plugin.initialize(
      settings: _settings(),
      onDidReceiveNotificationResponse: (response) =>
          onResponse(_eventOf(response)),
    );
  }

  @override
  Future<NotificationTapEvent?> launchTap() async {
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return null;
    final response = launch?.notificationResponse;
    return response == null ? null : _eventOf(response);
  }

  NotificationDetails _details({
    required String channelId,
    required String channelName,
    String? channelDescription,
    List<NotificationActionSpec> actions = const [],
    Importance importance = Importance.defaultImportance,
    Priority priority = Priority.defaultPriority,
  }) {
    // 动作按钮只配置给 Android / iOS / macOS：Android 走 ActionBroadcastReceiver
    // + showsUserInterface，Darwin 靠初始化时注册的 category。Linux / Windows
    // 没传平台 details，所以不会出现动作按钮；Web 的 actions 浏览器支持不一，
    // 且 Web 插件本身不支持 zonedSchedule（提醒排程会抛错被上层兜住）。
    final androidActions = actions.isEmpty
        ? null
        : [
            for (final action in actions)
              AndroidNotificationAction(
                action.id,
                action.title,
                // 动作在 app 主 isolate 里处理业务（不做后台 isolate 的静态入口），
                // 所以显式唤起界面；点击动作后通知本身由 cancelNotification 收起。
                showsUserInterface: true,
              ),
          ];
    final webActions = actions.isEmpty
        ? const <WebNotificationAction>[]
        : [
            for (final action in actions)
              WebNotificationAction(action: action.id, title: action.title),
          ];
    final category = actions.isEmpty ? null : actionCategoryId;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: importance,
        priority: priority,
        actions: androidActions,
      ),
      iOS: DarwinNotificationDetails(categoryIdentifier: category),
      macOS: DarwinNotificationDetails(categoryIdentifier: category),
      web: WebNotificationDetails(actions: webActions),
    );
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
    List<NotificationActionSpec> actions = const [],
  }) async {
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: _details(
        channelId: 'default',
        channelName: '默认',
        channelDescription: '助手回复与系统通知',
        actions: actions,
      ),
    );
  }

  @override
  Future<void> zonedSchedule(ScheduledNotificationRequest request) async {
    await _plugin.zonedSchedule(
      id: request.id,
      title: request.title,
      body: request.body,
      payload: request.payload,
      scheduledDate: request.scheduledAt,
      notificationDetails: _details(
        channelId: request.channelId,
        channelName: request.channelName,
        channelDescription: request.channelDescription,
        actions: request.actions,
      ),
      matchDateTimeComponents:
          request.repeatDaily ? DateTimeComponents.time : null,
      androidScheduleMode: request.exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _plugin.cancel(id: id);
  }

  @override
  Future<List<PendingNotification>> pending() async {
    final list = await _plugin.pendingNotificationRequests();
    return [
      for (final p in list)
        PendingNotification(
          id: p.id,
          title: p.title,
          body: p.body,
          payload: p.payload,
        ),
    ];
  }

  @override
  Future<NotificationPermissionStatus> checkPermission() async {
    try {
      if (kIsWeb) {
        final p = _plugin.resolvePlatformSpecificImplementation<
            WebFlutterLocalNotificationsPlugin>();
        if (p == null || !WebFlutterLocalNotificationsPlugin.isSupported) {
          return NotificationPermissionStatus.unsupported;
        }
        return switch (p.permissionStatus) {
          WebNotificationPermission.granted =>
            NotificationPermissionStatus.granted,
          WebNotificationPermission.denied =>
            NotificationPermissionStatus.denied,
          WebNotificationPermission.defaultPermissions =>
            NotificationPermissionStatus.notDetermined,
        };
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final p = _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
          final enabled = await p?.areNotificationsEnabled();
          if (enabled == null) return NotificationPermissionStatus.unsupported;
          // 平台接口只给「开 / 关」，分不清没问过和被拒；统一报 notDetermined，
          // 用户点一次请求仍返回 false 才切到 denied 并给系统设置入口。
          return enabled
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.notDetermined;
        case TargetPlatform.iOS:
          final p = _plugin.resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
          final options = await p?.checkPermissions();
          if (options == null) return NotificationPermissionStatus.unsupported;
          // 同 Android：Darwin 的 checkPermissions 也分不清「未询问 / 已拒绝」。
          return options.isEnabled
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.notDetermined;
        case TargetPlatform.macOS:
          final p = _plugin.resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin>();
          final options = await p?.checkPermissions();
          if (options == null) return NotificationPermissionStatus.unsupported;
          return options.isEnabled
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.notDetermined;
        default:
          return NotificationPermissionStatus.unsupported;
      }
    } catch (_) {
      return NotificationPermissionStatus.unsupported;
    }
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    try {
      if (kIsWeb) {
        final p = _plugin.resolvePlatformSpecificImplementation<
            WebFlutterLocalNotificationsPlugin>();
        final ok = await p?.requestNotificationsPermission();
        return ok == true
            ? NotificationPermissionStatus.granted
            : NotificationPermissionStatus.denied;
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final p = _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
          final ok = await p?.requestNotificationsPermission();
          return ok == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        case TargetPlatform.iOS:
          final p = _plugin.resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
          final ok = await p?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
          return ok == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        case TargetPlatform.macOS:
          final p = _plugin.resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin>();
          final ok = await p?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
          return ok == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        default:
          return NotificationPermissionStatus.unsupported;
      }
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
  }

  @override
  Future<bool> canScheduleExact() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final p = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final ok = await p?.canScheduleExactNotifications();
      return ok ?? false;
    } catch (_) {
      // 查不到就按不可用处理：降级成非精确，至少能提醒。
      return false;
    }
  }

  @override
  Future<bool> openSettings() async {
    if (kIsWeb) return false;
    try {
      final ok = await _plugin.openAppNotificationSettings();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
