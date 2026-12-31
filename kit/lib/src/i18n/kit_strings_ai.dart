import '../import/document_import.dart' show DocumentImportErrorKind;
import 'kit_strings.dart';

/// AI 接入 / 对话 / 标注 / 批问 / 文档导入的通用文案（四语言）。
///
/// 与 `KitStringsExtra` 分文件：单个文案文件不超过文件大小门禁；
/// 条目与 kit-agent 的 AI 控制器、kit 的文档导入契约配套。
extension KitStringsAiExtra on KitStrings {
  /// AI 同意弹窗：标题。
  String get aiConsentTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '使用 AI 前請確認';
    if (identical(this, KitStrings.english)) return 'Confirm before using AI';
    if (identical(this, KitStrings.japanese)) return 'AI を使う前に確認';
    return '使用 AI 前请确认';
  }

  /// AI 同意弹窗：说明内容会发给 AI 服务。
  String get aiConsentMessage {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '你在對話裡輸入的內容和相關資料會傳送給 AI 服務，用於產生回覆和執行操作。拒絕後僅 AI 對話不可用，本地功能照常使用。';
    }
    if (identical(this, KitStrings.english)) {
      return 'What you enter in the conversation and related data are sent to the AI service to generate replies and run actions. If you decline, only AI chat is unavailable; local features keep working.';
    }
    if (identical(this, KitStrings.japanese)) {
      return '会話に入力した内容と関連データは、返信の生成と操作の実行のために AI サービスへ送信されます。拒否しても AI 会話以外の機能はそのまま使えます。';
    }
    return '你在对话里输入的内容和相关资料会发送给 AI 服务，用于生成回复和执行操作。拒绝后仅 AI 对话不可用，本地功能照常使用。';
  }

  /// AI 同意弹窗：同意按钮。
  String get aiConsentAgree {
    if (identical(this, KitStrings.traditionalChinese)) return '同意';
    if (identical(this, KitStrings.english)) return 'Agree';
    if (identical(this, KitStrings.japanese)) return '同意';
    return '同意';
  }

  /// AI 同意弹窗：拒绝按钮。
  String get aiConsentDeny {
    if (identical(this, KitStrings.traditionalChinese)) return '拒絕';
    if (identical(this, KitStrings.english)) return 'Decline';
    if (identical(this, KitStrings.japanese)) return '拒否';
    return '拒绝';
  }

  /// 对话：页面 / 分组标题。
  String get chatTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '對話';
    if (identical(this, KitStrings.english)) return 'Conversation';
    if (identical(this, KitStrings.japanese)) return '会話';
    return '对话';
  }

  /// 对话：输入框占位提示。
  String get chatInputHint {
    if (identical(this, KitStrings.traditionalChinese)) return '說點什麼…';
    if (identical(this, KitStrings.english)) return 'Type a message…';
    if (identical(this, KitStrings.japanese)) return 'メッセージを入力…';
    return '说点什么…';
  }

  /// 对话：空历史占位。
  String get chatEmpty {
    if (identical(this, KitStrings.traditionalChinese)) return '還沒有對話';
    if (identical(this, KitStrings.english)) return 'No messages yet';
    if (identical(this, KitStrings.japanese)) return 'まだ会話はありません';
    return '还没有对话';
  }

  /// 对话：新对话入口。
  String get chatNewConversation {
    if (identical(this, KitStrings.traditionalChinese)) return '新對話';
    if (identical(this, KitStrings.english)) return 'New conversation';
    if (identical(this, KitStrings.japanese)) return '新しい会話';
    return '新对话';
  }

  /// 对话：清空历史入口。
  String get chatClearHistory {
    if (identical(this, KitStrings.traditionalChinese)) return '清空對話';
    if (identical(this, KitStrings.english)) return 'Clear conversation';
    if (identical(this, KitStrings.japanese)) return '会話を消去';
    return '清空对话';
  }

  /// 对话：清空历史确认。
  String get chatClearHistoryConfirm {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '確定清空全部對話記錄嗎？';
    }
    if (identical(this, KitStrings.english)) {
      return 'Clear all conversation history?';
    }
    if (identical(this, KitStrings.japanese)) {
      return '会話履歴をすべて消去しますか？';
    }
    return '确定清空全部对话记录吗？';
  }

  /// 对话：正在生成 / 等待回复。
  String get chatThinking {
    if (identical(this, KitStrings.traditionalChinese)) return '正在思考…';
    if (identical(this, KitStrings.english)) return 'Thinking…';
    if (identical(this, KitStrings.japanese)) return '考えています…';
    return '正在思考…';
  }

  /// 对话：用户消息的角色名。
  String get chatRoleUser {
    if (identical(this, KitStrings.traditionalChinese)) return '你';
    if (identical(this, KitStrings.english)) return 'You';
    if (identical(this, KitStrings.japanese)) return 'あなた';
    return '你';
  }

  /// 对话：助手消息的角色名。
  String get chatRoleAssistant {
    if (identical(this, KitStrings.traditionalChinese)) return '助手';
    if (identical(this, KitStrings.english)) return 'Assistant';
    if (identical(this, KitStrings.japanese)) return 'アシスタント';
    return '助手';
  }

  /// 标注：分组 / 区段标题。
  String get annotationTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '標註';
    if (identical(this, KitStrings.english)) return 'Annotations';
    if (identical(this, KitStrings.japanese)) return '注釈';
    return '标注';
  }

  /// 标注：添加入口。
  String get annotationAdd {
    if (identical(this, KitStrings.traditionalChinese)) return '新增標註';
    if (identical(this, KitStrings.english)) return 'Add annotation';
    if (identical(this, KitStrings.japanese)) return '注釈を追加';
    return '添加标注';
  }

  /// 标注：编辑入口。
  String get annotationEdit {
    if (identical(this, KitStrings.traditionalChinese)) return '編輯標註';
    if (identical(this, KitStrings.english)) return 'Edit annotation';
    if (identical(this, KitStrings.japanese)) return '注釈を編集';
    return '编辑标注';
  }

  /// 标注：删除入口。
  String get annotationDelete {
    if (identical(this, KitStrings.traditionalChinese)) return '刪除標註';
    if (identical(this, KitStrings.english)) return 'Delete annotation';
    if (identical(this, KitStrings.japanese)) return '注釈を削除';
    return '删除标注';
  }

  /// 标注：删除确认。
  String get annotationDeleteConfirm {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '確定刪除這條標註嗎？';
    }
    if (identical(this, KitStrings.english)) return 'Delete this annotation?';
    if (identical(this, KitStrings.japanese)) {
      return 'この注釈を削除しますか？';
    }
    return '确定删除这条标注吗？';
  }

  /// 标注：问题输入占位（问题可选，空 = 纯高亮）。
  String get annotationPlaceholder {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '寫下你的問題（可選）';
    }
    if (identical(this, KitStrings.english)) {
      return 'Write a question (optional)';
    }
    if (identical(this, KitStrings.japanese)) {
      return '質問を入力（任意）';
    }
    return '写下你的问题（可选）';
  }

  /// 标注：空状态。
  String get annotationEmpty {
    if (identical(this, KitStrings.traditionalChinese)) return '還沒有標註';
    if (identical(this, KitStrings.english)) return 'No annotations yet';
    if (identical(this, KitStrings.japanese)) return 'まだ注釈はありません';
    return '还没有标注';
  }

  /// 标注：选中文字提示。
  String get annotationSelectedText {
    if (identical(this, KitStrings.traditionalChinese)) return '已選取文字';
    if (identical(this, KitStrings.english)) return 'Selected text';
    if (identical(this, KitStrings.japanese)) return '選択したテキスト';
    return '已选中文字';
  }

  /// 标注：失配（找不到原块或原文已变）状态。
  String get annotationOrphan {
    if (identical(this, KitStrings.traditionalChinese)) return '未定位標註';
    if (identical(this, KitStrings.english)) return 'Unanchored annotation';
    if (identical(this, KitStrings.japanese)) return '位置を特定できない注釈';
    return '未定位标注';
  }

  /// 批问：标题 / 入口。
  String get batchQuestionTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '批次提問';
    if (identical(this, KitStrings.english)) return 'Ask highlights';
    if (identical(this, KitStrings.japanese)) return 'まとめて質問';
    return '批量提问';
  }

  /// 批问：问题输入占位。
  String get batchQuestionPlaceholder {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '針對選取的標註提問';
    }
    if (identical(this, KitStrings.english)) {
      return 'Ask a question about selected highlights';
    }
    if (identical(this, KitStrings.japanese)) {
      return '選択した注釈について質問';
    }
    return '针对选中的标注提问';
  }

  /// 批问：提交按钮。
  String get batchQuestionSubmit {
    if (identical(this, KitStrings.traditionalChinese)) return '提交問題';
    if (identical(this, KitStrings.english)) return 'Submit question';
    if (identical(this, KitStrings.japanese)) return '質問を送信';
    return '提交问题';
  }

  /// 批问：未选标注时的提示。
  String get batchQuestionEmptySelection {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '請先選取至少一條標註';
    }
    if (identical(this, KitStrings.english)) {
      return 'Select at least one highlight first';
    }
    if (identical(this, KitStrings.japanese)) {
      return '先に注釈を 1 つ以上選択してください';
    }
    return '请先选择至少一条标注';
  }

  /// 批问：已选条数。
  String batchQuestionCount(int count) {
    if (identical(this, KitStrings.traditionalChinese)) return '已選 $count 條';
    if (identical(this, KitStrings.english)) {
      return '$count selected';
    }
    if (identical(this, KitStrings.japanese)) return '$count 件を選択中';
    return '已选 $count 条';
  }

  /// 批问：正在回答。
  String get batchQuestionAnswering {
    if (identical(this, KitStrings.traditionalChinese)) return '正在批次回答…';
    if (identical(this, KitStrings.english)) return 'Answering…';
    if (identical(this, KitStrings.japanese)) return '回答を生成しています…';
    return '正在批量回答…';
  }

  /// 批问：结果区标题。
  String get batchQuestionResultTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '批問結果';
    if (identical(this, KitStrings.english)) return 'Answers';
    if (identical(this, KitStrings.japanese)) return '回答結果';
    return '批问结果';
  }

  /// 批问：没有带问题的标注。
  String get batchQuestionNoQuestion {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '沒有帶問題的標註';
    }
    if (identical(this, KitStrings.english)) {
      return 'No highlights have a question';
    }
    if (identical(this, KitStrings.japanese)) {
      return '質問付きの注釈がありません';
    }
    return '没有带问题的标注';
  }

  /// 批问：失败提示。
  String get batchQuestionFailed {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '批問失敗，請重試';
    }
    if (identical(this, KitStrings.english)) {
      return 'Could not answer. Please try again.';
    }
    if (identical(this, KitStrings.japanese)) {
      return '質問に回答できませんでした。もう一度お試しください。';
    }
    return '批问失败，请重试';
  }

  /// 文档导入：标题 / 入口。
  String get documentImportTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '匯入文件';
    if (identical(this, KitStrings.english)) return 'Import document';
    if (identical(this, KitStrings.japanese)) return 'ドキュメントを読み込む';
    return '导入文档';
  }

  /// 文档导入：选择文件按钮。
  String get documentImportAction {
    if (identical(this, KitStrings.traditionalChinese)) return '選擇檔案';
    if (identical(this, KitStrings.english)) return 'Choose file';
    if (identical(this, KitStrings.japanese)) return 'ファイルを選択';
    return '选择文件';
  }

  /// 文档导入：空状态。
  String get documentImportEmpty {
    if (identical(this, KitStrings.traditionalChinese)) return '還沒有匯入文件';
    if (identical(this, KitStrings.english)) return 'No document imported';
    if (identical(this, KitStrings.japanese)) return 'まだドキュメントはありません';
    return '还没有导入文档';
  }

  /// 文档导入：成功提示（带文件名）。
  String documentImportSuccess(String name) {
    if (identical(this, KitStrings.traditionalChinese)) return '已匯入：$name';
    if (identical(this, KitStrings.english)) return 'Imported: $name';
    if (identical(this, KitStrings.japanese)) return '読み込みました：$name';
    return '已导入：$name';
  }

  /// 文档导入：内容超长被截断提示。
  String get documentImportTruncated {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '文件較長，已截斷後匯入';
    }
    if (identical(this, KitStrings.english)) {
      return 'Document was long and has been truncated';
    }
    if (identical(this, KitStrings.japanese)) {
      return 'ドキュメントが長いため切り詰めました';
    }
    return '文档较长，已截断后导入';
  }

  /// 文档导入：失败标题。
  String get documentImportErrorTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '匯入失敗';
    if (identical(this, KitStrings.english)) return 'Import failed';
    if (identical(this, KitStrings.japanese)) return '読み込みに失敗しました';
    return '导入失败';
  }

  /// 文档导入：按错误分类给用户文案（与 DocumentImportException.kind 配套）。
  String documentImportErrorMessage(DocumentImportErrorKind kind) {
    final hant = identical(this, KitStrings.traditionalChinese);
    final en = identical(this, KitStrings.english);
    final ja = identical(this, KitStrings.japanese);
    return switch (kind) {
      DocumentImportErrorKind.unsupportedType =>
        hant
            ? '暫不支援這種檔案類型'
            : en
            ? 'This file type is not supported yet.'
            : ja
            ? 'このファイル形式にはまだ対応していません。'
            : '暂不支持这种文件类型',
      DocumentImportErrorKind.fileTooLarge =>
        hant
            ? '檔案過大，請選擇較小的檔案'
            : en
            ? 'The file is too large. Choose a smaller one.'
            : ja
            ? 'ファイルが大きすぎます。小さいファイルを選んでください。'
            : '文件过大，请选择较小的文件',
      DocumentImportErrorKind.emptyFile =>
        hant
            ? '檔案是空的'
            : en
            ? 'The file is empty.'
            : ja
            ? 'ファイルが空です。'
            : '文件是空的',
      DocumentImportErrorKind.readFailed =>
        hant
            ? '無法讀取檔案，請重試'
            : en
            ? 'Could not read the file. Try again.'
            : ja
            ? 'ファイルを読み込めませんでした。再試行してください。'
            : '无法读取文件，请重试',
      DocumentImportErrorKind.parseFailed =>
        hant
            ? '檔案解析失敗'
            : en
            ? 'Could not parse the file.'
            : ja
            ? 'ファイルを解析できませんでした。'
            : '文件解析失败',
      DocumentImportErrorKind.cancelled =>
        hant
            ? '已取消匯入'
            : en
            ? 'Import cancelled'
            : ja
            ? '読み込みをキャンセルしました'
            : '已取消导入',
    };
  }

  /// 标注：复习/置顶列表标题。
  String get annotationReviewTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '標註列表';
    if (identical(this, KitStrings.english)) return 'Annotations';
    if (identical(this, KitStrings.japanese)) return '注釈一覧';
    return '标注列表';
  }

  /// 标注：问题前缀标签。
  String get annotationQuestionPrefix {
    if (identical(this, KitStrings.traditionalChinese)) return '問題';
    if (identical(this, KitStrings.english)) return 'Question';
    if (identical(this, KitStrings.japanese)) return '質問';
    return '问题';
  }

  /// 标注：回答前缀标签。
  String get annotationAnswerPrefix {
    if (identical(this, KitStrings.traditionalChinese)) return '回答';
    if (identical(this, KitStrings.english)) return 'Answer';
    if (identical(this, KitStrings.japanese)) return '回答';
    return '回答';
  }

  /// 标注：纯高亮（无问题）。
  String get annotationHighlightOnly {
    if (identical(this, KitStrings.traditionalChinese)) return '純標註（沒有問題）';
    if (identical(this, KitStrings.english)) return 'Highlight only';
    if (identical(this, KitStrings.japanese)) return 'ハイライトのみ';
    return '纯高亮（没有问题）';
  }

  /// 标注：还没有批问回答。
  String get annotationNoAnswerYet {
    if (identical(this, KitStrings.traditionalChinese)) return '還沒有回答';
    if (identical(this, KitStrings.english)) return 'No answer yet';
    if (identical(this, KitStrings.japanese)) return 'まだ回答はありません';
    return '还没有回答';
  }

  /// 标注：可跳回原文提示。
  String get annotationJumpHint {
    if (identical(this, KitStrings.traditionalChinese)) return '點擊跳回原文';
    if (identical(this, KitStrings.english)) return 'Tap to jump to source';
    if (identical(this, KitStrings.japanese)) return 'タップして原文へ';
    return '点击跳回原文';
  }

  /// 标注：失配无法定位提示。
  String get annotationOrphanHint {
    if (identical(this, KitStrings.traditionalChinese)) return '原文已變更，無法定位';
    if (identical(this, KitStrings.english)) return 'Source changed; cannot locate';
    if (identical(this, KitStrings.japanese)) return '原文が変わり位置を特定できません';
    return '原文已变化，无法定位';
  }

  /// 标注：选区菜单里的「标注提问」动作。
  String get annotationAskAction {
    if (identical(this, KitStrings.traditionalChinese)) return '標註提問';
    if (identical(this, KitStrings.english)) return 'Ask about selection';
    if (identical(this, KitStrings.japanese)) return '選択範囲について質問';
    return '标注提问';
  }

  /// 标注：选区菜单里的「高亮」动作。
  String get annotationHighlightAction {
    if (identical(this, KitStrings.traditionalChinese)) return '高亮';
    if (identical(this, KitStrings.english)) return 'Highlight';
    if (identical(this, KitStrings.japanese)) return 'ハイライト';
    return '高亮';
  }

  /// 选区菜单：复制动作（系统选字菜单的通用项）。
  String get selectionMenuCopyAction {
    if (identical(this, KitStrings.traditionalChinese)) return '複製';
    if (identical(this, KitStrings.english)) return 'Copy';
    if (identical(this, KitStrings.japanese)) return 'コピー';
    return '复制';
  }

  /// 标注：重新划选动作。
  String get annotationReselect {
    if (identical(this, KitStrings.traditionalChinese)) return '重新劃選';
    if (identical(this, KitStrings.english)) return 'Select again';
    if (identical(this, KitStrings.japanese)) return '選択し直す';
    return '重新划选';
  }
}
