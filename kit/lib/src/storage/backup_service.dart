import 'dart:convert';

import 'data_format.dart';

/// 备份信封当前的格式版本。结构改动时递增，解析端据此拒绝未知版本。
const int currentBackupFormatVersion = 1;

/// 备份文件解析 / 校验失败。
///
/// 坏文件必须明确报错，不能被当成空备份覆盖现有数据。
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// 版本化 JSON 信封：底座只认识信封，不认识各数据域的业务字段。
///
/// ```json
/// {
///   "formatVersion": 1,
///   "exportedAt": "2026-12-25T10:00:00.000Z",
///   "appId": "com.example.app",
///   "domains": { "todos": [...], "settings": {...} }
/// }
/// ```
class BackupEnvelope {
  const BackupEnvelope({
    required this.formatVersion,
    required this.exportedAt,
    required this.appId,
    required this.domains,
    this.extra = const {},
  });

  /// 已知顶层键；其余顶层键收进 [extra] 原样透传（未知字段保留）。
  static const Set<String> knownKeys = {
    'formatVersion',
    'exportedAt',
    'appId',
    'domains',
  };

  final int formatVersion;
  final DateTime exportedAt;
  final String appId;

  /// 数据域名 → 由 app 注册的 codec 产出的 payload（必须是 JSON 可编码值）。
  final Map<String, Object?> domains;

  /// 信封里本端不认识的顶层字段（含私有字段 `_` 前缀）—— 解析后原样保留，
  /// 再次导出时不丢。
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => {
    ...extra,
    'formatVersion': formatVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'appId': appId,
    'domains': domains,
  };

  factory BackupEnvelope.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const BackupFormatException('备份内容不是 JSON 对象');
    }
    final map = Map<String, Object?>.from(raw);

    final version = map['formatVersion'];
    if (version is! int) {
      throw const BackupFormatException('缺少 formatVersion 或类型不正确');
    }

    final exportedAtRaw = map['exportedAt'];
    final exportedAt =
        exportedAtRaw is String ? DateTime.tryParse(exportedAtRaw) : null;
    if (exportedAt == null) {
      throw const BackupFormatException('缺少 exportedAt 或时间格式不正确');
    }

    final appId = map['appId'];
    if (appId is! String || appId.trim().isEmpty) {
      throw const BackupFormatException('缺少 appId');
    }

    final domainsRaw = map['domains'];
    if (domainsRaw is! Map) {
      throw const BackupFormatException('domains 不是 JSON 对象');
    }

    final extra = <String, Object?>{
      for (final entry in map.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    };
    return BackupEnvelope(
      formatVersion: version,
      exportedAt: exportedAt,
      appId: appId,
      domains: Map<String, Object?>.from(domainsRaw),
      extra: extra,
    );
  }
}

/// 一个数据域的备份编解码器 —— 由 app 注册。
///
/// `encode` 产出 JSON 可编码的 payload；`decode` 只做**校验 / 解析**（坏数据抛
/// [BackupFormatException]），`apply` 才真正写回数据。拆成两步是为了保证：
/// 全部域校验通过后才开始覆盖现有数据。
abstract class BackupCodec {
  const BackupCodec();

  /// 域名（如 `todos` / `settings`），信封里按它索引。
  String get domain;

  /// 导出当前数据域。
  Future<Object?> encode();

  /// 把信封里的 payload 解析成待写入形态；损坏时抛 [BackupFormatException]。
  Object? decode(Object? payload);

  /// 把已校验的数据写回当前 app。
  Future<void> apply(Object? decoded);
}

/// 校验通过、尚未写回的备份快照。
class BackupSnapshot {
  const BackupSnapshot({
    required this.envelope,
    required this.decodedDomains,
  });

  final BackupEnvelope envelope;

  /// 域名 → [BackupCodec.decode] 的产物；只包含信封里出现且已注册的域。
  final Map<String, Object?> decodedDomains;

  DateTime get exportedAt => envelope.exportedAt;
  int get formatVersion => envelope.formatVersion;
  String get appId => envelope.appId;
}

