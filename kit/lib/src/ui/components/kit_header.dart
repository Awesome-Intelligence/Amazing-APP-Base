import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_tokens.dart';
import 'kit_header_frost.dart';
import 'kit_header_layout.dart';
import '../../theme/motion.dart';
import 'buttons.dart';
import 'kit_icon_button.dart';
import 'liquid_glass.dart';

/// 统一页头组件 —— 大标题 / 小标题 / 返回 / 操作区四类形态统一走这里。
///
/// - **小标题**（默认）：`title` 显示在栏内居中；
/// - **大标题**（`largeTitle: true`，iOS 26）：顶部显示 34pt 大标题，随内容滚动
///   收起，栏内淡入 17pt 内联标题（HIG Toolbars：large title 随滚动切换为标准标题）；
/// - **返回**：给了 `leading1`/`leading2` 用调用方的；否则二级页自动补标准返回钮
///   （[automaticallyImplyLeading] 默认 true；iOS 26 为 44pt 玻璃圆钮）；
/// - **操作区**：`action1` / `action2` / `menu` 放 trailing（iOS 26 相邻图标自动并成
///   一颗玻璃胶囊），`prominentLabel` 是唯一的强调主操作（放最右侧）。
///
/// 材质（iOS 26）：顶部**透明**（单色玻璃圆钮浮在内容上，不铺整条底色）；滚动后
/// 切换为**半透明磨砂 + 底缘 0.5pt 分隔线**（[KitHeaderFrost]，`BackdropFilter`
/// 背景模糊 + 底色雾），内容从栏下穿过时能隐约透出；切换用 180ms 淡入淡出，
/// 不跳变。开启「降低透明度 / 增强对比度」或关掉 `glassEffects` 时退回不透明底。
/// 其它主题保持原 M3 64pt 实色顶栏，不回退。
///
/// 滚动状态由 [KitHeaderScaffold] 通过 [KitHeaderScrollScope] 注入；单独使用
/// （页面自己管理布局，如放在 `Column` 里）时保持顶部透明，仍可用旧参数
/// `glassBackdrop` 显式打开磨砂底衬（兼容 v1 调用方）。
class KitHeader extends StatelessWidget {
  const KitHeader({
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
    this.largeTitle = false,
    this.automaticallyImplyLeading = true,
  });

  /// 页头标题（小标题 / 内联标题；`largeTitle` 时同时作为大标题文案）。
  final String title;
  final Widget? leading1;
  final Widget? leading2;

  /// 标题前面的小图标（如清单的 emoji / 分类图标）。
  final Widget? titleIcon;
  final Widget? action1;
  final Widget? action2;

  /// 最右侧的菜单按钮（通常放 `PopupMenuButton` / `SimpleMenuButton`）。
  final Widget? menu;

  /// 给了就整块标题可点（详情页点标题重命名）。
  final VoidCallback? onTitleClick;

  /// 按「人眼看到的字数」截断标题；`null` = 不截断。
  ///
  /// 按 Unicode 码点算，emoji 算 1 个字且不会从 emoji 中间砍断。
  final int? maxChars;

  /// HIG 工具栏主操作（如 Done / Save / 完成）：放在 trailing 最右侧、独立分组，
  /// iOS 26 用强调色染背景的玻璃胶囊（每栏最多一个，支持 `prominentLoading`）；
  /// 其它主题为 FilledButton（最小 44pt 高）。
  final String? prominentLabel;
  final VoidCallback? onProminentTap;
  final bool prominentLoading;

  /// 兼容旧调用方的显式磨砂底衬开关。新页面用 [KitHeaderScaffold] 自动驱动滚动状态。
  final bool glassBackdrop;

  /// iOS 26 大标题形态：顶部展示 34pt 大标题，滚动后收起并淡入内联标题。
  /// 其它主题忽略（保持 64pt 居中标题顶栏）。
  final bool largeTitle;

  /// 没有传 `leading1` / `leading2` 时，若当前路由可返回是否自动补标准返回钮。
  final bool automaticallyImplyLeading;

  /// 磨砂层外层的透明度动画 Key（测试 / 自动化定位）。
  static const Key frostOpacityKey = ValueKey('kit_header_frost_opacity');

  /// 磨砂材质层（[KitHeaderFrost]）Key。
  static const Key frostKey = ValueKey('kit_header_frost');

  /// 磨砂底缘分隔线 Key。
  static const Key dividerKey = ValueKey('kit_header_divider');

  /// 大标题文本 Key。
  static const Key largeTitleKey = ValueKey('kit_header_large_title');

