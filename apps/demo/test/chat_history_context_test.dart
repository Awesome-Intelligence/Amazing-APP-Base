import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show MemoryStorageBackend;
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// 多轮对话：demo 聊天页把之前的消息当 history 传给 session，追问看得到前文。
void main() {
  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(ComposerField),
        matching: find.byType(TextField),
      ),
      text,
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
  }

  testWidgets('第二轮发送带上第一轮的用户问题与助手回复', (tester) async {
    final backend = MemoryStorageBackend();
    await backend.write('{"aiConsentGiven": true}');
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime(
      replies: const [FakeReply.text('第一轮回答'), FakeReply.text('第二轮回答')],
    );

    await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );

    await send(tester, '第一轮问题');
    await send(tester, '第二轮追问');

    expect(runtime.inputs, ['第一轮问题', '第二轮追问']);
    expect(runtime.sentHistories[0], isEmpty);
    expect(runtime.sentHistories[1], [
      const AgentTurn.user('第一轮问题'),
      const AgentTurn.assistant('第一轮回答'),
    ]);
  });
}
