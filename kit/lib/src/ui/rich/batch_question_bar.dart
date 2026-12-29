import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai.dart';
import '../../theme/kit_theme.dart';
import '../components/buttons.dart';
import '../components/feedback.dart';

/// 多标注批问入口：一条「批问 N 条」按钮 + 状态/错误提示。
///
/// 与纯 Dart 侧的 `BatchQuestionContract` 配对：调用方用 `candidates()`
/// 筛出可批问标注后把数量传进来，点按钮走自己的批问流程（契约负责
/// buildPrompt / parse），条数为 0 时整个组件不占位。
class BatchQuestionBar extends StatelessWidget {
  const BatchQuestionBar({
    super.key,
    required this.count,
    required this.onAsk,
    this.busy = false,
    this.enabled = true,
    this.info,
    this.error,
    this.label,
    this.buttonKey,
  });

  /// 可批问标注条数；0 时不渲染。
  final int count;
  final VoidCallback onAsk;
  final bool busy;
  final bool enabled;

  /// 批问结果说明（如「已回填 2 条，缺 1 条」）。
  final String? info;

  /// 批问失败提示。
  final String? error;

  /// 覆盖按钮文案；默认「批量提问 N 条」/「正在批量回答…」。
  final String? label;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SmallSecondaryButton(
          key: buttonKey,
          text:
              label ??
              (busy
                  ? strings.batchQuestionAnswering
                  : '${strings.batchQuestionTitle} $count'),
          enabled: enabled && !busy,
          onPressed: onAsk,
        ),
        if (info != null && info!.isNotEmpty) ...[
          SizedBox(height: themedSpace(context, 6)),
          Text(
            info!,
            style: tokens.textTheme.bodySmall?.copyWith(
              color: tokens.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (error != null && error!.isNotEmpty) ...[
          SizedBox(height: themedSpace(context, 8)),
          AppNotice(message: error!, severity: NoticeSeverity.error),
        ],
      ],
    );
  }
}
