import 'package:kit_agent/kit_agent.dart'
    show
        LocalModelDeviceUnsupported,
        LocalModelDownloading,
        LocalModelError,
        LocalModelNotDownloaded,
        LocalModelReady,
        LocalModelState,
        LocalModelThermalThrottled;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_local_ai.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';
import 'cards.dart';
import 'progress.dart';
import 'settings_rows.dart';
import 'toggle_row.dart';

/// 模型体积的展示格式（984 MB / 1.2 GB）。纯格式化，不带语言差异。
String formatLocalModelSize(int bytes) {
  const mb = 1024 * 1024;
  const gb = 1024 * mb;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(bytes >= 10 * gb ? 0 : 1)} GB';
  }
  return '${(bytes / mb).round()} MB';
}

/// 本地 AI 开关行：复用 [ToggleRow]，默认文案走 `KitStrings`。
///
/// 下游可以直接用它，也可以继续自己用 [ToggleRow] 配自定义文案。
class LocalAiToggleRow extends StatelessWidget {
  const LocalAiToggleRow({
    super.key,
    required this.isChecked,
    required this.onCheckedChange,
    this.title,
    this.subtitle,
    this.icon = Icons.memory_outlined,
  });

  final bool isChecked;
  final ValueChanged<bool> onCheckedChange;
  final String? title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    return ToggleRow(
      icon: icon,
      title: title ?? s.localAiTitle,
      subtitle: subtitle ?? s.localAiToggleSubtitle,
      isChecked: isChecked,
      onCheckedChange: onCheckedChange,
    );
  }
}

/// 本地 AI 状态行：五态（+ error）标题 + 原因说明。
///
/// 只用 [KitTheme.of] 的 tokens 与 [AppSettingsIcon]（它在 token 层处理
/// system / mono 双配色与明暗），组件本身不做任何 `iosPalette` 分支。
class LocalAiStatusRow extends StatelessWidget {
  const LocalAiStatusRow({super.key, required this.state});

  final LocalModelState state;

  IconData get _icon => switch (state) {
    LocalModelNotDownloaded() => Icons.cloud_download_outlined,
    LocalModelDownloading() => Icons.downloading,
    LocalModelReady() => Icons.check_circle_outline,
    LocalModelDeviceUnsupported() => Icons.error_outline,
    LocalModelThermalThrottled() => Icons.warning_amber_outlined,
    LocalModelError() => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final title = s.localAiStateTitle(state);
    final detail = s.localAiStateDetail(state);

    return Semantics(
      container: true,
      label: '$title, $detail',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: ios26 ? 52 : 56),
        child: Padding(
          padding: themedInsets(
            context,
            EdgeInsets.symmetric(horizontal: 16, vertical: ios26 ? 9 : 12),
          ),
          child: Row(
            children: [
              AppSettingsIcon(
                icon: _icon,
                contentColor: tokens.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: themedSpace(context, ios26 ? 14 : 16)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: tokens.textTheme.bodyLarge?.copyWith(
                        fontWeight: ios26
                            ? accessibleFontWeight(context, FontWeight.w400)
                            : null,
                        color: tokens.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style:
                          (ios26
                                  ? tokens.textTheme.bodySmall
                                  : tokens.textTheme.bodyMedium)
                              ?.copyWith(
                                color: tokens.colorScheme.onSurfaceVariant,
                              ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 模型下载提示卡片：模型名 + 大小 + Wi‑Fi 提示 + 下载 / 稍后。
class LocalAiDownloadPrompt extends StatelessWidget {
  const LocalAiDownloadPrompt({
    super.key,
    required this.modelName,
    required this.modelSizeBytes,
    required this.onDownload,
    required this.onLater,
  });

  final String modelName;
  final int modelSizeBytes;
  final VoidCallback onDownload;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final size = formatLocalModelSize(modelSizeBytes);

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AppSettingsIcon(
                icon: Icons.cloud_download_outlined,
                contentColor: tokens.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: themedSpace(context, 12)),
              Expanded(
                child: Text(
                  s.localAiDownloadPromptTitle,
                  style: tokens.textTheme.titleMedium?.copyWith(
                    color: tokens.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 10)),
          Text(
            s.localAiDownloadPromptMessage(modelName, size),
            style: tokens.textTheme.bodyMedium?.copyWith(
              color: tokens.colorScheme.onSurface,
            ),
          ),
          SizedBox(height: themedSpace(context, 8)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                themedIcon(context, Icons.wifi),
                size: 16,
                color: tokens.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: themedSpace(context, 6)),
              Expanded(
                child: Text(
                  s.localAiDownloadWifiHint,
                  style: tokens.textTheme.bodySmall?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 12)),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: TextActionButton(
                  text: s.localAiDownloadLater,
                  onPressed: onLater,
                ),
              ),
              SizedBox(width: themedSpace(context, 8)),
              PrimaryButton(
                text: s.localAiDownloadAction,
                onPressed: onDownload,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 下载进度卡片：进度条 + 百分比（等宽数字）+ 取消。
class LocalAiDownloadProgress extends StatelessWidget {
  const LocalAiDownloadProgress({
    super.key,
    required this.modelName,
    required this.progress,
    required this.onCancel,
  });

  final String modelName;

  /// 0.0 ~ 1.0；越界由 [LinearProgressBar] 夹取。
  final double progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final value = progress.clamp(0.0, 1.0).toDouble();
    final percent = s.progressPercent((value * 100).round());

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.localAiDownloadProgressTitle(modelName),
                  style: tokens.textTheme.titleMedium?.copyWith(
                    color: tokens.colorScheme.onSurface,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: themedSpace(context, 12)),
              Text(
                percent,
                style: tokens.textTheme.labelLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: tokens.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 12)),
          LinearProgressBar(progress: value),
          SizedBox(height: themedSpace(context, 12)),
          Semantics(
            label: s.localAiCancelDownload,
            button: true,
            child: ExcludeSemantics(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SmallSecondaryButton(
                  text: s.localAiCancelDownload,
                  onPressed: onCancel,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
