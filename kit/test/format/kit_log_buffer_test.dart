import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  tearDown(KitLog.reset);

  test('挂在 KitLog.sink 上只保留最近 N 条，并转发给原 sink', () async {
    var forwarded = 0;
    KitLog.sink = (_, __, ___) => forwarded++;
    final buffer = KitLogBuffer(maxEntries: 3);
    addTearDown(buffer.dispose);

    buffer.install();
    for (var i = 0; i < 5; i++) {
      KitLog.app.info('msg-$i');
    }

    expect(buffer.entries.map((e) => e.message), ['msg-2', 'msg-3', 'msg-4']);
    expect(forwarded, 5);
    expect(buffer.entries.last.format(), contains('[INFO] App: msg-4'));

    buffer.clear();
    expect(buffer.entries, isEmpty);

    buffer.uninstall();
    KitLog.app.info('after');
    expect(buffer.entries, isEmpty);
  });
}
