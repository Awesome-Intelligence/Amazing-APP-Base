import 'package:kit_agent/kit_agent.dart'
    show AiConnectionTestStatus, AiProviderStatus, ProviderPreset;

import 'kit_strings.dart';

/// 模型供应商设置文案（四语言）。
///
/// 与 `kit_strings_local_ai.dart` 同形：独立 extension（`kit_strings.dart` 已在
/// file-size 基线内不能加行），四语言并排，测试逐条断言。
extension KitStringsAiProviders on KitStrings {
  bool get _hant => identical(this, KitStrings.traditionalChinese);
  bool get _en => identical(this, KitStrings.english);
  bool get _ja => identical(this, KitStrings.japanese);

  /// 设置页分组标题：模型供应商。
  String get aiProvidersSection {
    if (_hant) return '模型供應商';
    if (_en) return 'Model providers';
    if (_ja) return 'モデルプロバイダー';
    return '模型供应商';
  }

  /// 供应商选择行标题。
  String get aiProviderRowTitle {
    if (_hant) return '供應商';
    if (_en) return 'Provider';
    if (_ja) return 'プロバイダー';
    return '供应商';
  }

  /// 模型目录选择行标题。
  String get aiModelRowTitle {
    if (_hant) return '模型';
    if (_en) return 'Model';
    if (_ja) return 'モデル';
    return '模型';
  }

  /// 模型选择弹窗里「手填自定义模型 ID」入口（`allowCustomModel` 打开时）。
  String get selectCustomModel {
    if (_hant) return '自訂模型…';
    if (_en) return 'Custom model…';
    if (_ja) return 'カスタムモデル…';
    return '自定义模型…';
  }

  /// 可用状态行标题。
  String get aiProviderStatusRowTitle {
    if (_hant) return '可用狀態';
    if (_en) return 'Availability';
    if (_ja) return '利用可能状態';
    return '可用状态';
  }

  /// 自定义端点条目的显示名（预设目录里是中文占位，UI 按语言取）。
  String get aiCustomEndpointLabel {
    if (_hant) return '自訂端點';
    if (_en) return 'Custom endpoint';
    if (_ja) return 'カスタムエンドポイント';
    return '自定义端点';
  }

  /// 自定义端点副标题。
  String get aiCustomEndpointSubtitle {
    if (_hant) return 'OpenAI 相容 · Base URL 與模型 ID 手動填寫';
    if (_en) return 'OpenAI-compatible · enter base URL and model ID';
    if (_ja) return 'OpenAI 互換 · Base URL とモデル ID を手動入力';
    return 'OpenAI 兼容 · 手动填写 Base URL 与模型 ID';
  }

  /// 供应商显示名：自定义端点走本地化文案，品牌名保留原文。
  String aiProviderLabel(ProviderPreset preset) =>
      preset.isCustomEndpoint ? aiCustomEndpointLabel : preset.label;

  /// 供应商列表副标题：预设显示官方端点，自定义显示说明。
  String aiProviderSubtitle(ProviderPreset preset) =>
      preset.isCustomEndpoint ? aiCustomEndpointSubtitle : preset.baseUrl;

  String get aiCustomBaseUrlLabel => 'Base URL';

  String get aiCustomBaseUrlHint {
    if (_hant) return 'https://example.com/v1';
    if (_en) return 'https://example.com/v1';
    if (_ja) return 'https://example.com/v1';
    return 'https://example.com/v1';
  }

  String get aiCustomBaseUrlHelper {
    if (_hant) return '任意 OpenAI 相容端點（含 /v1 路徑）';
    if (_en) return 'Any OpenAI-compatible endpoint (including /v1)';
    if (_ja) return '任意の OpenAI 互換エンドポイント（/v1 を含む）';
    return '任意 OpenAI 兼容端点（含 /v1 路径）';
  }

  String get aiCustomModelIdLabel {
    if (_hant) return '模型 ID';
    if (_en) return 'Model ID';
    if (_ja) return 'モデル ID';
    return '模型 ID';
  }

  String get aiCustomModelIdHint {
    if (_hant) return '例如 deepseek-flash';
    if (_en) return 'e.g. deepseek-flash';
    if (_ja) return '例：deepseek-flash';
    return '例如 deepseek-flash';
  }

