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
  bool _scrolled = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical) {
      final next = notification.metrics.pixels > 16;
      if (next != _scrolled) setState(() => _scrolled = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    final strings = ui.KitStringsScope.of(context);
    final demoStrings = DemoStrings.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    final header = ui.Header(
      title: ios26
          ? (_scrolled ? strings.aiProvidersSection : '')
          : strings.aiProvidersSection,
      leading1: IconButton(
        onPressed: widget.onBackClick,
        icon: Icon(ui.themedIcon(context, Icons.arrow_back)),
        tooltip: strings.back,
      ),
      glassBackdrop: ios26 && _scrolled,
    );

    final listView = ListView(
      padding: ui.themedInsets(
        context,
        EdgeInsets.only(
          top: ios26 ? MediaQuery.paddingOf(context).top + 56 + 4 : 0,
          bottom: ios26 ? MediaQuery.paddingOf(context).bottom + 32 : 24,
        ),
      ),
      children: [
        if (ios26)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: Text(
              strings.aiProvidersSection,
              style: tokens.textTheme.displayLarge,
            ),
          ),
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
      body: ios26
          ? Stack(
              children: [
                Positioned.fill(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: listView,
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 52,
                  left: 0,
                  right: 0,
                  child: ui.ScrollEdgeEffect(visible: _scrolled, height: 26),
                ),
                Align(alignment: Alignment.topCenter, child: header),
              ],
            )
          : Column(
              children: [
                header,
                Expanded(child: listView),
              ],
            ),
    );
  }
}
