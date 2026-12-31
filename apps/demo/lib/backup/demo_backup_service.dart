import 'dart:convert';

import 'package:kit/kit.dart';
import 'package:kit_membership/membership.dart' show Membership;

import '../demo_store.dart';
import '../platform/app_storage.dart';
import '../todo/todo_store.dart';

/// demo 的备份 appId —— 导入时拒绝别的 app 的备份文件。
const String demoBackupAppId = 'com.awesomeintelligence.basekit';

/// demo 的备份服务：把已落盘的数据域注册成 codec，底座只负责信封与校验。
///
/// 待办 / 通知走各自的业务 store（保留 id 与字段），设置 / 会员走业务回调
/// 让内存状态与磁盘一起更新；其余单文件后端按原样字符串保存。
BackupService createDemoBackupService({
  required DemoStore store,
  required AppStorage storage,
  Future<void> Function(String backupJson)? autoBackupSaver,
}) {
  return BackupService(
    appId: demoBackupAppId,
    autoBackupSaver: autoBackupSaver,
    codecs: [
      _FnBackupCodec(
        domain: 'todos',
        encodeFn: () async => [
          for (final todo in await store.todos.list())
            {
              // 未知字段 / 私有字段（`_` 前缀）原样透传，不因备份往返丢失。
              ...todo.extraFields,
              'id': todo.id,
              'title': todo.title,
              'done': todo.done,
              'remindAt': todo.remindAt?.millisecondsSinceEpoch,
              'priority': todo.priority.name,
              'tags': todo.tags,
            },
        ],
        decodeFn: _decodeTodos,
        applyFn: (decoded) => store.todos.replaceAll(decoded as List<Todo>),
      ),
      _FnBackupCodec(
        domain: 'notifications',
        encodeFn: () async => [
          for (final n in await store.notifications.list())
            {
              ...n.extraFields,
              'id': n.id,
              'title': n.title,
              'body': n.body,
              'createdAt': n.createdAt.millisecondsSinceEpoch,
              'read': n.read,
            },
        ],
        decodeFn: _decodeNotifications,
        applyFn: (decoded) => store.notifications
            .replaceAll(decoded as List<AppNotification>),
      ),
      _FnBackupCodec(
        domain: 'settings',
        encodeFn: () async => store.settings.toJson(),
        decodeFn: (payload) {
          if (payload is! Map) {
            throw const BackupFormatException('设置数据应为对象');
          }
          try {
            return AppSettings.fromJson(Map<String, dynamic>.from(payload));
          } catch (e) {
            throw BackupFormatException('设置数据损坏：$e');
          }
        },
        applyFn: (decoded) async {
          final settings = decoded! as AppSettings;
          store.updateSettings(settings);
          await storage.settings.write(jsonEncode(settings.toJson()));
        },
      ),
      _FnBackupCodec(
        domain: 'membership',
        encodeFn: () async => store.membership.current.toJson(),
        decodeFn: (payload) {
          if (payload is! Map) {
            throw const BackupFormatException('会员数据应为对象');
          }
          try {
            return Membership.fromJson(Map<String, dynamic>.from(payload));
          } catch (e) {
            throw BackupFormatException('会员数据损坏：$e');
          }
        },
        applyFn: (decoded) async {
          final membership = decoded! as Membership;
          await store.membership.activate(
            membership.planId,
            expiresAt: membership.expiresAt,
            verified: membership.verified,
          );
        },
      ),
      _rawJsonCodec(domain: 'membershipUsage', read: storage.membershipUsage.read, write: storage.membershipUsage.write),
      _rawJsonCodec(domain: 'reminders', read: storage.reminders.read, write: storage.reminders.write),
      _rawJsonCodec(domain: 'onboarding', read: storage.onboarding.read, write: storage.onboarding.write),
      _rawJsonCodec(domain: 'aiConsent', read: storage.aiConsent.read, write: storage.aiConsent.write),
      _rawJsonCodec(domain: 'chatHistory', read: storage.chatHistory.read, write: storage.chatHistory.write),
    ],
  );
}

class _FnBackupCodec extends BackupCodec {
  const _FnBackupCodec({
    required this.domain,
    required this.encodeFn,
    required this.decodeFn,
    required this.applyFn,
  });

  @override
  final String domain;
  final Future<Object?> Function() encodeFn;
  final Object? Function(Object? payload) decodeFn;
  final Future<void> Function(Object? decoded) applyFn;

