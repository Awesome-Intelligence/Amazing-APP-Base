import '../settings/theme_enums.dart' show ThemeStyle;
import 'kit_strings.dart';

/// 主题开关配置页的文案（四语言）。
///
/// 单独一个扩展文件：文案表 `kit_strings.dart` 是 file-size 基线（只减不增），
/// 新增词条走扩展，不碰基线。
extension ThemeOptionsStrings on KitStrings {
  String _pick({
    required String zh,
    required String hant,
    required String en,
    required String ja,
  }) {
    if (identical(this, KitStrings.traditionalChinese)) return hant;
    if (identical(this, KitStrings.english)) return en;
    if (identical(this, KitStrings.japanese)) return ja;
    return zh;
  }

  String get themeOptionsSection =>
      _pick(zh: '主题选项', hant: '主題選項', en: 'Theme options', ja: 'テーマオプション');

  String get themeOptionsEntrySubtitle => _pick(
    zh: '逐项开关主题特性，实时预览',
    hant: '逐項開關主題特性，即時預覽',
    en: 'Toggle theme features with live preview',
    ja: 'テーマ機能を項目ごとに切り替えてライブプレビュー',
  );

  String get themeOptionsPreviewTitle =>
      _pick(zh: '实时预览', hant: '即時預覽', en: 'Live preview', ja: 'ライブプレビュー');

  String get themeOptionsPreviewBody => _pick(
    zh: '拨动下方开关，本页与整个界面会立即按新配置重绘。',
    hant: '撥動下方開關，本頁與整個介面會立即依新設定重繪。',
    en: 'Flip a switch below and this page plus the whole UI repaint immediately.',
    ja: '下のスイッチを切り替えると、このページと画面全体がすぐに再描画されます。',
  );

  String get themeOptionsPreviewPrimary =>
      _pick(zh: '主按钮', hant: '主按鈕', en: 'Primary', ja: 'プライマリ');

  String get themeOptionsPreviewSecondary =>
      _pick(zh: '次按钮', hant: '次按鈕', en: 'Secondary', ja: 'セカンダリ');

  String get themeOptionsPreviewGlass => _pick(
    zh: 'Liquid Glass 玻璃',
    hant: 'Liquid Glass 玻璃',
    en: 'Liquid Glass',
    ja: 'Liquid Glass ガラス',
  );

  String get themeOptionsStylesSection =>
      _pick(zh: '主题风格', hant: '主題風格', en: 'Theme styles', ja: 'テーマスタイル');

  String themeOptionsStyleSubtitle(ThemeStyle style) => switch (style) {
    ThemeStyle.swiss => _pick(
      zh: '瑞士国际风格：黑白网格、直角硬边',
      hant: '瑞士國際風格：黑白網格、直角硬邊',
      en: 'Swiss: black-and-white grid, square edges',
      ja: 'スイス様式：白黒グリッド・直角',
    ),
    ThemeStyle.eInk => _pick(
      zh: '电子纸：暖纸底、墨色衬线、网点底纹',
      hant: '電子紙：暖紙底、墨色襯線、網點底紋',
      en: 'E-Ink: warm paper, ink serif, dot texture',
      ja: 'E-Ink：温かな紙面・墨色のセリフ・網点',
    ),
    ThemeStyle.ios26 => _pick(
      zh: 'iOS 26：Liquid Glass 玻璃、连续圆角、SF 字体',
      hant: 'iOS 26：Liquid Glass 玻璃、連續圓角、SF 字體',
      en: 'iOS 26: Liquid Glass, continuous corners, SF type',
      ja: 'iOS 26：Liquid Glass・連続角丸・SF フォント',
    ),
  };

  String get themeOptionsIosPaletteSection => _pick(
    zh: 'iOS 26 配色',
    hant: 'iOS 26 配色',
    en: 'iOS 26 palette',
    ja: 'iOS 26 配色',
  );

