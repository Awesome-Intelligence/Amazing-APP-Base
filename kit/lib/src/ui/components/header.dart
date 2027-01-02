import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';
import 'liquid_glass.dart';

/// 页头 —— M3 风格对齐 TopAppBar 规范；iOS 26 风格对齐 HIG Liquid Glass Toolbars。
///
/// 非 iOS 26 布局：`[leading1][leading2] [标题] [action1][action2][menu]`，
/// 64 高、标题居中（被左右按钮挤开时自动收字）、surface 实色底。
///
/// iOS 26：56 高、不铺整条背景色/磨砂条，单色玻璃圆钮/胶囊直接浮在内容上；
/// 相邻图标按钮自动合并为一颗胶囊分组；`prominentLabel` 用强调色染背景的
/// 主操作胶囊放在最右侧（每栏最多一个，支持 `prominentLoading` 活动指示器）。
/// 内容滚动穿过页头下方时，页面可在栏下缘挂载 `ScrollEdgeEffect`。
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
    this.prominentLabel,
    this.onProminentTap,
    this.prominentLoading = false,
    this.glassBackdrop = false,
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

  /// HIG 工具栏主操作（如 Done / Save / 完成）：放在 trailing 最右侧、独立分组，
  /// 用强调色染背景（prominent）而非只给图标上色；整个工具栏最多一个。
  final String? prominentLabel;
  final VoidCallback? onProminentTap;
  final bool prominentLoading;

  /// iOS 26 滚动后内联标题态的导航玻璃底衬（功能层）：页面滚到页头下方时
  /// 由页面传 `_scrolled` 打开，铺满状态栏 + 56pt 栏高的轻度模糊 + 底色雾，
  /// 内容从玻璃下方透出且内联标题不再与滚动内容重叠；底缘渐隐衔接 ScrollEdgeEffect。
  final bool glassBackdrop;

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
              delegate: _HeaderLayoutDelegate(
                textDirection: Directionality.of(context),
              ),
              children: [
                LayoutId(
                  id: _HeaderSlot.leading,
                  child: Padding(
                    padding: themedInsets(
                      context,
                      const EdgeInsetsDirectional.only(start: 4),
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
                      const EdgeInsetsDirectional.only(end: 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (action1 != null) action1!,
                        if (action2 != null) action2!,
                        if (menu != null) menu!,
                        if (prominentLabel != null) ...[
                          const SizedBox(width: 4),
                          FilledButton(
                            onPressed: prominentLoading ? null : onProminentTap,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 40),
                            ),
                            child: Text(prominentLabel!),
                          ),
                        ],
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
          iconData: themedIcon(context, Icons.chevron_left),
          size: 20,
          onTap: () => Navigator.maybePop(context),
          tooltip: KitStringsScope.of(context).back,
          fg: fg,
          iconColor: fg,
        ),
      );
    }
    // 只在有尾部间隔占位时移除它 —— 自动补的返回圆钮不是分隔符，
    // 旧实现无条件 removeLast 会把二级页唯一的返回入口删掉（HIG Toolbars：
    // 层级导航必须保留标准 Back 按钮）。
    if (leadingChildren.isNotEmpty && leadingChildren.last is SizedBox) {
      leadingChildren.removeLast();
    }

    final trailingChildren = _buildIos26Trailing(context, fg);
    // HIG「Toolbars / Layout」：不在栏下方铺整条实色或半透明磨砂背景条，
    // 而是让玻璃钮/胶囊直接浮在内容上（滚动边缘效果由页面在栏下缘挂 ScrollEdgeEffect）。
    final bar = SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: CustomMultiChildLayout(
          delegate: _HeaderLayoutDelegate(
            textDirection: Directionality.of(context),
          ),
          children: [
            LayoutId(
              id: _HeaderSlot.leading,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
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
                      highlightColor: ios26PressHighlightColor(context),
                      splashColor: Colors.transparent,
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
                padding: const EdgeInsetsDirectional.only(end: 12),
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
    );
    if (!glassBackdrop) return bar;
    return Stack(
      children: [
        const Positioned.fill(child: _Ios26NavGlassBackdrop()),
        bar,
      ],
    );
  }

  List<Widget> _buildIos26Trailing(BuildContext context, Color fg) {
    final items = <Widget?>[
      action1,
      action2,
      menu,
    ].whereType<Widget>().toList();
    if (prominentLabel != null) {
      items.add(
        _Ios26ProminentBarAction(
          label: prominentLabel!,
          onTap: prominentLoading ? null : onProminentTap,
          loading: prominentLoading,
        ),
      );
    }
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
        borderRadius: themedPill(context),
        tintOpacity: tokens.isDark ? 0.22 : 0.30,
        blurSigma: 28,
        shadow: true,
        enabled: enabled,
        onTap: enabled ? w.onPressed : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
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
                    fontSize: 16,
                    fontWeight: accessibleFontWeight(context, FontWeight.w500),
                    color: enabled ? fg : tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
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
              data: IconThemeData(color: fg, size: 20, applyTextScaling: true),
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
      final enabled = b.onPressed != null;
      final color = enabled ? fg : tokens.colorScheme.onSurfaceVariant;
      return _ios26GlassIconCircle(
        context,
        key: b.key,
        iconData: _iconDataOf(context, b.icon),
        fallbackIcon: b.icon,
        size: 20,
        onTap: b.onPressed,
        tooltip: b.tooltip,
        fg: fg,
        iconColor: color,
      );
    }
    return LiquidGlass(
      borderRadius: themedPill(context),
      tintOpacity: tokens.isDark ? 0.22 : 0.30,
      blurSigma: 28,
      shadow: true,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 0),
            _rawGlassTap(
              context,
              key: buttons[i].key,
              onTap: buttons[i].onPressed,
              tooltip: buttons[i].tooltip,
              // HIG 触控热区 ≥44×44pt（之前 38×36 明显偏小）。
              width: 44,
              height: 44,
              child: _iconWidgetOf(
                context,
                buttons[i].icon,
                size: 20,
                color: buttons[i].onPressed == null
                    ? tokens.colorScheme.onSurfaceVariant
                    : fg,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// iOS 26 玻璃圆钮：保留调用方 `IconButton` 的 Key（`KeyedSubtree` 包在外层，
  /// 测试 / 自动化可按原 key 定位到实际可点的玻璃钮；此前 key 在此丢失）。
  Widget _ios26GlassIconCircle(
    BuildContext context, {
    Key? key,
    required IconData? iconData,
    Widget? fallbackIcon,
    double size = 19,
    required VoidCallback? onTap,
    required Color fg,
    Color? iconColor,
    String? tooltip,
  }) {
    final tokens = KitTheme.of(context);
    // HIG：符号随文字缩放；圆形热区保底 44pt，放大后随符号一起长大。
    final scaledIcon = MediaQuery.textScalerOf(context).scale(size);
    final box = math.max(44.0, scaledIcon + 8);
    Widget circle = LiquidGlass(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      tintOpacity: tokens.isDark ? 0.22 : 0.30,
      blurSigma: 28,
      shadow: true,
      onTap: onTap,
      enabled: onTap != null,
      semanticLabel: tooltip,
      child: SizedBox(
        width: box,
        height: box,
        child: Center(
          child: iconData != null
              ? Icon(iconData, size: size, color: iconColor ?? fg)
              : IconTheme(
                  data: IconThemeData(
                    size: size,
                    color: iconColor ?? fg,
                    applyTextScaling: true,
                  ),
                  child: fallbackIcon ?? const SizedBox.shrink(),
                ),
        ),
      ),
    );
    if (tooltip != null && tooltip.isNotEmpty) {
      circle = Tooltip(message: tooltip, child: circle);
    }
    if (key != null) {
      circle = KeyedSubtree(key: key, child: circle);
    }
    return circle;
  }

  Widget _rawGlassTap(
    BuildContext context, {
    Key? key,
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
    // 在共享玻璃胶囊内部提供按压高亮（每个按钮独立的 44×44pt 热区与按压态）。
    inner = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        highlightColor: ios26PressHighlightColor(context),
        splashColor: Colors.transparent,
        child: inner,
      ),
    );
    if (tooltip != null && tooltip.isNotEmpty) {
      inner = Tooltip(message: tooltip, child: inner);
    }
    final result = Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: inner,
    );
    return key == null ? result : KeyedSubtree(key: key, child: result);
  }

  IconData? _iconDataOf(BuildContext context, Widget w) {
    if (w is Icon && w.icon != null) return themedIcon(context, w.icon!);
    return null;
  }

  Widget _iconWidgetOf(
    BuildContext context,
    Widget w, {
    required double size,
    required Color color,
  }) {
    final data = _iconDataOf(context, w);
    if (data != null) return Icon(data, size: size, color: color);
    return IconTheme(
      data: IconThemeData(size: size, color: color, applyTextScaling: true),
      child: w,
    );
  }
}

