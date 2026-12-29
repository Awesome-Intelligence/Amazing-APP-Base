import 'dart:async';
import 'dart:convert';

import 'chat_content.dart';
import 'chat_log.dart';

/// 聊天历史格式版本。版本对不上就整份丢弃（不猜、不迁移半截数据）。
const int chatLogFormatVersion = 1;

/// 默认最多保留最近多少条消息 —— 防止聊天记录无限增长。
const int defaultChatHistoryLimit = 200;

/// 聊天消息列表 ↔ JSON 文本。
///
/// 只处理「已完成」的消息（调用方传 `ChatLog.completedMessages`）：
/// 流式中间态不落盘，免得重启后看到一个半截气泡。
///
/// **System / Error 消息会落盘**：它们是终态消息，不是流式中间态 ——
/// System 记着操作结果（已添加 / 已删除 / 购买结果），Error 记着这一轮为什么
/// 没有回复；丢了它们，重启后的历史会和用户当时看到的不一致。
abstract final class ChatLogCodec {
  /// 序列化。超过 [maxMessages] 时只留最近的消息。
  static String encode(
    List<ChatMessage> messages, {
    int maxMessages = defaultChatHistoryLimit,
  }) {
    final kept = _tail(messages, maxMessages);
    return jsonEncode({
      'version': chatLogFormatVersion,
      'messages': [for (final m in kept) _encodeMessage(m)],
    });
  }

  /// 反序列化。JSON 坏了 / 版本不兼容 / 单条消息结构不对时优雅降级：
  /// 返回空列表或跳过坏条目，**不抛异常**。
  static List<ChatMessage> decode(
    String raw, {
    int maxMessages = defaultChatHistoryLimit,
  }) {
    try {
      final obj = jsonDecode(raw);
      if (obj is! Map) return const [];
      if (obj['version'] != chatLogFormatVersion) return const [];
      final rawMessages = obj['messages'];
      if (rawMessages is! List) return const [];

      final decoded = <ChatMessage>[];
      final seenIds = <String>{};
      for (final item in rawMessages) {
        final message = _decodeMessage(item, seenIds);
        if (message != null) decoded.add(message);
      }
      return _tail(decoded, maxMessages);
    } catch (_) {
      return const [];
    }
  }

  static Map<String, Object?> _encodeMessage(ChatMessage message) {
    final known = switch (message) {
      UserChatMessage(:final text) => {'role': 'user', 'text': text},
      AssistantChatMessage(:final text, :final steps) => {
          'role': 'assistant',
          'text': text,
          'steps': [for (final step in steps) _encodeStep(step)],
        },
      SystemChatMessage(:final text) => {'role': 'system', 'text': text},
      ErrorChatMessage(:final message) => {
          'role': 'error',
          'message': message,
        },
    };
    return overlayExtraFields(message.extraFields, {
      'id': message.id,
      ...known,
      if (message.blocks.isNotEmpty)
        'blocks': [for (final block in message.blocks) block.toJson()],
      if (message.annotations.isNotEmpty)
        'annotations': [
          for (final annotation in message.annotations)
            overlayExtraFields(annotation.extraFields, {
              ...annotation.toJson(),
              'messageId': annotation.messageId ?? message.id,
            }),
        ],
      if (message.answers.isNotEmpty)
        'answers': [for (final answer in message.answers) answer.toJson()],
    });
  }

  static Map<String, Object?> _encodeStep(ChatStep step) => {
        'toolName': step.toolName,
        'args': _jsonSafeArgs(step.args),
        'status': step.status.name,
        'result': step.result,
        'error': step.error,
      };

  /// 工具入参来自模型 JSON，理论上可序列化；真遇到怪对象就退化成空对象，
  /// 不让一条坏入参把整份历史写失败。
  static Map<String, Object?> _jsonSafeArgs(Map<String, Object?> args) {
    try {
      final decoded = jsonDecode(jsonEncode(args));
      if (decoded is Map) return Map<String, Object?>.from(decoded);
    } catch (_) {
      // 落回空对象
    }
    return const {};
  }

  static ChatMessage? _decodeMessage(Object? item, Set<String> seenIds) {
    if (item is! Map) return null;
    final rawId = item['id'];
    final id = _resolveMessageId(rawId, seenIds);
    final ChatMessage? message;
    final Set<String> knownFields;
    switch (item['role']) {
      case 'user':
        final text = item['text'];
        if (text is! String) return null;
        message = UserChatMessage(text, id: id);
        knownFields = const {'id', 'role', 'text', 'blocks', 'annotations', 'answers'};
      case 'assistant':
        final text = item['text'];
        if (text is! String) return null;
        final assistant = AssistantChatMessage.withId(text, id: id);
        final steps = item['steps'];
        if (steps is List) {
          for (final rawStep in steps) {
            final step = _decodeStep(rawStep);
            if (step != null) assistant.steps.add(step);
          }
        }
        message = assistant;
        knownFields = const {
          'id',
          'role',
          'text',
          'steps',
          'blocks',
          'annotations',
          'answers',
        };
      case 'system':
        final text = item['text'];
        if (text is! String) return null;
        message = SystemChatMessage(text, id: id);
        knownFields = const {'id', 'role', 'text', 'blocks', 'annotations', 'answers'};
      case 'error':
        final raw = item['message'];
        if (raw is! String) return null;
        message = ErrorChatMessage(raw, id: id);
        knownFields = const {
          'id',
          'role',
          'message',
          'blocks',
          'annotations',
          'answers',
        };
      default:
        return null;
    }
    _decodeExtras(message, item, knownFields);
    return message;
  }

