import 'dart:convert';

import 'package:dart_agent_core/dart_agent_core.dart' as dac;
import 'package:dio/dio.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

class _RecordingClient extends dac.LLMClient {
  _RecordingClient(this.replies);

  final List<String> replies;
  final List<List<dac.LLMMessage>> calls = [];
  int _i = 0;

  @override
  Future<dac.ModelMessage> generate(
    List<dac.LLMMessage> messages, {
    List<dac.Tool>? tools,
    dac.ToolChoice? toolChoice,
    required dac.ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    calls.add(List<dac.LLMMessage>.of(messages));
    return dac.ModelMessage(
      model: modelConfig.model,
      stopReason: 'end_turn',
      textOutput: replies[_i++],
    );
  }

  @override
  Future<Stream<dac.StreamingMessage>> stream(
    List<dac.LLMMessage> messages, {
    List<dac.Tool>? tools,
    dac.ToolChoice? toolChoice,
    required dac.ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    calls.add(List<dac.LLMMessage>.of(messages));
    final reply = dac.ModelMessage(
      model: modelConfig.model,
      stopReason: 'end_turn',
      textOutput: replies[_i++],
    );
    return Stream.value(dac.StreamingMessage(modelMessage: reply));
  }
}

/// 把发给模型的 messages 压成「role:文本」列表，忽略系统提示。
List<String> _summarize(List<dac.LLMMessage> messages) => [
      for (final m in messages)
        if (m is dac.UserMessage)
          'user:${m.contents.whereType<dac.TextPart>().map((p) => p.text).join()}'
        else if (m is dac.ModelMessage)
          'assistant:${m.textOutput ?? ''}',
    ];

SkillDefinition _skill() => const SkillDefinition(
      id: 't',
      name: 't',
      description: 't',
      systemPrompt: 't',
      model: 'fake-model',
      tools: [],
    );

void main() {
  group('chatHistoryTurns / normalizeAgentHistory', () {
    test('只保留用户与助手文本，过滤 System / Error', () {
      final turns = chatHistoryTurns([
        UserChatMessage('你好'),
        AssistantChatMessage('在的'),
        SystemChatMessage('已添加'),
        ErrorChatMessage('网络断了'),
        UserChatMessage('再问一句'),
      ]);
      expect(turns, [
        const AgentTurn.user('你好'),
        const AgentTurn.assistant('在的'),
        const AgentTurn.user('再问一句'),
      ]);
    });

    test('去掉开头孤立助手、合并相邻同角色、跳过空文本', () {
      final turns = normalizeAgentHistory([
        const AgentTurn.assistant('旧回复'),
        const AgentTurn.user('一'),
        const AgentTurn.user('二'),
        const AgentTurn.assistant(''),
        const AgentTurn.assistant('答'),
      ]);
      expect(turns, [
        const AgentTurn.user('一\n\n二'),
        const AgentTurn.assistant('答'),
      ]);
    });
  });

  group('AgentSession.send history', () {
    test('DartAgentRuntime：旧调用方式仍可用，第二轮自动带上一轮上下文', () async {
      final client = _RecordingClient(['第一轮回复', '第二轮回复']);
      final runtime = DartAgentRuntime(apiKey: 'test', client: client);
      final session = runtime.session(_skill());

      // 旧调用方式：不传 history。
      final first = await session.send('第一轮问题').toList();
      expect((first.whereType<AgentEventResult>().single).text, '第一轮回复');

      final second = await session.send('第二轮追问').toList();
      expect((second.whereType<AgentEventResult>().single).text, '第二轮回复');

      expect(client.calls, hasLength(2));
      expect(_summarize(client.calls[0]), ['user:第一轮问题']);
      expect(_summarize(client.calls[1]), [
        'user:第一轮问题',
        'assistant:第一轮回复',
        'user:第二轮追问',
      ]);
    });

    test('DartAgentRuntime：显式 history（重启恢复）覆盖本轮上下文', () async {
      final client = _RecordingClient(['续上']);
      final runtime = DartAgentRuntime(apiKey: 'test', client: client);
      final session = runtime.session(_skill());

      await session.send(
        '继续',
        history: const [
          AgentTurn.user('磁盘里的旧问题'),
          AgentTurn.assistant('磁盘里的旧回答'),
        ],
      ).toList();

      expect(_summarize(client.calls.single), [
        'user:磁盘里的旧问题',
        'assistant:磁盘里的旧回答',
        'user:继续',
      ]);
    });

    test('FakeAgentRuntime：记录每轮生效历史，旧调用不破', () async {
      final runtime = FakeAgentRuntime(
        replies: const [FakeReply.text('一'), FakeReply.text('二')],
      );
      final session = runtime.session(_skill());

      await session.send('a').toList();
      await session.send('b').toList();

      expect(runtime.inputs, ['a', 'b']);
      expect(runtime.sentHistories[0], isEmpty);
      expect(runtime.sentHistories[1], [
        const AgentTurn.user('a'),
        const AgentTurn.assistant('一'),
      ]);
    });

    test('gatewayInvokeBody：带 history 时按 role/text 序列化', () {
      final body = gatewayInvokeBody(
        input: '现在',
        sessionId: 's-1',
        history: const [
          AgentTurn.user('之前'),
          AgentTurn.assistant('回答'),
        ],
      );
      expect(body['input'], '现在');
      expect(body['sessionId'], 's-1');
      expect(body['history'], [
        {'role': 'user', 'text': '之前'},
        {'role': 'assistant', 'text': '回答'},
      ]);
      expect(
        gatewayInvokeBody(input: 'x')['history'],
        isNull,
        reason: '没有历史就不发字段',
      );
    });

    test('backend 协议：思路上 history 是 {role,text} 数组（与 Dart 序列化一致）', () {
      // 纯数据对齐：Dart 侧 toJson 产物应能 jsonEncode / decode 往返。
      const turn = AgentTurn.user('你好');
      expect(jsonDecode(jsonEncode(turn.toJson())), {'role': 'user', 'text': '你好'});
    });
  });
}
