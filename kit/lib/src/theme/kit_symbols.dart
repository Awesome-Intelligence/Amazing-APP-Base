import 'package:flutter/widgets.dart' show BuildContext, StatelessWidget;
import 'package:material_ui/material_ui.dart'
    show Color, Icon, IconData, Icons, TextDirection, Widget;

import '../settings/theme_enums.dart' show ThemeStyle;
import 'kit_icons.dart';
import 'kit_theme.dart';
import 'sf_symbol_icons.dart';

/// 底座语义图标集的尺寸档 —— 只给档位，不给任意数值，避免同一屏里
/// 回形针 16、书签 18、灯泡 20、麦克风 22 这种线宽/大小各画各的。
///
/// 档位对齐 HIG Typography 的 iOS 默认字阶，并对应 SF Symbols 的三种官方比例
/// （small / medium / large 相对相邻文字的大写高度）：
/// - [small] 13pt：Footnote / Caption 级辅助信息（标签、行尾提示）
/// - [medium] 17pt：Body 级（默认；工具栏、列表行、输入栏）
/// - [large] 22pt：Title 2 级强调（卡片标题、空态）
/// - [extraLarge] 28pt：Title 1 级（空状态主图标、特性介绍）
enum KitIconSize {
  small(13),
  medium(17),
  large(22),
  extraLarge(28);

  const KitIconSize(this.points);

  /// 逻辑点数。
  final double points;
}

/// 语义图标名 —— 下游只选名，不自己构造 `IconData` / 不自己描线。
///
/// 每个名字内置一个 Material 兜底图标：iOS 26 且主题开关 `sfSymbols` 开启时
/// 换成打包的官方 SF Symbols 字形（统一 Medium 比例、同一线宽，见
/// `scripts/sf_assets/build_sf_assets.py`）；Swiss / E-Ink / 自定义主题回落到
/// 对应变体的 Material 图标，保证跨主题可用。
class KitSymbol {
  const KitSymbol(this.key, this.fallback);

  /// 语义键（测试 / 文档 / 读屏调试用）。
  final String key;

  /// 非 iOS 26（或关掉 SF Symbols）时的图标。
  final IconData fallback;

  @override
  String toString() => 'KitSymbol($key)';
}

