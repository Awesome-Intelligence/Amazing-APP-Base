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
  testWidgets('完成待办达到阈值 → 弹评分弹窗；同版本不再重复弹', (tester) async {
    final now = DateTime(2026, 6, 1).millisecondsSinceEpoch;
    final tracker = RatingPromptTracker(
      backend: MemoryStorageBackend(),
      nowMillis: () => now,
      initialState: RatingPromptState(
        firstSeenAtMillis: now - const Duration(days: 10).inMilliseconds,
        keyActionCount: 4,
      ),
    );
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

    expect(find.text('喜欢这个应用吗？'), findsOneWidget);
    await tester.tap(find.text('去评分'));
    await tester.pumpAndSettle();

    expect(reviewCalls, 1);
    final state = await tracker.current();
    expect(state.promptedVersion, demoAppVersion);

    // 再加一条完成：同一版本已经弹过，不再弹。
    await store.todos.add('交周报');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('完成').first);
    await tester.pumpAndSettle();
    expect(find.text('喜欢这个应用吗？'), findsNothing);

    // 等撤销提示条的 5 秒计时器走完，测试结束时不留 pending timer。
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
