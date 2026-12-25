import 'dart:math' as math;
import 'dart:ui' show BlurStyle, ImageFilter, MaskFilter;

import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';

/// iOS 26 Liquid Glass（液态玻璃）容器 —— **只用于功能浮层**。
///
/// 苹果官方 HIG 与《Adopting Liquid Glass》的硬规矩：玻璃属于浮在内容之上的
/// 交互层（标签栏、导航/工具栏、悬浮按钮、弹层、开关/滑块），**不要**拿玻璃去做
/// 列表行和普通内容卡片（玻璃叠玻璃会让折射变噪点、文字对比度下降）。
/// 底座里按钮 / 底栏 / 页头 / 弹窗 / 开关在 `ThemeStyle.ios26` 下自动走这里；
/// 业务自己想加悬浮玻璃按钮或浮动工具条，也可以直接包一层 `LiquidGlass`。
///
/// 光学结构（对照官方 `materials-ios-liquid-glass` 参考图）：
/// - 实时背景模糊 + 饱和度增益（让背后的颜色自然透进来，而不是盖一层奶白）；
/// - 平坦的均匀半透明染色（**无**老式 Aqua 顶部白色渐变水亮层）；
/// - 极细（1pt）的镜面折射边：左上高光弧 + 底部折射回光，**无**粗发光白圈；
/// - 默认无深灰投影板；`shadow: true` 时只给一道大而柔和的弥散环境投影。
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.blurSigma = 24,
    this.tint,
    this.tintOpacity,
    this.padding,
    this.margin,
    this.onTap,
    this.shadow = false,
  });

  final Widget child;

  /// 圆角：胶囊按钮传 `KitShapes.pill` 或 `BorderRadius.circular(高度一半)`。
  final BorderRadius borderRadius;

  /// 背景模糊半径（regular 玻璃 24~28 较接近系统质感）。
  final double blurSigma;

  /// 染色；null = 中性玻璃（浅色白玻璃、深色深灰玻璃）。
  final Color? tint;

  /// 染色不透明度；不传时中性玻璃用 0.54（浅）/ 0.30（深），有色玻璃用 0.92。
  final double? tintOpacity;

  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  /// 是否画极淡的大弥散环境投影（仅用于悬浮 chrome，如底栏/顶栏玻璃钮/浮动输入条）。
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final isDark = tokens.isDark;
    final hasTint = tint != null;

    final baseColor = tint ?? (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final alpha = tintOpacity ?? (hasTint ? 0.80 : (isDark ? 0.22 : 0.30));
    final fillColor = baseColor.withValues(alpha: alpha.clamp(0.0, 1.0));

    Widget glass = Padding(
      padding: margin ?? EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          // shadow: true 时只给一道极淡的大弥散环境投影（把悬浮玻璃托离背景，
          // 不形成灰底托）；默认 shadow: false 保持无投影纯折射边。
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.09),
                    blurRadius: 26,
                    spreadRadius: -4,
                    offset: const Offset(0, 10),
                  ),
                ]
              : const [],
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ImageFilter.compose(
              outer: ColorFilter.saturation(isDark ? 1.6 : 1.95),
              inner: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            ),
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: fillColor)),
                Padding(
                  padding: padding ?? EdgeInsets.zero,
                  // widthFactor/heightFactor = 1：约束宽松时收缩包裹 child（避免
                  // Center/Align 把按钮撑满整行），约束紧凑时仍填满父宽（如弹窗）。
                  child: Align(
                    alignment: Alignment.center,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: child,
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GlassRimPainter(
                        borderRadius: borderRadius,
                        isDark: isDark,
                        hasTint: hasTint,
                        fillAlpha: alpha.clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (onTap != null) {
      glass = _GlassPressable(onTap: onTap, child: glass);
    }
    return glass;
  }
}

/// 按压回弹 —— Liquid Glass 被按下时轻微内缩，松手用弹簧曲线回弹。
class _GlassPressable extends StatefulWidget {
  const _GlassPressable({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<_GlassPressable> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v || widget.onTap == null) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final scale = _pressed && motionAllowsTransform(context) ? 0.96 : 1.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: scale,
        duration: motionDuration(context, const Duration(milliseconds: 220)),
        curve: motionCurve(context, Curves.easeOutCubic),
        child: widget.child,
      ),
    );
  }
}

