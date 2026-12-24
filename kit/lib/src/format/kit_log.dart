/// 统一日志出口 —— 按通道分类，默认静默，由 app 决定写到哪里。
///
/// 设计参考 iOS 版的 `TraceLog.swift`（`os.Logger` 分 subsystem / category）：
/// - 所有模块通过 [KitLog.channel] 拿同一个通道，不直接 `print`；
/// - 默认 [sink] 为 null：release 构建不写 stdout，也不会把对话正文漏进日志；
/// - app 启动时可注入 sink（如 `debugPrint` 或 `dart:developer.log`），
///   测试里可注入 collector 断言「只记事件类型，不记正文」。
///
/// 安全红线：日志只记事件类型 / 数量 / ID，**不要记对话正文或密钥**。
/// 需要把外部文本写进日志时用 [redact] 压成短摘要。
enum KitLogLevel { debug, info, warning, error }

class KitLog {
  static final Map<String, KitLog> _channels = {};

  /// 全局日志出口。null = 不输出。
  static void Function(KitLogLevel level, String tag, String message)? sink;

  /// 取（或创建）一个命名通道。
  static KitLog channel(String tag) =>
      _channels.putIfAbsent(tag, () => KitLog._(tag));

  static KitLog get app => channel('App');
  static KitLog get storage => channel('Storage');
  static KitLog get ai => channel('AI');
  static KitLog get ui => channel('UI');
  static KitLog get update => channel('Update');

  static void reset() {
    _channels.clear();
    sink = null;
  }

  final String tag;
  KitLog._(this.tag);

  void debug(String message) => _emit(KitLogLevel.debug, message);
  void info(String message) => _emit(KitLogLevel.info, message);
  void warning(String message) => _emit(KitLogLevel.warning, message);
  void error(String message) => _emit(KitLogLevel.error, message);

  void _emit(KitLogLevel level, String message) => sink?.call(level, tag, message);

  /// 把一段不可信文本压成安全摘要：只留长度与前 [maxLength] 个字符，
  /// 并去掉换行，避免整段对话或密钥被写进日志。
  static String redact(String text, {int maxLength = 40}) {
    final oneLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (oneLine.length <= maxLength) return oneLine;
    return '${oneLine.substring(0, maxLength)}…(${oneLine.length})';
  }
}