  String get themeOptionsIosPaletteTitle => _pick(
    zh: '简约黑白 iOS 配色',
    hant: '簡約黑白 iOS 配色',
    en: 'Monochrome iOS palette',
    ja: 'モノクロ iOS 配色',
  );

  String get themeOptionsIosPaletteDesc => _pick(
    zh: '仅 iOS 26 生效：开启后图标砖、开关、主按钮、标签与壁纸改黑白灰阶，危险红保留',
    hant: '僅 iOS 26 生效：開啟後圖示磚、開關、主按鈕、標籤與壁紙改黑白灰階，危險紅保留',
    en: 'iOS 26 only: black-and-white tiles, switches, primary buttons, tags and wallpaper; danger red kept',
    ja: 'iOS 26 のみ：オンでアイコンタイル・スイッチ・主ボタン・タグ・背景をモノクロ化（危険の赤は維持）',
  );

  String get themeOptionsMaterialsSection => _pick(
    zh: '材质与图标',
    hant: '材質與圖示',
    en: 'Materials & icons',
    ja: 'マテリアルとアイコン',
  );

  String get themeOptionsBehaviorSection => _pick(
    zh: '外观与交互', hant: '外觀與互動', en: 'Appearance & motion', ja: '外観とモーション',
  );

  String get themeOptionsBrandSection =>
      _pick(zh: '品牌', hant: '品牌', en: 'Brand', ja: 'ブランド');

  String get themeOptionsGlassEffectsTitle => _pick(
    zh: '玻璃浮层',
    hant: '玻璃浮層',
    en: 'Glass effects',
    ja: 'ガラス効果',
  );

  String get themeOptionsGlassEffectsDesc => _pick(
    zh: 'Liquid Glass / 毛玻璃 / 滚动边缘；关闭后回退为不透明实色材质',
    hant: 'Liquid Glass / 毛玻璃 / 捲動邊緣；關閉後回退為不透明實色材質',
    en: 'Liquid Glass / vibrancy / scroll edge; off falls back to opaque solid',
    ja: 'Liquid Glass / すりガラス / スクロール端。オフで不透明な実色に戻ります',
  );

  String get themeOptionsGlassBackdropTitle => _pick(
    zh: 'iOS 26 流光壁纸',
    hant: 'iOS 26 流光壁紙',
    en: 'iOS 26 wallpaper backdrop',
    ja: 'iOS 26 の流光背景',
  );

  String get themeOptionsGlassBackdropDesc => _pick(
    zh: 'LiquidGlassBackdrop 底层渐变；关闭后用主题纯底色',
    hant: 'LiquidGlassBackdrop 底層漸層；關閉後用主題純底色',
    en: 'Gradient under LiquidGlassBackdrop; off uses flat theme background',
    ja: 'LiquidGlassBackdrop のグラデーション。オフでテーマの単色背景',
  );

  String get themeOptionsPaperTextureTitle => _pick(
    zh: '电子纸网点底纹',
    hant: '電子紙網點底紋',
    en: 'E-Ink paper texture',
    ja: 'E-Ink 紙面テクスチャ',
  );

  String get themeOptionsPaperTextureDesc => _pick(
    zh: 'PaperTexture 网点；关闭后只保留纯底色',
    hant: 'PaperTexture 網點；關閉後只保留純底色',
    en: 'PaperTexture dots; off keeps only the flat background',
    ja: 'PaperTexture の網点。オフで単色背景のみ',
  );

  String get themeOptionsSfSymbolsTitle => _pick(
    zh: 'SF Symbols 图标',
    hant: 'SF Symbols 圖示',
    en: 'SF Symbols icons',
    ja: 'SF Symbols アイコン',
  );