  @override
  Future<Object?> encode() => encodeFn();

  @override
  Object? decode(Object? payload) => decodeFn(payload);

  @override
  Future<void> apply(Object? decoded) => applyFn(decoded);
}

/// 单文件后端（原样 JSON 字符串）的域：导入时只接受字符串 / null。
BackupCodec _rawJsonCodec({
  required String domain,
  required Future<String?> Function() read,
  required Future<void> Function(String?) write,
}) =>
    _FnBackupCodec(
      domain: domain,
      encodeFn: () async => await read(),
      decodeFn: (payload) {
        if (payload != null && payload is! String) {
          throw BackupFormatException('$domain 数据应为字符串');
        }
        if (payload is String && payload.trim().isNotEmpty) {
          try {
            jsonDecode(payload);
          } catch (e) {
            throw BackupFormatException('$domain 数据损坏：$e');
          }
        }
        return payload;
      },
      applyFn: (decoded) => write(decoded as String?),
    );

const Set<String> _knownTodoKeys = {
  'id',
  'title',
  'done',
  'remindAt',
  'priority',
  'tags',
};

const Set<String> _knownNotificationKeys = {
  'id',
  'title',
  'body',
  'createdAt',
  'read',
};

Map<String, dynamic> _extraFields(
  Map<String, dynamic> map,
  Set<String> knownKeys,
) => {
  for (final entry in map.entries)
    if (!knownKeys.contains(entry.key)) entry.key: entry.value,
};

List<Todo> _decodeTodos(Object? payload) {
  if (payload is! List) {
    throw const BackupFormatException('待办数据应为数组');
  }
  final result = <Todo>[];
  for (final item in payload) {
    if (item is! Map) {
      throw const BackupFormatException('待办条目应为对象');
    }
    final map = Map<String, dynamic>.from(item);
    final id = map['id'];
    final title = map['title'];
    if (id is! String || id.trim().isEmpty || title is! String) {
      throw const BackupFormatException('待办条目缺少 id 或 title');
    }
    final remindAt = map['remindAt'];
    if (remindAt != null && remindAt is! int) {
      throw const BackupFormatException('待办 remindAt 应为毫秒时间戳');
    }
    final done = map['done'];
    if (done != null && done is! bool) {
      throw const BackupFormatException('待办 done 应为布尔值');
    }
    final priority = TodoPriority.values.firstWhere(
      (p) => p.name == map['priority'],
      orElse: () => TodoPriority.medium,
    );
    final rawTags = map['tags'];
    if (rawTags != null && rawTags is! List) {
      throw const BackupFormatException('待办 tags 应为数组');
    }
    final tags = <String>[];
    if (rawTags is List) {
      for (final tag in rawTags) {
        if (tag is! String) {
          throw const BackupFormatException('待办标签应为字符串');
        }
        tags.add(tag);
      }
    }
    result.add(
      Todo(
        id,
        title,
        done: done as bool? ?? false,
        remindAt: remindAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(remindAt as int),
        priority: priority,
        tags: tags,
        extraFields: _extraFields(map, _knownTodoKeys),
      ),
    );
  }
  return result;
}

List<AppNotification> _decodeNotifications(Object? payload) {
  if (payload is! List) {
    throw const BackupFormatException('通知数据应为数组');
  }
  final result = <AppNotification>[];
  for (final item in payload) {
    if (item is! Map) {
      throw const BackupFormatException('通知条目应为对象');
    }
    final map = Map<String, dynamic>.from(item);
    final id = map['id'];
    final title = map['title'];
    final body = map['body'];
    final createdAt = map['createdAt'];
    final read = map['read'];
    if (id is! String || id.trim().isEmpty || title is! String) {
      throw const BackupFormatException('通知条目缺少 id 或 title');
    }
    if (body != null && body is! String) {
      throw const BackupFormatException('通知 body 应为字符串');
    }
    if (createdAt is! int) {
      throw const BackupFormatException('通知 createdAt 应为毫秒时间戳');
    }
    if (read != null && read is! bool) {
      throw const BackupFormatException('通知 read 应为布尔值');
    }
    result.add(
      AppNotification(
        id: id,
        title: title,
        body: body as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
        read: read as bool? ?? false,
        extraFields: _extraFields(map, _knownNotificationKeys),
      ),
    );
  }
  return result;
}
