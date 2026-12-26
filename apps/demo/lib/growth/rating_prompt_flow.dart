import 'package:kit/kit.dart';
import 'package:material_ui/material_ui.dart';

/// 自动评分引导协调器（app 生命周期内共享一个实例）。
///
/// 与批次 D1 旧实现的关键差异（合规原因，见 `docs/STORE-LAUNCH-CHECKLIST.md`）：
/// - **不再弹自定义预询问对话框**：Google Play 明确禁止在系统评分卡前问
///   「Do you like the app?」这类意见问题，也不允许用按钮触发 In-App Review API。
///   达标后直接在自然停顿点请求系统原生评分框。
/// - **先停顿再请求**：默认等 [settleDelay]（2 秒，参考 Apple 官方示例），
///   不立即打断刚完成动作的流程。
/// - **最后一步才原子占位**：等待期间用户切走页面、弹出别的对话框或退到后台，
///   本次直接放弃且**不消耗**当前版本配额；只有真正调平台 API 前才
///   `tryClaimPrompt`（检查 + 标记一步完成，并发触发也只会成功一次）。
class RatingPromptCoordinator {
  RatingPromptCoordinator({
    required this.tracker,
    required this.version,
    required this.onRequestReview,
    this.settleDelay = const Duration(seconds: 2),
  });

  final RatingPromptTracker tracker;
  final String version;

  /// 真正向系统发起评分请求的入口（app 层注入，测试可替换）。
  final Future<void> Function() onRequestReview;

  /// 完成关键动作后的停顿时间，避免打断紧接着的操作。
  final Duration settleDelay;

  bool _scheduled = false;
  bool _disposed = false;

  /// 关键动作完成后的统一入口：记一次关键动作 → 粗筛 → 停顿后尝试发起。
  ///
  /// 粗筛不通过时不进入等待，避免每次都挂一个空 timer；已有一次在等待中时，
  /// 新的触发直接合并（记数照记，但不重复排队）。
  Future<void> onKeyActionCompleted(BuildContext context) async {
    if (_disposed) return;
    await tracker.recordKeyAction();
    if (_disposed || _scheduled) return;
    if (!await tracker.shouldPrompt(version)) return;
    if (_disposed || !context.mounted) return;

    _scheduled = true;
    try {
      await _attemptAfterSettle(
        context,
        tracker: tracker,
        version: version,
        onRate: onRequestReview,
        settleDelay: settleDelay,
        isCancelled: () => _disposed,
      );
    } finally {
      _scheduled = false;
    }
  }

  void dispose() {
    _disposed = true;
  }
}

/// 单次尝试的核心流程（与 [RatingPromptCoordinator] 共用，保证行为不分叉）。
Future<void> _attemptAfterSettle(
  BuildContext context, {
  required RatingPromptTracker tracker,
  required String version,
  required Future<void> Function() onRate,
  required Duration settleDelay,
  bool Function()? isCancelled,
}) async {
  final route = ModalRoute.of(context);
  // 提前拿 notifier（不注册 inherited 依赖），停顿结束后读最新值：
  // 分支 tab 切到后台时 ModalRoute.isCurrent 在自己的 Navigator 里仍可能为 true，
  // 但 TickerMode 会关闭，用它能一并识别「切 tab」和「被根 Navigator 页面盖住」。
  final tickerMode = TickerMode.getValuesNotifier(context);

  if (settleDelay > Duration.zero) {
    await Future<void>.delayed(settleDelay);
  }
  if (!context.mounted || (isCancelled?.call() ?? false)) return;

  if (!tickerMode.value.enabled) return;
  // isCurrent / offstage 兜底同 Navigator 内被对话框或新页面覆盖的情况。
  if (route != null &&
      (!route.isCurrent || !route.isActive || route.offstage)) {
    return;
  }

  final lifecycle = WidgetsBinding.instance.lifecycleState;
  if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;

  // 原子「检查 + 占位」：即便有多个并发调用走到这里，也只会有一个返回 true。
  if (!await tracker.tryClaimPrompt(version)) return;

  try {
    await onRate();
  } catch (e) {
    KitLog.app.warning('系统评分请求失败：${KitLog.redact(e.toString())}');
  }
}

/// 兼容入口：不持有协调器实例时的单次自动引导调用。
///
/// 业务上建议优先使用共享的 [RatingPromptCoordinator]（能把等待中的触发合并掉）；
/// 这里同样不做自定义预弹窗，直接走「停顿 → 原子占位 → 系统评分」。
Future<void> maybePromptRating(
  BuildContext context, {
  required RatingPromptTracker tracker,
  required String version,
  required Future<void> Function() onRate,
  Duration settleDelay = const Duration(seconds: 2),
}) async {
  await tracker.recordKeyAction();
  if (!context.mounted || !await tracker.shouldPrompt(version)) return;
  if (!context.mounted) return;
  await _attemptAfterSettle(
    context,
    tracker: tracker,
    version: version,
    onRate: onRate,
    settleDelay: settleDelay,
  );
}
