import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../settings/theme_enums.dart';
import '../../startup/startup_failure.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';

/// 启动错误屏 —— 初始化失败时替代白屏/崩溃，给大白话原因和「重试」。
///
/// 重试逻辑不在这里：调用方在 [onRetry] 里重新跑初始化，成功后换成正常
/// 页面；[retrying] 为 true 时按钮禁用，避免连点重复初始化。
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({
    super.key,
    required this.kind,
    required this.onRetry,
    this.retrying = false,
    this.detail,
  });

  /// 失败分类（由 `classifyStartupFailure` 从异常映射）。
  final StartupFailureKind kind;

  final VoidCallback onRetry;
  final bool retrying;

  /// 可选的技术细节（默认不展示，避免把堆栈糊用户一脸；调试时可传）。
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Scaffold(
      backgroundColor: ios26
          ? tokens.extras.background
          : tokens.colorScheme.surface,
      body: SafeArea(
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
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: tokens.colorScheme.errorContainer,
                      borderRadius: tokens.shapes.large,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      themedIcon(context, Icons.error_outline),
                      size: 30,
                      color: tokens.colorScheme.onErrorContainer,
                    ),
                  ),
                  SizedBox(height: themedSpace(context, 16)),
                  Text(
                    strings.startupErrorTitle,
                    textAlign: themedTextAlign(context, TextAlign.center),
                    style: tokens.textTheme.titleLarge?.copyWith(
                      color: tokens.colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: themedSpace(context, 10)),
                  Text(
                    strings.startupErrorMessage(kind),
                    textAlign: themedTextAlign(context, TextAlign.center),
                    style: tokens.textTheme.bodyMedium?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  if (detail != null && detail!.trim().isNotEmpty) ...[
                    SizedBox(height: themedSpace(context, 12)),
                    Text(
                      detail!.trim(),
                      textAlign: themedTextAlign(context, TextAlign.center),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        color: tokens.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  SizedBox(height: themedSpace(context, 24)),
                  PrimaryButton(
                    text: strings.startupErrorRetry,
                    onPressed: retrying ? null : onRetry,
                    enabled: !retrying,
                    expand: true,
                  ),
                  if (retrying) ...[
                    SizedBox(height: themedSpace(context, 16)),
                    if (ios26)
                      Semantics(
                        label: strings.loading,
                        liveRegion: true,
                        excludeSemantics: true,
                        child: CupertinoActivityIndicator(
                          radius: 11,
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
