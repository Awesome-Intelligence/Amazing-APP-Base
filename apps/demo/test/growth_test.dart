import 'package:demo/main.dart' show demoAppVersion;
import 'package:demo/platform/share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:material_ui/material_ui.dart' show ListView, Offset;

import 'support.dart';

class _FakeShareService implements ShareService {
  String? text;
  String? subject;

  @override
  Future<void> shareText(String text, {String? subject}) async {
    this.text = text;
    this.subject = subject;
  }
}

void main() {
  RatingPromptTracker readyTracker(int now) => RatingPromptTracker(
        backend: MemoryStorageBackend(),
        nowMillis: () => now,
        initialState: RatingPromptState(
          firstSeenAtMillis: now - const Duration(days: 10).inMilliseconds,
          keyActionCount: 4,
          activeDayCount: 3,
        ),
      );

  testWidgets('完成待办达标 → 无自定义预询问框，停顿后直接请求系统评分；同版本不重复', (tester) async {
    final now = DateTime(2026, 6, 1).millisecondsSinceEpoch;
    final tracker = readyTracker(now);
    var reviewCalls = 0;

    final store = await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      ratingPrompt: tracker,
      onRequestReview: () async => reviewCalls++,
    );
    await store.todos.add('写完周报');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('完成').first);
    await tester.pumpAndSettle();

    // 停顿期（默认 2 秒）内不弹任何自定义对话框，也不立刻触发系统评分。
    expect(find.text('喜欢这个应用吗？'), findsNothing);
    expect(reviewCalls, 0);

    // 推进过停顿期 → 直接向系统发起一次请求。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(reviewCalls, 1);
    expect(find.text('喜欢这个应用吗？'), findsNothing);
    final state = await tracker.current();
    expect(state.promptedVersion, demoAppVersion);
    expect(state.requestTimestampsMillis, hasLength(1));

    // 再加一条完成：同一版本已经发起过，不再重复请求。
    await store.todos.add('交周报');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('完成').first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(reviewCalls, 1);

    // 等撤销提示条的计时器走完，测试结束时不留 pending timer。
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('停顿期内用户切去设置页 → 放弃本次且不消耗版本配额', (tester) async {
    final now = DateTime(2026, 6, 1).millisecondsSinceEpoch;
    final tracker = readyTracker(now);
    var reviewCalls = 0;

    final store = await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      ratingPrompt: tracker,
      onRequestReview: () async => reviewCalls++,
    );
    await store.todos.add('写完周报');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('完成').first);
    await tester.pumpAndSettle();

    // 在 2 秒停顿期内切到设置页（ModalRoute.isCurrent 变 false）。
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(reviewCalls, 0);
    expect((await tracker.current()).promptedVersion, isNull);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('设置页常驻「去商店评价」走手动商店页而非系统评分 API；打不开时提示', (tester) async {
    var manualCalls = 0;
    var reviewCalls = 0;
    var manualResult = true;

    await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      onRequestReview: () async => reviewCalls++,
      onOpenStoreReview: () async {
        manualCalls++;
        return manualResult;
      },
    );

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('去商店评价'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('去商店评价'));
    await tester.pumpAndSettle();

    expect(manualCalls, 1);
    expect(reviewCalls, 0, reason: '手动入口不能走有配额且静默的 requestReview');

    manualResult = false;
    await tester.tap(find.text('去商店评价'));
    await tester.pumpAndSettle();
    expect(manualCalls, 2);
    expect(find.text('暂时打不开商店页面，请稍后再试'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('设置页分享入口：文案来自 KitStrings，调 share_plus 接线', (tester) async {
    final share = _FakeShareService();
    await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      shareService: share,
    );

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();

    // 设置页 ListView 懒加载，分享入口在帮助分组底部，先滚到可见。
    await tester.dragUntilVisible(
      find.text('分享给朋友'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('分享给朋友'), findsOneWidget);

    await tester.tap(find.text('分享给朋友'));
    await tester.pumpAndSettle();

    expect(share.subject, '分享给朋友');
    expect(share.text, '我在用「待办助手」：$demoShareLink');
  });
}
