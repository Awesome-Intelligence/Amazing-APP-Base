import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

/// 内存版单文件存储（与 kit 的 MemoryStorageBackend 同形）。
class _MemoryBackend {
  String? value;
  int writes = 0;

  Future<String?> read() async => value;

  Future<void> write(String? content) async {
    value = content;
    writes++;
  }
}

void main() {
  group('AiConsentController', () {
    test('同意 / 拒绝 / 用户总开关都落盘，重启后能读回', () async {
      final backend = _MemoryBackend();
      final consent = AiConsentController(
        read: backend.read,
        write: backend.write,
      );
      addTearDown(consent.dispose);
      await consent.load();

      expect(consent.hasConsented, isFalse);
      expect(consent.userDisabled, isFalse);

      consent.resolve(true);
      expect(consent.hasConsented, isTrue);
      consent.setUserDisabled(true);
      await consent.flush();
      expect(backend.value, contains('"aiConsentGiven":true'));
      expect(backend.value, contains('"aiDisabled":true'));

      final restarted = AiConsentController(
        read: backend.read,
        write: backend.write,
      );
      addTearDown(restarted.dispose);
      await restarted.load();
      expect(restarted.hasConsented, isTrue);
      expect(restarted.userDisabled, isTrue);

      restarted.revoke();
      await restarted.flush();
      expect(restarted.hasConsented, isFalse);
    });

    test('损坏文件当作没同意，监听器收到通知', () async {
      final backend = _MemoryBackend()..value = '{坏数据';
      final consent = AiConsentController(
        read: backend.read,
        write: backend.write,
      );
      addTearDown(consent.dispose);
      var notified = 0;
      consent.addListener(() => notified++);
      await consent.load();
      expect(consent.hasConsented, isFalse);
      expect(notified, greaterThan(0));
    });
  });

  group('AiAvailabilityController', () {
    test('随信号变化给唯一原因并通知；无变化不通知', () {
      final backend = _MemoryBackend();
      final consent = AiConsentController(
        read: backend.read,
        write: backend.write,
      );
      addTearDown(consent.dispose);
      final availability =
          AiAvailabilityController(consent: consent, configured: true);
      addTearDown(availability.dispose);
      var notified = 0;
      availability.addListener(() => notified++);

      expect(availability.current.reason, AiAvailabilityReason.consentRequired);
      availability.update(configured: false);
      expect(availability.current.reason, AiAvailabilityReason.notConfigured);
      expect(notified, 1);
      availability.update(configured: false);
      expect(notified, 1, reason: '没变化不通知');

      consent.setUserDisabled(true);
      expect(availability.current.reason, AiAvailabilityReason.userDisabled);
      expect(notified, 2);
    });
  });
}
