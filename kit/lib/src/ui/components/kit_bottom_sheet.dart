import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// 底部半屏浮层统一封装（标注提问 / 追问 / 轻量选择等「不离开当前页」的场景）。
///
/// 之前下游各自 `showModalBottomSheet` 手拼：圆角、把手、安全区、键盘避让、
/// 最大宽度、半透明遮罩各处不一致，还要打 `ui:allow-raw` 豁免。这里统一口径：
/// - 顶部圆角 24 + 可关的拖拽把手（HIG Sheets / Grabber）；
/// - 内容区实底（`colorScheme.surface`，不用半透明 `surfaceVariant`，避免透出
///   下方输入栏）、最大宽 560、最大高按可用高度（屏高 − 键盘 − 顶部安全区）
///   与 `maxHeightFactor` 取小，内容超出时内部滚动；
/// - 键盘弹起时贴着键盘上沿（`viewInsets.bottom` 让位），底部 `SafeArea` 避开
///   Home 指示条；
/// - 遮罩用极轻的半透明底（`scrim` 12%），不把背后原文压暗；
/// - [onHeightChanged] 上报「浮层实际高度 + 键盘高度」（底部被遮住的总高度），
///   供调用方把关键内容滚到可见区居中。
class KitBottomSheet {
  const KitBottomSheet._();

  /// 弹出半屏浮层；`builder` 的返回值作为浮层内容（不需要自己包 Material /
  /// SafeArea / 滚动容器）。点遮罩或下滑关闭时返回 `null`。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    ValueChanged<double>? onHeightChanged,
    double maxWidth = 560,
    double maxHeightFactor = 0.62,
    double minHeight = 180,
    bool showHandle = true,
    bool isDismissible = true,
    bool enableDrag = true,
    EdgeInsetsGeometry contentPadding = const EdgeInsets.fromLTRB(
      16,
      10,
      16,
      10,
    ),
  }) {
    final tokens = KitTheme.of(context);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      // 浮层自己画实底与圆角：弹窗壳透明，只留遮罩颜色。
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: tokens.colorScheme.scrim.withValues(alpha: 0.12),
      builder: (sheetContext) => _KitBottomSheetFrame(
        maxWidth: maxWidth,
        maxHeightFactor: maxHeightFactor,
        minHeight: minHeight,
        showHandle: showHandle,
        contentPadding: contentPadding,
        onHeightChanged: onHeightChanged,
        child: Builder(builder: builder),
      ),
    );
  }
}

class _KitBottomSheetFrame extends StatefulWidget {
  const _KitBottomSheetFrame({
    required this.maxWidth,
    required this.maxHeightFactor,
    required this.minHeight,
    required this.showHandle,
    required this.contentPadding,
    required this.onHeightChanged,
    required this.child,
  });

  final double maxWidth;
  final double maxHeightFactor;
  final double minHeight;
  final bool showHandle;
  final EdgeInsetsGeometry contentPadding;
  final ValueChanged<double>? onHeightChanged;
  final Widget child;

  @override
  State<_KitBottomSheetFrame> createState() => _KitBottomSheetFrameState();
}

class _KitBottomSheetFrameState extends State<_KitBottomSheetFrame> {
  final GlobalKey _sheetKey = GlobalKey();
  double? _lastHeight;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final available = media.size.height - keyboard - media.padding.top;
    final maxHeight = math.max(
      widget.minHeight,
      math.min(media.size.height * widget.maxHeightFactor, available - 8),
    );
    _reportHeight();
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.maxWidth,
              maxHeight: maxHeight,
            ),
            child: Material(
              key: _sheetKey,
              // 浮层必须是实底（surfaceVariant 是半透明填充色，会透出下方内容）。
              color: tokens.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.showHandle)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 2),
                        child: Center(
                          child: Container(
                            key: const ValueKey('kit_bottom_sheet_handle'),
                            width: 36,
                            height: 5,
                            decoration: BoxDecoration(
                              color: tokens.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: themedInsets(context, widget.contentPadding),
                        child: widget.child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _reportHeight() {
    final callback = widget.onHeightChanged;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _sheetKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      // 浮层高度 + 键盘高度 = 屏幕底部被遮住的总高度（页面侧据此居中关键内容）。
      final keyboard = MediaQuery.maybeOf(context)?.viewInsets.bottom ?? 0;
      final total = box.size.height + keyboard;
      if (_lastHeight != null && (_lastHeight! - total).abs() < 1) return;
      _lastHeight = total;
      callback(total);
    });
  }
}
