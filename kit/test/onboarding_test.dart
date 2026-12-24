import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('OnboardingState', () {
    test('从没看过 = 任何版本都未完成', () {
      const state = OnboardingState();
      expect(state.isCompleted(''), false);
      expect(state.isCompleted('1.0.0'), false);
    });

    test('看过某一版：空版本永久完成，指定版本只认那一版', () async {
      final store = MemoryOnboardingStore();
      await store.complete('1.2.0');
      final loaded = await store.load();

      expect(loaded.isCompleted(''), true, reason: '不传版本 = 看过一次就算完成');
      expect(loaded.isCompleted('1.2.0'), true);
      expect(loaded.isCompleted('2.0.0'), false, reason: '换大版本应该重新引导');
    });

    test('reset 后回到未完成', () async {
      final store = MemoryOnboardingStore();
      await store.complete('1.0.0');
      await store.reset();
      expect((await store.load()).isCompleted('1.0.0'), false);
    });
  });

  group('StorageBackedOnboardingStore', () {
    test('落盘往返', () async {
      final backend = MemoryStorageBackend();
      final store = StorageBackedOnboardingStore(backend);
      await store.complete('3.1.0');

      final loaded = await store.load();
      expect(loaded.completedVersion, '3.1.0');
      expect(loaded.isCompleted('3.1.0'), true);
    });

    test('损坏内容回默认（不崩）', () async {
      final backend = MemoryStorageBackend();
      await backend.write('not json{{{');
      final loaded = await StorageBackedOnboardingStore(backend).load();
      expect(loaded.completedVersion, isNull);
    });

    test('reset 清掉落盘内容', () async {
      final backend = MemoryStorageBackend();
      final store = StorageBackedOnboardingStore(backend);
      await store.complete('1.0.0');
      await store.reset();
      expect(await backend.read(), isNotNull); // 写的是空状态 JSON，不是 null
      expect((await store.load()).isCompleted('1.0.0'), false);
    });
  });
}
