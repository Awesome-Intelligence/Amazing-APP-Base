/// demo 存储工厂 —— 平台差异只在这一处。
///
/// - 移动端 / 桌面：`path_provider` 给私有目录，文件实现（重启保留）
/// - Web：没有文件系统，退化成内存实现（刷新后丢数据）
///
/// `dart:io` 在 Web 上不存在，所以用条件导出而不是 `if (kIsWeb)`
/// —— 后者救不了编译期。
library;

export 'app_storage_factory_io.dart'
    if (dart.library.js_interop) 'app_storage_factory_web.dart';
