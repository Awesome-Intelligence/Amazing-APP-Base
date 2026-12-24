import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

class _Parser implements CaptureParser {
  _Parser(this.intent);

  final CaptureIntent? intent;
  int calls = 0;

  @override
  Future<CaptureIntent?> parse(RawCapture input) async {
    calls++;
    return intent;
  }
}

void main() {
  final input = const RawCapture(text: '明天下午三点跟老王喝茶');

  group('CaptureResolver', () {
    test('本地解析成功就不走模型兜底', () async {
      final local = _Parser(const CaptureIntent(kind: 'todo'));
      final fallback = _Parser(const CaptureIntent(kind: 'todo', parsedBy: CaptureParserKind.model));
      final resolver = CaptureResolver(local: local, fallback: fallback);

      final intent = await resolver.resolve(input);
      expect(intent?.kind, 'todo');
      expect(local.calls, 1);
      expect(fallback.calls, 0);
    });

    test('本地解析不出来才轮到模型', () async {
      final local = _Parser(null);
      final fallback = _Parser(
        const CaptureIntent(kind: 'reminder', parsedBy: CaptureParserKind.model),
      );
      final resolver = CaptureResolver(local: local, fallback: fallback);

      final intent = await resolver.resolve(input);
      expect(intent?.kind, 'reminder');
      expect(intent?.parsedBy, CaptureParserKind.model);
      expect(local.calls, 1);
      expect(fallback.calls, 1);
    });

    test('没有兜底解析器时解析不出来就是 null', () async {
      final resolver = CaptureResolver(local: _Parser(null));
      expect(await resolver.resolve(input), isNull);
    });
  });

  group('CaptureIntent', () {
    test('kind 由 app 定义，底座不规定业务类型', () {
      const intent = CaptureIntent(
        kind: 'reminder',
        fields: {'title': '喝茶', 'at': '15:00'},
        sourceText: '明天下午三点跟老王喝茶',
      );
      expect(intent.kind, 'reminder');
      expect(intent.fields['title'], '喝茶');
      expect(intent.sourceText, '明天下午三点跟老王喝茶');
      expect(intent.confidence, 1);
    });
  });
}
