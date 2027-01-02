/// 播客进度记忆模型（纯 Dart；持久化 IO 由 app 层接）。
///
/// 记录 `{docId, contentHash, sentenceIndex, updatedAt}`：
/// - 内容哈希一致 → 精确续播到记录的句；
/// - 内容哈希不匹配（文稿被改过）→ 回退到「最近段落起点」（把旧句号钳到
///   新文稿范围后取所在段落的第一句），避免跳到改乱的位置；
/// - 没有记录 / docId 不匹配 / 不合法的记录 → 从头（第 0 句）。
///
/// 落盘（SharedPreferences / 文件）由 app 层实现 [TtsProgressStore]；
/// 底座只给模型、编解码和校验回退逻辑。
library;

import 'tts_document.dart';

/// 一条朗读进度记录。
class TtsProgress {
  const TtsProgress({
    required this.docId,
    required this.contentHash,
    required this.sentenceIndex,
    required this.updatedAt,
  });

  final String docId;

  /// 录制时文档的 `TtsDocument.contentHash`。
  final String contentHash;

  /// 句子下标（0 起）。
  final int sentenceIndex;

  final DateTime updatedAt;

  /// 按文档与当前句生成一条进度（[sentenceIndex] 会钳到合法范围）。
  factory TtsProgress.capture(
    TtsDocument document, {
    required int sentenceIndex,
    DateTime? now,
  }) {
    final clamped = document.length == 0
        ? 0
        : sentenceIndex.clamp(0, document.length - 1);
    return TtsProgress(
      docId: document.id,
      contentHash: document.contentHash,
      sentenceIndex: clamped,
      updatedAt: now ?? DateTime.now().toUtc(),
    );
  }

  Map<String, Object?> toJson() => {
    'docId': docId,
    'contentHash': contentHash,
    'sentenceIndex': sentenceIndex,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  /// 宽容解析：字段缺失/类型不对/时间非法 → 返回 null（调用方当作没有进度）。
  static TtsProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final docId = raw['docId'];
    final hash = raw['contentHash'];
    final index = raw['sentenceIndex'];
    final updated = raw['updatedAt'];
    if (docId is! String || docId.isEmpty) return null;
    if (hash is! String || hash.isEmpty) return null;
    if (index is! num || index < 0 || index != index.toInt()) return null;
    final parsedTime = updated is String ? DateTime.tryParse(updated) : null;
    if (parsedTime == null) return null;
    return TtsProgress(
      docId: docId,
      contentHash: hash,
      sentenceIndex: index.toInt(),
      updatedAt: parsedTime.toUtc(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TtsProgress &&
      other.docId == docId &&
      other.contentHash == contentHash &&
      other.sentenceIndex == sentenceIndex &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(docId, contentHash, sentenceIndex, updatedAt);

  @override
  String toString() =>
      'TtsProgress($docId#$sentenceIndex hash:$contentHash @$updatedAt)';
}

/// 进度持久化接口（app 层实现：文件 / 设置存储 / 内存）。
abstract interface class TtsProgressStore {
  Future<TtsProgress?> load(String docId);

  Future<void> save(TtsProgress progress);

  Future<void> clear(String docId);
}

/// 测试 / 降级用内存实现。
class MemoryTtsProgressStore implements TtsProgressStore {
  final Map<String, TtsProgress> _items = <String, TtsProgress>{};

  @override
  Future<TtsProgress?> load(String docId) async => _items[docId];

  @override
  Future<void> save(TtsProgress progress) async {
    _items[progress.docId] = progress;
  }

  @override
  Future<void> clear(String docId) async {
    _items.remove(docId);
  }
}

/// 续播定位原因。
enum TtsResumeReason {
  /// 没有记录 / docId 不匹配 / 文档为空 → 从头。
  fresh,

  /// 内容哈希一致 → 精确续播到记录句。
  exactMatch,

  /// 内容哈希不一致 → 回退到最近段落起点。
  hashMismatchParagraph,

  /// 内容哈希一致但句号越界 → 钳到合法范围。
  indexClamped,
}

/// 解析后的续播目标。
class TtsResumeTarget {
  const TtsResumeTarget({required this.sentenceIndex, required this.reason});

  final int sentenceIndex;
  final TtsResumeReason reason;

  @override
  bool operator ==(Object other) =>
      other is TtsResumeTarget &&
      other.sentenceIndex == sentenceIndex &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(sentenceIndex, reason);

  @override
  String toString() => 'TtsResumeTarget($sentenceIndex, ${reason.name})';
}

/// 进度校验与回退逻辑（纯函数，方便单测）。
abstract final class TtsProgressResolver {
  static TtsResumeTarget resolve({
    required TtsProgress? progress,
    required TtsDocument document,
  }) {
    if (document.isEmpty) {
      return const TtsResumeTarget(
        sentenceIndex: 0,
        reason: TtsResumeReason.fresh,
      );
    }
    if (progress == null || progress.docId != document.id) {
      return const TtsResumeTarget(
        sentenceIndex: 0,
        reason: TtsResumeReason.fresh,
      );
    }
    final clamped = progress.sentenceIndex.clamp(0, document.length - 1);
    if (progress.contentHash != document.contentHash) {
      // 文稿改过：旧句号只保留「大概读到哪一段」的信息，回退到该段第一句。
      final paragraph = document.sentences[clamped].paragraphIndex;
      var target = clamped;
      while (target > 0 &&
          document.sentences[target - 1].paragraphIndex == paragraph) {
        target--;
      }
      return TtsResumeTarget(
        sentenceIndex: target,
        reason: TtsResumeReason.hashMismatchParagraph,
      );
    }
    if (clamped != progress.sentenceIndex) {
      return TtsResumeTarget(
        sentenceIndex: clamped,
        reason: TtsResumeReason.indexClamped,
      );
    }
    return TtsResumeTarget(
      sentenceIndex: clamped,
      reason: TtsResumeReason.exactMatch,
    );
  }
}
