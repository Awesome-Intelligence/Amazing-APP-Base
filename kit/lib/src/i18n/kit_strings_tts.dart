import 'kit_strings.dart';

/// 播客级 TTS 错误 / 脚本解析错误文案（四语言）。
///
/// 错误对象只带 `messageKey`（如 `tts.error.engineUnavailable` /
/// `podcast.error.unreadableOutput`），UI 用这里的 `ttsErrorFor` /
/// `podcastParseErrorFor` 取本地化文案——原始报错不直达用户。
extension KitStringsTts on KitStrings {
  bool get _hant => identical(this, KitStrings.traditionalChinese);
  bool get _en => identical(this, KitStrings.english);
  bool get _ja => identical(this, KitStrings.japanese);

  String get ttsErrorEngineUnavailable {
    if (_hant) return '目前裝置沒有可用的朗讀引擎，請在系統設定安裝語音後再試';
    if (_en) {
      return 'No speech engine is available. Install a voice in system '
          'settings and try again';
    }
    if (_ja) {
      return '読み上げエンジンが利用できません。システム設定で音声を追加してから再試行してください';
    }
    return '当前设备没有可用的朗读引擎，请先在系统设置里安装语音后再试';
  }

  String get ttsErrorVoiceUnavailable {
    if (_hant) return '這個音色不可用，已改用預設中文音色';
    if (_en) return 'That voice is unavailable; using the default voice instead';
    if (_ja) return 'この音声は利用できないため、既定の音声に切り替えます';
    return '这个音色不可用，已改用默认中文音色';
  }

  String get ttsErrorAudioSession {
    if (_hant) return '音訊播放通道暫不可用，請稍後再試';
    if (_en) return 'Audio playback is temporarily unavailable. Try again shortly';
    if (_ja) return '音声の再生チャンネルが一時的に利用できません。しばらくしてから再試行してください';
    return '音频播放通道暂时不可用，请稍后再试';
  }

  String get ttsErrorInterrupted {
    if (_hant) return '朗讀被系統音訊打斷，可隨時恢復播放';
    if (_en) return 'Playback was interrupted by system audio and can be resumed';
    if (_ja) return 'システム音声により読み上げが中断されました。いつでも再開できます';
    return '朗读被系统音频打断，可以随时恢复播放';
  }

  String get ttsErrorTextEmpty {
    if (_hant) return '這篇內容沒有可朗讀的文字';
    if (_en) return 'There is no readable text in this content';
    if (_ja) return 'この内容には読み上げられるテキストがありません';
    return '这篇内容没有可朗读的文字';
  }

  String get ttsErrorSentenceTooLong {
    if (_hant) return '這句太長了，系統朗讀無法處理，已避開這一句';
    if (_en) return 'This sentence is too long for system read-aloud and was skipped';
    if (_ja) return 'この文は長すぎて読み上げできないため、スキップしました';
    return '这句太长，系统朗读无法处理，已跳过这一句';
  }

  String get ttsErrorRateClamped {
    if (_hant) return '倍速超出引擎範圍，已調整到最接近的檔位';
    if (_en) return 'Playback speed is out of range and was adjusted to the closest level';
    if (_ja) return '再生速度が範囲外のため、一番近い段階に調整しました';
    return '倍速超出引擎范围，已调整到最接近的档位';
  }

  String get ttsErrorCancelled {
    if (_hant) return '朗讀已取消';
    if (_en) return 'Playback cancelled';
    if (_ja) return '読み上げをキャンセルしました';
    return '朗读已取消';
  }

  String get ttsErrorUnknown {
    if (_hant) return '朗讀暫時出錯，請再試一次';
    if (_en) return 'Something went wrong with read-aloud. Please try again';
    if (_ja) return '読み上げで一時的なエラーが発生しました。もう一度お試しください';
    return '朗读暂时出错，请再试一次';
  }

  /// TTS 错误文案键 → 本地化文案；未知键回落 [ttsErrorUnknown]。
  String ttsErrorFor(String messageKey) {
    switch (messageKey) {
      case 'tts.error.engineUnavailable':
        return ttsErrorEngineUnavailable;
      case 'tts.error.voiceUnavailable':
        return ttsErrorVoiceUnavailable;
      case 'tts.error.audioSession':
        return ttsErrorAudioSession;
      case 'tts.error.interrupted':
        return ttsErrorInterrupted;
      case 'tts.error.textEmpty':
        return ttsErrorTextEmpty;
      case 'tts.error.sentenceTooLong':
        return ttsErrorSentenceTooLong;
      case 'tts.error.rateClamped':
        return ttsErrorRateClamped;
      case 'tts.error.cancelled':
        return ttsErrorCancelled;
      default:
        return ttsErrorUnknown;
    }
  }

  // ── 播客脚本解析拒绝文案（只给按键文案，不暴露原始报错） ──────────

  String get podcastErrorUnreadableOutput {
    if (_hant) return '沒有聽懂這版腳本，請再生成一次';
    if (_en) return 'We could not read that script. Please generate it again';
    if (_ja) return 'このスクリプトを読み取れませんでした。もう一度生成してください';
    return '这版脚本没读懂，请重新生成一次';
  }

  String get podcastErrorInvalidRoot {
    if (_hant) return '腳本格式不完整，請重新生成';
    if (_en) return 'The script format is incomplete. Please generate it again';
    if (_ja) return 'スクリプトの形式が不完全です。もう一度生成してください';
    return '脚本格式不完整，请重新生成';
  }

  String get podcastErrorMissingSentences {
    if (_hant) return '腳本裡沒有逐句內容，請重新生成';
    if (_en) return 'The script has no sentences. Please generate it again';
    if (_ja) return 'スクリプトに文がありません。もう一度生成してください';
    return '脚本里没有逐句内容，请重新生成';
  }

  String get podcastErrorEmptyScript {
    if (_hant) return '腳本內容是空的，請換個主題或重新生成';
    if (_en) return 'The script is empty. Try another topic or generate again';
    if (_ja) return 'スクリプトが空です。テーマを変えるか再生成してください';
    return '脚本内容是空的，换个主题或重新生成试试';
  }

  /// 脚本解析拒绝文案键 → 本地化文案；未知键回落 [podcastErrorUnreadableOutput]。
  String podcastParseErrorFor(String messageKey) {
    switch (messageKey) {
      case 'podcast.error.invalidRoot':
        return podcastErrorInvalidRoot;
      case 'podcast.error.missingSentences':
        return podcastErrorMissingSentences;
      case 'podcast.error.emptyScript':
        return podcastErrorEmptyScript;
      default:
        return podcastErrorUnreadableOutput;
    }
  }
}
