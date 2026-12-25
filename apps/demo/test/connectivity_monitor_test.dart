import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:demo/platform/connectivity_monitor.dart';
import 'package:demo/platform/offline_banner_host.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSource implements ConnectivitySource {
  _FakeSource({this.initialOffline = false, this.failCheck = false});

  final bool initialOffline;
  final bool failCheck;
  final StreamController<bool> controller = StreamController<bool>.broadcast();

  @override
  Future<bool> checkOffline() async {
    if (failCheck) throw Exception('平台通道不可用');
    return initialOffline;
  }

  @override
  Stream<bool> get offlineChanges => controller.stream;

  Future<void> dispose() => controller.close();
}

void main() {
  group('OfflineStatus', () {
    test('none / 空列表算离线，有任意可用网络算在线', () {
      expect(OfflineStatus.fromResults([ConnectivityResult.none]), isTrue);
      expect(OfflineStatus.fromResults([]), isTrue);
      expect(OfflineStatus.fromResults([ConnectivityResult.wifi]), isFalse);
      expect(
        OfflineStatus.fromResults([
          ConnectivityResult.none,
          ConnectivityResult.mobile,
        ]),
        isFalse,
      );
    });
  });

  group('ConnectivityMonitor', () {
    test('初始检查为离线 → offline=true；流恢复在线 → 自动变回 false', () async {
      final source = _FakeSource(initialOffline: true);
      final monitor = ConnectivityMonitor(source: source);
      addTearDown(source.dispose);
      addTearDown(monitor.dispose);

      var changes = 0;
      monitor.addListener(() => changes++);
      expect(monitor.offline, isFalse);

      await monitor.start();
      expect(monitor.offline, isTrue);

      source.controller.add(false);
      await pumpEventQueue();
      expect(monitor.offline, isFalse);
      expect(changes, 2);
    });

    test('断网 → 恢复 → 再断网，状态跟着流切换且重复事件不重复通知', () async {
      final source = _FakeSource(initialOffline: false);
      final monitor = ConnectivityMonitor(source: source);
      addTearDown(source.dispose);
      addTearDown(monitor.dispose);

      var changes = 0;
      monitor.addListener(() => changes++);
      await monitor.start();
      expect(monitor.offline, isFalse);

      source.controller.add(true);
      await pumpEventQueue();
      expect(monitor.offline, isTrue);

      source.controller.add(true);
      await pumpEventQueue();
      expect(monitor.offline, isTrue);
      expect(changes, 1, reason: '状态没变不该重复通知');

      source.controller.add(false);
      await pumpEventQueue();
      expect(monitor.offline, isFalse);
      expect(changes, 2);
    });

    test('平台通道抛异常 → 按在线处理，不抛出、不影响本地功能', () async {
      final source = _FakeSource(failCheck: true);
      final monitor = ConnectivityMonitor(source: source);
      addTearDown(source.dispose);
      addTearDown(monitor.dispose);

      await monitor.start();
      expect(monitor.offline, isFalse);
    });
  });

  testWidgets('断网提示条：离线显示在顶部，恢复后自动消失，且不拦截本地操作', (tester) async {
    final source = _FakeSource(initialOffline: true);
    final monitor = ConnectivityMonitor(source: source);
    addTearDown(source.dispose);
    addTearDown(monitor.dispose);

    var taps = 0;
    await tester.pumpWidget(
      KitApp(
        style: ThemeStyle.swiss,
        home: OfflineBannerHost(
          monitor: monitor,
          child: Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => taps++,
                child: const Text('本地操作'),
              ),
            ),
          ),
        ),
      ),
    );
    await monitor.start();
    await tester.pumpAndSettle();

    expect(find.text('当前离线，本地功能不受影响'), findsOneWidget);
    await tester.tap(find.text('本地操作'));
    expect(taps, 1, reason: '离线只提示，本地功能照常可用');

    source.controller.add(false);
    await tester.pumpAndSettle();
    expect(find.text('当前离线，本地功能不受影响'), findsNothing);
  });
}
