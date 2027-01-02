import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_theme.dart';
import 'kit_header.dart';
import 'kit_header_frost.dart';

/// 页面骨架：统一承载 [KitHeader] + 可滚动内容，全站同一套滚动规则。
///
/// 为什么需要它：[KitHeader] 自己不知道页面滚到了哪里，旧实现每页各写一份
/// `_scrolled` + `NotificationListener` + `Stack` + `ScrollEdgeEffect`，规则不一
/// （阈值 8/12/16 各不相同、有的页面内容还被顶栏截断）。这里统一：
///
/// - **iOS 26**：内容铺满全屏（含状态栏与栏下），顶栏浮在内容之上；未滚动时
///   顶栏**透明**（只有玻璃圆钮），滚动超过 [kKitHeaderScrollThreshold] 后整条
///   切换为**磨砂玻璃 + 底缘分隔线**，内容从栏下穿过时隐约可见；回顶到
///   [kKitHeaderScrollResetThreshold] 以内再切回透明（滞回，边缘不抖）。
/// - **其它主题**：保持原纵向布局（64pt 实色顶栏占位 + 内容在下），不回退。
///
/// 给内容注入的顶部内边距：iOS 26 为 `系统安全区 + 栏高(+大标题高度)`，
/// 其它主题为 0（页头已占位）。页面在 [bodyBuilder] 里直接用
/// `MediaQuery.paddingOf(context).top` 作顶部留白即可 —— 内容初始位置自动落在
/// 页头下方，滚动时又能穿过玻璃栏下方。
///
/// 用法：
/// ```dart
/// KitHeaderScaffold(
///   header: KitHeader(title: '组件目录', largeTitle: true, menu: ...),
///   bodyBuilder: (context) => ListView(
///     padding: themedInsets(
///       context,
///       EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 4, 16, 24),
///     ),
///     children: [...],
///   ),
/// )
/// ```
class KitHeaderScaffold extends StatefulWidget {
  const KitHeaderScaffold({
    super.key,
    required this.header,
    required this.bodyBuilder,
  });

  /// 页头配置（[KitHeader] 实例；`largeTitle` 决定是否展示 34pt 可收起大标题）。
  final KitHeader header;

  /// 页面主体；拿到的 `context` 已在注入后的 `MediaQuery` 之下。
  final WidgetBuilder bodyBuilder;

  @override
  State<KitHeaderScaffold> createState() => _KitHeaderScaffoldState();
}

class _KitHeaderScaffoldState extends State<KitHeaderScaffold> {
  bool _scrolled = false;

  bool _onScrollNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;
    final pixels = metrics.pixels.isFinite ? metrics.pixels : 0.0;
    var nextScrolled = _scrolled;
    if (!nextScrolled && pixels > kKitHeaderScrollThreshold) {
      nextScrolled = true;
    }
    if (nextScrolled && pixels <= kKitHeaderScrollResetThreshold) {
      nextScrolled = false;
    }
    if (nextScrolled != _scrolled) {
      setState(() => _scrolled = nextScrolled);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final header = widget.header;
    final bodyBuilder = widget.bodyBuilder;

    if (tokens.themeStyle != ThemeStyle.ios26) {
      // 非 iOS 26：页头在流内占位（实色顶栏），内容区域去掉顶部安全区
      // （状态栏已被页头 SafeArea 消化），与旧 Column 布局逐像素一致。
      return Column(
        children: [
          header,
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: Builder(builder: bodyBuilder),
            ),
          ),
        ],
      );
    }

    final mq = MediaQuery.of(context);
    final large = header.largeTitle && header.title.isNotEmpty;
    final headerExtent =
        kKitHeaderBarHeight + (large ? kKitHeaderLargeTitleExtent : 0.0);
    final topPadding = mq.padding.top + headerExtent;

    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: MediaQuery(
              data: mq.copyWith(padding: mq.padding.copyWith(top: topPadding)),
              child: Builder(builder: bodyBuilder),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: KitHeaderScrollScope(scrolled: _scrolled, child: header),
        ),
      ],
    );
  }
}
