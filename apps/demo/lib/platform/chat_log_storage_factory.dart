/// 聊天记录落盘后端 —— 平台差异只在这一处。
///
/// - 移动端 / 桌面：`FileStorageBackend`（`path_provider` 给目录）
/// - Web：没有文件系统，退化成内存实现（刷新后聊天记录丢失）
///
/// `dart:io` 在 Web 上不存在，所以用条件导出而不是 `if (kIsWeb)`
/// —— 后者救不了编译期。
library;

export 'chat_log_storage_factory_io.dart'
    if (dart.library.js_interop) 'chat_log_storage_factory_web.dart';
