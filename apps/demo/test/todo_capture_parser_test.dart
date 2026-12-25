import 'package:demo/capture/todo_capture_parser.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 本地捕获规则：时间 / 优先级 / 标签 / 标题提取。
///
/// 固定时钟 = 2026-12-25（周五）10:00，不依赖真实当前时间。
void main() {
  final now = DateTime(2026, 12, 25, 10);
  final parser = LocalTodoCaptureParser(now: () => now);

  Future<CaptureIntent> parse(String text) async =>
      (await parser.parse(RawCapture(text: text)))!;

  Future<({String title, DateTime? at, TodoPriority priority, List<String> tags})>
      fieldsOf(String text) async {
    final intent = await parse(text);
    final fields = intent.fields;
    final millis = fields['remindAt'] as int?;
    return (
      title: fields['title'] as String,
      at: millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis),
      priority: TodoPriority.values.firstWhere(
        (p) => p.name == fields['priority'],
      ),
      tags: (fields['tags'] as List).cast<String>(),
    );
  }

  group('日期', () {
    test('今天 / 明天 / 后天 / 大后天', () async {
      for (final entry in {
        '今天开会': DateTime(2026, 12, 25),
        '明天开会': DateTime(2026, 12, 26),
        '后天开会': DateTime(2026, 12, 27),
        '大后天开会': DateTime(2026, 12, 28),
      }.entries) {
        final f = await fieldsOf(entry.key);
        expect(f.at, entry.value, reason: entry.key);
        expect(f.title, '开会', reason: entry.key);
      }
    });

    test('周几：取下一个该星期几（当天也算下一周）', () async {
      expect((await fieldsOf('周一开会')).at, DateTime(2026, 12, 28));
      expect((await fieldsOf('周五开会')).at, DateTime(2027, 1, 1));
      expect((await fieldsOf('周日开会')).at, DateTime(2026, 12, 27));
    });

    test('X月X日：今年已过则明年', () async {
      expect((await fieldsOf('12月30日开会')).at, DateTime(2026, 12, 30));
      expect((await fieldsOf('1月1日开会')).at, DateTime(2027, 1, 1));
      expect((await fieldsOf('12月25日开会')).at, DateTime(2026, 12, 25));
    });

    test('X号：本月已过则下月', () async {
      expect((await fieldsOf('30号开会')).at, DateTime(2026, 12, 30));
      expect((await fieldsOf('20号开会')).at, DateTime(2027, 1, 20));
      expect((await fieldsOf('25号开会')).at, DateTime(2026, 12, 25));
    });
  });

  group('时刻', () {
    test('X点 / X点半 / X点X分', () async {
      expect((await fieldsOf('3点开会')).at, DateTime(2026, 12, 25, 3));
      expect((await fieldsOf('3点半开会')).at, DateTime(2026, 12, 25, 3, 30));
      expect((await fieldsOf('3点15分开会')).at, DateTime(2026, 12, 25, 3, 15));
    });

    test('上午 / 下午 / 晚上修饰', () async {
      expect((await fieldsOf('上午9点开会')).at, DateTime(2026, 12, 25, 9));
      expect((await fieldsOf('下午3点开会')).at, DateTime(2026, 12, 25, 15));
      expect((await fieldsOf('晚上8点开会')).at, DateTime(2026, 12, 25, 20));
    });

    test('相对时间：X分钟后 / X小时后', () async {
      expect((await fieldsOf('30分钟后开会')).at, DateTime(2026, 12, 25, 10, 30));
      expect((await fieldsOf('2小时后开会')).at, DateTime(2026, 12, 25, 12));
    });

    test('日期 + 时刻组合', () async {
      expect(
        (await fieldsOf('明天下午3点开会')).at,
        DateTime(2026, 12, 26, 15),
      );
    });
  });

  group('优先级 / 标签 / 标题', () {
    test('紧急 / 重要 / 尽快 → 高', () async {
      for (final word in ['紧急', '重要', '尽快']) {
        final f = await fieldsOf('$word 交周报');
        expect(f.priority, TodoPriority.high, reason: word);
        expect(f.title, '交周报', reason: word);
      }
    });

    test('不急 / 有空 → 低，其余默认中', () async {
      expect((await fieldsOf('不急 买牛奶')).priority, TodoPriority.low);
      expect((await fieldsOf('有空 买牛奶')).priority, TodoPriority.low);
      expect((await fieldsOf('买牛奶')).priority, TodoPriority.medium);
    });

    test('#词 提取为标签并从标题移除', () async {
      final f = await fieldsOf('#工作 #生活 交周报');
      expect(f.tags, ['工作', '生活']);
      expect(f.title, '交周报');
    });

    test('组合句：明天下午3点开会 #工作 紧急', () async {
      final f = await fieldsOf('明天下午3点开会 #工作 紧急');
      expect(f.title, '开会');
      expect(f.at, DateTime(2026, 12, 26, 15));
      expect(f.priority, TodoPriority.high);
      expect(f.tags, ['工作']);
    });

    test('纯标题降级：不调模型，原句当标题', () async {
      final intent = await parse('买牛奶');
      final f = await fieldsOf('买牛奶');
      expect(f.title, '买牛奶');
      expect(f.at, isNull);
      expect(f.priority, TodoPriority.medium);
      expect(f.tags, isEmpty);
      expect(intent.parsedBy, CaptureParserKind.local);
      expect(intent.fields['title'], '买牛奶');
    });

    test('只剩时间 / 标签时标题为空（交给 UI 提示不创建）', () async {
      expect((await fieldsOf('明天下午3点 #工作 紧急')).title, '');
      expect((await fieldsOf('#工作')).title, '');
    });
  });
}
