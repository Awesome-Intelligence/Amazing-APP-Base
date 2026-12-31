import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'model_provider.dart';
import 'provider_catalog.dart';

/// 连接测试结果分类（UI 按它出四语言文案，不解析 message 字符串）。
enum AiConnectionTestStatus {
  /// 2xx：端点可达、鉴权通过、模型可用。
  success,
  /// 401：API Key 无效 / 过期。
  unauthorized,
  /// 403：Key 无权限或账号受限。
  forbidden,
  /// 404：端点路径或模型不存在。
  notFound,
  /// 429：限流 / 额度不足。
  rateLimited,
  /// 5xx：服务端错误。
  serverError,
  /// 其它 4xx：请求被拒（参数 / 模型名等）。
  requestError,
  /// 网络不可达 / DNS / TLS 失败。
  networkError,
  /// 请求超时。
  timeout,
  /// 本地配置不完整（缺 baseUrl / model / key 或 URL 非法）。
  invalidConfiguration,
  /// 该协议不走 HTTP 连接测试（如 Bedrock）。
  unsupported,
}

/// 一次连接测试的结果。**不携带 API Key**，`message` 已做脱敏与截断。
class AiConnectionTestResult {
  const AiConnectionTestResult({
    required this.status,
    this.httpStatus,
    this.message = '',
    this.latencyMs,
    this.providerId,
    this.model,
  });

  final AiConnectionTestStatus status;
  final int? httpStatus;
  final String message;
  final int? latencyMs;
  final String? providerId;
  final String? model;

  bool get ok => status == AiConnectionTestStatus.success;

  @override
  String toString() =>
      'AiConnectionTestResult($status, http=${httpStatus ?? '-'}, '
      'latency=${latencyMs ?? '-'}ms, provider=$providerId, model=$model, '
      'message=$message)';
}

/// 连接测试请求：完全由调用方组装，tester 不读全局配置。
class AiConnectionTestRequest {
  const AiConnectionTestRequest({
    required this.providerId,
    required this.protocol,
    required this.baseUrl,
    required this.model,
    required this.apiKey,
    this.authMethod = ProviderAuthMethod.bearer,
    this.timeout = const Duration(seconds: 15),
  });

  final String providerId;
  final ModelProvider protocol;
  final String baseUrl;
  final String model;
  final String apiKey;
  final ProviderAuthMethod authMethod;
  final Duration timeout;
}

/// 连接测试抽象：真实实现 [HttpAiConnectionTester]，测试 / demo 可注入假实现。
abstract interface class AiConnectionTester {
  Future<AiConnectionTestResult> test(AiConnectionTestRequest request);
}

/// 假实现：按脚本返回结果并记录请求（不联网、不花钱）。
class FakeAiConnectionTester implements AiConnectionTester {
  FakeAiConnectionTester({AiConnectionTestResult? result})
    : result =
          result ??
          const AiConnectionTestResult(status: AiConnectionTestStatus.success);

  AiConnectionTestResult result;
  final List<AiConnectionTestRequest> requests = [];

  @override
  Future<AiConnectionTestResult> test(AiConnectionTestRequest request) async {
    requests.add(request);
    return AiConnectionTestResult(
      status: result.status,
      httpStatus: result.httpStatus,
      message: result.message,
      latencyMs: result.latencyMs ?? 12,
      providerId: request.providerId,
      model: request.model,
    );
  }
}

/// 真实连接测试：发一次最小请求（1 token），按 HTTP 状态分类。
///
/// - 不打印、不返回 API Key；响应里的 key 也会被 [redactSecrets] 抹掉；
/// - 支持 OpenAI / OpenAI 兼容 / Anthropic / Gemini / OpenAI Responses；
/// - Bedrock 需要 SigV4 签名，标记 [AiConnectionTestStatus.unsupported]。
class HttpAiConnectionTester implements AiConnectionTester {
  HttpAiConnectionTester({http.Client? client}) : _client = client;

