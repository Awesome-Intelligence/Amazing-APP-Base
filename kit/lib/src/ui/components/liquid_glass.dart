import 'dart:math' as math;
import 'dart:ui' show BlurStyle, ImageFilter, MaskFilter;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_theme.dart'
    show
        KitTheme,
        LiquidGlassTintLevel,
        glassTintLevelOf,
        reduceBrightnessOf,
        reduceTransparencyOf;
import '../../theme/motion.dart';

/// Liquid Glass 的两种官方变体（HIG Materials）。
enum LiquidGlassVariant {
  /// `regular`（默认）：模糊并调节亮度/染色以保证文字与符号易读性。
  /// 导航栏、标签栏、工具栏、弹窗、popover、常规按钮都应用这一档。
  regular,

  /// `clear`：高透低模糊，**只**适合浮在照片/视频等视觉丰富背景上的组件。
  /// 按 HIG 规定，clear 玻璃在亮背景上需要叠一层 **35% 暗层**保证前景可读。
  clear,
}

/// 标记「当前子树已在玻璃内部」的作用域，用于阻止 glass-on-glass。
class _LiquidGlassScope extends InheritedWidget {
  const _LiquidGlassScope({required super.child});

  @override
  bool updateShouldNotify(_LiquidGlassScope oldWidget) => false;
}

