/// TTS 前的文本规范化：把「看得懂但系统 TTS 容易念错」的写法改写成口语读法。
///
/// 口径（2026-12-31 spike 存疑清单驱动）：
/// - **只改朗读文本（spokenText），不改文稿显示文本（displayText）**；两套文本
///   以句为单位一一对应（同 index / paragraphIndex / displayRange），不做字符级
///   对齐（见 `TtsSentence`）。
/// - 数字/百分比/日期/版本号/单位（MB→兆字节等）/英文缩写白名单逐条改写；
/// - 改写顺序固定（版本号 → 日期 → 百分比 → 单位 → 缩写），避免版本号的小数点
///   被当普通数字拆开；
/// - 非中文语言标签下原样返回（各语言规则不同，二期按语言补表）。
///
/// 音色/引擎实际听感（SQLite、FFmpeg、2× 等读法是否自然）**待真机听感复测**。
library;

/// 规范化结果：显示文本保持原文，朗读文本为口语化改写。
class TtsNormalizedText {
  const TtsNormalizedText({
    required this.displayText,
    required this.spokenText,
  });

  /// 原文（文稿展示用，一字不改）。
  final String displayText;

  /// 改写后的朗读文本（交给 TTS 引擎）。
  final String spokenText;

  @override
  bool operator ==(Object other) =>
      other is TtsNormalizedText &&
      other.displayText == displayText &&
      other.spokenText == spokenText;

  @override
  int get hashCode => Object.hash(displayText, spokenText);

  @override
  String toString() =>
      'TtsNormalizedText(display: $displayText, spoken: $spokenText)';
}

/// 中文 TTS 文本规范化器。
class TtsTextNormalizer {
  const TtsTextNormalizer({this.abbreviations = defaultAbbreviations});

  /// 英文缩写白名单：原文 → 口语读法。
  ///
  /// 只处理白名单里的词（其余英文原样保留，交给系统音色读）；大小写不敏感。
  /// 说明：
  /// - `API` → `接口`：中文播客里"接口"比逐字母念更好懂；
  /// - `gRPC` / `FFmpeg` / `SDK` 等逐字母隔开写，让 TTS 按字母念而不是猜单词；
  /// - `SQLite` → `S Q 莱特`（按常见读法）；
  /// - 读法存疑项（SQLite / FFmpeg / API 选「接口」还是逐字母）待真机听感复测。
  static const Map<String, String> defaultAbbreviations = {
    'API': '接口',
    'gRPC': 'G R P C',
    'SQLite': 'S Q 莱特',
    'FFmpeg': 'F F M P E G',
    'HTTP': 'H T T P',
    'HTTPS': 'H T T P S',
    'URL': 'U R L',
    'SDK': 'S D K',
    'CPU': 'C P U',
    'GPU': 'G P U',
    'HTML': 'H T M L',
    'CSS': 'C S S',
    'SQL': 'S Q L',
  };

  final Map<String, String> abbreviations;

  static const Map<String, String> _units = {
    'mAh': '毫安时',
    'MHz': '兆赫兹',
    'GHz': '吉赫兹',
    'kHz': '千赫兹',
    'MB': '兆字节',
    'GB': '吉字节',
    'KB': '千字节',
    'TB': '太字节',
    'ms': '毫秒',
    'km': '千米',
    'cm': '厘米',
    'mm': '毫米',
    'kg': '千克',
  };

  static final RegExp _versionWithPrefix = RegExp(
    r'(?<![A-Za-z0-9])[vV](\d+(?:\.\d+){1,3})(?![A-Za-z0-9.])',
  );
  static final RegExp _dottedVersion = RegExp(
    r'(?<![\d.])(\d+\.\d+\.\d+(?:\.\d+)?)(?![\d.])',
  );
  static final RegExp _isoDate = RegExp(
    r'(?<!\d)(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)',
  );
  static final RegExp _cnDate = RegExp(r'(\d{4})年(\d{1,2})月(\d{1,2})日');
  static final RegExp _percent = RegExp(r'(\d+(?:\.\d+)?)\s*[%％]');
  static final RegExp _unit = RegExp(
    r'(\d+(?:\.\d+)?)\s*(mAh|MHz|GHz|kHz|MB|GB|KB|TB|ms|km|cm|mm|kg)(?![A-Za-z])',
  );
  static final RegExp _celsius = RegExp(r'(\d+(?:\.\d+)?)\s*(?:℃|°C)');
  static final RegExp _thousands = RegExp(r'(?<!\d)(\d{1,3}(?:,\d{3})+)(?!\d)');
  static final RegExp _plainNumber = RegExp(
    r'(?<![\dA-Za-z.])(\d+(?:\.\d+)?)(?![\d.A-Za-z])',
  );