  String get aiApiKeyLabel => 'API Key';

  String get aiApiKeyHint {
    if (_hant) return '貼上 API Key';
    if (_en) return 'Paste API key';
    if (_ja) return 'API キーを貼り付け';
    return '粘贴 API Key';
  }

  String get aiApiKeyNotSet {
    if (_hant) return '尚未設定 API Key';
    if (_en) return 'No API key saved';
    if (_ja) return 'API キー未設定';
    return '未配置 API Key';
  }

  String aiApiKeySaved(String masked) {
    if (_hant) return '已儲存：$masked';
    if (_en) return 'Saved: $masked';
    if (_ja) return '保存済み：$masked';
    return '已保存：$masked';
  }

  String aiApiKeyConsoleHint(String host) {
    if (_hant) return '在 $host 取得 API Key';
    if (_en) return 'Get an API key at $host';
    if (_ja) return 'API キーは $host で取得';
    return '在 $host 获取 API Key';
  }

  String get aiApiKeySecurityNote {
    if (_hant) return 'API Key 只儲存在本機安全儲存區，不隨備份匯出';
    if (_en)
      return 'API keys are stored only in on-device secure storage and excluded from backups';
    if (_ja) return 'API キーは端末の安全なストレージにのみ保存され、バックアップには含まれません';
    return 'API Key 仅保存在本机安全存储，不随备份导出';
  }

  String get aiApiKeyShow {
    if (_hant) return '顯示';
    if (_en) return 'Show';
    if (_ja) return '表示';
    return '显示';
  }

  String get aiApiKeyHide {
    if (_hant) return '隱藏';
    if (_en) return 'Hide';
    if (_ja) return '隠す';
    return '隐藏';
  }

  String get aiConnectionTestButton {
    if (_hant) return '測試連線';
    if (_en) return 'Test connection';
    if (_ja) return '接続をテスト';
    return '测试连接';
  }

  String get aiConnectionTesting {
    if (_hant) return '正在測試連線…';
    if (_en) return 'Testing connection…';
    if (_ja) return '接続をテスト中…';
    return '正在测试连接…';
  }

  String get aiConnectionTestIdle {
    if (_hant) return '尚未測試';
    if (_en) return 'Not tested yet';
    if (_ja) return '未テスト';
    return '尚未测试';
  }

  String get aiConnectionTestIdleDetail {
    if (_hant) return '補全設定後測試連線';
    if (_en) return 'Finish setup, then test the connection';
    if (_ja) return '設定を完了してから接続をテストしてください';
    return '补全配置后测试连接';
  }

  String aiConnectionSuccessDetail(int? latencyMs) {
    final latency = latencyMs == null ? '' : ' $latencyMs ms';
    if (_hant) return '連線正常$latency';
    if (_en) return 'Connected$latency';
    if (_ja) return '接続正常$latency';
    return '连接正常$latency';
  }

  String aiProviderStatusText(AiProviderStatus status) => switch (status) {
    AiProviderStatus.notConfigured => aiProviderStatusNotConfigured,
    AiProviderStatus.configured => aiProviderStatusConfigured,
    AiProviderStatus.verified => aiProviderStatusVerified,
    AiProviderStatus.failed => aiProviderStatusFailed,
  };

  String get aiProviderStatusNotConfigured {
    if (_hant) return '未設定';
    if (_en) return 'Not configured';
    if (_ja) return '未設定';
    return '未配置';
  }

  String get aiProviderStatusConfigured {
    if (_hant) return '已設定';
    if (_en) return 'Configured';
    if (_ja) return '設定済み';
    return '已配置';
  }

  String get aiProviderStatusVerified {
    if (_hant) return '連線正常';
    if (_en) return 'Connected';
    if (_ja) return '接続正常';
    return '连接正常';
  }

  String get aiProviderStatusFailed {
    if (_hant) return '連線失敗';
    if (_en) return 'Connection failed';
    if (_ja) return '接続失敗';
    return '连接失败';
  }