  /// 旧格式缺 id / id 重复时补生成一个，并登记进 seenIds。
  static String _resolveMessageId(Object? rawId, Set<String> seenIds) {
    if (rawId is String && rawId.isNotEmpty && seenIds.add(rawId)) {
      return rawId;
    }
    String generated;
    do {
      generated = generateChatId('m');
    } while (!seenIds.add(generated));
    return generated;
  }

  static void _decodeExtras(
    ChatMessage message,
    Map<Object?, Object?> item,
    Set<String> knownFields,
  ) {
    final blocks = item['blocks'];
    if (blocks is List) {
      for (final raw in blocks) {
        final block = ChatBlock.fromJson(raw);
        if (block != null) message.blocks.add(block);
      }
    }
    final annotations = item['annotations'];
    if (annotations is List) {
      for (final raw in annotations) {
        final annotation = ChatAnnotation.fromJson(
          raw,
          fallbackMessageId: message.id,
        );
        if (annotation != null) message.annotations.add(annotation);
      }
    }
    final answers = item['answers'];
    if (answers is List) {
      for (final raw in answers) {
        final answer = ChatAnnotationAnswer.fromJson(raw);
        if (answer != null) message.answers.add(answer);
      }
    }
    message.extraFields.addAll(pickUnknownFields(item, knownFields));
  }

  static ChatStep? _decodeStep(Object? item) {
    if (item is! Map) return null;
    final toolName = item['toolName'];
    if (toolName is! String) return null;

    final rawArgs = item['args'];
    final args = rawArgs is Map
        ? Map<String, Object?>.from(rawArgs)
        : <String, Object?>{};
    final status = ChatStepStatus.values.firstWhere(
      (s) => s.name == item['status'],
      // 不认识的终态（来自旧/新版本或损坏数据）按完成显示，别让界面卡在转圈。
      orElse: () => ChatStepStatus.done,
    );
    final result = item['result'];
    final error = item['error'];
    return ChatStep(toolName, args, status)
      ..result = result is String ? result : null
      ..error = error is String ? error : null;
  }

  /// 只保留最后 [maxMessages] 条。
  static List<T> _tail<T>(List<T> items, int maxMessages) {
    if (maxMessages <= 0) return <T>[];
    if (items.length <= maxMessages) return List<T>.of(items);
    return items.sublist(items.length - maxMessages);
  }
}

/// 把 [ChatLog] 的已完成消息落盘，并在启动时恢复。
///
/// 存储用两个回调注入，形状与 `kit` 的 `StorageBackend` 一致：
///
/// ```dart
/// final history = ChatLogPersistence(
///   log: log,
///   read: backend.read,
///   write: backend.write,
/// );
/// await history.attach(); // 恢复历史 + 开始监听后续变化
/// ```
///
/// 为什么不直接依赖 `kit` 的 `StorageBackend`：`kit-agent` 是纯 Dart 包，
/// 而 `kit` 依赖 `kit-agent`（反过来会成环）。保留同形回调后，移动端/桌面
/// 注入 `FileStorageBackend`、Web 注入内存实现，都只改 app 侧一行。
///
/// 容错原则：读坏了当没有历史、写失败不崩 —— 聊天记录丢一次可以接受，
/// 启动失败或对话中途崩掉不行。
class ChatLogPersistence {
  ChatLogPersistence({
    required this.log,
    required Future<String?> Function() read,
    required Future<void> Function(String? content) write,
    this.maxMessages = defaultChatHistoryLimit,
  })  : _read = read,
        _write = write {
    if (maxMessages < 1) {
      throw ArgumentError.value(maxMessages, 'maxMessages', '至少保留 1 条消息');
    }
  }

  final ChatLog log;
  final Future<String?> Function() _read;
  final Future<void> Function(String? content) _write;

  /// 最多保留多少条历史（写入和恢复时都截断）。
  final int maxMessages;

  StreamSubscription<List<ChatMessage>>? _sub;

  /// 写盘串行化：后一次写必须排在前一次之后，避免两次写互相覆盖。
  Future<void> _pending = Future<void>.value();
  bool _disposed = false;

  /// 启动时调用：先读盘恢复，再订阅「已完成消息」的变化落盘。
  ///
  /// 必须在开始对话之前调用；流式增量期间不会触发写盘。
  Future<void> attach() async {
    if (_disposed) return;
    String? raw;
    try {
      raw = await _read();
      if (raw != null && raw.isNotEmpty) {
        final history = ChatLogCodec.decode(raw, maxMessages: maxMessages);
        if (history.isNotEmpty) {
          // 极端竞态：读盘还没回来用户已经发了消息 —— 旧历史垫在前面，不丢新的。
          final existing = log.messages;
          log.restore(existing.isEmpty ? history : [...history, ...existing]);
        }
      }
    } catch (_) {
      // 文件坏了 / 权限不对：当成没有历史，正常启动。
    }
    if (_disposed) return;
    _sub ??= log.completedStream.listen((_) => unawaited(save()));
    // 读盘期间已经有新消息（且盘上还没有）就补写一次。
    if (raw == null && log.completedMessages.isNotEmpty) {
      unawaited(save());
    }
  }

  /// 把当前已完成消息写盘（多次调用按顺序串行执行）。
  ///
  /// 写失败静默吞掉：内存里的对话照常继续，不因为落盘失败把 app 打崩。
  Future<void> save() {
    if (_disposed) return _pending;
    final encoded = ChatLogCodec.encode(
      log.completedMessages,
      maxMessages: maxMessages,
    );
    _pending = _pending.then((_) async {
      try {
        await _write(encoded);
      } catch (_) {
        // 磁盘满 / 权限问题：下次变化再试。
      }
    });
    return _pending;
  }

  /// 停止监听并等待已排队的写盘完成。
  Future<void> dispose() async {
    if (_disposed) return _pending;
    _disposed = true;
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    await _pending;
  }
}
