import 'package:material_ui/material_ui.dart';

import '../../brief/today_brief.dart';
import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_theme.dart';
import '../format/brief_text.dart';
import 'cards.dart';

/// 今日摘要卡 —— 「今天要做什么」的一块面板。
///
/// 卡片顶部那一句是 `todayBriefText(brief, strings)`，**和通知正文、小组件、
/// 锁屏用的是同一句**（各自入口只负责渲染，不自己拼文案）。
/// 下面列接下来几条，方便直接点进去。
class TodayBriefCard extends StatelessWidget {
  const TodayBriefCard({
    super.key,
    required this.brief,
    this.onEntryTap,
    this.maxUpcoming = 3,
  });

  /// 摘要数据。
  final TodayBrief brief;

  /// 点某一条时的回调；不传就只展示。
  final ValueChanged<BriefEntry>? onEntryTap;

  /// 最多列几条「接下来」。
  final int maxUpcoming;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);

    final upcoming = brief.upcoming.take(maxUpcoming).toList();

    // 时间列宽按「00:00」在当前字号/缩放下的实测宽度算：固定 44pt 在
    // 「19:04」这类数字上会折成两行（HIG Typography：按字号自适应、避免折行/截断）。
    final timeStyle = tokens.textTheme.labelLarge?.copyWith(
      color: tokens.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final painter = TextPainter(
      text: TextSpan(text: '00:00', style: timeStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final timeWidth = painter.width.ceilToDouble() + 8;
    painter.dispose();

    return AppCard(
      padding: themedInsets(context, const EdgeInsets.fromLTRB(16, 14, 16, 12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            todayBriefText(brief, strings),
            style: tokens.textTheme.titleSmall,
          ),
          if (upcoming.isNotEmpty) ...[
            SizedBox(height: themedSpace(context, 10)),
            for (final entry in upcoming)
              Padding(
                padding: themedInsets(
                  context,
                  const EdgeInsets.only(bottom: 6),
                ),
                child: _BriefRow(
                  entry: entry,
                  timeWidth: timeWidth,
                  onTap: onEntryTap == null ? null : () => onEntryTap!(entry),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BriefRow extends StatelessWidget {
  const _BriefRow({required this.entry, required this.timeWidth, this.onTap});

  final BriefEntry entry;
  final double timeWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final time = TodayBrief.clock(entry.startsAt) ?? strings.briefAnytime;

    final row = Row(
      children: [
        SizedBox(
          width: timeWidth,
          child: Text(
            time,
            maxLines: 1,
            softWrap: false,
            style: tokens.textTheme.labelLarge?.copyWith(
              color: tokens.colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(
          child: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.textTheme.bodyMedium,
          ),
        ),
      ],
    );

    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: tokens.shapes.small,
      highlightColor: tokens.themeStyle == ThemeStyle.ios26
          ? ios26PressHighlightColor(context)
          : null,
      splashColor: tokens.themeStyle == ThemeStyle.ios26
          ? Colors.transparent
          : null,
      child: ConstrainedBox(
        // HIG Buttons：可点列表行触控热区至少 44pt 高。
        constraints: BoxConstraints(
          minHeight: tokens.themeStyle == ThemeStyle.ios26 ? 44 : 36,
        ),
        child: Center(child: row),
      ),
    );
  }
}