  String aiConnectionStatusTitle(AiConnectionTestStatus status) =>
      switch (status) {
        AiConnectionTestStatus.success => aiProviderStatusVerified,
        AiConnectionTestStatus.unauthorized => aiConnectionUnauthorizedTitle,
        AiConnectionTestStatus.forbidden => aiConnectionForbiddenTitle,
        AiConnectionTestStatus.notFound => aiConnectionNotFoundTitle,
        AiConnectionTestStatus.rateLimited => aiConnectionRateLimitedTitle,
        AiConnectionTestStatus.serverError => aiConnectionServerErrorTitle,
        AiConnectionTestStatus.requestError => aiConnectionRequestErrorTitle,
        AiConnectionTestStatus.networkError => aiConnectionNetworkErrorTitle,
        AiConnectionTestStatus.timeout => aiConnectionTimeoutTitle,
        AiConnectionTestStatus.invalidConfiguration =>
          aiConnectionInvalidConfigTitle,
        AiConnectionTestStatus.unsupported => aiConnectionUnsupportedTitle,
      };

  String aiConnectionStatusDetail(AiConnectionTestStatus status) =>
      switch (status) {
        AiConnectionTestStatus.success => aiConnectionTestIdleDetail,
        AiConnectionTestStatus.unauthorized => aiConnectionUnauthorizedDetail,
        AiConnectionTestStatus.forbidden => aiConnectionForbiddenDetail,
        AiConnectionTestStatus.notFound => aiConnectionNotFoundDetail,
        AiConnectionTestStatus.rateLimited => aiConnectionRateLimitedDetail,
        AiConnectionTestStatus.serverError => aiConnectionServerErrorDetail,
        AiConnectionTestStatus.requestError => aiConnectionRequestErrorDetail,
        AiConnectionTestStatus.networkError => aiConnectionNetworkErrorDetail,
        AiConnectionTestStatus.timeout => aiConnectionTimeoutDetail,
        AiConnectionTestStatus.invalidConfiguration =>
          aiConnectionInvalidConfigDetail,
        AiConnectionTestStatus.unsupported => aiConnectionUnsupportedDetail,
      };

  String get aiConnectionUnauthorizedTitle {
    if (_hant) return '驗證失敗';
    if (_en) return 'Authentication failed';
    if (_ja) return '認証に失敗しました';
    return '鉴权失败';
  }

  String get aiConnectionUnauthorizedDetail {
    if (_hant) return 'API Key 無效或已過期';
    if (_en) return 'The API key is invalid or expired';
    if (_ja) return 'API キーが無効か期限切れです';
    return 'API Key 无效或已过期';
  }

  String get aiConnectionForbiddenTitle {
    if (_hant) return '沒有存取權限';
    if (_en) return 'Access denied';
    if (_ja) return 'アクセス権がありません';
    return '无权限访问';
  }

  String get aiConnectionForbiddenDetail {
    if (_hant) return '此 API Key 沒有權限或帳號受限';
    if (_en) return 'This API key lacks permission or the account is restricted';
    if (_ja) return 'この API キーには権限がないか、アカウントが制限されています';
    return '该 API Key 没有权限或账号受限';
  }

  String get aiConnectionNotFoundTitle {
    if (_hant) return '端點或模型不存在';
    if (_en) return 'Endpoint or model not found';
    if (_ja) return 'エンドポイントまたはモデルが見つかりません';
    return '端点或模型不存在';
  }

  String get aiConnectionNotFoundDetail {
    if (_hant) return '請檢查 Base URL 與模型 ID';
    if (_en) return 'Check the base URL and model ID';
    if (_ja) return 'Base URL とモデル ID を確認してください';
    return '请检查 Base URL 与模型 ID';
  }

  String get aiConnectionRateLimitedTitle {
    if (_hant) return '請求過於頻繁或額度不足';
    if (_en) return 'Rate limited or out of quota';
    if (_ja) return 'リクエスト過多または残高不足';
    return '请求过于频繁或额度不足';
  }

  String get aiConnectionRateLimitedDetail {
    if (_hant) return '請稍後重試或檢查帳戶額度';
    if (_en) return 'Try again later or check your account balance';
    if (_ja) return 'しばらくしてから再試行するか、残高を確認してください';
    return '请稍后重试或检查账户额度';
  }

  String get aiConnectionServerErrorTitle {
    if (_hant) return '伺服器錯誤';
    if (_en) return 'Server error';
    if (_ja) return 'サーバーエラー';
    return '服务端错误';
  }

