import 'package:kit/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MarkdownPlainText', () {
    test('反复剥行首块级标记', () {
      expect(MarkdownPlainText.stripLine('> - [ ] 买牛奶'), '买牛奶');
      expect(MarkdownPlainText.stripLine('### 1. 标题'), '标题');
      expect(MarkdownPlainText.stripLine('  * 项目'), '项目');
    });

    test('行内标记去壳，图片去掉，Wiki 链接取显示名', () {
      expect(
        MarkdownPlainText.stripLine('**重要** ~~旧~~ `code` [链接](https://a)'),
        '重要 旧 code 链接',
      );
      expect(MarkdownPlainText.stripLine('![图](a.png) 正文'), '正文');
      expect(
        MarkdownPlainText.stripLine('[[goals/abc|完成马拉松]]'),
        '完成马拉松',
      );
      expect(MarkdownPlainText.stripLine('[[contacts/xyz]]'), 'xyz');
    });

    test('斜体不误伤 snake_case 与乘号', () {
      expect(MarkdownPlainText.stripLine('my_var_name'), 'my_var_name');
      expect(MarkdownPlainText.stripLine('a*b*c'), 'a*b*c');
      expect(MarkdownPlainText.stripLine('*强调* 文本'), '强调 文本');
    });

    test('整段去壳保留换行，截断前先去壳不会露标记', () {
      const raw = '# 标题\n- **重要内容**';
      expect(MarkdownPlainText.plain(raw), '标题\n重要内容');
      final preview = MarkdownPlainText.stripLine('- **重要内容**');
      expect(preview.substring(0, 4), '重要内容');
    });
  });
}