  final http.Client? _client;

  @override
  Future<AiConnectionTestResult> test(AiConnectionTestRequest request) async {
    final base = request.baseUrl.trim();
    final model = request.model.trim();
    final apiKey = request.apiKey.trim();
    if (base.isEmpty || model.isEmpty) {
      return _fail(
        request,
        AiConnectionTestStatus.invalidConfiguration,
        message: '缺少 Base URL 或模型 ID',
      );
    }
    final baseUri = Uri.tryParse(base);
    if (baseUri == null ||
        !baseUri.hasScheme ||
        (baseUri.scheme != 'http' && baseUri.scheme != 'https') ||
        baseUri.host.isEmpty) {
      return _fail(
        request,
        AiConnectionTestStatus.invalidConfiguration,
        message: 'Base URL 格式不正确（需 http/https）',
      );
    }
    if (request.protocol == ModelProvider.bedrock) {
      return _fail(
        request,
        AiConnectionTestStatus.unsupported,
        message: 'Bedrock 连接测试暂未支持',
      );
    }
    final allowEmptyKey = request.providerId == customEndpointPresetId;
    if (!allowEmptyKey &&
        apiKey.isEmpty &&
        request.protocol != ModelProvider.gemini) {
      return _fail(
        request,
        AiConnectionTestStatus.invalidConfiguration,
        message: '缺少 API Key',
      );
    }

    final _Probe probe;
    try {
      probe = _buildProbe(request, base, model, apiKey);
    } on ArgumentError catch (e) {
      return _fail(
        request,
        AiConnectionTestStatus.invalidConfiguration,
        message: e.message?.toString() ?? '请求配置不合法',
      );
    }

    final sw = Stopwatch()..start();
    final client = _client ?? http.Client();
    try {
      final response = await client
          .post(probe.uri, headers: probe.headers, body: jsonEncode(probe.body))
          .timeout(request.timeout);
      sw.stop();
      final status = _statusFor(response.statusCode);
      final message = status == AiConnectionTestStatus.success
          ? ''
          : _extractMessage(response.body, apiKey);
      return AiConnectionTestResult(
        status: status,
        httpStatus: response.statusCode,
        message: message,
        latencyMs: sw.elapsedMilliseconds,
        providerId: request.providerId,
        model: model,
      );
    } on TimeoutException {
      return _fail(
        request,
        AiConnectionTestStatus.timeout,
        message: '请求超时',
        latencyMs: sw.elapsedMilliseconds,
      );
    } catch (e) {
      return _fail(
        request,
        AiConnectionTestStatus.networkError,
        message: redactSecrets(e.toString(), apiKey),
        latencyMs: sw.elapsedMilliseconds,
      );
    } finally {
      if (_client == null) client.close();
    }
  }

