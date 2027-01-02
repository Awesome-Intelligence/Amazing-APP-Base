/// 播客级系统 TTS 契约的基础类型（纯 Dart，无平台依赖）。
///
/// 与 `tts_service.dart`（整条回答朗读 `TtsService` / `TtsPlayer`）同属一套
/// 系统朗读能力：这里补足音色、能力声明、倍速校准、时长预估与错误分类。
/// 云端 TTS 二期实现同一套 `TtsQueueEngine` 即可接入，不另起第二套契约。
library;

/// 音色质量档（与 iOS `AVSpeechSynthesisVoiceQuality` 口径对齐：
/// default=compact，enhanced=enhanced，premium=premium）。
enum TtsVoiceQuality { compact, enhanced, premium, unknown }

/// 一个可用音色。
///
/// [id] 是平台稳定标识（iOS 是 `AVSpeechSynthesisVoice.identifier`，Android
/// 是 `TextToSpeech.getVoices()` 的 `Voice.getName()`）；[languageTag] 为
/// BCP-47（如 `zh-CN`、`zh-TW`、`en-US`）；[isOffline] 为 true 表示本机离线
/// 可用（不联网也能念）。
class TtsVoice {
  const TtsVoice({
    required this.id,
    required this.name,
    required this.languageTag,
    this.quality = TtsVoiceQuality.unknown,
    this.isOffline = true,
  });

  final String id;
  final String name;
  final String languageTag;
  final TtsVoiceQuality quality;
  final bool isOffline;

  factory TtsVoice.fromJson(Map<Object?, Object?> json) {
    final qualityRaw = json['quality'];
    final quality = switch (qualityRaw) {
      'compact' => TtsVoiceQuality.compact,
      'enhanced' => TtsVoiceQuality.enhanced,
      'premium' => TtsVoiceQuality.premium,
      _ => TtsVoiceQuality.unknown,
    };
    return TtsVoice(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? json['id'] ?? ''}',
      languageTag: '${json['languageTag'] ?? json['language'] ?? ''}',
      quality: quality,
      isOffline: json['isOffline'] is bool ? json['isOffline']! as bool : true,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'languageTag': languageTag,
    'quality': quality.name,
    'isOffline': isOffline,
  };

  @override
  bool operator ==(Object other) =>
      other is TtsVoice &&
      other.id == id &&
      other.name == name &&
      other.languageTag == languageTag &&
      other.quality == quality &&
      other.isOffline == isOffline;

  @override
  int get hashCode => Object.hash(id, name, languageTag, quality, isOffline);

  @override
  String toString() => 'TtsVoice($id, $languageTag, ${quality.name})';
}

/// 引擎能力声明：UI / 调用方按能力隐藏不可用的交互，不硬编码平台判断。
class TtsCapabilities {
  const TtsCapabilities({
    this.sentenceCallbacks = true,
    this.wordCallbacks = false,
    this.backgroundPlayback = false,
    this.supportsPauseResume = true,
    this.supportedRates = TtsRate.values,
    this.engine = 'system',
  });

  /// 逐句开始/结束回调（[tts_service.dart] 的系统引擎给 yes）。
  final bool sentenceCallbacks;

  /// 词级范围回调（`AVSpeechSynthesizerDelegate.willSpeakRangeOfSpeechString`
  /// 有；Android `UtteranceProgressListener` 系统无此回调）。
  final bool wordCallbacks;

  /// 切后台可继续播（需 app 声明 `UIBackgroundModes=audio` / 前台服务）。
  final bool backgroundPlayback;

  /// 支持真暂停：iOS `pauseSpeaking` 可停在句中并原地续播。
  /// Android 系统 `TextToSpeech` 没有暂停 API，为 false（adapter 用「停掉 +
  /// 恢复时从当前句句首重播」近似，见 `docs/TTS.md`）。
  final bool supportsPauseResume;

  /// 支持的倍速档位。
  final List<TtsRate> supportedRates;

  /// 引擎标识（诊断/日志用，如 `system-ios` / `system-android`）。
  final String engine;

  factory TtsCapabilities.fromJson(Map<Object?, Object?> json) {
    final ratesRaw = json['supportedRates'];
    final rates = <TtsRate>[];
    if (ratesRaw is List) {
      for (final entry in ratesRaw) {
        final parsed = TtsRate.tryParse(entry);
        if (parsed != null && !rates.contains(parsed)) rates.add(parsed);
      }
    }
    return TtsCapabilities(
      sentenceCallbacks: json['sentenceCallbacks'] is bool
          ? json['sentenceCallbacks']! as bool
          : true,
      wordCallbacks: json['wordCallbacks'] is bool
          ? json['wordCallbacks']! as bool
          : false,
      backgroundPlayback: json['backgroundPlayback'] is bool
          ? json['backgroundPlayback']! as bool
          : false,
      supportsPauseResume: json['supportsPauseResume'] is bool
          ? json['supportsPauseResume']! as bool
          : true,
      supportedRates: rates.isEmpty ? TtsRate.values : rates,
      engine: '${json['engine'] ?? 'system'}',
    );
  }

