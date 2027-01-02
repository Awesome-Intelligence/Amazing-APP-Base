import 'dart:async';
import 'dart:convert';

import 'ai_connection_test.dart';
import 'model_provider.dart';
import 'provider_catalog.dart';
import 'secure_key_store.dart';

/// 一组零 Flutter 依赖的监听回调（与 kit-agent 其它控制器同形）。
class _Listeners {
  final List<void Function()> _listeners = [];

  void add(void Function() listener) {
    if (!_listeners.contains(listener)) _listeners.add(listener);
  }

  void remove(void Function() listener) => _listeners.remove(listener);

  void notify() {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }

  void clear() => _listeners.clear();
}

/// 非敏感的服务商选择（可落普通配置文件；API Key 不进这里）。
class AiProviderSelection {
  const AiProviderSelection({
    this.providerId = defaultAiProviderId,
    this.modelId = '',
    this.customBaseUrl = '',
    this.customModelId = '',
  });

  final String providerId;
  final String modelId;
  final String customBaseUrl;
  final String customModelId;

  AiProviderSelection copyWith({
    String? providerId,
    String? modelId,
    String? customBaseUrl,
    String? customModelId,
  }) {
    return AiProviderSelection(
      providerId: providerId ?? this.providerId,
      modelId: modelId ?? this.modelId,
      customBaseUrl: customBaseUrl ?? this.customBaseUrl,
      customModelId: customModelId ?? this.customModelId,
    );
  }

  Map<String, Object?> toJson() => {
    'providerId': providerId,
    'modelId': modelId,
    'customBaseUrl': customBaseUrl,
    'customModelId': customModelId,
  };