/// iOS 26 滚动内联标题态的导航玻璃底衬（功能层，仅覆盖状态栏 + 56pt 栏高）。
///
/// 对齐用户参考图：滚动后顶部是一条轻度模糊的玻璃带，内容从其下方透出，
/// 底缘渐隐（后接页面的 ScrollEdgeEffect）。降低透明度 / 关闭玻璃 / 增强对比度
/// 时退回不透明底色，保证内联标题与按钮可读。
class _Ios26NavGlassBackdrop extends StatelessWidget {
  const _Ios26NavGlassBackdrop();

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final reduceTrans =
        reduceTransparencyOf(context) ||
        !KitTheme.optionsOf(context).glassEffects;
    final bg = tokens.extras.background;
    if (reduceTrans) return ColoredBox(color: bg);
    final fog = bg.withValues(alpha: tokens.isDark ? 0.78 : 0.76);
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) =>
                LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
                  stops: const [0, 0.84, 1],
                ).createShader(
                  Rect.fromLTWH(
                    0,
                    0,
                    rect.width == 0 ? 1 : rect.width,
                    rect.height,
                  ),
                ),
            child: BackdropFilter(
              filter: ImageFilter.compose(
                outer: ColorFilter.saturation(tokens.isDark ? 1.8 : 2.2),
                inner: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [fog, fog, bg.withValues(alpha: 0)],
                stops: const [0, 0.84, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 页头排版：标题居中，但左右两组按钮各占各的位置，标题被挤开而不是被盖住。
///
/// 之前用 Stack 叠放，标题只预留固定的左右留白（96）—— 右侧按钮一多
/// （比如「额度徽章 + 升级 + 设置」）就压到标题上，标题只剩半个字。
/// 这里改成一次布局：先量左右两组，标题在剩下的空当里居中，
/// 空当不够就收字（ellipsis）。
class _HeaderLayoutDelegate extends MultiChildLayoutDelegate {
  _HeaderLayoutDelegate({required this.textDirection});

  /// RTL 时 leading 在右、trailing 在左（图标本身由 Icon 的 matchTextDirection 镜像）。
  final TextDirection textDirection;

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

    final rtl = textDirection == TextDirection.rtl;
    final startWidth = leading.width;
    final endWidth = trailing.width;
    final left = rtl ? endWidth : startWidth;
    final right = rtl ? size.width - startWidth : size.width - endWidth;
    final free = (right - left).clamp(0.0, size.width);

    // 标题与两侧按钮组的左右各留至少 8pt 呼吸间距（空当太窄时不硬留，
    // 免把标题挤没）；长标题在这里收字走单行省略号，不挤压两侧按钮。
    final gap = free >= _titleSideGap * 2 ? _titleSideGap : 0.0;
    final maxTitleWidth = math.max(0.0, free - gap * 2);

    final title = layoutChild(
      _HeaderSlot.title,
      BoxConstraints(
        maxWidth: maxTitleWidth,
        minHeight: size.height,
        maxHeight: size.height,
      ),
    );

    // 先按屏幕居中，再夹回左右两组之间（含两侧间距）。
    final minX = left + gap;
    final maxX = right - gap - title.width;
    var x = (size.width - title.width) / 2;
    if (x > maxX) x = maxX;
    if (x < minX) x = minX;

    positionChild(
      _HeaderSlot.leading,
      Offset(
        rtl ? size.width - leading.width : 0,
        (size.height - leading.height) / 2,
      ),
    );
    positionChild(
      _HeaderSlot.title,
      Offset(x, (size.height - title.height) / 2),
    );
    positionChild(
      _HeaderSlot.trailing,
      Offset(
        rtl ? 0 : size.width - trailing.width,
        (size.height - trailing.height) / 2,
      ),
    );
  }

  @override
  bool shouldRelayout(covariant _HeaderLayoutDelegate oldDelegate) =>
      textDirection != oldDelegate.textDirection;
}

/// 标题与两侧按钮组的最小水平间距（pt）：避免标题文字贴到侧栏/新建等按钮上。
const double _titleSideGap = 8;

/// 页头三个位置的 id。
enum _HeaderSlot { leading, title, trailing }

String _truncate(String title, int? maxChars) {
  if (maxChars == null || maxChars <= 0) return title;
  final runes = title.runes.toList();
  if (runes.length <= maxChars) return title;
  return '${String.fromCharCodes(runes.take(maxChars))}…';
}

/// 顶栏 prominent 主按钮（HIG：每栏最多一个、放 trailing、用背景染色强调）。
class _Ios26ProminentBarAction extends StatelessWidget {
  const _Ios26ProminentBarAction({
    required this.label,
    required this.onTap,
    required this.loading,
  });

  final String label;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final disabled = onTap == null && !loading;
    return LiquidGlass(
      borderRadius: themedPill(context),
      tint: disabled ? null : tokens.colorScheme.primary,
      tintOpacity: disabled ? (tokens.isDark ? 0.26 : 0.30) : 0.92,
      blurSigma: 24,
      onTap: onTap,
      enabled: onTap != null,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: loading
              ? CupertinoActivityIndicator(
                  radius: 9,
                  color: tokens.colorScheme.onPrimary,
                )
              : Text(
                  label,
                  style: tokens.textTheme.labelLarge?.copyWith(
                    fontSize: 16,
                    fontWeight: accessibleFontWeight(context, FontWeight.w600),
                    color: disabled
                        ? tokens.colorScheme.onSurfaceVariant
                        : tokens.colorScheme.onPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
