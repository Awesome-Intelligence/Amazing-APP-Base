import 'dart:async';

import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  Future<void> flush() => Future<void>.delayed(const Duration(milliseconds: 5));

  group('ChatLog.completedMessages / completedStream', () {
    test('流式中间态不算完成，整轮结束才进已完成视图', () async {
      final log = ChatLog();
      final completedEvents = <List<ChatMessage>>[];
      final sub = log.completedStream.listen(completedEvents.add);

      log.user('今天有什么安排');
      await flush();
      expect(completedEvents, hasLength(1));

      log.onEvent(const AgentEventText('正在'));
      log.onEvent(const AgentEventText('查询'));
      await flush();
      expect(completedEvents, hasLength(1), reason: '流式增量不该触发 completedStream');
      expect(log.completedMessages.whereType<AssistantChatMessage>(), isEmpty);

      log.onEvent(const AgentEventResult('正在查询'));
      await flush();
      expect(completedEvents, hasLength(2));
      expect(
        (log.completedMessages.last as AssistantChatMessage).text,
        '正在查询',
      );

      // 新的一轮中途出错：半截助手气泡不落盘，Error 是终态要保留。
      log.user('再来一次');
      log.onEvent(const AgentEventText('半截'));
      await flush();
      log.onEvent(const AgentEventError('网络断了'));
      await flush();

      expect(log.completedMessages.whereType<ErrorChatMessage>(), hasLength(1));
      expect(
        log.completedMessages.whereType<AssistantChatMessage>().last.text,
        '正在查询',
        reason: '出错前没跑完的半截回复不算已完成',
      );

      await sub.cancel();
      log.dispose();
    });
  });

  group('ChatLogCodec', () {
    test('四种消息 + 助手工具步骤往返不丢字段', () {
      final assistant = AssistantChatMessage('好的')
        ..steps.add(
          ChatStep('delete_todo', {'id': '1', 'nested': {'a': true}}, ChatStepStatus.done)
            ..result = '已删除',
        )
        ..steps.add(
          ChatStep('add_todo', {'title': '周报'}, ChatStepStatus.failed)
            ..error = '用户拒绝',
        );
      final messages = <ChatMessage>[
        UserChatMessage('帮我删最后一个'),
        assistant,
        SystemChatMessage('已添加：周五交周报'),
        ErrorChatMessage('网络断了'),
      ];

      final raw = ChatLogCodec.encode(messages);
      final decoded = ChatLogCodec.decode(raw);

      expect(decoded, hasLength(4));
      expect((decoded[0] as UserChatMessage).text, '帮我删最后一个');

      final a = decoded[1] as AssistantChatMessage;
      expect(a.text, '好的');
      expect(a.steps, hasLength(2));
      expect(a.steps[0].toolName, 'delete_todo');
      expect(a.steps[0].args['nested'], {'a': true});
      expect(a.steps[0].status, ChatStepStatus.done);
      expect(a.steps[0].result, '已删除');
      expect(a.steps[1].toolName, 'add_todo');
      expect(a.steps[1].status, ChatStepStatus.failed);
      expect(a.steps[1].error, '用户拒绝');

      expect((decoded[2] as SystemChatMessage).text, '已添加：周五交周报');
      expect((decoded[3] as ErrorChatMessage).message, '网络断了');
    });

    test('默认只保留最近 200 条，可自定义上限', () {
      final messages = <ChatMessage>[
        for (var i = 0; i < 250; i++) UserChatMessage('m$i'),
      ];

      final decoded = ChatLogCodec.decode(ChatLogCodec.encode(messages));
      expect(decoded, hasLength(defaultChatHistoryLimit));
      expect((decoded.first as UserChatMessage).text, 'm50');
      expect((decoded.last as UserChatMessage).text, 'm249');

      final small = ChatLogCodec.encode(messages, maxMessages: 3);
      final trimmed = ChatLogCodec.decode(small, maxMessages: 3);
      expect(trimmed.map((m) => (m as UserChatMessage).text), ['m247', 'm248', 'm249']);

      // 磁盘上是旧上限，读的时候按更小的上限再截断。
      final reread = ChatLogCodec.decode(small, maxMessages: 2);
      expect(reread.map((m) => (m as UserChatMessage).text), ['m248', 'm249']);
    });

    test('损坏数据 / 版本不兼容 / 单条坏消息都能优雅降级', () {
      expect(ChatLogCodec.decode('不是 JSON'), isEmpty);
      expect(ChatLogCodec.decode('[]'), isEmpty);
      expect(ChatLogCodec.decode('{"version":999,"messages":[]}'), isEmpty);
      expect(ChatLogCodec.decode('{"version":1,"messages":"坏"}'), isEmpty);
      expect(ChatLogCodec.decode('{"version":1}'), isEmpty);

      // 坏条目跳过，好条目保留；不认识的字段/角色不炸。
      final mixed = ChatLogCodec.decode('''
        {
          "version": 1,
          "messages": [
            {"role": "user", "text": "好的一条"},
            {"role": "user"},
            {"role": "unknown", "text": "x"},
            42,
            {"role": "assistant", "text": "带坏步骤", "steps": [
              {"toolName": "ok", "args": {"a": 1}, "status": "done"},
              {"bad": true}
            ]}
          ]
        }
      ''');
      expect(mixed, hasLength(2));
      expect((mixed[0] as UserChatMessage).text, '好的一条');
      expect((mixed[1] as AssistantChatMessage).steps, hasLength(1));
    });
  });

  group('ChatLog 稳定 id 与块/标注字段', () {
    test('消息自动带唯一稳定 id，ChatLog 新建的每条都有', () {
      final log = ChatLog();
      log.user('问');
      log.onEvent(const AgentEventText('答'));
      log.onEvent(const AgentEventResult('答'));
      log.system('系统');
      final ids = log.messages.map((m) => m.id).toList();
      expect(ids.every((id) => id.isNotEmpty), isTrue);
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('块 / 标注 / 答案 / 扩展字段完整往返', () {
      final assistant = AssistantChatMessage.withId('回答正文', id: 'm-fixed-1')
        ..blocks.add(
          ChatBlock(
            id: 'b-1',
            type: 'heading',
            text: '标题',
            inlineStyles: const [
              ChatInlineStyleRange(start: 0, end: 2, style: 'bold'),
            ],
            extraFields: const {'futureBlockField': 42},
          ),
        )
        ..blocks.add(ChatBlock(id: 'b-2', text: '段落内容'))
        ..annotations.add(
          ChatAnnotation(
            id: 'a-1',
            blockId: 'b-2',
            start: 0,
            end: 2,
            quote: '段落',
            prefix: '',
            suffix: '内容',
            question: '这是什么？',
            answerId: 'ans-1',
            state: ChatAnnotationState.orphan,
            extraFields: const {'futureAnnotationField': 'keep'},
          ),
        )
        ..answers.add(
          ChatAnnotationAnswer(
            id: 'ans-1',
            text: '这是段落',
            extraFields: const {'futureAnswerField': true},
          ),
        )
        ..extraFields['futureMessageField'] = {'nested': [1, 2]};

      final raw = ChatLogCodec.encode([
        UserChatMessage('问题', id: 'm-fixed-0'),
        assistant,
      ]);
      final decoded = ChatLogCodec.decode(raw);

      expect(decoded, hasLength(2));
      final user = decoded[0] as UserChatMessage;
      expect(user.id, 'm-fixed-0');
      final a = decoded[1] as AssistantChatMessage;
      expect(a.id, 'm-fixed-1');
      expect(a.blocks, hasLength(2));
      expect(a.blocks[0].id, 'b-1');
      expect(a.blocks[0].type, 'heading');
      expect(a.blocks[0].text, '标题');
      expect(a.blocks[0].inlineStyles.single.style, 'bold');
      expect(a.blocks[0].extraFields['futureBlockField'], 42);
      expect(a.blocks[1].id, 'b-2');

      final ann = a.annotations.single;
      expect(ann.id, 'a-1');
      expect(ann.messageId, 'm-fixed-1', reason: '缺省按父消息 id 补齐');
      expect(ann.blockId, 'b-2');
      expect(ann.start, 0);
      expect(ann.end, 2);
      expect(ann.quote, '段落');
      expect(ann.suffix, '内容');
      expect(ann.question, '这是什么？');
      expect(ann.answerId, 'ans-1');
      expect(ann.state, ChatAnnotationState.orphan);
      expect(ann.extraFields['futureAnnotationField'], 'keep');

      expect(a.answers.single.id, 'ans-1');
      expect(a.answers.single.text, '这是段落');
      expect(a.answers.single.extraFields['futureAnswerField'], true);
      expect(a.extraFields['futureMessageField'], {'nested': [1, 2]});

      // 再编码 → 再解码，id 与字段仍然一致。
      final again = ChatLogCodec.decode(ChatLogCodec.encode(decoded));
      expect(again.map((m) => m.id), decoded.map((m) => m.id));
      expect((again[1] as AssistantChatMessage).blocks.first.id, 'b-1');
      expect((again[1] as AssistantChatMessage).annotations.single.id, 'a-1');
    });

    test('旧格式（无 id / blocks / annotations）能读：补生成 id、给默认空列表', () {
      const oldFormat = '''
        {
          "version": 1,
          "messages": [
            {"role": "user", "text": "旧问题"},
            {"role": "assistant", "text": "旧回答", "steps": [
              {"toolName": "echo", "args": {}, "status": "done"}
            ]}
          ]
        }
      ''';
      final decoded = ChatLogCodec.decode(oldFormat);
      expect(decoded, hasLength(2));
      expect(decoded[0].id, isNotEmpty);
      expect(decoded[1].id, isNotEmpty);
      expect(decoded[0].id, isNot(decoded[1].id));
      for (final message in decoded) {
        expect(message.blocks, isEmpty);
        expect(message.annotations, isEmpty);
        expect(message.answers, isEmpty);
        expect(message.extraFields, isEmpty);
      }
      expect((decoded[1] as AssistantChatMessage).text, '旧回答');
      expect((decoded[1] as AssistantChatMessage).steps, hasLength(1));

      // 旧文件读进来再写回去：id 稳定，下一次读不变。
      final reencoded = ChatLogCodec.encode(decoded);
      final reread = ChatLogCodec.decode(reencoded);
      expect(reread.map((m) => m.id), decoded.map((m) => m.id));
      expect((reread[1] as AssistantChatMessage).text, '旧回答');
    });

    test('重复或空 id 自动补生成，不产生冲突', () {
      const raw = '''
        {
          "version": 1,
          "messages": [
            {"role": "user", "text": "a", "id": "dup"},
            {"role": "user", "text": "b", "id": "dup"},
            {"role": "user", "text": "c", "id": ""},
            {"role": "user", "text": "d"}
          ]
        }
      ''';
      final decoded = ChatLogCodec.decode(raw);
      expect(decoded, hasLength(4));
      expect(decoded[0].id, 'dup');
      final ids = decoded.map((m) => m.id).toList();
      expect(ids.toSet(), hasLength(4));
    });

    test('坏块 / 坏标注跳过，好数据保留', () {
      const raw = '''
        {
          "version": 1,
          "messages": [
            {"role": "assistant", "text": "正文", "id": "m1",
             "blocks": [
               {"id": "ok", "type": "paragraph", "text": "好块"},
               {"type": "paragraph"},
               42
             ],
             "annotations": [
               {"id": "a1", "blockId": "ok", "start": 0, "end": 1, "quote": "好"},
               {"id": "bad", "start": 0},
               {"id": "a2", "blockId": "ok"},
               7
             ]
            }
          ]
        }
      ''';
      final decoded = ChatLogCodec.decode(raw);
      final a = decoded.single as AssistantChatMessage;
      expect(a.blocks.single.id, 'ok');
      expect(a.annotations.single.id, 'a1');
      expect(a.annotations.single.messageId, 'm1');
    });
  });

  group('ChatLogPersistence', () {
    test('只落盘已完成消息；System / Error 落盘，流式中间态不落盘', () async {
      String? stored;
      final log = ChatLog();
      final persistence = ChatLogPersistence(
        log: log,
        read: () async => stored,
        write: (content) async => stored = content,
      );
      await persistence.attach();

      log.user('第一条');
      await persistence.save();
      expect(
        (ChatLogCodec.decode(stored!).single as UserChatMessage).text,
        '第一条',
      );

      log.onEvent(const AgentEventText('回复'));
      await flush();
      expect(
        ChatLogCodec.decode(stored!).whereType<AssistantChatMessage>(),
        isEmpty,
        reason: '流式中间态不该写盘',
      );

      log.onEvent(const AgentEventResult('回复'));
      await persistence.save();
      expect(
        (ChatLogCodec.decode(stored!).last as AssistantChatMessage).text,
        '回复',
      );

      log.system('已添加：周五交周报');
      await flush();
      log.onEvent(const AgentEventError('网络断了'));
      await flush();

      final all = ChatLogCodec.decode(stored!);
      expect(
        all.whereType<SystemChatMessage>().single.text,
        '已添加：周五交周报',
      );
      expect(all.whereType<ErrorChatMessage>().single.message, '网络断了');

      await persistence.dispose();
      log.dispose();
    });

    test('消息变化自动落盘，不需要手动 save', () async {
      String? stored;
      final log = ChatLog();
      final persistence = ChatLogPersistence(
        log: log,
        read: () async => stored,
        write: (content) async => stored = content,
      );
      await persistence.attach();

      log.user('自动落盘');
      await flush();
      expect(stored, isNotNull);
      expect(
        (ChatLogCodec.decode(stored!).single as UserChatMessage).text,
        '自动落盘',
      );

      await persistence.dispose();
      log.dispose();
    });

    test('启动时恢复历史并截断到上限', () async {
      final stored = ChatLogCodec.encode([
        for (var i = 0; i < 5; i++) UserChatMessage('m$i'),
      ]);
      final log = ChatLog();
      final persistence = ChatLogPersistence(
        log: log,
        read: () async => stored,
        write: (_) async {},
        maxMessages: 3,
      );

      await persistence.attach();

      expect(log.messages.map((m) => (m as UserChatMessage).text), ['m2', 'm3', 'm4']);
      expect(log.completedMessages, hasLength(3));

      await persistence.dispose();
      log.dispose();
    });

    test('数据损坏 / 版本不兼容 / 读写抛异常：丢弃坏数据并正常启动', () async {
      for (final raw in ['{坏数据', '{"version":999,"messages":[{"role":"user","text":"旧"}]}']) {
        final log = ChatLog();
        final persistence = ChatLogPersistence(
          log: log,
          read: () async => raw,
          write: (_) async {},
        );

        await persistence.attach();
        expect(log.messages, isEmpty);

        // 坏数据丢弃后还能照常继续用。
        log.user('新消息');
        await persistence.save();
        expect(log.completedMessages, hasLength(1));

        await persistence.dispose();
        log.dispose();
      }

      final log = ChatLog();
      final persistence = ChatLogPersistence(
        log: log,
        read: () async => throw Exception('读失败'),
        write: (_) async => throw Exception('写失败'),
      );

      await persistence.attach();
      expect(log.messages, isEmpty);
      log.user('还能发');
      await persistence.save(); // 不应该抛

      await persistence.dispose();
      log.dispose();
    });

    test('dispose 会等排队中的写盘完成', () async {
      String? stored;
      final log = ChatLog();
      final persistence = ChatLogPersistence(
        log: log,
        read: () async => stored,
        write: (content) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          stored = content;
        },
      );
      await persistence.attach();

      log.user('落盘后立刻关闭');
      // 让 completedStream 的监听跑起来，写好任务排进队列
      await Future<void>.delayed(Duration.zero);
      await persistence.dispose();

      expect(stored, isNotNull);
      expect((ChatLogCodec.decode(stored!).single as UserChatMessage).text, '落盘后立刻关闭');

      log.dispose();
    });
  });
}
