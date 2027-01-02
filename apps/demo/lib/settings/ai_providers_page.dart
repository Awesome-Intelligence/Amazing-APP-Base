import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_agent/kit_agent.dart' show AiProviderSettingsController;
import 'package:material_ui/material_ui.dart';

import '../i18n/demo_strings.dart';

/// 模型供应商演示页：直接复用底座 `AiProviderSettingsPanel`。
///
/// 页面只负责外壳（页头 + 滚动 + 演示提示），供应商选择 / 模型目录 /
/// 自定义端点 / API Key / 连接测试 / 可用状态全部由底座组件与控制器提供。
class AiProvidersPage extends StatefulWidget {
  const AiProvidersPage({
    super.key,
    required this.controller,
    required this.onBackClick,
  });

  final AiProviderSettingsController controller;
  final VoidCallback onBackClick;

  @override
  State<AiProvidersPage> createState() => _AiProvidersPageState();
}

class _AiProvidersPageState extends State<AiProvidersPage> {
  @override
  Widget build(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    final strings = ui.KitStringsScope.of(context);
    final demoStrings = DemoStrings.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    final header = ui.KitHeader(
      title: strings.aiProvidersSection,
      largeTitle: true,
      leading1: IconButton(
        onPressed: widget.onBackClick,
        icon: Icon(ui.themedIcon(context, Icons.arrow_back)),
        tooltip: strings.back,
      ),
    );

    Widget buildList(BuildContext context) => ListView(
      padding: ui.themedInsets(
        context,
        EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + (ios26 ? 4 : 0),
          bottom: ios26 ? MediaQuery.paddingOf(context).bottom + 32 : 24,
        ),
      ),
      children: [
        ui.SettingsCard(
          children: [
            Padding(
              padding: ui.themedInsets(context, const EdgeInsets.all(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    ui.themedIcon(context, Icons.info_outline),
                    size: 20,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(width: ui.themedSpace(context, 10)),
                  Expanded(
                    child: Text(
                      demoStrings.aiProviderDemoHint,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        color: tokens.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ui.AiProviderSettingsPanel(
          controller: widget.controller,
          showHeader: false,
        ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ui.KitHeaderScaffold(header: header, bodyBuilder: buildList),
    );
  }
}
