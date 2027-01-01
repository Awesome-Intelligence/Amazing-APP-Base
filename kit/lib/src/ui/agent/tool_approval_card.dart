import 'package:material_ui/material_ui.dart';

import '../components/buttons.dart';
import '../components/feedback.dart';
import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 工具审批卡 —— agent 想干危险的事时弹给用户看的那张卡。
///
/// 为什么是「卡」不是系统对话框：卡能显示**参数**（用户要看得见 agent 到底要动什么），
/// 而且能挂在聊天流里，不打断上下文。对话框只能塞一段字。
///
/// 三个动作对应 agent 层的三种结果：允许一次 / 本任务免确认（以后这个工具不再问）/ 拒绝。
///
/// 这是纯展示组件：谁来弹、点了之后做什么，是 app 的事 —— 所以回调都是必填。
class ToolApprovalCard extends StatelessWidget {
  const ToolApprovalCard({
    super.key,
    required this.tool,
    required this.onAllowOnce,
    required this.onAllowAlways,
    required this.onDeny,
    this.args = '',
    this.title,
    this.risk,
  });

  /// 工具名（和模型看到的一致）。
  final String tool;

  /// 入参摘要（JSON 字符串）；空则不显示。
  final String args;

  final VoidCallback onAllowOnce;
  final VoidCallback onAllowAlways;
  final VoidCallback onDeny;

  /// 标题，默认「需要你确认」。
  final String? title;

  /// 风险说明（「删除后无法恢复」这类）。
  final String? risk;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    const severity = NoticeSeverity.warning;
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 HIG：内容层不用大面积橙色 warningContainer 底，改用标准白卡 +
      // 语义色图标点缀 + 浅灰参数块；操作区主次分明且 Wrap 防窄屏溢出。
      final warn = tokens.ios26Chrome.statusWarning;
      final onSurface = tokens.colorScheme.onSurface;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.colorScheme.surface,
          borderRadius: tokens.shapes.medium,
          border: Border.all(color: warn.withValues(alpha: 0.28), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(themedIcon(context, severity.icon), size: 20, color: warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title ?? strings.chatApprovalTitle,
                    style: tokens.textTheme.bodyLarge?.copyWith(
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w600,
                      ),
                      color: onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              tool,
              style: tokens.textTheme.bodyMedium?.copyWith(
                fontWeight: accessibleFontWeight(context, FontWeight.w600),
                color: onSurface,
              ),
            ),
            if (args.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: tokens.colorScheme.onSurface.withValues(
                    alpha: tokens.isDark ? 0.08 : 0.05,
                  ),
                  borderRadius: tokens.shapes.small,
                ),
                child: Text(
                  args,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.textTheme.bodySmall?.copyWith(color: onSurface),
                ),
              ),
            ],
            if ((risk ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                risk!,
                style: tokens.textTheme.bodySmall?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                SmallSecondaryButton(
                  text: strings.chatApprovalDeny,
                  onPressed: onDeny,
                ),
                SmallSecondaryButton(
                  text: strings.chatApprovalAllowAlways,
                  onPressed: onAllowAlways,
                ),
                PrimaryButton(
                  text: strings.chatApprovalAllowOnce,
                  onPressed: onAllowOnce,
                  // 与另外两颗 SmallSecondaryButton 同高 44pt：主次靠蓝底样式，
                  // 不靠尺寸差（HIG Buttons）。
                  compact: true,
                ),
              ],
            ),
          ],
        ),
      );
    }
    // 配色跟提示条走同一套映射 —— 这张卡是「等你确认」，不是「出错了」。
    final fg = severity.foreground(tokens);

    return Container(
      width: double.infinity,
      padding: themedInsets(context, const EdgeInsets.all(16)),
      decoration: BoxDecoration(
        color: severity.background(tokens),
        borderRadius: tokens.shapes.medium,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(themedIcon(context, severity.icon), size: 20, color: fg),
              SizedBox(width: themedSpace(context, 8)),
              Text(
                title ?? strings.chatApprovalTitle,
                style: tokens.textTheme.titleSmall?.copyWith(color: fg),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 8)),
          Text(tool, style: tokens.textTheme.bodyMedium?.copyWith(color: fg)),
          if (args.trim().isNotEmpty) ...[
            SizedBox(height: themedSpace(context, 4)),
            Text(
              args,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: tokens.textTheme.bodySmall?.copyWith(color: fg),
            ),
          ],
          if ((risk ?? '').trim().isNotEmpty) ...[
            SizedBox(height: themedSpace(context, 8)),
            Text(risk!, style: tokens.textTheme.bodySmall?.copyWith(color: fg)),
          ],
          SizedBox(height: themedSpace(context, 12)),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SmallSecondaryButton(
                text: strings.chatApprovalDeny,
                onPressed: onDeny,
              ),
              SizedBox(width: themedSpace(context, 8)),
              SmallSecondaryButton(
                text: strings.chatApprovalAllowAlways,
                onPressed: onAllowAlways,
              ),
              SizedBox(width: themedSpace(context, 8)),
              SmallSecondaryButton(
                text: strings.chatApprovalAllowOnce,
                onPressed: onAllowOnce,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
