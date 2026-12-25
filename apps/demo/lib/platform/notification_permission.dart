import 'package:flutter/foundation.dart';

import 'local_notification_gateway.dart';

/// 通知权限状态的可观察控制器：查询 / 用户手势时请求 / 打开系统设置。
///
/// 只做状态编排，平台差异都在 [LocalNotificationGateway] 里；
/// 构造时**不自动请求**（不弹系统权限框），UI 调 [refresh] 只查询状态。
class NotificationPermissionController extends ChangeNotifier {
  NotificationPermissionController(this._gateway);

  final LocalNotificationGateway _gateway;
  NotificationPermissionStatus _status = NotificationPermissionStatus.notDetermined;
  bool _busy = false;

  NotificationPermissionStatus get status => _status;
  bool get isGranted => _status == NotificationPermissionStatus.granted;
  bool get isDenied => _status == NotificationPermissionStatus.denied;
  bool get isBusy => _busy;

  void _set(NotificationPermissionStatus next) {
    if (_status == next) return;
    _status = next;
    notifyListeners();
  }

  /// 查询当前权限状态（不弹窗）。失败按 unsupported 处理，不抛异常。
  Future<void> refresh() async {
    try {
      _set(await _gateway.checkPermission());
    } catch (_) {
      _set(NotificationPermissionStatus.unsupported);
    }
  }

  /// 在用户手势里请求权限（切开关 / 加提醒时间 / 点「开启通知」）。
  Future<NotificationPermissionStatus> request() async {
    // 已授权就不要再调平台请求 —— 不重复打扰用户。
    if (_status == NotificationPermissionStatus.granted) return _status;
    if (_busy) return _status;
    _busy = true;
    notifyListeners();
    try {
      _set(await _gateway.requestPermission());
    } catch (_) {
      _set(NotificationPermissionStatus.denied);
    } finally {
      _busy = false;
      notifyListeners();
    }
    return _status;
  }

  /// 打开系统设置里的通知页；打不开返回 false（UI 给文字引导）。
  Future<bool> openSettings() async {
    try {
      return await _gateway.openSettings();
    } catch (_) {
      return false;
    }
  }
}
