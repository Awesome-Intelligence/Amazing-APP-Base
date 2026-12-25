import 'package:kit_agent/kit_agent.dart' show AiAvailabilityReason;

import 'kit_strings.dart';

/// 新增文案放在扩展里，不往 `kit_strings.dart` 塞行。
///
/// 四语言文案表是 `file-size` 门禁的基线文件（只减不增），
/// 后续加词条走这里：一行判断 + 一个 getter，不碰基线。
extension KitStringsExtra on KitStrings {
  /// 「撤销」—— 全局提示的动作按钮。
  String get undo {
    if (identical(this, KitStrings.chinese)) return '撤销';
    if (identical(this, KitStrings.traditionalChinese)) return '復原';
    if (identical(this, KitStrings.english)) return 'Undo';
    if (identical(this, KitStrings.japanese)) return '元に戻す';
    return '撤销';
  }

  /// 今日摘要：今天没有安排。
  String get briefNothing {
    if (identical(this, KitStrings.traditionalChinese)) return '今天沒有安排';
    if (identical(this, KitStrings.english)) return 'Nothing scheduled today';
    if (identical(this, KitStrings.japanese)) return '今日の予定はありません';
    return '今天没有安排';
  }

  /// 今日摘要：今天还剩几件。
  String briefPending(int count) {
    if (identical(this, KitStrings.traditionalChinese)) return '今天還剩 $count 件';
    if (identical(this, KitStrings.english)) return '$count left today';
    if (identical(this, KitStrings.japanese)) return '今日は残り $count 件';
    return '今天还剩 $count 件';
  }

  /// 今日摘要：今天完成几件。
  String briefDone(int count) {
    if (identical(this, KitStrings.traditionalChinese)) return '今天完成 $count 件';
    if (identical(this, KitStrings.english)) return '$count done today';
    if (identical(this, KitStrings.japanese)) return '今日は $count 件完了';
    return '今天完成 $count 件';
  }

  /// 今日摘要：没定时间的条目。
  String get briefAnytime {
    if (identical(this, KitStrings.traditionalChinese)) return '隨時';
    if (identical(this, KitStrings.english)) return 'Anytime';
    if (identical(this, KitStrings.japanese)) return 'いつでも';
    return '随时';
  }

  /// 今日摘要：段落之间的分隔符。
  String get briefSeparator => ' · ';

  /// 今日摘要：同一条目列表里的分隔符（中文顿号 / 英文逗号）。
  String get briefListSeparator {
    if (identical(this, KitStrings.english)) return ', ';
    return '、';
  }

  /// 设置页的 AI 分组标题（四种语言都写 AI，仍走 strings 免得以后某语言要改）。
  String get aiSettingsSection => 'AI';

  /// 设置页：AI 功能开关标题。
  String get aiAssistantTitle {
    if (identical(this, KitStrings.traditionalChinese)) return 'AI 助理';
    if (identical(this, KitStrings.english)) return 'AI assistant';
    if (identical(this, KitStrings.japanese)) return 'AI アシスタント';
    return 'AI 助手';
  }

  /// 设置页：AI 功能开关说明。
  String get aiAssistantSubtitle {
    if (identical(this, KitStrings.traditionalChinese)) return '關閉後所有 AI 入口仍然顯示，但不可用';
    if (identical(this, KitStrings.english)) return 'When off, AI entries stay visible but unavailable';
    if (identical(this, KitStrings.japanese)) return 'オフにしても AI の入口は表示されますが利用できません';
    return '关闭后 AI 入口仍会显示，但不可用';
  }

  /// AI 不可用时给用户的明确原因（入口始终展示，点击时给出）。
  String aiUnavailableMessage(AiAvailabilityReason reason) {
    final hant = identical(this, KitStrings.traditionalChinese);
    final en = identical(this, KitStrings.english);
    final ja = identical(this, KitStrings.japanese);
    return switch (reason) {
      AiAvailabilityReason.regionUnavailable => hant
          ? '目前地區暫不支援 AI 功能'
          : en
              ? 'AI is not available in your region.'
              : ja
                  ? '現在の地域では AI を利用できません。'
                  : '当前地区暂不支持 AI 功能',
      AiAvailabilityReason.remotelyDisabled => hant
          ? 'AI 服務暫時停用，請稍後再試'
          : en
              ? 'AI service is temporarily disabled. Please try again later.'
              : ja
                  ? 'AI サービスは一時的に停止しています。しばらくしてからお試しください。'
                  : 'AI 服务暂时停用，请稍后再试',
      AiAvailabilityReason.userDisabled => hant
          ? '你已關閉 AI 功能，可在設定中重新開啟'
          : en
              ? 'AI is turned off. You can turn it back on in Settings.'
              : ja
                  ? 'AI 機能はオフになっています。設定からオンに戻せます。'
                  : '你已关闭 AI 功能，可在设置中重新开启',
      AiAvailabilityReason.deviceUnsupported => hant
          ? '目前裝置不支援 AI 功能'
          : en
              ? 'This device does not support AI.'
              : ja
                  ? 'このデバイスは AI に対応していません。'
                  : '当前设备不支持 AI 功能',
      AiAvailabilityReason.modelNotReady => hant
          ? 'AI 模型尚未就緒，請稍後再試'
          : en
              ? 'The AI model is not ready yet. Please try again later.'
              : ja
                  ? 'AI モデルの準備ができていません。しばらくしてからお試しください。'
                  : 'AI 模型尚未就绪，请稍后再试',
      AiAvailabilityReason.notConfigured => hant
          ? 'AI 尚未設定，請先填寫 API Key'
          : en
              ? 'AI is not configured yet. Please add an API key first.'
              : ja
                  ? 'AI がまだ設定されていません。先に API キーを入力してください。'
                  : 'AI 尚未配置，请先填写 API Key',
      AiAvailabilityReason.consentRequired => hant
          ? '需要同意後才能使用 AI 功能'
          : en
              ? 'Please agree to use AI features first.'
              : ja
                  ? 'AI 機能を使うには同意が必要です。'
                  : '需要同意后才能使用 AI 功能',
      AiAvailabilityReason.available => '',
    };
  }

