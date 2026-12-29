import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TextAnnotation ann(
    String id, {
    String quote = '片段',
    String? question,
    AnnotationState state = AnnotationState.active,
    int start = 0,
    int end = 2,
  }) => TextAnnotation(
    id: id,
    documentId: 'doc-1',
    start: start,
    end: end,
    quote: quote,
    prefix: '',
    suffix: '',
    question: question,
    state: state,
  );

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
  }) async {
    final tokens = tokensFor(ThemeStyle.ios26, dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(body: child),
          ),
        ),
      ),
    );
  }

  group('AnnotationNumberBadge / AnnotationBadgeChip', () {
    testWidgets('徽章是圆形数字组件，不是 ① 字符；选中态切换底色', (tester) async {
      await pump(
        tester,
        const Row(
          children: [
            AnnotationNumberBadge(number: 1),
            AnnotationNumberBadge(number: 2, selected: true),
          ],
        ),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('①'), findsNothing);
      final containers = tester
          .widgetList<Container>(find.byType(Container))
          .where((c) => c.decoration is BoxDecoration)
          .toList();
      expect(containers.length, 2);
      final first = containers[0].decoration! as BoxDecoration;
      final second = containers[1].decoration! as BoxDecoration;
      expect(first.shape, BoxShape.circle);
      expect(first.color, isNot(second.color));
    });

    testWidgets('徽章胶囊展示问题/答案预览，点击触发回调', (tester) async {
      var taps = 0;
      await pump(
        tester,
        AnnotationBadgeChip(
          number: 1,
          label: '它起什么作用？',
          hasAnswer: true,
          answerPreview: '吸收光能',
          onTap: () => taps++,
        ),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('它起什么作用？'), findsOneWidget);
      expect(find.text('吸收光能'), findsOneWidget);
      await tester.tap(find.byType(AnnotationBadgeChip));
      expect(taps, 1);
      expect(tester.getSize(find.byType(AnnotationBadgeChip)).height,
          greaterThanOrEqualTo(44));
    });
  });

  group('AnnotationReviewList', () {
    testWidgets('列出引用/问题/回答；可定位项点击返回 jump target', (tester) async {
      AnnotationJumpTarget? jumped;
      final items = [
        AnnotationReviewItem(
          annotation: ann('a1', quote: '叶绿体', question: '它做什么？'),
          answer: const AnnotationAnswer(id: 'ans', text: '吸收光能'),
          number: 1,
        ),
        AnnotationReviewItem(
          annotation: ann('a2', quote: '纯高亮片段', question: null),
          number: 2,
        ),
        AnnotationReviewItem(
          annotation: ann(
            'a3',
            quote: '失配片段',
            question: '旧问题',
            state: AnnotationState.orphan,
          ),
        ),
      ];
      await pump(
        tester,
        AnnotationReviewList(
          items: items,
          header: '标注列表',
          onJump: (target) => jumped = target,
        ),
      );
      expect(find.text('标注列表'), findsOneWidget);
      expect(find.text('「叶绿体」'), findsOneWidget);
      expect(find.text('它做什么？'), findsOneWidget);
      expect(find.text('吸收光能'), findsOneWidget);
      expect(find.text('纯高亮（没有问题）'), findsOneWidget);
      expect(find.text('原文已变化，无法定位'), findsOneWidget);
      // 失配项不可点：点它不触发跳转。
      await tester.tap(find.text('「失配片段」'));
      expect(jumped, isNull);
      await tester.tap(find.text('「叶绿体」'));
      expect(jumped, const AnnotationJumpTarget(documentId: 'doc-1', annotationId: 'a1'));
    });

    testWidgets('空列表显示底座空态', (tester) async {
      await pump(tester, const AnnotationReviewList(items: []));
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('还没有标注'), findsOneWidget);
    });

    testWidgets('暗色 iOS 26 渲染正常（不渲染 Material 卡片套卡片）', (tester) async {
      await pump(
        tester,
        AnnotationReviewList(
          items: [
            AnnotationReviewItem(
              annotation: ann('a1', quote: '叶子', question: '问'),
              number: 1,
            ),
          ],
        ),
        dark: true,
      );
      expect(find.text('「叶子」'), findsOneWidget);
      expect(find.byType(GroupedSection), findsOneWidget);
    });
  });

  group('BatchQuestionBar', () {
    testWidgets('count=0 不占位；有数量时显示并回调；busy 禁用', (tester) async {
      var asked = 0;
      await pump(
        tester,
        BatchQuestionBar(count: 0, onAsk: () => asked++),
      );
      expect(find.byType(SmallSecondaryButton), findsNothing);

      await pump(
        tester,
        BatchQuestionBar(
          count: 2,
          info: '已回填 1 条',
          onAsk: () => asked++,
        ),
      );
      expect(find.text('批量提问 2'), findsOneWidget);
      expect(find.text('已回填 1 条'), findsOneWidget);
      await tester.tap(find.text('批量提问 2'));
      expect(asked, 1);

      await pump(
        tester,
        BatchQuestionBar(count: 2, busy: true, onAsk: () => asked++),
      );
      expect(find.text('正在批量回答…'), findsOneWidget);
      await tester.tap(find.text('正在批量回答…'));
      expect(asked, 1);
    });

    testWidgets('错误提示以 AppNotice 呈现', (tester) async {
      await pump(
        tester,
        BatchQuestionBar(count: 1, error: '批问失败，请重试', onAsk: () {}),
      );
      expect(find.byType(AppNotice), findsOneWidget);
      expect(find.text('批问失败，请重试'), findsOneWidget);
    });
  });
}
