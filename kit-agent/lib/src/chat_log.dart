import 'dart:async';
import 'agent_event.dart';
import 'ai_output_cleaner.dart';
import 'chat_content.dart';

/// 工具调用步骤的状态。
enum ChatStepStatus { pending, running, done, failed }

/// 聊天里的一次工具调用（过程折叠用）。
class ChatStep {
  final String toolName;
  final Map<String, Object?> args;
  ChatStepStatus status;
  String? result;
  String? error;

  ChatStep(this.toolName, this.args, [this.status = ChatStepStatus.pending]);
}

/// 一条聊天消息（UI 只认消息，不认事件）。
///
/// 每条消息自带稳定的 [id]（落盘保留、重启不变，供标注等下游数据锚定）。
/// [blocks] / [annotations] / [answers] 给下游做结构化回答、划词标注与批问回填；
/// 旧落盘格式缺这些字段时解码会给默认值（空列表 + 补生成 id）。
/// [extraFields] 存跨版本透传的未知字段（下游自定义字段不丢）。
sealed class ChatMessage {
  ChatMessage({String? id}) : id = id ?? generateChatId('m');

  /// 稳定消息 id（跨落盘 / 重启不变）。
  final String id;

  /// 结构化正文块（流式阶段通常为空；下游解析完一次性填充）。
  final List<ChatBlock> blocks = <ChatBlock>[];

  /// 挂在这条消息上的标注（含失配的 orphan）。
  final List<ChatAnnotation> annotations = <ChatAnnotation>[];

  /// 批问回填的答案记录（[ChatAnnotation.answerId] 指向这里）。
  final List<ChatAnnotationAnswer> answers = <ChatAnnotationAnswer>[];

  /// 未知字段（落盘透传，不丢）。
  final Map<String, Object?> extraFields = <String, Object?>{};
}

final class UserChatMessage extends ChatMessage {
  UserChatMessage(this.text, {super.id});

  final String text;
}

final class AssistantChatMessage extends ChatMessage {
  String text; // 累计文本
  final List<ChatStep> steps;

  AssistantChatMessage([this.text = ''])
      : steps = [],
        super();

  /// 带指定 id 的构造（解码旧的落盘记录 / 需要自己管 id 的调用方用）。
  AssistantChatMessage.withId(this.text, {super.id}) : steps = [];
}

final class SystemChatMessage extends ChatMessage {
  SystemChatMessage(this.text, {super.id});

  final String text;
}

final class ErrorChatMessage extends ChatMessage {
  ErrorChatMessage(this.message, {super.id});

  final String message;
}

/// 事件 → 消息的映射。app 只 `log.user(...)` / `log.onEvent(...)`，不自己写状态机。
class ChatLog {
  /// 是否在整轮完成时对助手气泡做一次输出清洗（剥围栏、特殊标记、重复段落）。
  ///
  /// 只在 [AgentEventResult] 到达时清洗，流式增量阶段不动，避免打字机效果跳动。
  ChatLog({this.cleanOutput = true});

  final bool cleanOutput;

  final List<ChatMessage> _messages = [];

  /// 还在流式生成中的助手气泡。落盘时要排除它们 —— 只存终态消息。
  ///
  /// 用对象身份记，而不是「是否最后一条」：出错时 Error 消息排在半截助手气泡
  /// 后面，那个半截气泡仍然不能算完成。
  final Set<ChatMessage> _incomplete = {};
  final StreamController<List<ChatMessage>> _controller =
      StreamController<List<ChatMessage>>.broadcast();
  final StreamController<List<ChatMessage>> _completedController =
      StreamController<List<ChatMessage>>.broadcast();

  /// 上次推给 [completedStream] 的列表 —— 用来判断「已完成消息」真的变了没。
  List<ChatMessage> _lastCompleted = const [];

  /// 消息列表（只读视图）。
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  /// 已完成消息视图（只读）：排除仍在流式累积的助手气泡。
  ///
  /// 给持久化用：流式中间态不落盘，只有这一份是稳定的。
  List<ChatMessage> get completedMessages => List.unmodifiable(
        _messages.where((m) => !_incomplete.contains(m)),
      );

  /// 消息变化流（每次变更推整个列表），UI 直接 collect 渲染。
  Stream<List<ChatMessage>> get stream => _controller.stream;

  /// 已完成消息变化流 —— 只在落盘内容真的变了时发，流式增量期间不触发。
  Stream<List<ChatMessage>> get completedStream => _completedController.stream;

  /// 用已有历史替换当前消息（启动时恢复用）。
  ///
  /// 恢复进来的消息都视为已完成；流式中间态本来就不在持久化数据里。
  void restore(Iterable<ChatMessage> history) {
    _messages
      ..clear()
      ..addAll(history);
    _incomplete.clear();
    _emit();
  }

  /// 记一条用户消息。
  void user(String text) {
    _messages.add(UserChatMessage(text));
    _emit();
  }

  /// 把 agent 事件灌进日志，内部维护"当前气泡"与工具步骤。
  void onEvent(AgentEvent event) {
    switch (event) {
      case AgentEventText():
        final assistant = _currentAssistant();
        assistant.text += event.text;
        _incomplete.add(assistant);
      case AgentEventToolUse():
        final assistant = _currentAssistant();
        assistant.steps.add(
              ChatStep(event.name, event.args, ChatStepStatus.running),
            );
        _incomplete.add(assistant);
      case AgentEventToolDone():
        _lastStep(event.name)?.status = ChatStepStatus.done;
        _lastStep(event.name)?.result = event.result;
      case AgentEventToolFailed():
        final s = _lastStep(event.name);
        s?.status = ChatStepStatus.failed;
        s?.error = event.message;
      case AgentEventResult():
        // 完整回复已通过增量块累计，这里只确保气泡存在；不要再追加一遍。
        // 顺带在结束时做一次输出清洗（流式阶段不洗，免得打字机跳动）。
        final assistant = _currentAssistant();
        if (cleanOutput) {
          assistant.text = AIOutputCleaner.clean(assistant.text);
        }
        // 整轮结束 —— 这个气泡才算完成，可以落盘。
        _incomplete.remove(assistant);
      case AgentEventError():
        _messages.add(ErrorChatMessage(event.message));
        // 前面没跑完的助手气泡留在 _incomplete 里：Error 是终态消息，
        // 半截回复仍属于流式中间态，不落盘。
    }
    _emit();
  }

  /// 记一条系统消息。
  void system(String text) {
    _messages.add(SystemChatMessage(text));
    _emit();
  }

  AssistantChatMessage _currentAssistant() {
    final last = _messages.lastOrNull;
    if (last is AssistantChatMessage) return last;
    final m = AssistantChatMessage();
    _messages.add(m);
    return m;
  }

  ChatStep? _lastStep(String toolName) {
    final a = _messages.lastWhere(
      (m) => m is AssistantChatMessage,
      orElse: () => AssistantChatMessage(),
    );
    if (a is! AssistantChatMessage) return null;
    for (var i = a.steps.length - 1; i >= 0; i--) {
      if (a.steps[i].toolName == toolName) return a.steps[i];
    }
    return null;
  }

  void _emit() {
    _controller.add(messages);
    final completed = completedMessages;
    if (!_sameMessages(_lastCompleted, completed)) {
      _lastCompleted = completed;
      _completedController.add(completed);
    }
  }

  /// 只看对象身份：已完成的消息本身不可变（流式中的可变气泡已被排除）。
  bool _sameMessages(List<ChatMessage> a, List<ChatMessage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void dispose() {
    _controller.close();
    _completedController.close();
  }
}