  String get aiConnectionServerErrorDetail {
    if (_hant) return '服務暫時不可用，請稍後重試';
    if (_en) return 'Service is temporarily unavailable; try again later';
    if (_ja) return 'サービスが一時的に利用できません。後で再試行してください';
    return '服务暂时不可用，请稍后重试';
  }

  String get aiConnectionRequestErrorTitle {
    if (_hant) return '請求被拒';
    if (_en) return 'Request rejected';
    if (_ja) return 'リクエストが拒否されました';
    return '请求被拒绝';
  }

  String get aiConnectionRequestErrorDetail {
    if (_hant) return '請檢查模型 ID 與請求參數';
    if (_en) return 'Check the model ID and request parameters';
    if (_ja) return 'モデル ID とリクエストパラメータを確認してください';
    return '请检查模型 ID 与请求参数';
  }

  String get aiConnectionNetworkErrorTitle {
    if (_hant) return '網路錯誤';
    if (_en) return 'Network error';
    if (_ja) return 'ネットワークエラー';
    return '网络错误';
  }

  String get aiConnectionNetworkErrorDetail {
    if (_hant) return '無法連線到服務，請檢查網路與 Base URL';
    if (_en) return 'Cannot reach the service; check network and base URL';
    if (_ja) return 'サービスに接続できません。ネットワークと Base URL を確認してください';
    return '无法连接到服务，请检查网络与 Base URL';
  }

  String get aiConnectionTimeoutTitle {
    if (_hant) return '連線逾時';
    if (_en) return 'Connection timed out';
    if (_ja) return '接続がタイムアウトしました';
    return '连接超时';
  }

  String get aiConnectionTimeoutDetail {
    if (_hant) return '服務未在時限內回應';
    if (_en) return 'The service did not respond in time';
    if (_ja) return 'サービスが時間内に応答しませんでした';
    return '服务未在时限内响应';
  }

  String get aiConnectionInvalidConfigTitle {
    if (_hant) return '設定不完整';
    if (_en) return 'Incomplete configuration';
    if (_ja) return '設定が不完全です';
    return '配置不完整';
  }

  String get aiConnectionInvalidConfigDetail {
    if (_hant) return '請補全供應商、模型與 API Key';
    if (_en) return 'Complete the provider, model, and API key';
    if (_ja) return 'プロバイダー、モデル、API キーを入力してください';
    return '请补全供应商、模型与 API Key';
  }

  String get aiConnectionUnsupportedTitle {
    if (_hant) return '暫不支援測試';
    if (_en) return 'Test not supported';
    if (_ja) return 'テスト非対応';
    return '暂不支持测试';
  }

  String get aiConnectionUnsupportedDetail {
    if (_hant) return '此供應商不走 HTTP 連線測試';
    if (_en) return 'This provider does not use HTTP connection tests';
    if (_ja) return 'このプロバイダーは HTTP 接続テストに対応していません';
    return '此供应商不走 HTTP 连接测试';
  }

  /// 服务端返回的错误摘要（已脱敏）；空消息不展示。
  String aiConnectionServerMessage(String message) {
    if (_hant) return '服務回傳：$message';
    if (_en) return 'Server: $message';
    if (_ja) return 'サーバー応答：$message';
    return '服务返回：$message';
  }

  /// 模型目录：上下文标签（值已格式化，如 1M / 256K / 128K）。
  String aiContextValue(String value) {
    if (_hant) return '上下文 $value';
    if (_en) return 'Context $value';
    if (_ja) return 'コンテキスト $value';
    return '上下文 $value';
  }

  String get aiContextUnknown {
    if (_hant) return '上下文待核實';
    if (_en) return 'Context TBD';
    if (_ja) return 'コンテキスト未確認';
    return '上下文待核实';
  }

  String get aiProviderPickerTitle {
    if (_hant) return '選擇模型供應商';
    if (_en) return 'Choose model provider';
    if (_ja) return 'モデルプロバイダーを選択';
    return '选择模型供应商';
  }

  String get aiModelPickerTitle {
    if (_hant) return '選擇模型';
    if (_en) return 'Choose model';
    if (_ja) return 'モデルを選択';
    return '选择模型';
  }
}
