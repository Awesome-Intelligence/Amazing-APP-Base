import '../../brief/today_brief.dart';
import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';

/// 今日摘要的一句话 —— **所有入口共用这一句**。
///
/// 聊天首屏、通知正文、桌面小组件、锁屏实时活动、快捷指令的回答，
/// 都调这一个函数；谁都不自己拼一遍。各入口只负责把它渲染出来。
///
/// 为什么住在 `kit_ui`：`KitStrings` 依赖 Flutter，放不进纯 Dart 层
/// （`kit.dart` 不引 Flutter）。纯 Dart 的 [TodayBrief] 只管「有哪些条目」，
/// 措辞统一在这里出。
String todayBriefText(TodayBrief brief, KitStrings strings) {
  if (brief.isEmpty) return strings.briefNothing;

  final parts = <String>[];
  if (brief.ongoing.isNotEmpty) {
    parts.add('${strings.briefNowLabel}'
        '${brief.ongoing.map((e) => e.title).join(strings.briefListSeparator)}');
  }
  final first = brief.next;
  if (first != null) {
    final at = first.startsAt;
    parts.add(at == null
        ? '${strings.briefNextLabel}${first.title}'
        : '${strings.briefNextLabel}${TodayBrief.clock(at)} ${first.title}');
  }
  if (brief.pendingCount > 0) parts.add(strings.briefPending(brief.pendingCount));
  if (brief.doneCount > 0) parts.add(strings.briefDone(brief.doneCount));
  return parts.join(strings.briefSeparator);
}
