import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 进度记忆模型：{docId, contentHash, sentenceIndex, updatedAt} +
/// 内容哈希不匹配回退最近段落起点 / 开头 + JSON 容错 + 内存 store。
void main() {
  final now = DateTime.utc(2027, 1, 2, 8, 30);
  final doc = TtsDocument.fromText(
    id: 'ep-1',
    text: '第一段第一句。第一段第二句。\n第二段第一句。第二段第二句。\n第三段第一句。',
  );

  group('TtsProgress 编解码', () {
    test('capture 生成记录并钳制下标', () {
      final p = TtsProgress.capture(doc, sentenceIndex: 3, now: now);
      expect(p.docId, 'ep-1');
      expect(p.contentHash, doc.contentHash);
      expect(p.sentenceIndex, 3);
      expect(p.updatedAt, now);
      expect(
        TtsProgress.capture(doc, sentenceIndex: 99, now: now).sentenceIndex,
        doc.length - 1,
      );
      expect(
        TtsProgress.capture(doc, sentenceIndex: -5, now: now).sentenceIndex,
        0,
      );
    });

    test('JSON 往返与坏数据返回 null', () {
      final p = TtsProgress.capture(doc, sentenceIndex: 2, now: now);
      final decoded = TtsProgress.fromJson(p.toJson());
      expect(decoded, p);
      expect(decoded!.updatedAt.isUtc, isTrue);
      expect(TtsProgress.fromJson(null), isNull);
      expect(TtsProgress.fromJson({'docId': ''}), isNull);
      expect(
        TtsProgress.fromJson({
          'docId': 'x',
          'contentHash': 'h',
          'sentenceIndex': 1.5,
          'updatedAt': now.toIso8601String(),
        }),
        isNull,
      );
      expect(
        TtsProgress.fromJson({
          'docId': 'x',
          'contentHash': 'h',
          'sentenceIndex': 1,
          'updatedAt': 'not-a-date',
        }),
        isNull,
      );
    });
  });

  group('TtsProgressResolver 回退语义', () {
    test('没有记录 / docId 不匹配 → 从头（fresh）', () {
      expect(
        TtsProgressResolver.resolve(progress: null, document: doc),
        const TtsResumeTarget(
          sentenceIndex: 0,
          reason: TtsResumeReason.fresh,
        ),
      );
      final otherDoc = TtsProgress(
        docId: 'other',
        contentHash: doc.contentHash,
        sentenceIndex: 4,
        updatedAt: now,
      );
      expect(
        TtsProgressResolver.resolve(progress: otherDoc, document: doc),
        const TtsResumeTarget(
          sentenceIndex: 0,
          reason: TtsResumeReason.fresh,
        ),
      );
    });

    test('内容哈希一致 → 精确续播到记录句', () {
      final p = TtsProgress.capture(doc, sentenceIndex: 4, now: now);
      expect(
        TtsProgressResolver.resolve(progress: p, document: doc),
        const TtsResumeTarget(
          sentenceIndex: 4,
          reason: TtsResumeReason.exactMatch,
        ),
      );
    });

    test('内容哈希一致但句号越界 → 钳到末句（indexClamped）', () {
      final p = TtsProgress(
        docId: doc.id,
        contentHash: doc.contentHash,
        sentenceIndex: 500,
        updatedAt: now,
      );
      expect(
        TtsProgressResolver.resolve(progress: p, document: doc),
        TtsResumeTarget(
          sentenceIndex: doc.length - 1,
          reason: TtsResumeReason.indexClamped,
        ),
      );
    });

    test('内容哈希不匹配 → 回退到记录句所在段落的第一句', () {
      // 新文稿：段落分布同结构但文字变了（hash 不同）。
      final revised = TtsDocument.fromText(
        id: 'ep-1',
        text: '改过的第一段第一句。改过的第一段第二句。\n'
            '改过的第二段第一句。改过的第二段第二句。\n'
            '改过的第三段第一句。',
      );
      expect(revised.contentHash, isNot(doc.contentHash));
      // 旧记录读到第二段第二句（下标 3），新文里回退到第二段第一句（下标 2）。
      final p = TtsProgress.capture(doc, sentenceIndex: 3, now: now);
      expect(
        TtsProgressResolver.resolve(progress: p, document: revised),
        const TtsResumeTarget(
          sentenceIndex: 2,
          reason: TtsResumeReason.hashMismatchParagraph,
        ),
      );
      // 旧记录在第一段第二句（下标 1）→ 回退第一段第一句（0）。
      final p0 = TtsProgress.capture(doc, sentenceIndex: 1, now: now);
      expect(
        TtsProgressResolver.resolve(progress: p0, document: revised),
        const TtsResumeTarget(
          sentenceIndex: 0,
          reason: TtsResumeReason.hashMismatchParagraph,
        ),
      );
    });

    test('新文稿更短：越界旧句号先钳制再回退到所在段落起点', () {
      final shortDoc = TtsDocument.fromText(id: 'ep-1', text: '短一。短二。\n短三。');
      final p = TtsProgress(
        docId: 'ep-1',
        contentHash: 'stale',
        sentenceIndex: 99,
        updatedAt: now,
      );
      final target = TtsProgressResolver.resolve(
        progress: p,
        document: shortDoc,
      );
      expect(target.reason, TtsResumeReason.hashMismatchParagraph);
      // 钳到末句（段落 1 的第一句，下标 2）。
      expect(target.sentenceIndex, 2);
    });

    test('空文档 → fresh 0', () {
      final empty = TtsDocument.fromText(id: 'ep-1', text: '  ');
      final p = TtsProgress.capture(doc, sentenceIndex: 3, now: now);
      expect(
        TtsProgressResolver.resolve(progress: p, document: empty),
        const TtsResumeTarget(
          sentenceIndex: 0,
          reason: TtsResumeReason.fresh,
        ),
      );
    });
  });

  group('MemoryTtsProgressStore', () {
    test('save / load / clear', () async {
      final store = MemoryTtsProgressStore();
      expect(await store.load('a'), isNull);
      final p = TtsProgress.capture(doc, sentenceIndex: 1, now: now);
      await store.save(p);
      expect(await store.load('ep-1'), p);
      await store.clear('ep-1');
      expect(await store.load('ep-1'), isNull);
    });
  });
}