  Map<String, Object?> toJson() => {
    'sentenceCallbacks': sentenceCallbacks,
    'wordCallbacks': wordCallbacks,
    'backgroundPlayback': backgroundPlayback,
    'supportsPauseResume': supportsPauseResume,
    'supportedRates': [for (final r in supportedRates) r.name],
    'engine': engine,
  };

  @override
  bool operator ==(Object other) =>
      other is TtsCapabilities &&
      other.sentenceCallbacks == sentenceCallbacks &&
      other.wordCallbacks == wordCallbacks &&
      other.backgroundPlayback == backgroundPlayback &&
      other.supportsPauseResume == supportsPauseResume &&
      other.engine == engine &&
      _sameRates(other.supportedRates, supportedRates);

  static bool _sameRates(List<TtsRate> a, List<TtsRate> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sentenceCallbacks,
    wordCallbacks,
    backgroundPlayback,
    supportsPauseResume,
    engine,
    Object.hashAll(supportedRates),
  );
}

/// 平台标识：倍速校准表按平台分开，不混用。
enum TtsPlatform { ios, android, macos, other }

/// 播客倍速档位（UI 展示 [label]，[multiplier] 是名义倍速）。
enum TtsRate {
  x075('0.75×', 0.75),
  x100('1×', 1.0),
  x125('1.25×', 1.25),
  x150('1.5×', 1.5),
  x200('2×', 2.0);

  const TtsRate(this.label, this.multiplier);

  /// UI 展示（如 `1.25×`）。
  final String label;

  /// 名义倍速（相对 1× 的目标语速）。
  final double multiplier;

  /// 解析：接受枚举名（`x100`）、标签（`1.25×`）、倍率字符串/数字
  /// （`1.25`、`'1.25x'`）。识别不了返回 null。
  static TtsRate? tryParse(Object? raw) {
    if (raw is TtsRate) return raw;
    if (raw is num) {
      for (final r in TtsRate.values) {
        if ((r.multiplier - raw.toDouble()).abs() < 0.001) return r;
      }
      return null;
    }
    if (raw is String) {
      final text = raw.trim().toLowerCase().replaceAll(' ', '');
      for (final r in TtsRate.values) {
        if (r.name.toLowerCase() == text ||
            r.label.toLowerCase() == text ||
            r.multiplier.toString() == text ||
            text == '${r.multiplier}x' ||
            text == '${r.multiplier}×') {
          return r;
        }
      }
    }
    return null;
  }
}

/// 倍速校准表：UI 档位 → 平台引擎实际 rate 参数。
///
/// **iOS（AVSpeechUtterance.rate）非线性**，按 2026-12-31 spike 实测校准：
/// - UI 0.75× → rate 0.2（实测 ~0.79×，已是引擎下限，再小会卡住）；
/// - UI 1× → rate 0.5（实测 1.0×，默认语速）；
/// - UI 1.25× → rate 0.55（实测 1.42×）；
/// - UI 1.5× → rate 0.6（实测 1.74×，0.55–0.6 之间取更接近 1.5× 者）；
/// - UI 2× → rate 0.65（插值 ≈ 2.0×，**待真机复测**）。
///
/// **Android（TextToSpeech.setSpeechRate）是线性倍率**，直接传名义倍率；
/// 数值不复用 iOS 校准表。Android 档位依据是系统 API 语义（1.0=正常语速），
/// 实际听感**待真机复测**。
abstract final class TtsRateCalibration {
  static const Map<TtsRate, double> iosEngineRates = {
    TtsRate.x075: 0.2,
    TtsRate.x100: 0.5,
    TtsRate.x125: 0.55,
    TtsRate.x150: 0.6,
    TtsRate.x200: 0.65,
  };

  /// spike 实测到的 iOS 实际倍速（用于报告/文案说明；0.75× 被引擎下限拉高）。
  static const Map<TtsRate, double> iosMeasuredMultipliers = {
    TtsRate.x075: 0.79,
    TtsRate.x100: 1.0,
    TtsRate.x125: 1.42,
    TtsRate.x150: 1.74,
    TtsRate.x200: 2.0,
  };