  static _Probe _buildProbe(
    AiConnectionTestRequest request,
    String base,
    String model,
    String apiKey,
  ) {
    String trimSlash(String value) {
      var out = value;
      while (out.endsWith('/')) {
        out = out.substring(0, out.length - 1);
      }
      return out;
    }

    String stripSuffix(String value, String suffix) => value.endsWith(suffix)
        ? value.substring(0, value.length - suffix.length)
        : value;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    void applyAuth() {
      if (apiKey.isEmpty) return;
      switch (request.authMethod) {
        case ProviderAuthMethod.bearer:
          headers['Authorization'] = 'Bearer $apiKey';
        case ProviderAuthMethod.xApiKey:
          headers['x-api-key'] = apiKey;
        case ProviderAuthMethod.xGoogApiKey:
          headers['x-goog-api-key'] = apiKey;
      }
    }

    switch (request.protocol) {
      case ModelProvider.openAi:
      case ModelProvider.openAiCompatible:
        applyAuth();
        final root = trimSlash(stripSuffix(trimSlash(base), '/chat/completions'));
        return _Probe(
          uri: Uri.parse('$root/chat/completions'),
          headers: headers,
          body: {
            'model': model,
            'messages': [
              {'role': 'user', 'content': 'ping'},
            ],
            'max_tokens': 1,
            'stream': false,
          },
        );
      case ModelProvider.openAiResponses:
        applyAuth();
        final root = trimSlash(stripSuffix(trimSlash(base), '/responses'));
        return _Probe(
          uri: Uri.parse('$root/responses'),
          headers: headers,
          body: {
            'model': model,
            'input': 'ping',
            'max_output_tokens': 1,
          },
        );
      case ModelProvider.anthropic:
        headers['anthropic-version'] = '2023-06-01';
        applyAuth();
        final root = trimSlash(stripSuffix(trimSlash(base), '/v1'));
        return _Probe(
          uri: Uri.parse('$root/v1/messages'),
          headers: headers,
          body: {
            'model': model,
            'max_tokens': 1,
            'messages': [
              {'role': 'user', 'content': 'ping'},
            ],
          },
        );
      case ModelProvider.gemini:
        applyAuth();
        final root = trimSlash(stripSuffix(trimSlash(base), '/v1beta'));
        return _Probe(
          uri: Uri.parse(
            '$root/v1beta/models/${Uri.encodeComponent(model)}:generateContent',
          ),
          headers: headers,
          body: {
            'contents': [
              {
                'parts': [
                  {'text': 'ping'},
                ],
              },
            ],
          },
        );
      case ModelProvider.bedrock:
        throw ArgumentError('Bedrock 连接测试暂未支持');
    }
  }

  static AiConnectionTestStatus _statusFor(int code) {
    if (code >= 200 && code < 300) return AiConnectionTestStatus.success;
    if (code == 401) return AiConnectionTestStatus.unauthorized;
    if (code == 403) return AiConnectionTestStatus.forbidden;
    if (code == 404) return AiConnectionTestStatus.notFound;
    if (code == 429) return AiConnectionTestStatus.rateLimited;
    if (code >= 500) return AiConnectionTestStatus.serverError;
    return AiConnectionTestStatus.requestError;
  }

  static String _extractMessage(String body, String apiKey) {
    var raw = body.trim();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] is String) {
          raw = err['message'] as String;
        } else if (err is String) {
          raw = err;
        } else if (decoded['message'] is String) {
          raw = decoded['message'] as String;
        } else if (decoded['base_resp'] is Map &&
            (decoded['base_resp'] as Map)['status_msg'] is String) {
          raw = (decoded['base_resp'] as Map)['status_msg'] as String;
        }
      }
    } catch (_) {
      // 非 JSON 响应：保留截断后的原文。
    }
    raw = redactSecrets(raw, apiKey).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (raw.length > 200) raw = '${raw.substring(0, 200)}…';
    return raw;
  }

  static AiConnectionTestResult _fail(
    AiConnectionTestRequest request,
    AiConnectionTestStatus status, {
    String message = '',
    int? latencyMs,
  }) {
    return AiConnectionTestResult(
      status: status,
      message: message,
      latencyMs: latencyMs,
      providerId: request.providerId,
      model: request.model,
    );
  }
}

class _Probe {
  const _Probe({required this.uri, required this.headers, required this.body});

  final Uri uri;
  final Map<String, String> headers;
  final Map<String, Object?> body;
}

/// 把文本里可能出现的 API Key 抹掉（响应体 / 异常信息都会过一遍）。
String redactSecrets(String text, String apiKey) {
  var out = text;
  final key = apiKey.trim();
  if (key.length >= 4) {
    out = out.replaceAll(key, '***');
  }
  out = out.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]{4,}'),
    'Bearer ***',
  );
  out = out.replaceAll(RegExp(r'sk-[A-Za-z0-9_-]{6,}'), 'sk-***');
  return out;
}
