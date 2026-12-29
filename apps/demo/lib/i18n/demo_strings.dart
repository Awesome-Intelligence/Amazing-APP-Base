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
}
