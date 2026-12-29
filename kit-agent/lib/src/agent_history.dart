import 'chat_log.dart';

/// 对话历史里一条消息的角色。
enum AgentTurnRole { user, assistant }

/// 发给模型的一条历史轮次（纯文本、跨 runtime、可落盘）。
///
/// 和 [ChatMessage] 分开：ChatMessage 是 UI/运行态（带流式步骤、工具调用），
/// 而历史只需要「谁说了什么」。默认本地 / 网关 / 假运行时都认这一种形状，
/// 下游从持久化恢复对话后也能直接转成它传给 `AgentSession.send(history: ...)`。
class AgentTurn {
  const AgentTurn.user(this.text) : role = AgentTurnRole.user;
  const AgentTurn.assistant(this.text) : role = AgentTurnRole.assistant;

  final AgentTurnRole role;
  final String text;

  Map<String, Object?> toJson() => {'role': role.name, 'text': text};

  @override
  bool operator ==(Object other) =>
      other is AgentTurn && other.role == role && other.text == text;

  @override
  int get hashCode => Object.hash(role, text);

  @override
  String toString() => 'AgentTurn(${role.name}: $text)';
}

/// 把对话日志里的消息转成模型可见的历史轮次。
///
/// 只保留用户与助手的文本：System / Error 是界面提示，不是模型说过的话；
/// 流式中的半截助手气泡由调用方用 `ChatLog.completedMessages` 排除。
/// 助手消息如果已经切了结构化块但文本为空，用块文本拼回（保持可追问）。
List<AgentTurn> chatHistoryTurns(Iterable<ChatMessage> messages) {
  final turns = <AgentTurn>[];
  for (final message in messages) {
    switch (message) {
      case UserChatMessage(:final text):
        turns.add(AgentTurn.user(text));
      case AssistantChatMessage(:final text):
        if (text.trim().isNotEmpty) turns.add(AgentTurn.assistant(text));
      case SystemChatMessage():
      case ErrorChatMessage():
        break;
    }
  }
  return normalizeAgentHistory(turns);
}

/// 清洗历史：去掉空文本与开头的助手消息（多数模型要求首条是用户），
/// 相邻同角色合并成一条，保证 user / assistant 交替。
List<AgentTurn> normalizeAgentHistory(Iterable<AgentTurn> turns) {
  final out = <AgentTurn>[];
  for (final turn in turns) {
    if (turn.text.trim().isEmpty) continue;
    // 首条必须是用户消息，前面孤立的助手消息无法成为有效上下文。
    if (out.isEmpty && turn.role != AgentTurnRole.user) continue;
    if (out.isNotEmpty && out.last.role == turn.role) {
      final prev = out.removeLast();
      final merged = '${prev.text}\n\n${turn.text}';
      out.add(
        turn.role == AgentTurnRole.user
            ? AgentTurn.user(merged)
            : AgentTurn.assistant(merged),
      );
      continue;
    }
    out.add(turn);
  }
  return out;
}