  static const Map<TtsRate, double> androidEngineRates = {
    TtsRate.x075: 0.75,
    TtsRate.x100: 1.0,
    TtsRate.x125: 1.25,
    TtsRate.x150: 1.5,
    TtsRate.x200: 2.0,
  };

  /// iOS 校准表依据与待复测项（写进文档/诊断，不散落各处）。
  static const String iosBasis =
      'AVSpeechUtterance.rate 非线性：2026-12-31 模拟器 spike 校准，'
      '0.75×→0.2 为引擎下限（实测~0.79×），2×→0.65 插值待真机复测';

  static const String androidBasis =
      'TextToSpeech.setSpeechRate 线性倍率，直接传名义值；待真机听感复测';

  /// 把 UI 档位换算成平台引擎 rate 参数。
  static double engineRateFor(TtsPlatform platform, TtsRate rate) {
    switch (platform) {
      case TtsPlatform.ios:
      case TtsPlatform.macos:
        return iosEngineRates[rate] ?? iosEngineRates[TtsRate.x100]!;
      case TtsPlatform.android:
        return androidEngineRates[rate] ?? androidEngineRates[TtsRate.x100]!;
      case TtsPlatform.other:
        return rate.multiplier;
    }
  }
}

/// 时长预估：按字数 × 语速系数（spike 实测中文 1× 约 0.224–0.232 秒/字）。
abstract final class TtsDuration {
  /// 1× 语速下每个字的平均耗时（秒）。
  ///
  /// 2026-12-31 spike 实测区间 0.224–0.232，取中点 0.228。
  static const double secondsPerCharAt1x = 0.228;

  static final RegExp _whitespace = RegExp(r'\s+');
  static final RegExp _punctuation = RegExp(
    r"[，。！？、；：,.!?;:…—\-“”‘’（）()《》〈〉【】\[\]{}]",
  );

  /// 计入语速的字数：去掉空白后的字符数（UTF-16 码元；标点保留计入，
  /// 因为标点对应实际停顿）。
  static int spokenCharCount(String text) {
    final compact = text.replaceAll(_whitespace, '');
    return compact.length;
  }

  /// 预计朗读毫秒数（按 [rate] 名义倍速线性缩放）。
  static int estimateMs(String text, {TtsRate rate = TtsRate.x100}) {
    final count = spokenCharCount(text);
    if (count == 0) return 0;
    final ms = count * secondsPerCharAt1x * 1000 / rate.multiplier;
    return ms.round().clamp(1, 1 << 40);
  }

  static Duration estimate(String text, {TtsRate rate = TtsRate.x100}) =>
      Duration(milliseconds: estimateMs(text, rate: rate));

  /// 给定分钟数按公式反推的确切字数（1×）：5→1316、10→2632、15→3947。
  static int charsForMinutes(int minutes) {
    if (minutes <= 0) return 0;
    return (minutes * 60 / secondsPerCharAt1x).round();
  }

  /// 给 prompt 用的目标字数（取整到百位）：5→1300、10→2600、15→3900。
  static int targetCharsForMinutes(int minutes) {
    if (minutes <= 0) return 0;
    return (charsForMinutes(minutes) / 100).round() * 100;
  }

  /// 每句的累计起始偏移（毫秒，按 1× 名义语速估算；不含句间延迟）。
  static List<int> sentenceStartOffsetsMs(
    List<String> sentenceTexts, {
    TtsRate rate = TtsRate.x100,
  }) {
    final out = <int>[];
    var cursor = 0;
    for (final text in sentenceTexts) {
      out.add(cursor);
      cursor += estimateMs(text, rate: rate);
    }
    return out;
  }

  /// 按标点/字数粗估的阅读辅助：去掉标点后的纯文字数（仅供 prompt 诊断）。
  static int plainCharCount(String text) =>
      text.replaceAll(_whitespace, '').replaceAll(_punctuation, '').length;
}

/// TTS 错误分类：原始错误码/堆栈不直达用户，UI 用 [messageKey] 取本地化文案。
enum TtsErrorCategory {
  /// 无引擎 / 无中文语音包（引导系统设置安装语音）。
  engineUnavailable,

  /// 指定音色不可用（回退默认中文音色）。
  voiceUnavailable,

  /// AVAudioSession / 音频焦点配置失败。
  audioSession,

  /// 被打断（来电/其它音频抢占），可恢复。
  interrupted,

  /// 没有可朗读文字。
  textEmpty,

  /// 单句超过平台单次输入上限。
  sentenceTooLong,

