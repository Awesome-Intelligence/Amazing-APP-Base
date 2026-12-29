import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/demo_strings.dart';

/// demo 注入给侧边栏搜索的示例内容（底座只给搜索壳与回调，内容归下游）。
///
/// 按查询词过滤 demo 的页面入口；点结果收起搜索页并跳到对应路由。
class DemoSearchResults extends StatelessWidget {
  const DemoSearchResults({
    super.key,
    required this.query,
    required this.onSelect,
  });

  final String query;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final strings = KitStringsScope.of(context);
    final tokens = KitTheme.of(context);
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return Center(
        child: Padding(
          padding: themedInsets(context, const EdgeInsets.all(24)),
          child: Text(
            strings.searchHint,
            textAlign: TextAlign.center,
            style: tokens.textTheme.bodyMedium?.copyWith(
              color: tokens.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final s = DemoStrings.of(context);
    final entries = <(String, String)>[
      (s.navShowcase, '/showcase'),
      (s.navChat, '/todo'),
      (s.navCatalog, '/catalog'),
      (s.catalogGalleryTitle, '/gallery'),
      (s.catalogTemplatesTitle, '/templates'),
      (s.catalogMapTitle, '/map'),
      (s.catalogRichDemoTitle, '/rich-demo'),
    ].where((e) => e.$1.toLowerCase().contains(trimmed)).toList();
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: themedInsets(context, const EdgeInsets.all(24)),
          child: Text(
            strings.noResultsFound,
            textAlign: TextAlign.center,
            style: tokens.textTheme.bodyMedium?.copyWith(
              color: tokens.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      children: [
        for (final entry in entries)
          Padding(
            padding: themedInsets(
              context,
              const EdgeInsets.only(bottom: 8),
            ),
            child: SurfacePanel(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              onTap: () => onSelect(entry.$2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.textTheme.bodyLarge?.copyWith(
                            color: tokens.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          s.searchResultSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.textTheme.bodySmall?.copyWith(
                            color: tokens.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    themedIcon(context, Icons.chevron_right),
                    size: 18,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
