import 'package:demo/platform/accessibility_monitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _FakeAccessibilitySource implements AccessibilitySource {
  _FakeAccessibilitySource(this.value);

  bool value;
  int calls = 0;

  @override
  Future<bool> isReduceTransparencyEnabled() async {
    calls++;
    return value;
  }
}

void main() {
  const iosSettings = AppSettings(
    themeStyle: ThemeStyle.ios26,
    language: AppLanguage.chinese,
  );

  group('降低透明度平台通道接入', () {
    test('AccessibilityMonitor 读取并随刷新更新', () async {
      final source = _FakeAccessibilitySource(false);
      final monitor = AccessibilityMonitor(source: source);
      addTearDown(monitor.dispose);
      await monitor.start();
      expect(monitor.reduceTransparency, isFalse);
      expect(source.calls, 1);

      source.value = true;
      await monitor.refresh();
      expect(monitor.reduceTransparency, isTrue);
      expect(source.calls, 2);
    });

    test('PlatformAccessibilitySource 走 demo/accessibility 方法通道', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = PlatformAccessibilitySource.channel;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isReduceTransparencyEnabled') return true;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      expect(
        await const PlatformAccessibilitySource().isReduceTransparencyEnabled(),
        isTrue,
      );
    });

    testWidgets('DemoApp 把降低透明度传给 Ios26AppShell（玻璃回退不挂模糊）', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final monitor = AccessibilityMonitor(
        source: _FakeAccessibilitySource(true),
      );
      addTearDown(monitor.dispose);
      await pumpDemoApp(
        tester,
        settings: iosSettings,
        initialLocation: '/showcase',
        accessibility: monitor,
      );
      await tester.pumpAndSettle();

      expect(monitor.reduceTransparency, isTrue);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('demo 主要页面 Dynamic Type 200% 不溢出', () {
    Future<void> pumpAt200(WidgetTester tester, String route) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.platformDispatcher.clearTextScaleFactorTestValue,
      );
      await pumpDemoApp(
        tester,
        settings: iosSettings,
        initialLocation: route,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$route 在 200% 下溢出');
    }

    testWidgets('示例页 /showcase', (tester) async {
      await pumpAt200(tester, '/showcase');
    });

    testWidgets('对话页 /todo', (tester) async {
      await pumpAt200(tester, '/todo');
    });

    testWidgets('目录页 /catalog', (tester) async {
      await pumpAt200(tester, '/catalog');
    });

    testWidgets('组件目录 /gallery', (tester) async {
      await pumpAt200(tester, '/gallery');
    });

    testWidgets('设置页 /settings', (tester) async {
      await pumpAt200(tester, '/settings');
    });

    testWidgets('模板屏 /templates', (tester) async {
      await pumpAt200(tester, '/templates');
    });
  });
}
