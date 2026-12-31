/// 端侧（on-device）本地模型规格 —— 纯数据，不含任何平台代码。
///
/// 注意区分：`AgentMode.local` 指的是「端上直连云端 API（key 在端上）」，
/// 不是本地推理；本地推理一律用 `Local*` 前缀（LocalModelSpec /
/// LocalModelProvider / LocalModelPlatform），见 `docs/LOCAL_AI.md`。
///
/// 真实模型的 id / 下载源 / sha256 / 许可由产品在可联网环境确认后写入；
/// 本文件的字段形状对齐 Trace iOS `LocalAIModelSpec.swift`，demo 与测试里的
/// 数值只是示例，标了「示例」。
class LocalModelSpec {
  const LocalModelSpec({
    required this.id,
    required this.displayName,
    required this.version,
    required this.quantization,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadUrl,
    this.estimatedRuntimeMemoryBytes,
    this.minimumPhysicalMemoryBytes,
    this.minimumOsVersion,
    this.licenseName,
  });

  /// 稳定 ID（如 `qwen3-1.7b-4bit`），用于存储目录与状态键。
  final String id;

  /// 设置页 / 下载提示里展示的名字。
  final String displayName;

  /// 模型版本（权重版本或目录版本，如 `2026-09`）。
  final String version;

  /// 量化格式（如 `4bit`、`q4_K_M`），不同后端格式不同。
  final String quantization;

  /// 模型文件总大小（字节）。
  final int sizeBytes;

  /// 模型文件校验和（64 位十六进制 SHA-256）。
  final String sha256;

  /// 下载地址（必须 https）。
  final String downloadUrl;

  /// 预估运行内存（字节）；仅展示与诊断用，不参与设备准入判断。
  final int? estimatedRuntimeMemoryBytes;

  /// 最低物理内存要求（字节）；低于它的设备走 `deviceUnsupported`。
  ///
  /// 对齐 Trace `LocalAIDeviceSupport.largeModelMemory = 4_500_000_000`
  /// （6GB 机型在 iOS 上实际报约 4.98GiB，阈值不能按 6GB 写）。
  final int? minimumPhysicalMemoryBytes;

  /// 最低系统版本（如 `iOS 17.0` / `Android 12`），仅展示与诊断用。
  final String? minimumOsVersion;

  /// 权重许可证名（如 `Apache-2.0`）。
  final String? licenseName;

  /// 形状校验：返回所有问题（空列表 = 合法）。
  ///
  /// 为什么不放构造函数：纯数据类保持 `const`，校验在下载/配置边界显式调用。
  List<String> validationErrors() {
    final errors = <String>[];
    if (id.trim().isEmpty) errors.add('id 不能为空');
    if (displayName.trim().isEmpty) errors.add('displayName 不能为空');
    if (version.trim().isEmpty) errors.add('version 不能为空');
    if (quantization.trim().isEmpty) errors.add('quantization 不能为空');
    if (sizeBytes <= 0) errors.add('sizeBytes 必须大于 0');
    if (!_sha256Pattern.hasMatch(sha256)) {
      errors.add('sha256 必须是 64 位十六进制');
    }
    if (!downloadUrl.startsWith('https://') || downloadUrl.length <= 8) {
      errors.add('downloadUrl 必须是 https 地址');
    }
    final runtimeMemory = estimatedRuntimeMemoryBytes;
    if (runtimeMemory != null && runtimeMemory <= 0) {
      errors.add('estimatedRuntimeMemoryBytes 必须大于 0');
    }
    final minimumMemory = minimumPhysicalMemoryBytes;
    if (minimumMemory != null && minimumMemory <= 0) {
      errors.add('minimumPhysicalMemoryBytes 必须大于 0');
    }
    return errors;
  }

  bool get isValid => validationErrors().isEmpty;

  /// 校验失败直接抛 [ArgumentError]（含全部问题，便于定位）。
  void validate() {
    final errors = validationErrors();
    if (errors.isNotEmpty) {
      throw ArgumentError('LocalModelSpec($id) 非法：${errors.join('；')}');
    }
  }

  static final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

  @override
  bool operator ==(Object other) =>
      other is LocalModelSpec &&
      other.id == id &&
      other.displayName == displayName &&
      other.version == version &&
      other.quantization == quantization &&
      other.sizeBytes == sizeBytes &&
      other.sha256 == sha256 &&
      other.downloadUrl == downloadUrl &&
      other.estimatedRuntimeMemoryBytes == estimatedRuntimeMemoryBytes &&
      other.minimumPhysicalMemoryBytes == minimumPhysicalMemoryBytes &&
      other.minimumOsVersion == minimumOsVersion &&
      other.licenseName == licenseName;

  @override
  int get hashCode => Object.hash(
    id,
    displayName,
    version,
    quantization,
    sizeBytes,
    sha256,
    downloadUrl,
    estimatedRuntimeMemoryBytes,
    minimumPhysicalMemoryBytes,
    minimumOsVersion,
    licenseName,
  );

  @override
  String toString() => 'LocalModelSpec($id, $version, $quantization)';
}
