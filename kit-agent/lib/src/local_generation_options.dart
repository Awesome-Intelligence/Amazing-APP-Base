/// 本地推理的场景参数：输出上限 / 超时 / 输入截断。
///
/// 默认值对齐 Trace iOS `LocalAIEngine.swift` 的保守上限（见 docs/LOCAL_AI.md）：
/// - 输入截断 4000 字（Trace `maxInputCharacters = 4_000`，L30）；
/// - 输出上限 512 tokens（Trace 场景上限 256–512，取最大，L160–186）；
/// - 超时 60s（Trace 场景超时 30–60s，取最大，L188–197）。
///
/// 覆盖层级：运行时默认 → `SkillDefinition.localOptions`（单 skill 覆盖）→
/// `LocalGenerationRequest.options`（单次调用显式覆盖）。
class LocalGenerationOptions {
  const LocalGenerationOptions({
    this.maxOutputTokens = defaultMaxOutputTokens,
    this.timeout = defaultTimeout,
    this.maxInputChars = defaultMaxInputChars,
  });

  static const int defaultMaxOutputTokens = 512;
  static const Duration defaultTimeout = Duration(seconds: 60);
  static const int defaultMaxInputChars = 4000;

  /// 单轮输出 token 上限（透传给平台 / 原生推理）。
  final int maxOutputTokens;

  /// 单轮超时；到时由 Dart 层终止并报错。
  final Duration timeout;

  /// 输入最大字符数（Unicode code points），超出部分截断。
  final int maxInputChars;

  LocalGenerationOptions copyWith({
    int? maxOutputTokens,
    Duration? timeout,
    int? maxInputChars,
  }) => LocalGenerationOptions(
    maxOutputTokens: maxOutputTokens ?? this.maxOutputTokens,
    timeout: timeout ?? this.timeout,
    maxInputChars: maxInputChars ?? this.maxInputChars,
  );

  List<String> validationErrors() {
    final errors = <String>[];
    if (maxOutputTokens <= 0) errors.add('maxOutputTokens 必须大于 0');
    if (timeout <= Duration.zero) errors.add('timeout 必须大于 0');
    if (maxInputChars <= 0) errors.add('maxInputChars 必须大于 0');
    return errors;
  }

  bool get isValid => validationErrors().isEmpty;

  @override
  bool operator ==(Object other) =>
      other is LocalGenerationOptions &&
      other.maxOutputTokens == maxOutputTokens &&
      other.timeout == timeout &&
      other.maxInputChars == maxInputChars;

  @override
  int get hashCode => Object.hash(maxOutputTokens, timeout, maxInputChars);

  @override
  String toString() =>
      'LocalGenerationOptions(maxOutputTokens: $maxOutputTokens, '
      'timeout: ${timeout.inMilliseconds}ms, maxInputChars: $maxInputChars)';
}
