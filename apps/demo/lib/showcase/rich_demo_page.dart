import 'dart:async';

import 'package:kit/kit.dart'
    show
        AnnotationAnswer,
        AnnotationRange,
        BatchQuestionContract,
        RichDocument,
        TextAnnotation;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 富文本 + 标注场景页 —— A–G 回流能力的同场景活文档。
///
/// 一块 iOS 26 分组卡里放：连续富文本文档（段落 + 行内粗体）、荧光圆角高亮、
/// 圆底数字徽章、就近展开面板、多标注批问按钮；下方是标注复习列表与聊天输入栏；
/// 右上角可切到空状态（图标圆底 + 标题 + 副标题 + 行动）。
/// 数据全是页面自己的示例，交互全部走 kit 的公开组件与纯 Dart 契约。
class RichDemoPage extends StatefulWidget {
  const RichDemoPage({super.key, this.initialShowEmpty = false});

  final bool initialShowEmpty;

  @override
  State<RichDemoPage> createState() => _RichDemoPageState();
}

class _RichDemoPageState extends State<RichDemoPage> {
  static const String _markdown =
      '光合作用是绿色植物利用光能，把二氧化碳和水合成有机物并释放氧气的过程。\n\n'
      '**叶绿体**是完成这一过程的场所，它含有的叶绿素能吸收光能。\n\n'
      '这一过程把光能转变成化学能储存在有机物中，是大多数生物能量和氧气的来源。';
  static const String _highlightSentence =
      '叶绿体是完成这一过程的场所，它含有的叶绿素能吸收光能。';
  static const String _secondSentence = '这一过程把光能转变成化学能';
  static const String _question = '叶绿体在光合作用里起什么作用？';
  static const String _answer = '叶绿体是光合作用的场所，里面的叶绿素能吸收光能。';

  late final RichDocument _document;
  final List<TextAnnotation> _annotations = <TextAnnotation>[];
  final Map<String, AnnotationAnswer> _answers = <String, AnnotationAnswer>{};
  final TextEditingController _input = TextEditingController();
  AnnotationRange? _pendingRange;
  String? _expandedId;
  bool _showEmpty = false;
  bool _batchBusy = false;
  String? _batchInfo;
  bool _sending = false;
  int _nextId = 3;

