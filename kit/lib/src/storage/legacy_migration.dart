import 'dart:convert';

import 'data_format.dart';
import 'storage_backend.dart';
import 'stored_entity.dart';

/// 迁移标记文件自己的格式版本。
const int migrationMarkerFormatVersion = 1;

/// 一次性迁移落下的标记（存在 [StorageBackend] 里，通常是 `migration-marker.json`）。
///
/// 标记写成功后，下一次启动直接跳过迁移（幂等、一次性）。旧库删除不归迁移管：
/// 约定是**旧库保留不删**，标记里也记 `legacyLeftIntact: true` 便于审计。
class MigrationMarker {
  const MigrationMarker({
    required this.id,
    required this.version,
    required this.migratedAt,
    required this.entityCount,
  });

  /// 迁移任务标识（例如 `todos-md-to-json`）。
  final String id;

  /// 该任务已完成的迁移版本；>= 请求版本即视为已完成。
  final int version;

  final DateTime migratedAt;

  /// 本次导出的实体数。
  final int entityCount;

  Map<String, Object?> toJson() => {
    'formatVersion': migrationMarkerFormatVersion,
    'id': id,
    'version': version,
    'migratedAt': migratedAt.toUtc().toIso8601String(),
    'entityCount': entityCount,
    'legacyLeftIntact': true,
  };

  /// 解析标记；损坏 / 缺字段 / 版本不认识返回 null（按「尚未迁移」处理，幂等重跑）。
  static MigrationMarker? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(normalizeDataText(raw));
      if (decoded is! Map) return null;
      final map = Map<String, Object?>.from(decoded);
      if (map['formatVersion'] != migrationMarkerFormatVersion) return null;
      final id = map['id'];
      final version = map['version'];
      final migratedAtRaw = map['migratedAt'];
      final entityCount = map['entityCount'];
      final migratedAt = migratedAtRaw is String
          ? DateTime.tryParse(migratedAtRaw)
          : null;
      if (id is! String || id.isEmpty) return null;
      if (version is! int || version < 1) return null;
      if (migratedAt == null) return null;
      if (entityCount is! int || entityCount < 0) return null;
      return MigrationMarker(
        id: id,
        version: version,
        migratedAt: migratedAt,
        entityCount: entityCount,
      );
    } catch (_) {
      return null;
    }
  }
}

/// [LegacyDataMigration.runOnce] 的结果。
class MigrationResult {
  const MigrationResult({
    required this.migrated,
    required this.entityCount,
    this.marker,
  });

  /// 本次是否真的执行了迁移（false = 标记显示已完成，跳过）。
  final bool migrated;

  /// 本次导出的实体数（跳过时为 0）。
  final int entityCount;

  final MigrationMarker? marker;
}

/// 旧版本数据的一次性导出迁移。
///
/// 用法：把旧库读出函数和新库写入函数交给 [runOnce]；它负责判断标记、逐条导出、
/// 最后写标记。**旧库不删**：调用方只读旧库，迁移完成后旧文件 / 旧目录原样保留。
class LegacyDataMigration {
  LegacyDataMigration({
    required this.markerBackend,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// 标记存储（单文件后端）。
  final StorageBackend markerBackend;

  final DateTime Function() _now;

  Future<MigrationMarker?> readMarker() async =>
      MigrationMarker.tryParse(await markerBackend.read());

  /// 一次性导出：同 [id] 且已有版本 >= [version] 的标记时跳过；
  /// 否则调用 [exportLegacy] 读出旧库全部实体、逐条 [importCurrent] 写进新库，
  /// 最后写标记。任何一步抛异常都不会写标记（下次可重试）。
  Future<MigrationResult> runOnce({
    required String id,
    required int version,
    required Future<List<StoredEntity>> Function() exportLegacy,
    required Future<void> Function(StoredEntity entity) importCurrent,
  }) async {
    if (version < 1) {
      throw ArgumentError.value(version, 'version', '迁移版本必须 >= 1');
    }
    final existing = await readMarker();
    if (existing != null && existing.id == id && existing.version >= version) {
      return MigrationResult(
        migrated: false,
        entityCount: 0,
        marker: existing,
      );
    }
    final legacy = await exportLegacy();
    for (final entity in legacy) {
      await importCurrent(entity);
    }
    final marker = MigrationMarker(
      id: id,
      version: version,
      migratedAt: _now(),
      entityCount: legacy.length,
    );
    await markerBackend.write(jsonEncode(marker.toJson()));
    return MigrationResult(
      migrated: true,
      entityCount: legacy.length,
      marker: marker,
    );
  }
}