  /// 倍速超出引擎范围被钳制到边界。
  rateClamped,

  /// 主动取消（stop/jump/setRate 引起的取消不是错误）。
  cancelled,

  /// 未归类错误。
  unknown,
}

extension TtsErrorCategoryX on TtsErrorCategory {
  /// 调用方能否自动恢复/重试（true：可重试或自动回退；false：需引导用户
  /// 去系统设置或换文案）。
  bool get recoverable => switch (this) {
    TtsErrorCategory.voiceUnavailable => true,
    TtsErrorCategory.audioSession => true,
    TtsErrorCategory.interrupted => true,
    TtsErrorCategory.rateClamped => true,
    TtsErrorCategory.cancelled => true,
    TtsErrorCategory.engineUnavailable => false,
    TtsErrorCategory.textEmpty => false,
    TtsErrorCategory.sentenceTooLong => false,
    TtsErrorCategory.unknown => false,
  };

  /// 本地化文案键（`KitStringsTts` 按它取四语言文案）。
  String get messageKey => 'tts.error.${name}';
}

/// 规范化后的 TTS 错误（分类 + 可恢复性 + 文案键；[debugDetail] 只进日志）。
class TtsError {
  const TtsError({
    required this.category,
    this.code,
    this.debugDetail,
  });

  factory TtsError.fromCategory(
    TtsErrorCategory category, {
    String? code,
    String? debugDetail,
  }) => TtsError(category: category, code: code, debugDetail: debugDetail);

  /// 平台通道错误码 → 分类（原生侧只传语义化 code，原始 message 进 debugDetail）。
  factory TtsError.fromPlatformCode(String? code, {String? message}) {
    final normalized = (code ?? '').trim().toLowerCase();
    final category = switch (normalized) {
      'engine_unavailable' ||
      'engine_missing' ||
      'tts_init_failed' ||
      'channel_missing' ||
      'no_engine' ||
      'no_voice_data' ||
      'missing_plugin' => TtsErrorCategory.engineUnavailable,
      'voice_unavailable' ||
      'voice_missing' ||
      'no_voice' => TtsErrorCategory.voiceUnavailable,
      'audio_session' ||
      'audio_session_failed' ||
      'audio_focus_failed' => TtsErrorCategory.audioSession,
      'interrupted' || 'audio_interrupted' => TtsErrorCategory.interrupted,
      'text_empty' || 'empty_text' => TtsErrorCategory.textEmpty,
      'sentence_too_long' ||
      'text_too_long' => TtsErrorCategory.sentenceTooLong,
      'rate_clamped' => TtsErrorCategory.rateClamped,
      'cancelled' || 'canceled' || 'stopped' => TtsErrorCategory.cancelled,
      _ => TtsErrorCategory.unknown,
    };
    return TtsError(
      category: category,
      code: code,
      debugDetail: message,
    );
  }

  final TtsErrorCategory category;

  /// 原始语义化错误码（诊断用，不展示给用户）。
  final String? code;

  /// 原始错误详情（只进日志/诊断，不展示给用户）。
  final String? debugDetail;

  bool get recoverable => category.recoverable;

  String get messageKey => category.messageKey;

  Map<String, Object?> toJson() => {
    'category': category.name,
    'messageKey': messageKey,
    'recoverable': recoverable,
    if (code != null) 'code': code,
  };

  @override
  bool operator ==(Object other) =>
      other is TtsError &&
      other.category == category &&
      other.code == code &&
      other.debugDetail == debugDetail;

  @override
  int get hashCode => Object.hash(category, code, debugDetail);

  @override
  String toString() => 'TtsError(${category.name}, recoverable: $recoverable)';
}

/// 引擎抛给控制器/调用方的异常包装（携带 [TtsError]，不把原始报错直达 UI）。
class TtsEngineException implements Exception {
  const TtsEngineException(this.error);

  final TtsError error;

  @override
  String toString() =>
      'TtsEngineException(${error.category.name}, code: ${error.code})';
}

/// 系统媒体控制（锁屏 / 耳机 / 控制中心）下发的远程命令。
enum TtsRemoteCommandKind { play, pause, toggle, next, previous, seek }

class TtsRemoteCommand {
  const TtsRemoteCommand(this.kind, {this.positionMs});

  final TtsRemoteCommandKind kind;

  /// `seek` 时的目标位置（毫秒，整篇时间轴），其它命令为 null。
  final int? positionMs;

  @override
  String toString() =>
      'TtsRemoteCommand(${kind.name}${positionMs == null ? '' : ', ${positionMs}ms'})';
}
