import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart' show AppDeepLink;

/// demo 的深链协议名（与 `AppDeepLink` 默认一致）。
const String demoDeepLinkScheme = 'trace';

/// 首页路由：未知 / 损坏的 payload 都降级到这里。
const String demoHomeRoute = '/showcase';

/// 深链路径 → go_router 路由的映射表。
///
/// key 是 `AppDeepLink` 的 host + 后续段（`todo` / `settings/reminders`），
/// value 是应用内路由。不在表里的路径一律降级首页 —— 通知 payload 可能来自
/// 旧版本或外部，不能让它把 app 带到不存在的路由上。
const Map<String, String> demoDeepLinkRoutes = {
  'showcase': '/showcase',
  'todo': '/todo',
  'notifications': '/notifications',
  'gallery': '/gallery',
  'templates': '/templates',
  'settings': '/settings',
  'settings/reminders': '/settings/reminders',
};

/// 路由 → 通知 payload。只接受表里的路由，未知路由回首页。
String demoDeepLinkPayloadFor(String route) {
  final target = demoDeepLinkRoutes.containsValue(route)
      ? route
      : demoHomeRoute;
  final link = AppDeepLink.fromPath(target, scheme: demoDeepLinkScheme);
  return link?.toUri() ?? 'trace://showcase';
}

/// 单个待办提醒的深链 payload：`trace://todo/<todoId>`。
String demoTodoDeepLinkPayload(String todoId) =>
    AppDeepLink('todo', [todoId], demoDeepLinkScheme).toUri();

/// 从待办提醒 payload 里取回 todoId；不是待办深链返回 null。
String? demoTodoIdFromPayload(String? payload) {
  final raw = payload?.trim() ?? '';
  if (raw.isEmpty) return null;
  final link = AppDeepLink.parse(raw, scheme: demoDeepLinkScheme);
  if (link == null || link.host != 'todo' || link.segments.length != 1) {
    return null;
  }
  return link.segments.first;
}

/// 通知 payload → 应用内路由。
///
/// 兼容两种写法：
/// - 深链 URL：`trace://todo`、`trace://settings/reminders`、`trace://todo/<id>`
/// - 应用内路径：`/todo`、`/settings/reminders`
///
/// 其余（空、未知、坏 URL、路径穿越）都降级首页，不抛异常。
String resolveDemoDeepLink(String? payload) {
  final raw = payload?.trim() ?? '';
  if (raw.isEmpty) return demoHomeRoute;
  final AppDeepLink? link = raw.startsWith('/')
      ? AppDeepLink.fromPath(raw, scheme: demoDeepLinkScheme)
      : AppDeepLink.parse(raw, scheme: demoDeepLinkScheme);
  if (link == null) return demoHomeRoute;
  final key = link.segments.isEmpty
      ? link.host
      : '${link.host}/${link.segments.join('/')}';
  final exact = demoDeepLinkRoutes[key];
  if (exact != null) return exact;
  // 带实体 id 的待办深链（待办提醒）仍落到待办页。
  if (link.host == 'todo' && link.segments.length == 1) {
    return demoDeepLinkRoutes['todo'] ?? demoHomeRoute;
  }
  return demoHomeRoute;
}

/// 通知被点击后的统一入口：payload 经路由表解析后跳转，未知路径回首页。
void openDemoDeepLink(GoRouter router, String? payload) {
  router.go(resolveDemoDeepLink(payload));
}
