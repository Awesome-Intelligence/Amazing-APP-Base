import 'package:demo/main.dart' show demoAppVersion;
import 'package:demo/platform/app_storage.dart';
import 'package:demo/showcase/showcase_page.dart';
import 'package:demo/startup/startup_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  Future<DemoBootstrap> readyBootstrap() async {
    final storage = AppStorage.memory();
    await StorageBackedOnboardingStore(storage.onboarding)
        .complete(demoAppVersion);
    return DemoBootstrap(storage: storage, reminderSchedule: ReminderSchedule());
  }

  testWidgets('启动初始化失败 → 错误屏（大白话原因）；点重试成功后进入 app', (tester) async {
    var attempts = 0;
    final bootstrap = await readyBootstrap();

    await tester.pumpWidget(
      DemoStartupGate(
        settings: const AppSettings(language: AppLanguage.chinese),
        initialize: () async {
          attempts++;
          if (attempts == 1) {
            throw const FormatException('onboarding.json 解析失败');
          }
          return bootstrap;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(attempts, 1);
    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(find.text('启动时出了点问题'), findsOneWidget);
    expect(
      find.text('本地数据好像损坏了，无法正常读取。可以重试；如果仍然失败，请重新安装应用。'),
      findsOneWidget,
    );
    expect(find.text('重试'), findsOneWidget);
    expect(find.byType(ShowcasePage), findsNothing);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byType(StartupErrorScreen), findsNothing);
    expect(find.byType(ShowcasePage), findsOneWidget);
  });

  testWidgets('重试仍失败 → 留在错误屏，可以继续重试；存储不可用映射对应文案', (tester) async {
    var attempts = 0;

    await tester.pumpWidget(
      DemoStartupGate(
        settings: const AppSettings(language: AppLanguage.chinese),
        initialize: () async {
          attempts++;
          throw Exception('Permission denied');
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(
      find.text('无法读取本地数据，可能是存储权限或目录出了问题。请重试，或检查设备存储空间。'),
      findsOneWidget,
    );

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
