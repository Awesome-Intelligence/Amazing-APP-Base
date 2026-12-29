import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

const _md =
    '光合作用是绿色植物利用光能，把二氧化碳和水合成有机物并释放氧气的过程。\n\n'
    '**叶绿体**是完成这一过程的场所，它含有的叶绿素能吸收光能。\n\n'
    '这一过程把光能转变成化学能储存在有机物中。';

void main() {
  const highlightSentence = '叶绿体是完成这一过程的场所，它含有的叶绿素能吸收光能。';

  late RichDocument doc;
  late TextAnnotation annotation;

  setUp(() {
    doc = RichDocument.parse(_md, documentId: 'doc-1');
    final start = doc.plainText.indexOf(highlightSentence);
    annotation = TextAnnotation.create(
      id: 'a1',
      documentId: 'doc-1',
      documentText: doc.plainText,
      start: start,
      end: start + highlightSentence.length,
      question: '叶绿体起什么作用？',
    );
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    ThemeStyle style = ThemeStyle.ios26,
  }) async {
    final tokens = tokensFor(style, dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('A：AnnotatableRichText', () {
    testWidgets('连续富文本：整段一个 SelectableText，plainText 与文档一致', (
      tester,
    ) async {
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: [annotation],
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
      );
      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      final span = selectable.textSpan!;
      expect(span.toPlainText(), doc.plainText);
      // 富文本样式（粗体）保留在 span 上。
      final spans = span.children!.whereType<TextSpan>().toList();
      expect(
        spans.any((s) => s.style?.fontWeight == FontWeight.w700),
        isTrue,
      );
      // 高亮不靠 TextStyle.backgroundColor（那是灰色矩形块压字的来源），
      // 改由底层 CustomPaint 画圆角荧光底。
      expect(spans, isNotEmpty);
      for (final s in spans) {
        expect(s.style?.backgroundColor, isNull);
      }
      expect(
        find.descendant(
          of: find.byType(AnnotatableRichText),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
    });

    testWidgets('徽章是圆底数字组件 + 问题摘要 + 答案预览，点击回调', (tester) async {
      final tapped = <String>[];
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: [annotation],
          answers: const {
            'a1': AnnotationAnswer(id: 'ans', text: '叶绿体是光合作用的场所。'),
          },
          onSelectionSettled: (_) {},
          onAnnotationTap: (a) => tapped.add(a.id),
        ),
      );
      expect(find.text('①'), findsNothing);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('叶绿体起什么作用？'), findsOneWidget);
      expect(find.text('叶绿体是光合作用的场所。'), findsOneWidget);
      expect(find.byType(AnnotationBadgeChip), findsOneWidget);
      await tester.tap(find.byType(AnnotationBadgeChip));
      expect(tapped, ['a1']);
    });

    testWidgets('就近展开：正文下方显示引用线面板，删除回调触发', (tester) async {
      var deleted = '';
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: [annotation],
          answers: const {
            'a1': AnnotationAnswer(id: 'ans', text: '吸收光能。'),
          },
          expandedAnnotationId: 'a1',
          onDeleteAnnotation: (a) => deleted = a.id,
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
      );
      expect(find.byType(AnnotationExpansionPanel), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AnnotationExpansionPanel),
          matching: find.text('吸收光能。'),
        ),
        findsOneWidget,
      );
      expect(find.text('回答'), findsOneWidget);
      await tester.tap(find.text('删除标注'));
      expect(deleted, 'a1');
    });

    testWidgets('待确认范围待高亮（pendingRange）与暗色主题渲染正常', (tester) async {
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: [annotation],
          pendingRange: AnnotationRange(
            annotation.start,
            annotation.start + 3,
          ),
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
        dark: true,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(SelectableText), findsOneWidget);
      final darkTokens = tokensFor(ThemeStyle.ios26, true);
      expect(darkTokens.ios26Surfaces.highlight.a, lessThan(1));
    });

    testWidgets('clearSelection 重建 SelectableText 清空选区', (tester) async {
      final key = GlobalKey<AnnotatableRichTextState>();
      await pump(
        tester,
        AnnotatableRichText(
          key: key,
          document: doc,
          annotations: [annotation],
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
      );
      final before = tester.widget<SelectableText>(find.byType(SelectableText));
      key.currentState!.clearSelection();
      await tester.pump();
      final after = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(after.key, isNot(before.key));
      expect(AnnotatableRichText.selectionSettleDelay.inMilliseconds, 450);
    });

    testWidgets('showBadges=false 时不渲染徽章；无标注时也不渲染', (tester) async {
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: [annotation],
          showBadges: false,
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
      );
      expect(find.byType(AnnotationBadgeChip), findsNothing);
      await pump(
        tester,
        AnnotatableRichText(
          document: doc,
          annotations: const [],
          onSelectionSettled: (_) {},
          onAnnotationTap: (_) {},
        ),
      );
      expect(find.byType(AnnotationBadgeChip), findsNothing);
    });
  });

  group('G：EmptyStateView / ChatComposerBar', () {
    testWidgets('EmptyStateView：图标圆底 + 标题 + 副标题 + 行动', (tester) async {
      var acted = 0;
      await pump(
        tester,
        EmptyStateView(
          symbol: KitSymbols.bookmarks,
          title: '还没有标注',
          subtitle: '在回答上划一句试试',
          actionLabel: '开始',
          onAction: () => acted++,
          secondaryActionLabel: '稍后',
          onSecondaryAction: () {},
        ),
      );
      expect(find.text('还没有标注'), findsOneWidget);
      expect(find.text('在回答上划一句试试'), findsOneWidget);
      expect(find.byType(KitIcon), findsOneWidget);
      final icon = tester.widget<Icon>(find.byType(Icon).first);
      expect(icon.icon?.fontFamily, kSfSymbolsFontFamily);
      await tester.tap(find.text('开始'));
      expect(acted, 1);
      expect(find.text('稍后'), findsOneWidget);
    });

    testWidgets('ChatComposerBar：空输入禁用发送；输入后启用并可发送', (
      tester,
    ) async {
      final controller = TextEditingController();
      var sent = 0;
      var mic = 0;
      await pump(
        tester,
        ChatComposerBar(
          controller: controller,
          placeholder: '说点什么…',
          onSend: () => sent++,
          onMicTap: () => mic++,
          micContentDescription: '语音输入',
        ),
      );
      FilledIconButton sendButton() =>
          tester.widget<FilledIconButton>(find.byType(FilledIconButton));
      expect(sendButton().enabled, isFalse);
      expect(sendButton().onPressed, isNull);
      await tester.tap(find.byType(FilledIconButton));
      expect(sent, 0);

      controller.text = '你好';
      await tester.pump();
      expect(sendButton().enabled, isTrue);
      await tester.tap(find.byType(FilledIconButton));
      expect(sent, 1);

      // 只有空白也禁用。
      controller.text = '   ';
      await tester.pump();
      expect(sendButton().enabled, isFalse);
    });

    testWidgets('ChatComposerBar：忙碌态禁用输入与发送并显示小转圈', (tester) async {
      final controller = TextEditingController(text: '待发送');
      var sent = 0;
      await pump(
        tester,
        ChatComposerBar(
          controller: controller,
          placeholder: '说点什么…',
          onSend: () => sent++,
          onMicTap: () {},
          micContentDescription: '语音输入',
          busy: true,
        ),
      );
      final send = tester.widget<FilledIconButton>(
        find.byType(FilledIconButton),
      );
      expect(send.enabled, isFalse);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(FilledIconButton));
      expect(sent, 0);
    });

    testWidgets('ChatComposerBar：语音入口可点；showVoiceEntry=false 时隐藏', (
      tester,
    ) async {
      final controller = TextEditingController();
      var mic = 0;
      await pump(
        tester,
        ChatComposerBar(
          controller: controller,
          placeholder: '说点什么…',
          onSend: () {},
          onMicTap: () => mic++,
          micContentDescription: '语音输入',
        ),
      );
      // 输入栏内语音按钮是 IconButton（tooltip 语音输入）。
      await tester.tap(find.byTooltip('语音输入'));
      expect(mic, 1);

      await pump(
        tester,
        ChatComposerBar(
          controller: controller,
          placeholder: '说点什么…',
          onSend: () {},
          onMicTap: () {},
          micContentDescription: '语音输入',
          showVoiceEntry: false,
        ),
      );
      expect(find.byTooltip('语音输入'), findsNothing);
    });
  });
}