  /// 规范化一篇文本（默认中文规则；非 `zh*` 原样返回）。
  TtsNormalizedText normalize(String displayText, {String languageTag = 'zh-CN'}) {
    if (!languageTag.toLowerCase().startsWith('zh')) {
      return TtsNormalizedText(
        displayText: displayText,
        spokenText: displayText,
      );
    }
    var spoken = displayText;
    // 1) 版本号（带 v 前缀的加「版本」，其余点分版本按段逐位念）。
    spoken = spoken.replaceAllMapped(_versionWithPrefix, (m) {
      return '版本${_versionDots(m.group(1)!)}';
    });
    spoken = spoken.replaceAllMapped(_dottedVersion, (m) {
      return _versionDots(m.group(1)!);
    });
    // 2) 日期（ISO → 中文年月日；中文日期里的年份逐位念）。
    spoken = spoken.replaceAllMapped(_isoDate, (m) {
      final year = _digitByDigit(m.group(1)!);
      final month = _intToChinese(int.parse(m.group(2)!));
      final day = _intToChinese(int.parse(m.group(3)!));
      return '$year年$month月$day日';
    });
    spoken = spoken.replaceAllMapped(_cnDate, (m) {
      final year = _digitByDigit(m.group(1)!);
      return '$year年${m.group(2)}月${m.group(3)}日';
    });
    // 3) 千分位数字（1,234 → 一千二百三十四）。
    spoken = spoken.replaceAllMapped(_thousands, (m) {
      return _intToChinese(int.parse(m.group(1)!.replaceAll(',', '')));
    });
    // 4) 百分比。
    spoken = spoken.replaceAllMapped(_percent, (m) {
      return '百分之${_numberToChinese(m.group(1)!)}';
    });
    // 5) 单位（MB → 兆字节 等）。
    spoken = spoken.replaceAllMapped(_unit, (m) {
      final unit = _units[m.group(2)!] ?? m.group(2)!;
      return '${_numberToChinese(m.group(1)!)}${unit}';
    });
    spoken = spoken.replaceAllMapped(_celsius, (m) {
      return '${_numberToChinese(m.group(1)!)}摄氏度';
    });
    // 5.5) 剩余独立数字（整数 / 小数）统一读成中文（版本号/日期/单位已处理过，
    // 剩下的都是正文里的数量词，避免 TTS 逐位念或读法不一致）。
    spoken = spoken.replaceAllMapped(_plainNumber, (m) {
      return _numberToChinese(m.group(1)!);
    });
    // 6) 英文缩写白名单（长词优先，避免 API 先命中里边的 PI 等）。
    final keys = abbreviations.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      final pattern = RegExp(
        '(?<![A-Za-z0-9])${RegExp.escape(key)}(?![A-Za-z0-9])',
        caseSensitive: false,
      );
      spoken = spoken.replaceAll(pattern, abbreviations[key]!);
    }
    return TtsNormalizedText(displayText: displayText, spokenText: spoken);
  }

  /// 只取朗读文本（便利方法）。
  String speakable(String displayText, {String languageTag = 'zh-CN'}) =>
      normalize(displayText, languageTag: languageTag).spokenText;

  static String _versionDots(String version) {
    return version.split('.').map(_digitByDigit).join('点');
  }

  static String _digitByDigit(String digits) {
    final buffer = StringBuffer();
    for (final rune in digits.runes) {
      final ch = String.fromCharCode(rune);
      final d = int.tryParse(ch);
      buffer.write(d == null ? ch : _digits[d]);
    }
    return buffer.toString();
  }

  static String _numberToChinese(String numeric) {
    final negative = numeric.startsWith('-');
    final body = negative ? numeric.substring(1) : numeric;
    final dot = body.indexOf('.');
    if (dot < 0) return _intToChinese(int.parse(body));
    final integerPart = int.parse(body.substring(0, dot));
    final fraction = body.substring(dot + 1);
    final fracDigits = StringBuffer();
    for (final rune in fraction.runes) {
      fracDigits.write(_digits[rune - 0x30]);
    }
    final head = '${_intToChinese(integerPart)}点$fracDigits';
    return negative ? '负$head' : head;
  }

  static const List<String> _digits = [
    '零', '一', '二', '三', '四', '五', '六', '七', '八', '九',
  ];
  static const List<String> _smallUnits = ['', '十', '百', '千'];
  static const List<String> _bigUnits = ['', '万', '亿', '万亿'];

  static String _intToChinese(int value) {
    if (value == 0) return '零';
    final negative = value < 0;
    var n = negative ? -value : value;
    // 超过万亿级或 64 位边界时退化为逐位念，避免溢出与奇怪的读法。
    if (n >= 10000000000000000) return '${negative ? '负' : ''}${_digitByDigit('$n')}';
    final sections = <int>[];
    while (n > 0) {
      sections.add(n % 10000);
      n ~/= 10000;
    }
    final buffer = StringBuffer();
    var needZero = false;
    for (var i = sections.length - 1; i >= 0; i--) {
      final section = sections[i];
      if (section == 0) {
        if (buffer.isNotEmpty) needZero = true;
        continue;
      }
      var zeroWritten = false;
      if (needZero) {
        buffer.write('零');
        needZero = false;
        zeroWritten = true;
      }
      final sectionText = _sectionToChinese(section);
      // 中间段不足千位时（如 10005 的 "1"）要在段内补零。
      if (buffer.isNotEmpty && section < 1000 && !zeroWritten) {
        buffer.write('零');
      }
      buffer.write(sectionText);
      buffer.write(_bigUnits[i]);
      // 本段低位有 0 时，下一段前要补零（如 10001 的一万零一）。
      if (section % 10 == 0 && i > 0) needZero = true;
    }
    var result = buffer.toString();
    // 10–19 习惯念「十X」而不是「一十X」。
    if (result.startsWith('一十')) result = result.substring(1);
    return negative ? '负$result' : result;
  }

  static String _sectionToChinese(int section) {
    final buffer = StringBuffer();
    var zeroPending = false;
    var started = false;
    for (var i = 3; i >= 0; i--) {
      final unitValue = _pow10(i);
      final digit = (section ~/ unitValue) % 10;
      if (digit == 0) {
        if (started) zeroPending = true;
        continue;
      }
      if (zeroPending) {
        buffer.write('零');
        zeroPending = false;
      }
      buffer.write(_digits[digit]);
      buffer.write(_smallUnits[i]);
      started = true;
    }
    return buffer.toString();
  }

  static int _pow10(int exp) {
    var v = 1;
    for (var i = 0; i < exp; i++) {
      v *= 10;
    }
    return v;
  }
}
