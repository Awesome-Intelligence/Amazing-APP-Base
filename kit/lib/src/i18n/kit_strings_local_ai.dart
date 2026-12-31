import 'package:kit_agent/kit_agent.dart'
    show
        LocalModelDeviceUnsupported,
        LocalModelDownloading,
        LocalModelError,
        LocalModelNotDownloaded,
        LocalModelReady,
        LocalModelState,
        LocalModelThermalThrottled;

import 'kit_strings.dart';

/// 本地 AI（端侧模型）通用文案（四语言）。
///
/// 与 `KitStringsAiExtra` 同形：独立 extension 文件（kit_strings.dart 已超
/// file-size 基线上限，只减不增）；四语言在同一处并排，测试逐条断言四种语言
/// 都非空且英文不落中文（同 `kit_strings_ai_test.dart` 的口径）。
extension KitStringsLocalAi on KitStrings {
  bool get _hant => identical(this, KitStrings.traditionalChinese);
  bool get _en => identical(this, KitStrings.english);
  bool get _ja => identical(this, KitStrings.japanese);

  /// 设置页 / 卡片标题。
  String get localAiTitle {
    if (_hant) return '本機 AI';
    if (_en) return 'On-device AI';
    if (_ja) return 'オンデバイス AI';
    return '本地 AI';
  }

  /// 本地 AI 开关说明：强调不上传。
  String get localAiToggleSubtitle {
    if (_hant) return '模型和對話都在本機處理，不上傳';
    if (_en)
      return 'Model and chats are processed on this device and never uploaded';
    if (_ja) return 'モデルと会話はこのデバイス内で処理され、アップロードされません';
    return '模型和对话都在本机处理，不上传';
  }

  /// 本地推理隐私提示（下载提示 / 对话页复用）。
  String get localAiOnDeviceNotice {
    if (_hant) return '本機推理不會上傳輸入和輸出';
    if (_en) return 'On-device inference never uploads your input or output';
    if (_ja) return 'オンデバイス推論は入力と出力をアップロードしません';
    return '本地推理不上传输入和输出';
  }

  String get localAiStateNotDownloaded {
    if (_hant) return '未下載';
    if (_en) return 'Not downloaded';
    if (_ja) return '未ダウンロード';
    return '未下载';
  }

  String get localAiStateDownloading {
    if (_hant) return '下載中';
    if (_en) return 'Downloading';
    if (_ja) return 'ダウンロード中';
    return '下载中';
  }

  String get localAiStateReady {
    if (_hant) return '就緒';
    if (_en) return 'Ready';
    if (_ja) return '準備完了';
    return '就绪';
  }

  String get localAiStateUnsupported {
    if (_hant) return '裝置不支援';
    if (_en) return 'Not supported';
    if (_ja) return 'このデバイスでは利用できません';
    return '设备不支持';
  }

  String get localAiStateThermal {
    if (_hant) return '裝置發熱';
    if (_en) return 'Device is warm';
    if (_ja) return 'デバイスが高温';
    return '设备发热';
  }

  String get localAiStateError {
    if (_hant) return '本機模型異常';
    if (_en) return 'Local model error';
    if (_ja) return 'ローカルモデルのエラー';
    return '本地模型异常';
  }

  String get localAiStateNotDownloadedDetail {
    if (_hant) return '下載模型後即可離線使用';
    if (_en) return 'Download the model to use it offline';
    if (_ja) return 'モデルをダウンロードするとオフラインで使えます';
    return '下载模型后即可离线使用';
  }

  String get localAiStateDownloadingDetail {
    if (_hant) return '模型正在下載，完成後可離線使用';
    if (_en)
      return 'The model is downloading; offline use starts when it finishes';
    if (_ja) return 'モデルをダウンロード中です。完了するとオフラインで使えます';
    return '模型正在下载，完成后可离线使用';
  }

  String get localAiStateReadyDetail {
    if (_hant) return '模型已就緒，可離線使用';
    if (_en) return 'The model is ready for offline use';
    if (_ja) return 'モデルの準備ができました。オフラインで使えます';
    return '模型已就绪，可离线使用';
  }

  String get localAiStateThermalDetail {
    if (_hant) return '裝置溫度偏高，已暫停本機推理，降溫後自動恢復';
    if (_en) {
      return 'The device is warm. On-device inference is paused and resumes after it cools down';
    }
    if (_ja) return 'デバイスが高温のためローカル推論を一時停止しました。冷えると自動で再開します';
    return '设备温度偏高，已暂停本地推理，降温后自动恢复';
  }

