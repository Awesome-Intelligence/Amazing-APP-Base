import 'dart:convert';

import 'package:demo/backup/demo_backup_service.dart';
import 'package:demo/demo_membership.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit_membership/membership.dart' as mship;

/// E2 数据格式跨端契约（demo 侧）：
/// 未知字段 / 私有字段经业务写回与备份往返不丢；恢复前自动备份落盘。
DemoStore _storeOf(AppStorage storage) => DemoStore(
  onboarding: StorageBackedOnboardingStore(storage.onboarding),
  notifications: NotificationStore(storage.notifications),
  todos: TodoStore(storage.todos),
  membershipManager: mship.MembershipManager(
    catalog: demoPlanCatalog,
    store: mship.MembershipStore(storage.membership),
    usage: mship.UsageTracker(storage.membershipUsage),
    productCatalog: demoProductCatalog,
    platform: demoStorePlatform,
  ),
);

void main() {
  group('TodoStore 未知字段 / 私有字段透传', () {
    test('完成 / 改期 / 删除后撤销 都保留未知字段与 _ 私有字段', () async {
      final storage = AppStorage.memory();
      final store = TodoStore(storage.todos);
      await storage.todos.write(
        'todos',
        const StoredEntity(
          id: 't1',
          fields: {
            'title': '原待办',
            'done': false,
            'futureField': {
              'nested': [1, 2],
            },
            '_otherEndPrivate': 'keep-me',
          },
        ),
      );

      final listed = (await store.list()).single;
      expect(listed.extraFields['futureField'], {
        'nested': [1, 2],
      });
      expect(listed.extraFields['_otherEndPrivate'], 'keep-me');

      await store.complete('t1');
      var raw = (await storage.todos.read('todos', 't1'))!;
      expect(raw.fields['done'], true);
      expect(raw.fields['futureField'], {
        'nested': [1, 2],
      });
      expect(raw.fields['_otherEndPrivate'], 'keep-me');

      await store.reschedule('t1', DateTime(2026, 12, 30, 9));
      raw = (await storage.todos.read('todos', 't1'))!;
      expect(
        raw.fields['remindAt'],
        DateTime(2026, 12, 30, 9).millisecondsSinceEpoch,
      );
      expect(raw.fields['futureField'], {
        'nested': [1, 2],
      });
      expect(raw.fields['_otherEndPrivate'], 'keep-me');

      final removed = await store.remove('t1');
      expect(await storage.todos.read('todos', 't1'), isNull);
      expect(removed.undoToken, isNotNull);
      await store.undo.undo(removed.undoToken!);
      raw = (await storage.todos.read('todos', 't1'))!;
      expect(raw.fields['title'], '原待办');
      expect(raw.fields['futureField'], {
        'nested': [1, 2],
      });
      expect(raw.fields['_otherEndPrivate'], 'keep-me');
    });
  });

  group('demo 备份：未知/私有字段透传 + 恢复前自动备份', () {
    test('导出 → 解析 → 恢复往返保留未知/私有字段；恢复前自动备份旧数据', () async {
      final source = AppStorage.memory();
      final sourceStore = _storeOf(source);
      await sourceStore.todos.add('带扩展字段');
      final todoId = (await sourceStore.todos.list()).single.id;
      // 模拟另一端 / 未来版本写入的未知字段与私有字段
      final originalTodo = (await source.todos.read('todos', todoId))!;
      await source.todos.write(
        'todos',
        originalTodo.copyWith(
          fields: {
            ...originalTodo.fields,
            'futureTodoField': 42,
            '_flutterPrivate': {'remindAt': 123},
          },
        ),
      );
      final n = await sourceStore.notifications.add(title: '通知', body: '内容');
      final originalNotif = (await source.notifications.read(
        'notifications',
        n.id,
      ))!;
      await source.notifications.write(
        'notifications',
        originalNotif.copyWith(
          fields: {
            ...originalNotif.fields,
            'futureNotifField': 'x',
            '_otherPrivate': true,
          },
        ),
      );

      final backup = createDemoBackupService(
        store: sourceStore,
        storage: source,
      );
      final raw = await backup.exportJson();

      final target = AppStorage.memory();
      final targetStore = _storeOf(target);
      await targetStore.todos.add('旧数据（恢复前应被自动备份）');
      final targetBackup = createDemoBackupService(
        store: targetStore,
        storage: target,
        autoBackupSaver: (json) => target.preRestoreBackup!.write(json),
      );

      final snapshot = await targetBackup.parse(raw);
      await targetBackup.restore(snapshot);

      // 恢复前自动备份：内存快照 + 落盘后端里存的是覆盖前的旧数据
      expect(targetBackup.lastAutoBackupJson, isNotNull);
      final autoBackup = jsonDecode(
        (await target.preRestoreBackup!.read())!,
      ) as Map<String, dynamic>;
      final autoTodos = (autoBackup['domains'] as Map)['todos'] as List;
      expect(autoTodos.single['title'], '旧数据（恢复前应被自动备份）');

      // 往返后未知字段 / 私有字段都还在
      final restoredTodo = (await targetStore.todos.list()).single;
      expect(restoredTodo.title, '带扩展字段');
      expect(restoredTodo.extraFields['futureTodoField'], 42);
      expect(restoredTodo.extraFields['_flutterPrivate'], {'remindAt': 123});

      final restoredNotif = (await targetStore.notifications.list()).single;
      expect(restoredNotif.extraFields['futureNotifField'], 'x');
      expect(restoredNotif.extraFields['_otherPrivate'], true);
    });
  });

  group('跨端 JSON 文本规范化', () {
    test('带 BOM / CRLF 的备份文件可被 demo 备份服务解析', () async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add('窗口写出的待办');
      final backup = createDemoBackupService(store: store, storage: storage);
      final raw = await backup.exportJson();
      final crlfBom = '﻿${raw.replaceAll('\n', '\r\n')}';
      final snapshot = await backup.parse(crlfBom);
      expect(snapshot.decodedDomains['todos'], isNotNull);
    });
  });
}
