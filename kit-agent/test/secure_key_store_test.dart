import 'package:test/test.dart';
import 'package:kit_agent/kit_agent.dart';

void main() {
  group('MemorySecureKeyStore', () {
    test('读/写/删与覆盖', () async {
      final store = MemorySecureKeyStore();
      expect(await store.read('a'), isNull);
      await store.write('a', 'v1');
      expect(await store.read('a'), 'v1');
      await store.write('a', 'v2');
      expect(await store.read('a'), 'v2');
      expect(store.length, 1);
      await store.delete('a');
      expect(await store.read('a'), isNull);
      // 删除不存在的槽位幂等。
      await store.delete('missing');
      expect(store.length, 0);
    });
  });

  group('maskApiKey', () {
    test('空与短 key 不泄露原文', () {
      expect(maskApiKey(null), '');
      expect(maskApiKey(''), '');
      expect(maskApiKey('   '), '');
      expect(maskApiKey('ab'), '••••');
      expect(maskApiKey('abcd'), '••••');
      expect(maskApiKey('abcdef'), '••••ef');
      expect(maskApiKey('abcdefgh'), '••••gh');
    });

    test('常规 key 保留 3 位前缀与末 4 位', () {
      final key = 'sk-1234567890abcdef';
      final masked = maskApiKey(key);
      expect(masked, 'sk-••••••cdef');
      expect(masked, isNot(contains('1234567890')));
      expect(maskApiKey('123456789'), '••••••6789');
    });
  });
}
