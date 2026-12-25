import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:kit/kit.dart';
import 'package:timezone/timezone.dart' as tz;

import '../deep_link_routes.dart';
import '../todo/todo_store.dart';
import 'local_notification_gateway.dart';
import 'notification_permission.dart';
import 'reminder_schedule_store.dart';
import 'reminder_service.dart';

/// demo 本地通知的总编排：初始化、权限、调度、点击/动作、系统通知。
///
/// 分工：
/// - 权限状态：[permission]（`NotificationPermissionController`）；
/// - 提醒排程：[reminders]（`ReminderService`，每日 + 单条待办）；
/// - 点击通知 → [onOpenPayload] → 深链路由表（由 app 注入 `openDemoDeepLink`）；
/// - 动作按钮（「完成」「稍后提醒」）→ 直接调业务层（`TodoStore` / 稍后提醒排程）；
/// - 推送消息弹系统通知：[showSystem]（PushService 调）。
class NotificationService {
  NotificationService({
    required this.gateway,
    required ReminderSchedule schedule,
    required ReminderScheduleStore scheduleStore,
    required this.todoStore,
    required this.notifications,
    this.onOpenPayload,
    this.onNotificationsChanged,
    DateTime Function()? now,
    tz.Location? location,
    this.snoozeDuration = ReminderService.defaultSnooze,
  }) : _now = now ?? DateTime.now {
    permission = NotificationPermissionController(gateway);
    reminders = ReminderService(
      gateway: gateway,
      schedule: schedule,
      store: scheduleStore,
      todoStore: todoStore,
      now: _now,
      initialLocation: location,
    );
  }

  final LocalNotificationGateway gateway;
  final NotificationStore notifications;
  final TodoStore todoStore;
  final DateTime Function() _now;
  final Duration snoozeDuration;

  /// 点普通通知（非动作）时把 payload 交给外面（经深链路由表跳转）。
  final void Function(String? payload)? onOpenPayload;

  /// 通知数据变了（动作写入站内消息时）通知外壳刷新角标。
  final VoidCallback? onNotificationsChanged;

  late final NotificationPermissionController permission;
  late final ReminderService reminders;

  StreamSubscription<void>? _todoSub;
  bool _started = false;
  int _nextSystemId = 0;

  /// 启动：初始化插件（不请求权限）→ 继承待办变化 → 冷启动点击 → 恢复重排。
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await gateway.initialize(onResponse: _onResponse);
    } catch (e) {
      KitLog.app.warning('通知初始化失败：${KitLog.redact(e.toString())}');
    }
    // 只查询当前权限状态（不弹系统框）：通知页 / 提醒页据此显示引导卡，
    // 请求权限只发生在用户主动开启开关、加时间或点「开启通知」时。
    await permission.refresh();
    try {
      await reminders.ensureReady();
    } catch (e) {
      KitLog.app.warning('时区初始化失败：${KitLog.redact(e.toString())}');
    }
    // 待办完成 / 删除 / 改期 / 撤销后自动重排，取消幽灵通知。
    _todoSub = todoStore.changes.listen((_) {
      unawaited(reminders.reschedule());
    });
    try {
      final launch = await gateway.launchTap();
      if (launch != null) _onResponse(launch);
    } catch (e) {
      KitLog.app.warning('读取启动通知失败：${KitLog.redact(e.toString())}');
    }
    await reminders.reschedule();
  }

  /// 保存提醒计划并重排（ReminderPage 的 onChanged 走这里）。
  Future<void> updateSchedule() => reminders.updateSchedule();

  /// 全量重排（测试 / 手动补偿用）。
  Future<void> reschedule() => reminders.reschedule();

  Future<void> _onResponse(NotificationTapEvent event) async {
    if (event.isAction) {
      unawaited(_handleAction(event));
      return;
    }
    onOpenPayload?.call(event.payload);
  }

  /// 通知动作 → 业务。
  Future<void> _handleAction(NotificationTapEvent event) async {
    try {
      switch (event.actionId) {
        case NotificationActionIds.complete:
          final todoId = demoTodoIdFromPayload(event.payload);
          if (todoId != null) {
            await todoStore.complete(todoId);
            await reminders.reschedule();
          } else {
            // 每日提醒没有绑定具体待办：记一条站内消息作为确认反馈。
            await notifications.add(
              title: '每日提醒',
              body: '今天的提醒已完成',
              createdAt: _now(),
            );
            onNotificationsChanged?.call();
          }
          break;
        case NotificationActionIds.snooze:
          final todoId = demoTodoIdFromPayload(event.payload);
          if (todoId != null) {
            // 待办已经被删掉时不再生成「每日提醒」的稍后通知 —— 那会指向
            // 一个不存在的待办，成孤儿通知。
            await todoStore.reschedule(todoId, _now().add(snoozeDuration));
            await reminders.reschedule();
          } else {
            await reminders.snoozeDaily(
              event.payload,
              duration: snoozeDuration,
            );
          }
          break;
        default:
          break;
      }
    } catch (e) {
      KitLog.app.warning('通知动作处理失败：${KitLog.redact(e.toString())}');
    }
  }

  /// 弹一条系统通知（推送消息用）。失败只记日志，不带崩接收链路。
  Future<void> showSystem({
    required String title,
    required String body,
  }) async {
    try {
      await gateway.show(
        id: _nextSystemId++,
        title: title,
        body: body,
        payload: demoDeepLinkPayloadFor('/notifications'),
      );
    } catch (e) {
      KitLog.app.warning('系统通知失败：${KitLog.redact(e.toString())}');
    }
  }

  void dispose() {
    _todoSub?.cancel();
    _todoSub = null;
  }
}
