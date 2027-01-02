import 'dart:async';

import 'package:kit_agent/kit_agent.dart'
    show AiProviderSettingsController;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai_providers.dart';
import '../../theme/kit_theme.dart';
import '../components/ai_providers.dart';
import '../components/settings_rows.dart';
import '../components/text_fields.dart';
import 'settings_screen.dart';

/// 模型供应商设置面板：供应商选择 + 模型目录 + 自定义端点 + API Key +
/// 连接测试 + 可用状态，一次声明即出现。
///
/// 可整段塞进 `SettingsScreen.extraSections`（设置页），也可单独放在子页
/// 的滚动列表里。结构：
///
/// 1. 「模型供应商」分组卡：供应商行（弹窗选 9 家预设/自定义）+ 模型行（弹窗选目录）
/// 2. 自定义端点：Base URL + 模型 ID 手填卡（仅选自定义端点时出现）
/// 3. API Key 卡：掩码状态 + 密码输入 + 保存/清除 + 控制台/安全提示
/// 4. 连接测试卡：可用状态行 + 「测试连接」按钮
///
/// 双配色由 `KitTheme` tokens 承载，组件本身不读 `IosPalette`。
class AiProviderSettingsPanel extends StatefulWidget {
  const AiProviderSettingsPanel({
    super.key,
    required this.controller,
    this.showHeader = true,
    this.allowCustomModel = false,
    this.customModelLabel,
    this.customModelTitle,
    this.customModelHint,
    this.confirmClearKey,
  });

  final AiProviderSettingsController controller;

  /// 是否自带「模型供应商」分组标题（放进已有分组时可关掉）。
  final bool showHeader;

  /// 非自定义端点的模型选择弹窗里是否提供「自定义模型…」入口（手填任意模型 ID）。
  final bool allowCustomModel;

  /// 自定义模型入口的文案（如「自定义…」）。
  final String? customModelLabel;

  /// 自定义模型输入弹窗标题；null 用底座模型选择标题。
  final String? customModelTitle;

  /// 自定义模型输入弹窗的提示 / 副标题。
  final String? customModelHint;

  /// 清除 API Key 前的二次确认（返回 true 才清除；null 直接清除）。
  final Future<bool> Function()? confirmClearKey;

  @override
  State<AiProviderSettingsPanel> createState() => _AiProviderSettingsPanelState();
}

class _AiProviderSettingsPanelState extends State<AiProviderSettingsPanel> {
  AiProviderSettingsController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant AiProviderSettingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickProvider() async {
    final picked = await AiProviderPickerDialog.show(
      context,
      selectedProviderId: _controller.preset.id,
    );
    if (picked != null) _controller.selectProvider(picked);
  }

  Future<void> _pickModel() async {
    final s = KitStringsScope.of(context);
    final preset = _controller.preset;
    if (preset.modelCatalog.isEmpty && !widget.allowCustomModel) return;
    final picked = await AiModelPickerDialog.show(
      context,
      models: preset.modelCatalog,
      selectedModelId: _controller.effectiveModelId,
      customLabel: widget.allowCustomModel
          ? (widget.customModelLabel ?? s.selectCustomModel)
          : null,
      customTitle: widget.customModelTitle,
      customHint: widget.customModelHint,
    );
    if (picked == null) return;
    if (preset.modelById(picked) == null) {
      _controller.selectCustomModelId(picked);
    } else {
      _controller.selectModel(picked);
    }
  }

  Future<void> _clearKey() async {
    final confirm = widget.confirmClearKey;
    if (confirm != null && !await confirm()) return;
    await _controller.clearApiKey(_controller.preset.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    final c = _controller;
    final preset = c.preset;
    final modelPreset = c.effectiveModelPreset;
    final modelLabel = modelPreset?.displayName ?? c.effectiveModelId;
    final modelValue = modelLabel.isEmpty ? s.selectPlaceholder : modelLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader) SettingsSectionHeader(title: s.aiProvidersSection),
        SettingsCard(
          children: [
            AppSettingsRow(
              icon: Icons.cloud_outlined,
              title: s.aiProviderRowTitle,
              value: s.aiProviderLabel(preset),
              onClick: () => unawaited(_pickProvider()),
            ),
            if (!preset.isCustomEndpoint)
              AppSettingsRow(
                icon: Icons.auto_awesome_outlined,
                title: s.aiModelRowTitle,
                value: modelValue,
                onClick: () => unawaited(_pickModel()),
              ),
          ],
        ),
        if (preset.isCustomEndpoint) ...[
          SizedBox(height: themedSpace(context, 12)),
          SettingsCard(
            children: [
              Padding(
                padding: themedInsets(context, const EdgeInsets.all(16)),
                child: Column(
                  children: [
                    SimpleTextField(
                      value: c.selection.customBaseUrl,
                      onValueChange: c.setCustomBaseUrl,
                      label: s.aiCustomBaseUrlLabel,
                      hint: s.aiCustomBaseUrlHint,
                      helperText: s.aiCustomBaseUrlHelper,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                    ),
                    SizedBox(height: themedSpace(context, 12)),
                    SimpleTextField(
                      value: c.selection.customModelId,
                      onValueChange: c.setCustomModelId,
                      label: s.aiCustomModelIdLabel,
                      hint: s.aiCustomModelIdHint,
                      textInputAction: TextInputAction.done,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: themedSpace(context, 12)),
        SettingsCard(
          children: [
            AiApiKeyField(
              maskedKey: c.maskedCurrentKey,
              hasKey: c.hasCurrentKey,
              consoleHost: preset.consoleHost,
              onSave: (key) => unawaited(c.saveApiKey(preset.id, key)),
              onClear: () => unawaited(_clearKey()),
            ),
          ],
        ),
        SizedBox(height: themedSpace(context, 12)),
        SettingsCard(
          children: [
            AiConnectionStatusRow(
              providerStatus: c.status,
              testing: c.isTesting,
              result: c.lastTestResult,
            ),
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.fromLTRB(16, 0, 16, 14),
              ),
              child: AiConnectionTestButton(
                enabled: c.isConfigured,
                testing: c.isTesting,
                onTest: () => unawaited(c.testConnection()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
