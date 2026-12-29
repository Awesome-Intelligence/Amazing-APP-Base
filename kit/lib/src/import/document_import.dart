/// 文件选择 / 文档导入契约（只定接口，不引具体格式依赖）。
///
/// 为什么放在 kit：文件选择与系统权限是平台能力，按 `rules/KIT-NOTES.md` 〇.k
/// 归 app 层实现；但「拿到什么元数据、解析出什么、失败怎么报」是所有下游 app
/// 都要对齐的公共语言，放在底座避免每个 app 各造一套、后续没法互通。
///
/// 本批只提供契约与文档，**不带任何具体解析器实现**（PDF 等格式的选型待拍板，
/// 不在这里引入新依赖）。下游接法：
/// 1. app 层实现 [DocumentPicker]（iOS `UIDocumentPickerViewController` /
///    Android SAF 等），选择后只返回 [DocumentFile] 元数据；
/// 2. 为每种支持的格式实现 [DocumentParser]（例如先支持 txt / md，之后再加 PDF）；
/// 3. 调用前先查 `file.sizeBytes` 等限制，读字节交给 picker 的 `readBytes`，
///    再按 `parser.supports(file)` 选解析器，失败统一抛
///    [DocumentImportException]，UI 按 [DocumentImportErrorKind] 出文案。
library;

import 'dart:typed_data';

/// 选中/待导入文件的元数据（平台无关，不含字节与文件系统句柄）。
///
/// [uri] 是不透明的平台定位符（如 `content://` 或文件路径），只有 app 层的
/// [DocumentPicker] 能解释它；底座与业务层只透传、不解析。
class DocumentFile {
  const DocumentFile({
    required this.name,
    this.mimeType,
    this.sizeBytes,
    this.uri,
    this.extension,
    this.metadata = const {},
  });

  /// 展示给用户 / 落盘用的文件名（带扩展名，如 `notes.md`）。
  final String name;

  /// MIME 类型（平台给不出时为 null）。
  final String? mimeType;

  /// 文件字节数（能拿到时用于大小校验；拿不到为 null）。
  final int? sizeBytes;

  /// 平台定位符，app 层 [DocumentPicker.readBytes] 用它读内容。
  final String? uri;

  /// 显式扩展名（不带点，小写）。null 时从 [name] 推断。
  final String? extension;

  /// 扩展元数据（下游可放自己的来源信息；契约不解释其内容）。
  final Map<String, Object?> metadata;

  /// 实际用于匹配解析器的扩展名（小写、不带点；无扩展名时为空串）。
  String get effectiveExtension {
    final raw = extension ?? _extensionOf(name);
    return raw.toLowerCase().replaceFirst(RegExp(r'^\.+'), '');
  }

  static String _extensionOf(String name) {
    final slash = name.lastIndexOf('/');
    final dot = name.lastIndexOf('.');
    if (dot <= slash + 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1);
  }
}

/// 文档解析结果（纯文本 + 可选结构化元数据）。
class DocumentParseResult {
  const DocumentParseResult({
    required this.text,
    this.title,
    this.truncated = false,
    this.warnings = const [],
    this.metadata = const {},
  });

  /// 解析出的纯文本（下游可直接喂对话 / 摘要；块切分由下游按需再做）。
  final String text;

  /// 文档标题（解析器能从内容里识别时给，否则可用文件名）。
  final String? title;

  /// 是否被解析器截断（例如超出字数上限；配合 [warnings] 提示用户）。
  final bool truncated;

  /// 非致命警告（例如部分页无法提取、编码回退）。
  final List<String> warnings;

  /// 结构化扩展信息（页数、编码、原格式等；契约不强行约定键）。
  final Map<String, Object?> metadata;
}

/// 文档导入失败的原因分类（UI 文案按它出，不靠解析错误字符串猜）。
enum DocumentImportErrorKind {
  /// 选择的文件类型没有解析器支持（例如选了 PDF 但还没接 PDF 解析器）。
  unsupportedType,

  /// 文件超过大小上限。
  fileTooLarge,

  /// 文件为空或只有空白。
  emptyFile,

  /// 读字节失败（权限、文件已删除、平台通道异常）。
  readFailed,

  /// 解析器内部失败（格式损坏、编码无法识别等）。
  parseFailed,

  /// 用户取消选择（不是错误，调用方静默处理即可）。
  cancelled,
}

/// 文档导入统一异常：所有失败路径都抛它（带 [kind] 与可展示的 [message]）。
class DocumentImportException implements Exception {
  const DocumentImportException(this.kind, this.message, {this.cause});

  final DocumentImportErrorKind kind;
  final String message;

  /// 底层异常（仅日志排查用，不要直接展示给用户）。
  final Object? cause;

  @override
  String toString() => 'DocumentImportException(${kind.name}): $message';
}

/// 平台文件选择器契约（由 app 层实现，底座不碰系统选择器）。
///
/// 示例：app 层用 iOS `UIDocumentPickerViewController` / Android SAF 实现
/// `pick`（取消返回 null）与 `readBytes`（用 [DocumentFile.uri] 读字节）。
abstract interface class DocumentPicker {
  /// 打开系统选择器，只返回元数据；用户取消返回 null。
  ///
  /// [acceptedExtensions] 是不带点的扩展名（如 `['txt', 'md']`），
  /// 平台不支持按扩展名过滤时忽略即可。
  Future<DocumentFile?> pick({
    List<String> acceptedExtensions = const [],
  });

  /// 读取选中文件的全部字节。读不到抛 [DocumentImportException.readFailed]。
  Future<Uint8List> readBytes(DocumentFile file);
}

/// 单格式文档解析器契约（由下游按需实现，不强制依赖任何第三方库）。
///
/// 实现示例（txt / md 无需新依赖）：
/// ```dart
/// class MarkdownDocumentParser implements DocumentParser {
///   @override
///   bool supports(DocumentFile file) =>
///       const {'md', 'markdown'}.contains(file.effectiveExtension);
///
///   @override
///   Future<DocumentParseResult> parse(DocumentFile file, Uint8List bytes) async {
///     try {
///       return DocumentParseResult(text: utf8.decode(bytes));
///     } on FormatException catch (e) {
///       throw DocumentImportException(
///         DocumentImportErrorKind.parseFailed,
///         '文件不是有效的 UTF-8 文本',
///         cause: e,
///       );
///     }
///   }
/// }
/// ```
///
/// 后续接 PDF：新增一个 `PdfDocumentParser implements DocumentParser`
/// （`supports` 判断 `pdf` / `application/pdf`，`parse` 调拍板后的依赖），
/// 调用方与 UI 不用改。
abstract interface class DocumentParser {
  /// 是否能解析该文件（看 [DocumentFile.effectiveExtension] / `mimeType`）。
  bool supports(DocumentFile file);

  /// 解析文件字节。无法解析时抛 [DocumentImportException]
  /// （类型不支持用 `unsupportedType`，格式损坏用 `parseFailed`）。
  Future<DocumentParseResult> parse(DocumentFile file, Uint8List bytes);
}
