import 'package:kit/kit.dart' show AppLanguage;
import 'package:kit/kit_ui.dart' show AppStrings, AppStringsScope;
import 'package:material_ui/material_ui.dart';

/// demo 自有文案 —— 底座 `docs/I18N.md` 的 app strings 样板。
///
/// 与底座 `KitStrings` 同一套类继承方案（ADR-0009），但独立一个类族：
/// - 抽象类每条文案一个抽象成员，漏翻译编译期就炸；
/// - 每门语言一个 `const` 子类；繁中继承简中，只写用词差异；
/// - 入口（`Ios26AppShell`）用 `AppStringsScope` 注入，页面用 `DemoStrings.of(context)`。
///
/// 当前只迁了目录页做样板；其余页面的存量硬编码登记在
/// `scripts/checks/i18n-guard-whitelist.tsv` 与 `docs/I18N.md` 迁移清单里。
abstract class DemoStrings extends AppStrings {
  const DemoStrings();

  /// 目录页：页头 / 导语 / 设置按钮提示。
  String get catalogTitle;
  String get catalogIntro;
  String get settingsTooltip;

  /// 目录页四个入口的标题与说明。
  String get catalogGalleryTitle;
  String get catalogGallerySubtitle;
  String get catalogRichDemoTitle;
  String get catalogRichDemoSubtitle;
  String get catalogTemplatesTitle;
  String get catalogTemplatesSubtitle;
  String get catalogMapTitle;
  String get catalogMapSubtitle;

  /// 外壳导航（统一入口 KitShell 的侧边栏 / 底栏 / 搜索内容）。
  String get navGroupWorkspace;
  String get navGroupResources;
  String get navShowcase;
  String get navChat;
  String get navCatalog;
  String get sidebarSubtitle;
  String get searchResultSubtitle;

  /// 本地 AI 设置分组 / 演示控制 / 本地对话演示页。
  String get localAiSectionTitle;
  String get localAiDemoControlsTitle;
  String get localAiDemoStateRow;
  String get localAiPolicyRow;
  String get localAiPolicyLocalOnly;
  String get localAiPolicyLocalPreferred;
  String get localAiPolicyCloudOnly;
  String get localAiOpenChatRow;
  String get localAiDownloadModelRow;
  String get localAiDeleteModelRow;
  String get localAiDemoHint;
  String get localAiChatTitle;
  String get localAiChatHint;
  String get localAiChatSend;
  String get localAiDemoNotice;
  String get localAiDisabledHint;
  String get localAiNextReplyRow;
  String get localAiNextReplyNormal;
  String get localAiNextReplyFailBefore;
  String get localAiNextReplyFailAfter;
  String get localAiFakeFailureMessage;
  String get localAiFakePartialReply;

  /// 模型供应商演示页提示（说明连接测试真实请求、key 仅内存）。
  String get aiProviderDemoHint;

  /// 当前作用域的 demo 文案。
  static DemoStrings of(BuildContext context) =>
      AppStringsScope.of<DemoStrings>(context);

  /// 按语言取文案；`system` 落简中（与底座默认语言一致）。
  static DemoStrings forLanguage(AppLanguage language) => switch (language) {
    AppLanguage.english => english,
    AppLanguage.traditionalChinese => traditionalChinese,
    AppLanguage.japanese => japanese,
    AppLanguage.system || AppLanguage.chinese => chinese,
  };

  static const DemoStrings chinese = _ZhDemoStrings();
  static const DemoStrings traditionalChinese = _ZhHantDemoStrings();
  static const DemoStrings english = _EnDemoStrings();
  static const DemoStrings japanese = _JaDemoStrings();
}

class _ZhDemoStrings extends DemoStrings {
  const _ZhDemoStrings();

  @override
  String get catalogTitle => '组件与模板';
  @override
  String get catalogIntro => '底座能直接拿去用的东西都在这儿。先看组件长什么样，再看页面怎么搭。';
  @override
  String get settingsTooltip => '设置';
  @override
  String get catalogGalleryTitle => '组件目录';
  @override
  String get catalogGallerySubtitle => '底座已迁移组件的可视化清单：按钮、卡片、列表、弹窗、动效';
  @override
  String get catalogRichDemoTitle => 'AI 标注';
  @override
  String get catalogRichDemoSubtitle => '连续富文本、荧光高亮、圆底徽章、批问列表、输入栏与空状态';
  @override
  String get catalogTemplatesTitle => '页面模板';
  @override
  String get catalogTemplatesSubtitle => '列表屏与表单屏：搜索、筛选、空态、网格与日历怎么换';
  @override
  String get catalogMapTitle => '地图';
  @override
  String get catalogMapSubtitle =>
      'flutter_map + OpenStreetMap：底图、点位、相机控制与卫星图切换（免 Key）';
  @override
  String get navGroupWorkspace => '工作区';
  @override
  String get navGroupResources => '资源';
  @override
  String get navShowcase => '示例';
  @override
  String get navChat => '对话';
  @override
  String get navCatalog => '目录';
  @override
  String get sidebarSubtitle => '底座示例';
  @override
  String get searchResultSubtitle => '页面';

