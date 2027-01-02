import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_sidebar.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/liquid_glass.dart';
import 'kit_shell_scope.dart';
import 'kit_sidebar_search_page.dart';

/// 侧边栏底部栏：设置圆钮 + 搜索胶囊 + 新建胶囊（图标 + 可见文字标签）三槽位。
///
/// - 三个槽位各自可配置显隐：回调为 null 即隐藏该槽位；
/// - 玻璃功能层：iOS 26 用 `LiquidGlass`（降低透明度 / 增强对比度自动回退实色），
///   其它主题回退 `surfaceContainerHigh` 实色 + 主题胶囊/圆角；
/// - 搜索胶囊点开全屏搜索页（内容由 [KitSidebarSearch.builder] 注入）；
/// - 设置 / 新建动作在执行前会先收起推挤式侧栏（若处于外壳内）；
/// - 新建钮是「加号 + 可见文字」胶囊（不是纯图标圆钮），标签与无障碍名同源
///   （[newTooltip] / `KitStrings.sidebarNew`）；窄宽度（可用宽 < 300，如手机
///   推挤侧栏 360/375、宽屏 288 侧栏）自动收一档字号/内边距，并给搜索胶囊
///   保留最小可用宽（紧凑 84 / 常规 96），长标签在胶囊内单行省略而不是挤压搜索。
///
/// 可放进 `KitSidebar` 的底部区（`KitSidebar.bottomBar` / 统一入口 `KitShell`
/// 的 `bottomBar`），也可在搜索页里以展开态复用。
class KitSidebarBottomBar extends StatefulWidget {
  const KitSidebarBottomBar({
    super.key,
    this.onSettings,
    this.onNew,
    this.search,
    this.settingsTooltip,
    this.newTooltip,
    this.newIcon,
  });

  /// 左侧设置圆钮回调；null 隐藏该槽位。
  final VoidCallback? onSettings;

  /// 右侧新建胶囊回调；null 隐藏该槽位。
  final VoidCallback? onNew;

  /// 中间搜索胶囊配置；null 隐藏该槽位。
  final KitSidebarSearch? search;

  /// 设置圆钮的无障碍标签 / 悬停提示；null 用 `KitStrings.settings`。
  final String? settingsTooltip;

  /// 新建胶囊的可见文字标签，同时作为无障碍标签 / 悬停提示（同源一致）；
  /// null 用 `KitStrings.sidebarNew`。
  final String? newTooltip;

  /// 新建胶囊的图标；null 用加号。
  final IconData? newIcon;

  @override
  State<KitSidebarBottomBar> createState() => _KitSidebarBottomBarState();
}

class _KitSidebarBottomBarState extends State<KitSidebarBottomBar> {
  KitSidebarSearchController? _internalSearchController;

  KitSidebarSearchController? get _searchController {
    final search = widget.search;
    if (search == null) return null;
    return search.controller ??
        (_internalSearchController ??= KitSidebarSearchController());
  }

  @override
  void dispose() {
    _internalSearchController?.dispose();
    super.dispose();
  }

  void _closeSidebarIfOpen() {
    final scope = KitShellScope.maybeOf(context);
    // 只在窄屏推挤/抽屉态收起；宽屏常驻侧栏点设置不应把侧栏折叠掉。
    if (scope != null && !scope.isWide) scope.closeSidebar();
  }

  void _openSettings() {
    _closeSidebarIfOpen();
    widget.onSettings?.call();
  }

  void _openNew() {
    _closeSidebarIfOpen();
    widget.onNew?.call();
  }

