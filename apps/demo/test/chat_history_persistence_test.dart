import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show MemoryStorageBackend;
import 'package:kit/kit_io.dart' show FileStorageBackend;
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// 聊天记录持久化：页面接线 + 文件后端两条链路。
void main() {
  testWidgets('聊天记录持久化：杀掉 app 重开后历史还在', (tester) async {
    // 共享同一个 backend 模拟「同一个磁盘」；每次 pumpDemoApp 是全新的
    // DemoStore / 页面 / ChatLog，等价于杀进程重开。
    final storage = MemoryStorageBackend();

    await pumpDemoApp(tester, chatStorage: storage, initialLocation: '/todo');
    await tester.pumpAndSettle();

    // 添加待办会写一条系统消息进 ChatLog（演示的聊天页唯一无网络写入口）。
    await tester.tap(find.text('添加待办'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(InputDialog),
        matching: find.byType(TextField),
      ),
      '交周报',
    );
    await tester.pump();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认')); // 捕获结果预览
    await tester.pumpAndSettle();
    expect(find.text('已添加：交周报'), findsOneWidget);

    // 等落盘的异步任务跑完 —— 历史已经真的写进 backend。
    await tester.pump(const Duration(milliseconds: 10));
    expect(storage.lastWritten, contains('已添加：交周报'));

    // 杀掉 app：整棵树拆掉（触发 dispose），再起一个全新实例。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpDemoApp(tester, chatStorage: storage, initialLocation: '/todo');
    await tester.pumpAndSettle();

    expect(find.text('已添加：交周报'), findsOneWidget);
  });

  test('FileStorageBackend：重启后文件里的历史能恢复', () async {
    final dir = await Directory.systemTemp.createTemp('demo_chat_history_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final backend = FileStorageBackend(
      '${dir.path}${Platform.pathSeparator}chat-history.json',
    );

    // 第一次运行：写两条消息落盘。
    final firstLog = ChatLog();
    final firstPersistence = ChatLogPersistence(
      log: firstLog,
      read: backend.read,
      write: backend.write,
    );
    await firstPersistence.attach();
    firstLog.user('你好');
    firstLog.system('已添加：周五交周报');
    await firstPersistence.save();
    await firstPersistence.dispose();
    firstLog.dispose();

    // 第二次运行：全新的 ChatLog 从同一个文件恢复。
    final secondLog = ChatLog();
    final secondPersistence = ChatLogPersistence(
      log: secondLog,
      read: backend.read,
      write: backend.write,
    );
    await secondPersistence.attach();

    expect(secondLog.messages, hasLength(2));
    expect((secondLog.messages.first as UserChatMessage).text, '你好');
    expect((secondLog.messages.last as SystemChatMessage).text, '已添加：周五交周报');

    await secondPersistence.dispose();
    secondLog.dispose();
  });
}
