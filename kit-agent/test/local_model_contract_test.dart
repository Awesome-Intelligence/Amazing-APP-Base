import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

const _validSha =
    '0e86d9677e519323849eac1bc272caae88567a481ff188c431f70be543d9995f';

LocalModelSpec _spec({
  String id = 'qwen3-1.7b-4bit',
  String displayName = 'Qwen3 1.7B · 4-bit',
  String version = '2026-09',
  String quantization = '4bit',
  int sizeBytes = 984 * 1024 * 1024,
  String sha256 = _validSha,
  String downloadUrl = 'https://example.com/models/qwen3-1.7b-4bit',
  int? estimatedRuntimeMemoryBytes = 1200 * 1024 * 1024,
  int? minimumPhysicalMemoryBytes = 4500000000,
  String? minimumOsVersion = 'iOS 17.0',
  String? licenseName = 'Apache-2.0',
}) => LocalModelSpec(
  id: id,
  displayName: displayName,
  version: version,
  quantization: quantization,
  sizeBytes: sizeBytes,
  sha256: sha256,
  downloadUrl: downloadUrl,
  estimatedRuntimeMemoryBytes: estimatedRuntimeMemoryBytes,
  minimumPhysicalMemoryBytes: minimumPhysicalMemoryBytes,
  minimumOsVersion: minimumOsVersion,
  licenseName: licenseName,
);

