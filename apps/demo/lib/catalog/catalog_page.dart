import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/demo_strings.dart';

/// 组件与模板入口页 —— 第四个页签。
///
/// 这一页自己不做展示，只做**索引**：组件目录和模板屏各自是独立的整屏，
/// 从这里推过去。好处是底栏只留一个「目录」位，加新页面时页签不会越来越挤。
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  bool _scrolled = false;

  /// 入口清单。路由写死在这里 —— 目录页只负责指路，不负责跳转逻辑；
  /// 文案来自 [DemoStrings]（下游 app strings 样板页）。
  List<_CatalogEntry> _entriesFor(DemoStrings s) => [
    _CatalogEntry(
      title: s.catalogGalleryTitle,
      subtitle: s.catalogGallerySubtitle,
      icon: Icons.widgets_outlined,
      route: '/gallery',
    ),
    _CatalogEntry(
      title: s.catalogRichDemoTitle,
      subtitle: s.catalogRichDemoSubtitle,
      icon: Icons.auto_awesome_outlined,
      route: '/rich-demo',
    ),
    _CatalogEntry(
      title: s.catalogTemplatesTitle,
      subtitle: s.catalogTemplatesSubtitle,
      icon: Icons.dashboard_customize_outlined,
      route: '/templates',
    ),
    _CatalogEntry(
      title: s.catalogMapTitle,
      subtitle: s.catalogMapSubtitle,
      icon: Icons.map_outlined,
      route: '/map',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = DemoStrings.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    final header = Header(
      title: ios26
          ? (_scrolled ? strings.catalogTitle : '')
          : strings.catalogTitle,
      maxChars: 12,
      glassBackdrop: ios26 && _scrolled,
      // 一级页面（分组根页）：显示侧边栏入口；推入的二级页由底座自动换成返回。
      leading1: const KitSidebarButton(key: ValueKey('demo_catalog_sidebar_button')),
      menu: IconButton(
        icon: Icon(themedIcon(context, Icons.settings_outlined)),
        tooltip: strings.settingsTooltip,
        onPressed: widget.onOpenSettings,
      ),
    );

    final listView = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (!ios26 || n.metrics.axis != Axis.vertical) return false;
        final next = n.metrics.pixels > 16;
        if (next != _scrolled) setState(() => _scrolled = next);
        return false;
      },
      child: ListView(
        padding: themedInsets(
          context,
          EdgeInsets.fromLTRB(
            16,
            ios26 ? MediaQuery.paddingOf(context).top + 56 + 4 : 8,
            16,
            ios26 ? MediaQuery.paddingOf(context).bottom + 104 : 32,
          ),
        ),
        children: [
          if (ios26) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
              child: Text(
                strings.catalogTitle,
                style: tokens.textTheme.displayLarge,
              ),
            ),
          ],
          Text(
            strings.catalogIntro,
            style: tokens.textTheme.bodyMedium?.copyWith(
              color: tokens.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: themedSpace(context, 16)),
          for (final entry in _entriesFor(strings)) ...[
            _entryCard(context, entry),
            SizedBox(height: themedSpace(context, 12)),
          ],
        ],
      ),
    );

    return Scaffold(
      body: ios26
          ? Stack(
              children: [
                Positioned.fill(child: listView),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 52,
                  left: 0,
                  right: 0,
                  child: ScrollEdgeEffect(visible: _scrolled, height: 26),
                ),
                Align(alignment: Alignment.topCenter, child: header),
              ],
            )
          : Column(
              children: [
                header,
                Expanded(child: listView),
              ],
            ),
    );
  }

  Widget _entryCard(BuildContext context, _CatalogEntry entry) {
    final tokens = KitTheme.of(context);
    return AppCard(
      onTap: () => context.push(entry.route),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.colorScheme.primaryContainer,
              borderRadius: themedCircleShape(context),
            ),
            child: Icon(
              themedIcon(context, entry.icon),
              color: tokens.colorScheme.onPrimaryContainer,
            ),
          ),
          SizedBox(width: themedSpace(context, 12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title, style: tokens.textTheme.titleSmall),
                SizedBox(height: themedSpace(context, 4)),
                Text(
                  entry.subtitle,
                  style: tokens.textTheme.bodySmall?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            themedIcon(context, Icons.chevron_right),
            color: tokens.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _CatalogEntry {
  const _CatalogEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}
