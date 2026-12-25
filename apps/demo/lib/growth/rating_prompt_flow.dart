import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

/// 完成一条待办后的评分流程：记一次关键动作 → 达标才弹 → 去评分。
///
/// 「达标」全部交给 kit 的 [RatingPromptPolicy]（使用天数 / 动作次数 /
/// 冷却期 / 每版本最多一次），这里只负责弹 UI 和调平台评分入口。
Future<void> maybePromptRating(
  BuildContext context, {
  required RatingPromptTracker tracker,
  required String version,
  required Future<void> Function() onRate,
}) async {
  await tracker.recordKeyAction();
  if (!await tracker.shouldPrompt(version)) return;
  // 先记「已弹」再展示：即便用户中途关掉 app，也不会在同一版本反复弹。
  await tracker.markPrompted(version);
  if (!context.mounted) return;

  final strings = ui.KitStringsScope.of(context);
  final confirmed = await ui.ConfirmDialog.show(
    context,
    title: strings.ratingPromptTitle,
    message: strings.ratingPromptMessage,
    confirmText: strings.ratingPromptConfirm,
    dismissText: strings.ratingPromptDismiss,
    icon: Icons.star_outline,
  );
  if (!confirmed || !context.mounted) return;

  try {
    await onRate();
  } catch (e) {
    KitLog.app.warning('评分入口失败：${KitLog.redact(e.toString())}');
  }
}
