import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show MemoryStorageBackend;
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// AI 同意门：同意 / 拒绝 / 已同意三条路径。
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

  testWidgets('首次使用：弹同意弹窗，同意后调模型、扣额度、选择落盘', (tester) async {
    final backend = MemoryStorageBackend();
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime();

    await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    await send(tester, '记一下周五交周报');

    expect(find.text('使用 AI 前请确认'), findsOneWidget);
    expect(find.textContaining('发送给 AI 服务'), findsOneWidget);
    expect(runtime.inputs, isEmpty, reason: '同意前不能把内容发给模型');

    await tester.tap(find.text('同意'));
    await tester.pumpAndSettle();

    expect(runtime.inputs, ['记一下周五交周报']);
    expect(find.textContaining('演示模式'), findsWidgets);
    expect(find.textContaining('剩 2 次'), findsOneWidget, reason: '同意后才扣额度');

    await consent.flush();
    expect(backend.lastWritten, contains('"aiConsentGiven":true'));

    // 重新创建控制器读同一份磁盘 = 重启后记住选择。
    final restarted = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(restarted.dispose);
    await restarted.load();
    expect(restarted.hasConsented, isTrue);
  });

  testWidgets('拒绝：不调模型、不扣额度，其余功能照常', (tester) async {
    final backend = MemoryStorageBackend();
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime();

    await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    await send(tester, '记一下周五交周报');

    expect(find.text('使用 AI 前请确认'), findsOneWidget);
    await tester.tap(find.text('拒绝'));
    await tester.pumpAndSettle();

    expect(runtime.inputs, isEmpty, reason: '拒绝后 AI 功能不可用');
    expect(find.textContaining('剩 3 次'), findsOneWidget, reason: '拒绝不该扣额度');
    expect(find.text('需要同意后才能使用 AI 功能'), findsOneWidget);

    await consent.flush();
    expect(backend.lastWritten, contains('"aiConsentGiven":false'));

    // 其余功能正常：手动添加待办仍可用。
    await tester.tap(find.text('添加待办'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(InputDialog),
        matching: find.byType(TextField),
      ),
      '手动待办',
    );
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    // 捕获管线先弹识别结果预览，确认后才创建。
    expect(find.text('确认识别结果'), findsOneWidget);
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('手动待办'), findsOneWidget);
    expect(find.text('已添加：手动待办'), findsOneWidget);
  });

  testWidgets('已同意（落盘记住）：不弹窗直接可用', (tester) async {
    final backend = MemoryStorageBackend();
    await backend.write('{"aiConsentGiven": true}');
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime();

    await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    await send(tester, '今天有什么安排');

    expect(find.text('使用 AI 前请确认'), findsNothing);
    expect(runtime.inputs, ['今天有什么安排']);
    expect(find.textContaining('剩 2 次'), findsOneWidget);
  });

  testWidgets('同意记录文件损坏：当作没同意，重新弹窗', (tester) async {
    final backend = MemoryStorageBackend();
    await backend.write('{坏数据');
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime();

    await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    await send(tester, '你好');

    expect(find.text('使用 AI 前请确认'), findsOneWidget);
    expect(runtime.inputs, isEmpty);
    await tester.tap(find.text('拒绝'));
    await tester.pumpAndSettle();
  });
}