  @override
  String get localAiSectionTitle => '本地 AI';
  @override
  String get localAiDemoControlsTitle => '本地 AI 演示控制';
  @override
  String get localAiDemoStateRow => '模拟本地模型状态';
  @override
  String get localAiPolicyRow => '路由策略';
  @override
  String get localAiPolicyLocalOnly => '仅本地';
  @override
  String get localAiPolicyLocalPreferred => '本地优先';
  @override
  String get localAiPolicyCloudOnly => '仅云端';
  @override
  String get localAiOpenChatRow => '本地对话演示';
  @override
  String get localAiDownloadModelRow => '下载模型';
  @override
  String get localAiDeleteModelRow => '删除模型';
  @override
  String get localAiDemoHint => '演示用假本地模型与假云端，不调用真实模型；真模型推理未接入';
  @override
  String get localAiChatTitle => '本地对话演示';
  @override
  String get localAiChatHint => '说点什么…';
  @override
  String get localAiChatSend => '发送';
  @override
  String get localAiDemoNotice => '演示：假本地模型 + 假云端，不调用真实模型';
  @override
  String get localAiDisabledHint => '本地 AI 已关闭：请先在设置页开启本地 AI';
  @override
  String get localAiNextReplyRow => '下一轮本地回复';
  @override
  String get localAiNextReplyNormal => '正常';
  @override
  String get localAiNextReplyFailBefore => '首字前失败（回退云端）';
  @override
  String get localAiNextReplyFailAfter => '首字后失败（报错不拼）';
  @override
  String get localAiFakeFailureMessage => '（演示）本地假模型失败';
  @override
  String get localAiFakePartialReply => '（演示）本地假模型说到一半';
  @override
  String get aiProviderDemoHint =>
      '演示：连接测试会把假 Key 真实发到所选端点（失败态是真实返回）；API Key 只存内存，真实应用请注入 Keychain / Keystore 实现';
}

/// 繁中：继承简中，只覆盖用词不同处。
class _ZhHantDemoStrings extends _ZhDemoStrings {
  const _ZhHantDemoStrings();

  @override
  String get catalogTitle => '元件與模板';
  @override
  String get catalogIntro => '底座能直接拿去用的東西都在這兒。先看元件長什麼樣，再看頁面怎麼搭。';
  @override
  String get settingsTooltip => '設定';
  @override
  String get catalogGalleryTitle => '元件目錄';
  @override
  String get catalogGallerySubtitle => '底座已遷移元件的視覺化清單：按鈕、卡片、清單、彈窗、動效';
  @override
  String get catalogRichDemoTitle => 'AI 標註';
  @override
  String get catalogRichDemoSubtitle => '連續富文本、螢光高亮、圓底徽章、批問清單、輸入欄與空狀態';
  @override
  String get catalogTemplatesTitle => '頁面模板';
  @override
  String get catalogTemplatesSubtitle => '列表屏與表單屏：搜尋、篩選、空態、網格與日曆怎麼換';
  @override
  String get catalogMapTitle => '地圖';
  @override
  String get catalogMapSubtitle =>
      'flutter_map + OpenStreetMap：底圖、點位、相機控制與衛星圖切換（免 Key）';
  @override
  String get navGroupWorkspace => '工作區';
  @override
  String get navGroupResources => '資源';
  @override
  String get navShowcase => '範例';
  @override
  String get navChat => '對話';
  @override
  String get navCatalog => '目錄';
  @override
  String get sidebarSubtitle => '底座範例';
  @override
  String get searchResultSubtitle => '頁面';

