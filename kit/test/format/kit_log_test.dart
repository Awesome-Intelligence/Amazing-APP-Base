import 'package:kit/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(KitLog.reset);

  test('按通道输出，带级别与 tag', () {
    final records = <String>[];
    KitLog.sink = (level, tag, message) =>
        records.add('${level.name}/$tag: $message');
    KitLog.ai.info('模型调用开始');
    KitLog.storage.warning('校验失败');
    expect(records, ['info/AI: 模型调用开始', 'warning/Storage: 校验失败']);
    expect(KitLog.ai, same(KitLog.channel('AI')));
  });

  test('默认静默，不泄漏正文', () {
    expect(() => KitLog.app.debug('secret'), returnsNormally);
  });

  test('redact 把不可信文本压成单行短摘要', () {
    expect(KitLog.redact('a\n  b'), 'a b');
    final long = KitLog.redact('这是一段很长的对话正文' * 10, maxLength: 6);
    expect(long.startsWith('这是一段很长'), true);
    expect(long.contains('…('), true);
  });
}