  String get themeOptionsSfSymbolsDesc => _pick(
    zh: 'iOS 26 图标字形替换；关闭后用基础 Material 图标，其它主题不受影响',
    hant: 'iOS 26 圖示字形替換；關閉後用基礎 Material 圖示，其它主題不受影響',
    en: 'iOS 26 glyph swap; off uses base Material icons, other styles unaffected',
    ja: 'iOS 26 の字形置換。オフで基本の Material アイコン（他テーマは影響なし）',
  );

  String get themeOptionsDarkModeTitle => _pick(
    zh: '深色模式',
    hant: '深色模式',
    en: 'Dark mode',
    ja: 'ダークモード',
  );

  String get themeOptionsDarkModeDesc => _pick(
    zh: '关闭后强制浅色，忽略系统深浅与设置',
    hant: '關閉後強制淺色，忽略系統深淺與設定',
    en: 'Off forces light mode regardless of system or setting',
    ja: 'オフにするとシステム設定に関係なく常にライト',
  );

  String get themeOptionsAccentColorTitle => _pick(
    zh: '自定义强调色',
    hant: '自訂強調色',
    en: 'Custom accent color',
    ja: 'アクセントカラー',
  );

  String get themeOptionsAccentColorDesc => _pick(
    zh: '覆盖主题 primary；关闭后回到当前风格预置强调色',
    hant: '覆寫主題 primary；關閉後回到目前風格預設強調色',
    en: 'Overrides primary; off returns to the style’s preset accent',
    ja: 'primary を上書き。オフでスタイル既定のアクセントに戻ります',
  );

  String get themeOptionsRoundedCornersTitle => _pick(
    zh: '圆角',
    hant: '圓角',
    en: 'Rounded corners',
    ja: '角丸',
  );

  String get themeOptionsRoundedCornersDesc => _pick(
    zh: '关闭后所有圆角与胶囊改为直角',
    hant: '關閉後所有圓角與膠囊改為直角',
    en: 'Off turns every radius and pill into square corners',
    ja: 'オフですべての角丸・ピル形状を直角に',
  );

  String get themeOptionsFontScalingTitle => _pick(
    zh: '字体缩放',
    hant: '字體縮放',
    en: 'Font scaling',
    ja: 'フォントスケーリング',
  );

  String get themeOptionsFontScalingDesc => _pick(
    zh: '跟随系统 Dynamic Type；关闭后文字与图标不随系统放大',
    hant: '跟隨系統 Dynamic Type；關閉後文字與圖示不隨系統放大',
    en: 'Follows system Dynamic Type; off pins text & icon scale to 1×',
    ja: 'システムの Dynamic Type に追従。オフで文字とアイコンの拡大を停止',
  );

  String get themeOptionsAnimationsTitle => _pick(
    zh: '主题动效',
    hant: '主題動效',
    en: 'Theme animations',
    ja: 'テーマアニメーション',
  );

  String get themeOptionsAnimationsDesc => _pick(
    zh: '关闭后强制减动效（与「减动效」设置是或关系）',
    hant: '關閉後強制減動效（與「減少動態」設定為或關係）',
    en: 'Off forces reduced motion (OR-ed with the Reduce motion setting)',
    ja: 'オフでモーションを無効化（「モーションを減らす」設定と論理和）',
  );

  String get themeOptionsBrandFooterTitle => _pick(
    zh: '品牌页脚',
    hant: '品牌頁尾',
    en: 'Brand footer',
    ja: 'ブランドフッター',
  );

  String get themeOptionsBrandFooterDesc => _pick(
    zh: '设置页底部 BrandFooter；关闭后不占位',
    hant: '設定頁底部 BrandFooter；關閉後不佔位',
    en: 'BrandFooter at the bottom of Settings; off renders nothing',
    ja: '設定画面下部の BrandFooter。オフで非表示',
  );

  String get themeOptionsKeepOneStyle => _pick(
    zh: '至少保留一种主题风格',
    hant: '至少保留一種主題風格',
    en: 'Keep at least one theme style enabled',
    ja: 'テーマスタイルは少なくとも 1 つ有効にしてください',
  );
}
