import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TextAnnotation ann({String? question = '什么是光合作用？'}) => TextAnnotation(
    id: 'a1',
    documentId: 'doc-1',
    start: 0,
    end: 4,
    quote: '光合作用',
    prefix: '',
    suffix: '',
    question: question,
  );

  Future<void> pump(WidgetTester tester, Widget child) async {
    final tokens = tokensFor(ThemeStyle.ios26, false);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      ),
    );
  }

  testWidgets('AnnotationBadgeChip：无编号 + 辅助行 + 行尾插槽 + 撑满宽度 + 长按', (tester) async {
    var taps = 0;
    var longPresses = 0;
    await pump(
      tester,
      SizedBox(
        width: 340,
        child: AnnotationBadgeChip(
          key: const ValueKey('chip'),
          label: '什么是光合作用？',
          trailing: const Icon(Icons.expand_more, size: 18),
          supporting: const Text('前文 光合作用 后文'),
          maxWidth: double.infinity,
          expand: true,
          onTap: () => taps++,
          onLongPress: () => longPresses++,
        ),
      ),
    );
    expect(find.text('什么是光合作用？'), findsOneWidget);
    expect(find.text('前文 光合作用 后文'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    // 无编号：不渲染数字圆徽。
    expect(find.byType(AnnotationNumberBadge), findsNothing);
    final chipWidth = tester.getSize(find.byKey(const ValueKey('chip'))).width;
    expect(chipWidth, 340, reason: 'expand 撑满父宽');

    await tester.tap(find.byKey(const ValueKey('chip')));
    await tester.pump();
    expect(taps, 1);
    await tester.longPress(find.byKey(const ValueKey('chip')));
    await tester.pump();
    expect(longPresses, 1);
  });

  testWidgets('AnnotationExpansionPanel：槽位（前置/状态/操作/无标签问题/自定义答案/底部操作/点击）', (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      AnnotationExpansionPanel(
        annotation: ann(),
        showTopSeparator: false,
        leading: const AppBadge(text: '高亮'),
        status: const Text('还没答'),
        trailing: IconButton(
          key: const ValueKey('menu'),
          onPressed: () {},
          icon: const Icon(Icons.more_horiz),
        ),
        showQuestionLabel: false,
        answerBuilder: (context, text) => Text('摘要：$text'),
        footerActions: [
          TextButton(
            key: const ValueKey('continue'),
            onPressed: () {},
            child: const Text('继续问这句'),
          ),
        ],
        onTap: () => taps++,
      ),
    );
    expect(find.text('「光合作用」'), findsOneWidget);
    expect(find.text('高亮'), findsOneWidget);
    expect(find.text('还没答'), findsOneWidget);
    expect(find.byKey(const ValueKey('menu')), findsOneWidget);
    // 默认「回答」标签与「删除」按钮被槽位替代；问题不带「问题：」标签。
    expect(find.text('问题'), findsNothing);
    expect(find.text('回答'), findsNothing);
    expect(find.text('删除标注'), findsNothing);
    expect(find.text('还没有回答'), findsOneWidget);
    expect(find.text('继续问这句'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('continue')));
    await tester.pump();
    await tester.tap(find.byType(AppBadge));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('AnnotationExpansionPanel：有答案走 answerBuilder，纯高亮走 highlightBody，默认行为不变', (
    tester,
  ) async {
    await pump(
      tester,
      Column(
        children: [
          AnnotationExpansionPanel(
            annotation: ann(),
            answer: const AnnotationAnswer(id: 'ans', text: '叶绿体是场所'),
            answerBuilder: (context, text) => Text('摘要：$text'),
          ),
          AnnotationExpansionPanel(
            annotation: ann(question: null),
            highlightBody: const Text('前后文上下文'),
          ),
          AnnotationExpansionPanel(
            annotation: ann(),
            onDelete: () {},
          ),
        ],
      ),
    );
    expect(find.text('摘要：叶绿体是场所'), findsOneWidget);
    expect(find.text('前后文上下文'), findsOneWidget);
    // 默认行为：带「问题：」标签与「删除」按钮，问题无答案时给默认提示。
    expect(find.text('问题'), findsNWidgets(2));
    expect(find.text('还没有回答'), findsOneWidget);
    expect(find.text('删除标注'), findsOneWidget);
  });

  testWidgets('AnnotationExpansionPanel：noAnswerBuilder 替代默认未回答文案（带重试/生成中态）', (
    tester,
  ) async {
    await pump(
      tester,
      AnnotationExpansionPanel(
        annotation: ann(),
        noAnswerBuilder: (context) => const Text('自定义未答状态'),
      ),
    );
    expect(find.text('自定义未答状态'), findsOneWidget);
    expect(find.text('还没有回答'), findsNothing);
  });
}
