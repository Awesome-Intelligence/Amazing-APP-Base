import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  group('AIConsentGate', () {
    test('已同意直接放行，不弹窗', () async {
      final store = <String, bool>{'aiConsentGiven': true};
      final gate = AIConsentGate(
        read: (k) => store[k],
        write: (k, v) => store[k] = v,
      );
      expect(gate.hasConsented, true);
      expect(await gate.ensureConsent(), true);
      expect(gate.isPresented, false);
      gate.dispose();
    });

    test('并发触发共用一个弹窗，同意后一起放行', () async {
      final store = <String, bool>{};
      var granted = 0;
      final gate = AIConsentGate(
        read: (k) => store[k],
        write: (k, v) => store[k] = v,
        onGranted: () => granted++,
      );
      final f1 = gate.ensureConsent();
      final f2 = gate.ensureConsent();
      expect(gate.isPresented, true);
      gate.resolve(true);
      expect(await f1, true);
      expect(await f2, true);
      expect(granted, 1);
      expect(gate.hasConsented, true);
      gate.dispose();
    });

    test('拒绝即关闭 AI，回调通知宿主', () async {
      final store = <String, bool>{};
      var denied = 0;
      final gate = AIConsentGate(
        read: (k) => store[k],
        write: (k, v) => store[k] = v,
        onDenied: () => denied++,
      );
      final f = gate.ensureConsent();
      gate.resolve(false);
      expect(await f, false);
      expect(denied, 1);
      expect(gate.hasConsented, false);
      gate.dispose();
    });

    test('超时只放行、不写同意标记，下次还会重新问', () async {
      final store = <String, bool>{};
      final gate = AIConsentGate(
        timeout: const Duration(milliseconds: 20),
        read: (k) => store[k],
        write: (k, v) => store[k] = v,
      );
      expect(await gate.ensureConsent(), false);
      expect(gate.hasConsented, false);
      expect(gate.isPresented, false);
      gate.dispose();
    });

    test('撤销同意后需要重新征求', () async {
      final store = <String, bool>{};
      final gate = AIConsentGate(
        read: (k) => store[k],
        write: (k, v) => store[k] = v,
      );
      gate.resolve(true);
      expect(gate.hasConsented, true);
      gate.revoke();
      expect(gate.hasConsented, false);
      final f = gate.ensureConsent();
      expect(gate.isPresented, true);
      gate.resolve(true);
      expect(await f, true);
      gate.dispose();
    });
  });
}