/// iOS 26 Liquid Glass（液态玻璃）容器 —— **只用于浮在内容之上的功能层**。
///
/// 苹果 HIG 的硬规矩：
/// 1. 玻璃属于功能层（导航/工具栏、标签栏、浮动按钮、菜单、弹窗），**不要**用在
///    列表行、普通内容卡片或静态徽章上；
/// 2. **严禁 glass on glass**：当子树已在另一块 `LiquidGlass` 内部时，本组件会自动
///    降级为填充/vibrancy 材质（去掉二次模糊与折射边，只保留圆角、按压态与语义）；
/// 3. 无障碍回退：开启「降低透明度」（`KitTheme.reduceTransparency`）或系统
///    「增强对比度」（`MediaQuery.highContrast`）时，玻璃切换为高不透明度实色底 +
///    清晰描边并跳过 `BackdropFilter`；「减少明亮效果」（iOS 26.4+）收敛镜面高光与
///    按压闪亮，「减少动态效果」开启时关闭缩放形变；
/// 4. iOS 27 设计演进：更有效漫射下层复杂内容、加深的边缘效果与更明亮的镜面高光，
///    并通过 `KitTheme.glassTintLevel` 对接系统「超透明 ↔ 完全着色」滑块。
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.variant = LiquidGlassVariant.regular,
    this.blurSigma,
    this.tint,
    this.tintOpacity,
    this.padding,
    this.margin,
    this.onTap,
    this.semanticLabel,
    this.enabled = true,
    this.shadow = false,
    this.reduceTransparency,
    this.dimmingOpacity,
  });

  final Widget child;

  /// 圆角：胶囊按钮传 `KitShapes.pill` 或 `BorderRadius.circular(高度一半)`。
  final BorderRadius borderRadius;

  /// 玻璃变体，默认 [LiquidGlassVariant.regular]。
  final LiquidGlassVariant variant;

  /// 背景模糊半径；null 时 regular 用 24、clear 用 18。
  final double? blurSigma;

  /// 染色；null = 中性玻璃（浅底白玻璃、深底深灰玻璃）。
  final Color? tint;

  /// 染色不透明度；不传时 regular 中性玻璃用 0.30（浅）/ 0.22（深），
  /// 有色玻璃用 0.80；clear 中性玻璃用更低的 0.06~0.10。
  final double? tintOpacity;

  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  /// 无障碍标签（传给外层 `Semantics`，纯图标玻璃按钮务必传）。
  final String? semanticLabel;

  /// 是否可用；为 false 时不响应点击与按压形变，并加禁用语义。
  final bool enabled;

  /// 是否画极淡的大弥散环境投影（仅用于悬浮 chrome，如底栏/顶栏玻璃钮/浮动输入条）。
  final bool shadow;

  /// 显式指定是否启用「降低透明度」回退；null 时读 `KitTheme.reduceTransparency`
  /// 与系统 `MediaQuery.highContrast`。
  final bool? reduceTransparency;

  /// clear 变体的暗层不透明度（HIG 规定亮背景上 35%）；null 时 clear 且无色染色取 0.35，
  /// 传 0 可关闭（仅限确认背景始终偏暗的场景）。
  final double? dimmingOpacity;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final options = KitTheme.optionsOf(context);
    final isDark = tokens.isDark;
    final hasTint = tint != null;
    final isClear = variant == LiquidGlassVariant.clear;
    // 圆角开关关闭时，玻璃外轮廓也一起改直角。
    final radius = options.roundedCorners ? borderRadius : BorderRadius.zero;
    // 主题配置关掉玻璃时，走与「降低透明度」相同的不透明实色回退。
    final forceSolid = !options.glassEffects;

    final reduceTransparency = forceSolid
        ? true
        : (this.reduceTransparency ?? reduceTransparencyOf(context));
    final reduceBrightness = reduceBrightnessOf(context);
    final tintLevel = glassTintLevelOf(context);
    // 严禁 glass on glass：已在玻璃内部时，改用普通填充材质（HIG Materials）。
    final insideGlass =
        context.dependOnInheritedWidgetOfExactType<_LiquidGlassScope>() != null;

    final defaultAlpha = isClear
        ? (hasTint ? 0.42 : (isDark ? 0.10 : 0.06))
        : (hasTint ? 0.80 : (isDark ? 0.26 : 0.34));
    final baseColor = tint ?? (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    // iOS 27「Liquid Glass 外观」滑块：在超透明（clear）与完全着色（tinted）之间
    // 统一缩放所有玻璃的染色强度，App 只需在系统设置里读一次偏好传给 KitTheme。
    final levelAlphaFactor = switch (tintLevel) {
      LiquidGlassTintLevel.clear => 0.72,
      LiquidGlassTintLevel.regular => 1.0,
      LiquidGlassTintLevel.tinted => 1.35,
    };
    var rawAlpha = (tintOpacity ?? defaultAlpha) * levelAlphaFactor;
    if (tintLevel == LiquidGlassTintLevel.tinted) {
      rawAlpha = rawAlpha.clamp(0.55, 1.0);
    }
    final alpha = rawAlpha.clamp(0.0, 1.0);

    // iOS 27 增强了玻璃对下层复杂内容的漫射（更强饱和重映射 + 更柔的模糊）。
    final levelBlurFactor = switch (tintLevel) {
      LiquidGlassTintLevel.clear => 0.85,
      LiquidGlassTintLevel.regular => 1.0,
      LiquidGlassTintLevel.tinted => 1.15,
    };
    final blur = (blurSigma ?? (isClear ? 22.0 : 28.0)) * levelBlurFactor;
    final dimming = isClear ? (dimmingOpacity ?? (hasTint ? 0.0 : 0.35)) : 0.0;

    Widget contentBox({required bool drawRim}) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          // 内部填充统一由 _buildSolidBody 画一层，避免叠两层 alpha 把浅色压灰。
          border: insideGlass
              ? Border.all(
                  color: hasTint
                      ? Colors.white.withValues(alpha: 0.22)
                      : (isDark
                            ? Colors.white.withValues(alpha: 0.16)
                            : Colors.black.withValues(alpha: 0.10)),
                  width: 0.8,
                )
              : null,
          boxShadow: shadow && !reduceTransparency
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
          borderRadius: radius,
          child: insideGlass || reduceTransparency
              ? _buildSolidBody(
                  isDark: isDark,
                  baseColor: baseColor,
                  alpha: alpha,
                  hasTint: hasTint,
                  reduceTransparency: reduceTransparency,
                  reduceBrightness: reduceBrightness,
                  tintLevel: tintLevel,
                  drawRim: drawRim,
                  insideGlass: insideGlass,
                  radius: radius,
                )
              : _buildGlassBody(
                  isDark: isDark,
                  isClear: isClear,
                  blur: blur,
                  fillColor: baseColor.withValues(alpha: alpha),
                  alpha: alpha,
                  hasTint: hasTint,
                  drawRim: drawRim,
                  dimming: dimming,
                  reduceBrightness: reduceBrightness,
                  tintLevel: tintLevel,
                  radius: radius,
                ),
        ),
      );
    }

    Widget result = Padding(
      padding: margin ?? EdgeInsets.zero,
      child: contentBox(drawRim: !insideGlass),
    );

    if (onTap != null) {
      result = _GlassPressable(
        onTap: enabled ? onTap : null,
        semanticLabel: semanticLabel,
        enabled: enabled,
        borderRadius: radius,
        child: result,
      );
    } else if (semanticLabel != null) {
      result = Semantics(label: semanticLabel, child: result);
    }

    if (insideGlass) return result;
    // 标记子树进入玻璃内部，子级玻璃自动降级，杜绝玻璃叠玻璃。
    return _LiquidGlassScope(child: result);
  }

  Widget _buildSolidBody({
    required bool isDark,
    required Color baseColor,
    required double alpha,
    required bool hasTint,
    required bool reduceTransparency,
    required bool reduceBrightness,
    required LiquidGlassTintLevel tintLevel,
    required bool drawRim,
    required bool insideGlass,
    required BorderRadius radius,
  }) {
    // 降低透明度回退：完全实色（alpha 1.0）——HIG 要求开启 Reduce Transparency 后
    // 不再透出底层内容，玻璃改标准不透明材质；有色玻璃仍保留染色但同样不透明。
    final bodyColor = (reduceTransparency && !insideGlass)
        ? (hasTint
                  ? baseColor
                  : (isDark ? const Color(0xFF2C2C2E) : Colors.white))
              .withValues(alpha: 1.0)
        : (insideGlass && !hasTint)
        ? (isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0x1A767680))
        : baseColor.withValues(alpha: alpha);

    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: bodyColor)),
        Padding(
          padding: padding ?? EdgeInsets.zero,
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1,
            heightFactor: 1,
            child: child,
          ),
        ),
        if (drawRim)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _GlassRimPainter(
                  borderRadius: radius,
                  isDark: isDark,
                  hasTint: hasTint,
                  highContrastBorder: reduceTransparency,
                  reduceBrightness: reduceBrightness,
                  tintLevel: tintLevel,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGlassBody({
    required bool isDark,
    required bool isClear,
    required double blur,
    required Color fillColor,
    required double alpha,
    required bool hasTint,
    required bool drawRim,
    required double dimming,
    required bool reduceBrightness,
    required LiquidGlassTintLevel tintLevel,
    required BorderRadius radius,
  }) {
    return BackdropFilter(
      filter: ImageFilter.compose(
        // iOS 27：更强的色彩饱和重映射，让玻璃下方的复杂内容被有效漫射而非直接透出。
        outer: ColorFilter.saturation(isClear ? 1.35 : (isDark ? 1.9 : 2.3)),
        inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: fillColor)),
          // clear 变体在亮背景上的 35% 暗层（HIG 明确数值），让上方白色符号/文字可读。
          if (dimming > 0)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: dimming.clamp(0.0, 1.0)),
              ),
            ),
          Padding(
            padding: padding ?? EdgeInsets.zero,
            // widthFactor/heightFactor = 1：约束宽松时收缩包裹 child，紧凑时填满父宽。
            child: Align(
              alignment: Alignment.center,
              widthFactor: 1,
              heightFactor: 1,
              child: child,
            ),
          ),
          if (drawRim)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _GlassRimPainter(
                    borderRadius: radius,
                    isDark: isDark,
                    hasTint: hasTint,
                    fillAlpha: alpha,
                    reduceBrightness: reduceBrightness,
                    tintLevel: tintLevel,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 按压回弹 + 键盘焦点/激活 + 语义 —— HIG 要求所有自定义按钮必须有按压状态。
class _GlassPressable extends StatefulWidget {
  const _GlassPressable({
    required this.onTap,
    required this.child,
    this.semanticLabel,
    required this.enabled,
    required this.borderRadius,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String? semanticLabel;
  final bool enabled;
  final BorderRadius borderRadius;

  @override
  State<_GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<_GlassPressable> {
  bool _pressed = false;
  bool _focused = false;

  bool get _canTap => widget.onTap != null && widget.enabled;

  void _setPressed(bool v) {
    if (_pressed == v || !_canTap) return;
    setState(() => _pressed = v);
  }

  void _triggerTap() {
    if (_canTap) widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final isIos26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;
    final allowsTransform = motionAllowsTransform(context);
    // iOS 26.4「减少明亮效果」与系统减动效下，按压不再产生亮度闪动/缩放。
    final quietPress = reduceBrightnessOf(context) || motionDisabled(context);
    final scale = _pressed && allowsTransform && !quietPress
        ? (isIos26 ? 0.97 : 0.96)
        : 1.0;
    // HIG「Meet Liquid Glass」：玻璃通过折射/透射变化响应交互，不是整体 alpha 变淡；
    // iOS 26 下按压只做跟手轻缩放，光学完整性由材质自身的高光维持。
    final dim = !isIos26 && _pressed && !quietPress ? 0.94 : 1.0;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      onTap: _canTap ? _triggerTap : null,
      child: FocusableActionDetector(
        enabled: _canTap,
        onFocusChange: (v) => setState(() => _focused = v),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _triggerTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _canTap ? widget.onTap : null,
          onTapDown: _canTap ? (_) => _setPressed(true) : null,
          onTapUp: _canTap ? (_) => _setPressed(false) : null,
          onTapCancel: _canTap ? () => _setPressed(false) : null,
          child: AnimatedScale(
            scale: scale,
            duration: ios26MotionDuration(
              context,
              Ios26Motion.press,
              fallback: const Duration(milliseconds: 200),
            ),
            curve: ios26Spring(
              context,
              Curves.easeOutCubic,
              spring: Ios26Motion.interactive,
            ),
            child: AnimatedOpacity(
              opacity: dim,
              duration: ios26MotionDuration(
                context,
                Ios26Motion.press,
                fallback: const Duration(milliseconds: 120),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius,
                  border: _focused
                      ? Border.all(
                          color: KitTheme.of(context).colorScheme.primary,
                          width: 2,
                        )
                      : null,
                ),
                // HIG Buttons / Accessibility：可点击控件至少 44×44pt 热区，
                // 视觉胶囊可以更小，但外层必须保底，避免小玻璃钮误触。
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 镜面折射边 —— iOS 27 加深的边缘效果 + 更明亮的镜面高光 + 底部透镜聚光，
/// 内部仍无老式白色渐变；「减少明亮效果」开启时收敛高光。
class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter({
    required this.borderRadius,
    required this.isDark,
    required this.hasTint,
    this.fillAlpha = 0.54,
    this.highContrastBorder = false,
    this.reduceBrightness = false,
    this.tintLevel = LiquidGlassTintLevel.regular,
  });

  final BorderRadius borderRadius;
  final bool isDark;
  final bool hasTint;
  final double fillAlpha;
  final bool highContrastBorder;
  final bool reduceBrightness;
  final LiquidGlassTintLevel tintLevel;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outerRrect = borderRadius.toRRect(rect);

    if (highContrastBorder) {
      final crisp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.85)
            : Colors.black.withValues(alpha: 0.72);
      canvas.drawRRect(outerRrect.deflate(0.7), crisp);
      return;
    }

    // iOS 27：加深外缘，让玻璃在复杂内容上仍有明确的视觉分离。
    final outerHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = hasTint
          ? Colors.white.withValues(alpha: isDark ? 0.20 : 0.32)
          : Colors.black.withValues(alpha: isDark ? 0.34 : 0.17);
    canvas.drawRRect(outerRrect.deflate(0.45), outerHairline);

    final inner = borderRadius.toRRect(rect).deflate(0.85);
    // iOS 27：镜面高光更明亮；完全着色档略收敛，减少明亮效果时大幅压低。
    final brightnessFactor = reduceBrightness
        ? 0.45
        : (tintLevel == LiquidGlassTintLevel.tinted ? 0.88 : 1.0);
    final peak =
        (hasTint ? (isDark ? 0.56 : 0.80) : (isDark ? 0.34 : 0.92)) *
        brightnessFactor;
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
          Colors.white.withValues(alpha: peak * 0.72),
          Colors.white.withValues(alpha: peak * 0.32),
          Colors.white.withValues(alpha: peak * 0.45),
        ],
        stops: const [0, 0.12, 0.3, 0.5, 0.68, 0.88, 1],
      ).createShader(rect);
    canvas.drawRRect(inner, rim);

    // 底部加深暗边（iOS 27 层次感），只在非减少明亮效果时绘制。
    if (!reduceBrightness) {
      final depth = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.28 : 0.12),
          ],
          stops: const [0.45, 1],
        ).createShader(rect);
      canvas.drawRRect(inner.deflate(0.6), depth);
    }

    final innerGlowAlpha =
        (hasTint ? (isDark ? 0.12 : 0.24) : (isDark ? 0.08 : 0.28)) *
        brightnessFactor;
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

    // 克制的棱镜色散（只在中性浅玻璃边缘一点色温偏移，不抢内容）。
    if (!hasTint && !isDark) {
      final chroma = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF5AC8FA).withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0),
            const Color(0xFFFF7AB2).withValues(alpha: 0.09),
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
      oldDelegate.fillAlpha != fillAlpha ||
      oldDelegate.highContrastBorder != highContrastBorder ||
      oldDelegate.reduceBrightness != reduceBrightness ||
      oldDelegate.tintLevel != tintLevel;
}

/// iOS 26 底层背景画布。
///
/// 原生 iOS 26 的底色是干净的 `#F2F2F7`（浅）/ 纯黑（深），玻璃浮在干净底色与
/// 彩色内容上。这里用接近系统底色的微冷灰渐变 + 低饱和环境柔光，让玻璃圆钮/胶囊
/// 有内容可折射、不会消失在纯白里，又不会把整页染成彩色皮肤。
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
    // 主题配置关掉流光壁纸时回退到主题纯底色（内容层不透明，可读性不变）。
    if (!KitTheme.optionsOf(context).glassBackdrop) {
      return Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(color: tokens.extras.background),
          ),
          child,
        ],
      );
    }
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
