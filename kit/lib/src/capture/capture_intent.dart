/// 一次捕获的原料 —— 用户说/打/拍下来的那一句。
///
/// 底座不规定这句话要变成什么（提醒？清单？笔记？），只规定
/// **捕获只有一条路**：所有入口（打字、语音、剪贴板、截图、小组件）
/// 最后都变成一个 [RawCapture]，再交给同一条解析管线。
class RawCapture {
  const RawCapture({
    required this.text,
    this.source = CaptureSource.text,
    this.attachmentRef,
  });

  /// 用户说的/打的原话。解析器可以引用它（模型要看到原话才知道在说什么）。
  final String text;

  /// 从哪来的 —— 决定 UI 怎么回显、解析器要不要额外处理。
  final CaptureSource source;

  /// 附件引用（图片/文件的路径或 id）；由 app 自己解释，底座不碰。
  final String? attachmentRef;
}

/// 捕获来源。
enum CaptureSource {
  /// 打字。
  text,

  /// 语音（[RawCapture.text] 是转写结果，转写本身是平台能力，归 app 层）。
  speech,

  /// 剪贴板。
  clipboard,

  /// 图片 / 截图（文字由 app 自己提取后填进来）。
  image,

  /// 外部入口（深链、快捷指令、小组件）。
  external,
}

/// 解析器跑在哪一档 —— 信任阶梯。
enum CaptureParserKind {
  /// 端上规则 / 词典：不出设备、零延迟、零成本。
  local,

  /// 模型兜底：要联网、要花钱，所以只在本地解析不出来时才用。
  model,
}

/// 解析出来的意图。
///
/// **[kind] 由 app 定义** —— 底座不规定业务类型（「提醒」「清单」「笔记」都是
/// 业务词汇）。底座只保证解析结果长这样：有一个业务类型名、一组字段、
/// 一个置信度，外加原话。
class CaptureIntent {
  const CaptureIntent({
    required this.kind,
    this.fields = const {},
    this.confidence = 1,
    this.sourceText = '',
    this.parsedBy = CaptureParserKind.local,
  });

  /// 业务类型名，由 app 定义（如 `todo` / `reminder` / `note`）。
  final String kind;

  /// 业务字段。键名由 app 定 —— 但它同时是对模型的公开契约，
  /// 改字段名 ≈ 改 prompt（见 `rules/CLAUDE.template.md`）。
  final Map<String, Object?> fields;

  /// 置信度 0..1。低置信度时 UI 应该让用户确认，而不是直接写入。
  final double confidence;

  /// 原话（模型看到的、用户看到的，是同一句）。
  final String sourceText;

  /// 这一条是本地解析出来的，还是模型兜底解析出来的。
  final CaptureParserKind parsedBy;
}

/// 捕获解析器 —— 插件位。
///
/// 本地解析器可以是一堆正则和词典，模型解析器是一次 agent 调用；
/// 底座只认这个接口，不关心里面是什么。
abstract class CaptureParser {
  /// 解析不出来就返回 null（**不是**抛异常，也不是返回空意图）。
  Future<CaptureIntent?> parse(RawCapture input);
}

/// 解析顺序：**本地优先，模型兜底**。
///
/// 为什么是这个顺序：本地解析不出设备、零延迟、零成本 —— 绝大多数
/// 「记一件事」的输入本地就能解析清楚；只有本地拿不准时才轮到模型。
/// 这条顺序同时是隐私承诺：没上云的输入就没上云。
class CaptureResolver {
  CaptureResolver({required this.local, this.fallback});

  /// 本地解析器（端上规则 / 词典 / 小模型）。
  final CaptureParser local;

  /// 模型兜底解析器；不传就表示「解析不出来就算了」。
  final CaptureParser? fallback;

  /// 跑一遍解析管线。
  Future<CaptureIntent?> resolve(RawCapture input) async {
    final local = await this.local.parse(input);
    if (local != null) return local;
    final fallback = this.fallback;
    if (fallback == null) return null;
    return fallback.parse(input);
  }
}