  @override
  void initState() {
    super.initState();
    _showEmpty = widget.initialShowEmpty;
    _document = RichDocument.parse(_markdown, documentId: 'rich-demo');
    final start = _document.plainText.indexOf(_highlightSentence);
    final first = TextAnnotation.create(
      id: 'a1',
      documentId: 'rich-demo',
      documentText: _document.plainText,
      start: start,
      end: start + _highlightSentence.length,
      question: _question,
    ).withAnswer('ans-1');
    _annotations.add(first);
    _answers['a1'] = const AnnotationAnswer(id: 'ans-1', text: _answer);
    final secondStart = _document.plainText.indexOf(_secondSentence);
    if (secondStart >= 0) {
      _annotations.add(
        TextAnnotation.create(
          id: 'a2',
          documentId: 'rich-demo',
          documentText: _document.plainText,
          start: secondStart,
          end: secondStart + _secondSentence.length,
        ),
      );
    }
    _expandedId = 'a1';
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Map<String, int> get _numbers => <String, int>{
    for (var i = 0; i < _annotations.length; i++) _annotations[i].id: i + 1,
  };

  void _onSelectionSettled(AnnotationRange range) {
    setState(() => _pendingRange = range);
    final n = range.end - range.start;
    showAppNotice(
      context,
      message: '已选中 $n 字：示例里只做待确认高亮，落库由 app 接标注模型',
      severity: NoticeSeverity.info,
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _pendingRange == range) {
        setState(() => _pendingRange = null);
      }
    });
  }

  void _onHighlight(AnnotationRange range) {
    final id = 'a${_nextId++}';
    final created = TextAnnotation.create(
      id: id,
      documentId: 'rich-demo',
      documentText: _document.plainText,
      start: range.start,
      end: range.end,
    );
    setState(() {
      _annotations.add(created);
      _pendingRange = null;
      _expandedId = id;
    });
  }

  void _onAnnotationTap(TextAnnotation annotation) {
    setState(() {
      _expandedId = _expandedId == annotation.id ? null : annotation.id;
    });
  }

  void _onDelete(TextAnnotation annotation) {
    setState(() {
      _annotations.removeWhere((a) => a.id == annotation.id);
      _answers.remove(annotation.id);
      if (_expandedId == annotation.id) _expandedId = null;
    });
  }

  Future<void> _askBatch() async {
    if (_batchBusy) return;
    final candidates = BatchQuestionContract.candidates(_annotations);
    if (candidates.isEmpty) return;
    setState(() {
      _batchBusy = true;
      _batchInfo = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final prompt = BatchQuestionContract.buildPrompt(
      answerText: _document.plainText,
      annotations: candidates,
    );
    setState(() {
      _batchBusy = false;
      _batchInfo = '已按批问契约组装 ${candidates.length} 条问题（${prompt.length} 字，演示未联网）';
    });
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    _input.clear();
    setState(() => _sending = true);
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _sending = false);
      showAppNotice(
        context,
        message: '发送状态示例：输入栏已复位',
        severity: NoticeSeverity.info,
      );
    });
  }

  List<AnnotationReviewItem> get _reviewItems {
    final numbers = _numbers;
    return [
      for (final annotation in _annotations)
        if (annotation.isActive)
          AnnotationReviewItem(
            annotation: annotation,
            answer: _answers[annotation.id],
            number: numbers[annotation.id],
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);
    final candidates = BatchQuestionContract.candidates(_annotations);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Header(
            title: 'AI 标注',
            leading1: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              tooltip: strings.back,
              icon: const KitIcon(KitSymbols.back, size: KitIconSize.medium),
            ),
            action1: IconButton(
              onPressed: () {},
              tooltip: '导入文件',
              icon: const KitIcon(
                KitSymbols.attach,
                size: KitIconSize.medium,
              ),
            ),
            action2: IconButton(
              onPressed: () => setState(() => _showEmpty = !_showEmpty),
              tooltip: '标注列表',
              icon: const KitIcon(
                KitSymbols.bookmarks,
                size: KitIconSize.medium,
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: themedInsets(
                context,
                const EdgeInsets.fromLTRB(16, 8, 16, 16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            _showEmpty ? '空状态' : '光合作用',
                            style: tokens.textTheme.displayLarge,
                          ),
                        ),
                        TextActionButton(
                          text: _showEmpty ? '返回示例' : '空状态示例',
                          onPressed: () =>
                              setState(() => _showEmpty = !_showEmpty),
                        ),
                      ],
                    ),
                  ),
                  if (_showEmpty)
                    EmptyStateView(
                      symbol: KitSymbols.bookmarks,
                      title: '还没有标注',
                      subtitle: '在 AI 回答上划一句，问问它是什么意思',
                      actionLabel: '试试示例',
                      onAction: () => setState(() => _showEmpty = false),
                    )
                  else ...[
                    GroupedSection(
                      header: '示例回答',
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  KitIcon(
                                    KitSymbols.lightbulb,
                                    size: KitIconSize.small,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '示例回答',
                                    style: tokens.textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              AnnotatableRichText(
                                key: const ValueKey('rich-demo-text'),
                                document: _document,
                                annotations: _annotations,
                                annotationNumbers: _numbers,
                                answers: _answers,
                                pendingRange: _pendingRange,
                                expandedAnnotationId: _expandedId,
                                onDeleteAnnotation: _onDelete,
                                onSelectionSettled: _onSelectionSettled,
                                onAnnotationTap: _onAnnotationTap,
                                onAskRequested: _onSelectionSettled,
                                onHighlightRequested: _onHighlight,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  KitIcon(
                                    KitSymbols.handTap,
                                    size: KitIconSize.small,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '试试划一下这句话',
                                    style: tokens.textTheme.labelMedium
                                        ?.copyWith(color: scheme.primary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              BatchQuestionBar(
                                key: const ValueKey('rich-demo-batch'),
                                count: candidates.length,
                                busy: _batchBusy,
                                info: _batchInfo,
                                onAsk: () => unawaited(_askBatch()),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text(
                        '标注列表',
                        style: tokens.textTheme.titleMedium?.copyWith(
                          fontWeight: accessibleFontWeight(
                            context,
                            FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    AnnotationReviewList(
                      items: _reviewItems,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      onJump: (target) {
                        setState(() => _expandedId = target.annotationId);
                        showAppNotice(
                          context,
                          message: '已定位到「${target.annotationId}」',
                          severity: NoticeSeverity.info,
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          ChatComposerBar(
            controller: _input,
            placeholder: '说点什么…',
            busy: _sending,
            onSend: _send,
            onMicTap: () => showAppNotice(
              context,
              message: '语音输入示例：入口已就位',
              severity: NoticeSeverity.info,
            ),
            micContentDescription: '语音输入',
            sendKey: const ValueKey('rich-demo-send'),
          ),
        ],
      ),
    );
  }
}
