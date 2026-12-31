import 'local_generation_options.dart';
import 'model_provider.dart';
import 'skill_tool.dart';

/// skill = systemPrompt + 工具集 + 模型 / maxTurns 配置（代码定义，编译期可查）。
/// 注意：skill 是运行期东西（人设 + 工具集），没有编译期保障；底座给了两道可跑的
/// 检查：[SkillContract.violations]（静态体检）+ [SkillSamples.runSamples]（黄金样例）。
class SkillDefinition {
  final String id;
  final String name;
  final String description;
  final String systemPrompt;
  final List<SkillTool> tools;

  /// 可选：覆盖运行时默认 provider。null = 用 `createAgentRuntime` 的配置。
  final ModelProvider? provider;

  /// 可选：模型名。null = 用 provider 的默认值（见 [resolveModelId]）。
  final String? model;

  final int maxTurns;

  /// 可选：单 skill 覆盖本地推理场景参数（仅在本地 / 本地优先链路生效）。
  /// null = 用 `LocalModelAgentRuntime` 的运行级默认。
  final LocalGenerationOptions? localOptions;

  const SkillDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.systemPrompt,
    required this.tools,
    this.provider,
    this.model,
    this.maxTurns = 20,
    this.localOptions,
  });
}
