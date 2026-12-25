import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  AiAvailabilitySignals signals({
    bool regionAllowed = true,
    bool remotelyDisabled = false,
    bool userDisabled = false,
    bool deviceSupported = true,
    bool modelReady = true,
    bool configured = true,
    bool consented = true,
  }) =>
      AiAvailabilitySignals(
        regionAllowed: regionAllowed,
        remotelyDisabled: remotelyDisabled,
        userDisabled: userDisabled,
        deviceSupported: deviceSupported,
        modelReady: modelReady,
        configured: configured,
        consented: consented,
      );

  group('AiAvailability', () {
    test('全部信号通过 → available', () {
      final result = AiAvailability.evaluate(signals());
      expect(result.reason, AiAvailabilityReason.available);
      expect(result.isAvailable, isTrue);
      expect(result, AiAvailability.available);
    });

    test('每种原因各一例', () {
      expect(
        AiAvailability.evaluate(signals(regionAllowed: false)).reason,
        AiAvailabilityReason.regionUnavailable,
      );
      expect(
        AiAvailability.evaluate(signals(remotelyDisabled: true)).reason,
        AiAvailabilityReason.remotelyDisabled,
      );
      expect(
        AiAvailability.evaluate(signals(userDisabled: true)).reason,
        AiAvailabilityReason.userDisabled,
      );
      expect(
        AiAvailability.evaluate(signals(deviceSupported: false)).reason,
        AiAvailabilityReason.deviceUnsupported,
      );
      expect(
        AiAvailability.evaluate(signals(modelReady: false)).reason,
        AiAvailabilityReason.modelNotReady,
      );
      expect(
        AiAvailability.evaluate(signals(configured: false)).reason,
        AiAvailabilityReason.notConfigured,
      );
      expect(
        AiAvailability.evaluate(signals(consented: false)).reason,
        AiAvailabilityReason.consentRequired,
      );
      for (final reason in AiAvailabilityReason.values) {
        final result = AiAvailability.evaluate(
          switch (reason) {
            AiAvailabilityReason.regionUnavailable =>
              signals(regionAllowed: false),
            AiAvailabilityReason.remotelyDisabled =>
              signals(remotelyDisabled: true),
            AiAvailabilityReason.userDisabled => signals(userDisabled: true),
            AiAvailabilityReason.deviceUnsupported =>
              signals(deviceSupported: false),
            AiAvailabilityReason.modelNotReady => signals(modelReady: false),
            AiAvailabilityReason.notConfigured => signals(configured: false),
            AiAvailabilityReason.consentRequired => signals(consented: false),
            AiAvailabilityReason.available => signals(),
          },
        );
        expect(result.reason, reason);
        expect(result.isAvailable, reason == AiAvailabilityReason.available);
      }
    });

    test('多个信号同时命中：按固定优先级取最高（合规类最前）', () {
      // 全部不可用同时命中 → 必须报「地区不允许」。
      final allBad = signals(
        regionAllowed: false,
        remotelyDisabled: true,
        userDisabled: true,
        deviceSupported: false,
        modelReady: false,
        configured: false,
        consented: false,
      );
      expect(
        AiAvailability.evaluate(allBad).reason,
        AiAvailabilityReason.regionUnavailable,
      );

      // 依次放行当前最高优先级，验证每一步都落到下一个原因。
      final expectedOrder = [
        (
          AiAvailabilityReason.regionUnavailable,
          AiAvailabilitySignals(
            regionAllowed: false,
            remotelyDisabled: true,
            userDisabled: true,
            deviceSupported: false,
            modelReady: false,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.remotelyDisabled,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: true,
            userDisabled: true,
            deviceSupported: false,
            modelReady: false,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.userDisabled,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: false,
            userDisabled: true,
            deviceSupported: false,
            modelReady: false,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.deviceUnsupported,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: false,
            userDisabled: false,
            deviceSupported: false,
            modelReady: false,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.modelNotReady,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: false,
            userDisabled: false,
            deviceSupported: true,
            modelReady: false,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.notConfigured,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: false,
            userDisabled: false,
            deviceSupported: true,
            modelReady: true,
            configured: false,
            consented: false,
          ),
        ),
        (
          AiAvailabilityReason.consentRequired,
          AiAvailabilitySignals(
            regionAllowed: true,
            remotelyDisabled: false,
            userDisabled: false,
            deviceSupported: true,
            modelReady: true,
            configured: true,
            consented: false,
          ),
        ),
        (AiAvailabilityReason.available, signals()),
      ];

      for (final (reason, input) in expectedOrder) {
        expect(AiAvailability.evaluate(input).reason, reason);
      }
    });

    test('userDisabled 优先于 consentRequired / notConfigured', () {
      // 用户主动关了 AI，不该再提示「没配置」或「请同意」。
      expect(
        AiAvailability.evaluate(
          signals(userDisabled: true, configured: false, consented: false),
        ).reason,
        AiAvailabilityReason.userDisabled,
      );
    });
  });
}
