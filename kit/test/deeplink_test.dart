import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('AppDeepLink', () {
    test('生成与解析同源，中文标签正确百分号编码', () {
      final link = AppDeepLink('tag', ['重要 目标']);
      final uri = link.toUri();
      expect(uri, startsWith('trace://tag/'));
      expect(AppDeepLink.parse(uri), link);
      expect(AppDeepLink.parse(uri)?.segments, ['重要 目标']);
    });

    test('从应用内路径生成深链', () {
      final link = AppDeepLink.fromPath('/todo');
      expect(link, const AppDeepLink('todo'));
      expect(link?.toUri(), 'trace://todo');
      expect(AppDeepLink.fromPath('/'), isNull);
    });

    test('拒绝错误 scheme、空 host 与路径穿越', () {
      expect(AppDeepLink.parse('https://example.com/todo'), isNull);
      expect(AppDeepLink.parse('trace://'), isNull);
      expect(AppDeepLink.parse('trace://todo/../secret'), isNull);
      expect(AppDeepLink.parse('trace://todo/./a'), isNull);
      expect(AppDeepLink.parse('not a uri'), isNull);
    });

    test('大小写归一化与相等性', () {
      expect(AppDeepLink.parse('TRACE://TODO'), const AppDeepLink('todo'));
      expect(
        const AppDeepLink('goal', ['abc']),
        isNot(const AppDeepLink('goal', ['abd'])),
      );
    });
  });
}