  /// 今日摘要：「现在」段落的标签（自带冒号）。
  String get briefNowLabel {
    if (identical(this, KitStrings.traditionalChinese)) return '進行中：';
    if (identical(this, KitStrings.english)) return 'Now: ';
    if (identical(this, KitStrings.japanese)) return '進行中：';
    return '现在：';
  }

  /// 今日摘要：「接下来」段落的标签（自带尾随空格）。
  String get briefNextLabel {
    if (identical(this, KitStrings.traditionalChinese)) return '接下來 ';
    if (identical(this, KitStrings.english)) return 'Next ';
    if (identical(this, KitStrings.japanese)) return '次の予定 ';
    return '接下来 ';
  }

  /// 评分弹窗：标题。
  String get ratingPromptTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '喜歡這個應用嗎？';
    if (identical(this, KitStrings.english)) return 'Enjoying the app?';
    if (identical(this, KitStrings.japanese)) return 'このアプリは気に入りましたか？';
    return '喜欢这个应用吗？';
  }

  /// 评分弹窗：正文。
  String get ratingPromptMessage {
    if (identical(this, KitStrings.traditionalChinese)) return '如果覺得有幫助，去商店給個好評吧。';
    if (identical(this, KitStrings.english)) {
      return 'If it has been useful, please rate it in the store.';
    }
    if (identical(this, KitStrings.japanese)) {
      return '役に立ったら、ストアで評価をお願いします。';
    }
    return '如果觉得有用，去商店给个好评吧。';
  }

  /// 评分弹窗：去评分。
  String get ratingPromptConfirm {
    if (identical(this, KitStrings.traditionalChinese)) return '去評分';
    if (identical(this, KitStrings.english)) return 'Rate now';
    if (identical(this, KitStrings.japanese)) return '評価する';
    return '去评分';
  }

  /// 评分弹窗：暂不。
  String get ratingPromptDismiss {
    if (identical(this, KitStrings.traditionalChinese)) return '暫不';
    if (identical(this, KitStrings.english)) return 'Not now';
    if (identical(this, KitStrings.japanese)) return '今はしない';
    return '暂不';
  }

  /// 应用内更新提示条的文案。
  String updateBannerMessage(String latestVersion) {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '新版本 $latestVersion 可用';
    }
    if (identical(this, KitStrings.english)) {
      return 'Version $latestVersion is available';
    }
    if (identical(this, KitStrings.japanese)) {
      return '新しいバージョン $latestVersion が利用可能です';
    }
    return '新版本 $latestVersion 可用';
  }

  /// 断网提示条：本地优先，只提示不阻塞。
  String get offlineBannerMessage {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '目前離線，本地功能不受影響';
    }
    if (identical(this, KitStrings.english)) {
      return 'You are offline. Local features still work.';
    }
    if (identical(this, KitStrings.japanese)) {
      return 'オフラインです。ローカル機能はそのまま使えます。';
    }
    return '当前离线，本地功能不受影响';
  }

  /// 设置页：分享入口标题。
  String get shareAppTitle {
    if (identical(this, KitStrings.traditionalChinese)) return '分享給朋友';
    if (identical(this, KitStrings.english)) return 'Share with friends';
    if (identical(this, KitStrings.japanese)) return '友だちに共有';
    return '分享给朋友';
  }

  /// 设置页：分享入口说明。
  String get shareAppSubtitle {
    if (identical(this, KitStrings.traditionalChinese)) return '把應用推薦給朋友';
    if (identical(this, KitStrings.english)) return 'Recommend the app to a friend';
    if (identical(this, KitStrings.japanese)) return 'アプリを友だちにすすめましょう';
    return '把应用推荐给朋友';
  }

  /// 分享出去的那段文本（app 名与链接由 app 注入，底座不写死业务词汇）。
  String shareAppMessage(String appName, String link) {
    if (identical(this, KitStrings.traditionalChinese)) {
      return '我在用「$appName」：$link';
    }
    if (identical(this, KitStrings.english)) return 'I am using $appName: $link';
    if (identical(this, KitStrings.japanese)) {
      return '「$appName」を使っています：$link';
    }
    return '我在用「$appName」：$link';
  }
}
