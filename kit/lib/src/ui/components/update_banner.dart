import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/buttons.dart';

/// 应用内更新提示条 —— 非强制更新时的顶部细条。
///
/// 和 `UpdateDialog` / `UpdateRequiredPage` 的分工：
/// - 非强制更新：一条可关闭的细条，不打断当前操作；
/// - 强制更新（低于最低支持版本）：[UpdateRequiredPage] 全屏挡住。
///
/// 关闭后的冷却由调用方决定并落盘（`UpdateChecker.dismissBanner` +
/// `UpdateBannerPolicy`）—— 这个 widget 只管展示。
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({
    super.key,
    required this.latestVersion,
    required this.onUpdate,
    this.onDismiss,
    this.updateEnabled = true,
  });

  final String latestVersion;
  final VoidCallback onUpdate;

  /// 点 × 关闭；null 时不显示关闭按钮。
  final VoidCallback? onDismiss;

  /// 下载地址没配时置 false（按钮灰掉而不是点了没反应）。
  final bool updateEnabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final bg = tokens.colorScheme.primaryContainer;
    final fg = tokens.colorScheme.onPrimaryContainer;

    return Semantics(
      liveRegion: true,
      child: Material(
        color: bg,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(
                  themedIcon(context, Icons.system_update_outlined),
                  size: 18,
                  color: fg,
                ),
                SizedBox(width: themedSpace(context, 8)),
                Expanded(
                  child: Text(
                    strings.updateBannerMessage(latestVersion),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.textTheme.bodySmall?.copyWith(
                      color: fg,
                      fontWeight: accessibleFontWeight(context, FontWeight.w500),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: updateEnabled ? onUpdate : null,
                  style: TextButton.styleFrom(
                    foregroundColor: fg,
                    minimumSize: const Size(44, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Text(strings.updateNow),
                ),
                if (onDismiss != null)
                  IconButton(
                    onPressed: onDismiss,
                    tooltip: strings.close,
                    icon: Icon(themedIcon(context, Icons.close), size: 18),
                    color: fg,
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 强制更新全屏页 —— 当前版本低于最低支持版本时整屏挡住，不能关闭。
///
/// 没有「稍后 / 跳过」，只留一个更新按钮；调用方在用户从下载页回来后
/// 仍需继续显示本页（强制闸门不能放行旧版本）。
class UpdateRequiredPage extends StatelessWidget {
  const UpdateRequiredPage({
    super.key,
    required this.latestVersion,
    required this.currentVersion,
    required this.releaseNotes,
    required this.onUpdate,
    this.updateEnabled = true,
  });

  final String latestVersion;
  final String currentVersion;
  final String releaseNotes;
  final VoidCallback onUpdate;
  final bool updateEnabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final notes = releaseNotes.trim();

    return Material(
      color: tokens.themeStyle == ThemeStyle.ios26
          ? tokens.extras.background
          : tokens.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: themedInsets(context, const EdgeInsets.all(24)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: themedCrossAxisAlignment(
                  context,
                  CrossAxisAlignment.center,
                ),
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: tokens.colorScheme.primaryContainer,
                        borderRadius: tokens.themeStyle == ThemeStyle.ios26
                            ? tokens.shapes.medium
                            : tokens.shapes.large,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        themedIcon(context, Icons.system_update_outlined),
                        size: 30,
                        color: tokens.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  SizedBox(height: themedSpace(context, 16)),
                  Text(
                    strings.updateRequiredTitle,
                    textAlign: themedTextAlign(context, TextAlign.center),
                    style: tokens.textTheme.titleLarge?.copyWith(
                      color: tokens.colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: themedSpace(context, 8)),
                  Text(
                    strings.updateVersionLine(currentVersion, latestVersion),
                    textAlign: themedTextAlign(context, TextAlign.center),
                    style: tokens.textTheme.bodySmall?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: themedSpace(context, 12)),
                  Text(
                    strings.updateRequiredHint,
                    textAlign: themedTextAlign(context, TextAlign.center),
                    style: tokens.textTheme.bodyMedium?.copyWith(
                      color: tokens.colorScheme.error,
                    ),
                  ),
                  if (notes.isNotEmpty) ...[
                    SizedBox(height: themedSpace(context, 20)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        strings.updateNotesTitle,
                        style: tokens.textTheme.labelLarge?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    SizedBox(height: themedSpace(context, 8)),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: SingleChildScrollView(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            // 更新说明是不可信文本：只当纯文本渲染。
                            notes,
                            style: tokens.textTheme.bodySmall?.copyWith(
                              color: tokens.colorScheme.onSurface,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: themedSpace(context, 24)),
                  PrimaryButton(
                    text: strings.updateNow,
                    onPressed: onUpdate,
                    enabled: updateEnabled,
                    expand: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
