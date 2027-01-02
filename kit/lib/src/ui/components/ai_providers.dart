import 'package:kit_agent/kit_agent.dart'
    show
        AiConnectionTestResult,
        AiConnectionTestStatus,
        AiProviderStatus,
        ProviderModelPreset,
        ProviderPreset,
        providerCatalog;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai_providers.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';
import 'dialog_shell.dart';
import 'dialogs.dart';
import 'settings_rows.dart';
import 'text_fields.dart';

/// 上下文长度展示（1M / 256K / 128K / 200K；毫秒级精确值按目录录入的口径）。
///
/// 未知（null / ≤0）返回空串，调用方改用 `KitStrings.aiContextUnknown`。
String formatModelContextLength(int? tokens) {
  if (tokens == null || tokens <= 0) return '';
  if (tokens >= 1000000) {
    final m = tokens / 1000000;
    return m == m.roundToDouble()
        ? '${m.round()}M'
        : '${m.toStringAsFixed(1)}M';
  }
  if (tokens >= 1000) {
    final k = tokens / 1000;
    return k == k.roundToDouble()
        ? '${k.round()}K'
        : '${k.toStringAsFixed(1)}K';
  }
  return '$tokens';
}

/// 模型上下文文案：'上下文 1M' 或 '上下文待核实'（四语言）。
String aiModelContextText(KitStrings s, ProviderModelPreset model) {
  final formatted = formatModelContextLength(model.contextLength);
  return formatted.isEmpty
      ? s.aiContextUnknown
      : s.aiContextValue(formatted);
}

/// 可选行（供应商 / 模型通用）：图标 + 标题 + 副标题 + 可选尾随值 + 选中勾。
class _AiSelectableRow extends StatelessWidget {
  const _AiSelectableRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        highlightColor: ios26
            ? tokens.colorScheme.onSurface.withValues(
                alpha: tokens.isDark ? 0.14 : 0.08,
              )
            : null,
        splashColor: ios26 ? Colors.transparent : null,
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
                  icon: icon,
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
                        subtitle,
                        style:
                            (ios26
                                    ? tokens.textTheme.bodySmall
                                    : tokens.textTheme.bodyMedium)
                                ?.copyWith(
                                  color: tokens.colorScheme.onSurfaceVariant,
                                ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  SizedBox(width: themedSpace(context, 8)),
                  Icon(
                    themedIcon(context, Icons.check),
                    size: 20,
                    color: tokens.colorScheme.primary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 供应商选择列表（设置页 / 弹窗共用）。
class AiProviderSelector extends StatelessWidget {
  const AiProviderSelector({
    super.key,
    required this.selectedProviderId,
    required this.onSelected,
    this.presets = providerCatalog,
  });

  final List<ProviderPreset> presets;
  final String selectedProviderId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < presets.length; i++) ...[
          if (i > 0)
            const Divider(height: 0.5, thickness: 0.5, indent: 57, endIndent: 0),
          _AiSelectableRow(
            icon: presets[i].isCustomEndpoint
                ? Icons.tune_outlined
                : Icons.cloud_outlined,
            title: s.aiProviderLabel(presets[i]),
            subtitle: s.aiProviderSubtitle(presets[i]),
            selected: presets[i].id == selectedProviderId,
            onTap: () => onSelected(presets[i].id),
          ),
        ],
      ],
    );
  }
}

/// 模型目录选择列表：显示名 + 模型 ID + 上下文长度。
class AiModelCatalog extends StatelessWidget {
  const AiModelCatalog({
    super.key,
    required this.models,
    required this.selectedModelId,
    required this.onSelected,
  });

  final List<ProviderModelPreset> models;
  final String selectedModelId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < models.length; i++) ...[
          if (i > 0)
            const Divider(height: 0.5, thickness: 0.5, indent: 57, endIndent: 0),
          _AiSelectableRow(
            icon: Icons.auto_awesome_outlined,
            title: models[i].displayName,
            // 上下文放副标题：窄弹窗（284pt）里标题不再被尾随值挤成省略号。
            subtitle: '${models[i].id} · ${aiModelContextText(s, models[i])}',
            selected: models[i].id == selectedModelId,
            onTap: () => onSelected(models[i].id),
          ),
        ],
      ],
    );
  }
}

/// 供应商选择弹窗：返回选中 id，取消返回 null。
class AiProviderPickerDialog {
  const AiProviderPickerDialog._();

