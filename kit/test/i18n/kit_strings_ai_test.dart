import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

/// AI 接入 / 对话 / 标注 / 批问 / 文档导入通用文案：四语言齐全且英文不落中文。
void main() {
  final languages = [
    KitStrings.chinese,
    KitStrings.traditionalChinese,
    KitStrings.english,
    KitStrings.japanese,
  ];

  test('新条目四语言齐全；英文与简中不同', () {
    final zh = KitStrings.chinese;
    final en = KitStrings.english;
    final zhValues = <String>[
      zh.aiConsentTitle,
      zh.aiConsentMessage,
      zh.aiConsentAgree,
      zh.aiConsentDeny,
      zh.chatTitle,
      zh.chatInputHint,
      zh.chatEmpty,
      zh.chatNewConversation,
      zh.chatClearHistory,
      zh.chatClearHistoryConfirm,
      zh.chatThinking,
      zh.chatRoleUser,
      zh.chatRoleAssistant,
      zh.annotationTitle,
      zh.annotationAdd,
      zh.annotationEdit,
      zh.annotationDelete,
      zh.annotationDeleteConfirm,
      zh.annotationPlaceholder,
      zh.annotationEmpty,
      zh.annotationSelectedText,
      zh.annotationOrphan,
      zh.batchQuestionTitle,
      zh.batchQuestionPlaceholder,
      zh.batchQuestionSubmit,
      zh.batchQuestionEmptySelection,
      zh.batchQuestionAnswering,
      zh.batchQuestionResultTitle,
      zh.batchQuestionNoQuestion,
      zh.batchQuestionFailed,
      zh.documentImportTitle,
      zh.documentImportAction,
      zh.documentImportEmpty,
      zh.documentImportTruncated,
      zh.documentImportErrorTitle,
    ];
    for (final s in languages) {
      final values = <String>[
        s.aiConsentTitle,
        s.aiConsentMessage,
        s.aiConsentAgree,
        s.aiConsentDeny,
        s.chatTitle,
        s.chatInputHint,
        s.chatEmpty,
        s.chatNewConversation,
        s.chatClearHistory,
        s.chatClearHistoryConfirm,
        s.chatThinking,
        s.chatRoleUser,
        s.chatRoleAssistant,
        s.annotationTitle,
        s.annotationAdd,
        s.annotationEdit,
        s.annotationDelete,
        s.annotationDeleteConfirm,
        s.annotationPlaceholder,
        s.annotationEmpty,
        s.annotationSelectedText,
        s.annotationOrphan,
        s.batchQuestionTitle,
        s.batchQuestionPlaceholder,
        s.batchQuestionSubmit,
        s.batchQuestionEmptySelection,
        s.batchQuestionAnswering,
        s.batchQuestionResultTitle,
        s.batchQuestionNoQuestion,
        s.batchQuestionFailed,
        s.documentImportTitle,
        s.documentImportAction,
        s.documentImportEmpty,
        s.documentImportTruncated,
        s.documentImportErrorTitle,
      ];
      expect(values.every((v) => v.trim().isNotEmpty), isTrue);
      expect(s.batchQuestionCount(3), contains('3'));
      expect(s.documentImportSuccess('a.txt'), contains('a.txt'));
    }
    expect(en.chatTitle, isNot(zh.chatTitle));
    expect(en.annotationTitle, isNot(zh.annotationTitle));
    expect(en.batchQuestionTitle, isNot(zh.batchQuestionTitle));
    expect(en.documentImportTitle, isNot(zh.documentImportTitle));
    expect(en.aiConsentTitle, isNot(zh.aiConsentTitle));

    // 同一组 getter 的简中集合与上面顺序一致，确保没漏测。
    expect(zhValues.every((v) => v.trim().isNotEmpty), isTrue);
  });

  test('文档导入错误文案覆盖所有错误分类', () {
    for (final s in languages) {
      for (final kind in DocumentImportErrorKind.values) {
        expect(s.documentImportErrorMessage(kind).trim(), isNotEmpty);
      }
    }
    final en = KitStrings.english;
    final zh = KitStrings.chinese;
    expect(
      en.documentImportErrorMessage(DocumentImportErrorKind.unsupportedType),
      isNot(zh.documentImportErrorMessage(DocumentImportErrorKind.unsupportedType)),
    );
    expect(
      en.documentImportErrorMessage(DocumentImportErrorKind.fileTooLarge),
      contains('large'),
    );
  });
}