/// 1pt 镜面折射细边 —— 对照官方参考图：边缘只有一圈干净利落的细亮边，
/// 左上最亮、底部有轻微折射反光，内部没有任何白色雾光。
class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter({
    required this.borderRadius,
    required this.isDark,
    required this.hasTint,
    this.fillAlpha = 0.54,
  });

  final BorderRadius borderRadius;
  final bool isDark;
  final bool hasTint;
  final double fillAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outerRrect = borderRadius.toRRect(rect);
    // 液态玻璃（含 .glassProminent 蓝玻璃钮）靠边缘镜面折射环与底部透镜聚光立住体积，
    // 内部填充保持均匀通透；折射边只画在边缘，不做老式 Aqua 顶部大白渐变。
    const rimScale = 1.0;

    // 极淡外轮廓线：让玻璃落在浅灰底上也有清晰边界（有色玻璃用淡白外沿）。
    final outerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = hasTint
          ? Colors.white.withValues(
              alpha: (isDark ? 0.12 : 0.20) * rimScale + 0.06,
            )
          : Colors.black.withValues(alpha: isDark ? 0.24 : 0.10);
    canvas.drawRRect(outerRrect.deflate(0.35), outerHairline);

    final inner = borderRadius.toRRect(rect).deflate(0.85);

    final peak = hasTint ? (isDark ? 0.46 : 0.68) : (isDark ? 0.26 : 0.80);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: -math.pi,
        endAngle: math.pi,
        colors: [
          Colors.white.withValues(alpha: peak * 0.45),
          Colors.white.withValues(alpha: peak),
          Colors.white.withValues(alpha: peak * 0.42),
          Colors.white.withValues(alpha: peak * 0.24),
          Colors.white.withValues(alpha: peak * 0.66),
          Colors.white.withValues(alpha: peak * 0.32),
          Colors.white.withValues(alpha: peak * 0.45),
        ],
        stops: const [0, 0.12, 0.3, 0.5, 0.68, 0.88, 1],
      ).createShader(rect);
    canvas.drawRRect(inner, rim);

    // 液态玻璃「厚玻璃边缘透镜聚光」：沿底部与右下内壁一圈柔和的折射亮带，
    // 不盖顶光、不发灰，只让边缘有弧形玻璃的体积感。
    final innerGlowAlpha = hasTint
        ? (isDark ? 0.10 : 0.20)
        : (isDark ? 0.06 : 0.26);
    final innerGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8)
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: -math.pi,
        endAngle: math.pi,
        colors: [
          Colors.white.withValues(alpha: innerGlowAlpha * 0.25),
          Colors.white.withValues(alpha: innerGlowAlpha * 0.30),
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: innerGlowAlpha),
          Colors.white.withValues(alpha: innerGlowAlpha * 0.85),
          Colors.white.withValues(alpha: innerGlowAlpha * 0.2),
          Colors.white.withValues(alpha: innerGlowAlpha * 0.25),
        ],
        stops: const [0, 0.14, 0.38, 0.58, 0.72, 0.9, 1],
      ).createShader(rect);
    canvas.drawRRect(inner, innerGlow);

    // 极轻微棱镜色散：只在中性玻璃上一点点青/暖色温偏移，几乎不可察觉。
    if (!hasTint && !isDark) {
      final chroma = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.55
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF5AC8FA).withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0),
            const Color(0xFFFF7AB2).withValues(alpha: 0.16),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect);
      canvas.drawRRect(outerRrect.deflate(0.5), chroma);
    }
  }

  @override
  bool shouldRepaint(_GlassRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.isDark != isDark ||
      oldDelegate.hasTint != hasTint ||
      oldDelegate.fillAlpha != fillAlpha;
}

/// iOS 26 底层背景画布。
///
/// 原生 iOS 26 的底色是干净的 `#F2F2F7`（浅）/ 纯黑（深），玻璃浮在干净底色与
/// 彩色内容上。这里用接近系统底色的微冷灰渐变 + 低饱和、大尺度的环境柔光，
/// 既让玻璃圆钮/胶囊有颜色可折射、不会消失在纯白里，又不会把整页染成彩色皮肤。
class LiquidGlassBackdrop extends StatelessWidget {
  const LiquidGlassBackdrop({
    super.key,
    required this.child,
    this.wallpaper,
    this.veilOpacity,
  });

  final Widget child;

  /// 自定义壁纸；不传用内置的干净 iOS 26 环境底。
  final Widget? wallpaper;

  /// 罩在背景上的主题底色薄纱不透明度。
  final double? veilOpacity;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final veil = veilOpacity ?? 0;
    return Stack(
      children: [
        Positioned.fill(child: wallpaper ?? const _Ios26Wallpaper()),
        if (veil > 0)
          Positioned.fill(
            child: ColoredBox(
              color: tokens.extras.background.withValues(alpha: veil),
            ),
          ),
        child,
      ],
    );
  }
}

class _Ios26Wallpaper extends StatelessWidget {
  const _Ios26Wallpaper();

  @override
  Widget build(BuildContext context) {
    final isDark = KitTheme.of(context).isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.20, 0.72, 1.0],
          colors: isDark
              ? const [
                  Color(0xFF0A101D),
                  Color(0xFF05070D),
                  Color(0xFF03050A),
                  Color(0xFF0A1220),
                ]
              : const [
                  Color(0xFFF3F5FC),
                  Color(0xFFF2F2F7),
                  Color(0xFFF2F2F7),
                  Color(0xFFEEF3FB),
                ],
        ),
      ),
    );
  }
}
