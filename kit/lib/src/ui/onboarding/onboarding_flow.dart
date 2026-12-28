import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import '../components/buttons.dart';

/// 引导里的一页内容。
///
/// 只有文案 + 一个图标：底座不塞插画资源，app 想用小图标/emoji/自绘都行 —— 传
/// 一个 [IconData] 就够，风格跟着主题走。真的要自定义插画，给 [illustration] 传
/// 任意 widget 覆盖图标区。
class OnboardingPage {
  const OnboardingPage({
    required this.icon,
    required this.title,
    required this.body,
    this.illustration,
    this.tintColor,
  });

  /// 默认插画区的图标（[illustration] 为 null 时用）。
  final IconData icon;

  final String title;
  final String body;

  /// 自定义插画区；给了就完全替代图标（含底色圆）。
  final Widget? illustration;

  /// 图标区着色，默认取主题 primary。
  final Color? tintColor;
}

/// iOS 风格首次启动引导 —— 全屏、左右滑翻页、底部圆点 + 主按钮、右上「跳过」。
///
/// 结构跟系统应用一致：
/// - 右上「跳过」（[onSkip] 为空时不渲染）
/// - 中间 [PageView]：图标区 + 标题 + 正文，可左右滑
/// - 底部：横向圆点（当前页拉长）+「继续 / 开始使用」
///
/// 本组件是**纯展示**：什么时候弹、看没看过、看完写盘，全由调用方的 Gate 决定
/// （见 demo 的 `OnboardingGate`）。这样「引导流程」和「启动策略」能各自单测。
///
/// 主题 token 化：底色走 surface、图标走 primary、圆点走 primary/outlineVariant、
/// 圆角走 [themedCircleShape]（Swiss/EInk 下自动变直角）。减动效时翻页无动画。
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.pages,
    required this.onFinish,
    this.onSkip,
    this.showDots = true,
  });

  final List<OnboardingPage> pages;

  /// 走完最后一页（点了「开始使用」）。
  final VoidCallback onFinish;

  /// 点「跳过」。传 null 就不显示跳过按钮（强制看完的场景）。
  final VoidCallback? onSkip;

  /// 底部圆点开关，默认开。单页引导给了也只显示一个点，可关掉。
  final bool showDots;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late final PageController _controller = PageController();
  int _current = 0;

  @override
  void initState() {
    super.initState();
    assert(widget.pages.isNotEmpty, '引导至少要给一页');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _current == widget.pages.length - 1;

  void _onPageChanged(int page) => setState(() => _current = page);

  void _next() {
    if (_isLast) {
      widget.onFinish();
      return;
    }
    final next = _current + 1;
    // 翻页是位移类动画：禁位移 / 禁动画时直接跳页。
    if (!motionAllowsTransform(context)) {
      _controller.jumpToPage(next);
    } else {
      _controller.animateToPage(
        next,
        duration: ios26MotionDuration(
          context,
          Ios26Motion.standard,
          fallback: M3Motion.medium2,
        ),
        curve: motionCurve(context, M3Motion.emphasizedDecelerate),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Scaffold(
      backgroundColor: ios26
          ? tokens.extras.background
          : tokens.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            // 跳过：右上角，跟主按钮对齐同一条水平内边距。
            Align(
              alignment: Alignment.topRight,
              child: widget.onSkip == null
                  ? SizedBox(height: themedSpace(context, 48))
                  : Padding(
                      padding: themedInsets(
                        context,
                        const EdgeInsets.only(right: 12),
                      ),
                      child: TextActionButton(
                        text: s.onboardingSkip,
                        onPressed: widget.onSkip,
                      ),
                    ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: _onPageChanged,
                itemCount: widget.pages.length,
                itemBuilder: (context, index) =>
                    _OnboardingPageView(page: widget.pages[index]),
              ),
            ),
            if (widget.showDots && widget.pages.length > 1)
              _OnboardingDots(count: widget.pages.length, current: _current),
            SizedBox(height: themedSpace(context, 24)),
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(horizontal: 24),
              ),
              child: PrimaryButton(
                text: _isLast ? s.onboardingGetStarted : s.onboardingContinue,
                onPressed: _next,
                expand: true,
              ),
            ),
            SizedBox(height: themedSpace(context, 24)),
          ],
        ),
      ),
    );
  }
}

/// 单页内容：图标区 + 标题 + 正文。
class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page});

  final OnboardingPage page;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final tint = page.tintColor ?? tokens.colorScheme.primary;
    // 深色底淡填充要亮一点才看得出「有块底色」——跟空态一个算法。
    final fillAlpha = tokens.isDark ? 0.15 : 0.08;
    final iconAlpha = tokens.isDark ? 0.85 : 0.7;

    return Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 32),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: themedCrossAxisAlignment(
          context,
          CrossAxisAlignment.center,
        ),
        children: [
          SizedBox(
            width: 140,
            height: 140,
            child:
                page.illustration ??
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tint.withValues(alpha: fillAlpha),
                          borderRadius: themedCircleShape(context),
                        ),
                      ),
                    ),
                    Icon(
                      themedIcon(context, page.icon),
                      size: 56,
                      color: tint.withValues(alpha: iconAlpha),
                    ),
                  ],
                ),
          ),
          SizedBox(height: themedSpace(context, 40)),
          Text(
            page.title,
            style: tokens.themeStyle == ThemeStyle.ios26
                ? tokens.textTheme.displayMedium?.copyWith(
                    fontWeight: accessibleFontWeight(context, FontWeight.w700),
                  )
                : tokens.textTheme.headlineSmall,
            textAlign: themedTextAlign(context, TextAlign.center),
          ),
          SizedBox(height: themedSpace(context, 16)),
          Text(
            page.body,
            style:
                (tokens.themeStyle == ThemeStyle.ios26
                        ? tokens.textTheme.bodyLarge
                        : tokens.textTheme.bodyMedium)
                    ?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                      fontWeight: accessibleFontWeight(context, FontWeight.w400),
                    ),
            textAlign: themedTextAlign(context, TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// 横向分页圆点：当前页拉长成胶囊，其余是圆点。
///
/// 仓库里已有的 [PageIndicator] 是**竖排**的（给全屏纵向详情页用），这里是横排，
/// 两者场景不同，所以单独一个私有组件，不混进通用组件里。
class _OnboardingDots extends StatelessWidget {
  const _OnboardingDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    // 圆点长短变化是尺寸类动画：只变色的风格与禁动画时直接到位。
    final reduced = !motionAllowsTransform(context);

    return Semantics(
      label: s.pageIndicator(current + 1, count),
      child: ExcludeSemantics(
        child: Padding(
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(vertical: 24),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) SizedBox(width: themedSpace(context, 8)),
                AnimatedContainer(
                  duration: reduced
                      ? Duration.zero
                      : ios26MotionDuration(
                          context,
                          Ios26Motion.quick,
                          fallback: const Duration(milliseconds: 200),
                        ),
                  curve: motionCurve(context, Curves.easeOut),
                  width: i == current ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == current
                        ? tokens.colorScheme.primary
                        : tokens.colorScheme.outlineVariant,
                    borderRadius: themedCircleShape(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
