import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('UndoRegistry', () {
    test('登记后拿到带令牌的结果，文案原样透传', () {
      final registry = UndoRegistry();
      final result = registry.record('已删除「买牛奶」', () async => '已恢复');
      expect(result.text, '已删除「买牛奶」');
      expect(result.canUndo, true);
      expect(registry.canUndo(result.undoToken!), true);
    });

    test('撤销执行回调并返回撤销后的文案', () async {
      final registry = UndoRegistry();
      var undone = 0;
      final result = registry.record('已删除', () async {
        undone++;
        return '已恢复';
      });

      final message = await registry.undo(result.undoToken!);
      expect(message, '已恢复');
      expect(undone, 1);
    });

    test('令牌只能用一次，第二次不再执行', () async {
      final registry = UndoRegistry();
      var undone = 0;
      final result = registry.record('已删除', () async {
        undone++;
        return '已恢复';
      });

      expect(await registry.undo(result.undoToken!), '已恢复');
      expect(await registry.undo(result.undoToken!), isNull);
      expect(undone, 1);
    });

    test('过期后撤不成（数据可能已被后续操作覆盖）', () async {
      final registry = UndoRegistry(ttl: const Duration(seconds: -1));
      var undone = 0;
      final result = registry.record('已删除', () async {
        undone++;
        return '已恢复';
      });

      expect(registry.canUndo(result.undoToken!), false);
      expect(await registry.undo(result.undoToken!), isNull);
      expect(undone, 0);
    });

    test('超出上限先丢最老的', () {
      final registry = UndoRegistry(maxEntries: 2);
      final first = registry.record('第一条', () async => '');
      registry.record('第二条', () async => '');
      registry.record('第三条', () async => '');

      expect(registry.length, 2);
      expect(registry.canUndo(first.undoToken!), false);
    });

    test('清空后没有退路', () async {
      final registry = UndoRegistry();
      final result = registry.record('已删除', () async => '已恢复');
      registry.clear();
      expect(registry.length, 0);
      expect(await registry.undo(result.undoToken!), isNull);
    });
  });
}