  String localAiStateErrorDetail(String message) {
    if (_hant) return '錯誤：$message';
    if (_en) return 'Error: $message';
    if (_ja) return 'エラー：$message';
    return '错误：$message';
  }

  /// 状态行标题（五态 + error）。
  String localAiStateTitle(LocalModelState state) => switch (state) {
    LocalModelNotDownloaded() => localAiStateNotDownloaded,
    LocalModelDownloading() => localAiStateDownloading,
    LocalModelReady() => localAiStateReady,
    LocalModelDeviceUnsupported() => localAiStateUnsupported,
    LocalModelThermalThrottled() => localAiStateThermal,
    LocalModelError() => localAiStateError,
  };

  /// 状态行原因说明。
  String localAiStateDetail(LocalModelState state) => switch (state) {
    LocalModelNotDownloaded() => localAiStateNotDownloadedDetail,
    LocalModelDownloading() => localAiStateDownloadingDetail,
    LocalModelReady() => localAiStateReadyDetail,
    LocalModelDeviceUnsupported(:final reason) => localAiUnsupportedReason(
      reason,
    ),
    LocalModelThermalThrottled() => localAiStateThermalDetail,
    LocalModelError(:final message) => localAiStateErrorDetail(message),
  };

  /// 设备不支持原因码 → 用户可读说明（未知码原样显示，便于诊断）。
  String localAiUnsupportedReason(String reason) {
    switch (reason) {
      case 'noBridge':
        if (_hant) return '尚未接入本機原生能力';
        if (_en) return 'Native on-device support is not connected yet';
        if (_ja) return 'ネイティブのオンデバイス機能がまだ接続されていません';
        return '尚未接入本机原生能力';
      case 'lowMemory':
        if (_hant) return '裝置記憶體不足';
        if (_en) return 'Not enough memory on this device';
        if (_ja) return 'このデバイスのメモリが不足しています';
        return '设备内存不足';
      case 'osVersion':
        if (_hant) return '系統版本過低';
        if (_en) return 'OS version is too old';
        if (_ja) return 'OS バージョンが古すぎます';
        return '系统版本过低';
      default:
        if (_hant) return '原因：$reason';
        if (_en) return 'Reason: $reason';
        if (_ja) return '理由：$reason';
        return '原因：$reason';
    }
  }

  String get localAiDownloadPromptTitle {
    if (_hant) return '下載本機模型';
    if (_en) return 'Download on-device model';
    if (_ja) return 'オンデバイスモデルをダウンロード';
    return '下载本地模型';
  }

  String localAiDownloadPromptMessage(String modelName, String size) {
    if (_hant) return '$modelName（$size）需要下載到本機後才能離線使用。';
    if (_en) {
      return '$modelName ($size) needs to be downloaded to this device for offline use.';
    }
    if (_ja) return '$modelName（$size）はオフラインで使うためにこのデバイスへダウンロードが必要です。';
    return '$modelName（$size）需要下载到本机后才能离线使用。';
  }

  String get localAiDownloadWifiHint {
    if (_hant) return '建議連接 Wi‑Fi 下載，避免消耗行動網路流量';
    if (_en) return 'Connect to Wi‑Fi to avoid using cellular data';
    if (_ja) return 'モバイルデータの消費を避けるため、Wi‑Fi でのダウンロードをおすすめします';
    return '建议连接 Wi‑Fi 下载，避免消耗蜂窝流量';
  }

  String get localAiDownloadAction {
    if (_hant) return '下載';
    if (_en) return 'Download';
    if (_ja) return 'ダウンロード';
    return '下载';
  }

  String get localAiDownloadLater {
    if (_hant) return '稍後';
    if (_en) return 'Later';
    if (_ja) return '後で';
    return '稍后';
  }

  String localAiDownloadProgressTitle(String modelName) {
    if (_hant) return '正在下載 $modelName';
    if (_en) return 'Downloading $modelName';
    if (_ja) return '$modelName をダウンロード中';
    return '正在下载 $modelName';
  }

  String get localAiCancelDownload {
    if (_hant) return '取消下載';
    if (_en) return 'Cancel download';
    if (_ja) return 'ダウンロードをキャンセル';
    return '取消下载';
  }
}
