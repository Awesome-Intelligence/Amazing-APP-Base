import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_io.dart';

/// E2 数据格式跨端契约往返测试：
/// CRLF / BOM / 转义、未知字段保留透传、私有字段（`_` 前缀）忽略不丢、
/// 旧版本迁移一次性导出 + 留标记 + 旧库不删、恢复前自动备份。
void main() {
  group('文本规范化与私有字段前缀', () {
    test('BOM 与 CRLF / CR 读入统一成 LF', () {
      expect(normalizeDataText('﻿a\r\nb\rc\n'), 'a\nb\nc\n');
      expect(normalizeDataText('plain'), 'plain');
    });

    test('私有字段统一 _ 前缀；业务视图去掉私有字段但保留未知字段', () {
      expect(privateFieldPrefix, '_');
      expect(isPrivateField('_flutterOnly'), isTrue);
      expect(isPrivateField('futureField'), isFalse);
      final fields = <String, dynamic>{
        'title': 'x',
        'futureField': 42,
        '_local': 'keep',
      };
      expect(fields.withoutPrivateFields(), {'title': 'x', 'futureField': 42});
      expect(fields.isPrivateFieldKey('_local'), isTrue);
    });

    test('mergePreservingUnknownFields 保留未知/私有字段并覆盖本端字段', () {
      final merged = mergePreservingUnknownFields(
        existing: {
          'title': '旧',
          'futureField': [1, 2],
          '_otherEnd': 'keep',
        },
        managedKeys: {'title'},
        managedValues: {'title': '新'},
      );
      expect(merged, {
        'futureField': [1, 2],
        '_otherEnd': 'keep',
        'title': '新',
      });
    });
  });

  group('MarkdownCodec 往返', () {
    const codec = MarkdownCodec();

    test('转义：反斜杠 / 引号 / 换行 / 回车 / CRLF 字符串保真', () {
      const tricky = 'line1\r\nline2\nline3\r"quoted" \\ end';
      final entity = StoredEntity(
        id: 'e1',
        fields: {
          'tricky': tricky,
          'nested': {
            'a': [1, true, null, 'x'],
          },
          'futureField': {'from': 'newer-version'},
          '_privateNote': '另一端不应理解但必须保留',
        },
        body: 'body with 中文 与 "引号"',
      );
      final raw = codec.encode(entity);
      final decoded = codec.decode('e1', raw)!;
      expect(decoded.fields['tricky'], tricky);
      expect(decoded.fields['nested'], {
        'a': [1, true, null, 'x'],
      });
      expect(decoded.fields['futureField'], {'from': 'newer-version'});
      expect(decoded.fields['_privateNote'], '另一端不应理解但必须保留');
      expect(decoded.body, entity.body);
    });

    test('CRLF + BOM 输入可读，写回无 BOM 且只有 LF', () {
      const crlf =
          '﻿---\r\n'
          'title: "来自 Windows"\r\n'
          'futureField: 7\r\n'
          '_privateKey: "keep"\r\n'
          '---\r\n'
          '第一行\r\n第二行';
      final decoded = codec.decode('w1', crlf)!;
      expect(decoded.fields['title'], '来自 Windows');
      expect(decoded.fields['futureField'], 7);
      expect(decoded.fields['_privateKey'], 'keep');
      expect(decoded.body, '第一行\n第二行');

      final written = codec.encode(decoded);
      expect(written.startsWith('﻿'), isFalse);
      expect(written.contains('\r'), isFalse);
      // 未知字段 / 私有字段穿过 decode → encode → decode 仍不丢
      final again = codec.decode('w1', written)!;
      expect(again.fields['futureField'], 7);
      expect(again.fields['_privateKey'], 'keep');
    });
  });

  group('JsonCodec 往返', () {
    const codec = JsonCodec();

    test('CRLF + BOM 可读，未知/私有字段保留', () {
      const raw =
          '﻿{\r\n'
          '  "id": "j1",\r\n'
          '  "fields": {"title": "x", "futureField": {"k": 1}, "_private": "p"},\r\n'
          '  "body": "b"\r\n'
          '}';
      final e = codec.decode('j1', raw)!;
      expect(e.fields['title'], 'x');
      expect(e.fields['futureField'], {'k': 1});
      expect(e.fields['_private'], 'p');
      expect(e.body, 'b');

      final again = codec.decode('j1', codec.encode(e))!;
      expect(again.fields['futureField'], {'k': 1});
      expect(again.fields['_private'], 'p');
    });
  });

  group('备份信封：未知字段 / 私有字段 / BOM / CRLF', () {
    test('未知顶层字段、未知数据域、私有字段原样保留', () {
      const raw =
          '﻿{\r\n'
          '  "formatVersion": 1,\r\n'
          '  "exportedAt": "2026-12-29T00:00:00.000Z",\r\n'
          '  "appId": "test.app",\r\n'
          '  "futureTopLevel": {"x": 1},\r\n'
          '  "_privateEnvelope": "keep",\r\n'
          '  "domains": {"todos": [{"id": "t1", "title": "x", "_private": 1}], "futureDomain": {"a": 2}}\r\n'
          '}';
      final env = BackupEnvelope.fromJson(jsonDecode(normalizeDataText(raw)));
      expect(env.extra['futureTopLevel'], {'x': 1});
      expect(env.extra['_privateEnvelope'], 'keep');
      expect(env.domains['futureDomain'], {'a': 2});

      final back = env.toJson();
      expect(back['futureTopLevel'], {'x': 1});
      expect(back['_privateEnvelope'], 'keep');
      expect(back['domains'], env.domains);
      expect((back['domains'] as Map)['todos'], [
        {'id': 't1', 'title': 'x', '_private': 1},
      ]);
    });
  });

  group('BackupService 恢复前自动备份', () {
    final fixedNow = DateTime.utc(2026, 12, 29, 10);

    test('restore 前自动导出当前数据：内存快照 + saver 回调，均在 apply 之前', () async {
      final codec = _StringCodec('todos', '旧数据');
      final saved = <String>[];
      final service = BackupService(
        appId: 'test.app',
        codecs: [codec],
        now: () => fixedNow,
        autoBackupSaver: (json) async => saved.add(json),
      );
      final incoming = await service.exportJson();
      final incomingJson = jsonDecode(incoming) as Map<String, dynamic>;
      incomingJson['domains'] = {'todos': '新数据'};

      codec.value = '旧数据';
      await service.restoreJson(jsonEncode(incomingJson));

      expect(codec.value, '新数据');
      // 备份内容必须来自覆盖前的旧状态
      expect(service.lastAutoBackupJson, isNotNull);
      final savedJson = jsonDecode(saved.single) as Map<String, dynamic>;
      expect((savedJson['domains'] as Map)['todos'], '旧数据');
      expect(service.lastAutoBackupJson, saved.single);
      // 保存动作先于 apply（applyCalls 在 restore 后为 1，不依赖时序；用 saver 记录即可）
      expect(saved, hasLength(1));
    });

    test('自动备份失败时中止恢复，现有数据不动', () async {
      final codec = _StringCodec('todos', '保留');
      final service = BackupService(
        appId: 'test.app',
        codecs: [codec],
        now: () => fixedNow,
        autoBackupSaver: (_) async => throw StateError('磁盘满了'),
      );
      final incoming =
          jsonDecode(await service.exportJson()) as Map<String, dynamic>;
      incoming['domains'] = {'todos': '不应写入'};

      await expectLater(
        () => service.restoreJson(jsonEncode(incoming)),
        throwsA(isA<StateError>()),
      );
      expect(codec.value, '保留');
      expect(codec.applyCalls, 0);
    });

    test('解析带 BOM / CRLF 的备份文件', () async {
      final codec = _StringCodec('todos', 'v');
      final service = BackupService(
        appId: 'test.app',
        codecs: [codec],
        now: () => fixedNow,
      );
      final raw = await service.exportJson();
      final crlfBom = '﻿${raw.replaceAll('\n', '\r\n')}';
      final snapshot = await service.parse(crlfBom);
      expect(snapshot.decodedDomains['todos'], 'v');
    });
  });

  group('旧版本迁移：一次性导出 + 留标记 + 旧库不删', () {
    test('runOnce 导出旧库、写标记、保留旧库；再次调用跳过', () async {
      final legacy = MemoryEntityStore(const MarkdownCodec());
      await legacy.write(
        'todos',
        const StoredEntity(
          id: 'old-1',
          fields: {'title': '旧待办', '_oldPrivate': 'keep', 'futureField': 3},
        ),
      );
      await legacy.write(
        'todos',
        const StoredEntity(id: 'old-2', fields: {'title': '旧待办 2'}),
      );
      final current = MemoryEntityStore(const JsonCodec());
      final markerBackend = MemoryStorageBackend();
      final migration = LegacyDataMigration(
        markerBackend: markerBackend,
        now: () => DateTime.utc(2026, 12, 29, 12),
      );

      Future<MigrationResult> run() => migration.runOnce(
        id: 'todos-md-to-json',
        version: 1,
        exportLegacy: () => legacy.loadAll('todos'),
        importCurrent: (entity) => current.write('todos', entity),
      );

      final first = await run();
      expect(first.migrated, isTrue);
      expect(first.entityCount, 2);
      expect(first.marker!.id, 'todos-md-to-json');
      expect(first.marker!.version, 1);
      expect(first.marker!.entityCount, 2);
      final markerJson = jsonDecode(markerBackend.lastWritten!) as Map;
      expect(markerJson['legacyLeftIntact'], isTrue);

      final migrated = await current.read('todos', 'old-1');
      expect(migrated!.fields['title'], '旧待办');
      expect(migrated.fields['_oldPrivate'], 'keep');
      expect(migrated.fields['futureField'], 3);
      // 旧库不删：旧实体仍在
      expect(await legacy.listIds('todos'), ['old-1', 'old-2']);

      // 一次性：第二次直接跳过
      final second = await run();
      expect(second.migrated, isFalse);
      expect(second.entityCount, 0);
      expect(second.marker!.version, 1);
    });

    test('损坏标记按未迁移处理（幂等重跑）', () async {
      final markerBackend = MemoryStorageBackend();
      await markerBackend.write('{坏标记');
      final migration = LegacyDataMigration(markerBackend: markerBackend);
      final result = await migration.runOnce(
        id: 'todos-md-to-json',
        version: 1,
        exportLegacy: () async => const [],
        importCurrent: (_) async {},
      );
      expect(result.migrated, isTrue);
      expect(await migration.readMarker(), isNotNull);
    });

    test('FileEntityStore：旧 .md 一次性迁到 .json，旧文件保留', () async {
      final dir = await Directory.systemTemp.createTemp('kit_legacy_mig_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final oldStore = FileEntityStore(dir.path, const MarkdownCodec());
      await oldStore.write(
        'todos',
        const StoredEntity(
          id: 'legacy-1',
          fields: {'title': '旧版', '_old': 'keep', 'futureField': 1},
        ),
      );
      final legacyFile = File('${dir.path}/todos/legacy-1.md');
      expect(legacyFile.existsSync(), isTrue);

      final newStore = FileEntityStore(dir.path, const JsonCodec());
      final markerFile = File('${dir.path}/migration-marker.json');
      final migration = LegacyDataMigration(
        markerBackend: _FileMarkerBackend(markerFile),
      );

      final result = await migration.runOnce(
        id: 'todos-md-to-json',
        version: 1,
        exportLegacy: () =>
            newStore.readLegacyEntities('todos', const MarkdownCodec()),
        importCurrent: (entity) => newStore.write('todos', entity),
      );
      expect(result.migrated, isTrue);
      expect(result.entityCount, 1);
      expect(legacyFile.existsSync(), isTrue, reason: '旧库不删');
      expect(File('${dir.path}/todos/legacy-1.json').existsSync(), isTrue);
      expect(markerFile.existsSync(), isTrue);
      expect(await migration.readMarker(), isNotNull);

      final read = await newStore.read('todos', 'legacy-1');
      expect(read!.fields['_old'], 'keep');
      expect(read.fields['futureField'], 1);

      final again = await migration.runOnce(
        id: 'todos-md-to-json',
        version: 1,
        exportLegacy: () async {
          fail('已有标记不应再读旧库');
        },
        importCurrent: (_) async {},
      );
      expect(again.migrated, isFalse);
    });
  });
}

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

/// 测试用文件标记后端（kit_io 有 FileStorageBackend，这里直接用同名接口避免额外依赖）。
class _FileMarkerBackend implements StorageBackend {
  _FileMarkerBackend(this.file);

  final File file;

  @override
  Future<String?> read() async =>
      await file.exists() ? await file.readAsString() : null;

  @override
  Future<void> write(String? content) async {
    await file.parent.create(recursive: true);
    await file.writeAsString(content ?? '');
  }
}
