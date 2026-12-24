/// 本地化排序 —— 比直接 `String.compareTo` 更符合人眼预期。
///
/// 直接按 Unicode 码点排，中文名和带数字的名字会看起来乱序。这里做三件事：
/// - 全角 ASCII / 全角空格折成半角，忽略大小写；
/// - 连续数字按**数值**比较（`item2` 排在 `item10` 前面）；
/// - 日文假名统一到平假名后按五十音顺序排（平/片假名的 Unicode 码位本身就是五十音序）。
///
/// 汉字拼音排序没有纯 Dart 标准库支持（Dart 不内置 ICU collator），
/// 所以留了 [hanComparator] 注入点：宿主可接平台侧的系统比较器做拼音 / 注音排序；
/// 未注入时退化为自然序，至少不会比码点排序更差。
class LocalizedSort {
  const LocalizedSort();

  /// 比较两个名字。
  ///
  /// [hanComparator] 只在任一侧含中日韩汉字时调用；传 null 则用自然序。
  static int compare(
    String lhs,
    String rhs, {
    int Function(String, String)? hanComparator,
  }) {
    if (containsKana(lhs) || containsKana(rhs)) {
      return _compareNatural(_foldKana(lhs), _foldKana(rhs));
    }
    if (containsHan(lhs) || containsHan(rhs)) {
      if (hanComparator != null) return hanComparator(lhs, rhs);
      return _compareNatural(_fold(lhs), _fold(rhs));
    }
    return _compareNatural(_fold(lhs), _fold(rhs));
  }

  /// [lhs] 是否排在 [rhs] 前面。
  static bool isBefore(
    String lhs,
    String rhs, {
    int Function(String, String)? hanComparator,
  }) =>
      compare(lhs, rhs, hanComparator: hanComparator) < 0;

  /// 就地排序一份名字列表。
  static void sort(
    List<String> list, {
    int Function(String, String)? hanComparator,
  }) {
    list.sort((a, b) => compare(a, b, hanComparator: hanComparator));
  }

  /// 是否含汉字（CJK 统一表意文字基本区 + 扩展 A）。
  static bool containsHan(String s) => s.runes.any((cp) =>
      (cp >= 0x4E00 && cp <= 0x9FFF) || (cp >= 0x3400 && cp <= 0x4DBF));

  /// 是否含日文假名（平假名 / 片假名）。
  static bool containsKana(String s) => s.runes.any((cp) =>
      (cp >= 0x3040 && cp <= 0x309F) || (cp >= 0x30A0 && cp <= 0x30FF));

  /// 全角 ASCII 与全角空格折半角，其余原样。
  static String _fold(String s) {
    final buffer = StringBuffer();
    for (final cp in s.runes) {
      if (cp == 0x3000) {
        buffer.writeCharCode(0x20);
      } else if (cp >= 0xFF01 && cp <= 0xFF5E) {
        buffer.writeCharCode(cp - 0xFEE0);
      } else {
        buffer.writeCharCode(cp);
      }
    }
    return buffer.toString().toLowerCase();
  }

  /// 片假名折成平假名（码位差 0x60，平/片假名各自都是五十音序）。
  static String _foldKana(String s) {
    final buffer = StringBuffer();
    for (final cp in s.runes) {
      if (cp >= 0x30A1 && cp <= 0x30F6) {
        buffer.writeCharCode(cp - 0x60);
      } else {
        buffer.writeCharCode(cp);
      }
    }
    return _fold(buffer.toString());
  }

  /// 自然序：数字段按数值比较，其余按码位比较。
  static int _compareNatural(String a, String b) {
    var i = 0;
    var j = 0;
    while (i < a.length && j < b.length) {
      final ca = a.codeUnitAt(i);
      final cb = b.codeUnitAt(j);
      final da = ca >= 48 && ca <= 57;
      final db = cb >= 48 && cb <= 57;
      if (da && db) {
        var ea = i;
        var eb = j;
        while (ea < a.length && a.codeUnitAt(ea) >= 48 && a.codeUnitAt(ea) <= 57) {
          ea++;
        }
        while (eb < b.length && b.codeUnitAt(eb) >= 48 && b.codeUnitAt(eb) <= 57) {
          eb++;
        }
        final na = BigInt.tryParse(a.substring(i, ea)) ?? BigInt.zero;
        final nb = BigInt.tryParse(b.substring(j, eb)) ?? BigInt.zero;
        final cmp = na.compareTo(nb);
        if (cmp != 0) return cmp;
        // 数值相等时，位数多的排后（"01" 与 "1" 保持输入顺序稳定）。
        final lenCmp = (ea - i).compareTo(eb - j);
        if (lenCmp != 0) return lenCmp;
        i = ea;
        j = eb;
        continue;
      }
      if (ca != cb) return ca.compareTo(cb);
      i++;
      j++;
    }
    return (a.length - i).compareTo(b.length - j);
  }
}
