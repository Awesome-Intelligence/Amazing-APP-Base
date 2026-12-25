/// 备份文件读写工厂 —— 平台差异只在这一处。
///
/// - 移动端 / 桌面：`MethodChannel('demo/backup')`（Android SAF / iOS 分享与
///   文档选择器 / macOS 保存与打开面板）；没接原生通道的桌面退化为写文档目录
/// - Web：Blob 下载 + `<input type="file">` 选择
library;

export 'backup_file_gateway_base.dart';
export 'backup_file_gateway_io.dart'
    if (dart.library.js_interop) 'backup_file_gateway_web.dart';