  /// 内联标题文本 Key。
  static const Key inlineTitleKey = ValueKey('kit_header_inline_title');

  /// 内联标题淡入淡出层 Key（大标题页顶部透明、滚动后淡入）。
  static const Key inlineOpacityKey = ValueKey('kit_header_inline_opacity');

  /// 页头栏条 Key（不含大标题区域；用于测量栏高）。
  static const Key barKey = ValueKey('kit_header_bar');

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) return _buildIos26Bar(context);
    return _buildStandardBar(context, tokens);
  }

  /// 非 iOS 26：M3 TopAppBar 对齐 —— 64 高、标题居中、surface 实色底。
  Widget _buildStandardBar(BuildContext context, ThemeTokens tokens) {
    final leadingChildren = <Widget>[
      if (leading1 != null) leading1!,
      if (leading2 != null) leading2!,
    ];
    if (leadingChildren.isEmpty &&
        automaticallyImplyLeading &&
        Navigator.canPop(context)) {
      leadingChildren.add(
        IconButton(
          key: const ValueKey('kit_header_back'),
          icon: Icon(themedIcon(context, Icons.arrow_back), size: 24),
          tooltip: KitStringsScope.of(context).back,
          onPressed: () => Navigator.maybePop(context),
        ),
      );
    }

    return Container(
      color: tokens.colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          key: barKey,
          height: kKitHeaderBarHeightMaterial,
          child: IconTheme(
            data: IconThemeData(color: IconTheme.of(context).color, size: null),
            child: CustomMultiChildLayout(
              delegate: KitHeaderLayoutDelegate(
                textDirection: Directionality.of(context),
              ),
              children: [
                LayoutId(
                  id: KitHeaderSlot.leading,
                  child: Padding(
                    padding: themedInsets(
                      context,
                      const EdgeInsetsDirectional.only(start: 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: leadingChildren,
                    ),
                  ),
                ),
                LayoutId(
                  id: KitHeaderSlot.title,
                  child: InkWell(
                    onTap: onTitleClick,
                    borderRadius: tokens.shapes.small,
                    child: KitHeaderTitleContent(
                      key: inlineTitleKey,
                      title: truncateHeaderTitle(title, maxChars),
                      titleIcon: titleIcon,
                      iconSpacing: themedSpace(context, 8),
                      style: tokens.textTheme.titleLarge,
                    ),
                  ),
                ),
                LayoutId(
                  id: KitHeaderSlot.trailing,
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
                              minimumSize: const Size(64, 44),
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
  }

  /// iOS 26 导航栏：单色玻璃圆钮 / 胶囊浮在内容上（顶部透明）；滚动后整条
  /// 切换为磨砂玻璃 + 底缘分隔线，大标题收起、内联标题淡入。
  ///
  /// 「未滚动 ↔ 已滚动」的所有过渡（磨砂透明度、分隔线、大标题上滑淡出、
  /// 内联标题淡入）由同一个 180ms 的进度 `t` 驱动，保证同步、平滑不跳变；
  /// 即使页面可滚动距离不足一个大标题高度，切换也能完整收尾（不会半透明叠字）。
  Widget _buildIos26Bar(BuildContext context) {
    final tokens = KitTheme.of(context);
    final fg = tokens.colorScheme.onSurface;
    final scope = KitHeaderScrollScope.maybeOf(context);
    final reduceMotion = motionDisabled(context);
    final large = largeTitle && title.isNotEmpty;
    final scrolled = scope?.scrolled ?? false;
    // 磨砂底衬：滚动后打开；兼容旧调用方的显式 glassBackdrop。
    final frostOn = scrolled || glassBackdrop;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    final leadingChildren = <Widget>[];
    final rawLeading = <Widget?>[leading1, leading2];
    for (var i = 0; i < rawLeading.length; i++) {
      final w = rawLeading[i];
      if (w == null) continue;
      leadingChildren.add(_wrapIos26BarItem(context, w, fg));
      leadingChildren.add(const SizedBox(width: 8));
    }
    // 二级页没传 leading 时，自动补一颗 iOS 26 玻璃返回圆钮（左缘右滑手势也可用）。
    if (leadingChildren.isEmpty &&
        automaticallyImplyLeading &&
        Navigator.canPop(context)) {
      leadingChildren.add(
        _ios26GlassIconCircle(
          context,
          key: const ValueKey('kit_header_back'),
          iconData: themedIcon(context, Icons.chevron_left),
          size: 20,
          onTap: () => Navigator.maybePop(context),
          tooltip: KitStringsScope.of(context).back,
          fg: fg,
          iconColor: fg,
        ),
      );
    }
    if (leadingChildren.isNotEmpty && leadingChildren.last is SizedBox) {
      leadingChildren.removeLast();
    }

    final trailingChildren = _buildIos26Trailing(context, fg);
    final safeTop = MediaQuery.paddingOf(context).top;
    final barHeight = safeTop + kKitHeaderBarHeight;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: frostOn ? 1.0 : 0.0),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, t, _) {
        final reveal = t.clamp(0.0, 1.0);
        final inlineOpacity = large ? reveal : 1.0;
        final showInline = !large || reveal > 0.001;
        final showLargeTitle = large && reveal < 0.999;

        final bar = SafeArea(
          bottom: false,
          child: SizedBox(
            key: barKey,
            height: kKitHeaderBarHeight,
            child: CustomMultiChildLayout(
              delegate: KitHeaderLayoutDelegate(
                textDirection: Directionality.of(context),
              ),
              children: [
                LayoutId(
                  id: KitHeaderSlot.leading,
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
                  id: KitHeaderSlot.title,
                  child: ExcludeSemantics(
                    excluding: large && inlineOpacity <= 0.01,
                    child: IgnorePointer(
                      ignoring: large && inlineOpacity <= 0.01,
                      child: Opacity(
                        key: inlineOpacityKey,
                        opacity: inlineOpacity,
                        child: title.isEmpty || !showInline
                            ? const SizedBox.shrink()
                            : InkWell(
                                onTap: onTitleClick,
                                borderRadius: tokens.shapes.small,
                                highlightColor: ios26PressHighlightColor(
                                  context,
                                ),
                                splashColor: Colors.transparent,
                                child: KitHeaderTitleContent(
                                  key: inlineTitleKey,
                                  title: truncateHeaderTitle(title, maxChars),
                                  titleIcon: titleIcon,
                                  iconSpacing: themedSpace(context, 6),
                                  style: tokens.textTheme.headlineSmall,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                LayoutId(
                  id: KitHeaderSlot.trailing,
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

        final frostLayer = Opacity(
          key: frostOpacityKey,
          opacity: reveal,
          child: KitHeaderFrost(
            key: frostKey,
            dividerKey: dividerKey,
            height: barHeight,
          ),
        );

        final largeTitleLayer = Positioned(
          top: barHeight,
          left: 0,
          right: 0,
          height: kKitHeaderLargeTitleExtent,
          child: IgnorePointer(
            child: ClipRect(
              child: Transform.translate(
                offset: Offset(
                  0,
                  -(large ? reveal : 0.0) * kKitHeaderLargeTitleExtent,
                ),
                child: Opacity(
                  opacity: showLargeTitle ? (1 - reveal).clamp(0.0, 1.0) : 0,
                  child: showLargeTitle
                      ? SizedBox(
                          height: kKitHeaderLargeTitleExtent,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 20,
                              end: 20,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                // 大标题按原文渲染（过长走单行省略号），不套 maxChars 截断，
                                // 与旧页面的大标题口径一致（多语言长标题不被提前裁掉）。
                                title,
                                key: largeTitleKey,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.textTheme.displayLarge,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );

        final barColumn = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            bar,
            if (large) const SizedBox(height: kKitHeaderLargeTitleExtent),
          ],
        );

        return Stack(
          children: [
            // 大标题画在磨砂层之下：收起时滑入栏内、被磨砂材质盖住。
            if (large) largeTitleLayer,
            // 顶部透明 → 滚动后磨砂 + 分隔线（同一进度淡入淡出，不跳变）。
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: barHeight,
              child: IgnorePointer(child: frostLayer),
            ),
            barColumn,
          ],
        );
      },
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
        KitHeaderProminentAction(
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
    // 底座无底色图标钮（KitIconButton）放进 iOS 26 页头时，与 raw IconButton
    // 同一玻璃圆钮口径（保留调用方 Key / tooltip / 44pt 热区 / 禁用压暗）。
    if (w is KitIconButton) {
      final tokens = KitTheme.of(context);
      final enabled = w.onPressed != null;
      return _ios26GlassIconCircle(
        context,
        key: w.key,
        iconData: themedIcon(context, w.icon),
        fallbackIcon: Icon(w.icon),
        size: w.iconSize > 20 ? 20 : w.iconSize,
        onTap: w.onPressed,
        tooltip: w.tooltip,
        fg: fg,
        iconColor: enabled
            ? (w.color ?? fg)
            : tokens.colorScheme.onSurfaceVariant,
      );
    }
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
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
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
              // HIG 触控热区 ≥44×44pt。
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
  /// 测试 / 自动化可按原 key 定位到实际可点的玻璃钮）。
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
