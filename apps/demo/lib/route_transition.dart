import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 路由转场时长：iOS 26 取 `Ios26Motion.standard`（320ms）；减动效时 iOS 26 保留
/// 150ms 无位移溶解；其它主题沿用 M3 `medium2`（300ms），减动效 / 禁动效风格归零。
Duration routeTransitionDuration(BuildContext context) {
  final dissolve = ios26ReducedDissolveDuration(context);
  if (dissolve > Duration.zero) return dissolve;
  return ios26MotionDuration(
    context,
    Ios26Motion.standard,
    fallback: M3Motion.medium2,
  );
}

/// 层级推进的转场。
///
/// - iOS 26：新页从右侧完整推入（不透明底衬，不从透明淡入），旧页 28% 视差后退；
///   减动效时只做 150ms 无位移溶解；
/// - 其它主题：M3 Fade + 轻微右移，旧页在退场段（前 30%）先淡出，注意力留给新内容。
///
/// 规范（`rules/COMPONENT_SPEC.md` §11.4）：底座不管路由，**app 自己写**
/// `PageRouteBuilder`；iOS 26 节奏走 `Ios26Motion`，其余走 `M3Motion`。
Widget buildRouteTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final ios26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;
  // 每页自带与外壳一致的不透明底衬：页面 Scaffold 透明是为了透出壁纸，
  // 若路由本身不铺底，新页转场的透明缝隙 / 弹簧尾段会露出旧页和旧玻璃层。
  final page = KitPageBackdrop(child: child);
  if (ios26) {
    if (ios26ReducedDissolveDuration(context) > Duration.zero) {
      return _DissolveTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: page,
      );
    }
    return _Ios26SlideTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: page,
    );
  }
  final curved = directedCurve(
    animation,
    forward: motionCurve(context, M3Motion.emphasizedDecelerate),
    reverse: M3Motion.emphasizedAccelerate,
  );
  final incoming = FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.08, 0),
        end: Offset.zero,
      ).animate(curved),
      child: page,
    ),
  );
  // 退场永远比进场快：旧页前 30%（约 90ms）淡出，不跟新页叠影。
  return _OutgoingFade(
    secondaryAnimation: secondaryAnimation,
    split: 0.3,
    curve: motionCurve(context, M3Motion.emphasizedAccelerate),
    child: incoming,
  );
}

/// iOS 26 横向推入：新页从右侧整屏滑入，旧页按 28% 视差后退。
///
/// 旧页不做透明度淡出（与系统导航栈一致，由不透明新页盖住）；新页的
/// `KitPageBackdrop` 保证新页经过的每一处都是不透明底，不会透出旧页元素。
class _Ios26SlideTransition extends StatelessWidget {
  const _Ios26SlideTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final primaryCurve = animation.status == AnimationStatus.reverse
            ? Ios26Motion.smooth.flipped
            : Ios26Motion.smooth;
        final secondaryCurve = secondaryAnimation.status == AnimationStatus.reverse
            ? Ios26Motion.smooth.flipped
            : Ios26Motion.smooth;
        final enter = primaryCurve.transform(animation.value.clamp(0.0, 1.0));
        final exit = secondaryCurve.transform(
          secondaryAnimation.value.clamp(0.0, 1.0),
        );
        // 新页从屏幕右侧滑入（+1 → 0）；被覆盖的旧页左移 28% 做视差。
        final dx = (1 - enter) - 0.28 * exit;
        return FractionalTranslation(
          translation: Offset(dx, 0),
          child: child,
        );
      },
    );
  }
}

/// 无位移溶解（iOS 26 减动效）：新页 0→1 淡入，被覆盖的旧页 1→0 淡出。
class _DissolveTransition extends StatelessWidget {
  const _DissolveTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final enter = Ios26Motion.smooth.transform(
          animation.value.clamp(0.0, 1.0),
        );
        final exit = Ios26Motion.smooth.transform(
          secondaryAnimation.value.clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: (enter * (1 - exit)).clamp(0.0, 1.0),
          child: child,
        );
      },
    );
  }
}

/// 非 iOS 26 的旧页退场：secondaryAnimation 0→[split] 间按退场曲线淡到 0。
class _OutgoingFade extends StatelessWidget {
  const _OutgoingFade({
    required this.secondaryAnimation,
    required this.split,
    required this.curve,
    required this.child,
  });

  final Animation<double> secondaryAnimation;
  final double split;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: secondaryAnimation,
      child: child,
      builder: (context, child) {
        final t = (secondaryAnimation.value / split).clamp(0.0, 1.0);
        final opacity = 1 - curve.transform(t);
        return Opacity(opacity: opacity.clamp(0.0, 1.0), child: child);
      },
    );
  }
}

/// app 自己的层级推进路由（列表 → 详情）。
Route<T> kitPageRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => PageRouteBuilder<T>(
  transitionDuration: routeTransitionDuration(context),
  reverseTransitionDuration: routeTransitionDuration(context),
  pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  transitionsBuilder: buildRouteTransition,
);
