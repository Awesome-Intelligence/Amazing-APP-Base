import 'package:demo/main.dart' show demoAppVersion;
import 'package:demo/platform/update_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 脚本化假来源：想返回什么就返回什么，不联网。
class _FakeSource implements UpdateSource {
  UpdateManifest? manifest;
  _FakeSource([this.manifest]);

  @override
  Future<UpdateManifest> fetch() async => manifest!;
}

void main() {
  Future<UpdateChecker> checkerFor(
    UpdateManifest manifest, {
    MemoryUpdateStateStore? store,
    int Function()? nowMillis,
    UpdateCheckPolicy policy = const UpdateCheckPolicy(),
  }) async => UpdateChecker(
    source: _FakeSource(manifest),
    stateStore: store ?? MemoryUpdateStateStore(),
    policy: policy,
    nowMillis: nowMillis,
  );

  Future<void> pumpGate(
    WidgetTester tester, {
    required UpdateChecker? checker,
    Future<void> Function(String url)? onOpenDownload,
    String? minSupportedVersion,
  }) async {
    // 每次重起一棵新树：UpdateGate 的 State 里存着检查结果，
    // 复用 State 会把上一轮的提示条/全屏页带过来，测不出「冷启动」。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      KitApp(
        style: ThemeStyle.swiss,
        home: UpdateGate(
          currentVersion: demoAppVersion,
          checker: checker,
          onOpenDownload: onOpenDownload ?? (_) async {},
          minSupportedVersion: minSupportedVersion,
          child: const Scaffold(body: Center(child: Text('业务页面'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('没有检查器（没配 dart-define）→ 完全静默，业务页面照常', (tester) async {
    await pumpGate(tester, checker: null);

    expect(find.text('业务页面'), findsOneWidget);
    expect(find.byType(UpdateBanner), findsNothing);
    expect(find.byType(UpdateRequiredPage), findsNothing);
  });

  testWidgets('已是最新 → 不提示', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(latestVersion: demoAppVersion),
    );
    await pumpGate(tester, checker: checker);

    expect(find.byType(UpdateBanner), findsNothing);
    expect(find.byType(UpdateRequiredPage), findsNothing);
  });

  testWidgets('有新版本 → 顶部提示条（不是模态框），业务页面仍可操作', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '1.4.0',
        downloadUrl: 'https://example.com/app',
        releaseNotes: '- 修复登录闪退',
      ),
    );
    await pumpGate(tester, checker: checker);

    expect(find.byType(UpdateBanner), findsOneWidget);
    expect(find.text('新版本 1.4.0 可用'), findsOneWidget);
    expect(find.text('业务页面'), findsOneWidget);
    expect(find.byType(UpdateRequiredPage), findsNothing);
  });

  testWidgets('提示条点「立即更新」→ 打开清单里的下载地址', (tester) async {
    String? openedUrl;
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '1.4.0',
        downloadUrl: 'https://example.com/app-1.4.0.apk',
      ),
    );
    await pumpGate(
      tester,
      checker: checker,
      onOpenDownload: (url) async => openedUrl = url,
    );

    await tester.tap(find.text('立即更新'));
    await tester.pumpAndSettle();

    expect(openedUrl, 'https://example.com/app-1.4.0.apk');
  });

  testWidgets('提示条点 × → 消失并落盘；冷却期内重新启动不再显示，过期后重新显示', (
    tester,
  ) async {
    final store = MemoryUpdateStateStore();
    var now = 1_000_000;
    int clock() => now;
    const manifest = UpdateManifest(
      latestVersion: '1.4.0',
      downloadUrl: 'https://example.com/app',
    );
    const fastPolicy = UpdateCheckPolicy(minInterval: Duration.zero);

    final checker = await checkerFor(
      manifest,
      store: store,
      nowMillis: clock,
      policy: fastPolicy,
    );
    await pumpGate(tester, checker: checker);
    expect(find.byType(UpdateBanner), findsOneWidget);

    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateBanner), findsNothing);
    expect((await store.load()).bannerDismissedVersion, '1.4.0');

    // 冷却期内重起：检查本身照常跑，但提示条被冷却挡住。
    final reopened = await checkerFor(
      manifest,
      store: store,
      nowMillis: clock,
      policy: fastPolicy,
    );
    await pumpGate(tester, checker: reopened);
    expect(find.byType(UpdateBanner), findsNothing);

    // 过了 24h 冷却期：提示条重新出现。
    now += const Duration(hours: 24).inMilliseconds;
    final afterCooldown = await checkerFor(
      manifest,
      store: store,
      nowMillis: clock,
      policy: fastPolicy,
    );
    await pumpGate(tester, checker: afterCooldown);
    expect(find.byType(UpdateBanner), findsOneWidget);
  });

  testWidgets('清单要求强制更新 → 全屏页，没有稍后/跳过', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '2.0.0',
        minSupportedVersion: '1.5.0',
        downloadUrl: 'https://example.com/app',
      ),
    );
    await pumpGate(tester, checker: checker);

    expect(find.byType(UpdateRequiredPage), findsOneWidget);
    expect(find.text('需要更新'), findsOneWidget);
    expect(find.text('当前 1.2.0 → 最新 2.0.0'), findsOneWidget);
    expect(find.text('稍后'), findsNothing);
    expect(find.text('跳过此版本'), findsNothing);
  });

  testWidgets('强制更新点「立即更新」→ 打开链接后继续挡着', (tester) async {
    var opened = 0;
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '2.0.0',
        minSupportedVersion: '1.5.0',
        downloadUrl: 'https://example.com/app',
      ),
    );
    await pumpGate(
      tester,
      checker: checker,
      onOpenDownload: (_) async => opened++,
    );

    await tester.tap(find.text('立即更新'));
    await tester.pumpAndSettle();

    expect(opened, 1);
    expect(
      find.byType(UpdateRequiredPage),
      findsOneWidget,
      reason: '强制更新时用户没更新成功就还得挡着',
    );
  });

  testWidgets('强制更新但清单没给下载地址 → 降级成可关闭提示条，不留死胡同', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '2.0.0',
        minSupportedVersion: '1.5.0',
      ),
    );
    await pumpGate(tester, checker: checker);

    expect(find.byType(UpdateRequiredPage), findsNothing, reason: '没有下载地址就不能强制');
    expect(find.byType(UpdateBanner), findsOneWidget);
    expect(find.text('新版本 2.0.0 可用'), findsOneWidget);
  });

  testWidgets('客户端配置的最低版本门槛命中 → 全屏页（默认关）', (tester) async {
    const manifest = UpdateManifest(
      latestVersion: '1.4.0',
      downloadUrl: 'https://example.com/app',
    );

    // 默认（不传配置）：只是提示条
    await pumpGate(tester, checker: await checkerFor(manifest));
    expect(find.byType(UpdateRequiredPage), findsNothing);
    expect(find.byType(UpdateBanner), findsOneWidget);

    // 注入门槛 1.3.0 > 当前 1.2.0：强制全屏
    await pumpGate(
      tester,
      checker: await checkerFor(manifest),
      minSupportedVersion: '1.3.0',
    );
    expect(find.byType(UpdateRequiredPage), findsOneWidget);
    expect(find.text('需要更新'), findsOneWidget);
  });

  testWidgets('客户端门槛低于当前版本 → 不强制', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '1.4.0',
        downloadUrl: 'https://example.com/app',
      ),
    );
    await pumpGate(
      tester,
      checker: checker,
      minSupportedVersion: '1.1.0',
    );

    expect(find.byType(UpdateRequiredPage), findsNothing);
    expect(find.byType(UpdateBanner), findsOneWidget);
  });

  testWidgets('打开链接抛异常 → 不把 app 弄崩', (tester) async {
    final checker = await checkerFor(
      const UpdateManifest(
        latestVersion: '1.4.0',
        downloadUrl: 'https://example.com/app',
      ),
    );
    await pumpGate(
      tester,
      checker: checker,
      onOpenDownload: (_) async => throw Exception('没有浏览器'),
    );

    await tester.tap(find.text('立即更新'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('业务页面'), findsOneWidget);
  });
}
