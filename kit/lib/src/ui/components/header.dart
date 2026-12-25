import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_shapes.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';
import 'liquid_glass.dart';

/// 页头 —— 对齐 M3 TopAppBar 规范。
///
/// 布局：`[leading1][leading2] [标题] [action1][action2][menu]`，
/// 64 高、标题居中（被左右按钮挤开时自动收字）、没有多余空行。
///
/// 状态栏内边距在组件内部处理（`SafeArea` 只吃顶部）：内容往下避开状态栏，
/// 底色仍然铺到屏幕最顶端 —— app 开了 edge-to-edge 也不会被状态栏盖住。
class Header extends StatelessWidget {
  const Header({
    super.key,
    required this.title,
    this.leading1,
    this.leading2,
    this.titleIcon,
    this.action1,
    this.action2,
    this.menu,
    this.onTitleClick,
    this.maxChars,
  });

  final String title;
  final Widget? leading1;
  final Widget? leading2;

  /// 标题前面的小图标（如清单的 emoji / 分类图标）。
  final Widget? titleIcon;
  final Widget? action1;
  final Widget? action2;

  /// 最右侧的菜单按钮（通常放 `PopupMenuButton`）。
  final Widget? menu;

  /// 给了就整块标题可点（详情页点标题重命名）。
  final VoidCallback? onTitleClick;

  /// 按「人眼看到的字数」截断标题；`null` = 不截断。
  ///
  /// 按 Unicode 码点算，emoji 算 1 个字且不会从 emoji 中间砍断。
  /// 组合 emoji（如 👨‍👩‍👧、国旗）仍算多个字 —— 要完全按视觉字数得上 BreakIterator，
  /// 标题场景用不上。
  final int? maxChars;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    if (ios26) return _buildIos26Bar(context);