  static Future<String?> show(
    BuildContext context, {
    required String selectedProviderId,
    List<ProviderPreset> presets = providerCatalog,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final tokens = KitTheme.of(dialogContext);
        final s = KitStringsScope.of(dialogContext);
        return kitDialogShell(
          dialogContext,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    s.aiProviderPickerTitle,
                    textAlign: TextAlign.left,
                    style: tokens.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: accessibleFontWeight(
                        dialogContext,
                        FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: tokens.extras.surfaceVariant,
                  borderRadius: tokens.shapes.small,
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: SingleChildScrollView(
                      child: AiProviderSelector(
                        presets: presets,
                        selectedProviderId: selectedProviderId,
                        onSelected: (id) =>
                            Navigator.of(dialogContext).pop(id),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: SmallSecondaryButton(
                  text: s.cancel,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 模型目录选择弹窗：返回选中模型 ID，取消返回 null。
class AiModelPickerDialog {
  const AiModelPickerDialog._();

  static Future<String?> show(
    BuildContext context, {
    required List<ProviderModelPreset> models,
    required String selectedModelId,
    String? customLabel,
    String? customTitle,
    String? customHint,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final tokens = KitTheme.of(dialogContext);
        final s = KitStringsScope.of(dialogContext);
        final allowCustom = customLabel != null && customLabel.trim().isNotEmpty;
        return kitDialogShell(
          dialogContext,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    s.aiModelPickerTitle,
                    textAlign: TextAlign.left,
                    style: tokens.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: accessibleFontWeight(
                        dialogContext,
                        FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: tokens.extras.surfaceVariant,
                  borderRadius: tokens.shapes.small,
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AiModelCatalog(
                            models: models,
                            selectedModelId: selectedModelId,
                            onSelected: (id) =>
                                Navigator.of(dialogContext).pop(id),
                          ),
                          if (allowCustom) ...[
                            if (models.isNotEmpty)
                              const Divider(
                                height: 0.5,
                                thickness: 0.5,
                                indent: 57,
                                endIndent: 0,
                              ),
                            _AiSelectableRow(
                              key: const ValueKey(
                                'ai_model_picker_custom',
                              ),
                              icon: Icons.edit_outlined,
                              title: customLabel,
                              subtitle: customHint ?? '',
                              selected: false,
                              onTap: () async {
                                final text = await InputDialog.show(
                                  dialogContext,
                                  title: customTitle ?? s.aiModelPickerTitle,
                                  hint: customHint ?? '',
                                  confirmText: s.save,
                                  dismissText: s.cancel,
                                );
                                if (!dialogContext.mounted) return;
                                final value = text?.trim() ?? '';
                                if (value.isEmpty) return;
                                Navigator.of(dialogContext).pop(value);
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: SmallSecondaryButton(
                  text: s.cancel,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// API Key 输入组件：掩码状态 + 密码框输入 + 保存/清除 + 控制台/安全提示。
///
/// 不回显已保存的原文（只显示 [maskedKey]）；输入框提交后立刻清空；
/// 父层负责把 key 写进 [SecureKeyStore]（见 `AiProviderSettingsController`）。
class AiApiKeyField extends StatefulWidget {
  const AiApiKeyField({
    super.key,
    required this.maskedKey,
    required this.hasKey,
    required this.onSave,
    required this.onClear,
    this.consoleHost = '',
    this.enabled = true,
  });

  /// 已保存 key 的掩码（由 `maskApiKey` 生成）。
  final String maskedKey;

  /// 是否已保存 key。
  final bool hasKey;

  /// 保存新 key（已 trim；非空）。
  final ValueChanged<String> onSave;

  /// 清除已保存 key。
  final VoidCallback onClear;

  /// 官方 key 控制台域名（空则隐藏提示）。
  final String consoleHost;

  final bool enabled;

  @override
  State<AiApiKeyField> createState() => _AiApiKeyFieldState();
}

class _AiApiKeyFieldState extends State<AiApiKeyField> {
  String _text = '';
  bool _obscure = true;

  void _save() {
    final value = _text.trim();
    if (value.isEmpty || !widget.enabled) return;
    widget.onSave(value);
    setState(() {
      _text = '';
      _obscure = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    return Padding(
      padding: themedInsets(context, const EdgeInsets.all(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppSettingsIcon(
                icon: widget.hasKey
                    ? Icons.check_circle_outline
                    : Icons.vpn_key_outlined,
                contentColor: widget.hasKey
                    ? tokens.colorScheme.primary
                    : tokens.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: themedSpace(context, 10)),
              Expanded(
                child: Text(
                  widget.hasKey
                      ? s.aiApiKeySaved(widget.maskedKey)
                      : s.aiApiKeyNotSet,
                  style: tokens.textTheme.bodyLarge?.copyWith(
                    color: tokens.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 10)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: SimpleTextField(
                  value: _text,
                  onValueChange: (v) => setState(() => _text = v),
                  label: s.aiApiKeyLabel,
                  hint: s.aiApiKeyHint,
                  obscureText: _obscure,
                  enabled: widget.enabled,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                ),
              ),
              SizedBox(width: themedSpace(context, 4)),
              IconButton(
                onPressed: widget.enabled
                    ? () => setState(() => _obscure = !_obscure)
                    : null,
                tooltip: _obscure ? s.aiApiKeyShow : s.aiApiKeyHide,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  themedIcon(
                    context,
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 10)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SmallSecondaryButton(
                text: s.save,
                enabled: widget.enabled && _text.trim().isNotEmpty,
                onPressed: _save,
              ),
              if (widget.hasKey)
                SmallSecondaryButton(
                  text: s.clear,
                  enabled: widget.enabled,
                  onPressed: widget.onClear,
                ),
            ],
          ),
          if (widget.consoleHost.trim().isNotEmpty) ...[
            SizedBox(height: themedSpace(context, 10)),
            Text(
              s.aiApiKeyConsoleHint(widget.consoleHost.trim()),
              style: (tokens.themeStyle == ThemeStyle.ios26
                      ? tokens.textTheme.bodySmall
                      : tokens.textTheme.bodyMedium)
                  ?.copyWith(color: tokens.colorScheme.onSurfaceVariant),
            ),
          ],
          SizedBox(height: themedSpace(context, 4)),
          Text(
            s.aiApiKeySecurityNote,
            style: (tokens.themeStyle == ThemeStyle.ios26
                    ? tokens.textTheme.bodySmall
                    : tokens.textTheme.bodyMedium)
                ?.copyWith(color: tokens.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 连接测试 / 可用状态行：未配置 / 已配置 / 测试中 / 连接正常 / 失败原因。
class AiConnectionStatusRow extends StatelessWidget {
  const AiConnectionStatusRow({
    super.key,
    required this.providerStatus,
    this.testing = false,
    this.result,
  });

  final AiProviderStatus providerStatus;
  final bool testing;
  final AiConnectionTestResult? result;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    late final IconData icon;
    late final String title;
    late final String detail;
    late final Color color;

    if (testing) {
      icon = Icons.sync;
      title = s.aiConnectionTesting;
      detail = '';
      color = tokens.colorScheme.onSurfaceVariant;
    } else {
      switch (providerStatus) {
        case AiProviderStatus.notConfigured:
          icon = Icons.info_outline;
          title = s.aiProviderStatusNotConfigured;
          detail = s.aiConnectionTestIdleDetail;
          color = tokens.colorScheme.onSurfaceVariant;
        case AiProviderStatus.configured:
          icon = Icons.info_outline;
          title = s.aiProviderStatusConfigured;
          detail = s.aiConnectionTestIdle;
          color = tokens.colorScheme.onSurfaceVariant;
        case AiProviderStatus.verified:
          icon = Icons.check_circle_outline;
          title = s.aiProviderStatusVerified;
          detail = s.aiConnectionSuccessDetail(result?.latencyMs);
          color = tokens.colorScheme.primary;
        case AiProviderStatus.failed:
          final status =
              result?.status ?? AiConnectionTestStatus.invalidConfiguration;
          icon = Icons.error_outline;
          title = s.aiConnectionStatusTitle(status);
          final base = s.aiConnectionStatusDetail(status);
          final server = result?.message.trim() ?? '';
          detail = server.isEmpty
              ? base
              : '$base\n${s.aiConnectionServerMessage(server)}';
          color = tokens.colorScheme.error;
      }
    }

    return Semantics(
      container: true,
      label: detail.isEmpty ? title : '$title, $detail',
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
              AppSettingsIcon(icon: icon, contentColor: color),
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
                    if (detail.isNotEmpty) ...[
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
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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

/// 「测试连接」按钮（测试中禁用并显示进行时文案）。
class AiConnectionTestButton extends StatelessWidget {
  const AiConnectionTestButton({
    super.key,
    required this.onTest,
    this.enabled = true,
    this.testing = false,
    this.expand = true,
  });

  final VoidCallback onTest;
  final bool enabled;
  final bool testing;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    return SecondaryButton(
      text: testing ? s.aiConnectionTesting : s.aiConnectionTestButton,
      icon: Icons.wifi_tethering_outlined,
      enabled: enabled && !testing,
      expand: expand,
      onPressed: testing ? null : onTest,
    );
  }
}