void main() {
  group('LocalModelSpec', () {
    test('必填字段与可选默认', () {
      const minimal = LocalModelSpec(
        id: 'm',
        displayName: 'M',
        version: '1',
        quantization: '4bit',
        sizeBytes: 1,
        sha256: _validSha,
        downloadUrl: 'https://example.com/m',
      );
      expect(minimal.estimatedRuntimeMemoryBytes, isNull);
      expect(minimal.minimumPhysicalMemoryBytes, isNull);
      expect(minimal.minimumOsVersion, isNull);
      expect(minimal.licenseName, isNull);
      expect(minimal.isValid, isTrue);
      expect(minimal.validationErrors(), isEmpty);
      expect(() => minimal.validate(), returnsNormally);
    });

    test('合法 spec 校验通过且值相等', () {
      final a = _spec();
      final b = _spec();
      expect(a.isValid, isTrue);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.id, 'qwen3-1.7b-4bit');
      expect(a.quantization, '4bit');
      expect(a.sizeBytes, 984 * 1024 * 1024);
    });

    test('非法字段各自报错', () {
      expect(_spec(id: ' ').validationErrors(), contains('id 不能为空'));
      expect(
        _spec(displayName: '').validationErrors(),
        contains('displayName 不能为空'),
      );
      expect(_spec(version: '').validationErrors(), contains('version 不能为空'));
      expect(
        _spec(quantization: '').validationErrors(),
        contains('quantization 不能为空'),
      );
      expect(
        _spec(sizeBytes: 0).validationErrors(),
        contains('sizeBytes 必须大于 0'),
      );
      expect(
        _spec(sizeBytes: -1).validationErrors(),
        contains('sizeBytes 必须大于 0'),
      );
      expect(
        _spec(sha256: 'abc').validationErrors(),
        contains('sha256 必须是 64 位十六进制'),
      );
      expect(
        _spec(sha256: 'Z' * 64).validationErrors(),
        contains('sha256 必须是 64 位十六进制'),
      );
      expect(
        _spec(downloadUrl: 'http://example.com/m').validationErrors(),
        contains('downloadUrl 必须是 https 地址'),
      );
      expect(
        _spec(estimatedRuntimeMemoryBytes: 0).validationErrors(),
        contains('estimatedRuntimeMemoryBytes 必须大于 0'),
      );
      expect(
        _spec(minimumPhysicalMemoryBytes: -5).validationErrors(),
        contains('minimumPhysicalMemoryBytes 必须大于 0'),
      );
      expect(() => _spec(id: '').validate(), throwsArgumentError);
    });
  });

  group('LocalModelState', () {
    test('五态 + error 的基本属性', () {
      const states = <LocalModelState>[
        LocalModelNotDownloaded(),
        LocalModelDownloading(0.4),
        LocalModelReady(),
        LocalModelDeviceUnsupported('noBridge'),
        LocalModelThermalThrottled(),
        LocalModelError('磁盘不足'),
      ];
      expect(states.map((s) => s.name).toList(), [
        'notDownloaded',
        'downloading',
        'ready',
        'deviceUnsupported',
        'thermal',
        'error',
      ]);
      expect(const LocalModelReady().isReady, isTrue);
      expect(const LocalModelDownloading(0.1).isDownloading, isTrue);
      expect(const LocalModelDeviceUnsupported('x').isDeviceSupported, isFalse);
      expect(const LocalModelThermalThrottled().isDeviceSupported, isTrue);
      expect(const LocalModelThermalThrottled().isReady, isFalse);
    });

    test('相等性', () {
      expect(const LocalModelNotDownloaded(), const LocalModelNotDownloaded());
      expect(
        const LocalModelDownloading(0.3),
        const LocalModelDownloading(0.3),
      );
      expect(
        const LocalModelDownloading(0.3),
        isNot(const LocalModelDownloading(0.4)),
      );
      expect(const LocalModelReady(), const LocalModelReady());
      expect(
        const LocalModelDeviceUnsupported('noBridge'),
        const LocalModelDeviceUnsupported('noBridge'),
      );
      expect(
        const LocalModelDeviceUnsupported('noBridge'),
        isNot(const LocalModelDeviceUnsupported('lowMemory')),
      );
      expect(
        const LocalModelThermalThrottled(),
        const LocalModelThermalThrottled(),
      );
      expect(const LocalModelError('a'), const LocalModelError('a'));
    });

    test('下载进度越界断言', () {
      expect(() => LocalModelDownloading(-0.1), throwsA(isA<AssertionError>()));
      expect(() => LocalModelDownloading(1.1), throwsA(isA<AssertionError>()));
    });
  });

  group('LocalGenerationOptions', () {
    test('默认值对齐 Trace 保守上限', () {
      const options = LocalGenerationOptions();
      expect(options.maxOutputTokens, 512);
      expect(options.timeout, const Duration(seconds: 60));
      expect(options.maxInputChars, 4000);
      expect(options.isValid, isTrue);
    });

    test('copyWith 覆盖单项', () {
      const base = LocalGenerationOptions();
      final next = base.copyWith(maxOutputTokens: 256);
      expect(next.maxOutputTokens, 256);
      expect(next.timeout, base.timeout);
      expect(next.maxInputChars, 4000);
      expect(next, isNot(base));
      expect(
        base.copyWith(timeout: const Duration(seconds: 45)),
        const LocalGenerationOptions(timeout: Duration(seconds: 45)),
      );
    });

    test('非法值校验', () {
      expect(
        const LocalGenerationOptions(maxOutputTokens: 0).validationErrors(),
        contains('maxOutputTokens 必须大于 0'),
      );
      expect(
        const LocalGenerationOptions(timeout: Duration.zero).validationErrors(),
        contains('timeout 必须大于 0'),
      );
      expect(
        const LocalGenerationOptions(maxInputChars: -1).validationErrors(),
        contains('maxInputChars 必须大于 0'),
      );
    });
  });

  group('LocalRoutingPolicy', () {
    test('三策略 id 与解析', () {
      expect(LocalRoutingPolicy.values.map((p) => p.id).toList(), [
        'local-only',
        'local-preferred',
        'cloud-only',
      ]);
      expect(
        LocalRoutingPolicy.fromId('local-only'),
        LocalRoutingPolicy.localOnly,
      );
      expect(
        LocalRoutingPolicy.fromId('local-preferred'),
        LocalRoutingPolicy.localPreferred,
      );
      expect(
        LocalRoutingPolicy.fromId('cloud-only'),
        LocalRoutingPolicy.cloudOnly,
      );
      expect(
        LocalRoutingPolicy.fromId('unknown'),
        LocalRoutingPolicy.cloudOnly,
      );
      expect(LocalRoutingPolicy.fromId(null), LocalRoutingPolicy.cloudOnly);
    });
  });

  group('UnsupportedLocalModelPlatform', () {
    test('checkSupport 返回设备不支持（noBridge）', () async {
      const platform = UnsupportedLocalModelPlatform();
      final status = await platform.checkSupport(_spec());
      expect(status.support.supported, isFalse);
      expect(status.support.reason, 'noBridge');
      expect(status.installed, isFalse);
      expect(status.thermalThrottled, isFalse);
    });

    test('events 为空流，下载/取消/删除不抛，generate 报错', () async {
      const platform = UnsupportedLocalModelPlatform();
      expect(await platform.events.toList(), isEmpty);
      await expectLater(platform.download(_spec()), completes);
      await expectLater(platform.cancelDownload(_spec()), completes);
      await expectLater(platform.deleteModel(_spec()), completes);
      final events = await platform
          .generate(const LocalGenerationRequest(input: '你好'))
          .toList();
      expect(events, hasLength(1));
      expect(events.single, isA<AgentEventError>());
      expect((events.single as AgentEventError).message, contains('noBridge'));
      platform.dispose();
    });
  });

  group('SkillDefinition.localOptions', () {
    test('默认 null，可单 skill 覆盖', () {
      const skill = SkillDefinition(
        id: 's',
        name: 'S',
        description: 'd',
        systemPrompt: 'p',
        tools: [],
      );
      expect(skill.localOptions, isNull);
      const custom = SkillDefinition(
        id: 's2',
        name: 'S2',
        description: 'd',
        systemPrompt: 'p',
        tools: [],
        localOptions: LocalGenerationOptions(maxOutputTokens: 256),
      );
      expect(custom.localOptions?.maxOutputTokens, 256);
    });
  });
}