  @override
  String get localAiSectionTitle => '本機 AI';
  @override
  String get localAiDemoControlsTitle => '本機 AI 演示控制';
  @override
  String get localAiDemoStateRow => '模擬本機模型狀態';
  @override
  String get localAiPolicyRow => '路由策略';
  @override
  String get localAiPolicyLocalOnly => '僅本機';
  @override
  String get localAiPolicyLocalPreferred => '本機優先';
  @override
  String get localAiPolicyCloudOnly => '僅雲端';
  @override
  String get localAiOpenChatRow => '本機對話演示';
  @override
  String get localAiDownloadModelRow => '下載模型';
  @override
  String get localAiDeleteModelRow => '刪除模型';
  @override
  String get localAiDemoHint => '演示用假本機模型與假雲端，不呼叫真實模型；真模型推理未接入';
  @override
  String get localAiChatTitle => '本機對話演示';
  @override
  String get localAiChatHint => '說點什麼…';
  @override
  String get localAiChatSend => '傳送';
  @override
  String get localAiDemoNotice => '演示：假本機模型 + 假雲端，不呼叫真實模型';
  @override
  String get localAiDisabledHint => '本機 AI 已關閉：請先在設定頁開啟本機 AI';
  @override
  String get localAiNextReplyRow => '下一輪本機回覆';
  @override
  String get localAiNextReplyNormal => '正常';
  @override
  String get localAiNextReplyFailBefore => '首字前失敗（回退雲端）';
  @override
  String get localAiNextReplyFailAfter => '首字後失敗（報錯不拼）';
  @override
  String get localAiFakeFailureMessage => '（演示）本機假模型失敗';
  @override
  String get localAiFakePartialReply => '（演示）本機假模型說到一半';
  @override
  String get aiProviderDemoHint =>
      '演示：連線測試會把假 Key 真實送到所選端點（失敗態是真實回應）；API Key 只存記憶體，真實應用請注入 Keychain / Keystore 實作';
}

class _EnDemoStrings extends DemoStrings {
  const _EnDemoStrings();

  @override
  String get catalogTitle => 'Components & Templates';
  @override
  String get catalogIntro =>
      'Everything the base gives you out of the box. Browse the components first, then see how pages are assembled.';
  @override
  String get settingsTooltip => 'Settings';
  @override
  String get catalogGalleryTitle => 'Component Gallery';
  @override
  String get catalogGallerySubtitle =>
      "Visual catalog of the base's migrated components: buttons, cards, lists, dialogs and motion";
  @override
  String get catalogRichDemoTitle => 'AI Annotations';
  @override
  String get catalogRichDemoSubtitle =>
      'Continuous rich text, fluorescent highlights, round badges, batch questions, composer bar and empty states';
  @override
  String get catalogTemplatesTitle => 'Page Templates';
  @override
  String get catalogTemplatesSubtitle =>
      'List and form screens: how search, filters, empty states, grids and calendars swap in';
  @override
  String get catalogMapTitle => 'Map';
  @override
  String get catalogMapSubtitle =>
      'flutter_map + OpenStreetMap: basemap, markers, camera control and satellite toggle (no key needed)';
  @override
  String get navGroupWorkspace => 'Workspace';
  @override
  String get navGroupResources => 'Resources';
  @override
  String get navShowcase => 'Showcase';
  @override
  String get navChat => 'Chat';
  @override
  String get navCatalog => 'Catalog';
  @override
  String get sidebarSubtitle => 'Base demo';
  @override
  String get searchResultSubtitle => 'Page';

  @override
  String get localAiSectionTitle => 'On-device AI';
  @override
  String get localAiDemoControlsTitle => 'On-device AI demo controls';
  @override
  String get localAiDemoStateRow => 'Simulate local model state';
  @override
  String get localAiPolicyRow => 'Routing policy';
  @override
  String get localAiPolicyLocalOnly => 'Local only';
  @override
  String get localAiPolicyLocalPreferred => 'Local preferred';
  @override
  String get localAiPolicyCloudOnly => 'Cloud only';
  @override
  String get localAiOpenChatRow => 'On-device chat demo';
  @override
  String get localAiDownloadModelRow => 'Download model';
  @override
  String get localAiDeleteModelRow => 'Delete model';
  @override
  String get localAiDemoHint =>
      'Uses a fake on-device model and fake cloud for the demo; no real model runs';
  @override
  String get localAiChatTitle => 'On-device chat demo';
  @override
  String get localAiChatHint => 'Type a message…';
  @override
  String get localAiChatSend => 'Send';
  @override
  String get localAiDemoNotice =>
      'Demo: fake on-device model + fake cloud; no real model is called';
  @override
  String get localAiDisabledHint =>
      'On-device AI is off. Turn it on in Settings first.';
  @override
  String get localAiNextReplyRow => 'Next local reply';
  @override
  String get localAiNextReplyNormal => 'Normal';
  @override
  String get localAiNextReplyFailBefore =>
      'Fail before first token (fall back to cloud)';
  @override
  String get localAiNextReplyFailAfter =>
      'Fail after partial text (error, no splice)';
  @override
  String get localAiFakeFailureMessage => '(demo) fake local model failed';
  @override
  String get localAiFakePartialReply =>
      '(demo) fake local model stopped midway';
  @override
  String get aiProviderDemoHint =>
      'Demo: connection tests send the fake key to the selected endpoint for real (failures are real responses). API keys stay in memory; real apps should inject a Keychain/Keystore SecureKeyStore.';
}

