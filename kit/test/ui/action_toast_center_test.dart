import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';

void main() {
  group('ActionToastCenter', () {
    test('普通消息去重', () {
      final center = ActionToastCenter();
      center.show('已保存', duration: Duration.zero);
      center.show('已保存', duration: Duration.zero);
      expect(center.pendingCount, 0);
      expect(center.current?.message, '已保存');
      center.dispose();
    });

    test('带撤销的提示不被后续普通消息顶掉，而是排队', () {
      var undone = 0;
      final center = ActionToastCenter();
      center.showUndoable(
        '已删除',
        onUndo: () => undone++,
        duration: Duration.zero,
      );
      center.show('后台同步中', duration: Duration.zero);
      expect(center.current?.message, '已删除');
      expect(center.current?.isActionable, true);
      expect(center.pendingCount, 1);

      center.dismiss();
      expect(center.current?.message, '后台同步中');
      center.dispose();
    });

    test('当前是普通消息时直接替换为最新一条', () {
      final center = ActionToastCenter();
      center.show('第一条', duration: Duration.zero);
      center.show('第二条', duration: Duration.zero);
      expect(center.current?.message, '第二条');
      expect(center.pendingCount, 0);
      center.dispose();
    });

    test('队列有上限，优先丢普通消息', () {
      final center = ActionToastCenter(maxPending: 2);
      center.show('撤销', actionLabel: '撤销', duration: Duration.zero);
      for (var i = 0; i < 5; i++) {
        center.show('普通 $i', duration: Duration.zero);
      }
      expect(center.pendingCount, 2);
      expect(center.current?.isActionable, true);
      center.dispose();
    });

    test('点击动作执行回调并继续下一条', () {
      var undone = 0;
      final center = ActionToastCenter();
      center.showUndoable('已删除', onUndo: () => undone++, duration: Duration.zero);
      center.show('下一条', duration: Duration.zero);
      center.current!.onAction?.call();
      center.dismiss();
      expect(undone, 1);
      expect(center.current?.message, '下一条');
      center.dispose();
    });

    test('reset 清空全部', () {
      final center = ActionToastCenter();
      center.show('撤销', actionLabel: '撤销', duration: Duration.zero);
      center.show('排队', duration: Duration.zero);
      center.reset();
      expect(center.current, isNull);
      expect(center.pendingCount, 0);
      center.dispose();
    });
  });
}
