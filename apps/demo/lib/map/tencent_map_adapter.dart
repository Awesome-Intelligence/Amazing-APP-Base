/// 腾讯地图原生桥接的条件导出 —— Web 端切到不支持实现，避免把原生插件编进 Web。
///
/// 桌面端（dart.library.io）会编入 native 实现，但 [TencentMapConfig.isNativePlatform]
/// 会挡住原生视图的创建，只显示说明页。
library;

export 'tencent_map_adapter_native.dart'
    if (dart.library.js_interop) 'tencent_map_adapter_unsupported.dart';
