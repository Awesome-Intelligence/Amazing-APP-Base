import 'package:kit/kit.dart';

import '../todo/todo_store.dart';

/// demo 的本地捕获规则：一句中文 → 待办字段（标题 / 时间 / 优先级 / 标签）。
///
/// 解析规则是**业务**，所以留在 app 层（底座只给 `CaptureParser` 接口）。
/// 拿不准结构化字段时就返回纯标题待办，不调模型 —— 这条路径不出设备、零成本。
class LocalTodoCaptureParser implements CaptureParser {
  LocalTodoCaptureParser({DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  static final _tagPattern = RegExp(r'#([^\s#，,。.;；!！?？:：]+)');
  static const _highWords = ['紧急', '重要', '尽快'];
  static const _lowWords = ['不急', '有空'];

  static final _dayWordPattern = RegExp(r'大后天|后天|明天|今天');
  static final _weekdayPattern = RegExp(r'(?:下个)?(?:周|星期)([一二三四五六日天])');
  static final _monthDayPattern = RegExp(r'(\d{1,2})\s*月\s*(\d{1,2})\s*[日号]');
  static final _dayOnlyPattern = RegExp(r'(\d{1,2})\s*号');
  static final _relativePattern = RegExp(
    r'([0-9]+|[零〇一二两三四五六七八九十百]+)\s*个?\s*(分钟|小时)\s*后',
  );
  static final _timePattern = RegExp(
    r'(上午|下午|晚上|中午|早上|凌晨)?\s*([0-9]{1,2}|[零〇一二两三四五六七八九十]+)\s*点\s*(半|[0-9]{1,2}\s*分?)?',
  );

  @override
  Future<CaptureIntent?> parse(RawCapture input) async => parseText(input);

  /// 同步解析（测试与 UI 都直接用这个）。
  CaptureIntent parseText(RawCapture input) {
    final raw = input.text;
    var working = raw;

    // 标签：先全部收走，标题里不再保留 `#词`。
    final tags = <String>[];
    for (final match in _tagPattern.allMatches(raw)) {
      final tag = match.group(1)!.trim();
      if (tag.isNotEmpty && !tags.contains(tag)) tags.add(tag);
    }
    working = working.replaceAll(_tagPattern, ' ');

    // 优先级：高 / 低关键词都从标题里拿掉；高低同时出现时高优先。
    var priority = TodoPriority.medium;
    final hasHigh = _highWords.any(working.contains);
    final hasLow = _lowWords.any(working.contains);
    if (hasHigh) {
      priority = TodoPriority.high;
    } else if (hasLow) {
      priority = TodoPriority.low;
    }
    for (final word in [..._highWords, ..._lowWords]) {
      working = working.replaceAll(word, ' ');
    }

    final now = _now();
    DateTime? remindAt;
    var structured = false;

    final relative = _relativePattern.firstMatch(working);
    if (relative != null) {
      final amount = _parseNumber(relative.group(1)!);
      if (amount != null && amount > 0) {
        final unit = relative.group(2)!;
        remindAt = now.add(
          unit == '小时' ? Duration(hours: amount) : Duration(minutes: amount),
        );
        working = _removeSpan(working, relative.start, relative.end);
        structured = true;
      }
    } else {
      DateTime? date;
      final dayWord = _dayWordPattern.firstMatch(working);
      if (dayWord != null) {
        final offset = switch (dayWord.group(0)) {
          '今天' => 0,
          '明天' => 1,
          '后天' => 2,
          _ => 3,
        };
        date = DateTime(now.year, now.month, now.day + offset);
        working = _removeSpan(working, dayWord.start, dayWord.end);
      } else {
        final weekday = _weekdayPattern.firstMatch(working);
        if (weekday != null) {
          final target = _weekdayOf(weekday.group(1)!);
          if (target != null) {
            var delta = (target - now.weekday + 7) % 7;
            if (delta == 0) delta = 7;
            date = DateTime(now.year, now.month, now.day + delta);
            working = _removeSpan(working, weekday.start, weekday.end);
          }
        } else {
          final monthDay = _monthDayPattern.firstMatch(working);
          if (monthDay != null) {
            final month = int.parse(monthDay.group(1)!);
            final day = int.parse(monthDay.group(2)!);
            if (_validDate(now.year, month, day)) {
              var parsed = DateTime(now.year, month, day);
              final today = DateTime(now.year, now.month, now.day);
              if (parsed.isBefore(today)) {
                parsed = DateTime(now.year + 1, month, day);
              }
              date = parsed;
              working = _removeSpan(working, monthDay.start, monthDay.end);
            }
          } else {
            final dayOnly = _dayOnlyPattern.firstMatch(working);
            if (dayOnly != null) {
              final day = int.parse(dayOnly.group(1)!);
              if (day >= 1) {
                var year = now.year;
                var month = now.month;
                final daysInCurrent = DateTime(year, month + 1, 0).day;
                if (day < now.day || day > daysInCurrent) {
                  month += 1;
                  if (month > 12) {
                    month = 1;
                    year += 1;
                  }
                }
                final daysInTarget = DateTime(year, month + 1, 0).day;
                final clamped = day > daysInTarget ? daysInTarget : day;
                date = DateTime(year, month, clamped);
                working = _removeSpan(working, dayOnly.start, dayOnly.end);
              }
            }
          }
        }
      }

      final timeMatch = _timePattern.firstMatch(working);
      DateTime? timePart;
      if (timeMatch != null) {
        final hourNumber = _parseNumber(timeMatch.group(2)!);
        final minute = _parseMinute(timeMatch.group(3));
        if (hourNumber != null &&
            hourNumber >= 0 &&
            hourNumber <= 23 &&
            minute != null &&
            minute >= 0 &&
            minute <= 59) {
          final hour = _applyModifier(timeMatch.group(1), hourNumber);
          if (hour >= 0 && hour <= 23) {
            final base = date ?? DateTime(now.year, now.month, now.day);
            timePart = DateTime(
              base.year,
              base.month,
              base.day,
              hour,
              minute,
            );
            working = _removeSpan(working, timeMatch.start, timeMatch.end);
            structured = true;
          }
        }
      }

      if (date != null || timePart != null) {
        // 只有日期没写时刻：落在当天 00:00（date-only 的确定表示）。
        remindAt = timePart ??
            DateTime(date!.year, date.month, date.day);
        structured = true;
      }
    }

    // 边角空格清掉再合并中间空白：解析词被替换成空格，标题要干净。
    final title = working.replaceAll(RegExp(r'\s+'), ' ').trim();
    final hasStructured =
        structured || tags.isNotEmpty || priority != TodoPriority.medium;

    return CaptureIntent(
      kind: 'todo',
      fields: {
        'title': title,
        'remindAt': remindAt?.millisecondsSinceEpoch,
        'priority': priority.name,
        'tags': tags,
      },
      confidence: hasStructured ? 1 : 0.5,
      sourceText: raw,
      parsedBy: CaptureParserKind.local,
    );
  }
}

/// 从 [CaptureIntent] 读出 demo 的待办字段；字段缺失 / 类型不对时给安全默认值。
class TodoCaptureDraft {
  const TodoCaptureDraft({
    required this.title,
    this.remindAt,
    this.priority = TodoPriority.medium,
    this.tags = const [],
  });

  final String title;
  final DateTime? remindAt;
  final TodoPriority priority;
  final List<String> tags;

  factory TodoCaptureDraft.fromIntent(CaptureIntent intent) {
    final fields = intent.fields;
    final rawTitle = fields['title'];
    final rawRemind = fields['remindAt'];
    final rawPriority = fields['priority'];
    final rawTags = fields['tags'];
    return TodoCaptureDraft(
      title: rawTitle is String ? rawTitle : '',
      remindAt: rawRemind is int
          ? DateTime.fromMillisecondsSinceEpoch(rawRemind)
          : null,
      priority: TodoPriority.values.firstWhere(
        (p) => p.name == rawPriority,
        orElse: () => TodoPriority.medium,
      ),
      tags: rawTags is List
          ? [
              for (final t in rawTags)
                if (t is String) t,
            ]
          : const [],
    );
  }

  TodoCaptureDraft copyWith({String? title}) => TodoCaptureDraft(
        title: title ?? this.title,
        remindAt: remindAt,
        priority: priority,
        tags: tags,
      );
}

/// 解析不出结构化字段时的兜底：整句原话当标题（不调模型）。
CaptureIntent plainTodoIntent(String text) => CaptureIntent(
      kind: 'todo',
      fields: {
        'title': text.trim(),
        'remindAt': null,
        'priority': TodoPriority.medium.name,
        'tags': const <String>[],
      },
      confidence: 0.5,
      sourceText: text,
      parsedBy: CaptureParserKind.local,
    );

String _removeSpan(String source, int start, int end) =>
    source.replaceRange(start, end, ' ');

int? _parseMinute(String? raw) {
  if (raw == null) return 0;
  final value = raw.trim();
  if (value.isEmpty) return 0;
  if (value == '半') return 30;
  return int.tryParse(value.replaceAll('分', '').trim());
}

int? _parseNumber(String raw) {
  final digits = int.tryParse(raw);
  if (digits != null) return digits;
  const values = <String, int>{
    '零': 0,
    '〇': 0,
    '一': 1,
    '二': 2,
    '两': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
    '百': 100,
  };
  if (raw.contains('十')) {
    final parts = raw.split('十');
    final tens = parts[0].isEmpty ? 1 : values[parts[0]];
    final ones = parts.length > 1 && parts[1].isNotEmpty
        ? values[parts[1]]
        : 0;
    if (tens == null || ones == null) return null;
    return tens * 10 + ones;
  }
  if (raw.length == 1) return values[raw];
  return null;
}

int? _weekdayOf(String char) => switch (char) {
      '一' => DateTime.monday,
      '二' => DateTime.tuesday,
      '三' => DateTime.wednesday,
      '四' => DateTime.thursday,
      '五' => DateTime.friday,
      '六' => DateTime.saturday,
      '日' || '天' => DateTime.sunday,
      _ => null,
    };

int _applyModifier(String? modifier, int hour) => switch (modifier) {
      '下午' => hour < 12 ? hour + 12 : hour,
      '晚上' => hour == 12 ? 0 : (hour < 12 ? hour + 12 : hour),
      '上午' || '早上' || '凌晨' => hour == 12 ? 0 : hour,
      '中午' => hour < 11 ? hour + 12 : hour,
      _ => hour,
    };

bool _validDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1) return false;
  return day <= DateTime(year, month + 1, 0).day;
}
