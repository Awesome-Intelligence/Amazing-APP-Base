import 'dart:convert';

import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

SkillDefinition _skill({LocalGenerationOptions? localOptions}) =>
    SkillDefinition(
      id: 'local-skill',
      name: 'Local skill',
      description: 'test',
      systemPrompt: '你是测试助手',
      tools: const [],
      localOptions: localOptions,
    );

Future<PlatformLocalModelProvider> _provider(
  FakeLocalModelPlatform platform,
) async {
  final provider = PlatformLocalModelProvider(
    spec: platform.spec,
    platform: platform,
  );
  await provider.checkSupport();
  return provider;
}

Future<AiConsentController> _consent({
  bool agreed = true,
  bool disabled = false,
}) async {
  final payload = jsonEncode({
    'aiConsentGiven': agreed,
    'aiDisabled': disabled,
  });
  final controller = AiConsentController(
    read: () async => payload,
    write: (_) async {},
  );
  await controller.load();
  return controller;
}

FakeAgentRuntime _cloud([String reply = '云端回复']) =>
    FakeAgentRuntime(replies: [FakeReply.text(reply)]);

void main() {
  group('LocalModelAgentRuntime', () {
    test('门控：用户关闭 / 地区不允许 → 错误文案走注入函数，不调本地', () async {
      final platform = FakeLocalModelPlatform(installed: true);
      final provider = await _provider(platform);
      final consent = await _consent(disabled: true);
      final availability = AiAvailabilityController(
        consent: consent,
        configured: true,
      );
      final runtime = LocalModelAgentRuntime(
        provider: provider,
        availability: availability,
        availabilityMessage: (r) => 'MSG:${r.name}',
      );
      final events = await runtime.session(_skill()).send('你好').toList();
      expect(events.single, isA<AgentEventError>());
      expect((events.single as AgentEventError).message, 'MSG:userDisabled');
      expect(platform.requests, isEmpty);

      // 地区不允许同样拦住。
      consent.setUserDisabled(false);
      availability.update(regionAllowed: false);
      final regionEvents = await runtime.session(_skill()).send('你好').toList();
      expect(
        (regionEvents.single as AgentEventError).message,
        'MSG:regionUnavailable',
      );
      runtime.session(_skill()).dispose();
      availability.dispose();
      consent.dispose();
      provider.dispose();
      platform.dispose();
    });

    test('门控：ensureConsent 拒绝 → 错误；同意后放行', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('本地答复')],
      );
      final provider = await _provider(platform);
      final consent = await _consent(agreed: false);
      final availability = AiAvailabilityController(
        consent: consent,
        configured: true,
      );
      expect(availability.current.reason, AiAvailabilityReason.consentRequired);

      final denied = LocalModelAgentRuntime(
        provider: provider,
        availability: availability,
        ensureConsent: () async => false,
      );
      final deniedEvents = await denied.session(_skill()).send('你好').toList();
      expect(deniedEvents.single, isA<AgentEventError>());
      expect(platform.requests, isEmpty);

      final granted = LocalModelAgentRuntime(
        provider: provider,
        availability: availability,
        ensureConsent: () async {
          consent.resolve(true);
          return true;
        },
      );
      final okEvents = await granted.session(_skill()).send('你好').toList();
      expect(okEvents.last, isA<AgentEventResult>());
      expect((okEvents.last as AgentEventResult).text, '本地答复');
      granted.session(_skill()).dispose();
      denied.session(_skill()).dispose();
      availability.dispose();
      consent.dispose();
      provider.dispose();
      platform.dispose();
    });

    test('门控：availability 的 deviceUnsupported / modelNotReady 生效', () async {
      final platform = FakeLocalModelPlatform(installed: true);
      final provider = await _provider(platform);
      final consent = await _consent();
      final availability = AiAvailabilityController(
        consent: consent,
        configured: true,
      );
      applyLocalModelStateToAvailability(
        availability,
        const LocalModelDeviceUnsupported('noBridge'),
      );
      final runtime = LocalModelAgentRuntime(
        provider: provider,
        availability: availability,
      );
      final events = await runtime.session(_skill()).send('hi').toList();
      expect(events.single, isA<AgentEventError>());
      expect(
        (events.single as AgentEventError).message,
        contains('deviceUnsupported'),
      );
      expect(platform.requests, isEmpty);

      applyLocalModelStateToAvailability(
        availability,
        const LocalModelNotDownloaded(),
      );
      final notReady = await runtime.session(_skill()).send('hi').toList();
      expect(
        (notReady.single as AgentEventError).message,
        contains('modelNotReady'),
      );

      applyLocalModelStateToAvailability(availability, const LocalModelReady());
      final ok = await runtime.session(_skill()).send('hi').toList();
      expect(ok.last, isA<AgentEventResult>());
      runtime.session(_skill()).dispose();
      availability.dispose();
      consent.dispose();
      provider.dispose();
      platform.dispose();
    });

    test('skill.localOptions 覆盖运行级默认；systemPrompt / history 透传', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('第一轮'), FakeLocalReply.text('第二轮')],
      );
      final provider = await _provider(platform);
      final runtime = LocalModelAgentRuntime(
        provider: provider,
        options: const LocalGenerationOptions(maxOutputTokens: 512),
      );
      final session = runtime.session(
        _skill(
          localOptions: const LocalGenerationOptions(maxOutputTokens: 128),
        ),
      );
      final first = await session.send('问题一').toList();
      expect((first.last as AgentEventResult).text, '第一轮');
      expect(platform.requests.first.options.maxOutputTokens, 128);
      expect(platform.requests.first.systemPrompt, '你是测试助手');
      expect(platform.requests.first.history, isEmpty);

      final second = await session.send('问题二').toList();
      expect((second.last as AgentEventResult).text, '第二轮');
      expect(platform.requests.last.history, [
        const AgentTurn.user('问题一'),
        const AgentTurn.assistant('第一轮'),
      ]);
      session.dispose();
      provider.dispose();
      platform.dispose();
    });
  });

  group('LocalFirstAgentRuntime 路由', () {
    test('cloudOnly：完全走云端，不碰本地（默认保守值）', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('本地')],
      );
      final provider = await _provider(platform);
      final cloud = _cloud();
      final runtime = LocalFirstAgentRuntime(local: provider, cloud: cloud);
      expect(runtime.policy, LocalRoutingPolicy.cloudOnly);
      final events = await runtime.session(_skill()).send('你好').toList();
      expect((events.last as AgentEventResult).text, '云端回复');
      expect(platform.requests, isEmpty);
      expect(cloud.inputs, ['你好']);
      provider.dispose();
      platform.dispose();
    });

    test('localOnly：未就绪 / 失败都报错，绝不静默走云端', () async {
      final platform = FakeLocalModelPlatform(
        installed: false,
        replies: const [FakeLocalReply.text('本地')],
      );
      final provider = await _provider(platform);
      final cloud = _cloud();
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localOnly,
      );
      final notReady = await runtime.session(_skill()).send('你好').toList();
      expect(notReady.single, isA<AgentEventError>());
      expect((notReady.single as AgentEventError).message, contains('尚未下载'));
      expect(cloud.inputs, isEmpty);

      // 就绪后本地失败 —— 依然不得回退云端。
      platform.setInstalled(true);
      platform.setReplies(const [FakeLocalReply.failure('本地炸了')]);
      await provider.checkSupport();
      final failed = await runtime.session(_skill()).send('你好').toList();
      expect(failed.single, isA<AgentEventError>());
      expect((failed.single as AgentEventError).message, contains('本地炸了'));
      expect(cloud.inputs, isEmpty);
      provider.dispose();
      platform.dispose();
    });

    test('localOnly 就绪：走本地，云端零调用', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('本地答复')],
      );
      final provider = await _provider(platform);
      final cloud = _cloud();
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localOnly,
      );
      final events = await runtime.session(_skill()).send('你好').toList();
      expect((events.last as AgentEventResult).text, '本地答复');
      expect(cloud.inputs, isEmpty);
      provider.dispose();
      platform.dispose();
    });

    test('localPreferred：本地就绪走本地；未下载 / 不支持 / 发热 / 下载中走云端', () async {
      final platform = FakeLocalModelPlatform(
        installed: false,
        replies: const [FakeLocalReply.text('本地答复')],
      );
      final provider = await _provider(platform);
      final cloud = FakeAgentRuntime(
        replies: const [
          FakeReply.text('云端1'),
          FakeReply.text('云端2'),
          FakeReply.text('云端3'),
          FakeReply.text('云端4'),
        ],
      );
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localPreferred,
      );
      final session = runtime.session(_skill());

      // 未下载 → 云端
      expect(
        ((await session.send('1').toList()).last as AgentEventResult).text,
        '云端1',
      );
      // 设备不支持 → 云端
      platform.setDeviceSupported(false, reason: 'lowMemory');
      await provider.checkSupport();
      expect(
        ((await session.send('2').toList()).last as AgentEventResult).text,
        '云端2',
      );
      // 恢复支持但仍在下载中 → 云端
      platform.setDeviceSupported(true);
      platform.setAutoDownload(false);
      await provider.checkSupport(); // notDownloaded
      await provider.download(); // downloading(0)
      expect(
        ((await session.send('3').toList()).last as AgentEventResult).text,
        '云端3',
      );
      // 就绪但发热 → 云端
      platform.completeDownload();
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelReady());
      platform.setThermalThrottled(true);
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelThermalThrottled());
      expect(
        ((await session.send('4').toList()).last as AgentEventResult).text,
        '云端4',
      );

      // 恢复 → 走本地
      platform.setThermalThrottled(false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelReady());
      expect(
        ((await session.send('5').toList()).last as AgentEventResult).text,
        '本地答复',
      );
      expect(platform.requests.map((r) => r.input), ['5']);
      expect(cloud.inputs, ['1', '2', '3', '4']);
      session.dispose();
      provider.dispose();
      platform.dispose();
    });

    test('localPreferred：首字前失败 → 回退云端（不暴露本地错误）', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.failure('本地推理失败')],
      );
      final provider = await _provider(platform);
      final cloud = _cloud('云端兜底');
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localPreferred,
      );
      final events = await runtime.session(_skill()).send('你好').toList();
      final errors = events.whereType<AgentEventError>().toList();
      expect(errors, isEmpty);
      expect(
        events.whereType<AgentEventText>().map((e) => e.text).join(),
        '云端兜底',
      );
      expect((events.last as AgentEventResult).text, '云端兜底');
      expect(cloud.inputs, ['你好']);
      provider.dispose();
      platform.dispose();
    });

    test('localPreferred：已输出部分文本后失败 → 报错，不拼接云端', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.failure('本地中途失败', partialText: '本地半截')],
      );
      final provider = await _provider(platform);
      final cloud = _cloud('不该出现');
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localPreferred,
      );
      final events = await runtime.session(_skill()).send('你好').toList();
      expect(
        events.whereType<AgentEventText>().map((e) => e.text).join(),
        '本地半截',
      );
      expect(events.whereType<AgentEventResult>(), isEmpty);
      final errors = events.whereType<AgentEventError>().toList();
      expect(errors, hasLength(1));
      expect(errors.single.message, '本地中途失败');
      expect(cloud.inputs, isEmpty);
      provider.dispose();
      platform.dispose();
    });

    test('策略可运行时切换：下一次 send 生效', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('本地1'), FakeLocalReply.text('本地2')],
      );
      final provider = await _provider(platform);
      final cloud = FakeAgentRuntime(replies: const [FakeReply.text('云端1')]);
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.cloudOnly,
      );
      final session = runtime.session(_skill());
      expect(
        ((await session.send('a').toList()).last as AgentEventResult).text,
        '云端1',
      );
      runtime.policy = LocalRoutingPolicy.localPreferred;
      expect(
        ((await session.send('b').toList()).last as AgentEventResult).text,
        '本地1',
      );
      runtime.policy = LocalRoutingPolicy.localOnly;
      expect(
        ((await session.send('c').toList()).last as AgentEventResult).text,
        '本地2',
      );
      expect(cloud.inputs, ['a']);
      session.dispose();
      provider.dispose();
      platform.dispose();
    });

    test('全局门控不绕过：用户关闭时 localPreferred 也不走云端', () async {
      final platform = FakeLocalModelPlatform(installed: true);
      final provider = await _provider(platform);
      final consent = await _consent(disabled: true);
      final availability = AiAvailabilityController(
        consent: consent,
        configured: true,
      );
      final cloud = _cloud();
      final runtime = LocalFirstAgentRuntime(
        local: provider,
        cloud: cloud,
        policy: LocalRoutingPolicy.localPreferred,
        availability: availability,
      );
      final events = await runtime.session(_skill()).send('hi').toList();
      expect(
        (events.single as AgentEventError).message,
        contains('userDisabled'),
      );
      expect(cloud.inputs, isEmpty);
      expect(platform.requests, isEmpty);

      // 用户重新开启、本地模型未就绪（modelNotReady）→ localPreferred 回退云端。
      consent.setUserDisabled(false);
      applyLocalModelStateToAvailability(
        availability,
        const LocalModelNotDownloaded(),
      );
      final fallback = await runtime.session(_skill()).send('hi').toList();
      expect((fallback.last as AgentEventResult).text, '云端回复');
      expect(cloud.inputs, ['hi']);
      runtime.session(_skill()).dispose();
      availability.dispose();
      consent.dispose();
      provider.dispose();
      platform.dispose();
    });
  });
}