/// 通用备份服务：版本化信封 + app 注册的 codec，底座不认识业务字段。
///
/// 导入分两步：[parse] 做版本 / appId / 全部数据域校验，[restore] 才写回。
/// 坏文件在 [parse] 阶段抛 [BackupFormatException]，现有数据一点不动。
class BackupService {
  BackupService({
    required this.appId,
    required List<BackupCodec> codecs,
    DateTime Function()? now,
    this.autoBackupSaver,
  })  : codecs = List.unmodifiable(codecs),
        _now = now ?? DateTime.now {
    final seen = <String>{};
    for (final codec in this.codecs) {
      if (!seen.add(codec.domain)) {
        throw ArgumentError('重复注册的数据域：${codec.domain}');
      }
    }
  }

  final String appId;
  final List<BackupCodec> codecs;
  final DateTime Function() _now;

  /// 恢复前自动备份的落盘回调：参数是当前数据导出出的完整备份 JSON。
  /// 回调抛异常时恢复会中止，不会覆盖现有数据；为 null 时仍会保留
  /// [lastAutoBackupJson]（内存快照）。
  final Future<void> Function(String backupJson)? autoBackupSaver;

  /// 最近一次恢复前自动备份的内容（当前数据的完整信封 JSON）。
  String? lastAutoBackupJson;

  int get formatVersion => currentBackupFormatVersion;

  /// 导出为格式化 JSON 字符串。
  Future<String> exportJson() async {
    final domains = <String, Object?>{};
    for (final codec in codecs) {
      domains[codec.domain] = await codec.encode();
    }
    final envelope = BackupEnvelope(
      formatVersion: formatVersion,
      exportedAt: _now(),
      appId: appId,
      domains: domains,
    );
    return const JsonEncoder.withIndent('  ').convert(envelope.toJson());
  }

  /// 校验并解析备份文件；不写任何数据。
  Future<BackupSnapshot> parse(String raw) async {
    Object? json;
    try {
      json = jsonDecode(normalizeDataText(raw));
    } on FormatException catch (e) {
      throw BackupFormatException('JSON 解析失败：${e.message}');
    }

    final envelope = BackupEnvelope.fromJson(json);
    if (envelope.formatVersion != formatVersion) {
      throw BackupFormatException(
        '不支持的备份格式版本：${envelope.formatVersion}（当前支持 $formatVersion）',
      );
    }
    if (envelope.appId != appId) {
      throw BackupFormatException('备份来自其他应用：${envelope.appId}');
    }

    final decoded = <String, Object?>{};
    for (final codec in codecs) {
      if (!envelope.domains.containsKey(codec.domain)) continue;
      try {
        decoded[codec.domain] = codec.decode(envelope.domains[codec.domain]);
      } on BackupFormatException {
        rethrow;
      } catch (e) {
        throw BackupFormatException('数据域「${codec.domain}」损坏：$e');
      }
    }
    return BackupSnapshot(envelope: envelope, decodedDomains: decoded);
  }

  /// 把已校验的快照写回。调用前应由用户确认覆盖。
  ///
  /// 写回前先自动导出当前数据做一次备份（[lastAutoBackupJson] + [autoBackupSaver]）；
  /// 备份失败会中止恢复，现有数据一点不动。
  Future<void> restore(BackupSnapshot snapshot) async {
    await _autoBackupBeforeRestore();
    for (final codec in codecs) {
      if (!snapshot.decodedDomains.containsKey(codec.domain)) continue;
      await codec.apply(snapshot.decodedDomains[codec.domain]);
    }
  }

  Future<void> _autoBackupBeforeRestore() async {
    final backupJson = await exportJson();
    lastAutoBackupJson = backupJson;
    final saver = autoBackupSaver;
    if (saver != null) await saver(backupJson);
  }

  /// 一步完成校验 + 写回；校验失败不会触发任何 [apply]。
  Future<BackupSnapshot> restoreJson(String raw) async {
    final snapshot = await parse(raw);
    await restore(snapshot);
    return snapshot;
  }
}