  static AiProviderSelection fromJson(Object? json) {
    if (json is! Map) return const AiProviderSelection();
    String str(Object? v) => v is String ? v : '';
    return AiProviderSelection(
      providerId: str(json['providerId']).isEmpty
          ? defaultAiProviderId
          : str(json['providerId']),
      modelId: str(json['modelId']),
      customBaseUrl: str(json['customBaseUrl']),
      customModelId: str(json['customModelId']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiProviderSelection &&
      other.providerId == providerId &&
      other.modelId == modelId &&
      other.customBaseUrl == customBaseUrl &&
      other.customModelId == customModelId;

  @override
  int get hashCode =>
      Object.hash(providerId, modelId, customBaseUrl, customModelId);
}

/// 默认服务商：保持既有行为（Anthropic + 默认模型），下游不用改就不会变。
const String defaultAiProviderId = 'anthropic';

/// 运行时最终配置：下游拿它造 `DartAgentRuntime` / `createAgentRuntime`。
///
/// [apiKey] 只在内存里传给运行时；`toString` 已脱敏，禁止打印整对象。
class AiProviderRuntimeConfig {
  const AiProviderRuntimeConfig({
    required this.providerId,
    required this.provider,
    required this.model,
    required this.baseUrl,
    required this.apiKey,
    required this.authMethod,
  });

  final String providerId;
  final ModelProvider provider;
  final String model;
  final String baseUrl;
  final String apiKey;
  final ProviderAuthMethod authMethod;

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  @override
  String toString() =>
      'AiProviderRuntimeConfig(provider=$providerId, protocol=${provider.id}, '
      'model=$model, baseUrl=$baseUrl, apiKey=${hasApiKey ? '***' : '—'})';
}

/// 当前供应商的可用状态（UI 用；四语言文案在 kit 的 KitStrings）。
enum AiProviderStatus {
  /// 缺 key / 缺 baseUrl / 缺模型。
  notConfigured,
  /// 配置完整但还没测试过连接。
  configured,
  /// 最近一次连接测试成功（配置未再改动）。
  verified,
  /// 最近一次连接测试失败（配置未再改动）。
  failed,
}

/// 多供应商设置控制器（纯 Dart）：每供应商独立 key 安全存储、选择持久化、
/// 连接测试、掩码显示、运行时配置生成。
///
/// 不碰 Flutter；UI 用 `addListener` / `removeListener` 订阅。
/// API Key 只进注入的 [SecureKeyStore]，内存里保留一份用于掩码与构造运行时，
/// 不写日志、不进配置文件、导出 `toString` 全部脱敏。
class AiProviderSettingsController {
  AiProviderSettingsController({
    SecureKeyStore? keyStore,
    Future<String?> Function()? readConfig,
    Future<void> Function(String? content)? writeConfig,
    AiConnectionTester? connectionTester,
    this.defaultProviderId = defaultAiProviderId,
    Duration testTimeout = const Duration(seconds: 15),
  }) : keyStore = keyStore ?? MemorySecureKeyStore(),
       connectionTester = connectionTester ?? HttpAiConnectionTester(),
       _testTimeout = testTimeout {
    final box = _MemoryConfigBox();
    _readConfig = readConfig ?? box.read;
    _writeConfig = writeConfig ?? box.write;
    _ready = _load();
  }

  final SecureKeyStore keyStore;
  final AiConnectionTester connectionTester;
  final String defaultProviderId;
  final Duration _testTimeout;
  late final Future<String?> Function() _readConfig;
  late final Future<void> Function(String? content) _writeConfig;
  final _Listeners _listeners = _Listeners();

  AiProviderSelection _selection = const AiProviderSelection();
  final Map<String, String> _keys = {};
  final Map<String, bool> _keyLoaded = {};
  Future<void>? _ready;
  Future<void> _pendingWrite = Future<void>.value();
  bool _testing = false;
  AiConnectionTestResult? _lastResult;
  String? _lastTestProviderId;
  String? _lastTestFingerprint;
  bool _disposed = false;

  /// 启动加载完成（读取非敏感配置与各供应商 key 槽位）。
  Future<void> get ready => _ready!;

  AiProviderSelection get selection => _selection;

  ProviderPreset get preset =>
      providerPresetById(_selection.providerId) ??
      providerPresetById(defaultProviderId) ??
      providerCatalog.first;

  bool get isCustomEndpoint => preset.isCustomEndpoint;

  /// 生效的模型 ID（预设：选了就用选中的，否则默认；自定义：手填）。
  String get effectiveModelId {
    if (isCustomEndpoint) return _selection.customModelId.trim();
    final explicit = _selection.modelId.trim();
    if (explicit.isNotEmpty) return explicit;
    return preset.defaultModel;
  }

  /// 生效的 Base URL（自定义端点用用户填的）。
  String get effectiveBaseUrl {
    if (isCustomEndpoint) return _selection.customBaseUrl.trim();
    return preset.baseUrl;
  }

  ProviderModelPreset? get effectiveModelPreset =>
      isCustomEndpoint ? null : preset.modelById(effectiveModelId);

  /// 当前供应商是否已存 key。
  bool get hasCurrentKey => hasKey(preset.id);

  bool hasKey(String providerId) => (_keys[providerId] ?? '').trim().isNotEmpty;

  /// 当前供应商 key 的掩码（未配置返回空串）。
  String get maskedCurrentKey => maskedKeyFor(preset.id);

  String maskedKeyFor(String providerId) => maskApiKey(_keys[providerId]);

  /// 取原始 key（仅用于构造运行时；调用方不得打印/落盘）。
  String apiKeyFor(String providerId) => _keys[providerId] ?? '';

  /// 配置是否完整：baseUrl + 模型 + key（自定义端点允许无 key，适配本地服务）。
  bool get isConfigured {
    if (effectiveBaseUrl.isEmpty || effectiveModelId.isEmpty) return false;
    if (isCustomEndpoint) return true;
    return hasCurrentKey;
  }

  bool get isTesting => _testing;

  AiConnectionTestResult? get lastTestResult => _lastResult;

  /// 当前供应商的可用状态。
  AiProviderStatus get status {
    if (!isConfigured) return AiProviderStatus.notConfigured;
    final result = _lastResult;
    if (result == null ||
        _lastTestProviderId != preset.id ||
        _lastTestFingerprint != _currentFingerprint()) {
      return AiProviderStatus.configured;
    }
    return result.ok ? AiProviderStatus.verified : AiProviderStatus.failed;
  }

  String _currentFingerprint() {
    return [
      preset.id,
      effectiveBaseUrl,
      effectiveModelId,
      _keys[preset.id] ?? '',
    ].join('\u0000');
  }

  Future<void> _load() async {
    try {
      final raw = await _readConfig();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        final loaded = AiProviderSelection.fromJson(decoded);
        _selection = providerPresetById(loaded.providerId) == null
            ? AiProviderSelection(providerId: defaultProviderId)
            : loaded;
      }
    } catch (_) {
      _selection = AiProviderSelection(providerId: defaultProviderId);
    }
    // 预读所有供应商的 key 槽位（用于列表/掩码显示；读失败当未配置）。
    await Future.wait([
      for (final p in providerCatalog)
        () async {
          try {
            final value = await keyStore.read(slotFor(p.id));
            if (value != null && value.trim().isNotEmpty) {
              _keys[p.id] = value.trim();
            }
            _keyLoaded[p.id] = true;
          } catch (_) {
            _keyLoaded[p.id] = true;
          }
        }(),
    ]);
    _notify();
  }

  static String slotFor(String providerId) =>
      'ai_provider.${providerId.trim().toLowerCase()}.api_key';

  void _persist() {
    final payload = jsonEncode(_selection.toJson());
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await _writeConfig(payload);
      } catch (_) {
        // 非敏感选择落盘失败不拦业务；下次操作会再写。
      }
    });
  }

  Future<void> flush() => _pendingWrite;

  void _resetTestResult() {
    _lastResult = null;
    _lastTestProviderId = null;
    _lastTestFingerprint = null;
  }

  void _notify() {
    if (!_disposed) _listeners.notify();
  }

  /// 切换供应商；模型重置为新预设的默认模型（自定义端点清空模型选择）。
  void selectProvider(String providerId) {
    final next = providerPresetById(providerId);
    if (next == null) return;
    if (_selection.providerId == next.id) return;
    _selection = _selection.copyWith(
      providerId: next.id,
      modelId: next.isCustomEndpoint ? '' : next.defaultModel,
    );
    _resetTestResult();
    _persist();
    _notify();
  }

  /// 选择预设模型（仅非自定义端点）。
  void selectModel(String modelId) {
    if (isCustomEndpoint) return;
    final preset = this.preset;
    if (preset.modelById(modelId) == null) return;
    if (_selection.modelId == modelId) return;
    _selection = _selection.copyWith(modelId: modelId);
    _resetTestResult();
    _persist();
    _notify();
  }

  /// 非自定义端点下手动指定任意模型 ID（目录之外的私有 / 新模型）。
  ///
  /// 目录内模型仍走 [selectModel]；本方法不校验目录，只要求非空
  /// （自定义端点的模型 ID 仍走 [setCustomModelId]）。
  void selectCustomModelId(String modelId) {
    if (isCustomEndpoint) {
      setCustomModelId(modelId);
      return;
    }
    final value = modelId.trim();
    if (value.isEmpty || _selection.modelId == value) return;
    _selection = _selection.copyWith(modelId: value);
    _resetTestResult();
    _persist();
    _notify();
  }

  /// 自定义端点 Base URL。
  void setCustomBaseUrl(String url) {
    if (_selection.customBaseUrl == url) return;
    _selection = _selection.copyWith(customBaseUrl: url);
    _resetTestResult();
    _persist();
    _notify();
  }

  /// 自定义端点模型 ID。
  void setCustomModelId(String modelId) {
    if (_selection.customModelId == modelId) return;
    _selection = _selection.copyWith(customModelId: modelId);
    _resetTestResult();
    _persist();
    _notify();
  }

  /// 保存某供应商的 API Key（独立槽位；空串不保存，返回 false）。
  Future<bool> saveApiKey(String providerId, String apiKey) async {
    final value = apiKey.trim();
    if (value.isEmpty) return false;
    await keyStore.write(slotFor(providerId), value);
    _keys[providerId] = value;
    _keyLoaded[providerId] = true;
    if (providerId == preset.id) _resetTestResult();
    _notify();
    return true;
  }

  /// 清除某供应商的 API Key。
  Future<void> clearApiKey(String providerId) async {
    await keyStore.delete(slotFor(providerId));
    _keys.remove(providerId);
    _keyLoaded[providerId] = true;
    if (providerId == preset.id) _resetTestResult();
    _notify();
  }

  /// 生成当前运行时配置；配置不完整返回 null。
  AiProviderRuntimeConfig? buildRuntimeConfig() {
    if (!isConfigured) return null;
    return AiProviderRuntimeConfig(
      providerId: preset.id,
      provider: preset.protocol,
      model: effectiveModelId,
      baseUrl: effectiveBaseUrl,
      apiKey: isCustomEndpoint ? (_keys[preset.id] ?? '') : apiKeyFor(preset.id),
      authMethod: preset.authMethod,
    );
  }

  /// 测试当前供应商连接（用已保存的 key）。
  ///
  /// 配置不完整时本地直接返回 `invalidConfiguration`，不发网络请求。
  Future<AiConnectionTestResult> testConnection() async {
    if (_testing) {
      return _lastResult ??
          const AiConnectionTestResult(
            status: AiConnectionTestStatus.invalidConfiguration,
            message: '测试进行中',
          );
    }
    final preset = this.preset;
    final baseUrl = effectiveBaseUrl;
    final modelId = effectiveModelId;
    final apiKey = isCustomEndpoint ? (_keys[preset.id] ?? '') : apiKeyFor(preset.id);

    AiConnectionTestResult invalid(String message) => AiConnectionTestResult(
      status: AiConnectionTestStatus.invalidConfiguration,
      message: message,
      providerId: preset.id,
      model: modelId,
    );

    if (baseUrl.isEmpty) {
      final r = invalid('缺少 Base URL');
      _setTestResult(r, preset.id);
      return r;
    }
    if (modelId.isEmpty) {
      final r = invalid('缺少模型 ID');
      _setTestResult(r, preset.id);
      return r;
    }
    if (!isCustomEndpoint && apiKey.trim().isEmpty) {
      final r = invalid('缺少 API Key');
      _setTestResult(r, preset.id);
      return r;
    }

    final request = AiConnectionTestRequest(
      providerId: preset.id,
      protocol: preset.protocol,
      baseUrl: baseUrl,
      model: modelId,
      apiKey: apiKey,
      authMethod: preset.authMethod,
      timeout: _testTimeout,
    );
    _testing = true;
    _notify();
    AiConnectionTestResult result;
    try {
      result = await connectionTester.test(request);
    } catch (e) {
      result = AiConnectionTestResult(
        status: AiConnectionTestStatus.networkError,
        message: redactSecrets(e.toString(), apiKey),
        providerId: preset.id,
        model: modelId,
      );
    }
    _testing = false;
    _setTestResult(result, preset.id);
    return result;
  }

  void _setTestResult(AiConnectionTestResult result, String providerId) {
    _lastResult = result;
    _lastTestProviderId = providerId;
    _lastTestFingerprint = _currentFingerprint();
    _notify();
  }

  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _listeners.clear();
  }
}

/// 默认内存配置盒：每个控制器实例一份，避免测试间共享静态状态。
class _MemoryConfigBox {
  String? _content;

  Future<String?> read() async => _content;

  Future<void> write(String? content) async {
    _content = content;
  }
}
