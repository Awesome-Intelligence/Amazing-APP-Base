import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:kit_agent/kit_agent.dart';

AiConnectionTestRequest _req({
  String providerId = 'deepseek',
  ModelProvider protocol = ModelProvider.openAiCompatible,
  String baseUrl = 'https://api.deepseek.com',
  String model = 'deepseek-flash',
  String apiKey = 'sk-fake-key-1234567890',
  ProviderAuthMethod auth = ProviderAuthMethod.bearer,
  Duration timeout = const Duration(seconds: 2),
}) => AiConnectionTestRequest(
  providerId: providerId,
  protocol: protocol,
  baseUrl: baseUrl,
  model: model,
  apiKey: apiKey,
  authMethod: auth,
  timeout: timeout,
);

void main() {
  group('HttpAiConnectionTester', () {
    test('200 → success，OpenAI 兼容请求路径/头/体正确且不泄漏 key', () async {
      late http.Request captured;
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async {
          captured = request;
          return http.Response('{"choices":[]}', 200);
        }),
      );
      final result = await tester.test(_req());
      expect(result.status, AiConnectionTestStatus.success);
      expect(result.ok, isTrue);
      expect(result.httpStatus, 200);
      expect(result.providerId, 'deepseek');
      expect(result.model, 'deepseek-flash');
      expect(result.latencyMs, isNotNull);
      expect(captured.url.toString(), 'https://api.deepseek.com/chat/completions');
      expect(captured.headers['Authorization'], 'Bearer sk-fake-key-1234567890');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['model'], 'deepseek-flash');
      expect(body['max_tokens'], 1);
      expect(body['stream'], false);
      expect(result.message, isEmpty);
    });

    test('401/403/404/429/500/400 分类与错误信息脱敏', () async {
      final cases = <int, AiConnectionTestStatus>{
        401: AiConnectionTestStatus.unauthorized,
        403: AiConnectionTestStatus.forbidden,
        404: AiConnectionTestStatus.notFound,
        429: AiConnectionTestStatus.rateLimited,
        500: AiConnectionTestStatus.serverError,
        400: AiConnectionTestStatus.requestError,
      };
      for (final entry in cases.entries) {
        final tester = HttpAiConnectionTester(
          client: MockClient((request) async {
            return http.Response(
              jsonEncode({
                'error': {
                  'message':
                      'bad key sk-fake-key-1234567890 '
                      'Bearer sk-fake-key-1234567890',
                },
              }),
              entry.key,
            );
          }),
        );
        final result = await tester.test(_req());
        expect(result.status, entry.value, reason: 'HTTP ${entry.key}');
        expect(result.ok, isFalse);
        expect(result.httpStatus, entry.key);
        expect(result.message, isNot(contains('sk-fake-key-1234567890')));
        expect(result.toString(), isNot(contains('sk-fake-key-1234567890')));
      }
    });

    test('MiniMax base_resp.status_msg 会被提取并截断', () async {
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'base_resp': {'status_code': 1004, 'status_msg': 'authorization failed'},
            }),
            401,
          );
        }),
      );
      final result = await tester.test(
        _req(
          providerId: 'minimax',
          baseUrl: 'https://api.minimax.cn/v1',
          model: 'MiniMax-M4',
        ),
      );
      expect(result.status, AiConnectionTestStatus.unauthorized);
      expect(result.message, 'authorization failed');
    });

    test('超时 → timeout;网络异常 → networkError', () async {
      final slow = HttpAiConnectionTester(
        client: MockClient((request) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
      );
      final timedOut = await slow.test(
        _req(timeout: const Duration(milliseconds: 20)),
      );
      expect(timedOut.status, AiConnectionTestStatus.timeout);

      final broken = HttpAiConnectionTester(
        client: MockClient((request) async {
          throw http.ClientException('Connection refused');
        }),
      );
      final net = await broken.test(_req());
      expect(net.status, AiConnectionTestStatus.networkError);
      expect(net.message, contains('Connection refused'));
    });

    test('配置不完整本地直接失败，不发请求', () async {
      var calls = 0;
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      for (final request in [
        _req(baseUrl: ''),
        _req(model: ''),
        _req(apiKey: ''),
        _req(baseUrl: 'not a url'),
        _req(protocol: ModelProvider.anthropic, apiKey: ''),
      ]) {
        final r = await tester.test(request);
        expect(r.status, AiConnectionTestStatus.invalidConfiguration);
      }
      expect(calls, 0);
    });

    test('自定义 OpenAI 兼容端点允许空 key（本地服务）', () async {
      late http.Request captured;
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async {
          captured = request;
          return http.Response('{}', 200);
        }),
      );
      final result = await tester.test(
        _req(
          providerId: customEndpointPresetId,
          baseUrl: 'http://127.0.0.1:11434/v1',
          model: 'llama3',
          apiKey: '',
        ),
      );
      expect(result.ok, isTrue);
      expect(captured.headers.containsKey('Authorization'), isFalse);
      expect(
        captured.url.toString(),
        'http://127.0.0.1:11434/v1/chat/completions',
      );
    });

    test('Anthropic / Gemini / Responses 路径与头', () async {
      final requests = <http.Request>[];
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async {
          requests.add(request);
          return http.Response('{}', 200);
        }),
      );
      await tester.test(
        _req(
          protocol: ModelProvider.anthropic,
          baseUrl: 'https://api.anthropic.com',
          model: 'claude-opus-5-5',
          auth: ProviderAuthMethod.xApiKey,
        ),
      );
      await tester.test(
        _req(
          protocol: ModelProvider.gemini,
          baseUrl: 'https://generativelanguage.googleapis.com',
          model: 'gemini-2.5-pro',
          auth: ProviderAuthMethod.xGoogApiKey,
        ),
      );
      await tester.test(
        _req(
          protocol: ModelProvider.openAiResponses,
          baseUrl: 'https://api.openai.com',
          model: 'gpt-5',
        ),
      );
      expect(requests[0].url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(requests[0].headers['x-api-key'], 'sk-fake-key-1234567890');
      expect(requests[0].headers['anthropic-version'], '2023-06-01');
      expect(
        requests[1].url.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-pro:generateContent',
      );
      expect(requests[1].headers['x-goog-api-key'], 'sk-fake-key-1234567890');
      expect(requests[2].url.toString(), 'https://api.openai.com/responses');
    });

    test('Bedrock → unsupported', () async {
      final tester = HttpAiConnectionTester(
        client: MockClient((request) async => http.Response('{}', 200)),
      );
      final r = await tester.test(_req(protocol: ModelProvider.bedrock));
      expect(r.status, AiConnectionTestStatus.unsupported);
    });
  });

  group('FakeAiConnectionTester', () {
    test('记录请求并复用脚本结果', () async {
      final fake = FakeAiConnectionTester(
        result: const AiConnectionTestResult(
          status: AiConnectionTestStatus.unauthorized,
          httpStatus: 401,
          message: 'bad key',
        ),
      );
      final r = await fake.test(_req(providerId: 'qwen'));
      expect(r.status, AiConnectionTestStatus.unauthorized);
      expect(r.providerId, 'qwen');
      expect(fake.requests, hasLength(1));
    });
  });
}