class _JaDemoStrings extends DemoStrings {
  const _JaDemoStrings();

  @override
  String get catalogTitle => 'コンポーネントとテンプレート';
  @override
  String get catalogIntro =>
      'ベースでそのまま使えるものをここに集めました。まずコンポーネントの見た目、次にページの組み立て方を見てください。';
  @override
  String get settingsTooltip => '設定';
  @override
  String get catalogGalleryTitle => 'コンポーネント一覧';
  @override
  String get catalogGallerySubtitle =>
      '移行済みベースコンポーネントのビジュアル一覧：ボタン・カード・リスト・ダイアログ・モーション';
  @override
  String get catalogRichDemoTitle => 'AI 注釈';
  @override
  String get catalogRichDemoSubtitle =>
      '連続リッチテキスト、蛍光ハイライト、丸バッジ、一括質問リスト、入力バー、空状態';
  @override
  String get catalogTemplatesTitle => 'ページテンプレート';
  @override
  String get catalogTemplatesSubtitle =>
      'リスト画面とフォーム画面：検索・フィルター・空状態・グリッド・カレンダーの切り替え';
  @override
  String get catalogMapTitle => '地図';
  @override
  String get catalogMapSubtitle =>
      'flutter_map + OpenStreetMap：ベースマップ、マーカー、カメラ操作、衛星画像切り替え（キー不要）';
  @override
  String get navGroupWorkspace => 'ワークスペース';
  @override
  String get navGroupResources => 'リソース';
  @override
  String get navShowcase => 'サンプル';
  @override
  String get navChat => '対話';
  @override
  String get navCatalog => 'カタログ';
  @override
  String get sidebarSubtitle => 'ベースのデモ';
  @override
  String get searchResultSubtitle => 'ページ';

  @override
  String get localAiSectionTitle => 'オンデバイス AI';
  @override
  String get localAiDemoControlsTitle => 'オンデバイス AI デモ操作';
  @override
  String get localAiDemoStateRow => 'ローカルモデル状態をシミュレート';
  @override
  String get localAiPolicyRow => 'ルーティング方針';
  @override
  String get localAiPolicyLocalOnly => 'ローカルのみ';
  @override
  String get localAiPolicyLocalPreferred => 'ローカル優先';
  @override
  String get localAiPolicyCloudOnly => 'クラウドのみ';
  @override
  String get localAiOpenChatRow => 'オンデバイス対話デモ';
  @override
  String get localAiDownloadModelRow => 'モデルをダウンロード';
  @override
  String get localAiDeleteModelRow => 'モデルを削除';
  @override
  String get localAiDemoHint => 'デモ用の仮ローカルモデルと仮クラウドを使用し、実モデルは呼び出しません';
  @override
  String get localAiChatTitle => 'オンデバイス対話デモ';
  @override
  String get localAiChatHint => 'メッセージを入力…';
  @override
  String get localAiChatSend => '送信';
  @override
  String get localAiDemoNotice => 'デモ：仮ローカルモデル + 仮クラウド。実モデルは呼び出しません';
  @override
  String get localAiDisabledHint => 'オンデバイス AI はオフです。先に設定でオンにしてください';
  @override
  String get localAiNextReplyRow => '次のローカル応答';
  @override
  String get localAiNextReplyNormal => '通常';
  @override
  String get localAiNextReplyFailBefore => '最初の文字の前に失敗（クラウドへフォールバック）';
  @override
  String get localAiNextReplyFailAfter => '途中で失敗（エラー、連結しない）';
  @override
  String get localAiFakeFailureMessage => '（デモ）仮ローカルモデルが失敗';
  @override
  String get localAiFakePartialReply => '（デモ）仮ローカルモデルが途中で停止';
  @override
  String get aiProviderDemoHint =>
      'デモ：接続テストは偽のキーを選択したエンドポイントへ実際に送信します（失敗は実際の応答）。API キーはメモリのみに保存され、実アプリでは Keychain / Keystore の SecureKeyStore を注入してください';
}