  void _openSearch() {
    final search = widget.search;
    final controller = _searchController;
    if (search == null || controller == null) return;
    controller.present();
    Navigator.of(context, rootNavigator: true)
        .push<void>(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) =>
                KitSidebarSearchPage(search: search, controller: controller),
          ),
        )
        .whenComplete(() {
          controller.dismiss();
        });
  }

  /// 底栏可用宽低于此值时收一档字号/内边距（手机的 360/375 推挤侧栏与
  /// 宽屏 288 常驻侧栏内宽都落在紧凑档；430+ 与宽屏 360 让到常规档）。
  static const double _compactBelowWidth = 300;

  /// 极窄档阈值：横屏 iPhone 前沿安全区 62pt 后 288 侧栏内容只剩 226。
  static const double _tightBelowWidth = 240;

  /// 极窄档搜索胶囊最小宽（图标胶囊 48pt ≥ HIG 44pt 热区）。
  static const double _tightSearchMinWidth = 48;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final search = widget.search;
    final settingsTooltip = widget.settingsTooltip ?? strings.settings;
    final newTooltip = widget.newTooltip ?? strings.sidebarNew;
    final title = search?.title ?? strings.search;

    return LayoutBuilder(
      builder: (context, constraints) {
        final rawAvailable = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 360.0;
        final compact = rawAvailable < _compactBelowWidth;
        // 极窄档（横屏 iPhone 前沿安全区 62pt 后侧栏内容仅 226）：外边距
        // 16→12、间距 8→6、新建胶囊收一档、搜索胶囊退化为 48pt 图标胶囊
        // （tooltip / 无障碍仍是「搜索」），三槽位都不被挤没。
        final tight = rawAvailable < _tightBelowWidth;
        final hPad = tight ? 12.0 : 16.0;
        final gap = tight ? 6.0 : (compact ? 8.0 : 10.0);
        final hasSettings = widget.onSettings != null;
        final hasSearch = search != null;
        final hasNew = widget.onNew != null;
        // 给搜索胶囊守住最小可用宽：新建胶囊最多让到这个宽，再长就在
        // 胶囊内单行省略，不把搜索胶囊挤到不可点。
        final reserveForSearch = tight
            ? _tightSearchMinWidth
            : (compact ? 84.0 : 96.0);
        final available = rawAvailable - hPad * 2;
        var maxNewWidth = double.infinity;
        if (hasSearch) {
          final gaps = (hasSettings ? gap : 0) + (hasNew ? gap : 0);
          final minSearch = hasSettings || hasNew ? reserveForSearch : 0.0;
          maxNewWidth = available - (hasSettings ? 48 : 0) - gaps - minSearch;
          if (maxNewWidth < 48) maxNewWidth = 48;
        }

        return Padding(
          padding: themedInsets(
            context,
            EdgeInsets.fromLTRB(hPad, 10, hPad, 8),
          ),
          child: Row(
            children: [
              if (hasSettings)
                _GlassCircleButton(
                  key: const ValueKey('kit_sidebar_bottom_settings'),
                  icon: Icons.settings_outlined,
                  tooltip: settingsTooltip,
                  onTap: _openSettings,
                ),
              if (hasSettings && (hasSearch || hasNew)) SizedBox(width: gap),
              if (hasSearch)
                Expanded(
                  child: _GlassCapsuleButton(
                    key: const ValueKey('kit_sidebar_bottom_search'),
                    tooltip: title,
                    onTap: _openSearch,
                    horizontalPadding: tight ? 8 : (compact ? 12 : 16),
                    minWidth: tight ? _tightSearchMinWidth : 0,
                    child: tight
                        ? Icon(
                            themedIcon(context, Icons.search),
                            size: 20,
                            color: tokens.colorScheme.onSurfaceVariant,
                          )
                        : Row(
                            children: [
                              Icon(
                                themedIcon(context, Icons.search),
                                size: 20,
                                color: tokens.colorScheme.onSurfaceVariant,
                              ),
                              SizedBox(width: themedSpace(context, 8)),
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      (compact
                                              ? tokens.textTheme.bodyMedium
                                              : tokens.textTheme.bodyLarge)
                                          ?.copyWith(
                                            color: tokens
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                ),
                              ),
                            ],
                          ),
                  ),
                )
              else
                const Spacer(),
              if (hasSearch && hasNew)
                SizedBox(width: gap)
              else if (!hasSearch && hasSettings && hasNew)
                SizedBox(width: gap),
              if (hasNew)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxNewWidth),
                  child: _GlassNewButton(
                    key: const ValueKey('kit_sidebar_bottom_new'),
                    icon: widget.newIcon ?? Icons.add,
                    label: newTooltip,
                    compact: compact,
                    tight: tight,
                    onTap: _openNew,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 玻璃圆钮（48pt ≥ HIG 44pt 最小触控尺寸；Trace 底部栏同款）。
class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final child = SizedBox(
      width: 48,
      height: 48,
      child: Center(
        child: Icon(
          themedIcon(context, icon),
          size: 20,
          color: tokens.colorScheme.onSurface,
        ),
      ),
    );
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: BorderRadius.circular(999),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: tooltip,
        child: child,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: themedPill(context)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Semantics(button: true, label: tooltip, child: child),
        ),
      );
    }
    return Tooltip(message: tooltip, child: surface);
  }
}

/// 玻璃新建胶囊：加号 + 可见文字标签（高 48，与设置圆钮 / 搜索胶囊同行对齐）。
///
/// 标签与无障碍名同源：[label] 既是可见文字也是读屏标签（不传 semanticLabel，
/// 由子级 Text 提供唯一标签，避免重复朗读）。紧凑档用 `labelMedium` 13 /
/// 内边距 10 / 图标 18 / 间距 4；常规档 `bodyMedium` 15 / 内边距 12 / 图标 18 /
/// 间距 6。标签过长时在胶囊内单行省略（外层 ConstrainedBox 已守住搜索胶囊最小宽）。
class _GlassNewButton extends StatelessWidget {
  const _GlassNewButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.compact,
    this.tight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool compact;
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final textStyle =
        (compact || tight
                ? tokens.textTheme.labelMedium
                : tokens.textTheme.bodyMedium)
            ?.copyWith(
              color: tokens.colorScheme.onSurface,
              fontWeight: accessibleFontWeight(context, FontWeight.w600),
            );
    final content = SizedBox(
      height: 48,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tight ? 8 : (compact ? 10 : 12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              themedIcon(context, icon),
              size: tight ? 16 : 18,
              color: tokens.colorScheme.onSurface,
            ),
            SizedBox(width: tight ? 3 : (compact ? 4 : 6)),
            Flexible(
              child: ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: themedPill(context),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: label,
        child: content,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        borderRadius: themedPill(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(button: true, label: label, child: content),
        ),
      );
    }
    return Tooltip(message: label, child: surface);
  }
}

/// 玻璃搜索胶囊（可点击态：放大镜 + 占位字）。
class _GlassCapsuleButton extends StatelessWidget {
  const _GlassCapsuleButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.horizontalPadding = 16,
    this.minWidth = 0,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final double horizontalPadding;

  /// 最小宽（极窄档搜索胶囊退化成 48pt 图标胶囊时守住热区）。
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final inner = Padding(
      padding: themedInsets(
        context,
        EdgeInsets.symmetric(horizontal: horizontalPadding),
      ),
      child: SizedBox(height: 48, child: Center(child: child)),
    );
    final padded = minWidth > 0
        ? ConstrainedBox(
            constraints: BoxConstraints(minWidth: minWidth),
            child: inner,
          )
        : inner;
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: themedPill(context),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: tooltip,
        child: padded,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        borderRadius: themedPill(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(button: true, label: tooltip, child: padded),
        ),
      );
    }
    return Tooltip(message: tooltip, child: surface);
  }
}
