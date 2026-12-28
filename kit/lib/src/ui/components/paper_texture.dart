import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// 电子纸底纹 —— 整页铺一层细网点，模拟墨水屏的抖动网点。
///
/// 和 [VibrancyBackdrop] 一样是**可选组件**（tokens 表达不了纹理）：app 自己在
/// E-Ink 风格下把它垫在页面最底层，页面底色透明。
///
/// 网点不拦手势（`IgnorePointer`），也不会重绘 —— 包在 `RepaintBoundary` 里，
/// 页面内容滚动时底纹不会跟着重画。
class PaperTexture extends StatelessWidget {
  const PaperTexture({
    super.key,
    required this.child,
    this.spacing = 6,
    this.dotSize = 1.2,
    this.opacity = 0.08,
  });

  /// 盖在底纹上面的内容（一般是整页内容）。
  final Widget child;

  /// 网点间距（逻辑像素）。
  final double spacing;

  /// 网点直径。
  final double dotSize;

  /// 网点不透明度 —— 墨色的 8% 左右是「看得出纹理但不抢内容」。
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (!KitTheme.optionsOf(context).paperTexture) return child;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _DotPainter(
                    spacing: spacing,
                    dotSize: dotSize,
                    color: tokens.colorScheme.onSurface.withValues(
                      alpha: opacity,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.spacing,
    required this.dotSize,
    required this.color,
  });

  final double spacing;
  final double dotSize;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = dotSize
      ..strokeCap = StrokeCap.round;
    final points = <Offset>[];
    for (var y = 0.0; y < size.height; y += spacing) {
      for (var x = 0.0; x < size.width; x += spacing) {
        points.add(Offset(x, y));
      }
    }
    canvas.drawPoints(PointMode.points, points, paint);
  }

  @override
  bool shouldRepaint(covariant _DotPainter oldDelegate) =>
      oldDelegate.spacing != spacing ||
      oldDelegate.dotSize != dotSize ||
      oldDelegate.color != color;
}
