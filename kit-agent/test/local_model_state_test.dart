import 'dart:async';

import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  group('LocalModelStateMachine 迁移', () {
    test('初始未下载；探测不支持 → 设备不支持并保留原因', () async {
      final machine = LocalModelStateMachine();
      expect(machine.state, const LocalModelNotDownloaded());
      final observed = <LocalModelState>[];
      final sub = machine.changes.listen(observed.add);

      machine.apply(
        const LocalSupportChecked(supported: false, reason: 'lowMemory'),
      );
      expect(state(machine), const LocalModelDeviceUnsupported('lowMemory'));
      // 设备不支持时下载请求被忽略。
      machine.apply(const LocalDownloadStarted());
      expect(state(machine), const LocalModelDeviceUnsupported('lowMemory'));
      // 删除仍保持不支持且原因不丢。
      machine.apply(const LocalDeleted());
      expect(state(machine), const LocalModelDeviceUnsupported('lowMemory'));

      await Future<void>.delayed(Duration.zero);
      expect(observed, [const LocalModelDeviceUnsupported('lowMemory')]);
      await sub.cancel();
    });

    test('探测：已装 → ready；已装 + 发热 → thermal；未装 → notDownloaded', () {
      final machine = LocalModelStateMachine();
      machine.apply(
        const LocalSupportChecked(supported: true, installed: true),
      );
      expect(machine.state, const LocalModelReady());

      machine.apply(
        const LocalSupportChecked(
          supported: true,
          installed: true,
          thermalThrottled: true,
        ),
      );
      expect(machine.state, const LocalModelThermalThrottled());

      machine.apply(const LocalSupportChecked(supported: true));
      expect(machine.state, const LocalModelNotDownloaded());
    });

    test('下载完整链路：start → progress（夹取）→ finish → ready → delete', () {
      final machine = LocalModelStateMachine();
      machine.apply(const LocalDownloadStarted());
      expect(machine.state, const LocalModelDownloading(0));
      machine.apply(const LocalDownloadProgressed(0.42));
      expect(machine.state, const LocalModelDownloading(0.42));
      machine.apply(const LocalDownloadProgressed(1.7));
      expect(machine.state, const LocalModelDownloading(1));
      machine.apply(const LocalDownloadProgressed(-1));
      expect(machine.state, const LocalModelDownloading(0));
      machine.apply(const LocalDownloadProgressed(double.nan));
      expect(machine.state, const LocalModelDownloading(0));
      machine.apply(const LocalDownloadFinished());
      expect(machine.state, const LocalModelReady());
      machine.apply(const LocalDeleted());
      expect(machine.state, const LocalModelNotDownloaded());
    });

    test('取消 → 未下载；失败 → error；error 可重新下载', () {
      final machine = LocalModelStateMachine()
        ..apply(const LocalDownloadStarted())
        ..apply(const LocalDownloadProgressed(0.3));
      machine.apply(const LocalDownloadCancelled());
      expect(machine.state, const LocalModelNotDownloaded());

      machine.apply(const LocalDownloadStarted());
      machine.apply(const LocalDownloadFailed('disk full'));
      expect(machine.state, const LocalModelError('disk full'));
      machine.apply(const LocalDownloadStarted());
      expect(machine.state, const LocalModelDownloading(0));
    });

    test('发热：ready ↔ thermal；其它态不受影响', () {
      final machine = LocalModelStateMachine();
      // 未下载时发热不改变状态。
      machine.apply(const LocalThermalUpdated(true));
      expect(machine.state, const LocalModelNotDownloaded());
      // 冷却在非 thermal 态是空操作。
      machine.apply(const LocalThermalUpdated(false));
      expect(machine.state, const LocalModelNotDownloaded());

      machine.apply(const LocalDownloadStarted());
      machine.apply(const LocalDownloadProgressed(0.5));
      // 下载中不受发热影响。
      machine.apply(const LocalThermalUpdated(true));
      expect(machine.state, const LocalModelDownloading(0.5));
      machine.apply(const LocalDownloadFinished());
      expect(machine.state, const LocalModelReady());
      machine.apply(const LocalThermalUpdated(true));
      expect(machine.state, const LocalModelThermalThrottled());
      machine.apply(const LocalThermalUpdated(false));
      expect(machine.state, const LocalModelReady());
    });

    test('非法迁移被忽略：progress/finish/cancel/fail 在非下载态无效', () {
      final machine = LocalModelStateMachine();
      machine.apply(const LocalDownloadProgressed(0.5));
      machine.apply(const LocalDownloadFinished());
      machine.apply(const LocalDownloadCancelled());
      machine.apply(const LocalDownloadFailed('x'));
      expect(machine.state, const LocalModelNotDownloaded());

      machine.apply(const LocalDownloadStarted());
      machine.apply(const LocalDownloadFinished());
      expect(machine.state, const LocalModelReady());
      machine.apply(const LocalDownloadStarted());
      expect(machine.state, const LocalModelReady());
      machine.apply(const LocalDownloadProgressed(0.1));
      expect(machine.state, const LocalModelReady());
    });

    test('状态未变化不发事件', () async {
      final machine = LocalModelStateMachine();
      final observed = <LocalModelState>[];
      final sub = machine.changes.listen(observed.add);
      machine.apply(const LocalDownloadProgressed(0.5)); // 忽略
      machine.apply(const LocalDownloadStarted());
      machine.apply(const LocalDownloadStarted()); // 重复
      await Future<void>.delayed(Duration.zero);
      expect(observed, [const LocalModelDownloading(0)]);
      await sub.cancel();
      await machine.dispose();
    });
  });

  group('PlatformLocalModelProvider', () {
    test('checkSupport 设备不支持 → 下载无效、generate 报错', () async {
      final platform = FakeLocalModelPlatform(
        deviceSupported: false,
        unsupportedReason: 'lowMemory',
      );
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      final support = await provider.checkSupport();
      expect(support.supported, isFalse);
      expect(provider.state, const LocalModelDeviceUnsupported('lowMemory'));
      await provider.download();
      expect(provider.state, const LocalModelDeviceUnsupported('lowMemory'));
      final events = await provider
          .generate(const LocalGenerationRequest(input: 'hi'))
          .toList();
      expect(events.single, isA<AgentEventError>());
      expect((events.single as AgentEventError).message, contains('lowMemory'));
      provider.dispose();
      platform.dispose();
    });

    test('自动下载：进度推流 → ready；delete → 未下载；cancel → 未下载', () async {
      final platform = FakeLocalModelPlatform(
        downloadSteps: const [0.2, 0.6, 1.0],
      );
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      expect(provider.state, const LocalModelNotDownloaded());

      final states = <LocalModelState>[];
      final sub = provider.stateChanges.listen(states.add);
      await provider.download();
      await Future<void>.delayed(Duration.zero);
      expect(states, [
        const LocalModelDownloading(0),
        const LocalModelDownloading(0.2),
        const LocalModelDownloading(0.6),
        const LocalModelDownloading(1),
        const LocalModelReady(),
      ]);
      expect(provider.state, const LocalModelReady());

      await provider.deleteModel();
      expect(provider.state, const LocalModelNotDownloaded());

      // 手动模式下取消。
      platform.setAutoDownload(false);
      await provider.download();
      expect(provider.state, const LocalModelDownloading(0));
      platform.emitProgress(0.35);
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelDownloading(0.35));
      await provider.cancelDownload();
      expect(provider.state, const LocalModelNotDownloaded());
      await sub.cancel();
      provider.dispose();
      platform.dispose();
    });

    test('下载失败进入 error；可重试下载', () async {
      final platform = FakeLocalModelPlatform(autoDownload: false);
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      await provider.download();
      platform.failDownload('network down');
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelError('network down'));
      await provider.download();
      expect(provider.state, const LocalModelDownloading(0));
      platform.emitProgress(0.5);
      platform.completeDownload();
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelReady());
      provider.dispose();
      platform.dispose();
    });

    test('发热：ready → thermal → ready；发热态 generate 报错', () async {
      final platform = FakeLocalModelPlatform(installed: true);
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      expect(provider.state, const LocalModelReady());

      platform.setThermalThrottled(true);
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelThermalThrottled());
      final hotEvents = await provider
          .generate(const LocalGenerationRequest(input: '你好'))
          .toList();
      expect(hotEvents.single, isA<AgentEventError>());
      expect((hotEvents.single as AgentEventError).message, contains('发热'));

      platform.setThermalThrottled(false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.state, const LocalModelReady());
      provider.dispose();
      platform.dispose();
    });

    test('未就绪 / 下载中 generate 直接报错，不调平台', () async {
      final platform = FakeLocalModelPlatform(autoDownload: false);
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      final notReady = await provider
          .generate(const LocalGenerationRequest(input: 'hi'))
          .toList();
      expect((notReady.single as AgentEventError).message, contains('尚未下载'));
      await provider.download();
      final downloading = await provider
          .generate(const LocalGenerationRequest(input: 'hi'))
          .toList();
      expect((downloading.single as AgentEventError).message, contains('下载中'));
      expect(platform.requests, isEmpty);
      provider.dispose();
      platform.dispose();
    });

    test('generate：流式增量 + 整轮清洗（AIOutputCleaner 同口径）', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [FakeLocalReply.text('```\n你好世界\n```', chunkSize: 2)],
      );
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      final events = await provider
          .generate(const LocalGenerationRequest(input: '你好'))
          .toList();
      final texts = events.whereType<AgentEventText>().toList();
      expect(texts.map((e) => e.text).join(), '```\n你好世界\n```');
      expect(texts.length, greaterThan(1));
      final result = events.last;
      expect(result, isA<AgentEventResult>());
      expect((result as AgentEventResult).text, '你好世界');
    });

    test('generate：输入截断 4000（默认）与自定义上限；输出上限透传', () async {
      final platform = FakeLocalModelPlatform(installed: true);
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();

      final long = '字' * 4500;
      await provider
          .generate(LocalGenerationRequest(input: long))
          .drain<void>();
      expect(platform.requests.last.input.runes.length, 4000);
      expect(platform.requests.last.options.maxOutputTokens, 512);

      await provider
          .generate(
            LocalGenerationRequest(
              input: '😀' * 10,
              options: const LocalGenerationOptions(
                maxInputChars: 3,
                maxOutputTokens: 256,
                timeout: Duration(seconds: 5),
              ),
            ),
          )
          .drain<void>();
      final req = platform.requests.last;
      expect(req.input, '😀😀😀');
      expect(req.input.runes.length, 3);
      expect(req.options.maxOutputTokens, 256);
      expect(req.options.timeout, const Duration(seconds: 5));
      provider.dispose();
      platform.dispose();
    });

    test('generate：超时 → AgentEventError（不挂死）', () async {
      final platform = FakeLocalModelPlatform(
        installed: true,
        replies: const [
          FakeLocalReply.hang(delay: Duration(milliseconds: 200)),
        ],
      );
      final provider = PlatformLocalModelProvider(
        spec: platform.spec,
        platform: platform,
      );
      await provider.checkSupport();
      final sw = Stopwatch()..start();
      final events = await provider
          .generate(
            const LocalGenerationRequest(
              input: 'hi',
              options: LocalGenerationOptions(
                timeout: Duration(milliseconds: 30),
              ),
            ),
          )
          .toList();
      sw.stop();
      expect(events.single, isA<AgentEventError>());
      expect((events.single as AgentEventError).message, contains('超时'));
      expect(sw.elapsedMilliseconds, lessThan(500));
      provider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 220));
      platform.dispose();
    });

    test('truncateLocalInput 按 code points 截断', () {
      expect(truncateLocalInput('abcdef', 3), 'abc');
      expect(truncateLocalInput('abc', 10), 'abc');
      expect(truncateLocalInput('😀😀😀', 2), '😀😀');
      expect(truncateLocalInput('abc', 0), '');
    });
  });

  group('applyLocalModelStateToAvailability 映射', () {
    test('五态 → AiAvailabilityReason', () {
      final consent = AiConsentController(
        read: () async => '{"aiConsentGiven":true}',
        write: (_) async {},
      );
      // 同步构造后需要读盘；用已同意状态直接建一个内存 gate。
      final controller = AiAvailabilityController(
        consent: consent,
        configured: true,
      );
      // 未读盘前 consented=false；直接看 modelReady/deviceSupported 的信号。
      applyLocalModelStateToAvailability(
        controller,
        const LocalModelNotDownloaded(),
      );
      expect(controller.signals.modelReady, isFalse);
      expect(controller.signals.deviceSupported, isTrue);

      applyLocalModelStateToAvailability(
        controller,
        const LocalModelDownloading(0.5),
      );
      expect(controller.signals.modelReady, isFalse);

      applyLocalModelStateToAvailability(
        controller,
        const LocalModelDeviceUnsupported('noBridge'),
      );
      expect(controller.signals.deviceSupported, isFalse);
      expect(controller.current.reason, AiAvailabilityReason.deviceUnsupported);

      applyLocalModelStateToAvailability(
        controller,
        const LocalModelThermalThrottled(),
      );
      expect(controller.signals.deviceSupported, isTrue);
      expect(controller.signals.modelReady, isFalse);

      applyLocalModelStateToAvailability(
        controller,
        const LocalModelError('x'),
      );
      expect(controller.signals.modelReady, isFalse);

      applyLocalModelStateToAvailability(controller, const LocalModelReady());
      expect(controller.signals.modelReady, isTrue);
      expect(controller.signals.deviceSupported, isTrue);

      controller.dispose();
      consent.dispose();
    });
  });
}

LocalModelState state(LocalModelStateMachine machine) => machine.state;