/// 底座统一图标集：富文本 / 标注 / 对话 / 列表常用语义名。
///
/// 使用 `KitIcon(KitSymbols.attach)`；已有代码继续用
/// `Icon(themedIcon(context, Icons.xxx))` 也仍会走同一套 SF 映射。
abstract final class KitSymbols {
  static const KitSymbol add = KitSymbol('add', Icons.add);
  static const KitSymbol close = KitSymbol('close', Icons.close);
  static const KitSymbol check = KitSymbol('check', Icons.check);
  static const KitSymbol arrowUp = KitSymbol(
    'arrow_up',
    Icons.arrow_upward,
  );
  static const KitSymbol arrowDown = KitSymbol(
    'arrow_down',
    Icons.arrow_downward,
  );
  static const KitSymbol back = KitSymbol('back', Icons.arrow_back);
  static const KitSymbol forward = KitSymbol(
    'forward',
    Icons.chevron_right,
  );
  static const KitSymbol backChevron = KitSymbol(
    'back_chevron',
    Icons.chevron_left,
  );
  static const KitSymbol expandMore = KitSymbol(
    'expand_more',
    Icons.expand_more,
  );
  static const KitSymbol expandLess = KitSymbol(
    'expand_less',
    Icons.expand_less,
  );
  static const KitSymbol search = KitSymbol('search', Icons.search);
  static const KitSymbol more = KitSymbol('more', Icons.more_vert);
  static const KitSymbol attach = KitSymbol(
    'attach',
    Icons.attach_file,
  );
  static const KitSymbol bookmark = KitSymbol(
    'bookmark',
    Icons.bookmark_border,
  );
  static const KitSymbol bookmarkFilled = KitSymbol(
    'bookmark_filled',
    Icons.bookmark,
  );
  static const KitSymbol bookmarks = KitSymbol(
    'bookmarks',
    Icons.bookmarks_outlined,
  );
  static const KitSymbol lightbulb = KitSymbol(
    'lightbulb',
    Icons.lightbulb_outline,
  );
  static const KitSymbol handTap = KitSymbol(
    'hand_tap',
    Icons.touch_app_outlined,
  );
  static const KitSymbol mic = KitSymbol('mic', Icons.mic_none);
  static const KitSymbol checkCircle = KitSymbol(
    'check_circle',
    Icons.check_circle,
  );
  static const KitSymbol info = KitSymbol('info', Icons.info_outline);
  static const KitSymbol document = KitSymbol(
    'document',
    Icons.description_outlined,
  );
  static const KitSymbol list = KitSymbol(
    'list',
    Icons.list_alt_outlined,
  );
  static const KitSymbol edit = KitSymbol('edit', Icons.edit_outlined);
  static const KitSymbol trash = KitSymbol(
    'trash',
    Icons.delete_outline,
  );
  static const KitSymbol sparkles = KitSymbol(
    'sparkles',
    Icons.auto_awesome_outlined,
  );
  static const KitSymbol message = KitSymbol(
    'message',
    Icons.chat_bubble_outline,
  );
  static const KitSymbol settings = KitSymbol(
    'settings',
    Icons.settings_outlined,
  );
  static const KitSymbol folder = KitSymbol(
    'folder',
    Icons.folder_outlined,
  );
  static const KitSymbol notes = KitSymbol(
    'notes',
    Icons.notes_outlined,
  );
  static const KitSymbol article = KitSymbol(
    'article',
    Icons.article_outlined,
  );
  static const KitSymbol pin = KitSymbol(
    'pin',
    Icons.push_pin_outlined,
  );
  static const KitSymbol questionAnswer = KitSymbol(
    'question_answer',
    Icons.question_answer,
  );

  /// 全部已登记语义名（守卫测试用：确保每个都进了 SF 映射表）。
  static const List<KitSymbol> all = <KitSymbol>[
    add,
    close,
    check,
    arrowUp,
    arrowDown,
    back,
    forward,
    backChevron,
    expandMore,
    expandLess,
    search,
    more,
    attach,
    bookmark,
    bookmarkFilled,
    bookmarks,
    lightbulb,
    handTap,
    mic,
    checkCircle,
    info,
    document,
    list,
    edit,
    trash,
    sparkles,
    message,
    settings,
    folder,
    notes,
    article,
    pin,
    questionAnswer,
  ];
}

/// 把语义图标解析成当前主题应画的 [IconData]（iOS 26 走打包 SF Symbols）。
IconData kitSymbolIcon(BuildContext context, KitSymbol symbol) {
  final tokens = KitTheme.of(context);
  if (tokens.themeStyle == ThemeStyle.ios26) {
    if (!KitTheme.optionsOf(context).sfSymbols) return symbol.fallback;
    return kSfSymbolIcons[symbol.fallback] ?? symbol.fallback;
  }
  return themedIcon(context, symbol.fallback);
}

/// 统一图标组件：`KitIcon(KitSymbols.attach, size: KitIconSize.small)`。
///
/// 只接受 [KitIconSize] 档位（不暴露任意 size），保证同一界面里图标线宽与
/// 光学尺寸一致；颜色默认继承 `IconTheme`，需要语义色时显式传 tokens 颜色。
class KitIcon extends StatelessWidget {
  const KitIcon(
    this.symbol, {
    super.key,
    this.size = KitIconSize.medium,
    this.color,
    this.semanticLabel,
    this.applyTextScaling = false,
    this.textDirection,
  });

  final KitSymbol symbol;
  final KitIconSize size;
  final Color? color;
  final String? semanticLabel;
  final bool applyTextScaling;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) => Icon(
    kitSymbolIcon(context, symbol),
    size: size.points,
    color: color,
    semanticLabel: semanticLabel,
    applyTextScaling: applyTextScaling,
    textDirection: textDirection,
  );
}