    final bar = Container(
      color: tokens.colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: IconTheme(
            data: IconThemeData(color: IconTheme.of(context).color, size: null),
            child: CustomMultiChildLayout(
              delegate: _HeaderLayoutDelegate(),
              children: [
                LayoutId(
                  id: _HeaderSlot.leading,
                  child: Padding(
                    padding: themedInsets(
                      context,
                      const EdgeInsets.only(left: 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (leading1 != null) leading1!,
                        if (leading2 != null) leading2!,
                      ],
                    ),
                  ),
                ),
                LayoutId(
                  id: _HeaderSlot.title,
                  child: InkWell(
                    onTap: onTitleClick,
                    borderRadius: tokens.shapes.small,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (titleIcon != null) ...[
                          titleIcon!,
                          SizedBox(width: themedSpace(context, 8)),
                        ],
                        Flexible(
                          child: Text(
                            _truncate(title, maxChars),
                            style: tokens.textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                LayoutId(
                  id: _HeaderSlot.trailing,
                  child: Padding(
                    padding: themedInsets(
                      context,
                      const EdgeInsets.only(right: 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (action1 != null) action1!,
                        if (action2 != null) action2!,
                        if (menu != null) menu!,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return bar;
  }

  /// iOS 26 导航栏：不再铺整条磨砂底和发丝分隔线，而是让一颗颗玻璃圆钮 / 玻璃胶囊
  /// 直接悬浮在内容上（内容滚动时可从按钮之间的空隙透出）。
  /// - 图标按钮：单颗变玻璃圆钮；相邻两颗及以上合并成同一颗玻璃胶囊（HIG 工具栏分组规则）。
  /// - 图标颜色：默认近黑单色（monochrome），不用 iOS 17 的全员系统蓝。
  Widget _buildIos26Bar(BuildContext context) {
    final tokens = KitTheme.of(context);
    final fg = tokens.colorScheme.onSurface;

    final rawLeading = <Widget?>[leading1, leading2];
    final leadingChildren = <Widget>[];
    for (var i = 0; i < rawLeading.length; i++) {
      final w = rawLeading[i];
      if (w == null) continue;
      leadingChildren.add(_wrapIos26BarItem(context, w, fg));
      leadingChildren.add(const SizedBox(width: 8));
    }
    // 二级页没传 leading 时，自动补一颗 iOS 26 玻璃返回圆钮（左缘右滑手势也可用）。
    if (leadingChildren.isEmpty && Navigator.canPop(context)) {
      leadingChildren.add(
        _ios26GlassIconCircle(
          context,
          icon: themedIcon(context, Icons.chevron_left),
          size: 25,
          onTap: () => Navigator.maybePop(context),
          tooltip: 'Back',
          fg: fg,
        ),
      );
    }
    if (leadingChildren.isNotEmpty) {
      leadingChildren.removeLast();
    }

    final trailingChildren = _buildIos26Trailing(context, fg);
    final isDark = tokens.isDark;
    return Stack(
      children: [
        // 连续毛玻璃顶栏底衬：滚动内容被拦在导航栏下沿时呈现 iOS 原生模糊分界，
        // 而不是半截文字与透明背景里的玻璃圆钮并排裸露。
        Positioned.fill(
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? const [Color(0xB30B0E17), Color(0x730B0E17)]
                        : const [Color(0xB8F5F7FC), Color(0x7AF5F7FC)],
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: SizedBox(
            height: 56,
            child: CustomMultiChildLayout(
              delegate: _HeaderLayoutDelegate(),
              children: [
                LayoutId(
                  id: _HeaderSlot.leading,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: leadingChildren,
                    ),
                  ),
                ),
                LayoutId(
                  id: _HeaderSlot.title,
                  child: title.isEmpty
                      ? const SizedBox.shrink()
                      : InkWell(
                          onTap: onTitleClick,
                          borderRadius: tokens.shapes.small,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (titleIcon != null) ...[
                                titleIcon!,
                                SizedBox(width: themedSpace(context, 6)),
                              ],
                              Flexible(
                                child: Text(
                                  _truncate(title, maxChars),
                                  style: tokens.textTheme.headlineSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                LayoutId(
                  id: _HeaderSlot.trailing,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: trailingChildren,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildIos26Trailing(BuildContext context, Color fg) {
    final items = <Widget?>[
      action1,
      action2,
      menu,
    ].whereType<Widget>().toList();
    final out = <Widget>[];
    var i = 0;
    while (i < items.length) {
      final w = items[i];
      if (w is IconButton) {
        final group = <IconButton>[];
        while (i < items.length && items[i] is IconButton) {
          group.add(items[i] as IconButton);
          i++;
        }
        out.add(_ios26IconGroup(context, group, fg));
        if (i < items.length) out.add(const SizedBox(width: 8));
      } else {
        out.add(_wrapIos26BarItem(context, w, fg));
        i++;
        if (i < items.length) out.add(const SizedBox(width: 8));
      }
    }
    return out;
  }

  Widget _wrapIos26BarItem(BuildContext context, Widget w, Color fg) {
    if (w is IconButton) return _ios26IconGroup(context, [w], fg);
    if (w is TextActionButton) {
      final tokens = KitTheme.of(context);
      final enabled = w.enabled && w.onPressed != null;
      return LiquidGlass(
        borderRadius: KitShapes.pill,
        tintOpacity: tokens.isDark ? 0.22 : 0.30,
        blurSigma: 28,
        shadow: true,
        onTap: enabled ? w.onPressed : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (w.icon != null) ...[
              Icon(themedIcon(context, w.icon!), size: 16, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              w.text,
              style: tokens.textTheme.bodyMedium?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: enabled ? fg : fg.withValues(alpha: 0.35),
              ),
            ),
          ],
        ),
      );
    }
    if (w is PopupMenuButton) {
      // PopupMenuButton 本身不自带玻璃底：包进与其他工具钮一致的 44pt 玻璃圆钮。
      final isDark = KitTheme.of(context).isDark;
      return LiquidGlass(
        borderRadius: BorderRadius.circular(999),
        tintOpacity: isDark ? 0.22 : 0.30,
        blurSigma: 28,
        shadow: true,
        child: SizedBox(
          width: 44,
          height: 44,
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                maximumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                foregroundColor: fg,
              ),
            ),
            child: IconTheme(
              data: IconThemeData(color: fg, size: 20),
              child: Center(child: w),
            ),
          ),
        ),
      );
    }
    // SimpleMenuButton 等已经自带玻璃圆壳的组件直接透传。
    return w;
  }

  Widget _ios26IconGroup(
    BuildContext context,
    List<IconButton> buttons,
    Color fg,
  ) {
    final tokens = KitTheme.of(context);
    if (buttons.length == 1) {
      final b = buttons.first;
      final data = _iconDataOf(context, b.icon);
      return _ios26GlassIconCircle(
        context,
        icon: data,
        size: 20,
        onTap: b.onPressed,
        tooltip: b.tooltip,
        fg: fg,
      );
    }
    return LiquidGlass(
      borderRadius: KitShapes.pill,
      tintOpacity: tokens.isDark ? 0.22 : 0.30,
      blurSigma: 28,
      shadow: true,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            _rawGlassTap(
              onTap: buttons[i].onPressed,
              tooltip: buttons[i].tooltip,
              width: 38,
              height: 36,
              child: Icon(
                _iconDataOf(context, buttons[i].icon),
                size: 20,
                color: buttons[i].onPressed == null
                    ? fg.withValues(alpha: 0.35)
                    : fg,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ios26GlassIconCircle(
    BuildContext context, {
    required IconData icon,
    double size = 19,
    required VoidCallback? onTap,
    required Color fg,
    String? tooltip,
  }) {
    final tokens = KitTheme.of(context);
    Widget circle = LiquidGlass(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      tintOpacity: tokens.isDark ? 0.22 : 0.30,
      blurSigma: 28,
      shadow: true,
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Icon(
            icon,
            size: size,
            color: onTap == null ? fg.withValues(alpha: 0.35) : fg,
          ),
        ),
      ),
    );
    if (tooltip != null && tooltip.isNotEmpty) {
      circle = Tooltip(message: tooltip, child: circle);
    }
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: circle,
    );
  }

  Widget _rawGlassTap({
    required VoidCallback? onTap,
    required double width,
    required double height,
    required Widget child,
    String? tooltip,
  }) {
    Widget inner = SizedBox(
      width: width,
      height: height,
      child: Center(child: child),
    );
    if (tooltip != null && tooltip.isNotEmpty) {
      inner = Tooltip(message: tooltip, child: inner);
    }
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: inner,
      ),
    );
  }

  IconData _iconDataOf(BuildContext context, Widget w) {
    if (w is Icon && w.icon != null) return themedIcon(context, w.icon!);
    return Icons.circle;
  }
}

/// 页头排版：标题居中，但左右两组按钮各占各的位置，标题被挤开而不是被盖住。
///
/// 之前用 Stack 叠放，标题只预留固定的左右留白（96）—— 右侧按钮一多
/// （比如「额度徽章 + 升级 + 设置」）就压到标题上，标题只剩半个字。
/// 这里改成一次布局：先量左右两组，标题在剩下的空当里居中，
/// 空当不够就收字（ellipsis）。
class _HeaderLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final leading = layoutChild(
      _HeaderSlot.leading,
      BoxConstraints.loose(size),
    );
    final trailing = layoutChild(
      _HeaderSlot.trailing,
      BoxConstraints.loose(size),
    );

    final left = leading.width;
    final right = size.width - trailing.width;
    final free = (right - left).clamp(0.0, size.width);

    final title = layoutChild(
      _HeaderSlot.title,
      BoxConstraints(
        maxWidth: free,
        minHeight: size.height,
        maxHeight: size.height,
      ),
    );

    // 先按屏幕居中，再夹回左右两组之间。
    var x = (size.width - title.width) / 2;
    if (x < left) x = left;
    if (x + title.width > right) x = right - title.width;

    positionChild(
      _HeaderSlot.leading,
      Offset(0, (size.height - leading.height) / 2),
    );
    positionChild(
      _HeaderSlot.title,
      Offset(x, (size.height - title.height) / 2),
    );
    positionChild(
      _HeaderSlot.trailing,
      Offset(size.width - trailing.width, (size.height - trailing.height) / 2),
    );
  }

  @override
  bool shouldRelayout(covariant _HeaderLayoutDelegate oldDelegate) => false;
}

/// 页头三个位置的 id。
enum _HeaderSlot { leading, title, trailing }

String _truncate(String title, int? maxChars) {
  if (maxChars == null || maxChars <= 0) return title;
  final runes = title.runes.toList();
  if (runes.length <= maxChars) return title;
  return '${String.fromCharCodes(runes.take(maxChars))}…';
}
