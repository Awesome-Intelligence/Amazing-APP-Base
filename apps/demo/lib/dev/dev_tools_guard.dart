import 'package:flutter/foundation.dart' show kDebugMode;

/// Dev tools 的可见性守卫：只有 debug 构建才为 true。
///
/// 设置页入口和 `/dev-tools` 路由注册都走这一处判断，release 构建里两处
/// 都不挂。[isDebug] 只给单测模拟 release 用 —— 测试本身跑在 debug，
/// `kDebugMode` 永远是 true。
bool devToolsVisible({bool? isDebug}) => isDebug ?? kDebugMode;
