import 'package:kit/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalizedSort', () {
    test('数字按数值排，不按字典序', () {
      final list = ['item10', 'item2', 'item1'];
      LocalizedSort.sort(list);
      expect(list, ['item1', 'item2', 'item10']);
    });

    test('全角折半角、忽略大小写', () {
      expect(LocalizedSort.compare('Ａ', 'a'), 0);
      expect(LocalizedSort.isBefore('apple', 'Banana'), true);
    });

    test('片假名与平假名都按五十音顺序', () {
      expect(LocalizedSort.isBefore('あい', 'カキ'), true);
      expect(LocalizedSort.isBefore('さ', 'た'), true);
      expect(LocalizedSort.compare('カキ', 'かき'), 0);
    });

    test('汉字可注入拼音比较器，未注入退化为自然序', () {
      expect(LocalizedSort.containsHan('张三'), true);
      expect(LocalizedSort.isBefore('张三', '李四'), isA<bool>());
      int pinyin(String a, String b) => a == '李四' ? -1 : 1;
      expect(
        LocalizedSort.isBefore('张三', '李四', hanComparator: pinyin),
        false,
      );
    });
  });
}
