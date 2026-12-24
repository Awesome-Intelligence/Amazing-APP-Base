import 'kit_strings.dart';

/// 新增文案放在扩展里，不往 `kit_strings.dart` 塞行。
///
/// 四语言文案表是 `file-size` 门禁的基线文件（只减不增），
/// 后续加词条走这里：一行判断 + 一个 getter，不碰基线。
extension KitStringsExtra on KitStrings {
  /// 「撤销」—— 全局提示的动作按钮。
  String get undo {
    if (identical(this, KitStrings.chinese)) return '撤销';
    if (identical(this, KitStrings.traditionalChinese)) return '復原';
    if (identical(this, KitStrings.english)) return 'Undo';
    if (identical(this, KitStrings.japanese)) return '元に戻す';
    return '撤销';
  }

  /// 今日摘要：今天没有安排。
  String get briefNothing {
    if (identical(this, KitStrings.traditionalChinese)) return '今天沒有安排';
    if (identical(this, KitStrings.english)) return 'Nothing scheduled today';
    if (identical(this, KitStrings.japanese)) return '今日の予定はありません';
    return '今天没有安排';
  }

  /// 今日摘要：今天还剩几件。
  String briefPending(int count) {
    if (identical(this, KitStrings.traditionalChinese)) return '今天還剩 $count 件';
    if (identical(this, KitStrings.english)) return '$count left today';
    if (identical(this, KitStrings.japanese)) return '今日は残り $count 件';
    return '今天还剩 $count 件';
  }

  /// 今日摘要：今天完成几件。
  String briefDone(int count) {
    if (identical(this, KitStrings.traditionalChinese)) return '今天完成 $count 件';
    if (identical(this, KitStrings.english)) return '$count done today';
    if (identical(this, KitStrings.japanese)) return '今日は $count 件完了';
    return '今天完成 $count 件';
  }

  /// 今日摘要：没定时间的条目。
  String get briefAnytime {
    if (identical(this, KitStrings.traditionalChinese)) return '隨時';
    if (identical(this, KitStrings.english)) return 'Anytime';
    if (identical(this, KitStrings.japanese)) return 'いつでも';
    return '随时';
  }

  /// 今日摘要：段落之间的分隔符。
  String get briefSeparator => ' · ';

  /// 今日摘要：同一条目列表里的分隔符（中文顿号 / 英文逗号）。
  String get briefListSeparator {
    if (identical(this, KitStrings.english)) return ', ';
    return '、';
  }

  /// 今日摘要：「现在」段落的标签（自带冒号）。
  String get briefNowLabel {
    if (identical(this, KitStrings.traditionalChinese)) return '進行中：';
    if (identical(this, KitStrings.english)) return 'Now: ';
    if (identical(this, KitStrings.japanese)) return '進行中：';
    return '现在：';
  }

  /// 今日摘要：「接下来」段落的标签（自带尾随空格）。
  String get briefNextLabel {
    if (identical(this, KitStrings.traditionalChinese)) return '接下來 ';
    if (identical(this, KitStrings.english)) return 'Next ';
    if (identical(this, KitStrings.japanese)) return '次の予定 ';
    return '接下来 ';
  }
}
