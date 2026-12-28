import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';

/// 断网提示条 —— 顶部一条细条，只做提示。
///
/// 本地优先：离线时所有本地功能照常可用，这条只告诉用户「为什么联网的事
/// 可能不工作」。联网恢复后 [offline] 变 false，细条自动消失。
/// 它不拦截任何手势（调用方用 `IgnorePointer` / 不覆盖操作区），也不阻塞
/// 页面里的本地操作。
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.offline});

  final bool offline;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final bg = tokens.extendedColors.warningContainer;
    final fg = tokens.extendedColors.onWarningContainer;

    return IgnorePointer(
      child: Semantics(
        // 断网状态变化需要读屏实时播报（HIG Accessibility / Live regions）。
        liveRegion: true,
        label: offline ? strings.offlineBannerMessage : null,
        child: AnimatedSwitcher(
          duration: ios26MotionDuration(
            context,
            Ios26Motion.quick,
            fallback: const Duration(milliseconds: 180),
          ),
          child: offline
              ? Material(
                  key: const ValueKey('offline-banner'),
                  color: bg,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            themedIcon(context, Icons.wifi_off_outlined),
                            size: 15,
                            color: fg,
                          ),
                          SizedBox(width: themedSpace(context, 6)),
                          Flexible(
                            child: Text(
                              strings.offlineBannerMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tokens.textTheme.bodySmall?.copyWith(
                                color: fg,
                                fontWeight: accessibleFontWeight(context, FontWeight.w500),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('online')),
        ),
      ),
    );
  }
}
