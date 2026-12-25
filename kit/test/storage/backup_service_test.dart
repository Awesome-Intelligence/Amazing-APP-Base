import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 测试用数据域：把当前值当 payload，decode 要求是字符串。
class _StringCodec extends BackupCodec {
  _StringCodec(this.domain, this.value);

  @override
  final String domain;
  String value;

  int applyCalls = 0;

  @override
  Future<Object?> encode() async => value;

  @override
  Object? decode(Object? payload) {
    if (payload is! String) {
      throw const BackupFormatException('应为字符串');
    }
    return payload;
  }

  @override
  Future<void> apply(Object? decoded) async {
    applyCalls++;
    value = decoded! as String;
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 25, 10);

  BackupService serviceOf(List<BackupCodec> codecs) => BackupService(
        appId: 'test.app',
        codecs: codecs,
        now: () => fixedNow,
      );

  group('备份信封', () {
    test('导出 → 解析 → 恢复往返，信封字段齐全', () async {
      final todos = _StringCodec('todos', 'buy milk');
      final settings = _StringCodec('settings', '{"theme":"mono"}');
      final service = serviceOf([todos, settings]);

      final raw = await service.exportJson();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      expect(json['formatVersion'], currentBackupFormatVersion);
      expect(json['exportedAt'], '2026-12-25T10:00:00.000Z');
      expect(json['appId'], 'test.app');
      expect(json['domains'], {
        'todos': 'buy milk',
        'settings': '{"theme":"mono"}',
      });

      // 解析只校验，不写数据。
      final snapshot = await service.parse(raw);
      expect(todos.applyCalls, 0);
      expect(snapshot.exportedAt, fixedNow);
      expect(snapshot.decodedDomains['todos'], 'buy milk');

      todos.value = 'changed';
      settings.value = '{}';
      await service.restore(snapshot);
      expect(todos.value, 'buy milk');
      expect(settings.value, '{"theme":"mono"}');
      expect(todos.applyCalls, 1);
    });

    test('版本不兼容拒绝：不 parse 也不覆盖现有数据', () async {
      final codec = _StringCodec('todos', 'existing');
      final service = serviceOf([codec]);
      final raw = await service.exportJson();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      json['formatVersion'] = 99;

      await expectLater(
        () => service.parse(jsonEncode(json)),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.message,
            'message',
            contains('99'),
          ),
        ),
      );
      expect(codec.value, 'existing');
      expect(codec.applyCalls, 0);
    });

    test('appId 不匹配拒绝', () async {
      final codec = _StringCodec('todos', 'existing');
      final service = serviceOf([codec]);
      final raw = await service.exportJson();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      json['appId'] = 'other.app';
      await expectLater(
        () => service.parse(jsonEncode(json)),
        throwsA(isA<BackupFormatException>()),
      );
      expect(codec.value, 'existing');
    });

    test('损坏文件明确报错且不覆盖现有数据', () async {
      final todos = _StringCodec('todos', 'existing');
      final notes = _StringCodec('notes', 'keep');
      final service = serviceOf([todos, notes]);

      // 1) 根本不是 JSON
      await expectLater(
        () => service.restoreJson('{坏数据'),
        throwsA(isA<BackupFormatException>()),
      );
      // 2) 合法信封但某个域 payload 损坏 —— 另一个域也不能被写
      final raw = await service.exportJson();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      (json['domains'] as Map<String, dynamic>)['notes'] = 123;
      await expectLater(
        () => service.restoreJson(jsonEncode(json)),
        throwsA(isA<BackupFormatException>()),
      );
      expect(todos.value, 'existing');
      expect(notes.value, 'keep');
      expect(todos.applyCalls, 0);
      expect(notes.applyCalls, 0);
    });

    test('缺少必需信封字段报错', () async {
      final service = serviceOf([_StringCodec('todos', 'x')]);
      for (final raw in [
        '[]',
        '{}',
        '{"formatVersion":1,"appId":"test.app","domains":{}}',
        '{"formatVersion":1,"exportedAt":"2026-12-25T10:00:00.000Z","appId":"test.app"}',
      ]) {
        await expectLater(
          () => service.parse(raw),
          throwsA(isA<BackupFormatException>()),
          reason: raw,
        );
      }
    });
  });
}
