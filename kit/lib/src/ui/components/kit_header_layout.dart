import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';

/// 标题与两侧按钮组的最小水平间距（pt）：避免标题文字贴到按钮上。
const double kKitHeaderTitleSideGap = 8;

/// 标题内容：可选小图标 + 单行省略标题。
class KitHeaderTitleContent extends StatelessWidget {
  const KitHeaderTitleContent({
    super.key,
    required this.title,
    required this.titleIcon,
    required this.iconSpacing,
    required this.style,
  });

  final String title;
  final Widget? titleIcon;
  final double iconSpacing;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (titleIcon != null) ...[titleIcon!, SizedBox(width: iconSpacing)],
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// 页头排版：标题居中，但左右两组按钮各占各的位置，标题被挤开而不是被盖住。
class KitHeaderLayoutDelegate extends MultiChildLayoutDelegate {
  KitHeaderLayoutDelegate({required this.textDirection});

  /// RTL 时 leading 在右、trailing 在左（图标本身由 Icon 的 matchTextDirection 镜像）。
  final TextDirection textDirection;

  @override
  void performLayout(Size size) {
    final leading = layoutChild(
      KitHeaderSlot.leading,
      BoxConstraints.loose(size),
    );
    final trailing = layoutChild(
      KitHeaderSlot.trailing,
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
    final gap = free >= kKitHeaderTitleSideGap * 2
        ? kKitHeaderTitleSideGap
        : 0.0;
    final maxTitleWidth = math.max(0.0, free - gap * 2);

    final title = layoutChild(
      KitHeaderSlot.title,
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
      KitHeaderSlot.leading,
      Offset(
        rtl ? size.width - leading.width : 0,
        (size.height - leading.height) / 2,
      ),
    );
    positionChild(
      KitHeaderSlot.title,
      Offset(x, (size.height - title.height) / 2),
    );
    positionChild(
      KitHeaderSlot.trailing,
      Offset(
        rtl ? 0 : size.width - trailing.width,
        (size.height - trailing.height) / 2,
      ),
    );
  }

  @override
  bool shouldRelayout(covariant KitHeaderLayoutDelegate oldDelegate) =>
      textDirection != oldDelegate.textDirection;
}

/// 页头三个位置的 id。
enum KitHeaderSlot { leading, title, trailing }

String truncateHeaderTitle(String title, int? maxChars) {
  if (maxChars == null || maxChars <= 0) return title;
  final runes = title.runes.toList();
  if (runes.length <= maxChars) return title;
  return '${String.fromCharCodes(runes.take(maxChars))}…';
}

/// 顶栏 prominent 主按钮（HIG：每栏最多一个、放 trailing、用背景染色强调）。
class KitHeaderProminentAction extends StatelessWidget {
  const KitHeaderProminentAction({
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
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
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
