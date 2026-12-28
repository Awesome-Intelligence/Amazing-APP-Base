import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../action/action_result.dart';
import '../../action/undo_registry.dart';
import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import 'feedback.dart';
import 'liquid_glass.dart';

/// 一条全局轻提示的内容。
class ActionToastPayload {
  const ActionToastPayload({
    required this.message,
    this.severity = NoticeSeverity.info,
    this.actionLabel,
    this.onAction,
    this.duration = const Duration(milliseconds: 3500),
  });

  final String message;
  final NoticeSeverity severity;

  /// 动作按钮标题（如「撤销」）；为 null 时只有提示。
  final String? actionLabel;

  /// 点击动作按钮时执行。
  final VoidCallback? onAction;

  /// 自动消失时间。
  final Duration duration;

  /// 带动作的提示不能被普通提示顶掉。
  bool get isActionable => actionLabel != null;
}

/// 全局提示中心 —— 队列、去重、撤销退路。
///
/// 行为对齐 iOS 版 `ActionToastCenter.swift`：
/// - 普通消息去重；带动作的消息不参与去重（避免丢掉另一条撤销闭包）；
/// - 当前是带动作的提示时，新消息排队，等它消失后再显示（防止异步消息顶掉撤销条）；
/// - 当前是普通消息时，新消息直接替换，保持「最新一条」的即时反馈；
/// - 队列上限 [maxPending]，满了优先丢普通消息。
///
/// 纯状态管理、可单测；呈现交给 [showActionToast] 挂到 Overlay 最上层，
/// 因此 sheet / dialog 盖住页面时提示条仍然可见。
class ActionToastCenter extends ChangeNotifier {
  ActionToastCenter({this.maxPending = 3});

  /// 全局单例（[showActionToast] 使用）。
  static final ActionToastCenter shared = ActionToastCenter();

  final int maxPending;

  ActionToastPayload? _current;
  final List<ActionToastPayload> _pending = [];
  Timer? _timer;

  ActionToastPayload? get current => _current;
  int get pendingCount => _pending.length;

  /// 弹一条提示；[duration] 不传时带动作 5 秒、普通 3.5 秒。
  void show(
    String message, {
    NoticeSeverity severity = NoticeSeverity.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    showPayload(
      ActionToastPayload(
        message: message,
        severity: severity,
        actionLabel: actionLabel,
        onAction: onAction,
        duration:
            duration ??
            (actionLabel != null
                ? const Duration(seconds: 5)
                : const Duration(milliseconds: 3500)),
      ),
    );
  }

  /// 带「撤销」动作的提示：破坏性操作的通用退路。
  void showUndoable(
    String message, {
    required VoidCallback onUndo,
    String actionLabel = '撤销',
    Duration duration = const Duration(seconds: 5),
  }) {
    show(
      message,
      actionLabel: actionLabel,
      onAction: onUndo,
      duration: duration,
    );
  }

  /// 把一条 payload 入队 / 呈现。
  void showPayload(ActionToastPayload payload) {
    if (!payload.isActionable) {
      final sameCurrent =
          _current != null &&
          _current!.message == payload.message &&
          _current!.actionLabel == payload.actionLabel;
      final samePending = _pending.any(
        (p) =>
            p.message == payload.message &&
            p.actionLabel == payload.actionLabel,
      );
      if (sameCurrent || samePending) return;
    }

    if (_current == null) {
      _present(payload);
      return;
    }
    if (_current!.isActionable) {
      _pending.add(payload);
      _trimPending();
    } else {
      _present(payload);
    }
  }

  /// 关掉当前提示，继续显示排队的下一条。
  void dismiss() {
    _timer?.cancel();
    _timer = null;
    if (_pending.isEmpty) {
      _current = null;
      notifyListeners();
      return;
    }
    _present(_pending.removeAt(0));
  }

  /// 丢弃全部提示（容器重建时用：闭包可能抓着已失效的数据实例）。
  void reset() {
    _timer?.cancel();
    _timer = null;
    _pending.clear();
    _current = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pending.clear();
    super.dispose();
  }

  void _trimPending() {
    while (_pending.length > maxPending) {
      final idx = _pending.indexWhere((p) => !p.isActionable);
      _pending.removeAt(idx >= 0 ? idx : 0);
    }
  }

  void _present(ActionToastPayload payload) {
    _timer?.cancel();
    _current = payload;
    if (payload.duration > Duration.zero) {
      _timer = Timer(payload.duration, dismiss);
    }
    notifyListeners();
  }
}

/// 全局轻提示胶囊。
///
/// 视觉沿用 [AppNotice] 的语义配色，多一个可选动作按钮（最小 44pt 触控区）。
class ActionToast extends StatelessWidget {
  const ActionToast({
    super.key,
    required this.payload,
    required this.onDismiss,
  });

  final ActionToastPayload payload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      final hc = ios26HighContrastOf(context);
      final accent = switch (payload.severity) {
        NoticeSeverity.success => Ios26Colors.successAccent(
          isDark: tokens.isDark,
          highContrast: hc,
        ),
        NoticeSeverity.error => Ios26Colors.destructiveText(
          isDark: tokens.isDark,
          highContrast: hc,
        ),
        NoticeSeverity.warning => Ios26Colors.warningAccent(
          isDark: tokens.isDark,
          highContrast: hc,
        ),
        NoticeSeverity.info => themedAccentTextColor(context),
      };
      return Semantics(
        liveRegion: true,
        container: true,
        child: LiquidGlass(
          borderRadius: tokens.shapes.large,
          tintOpacity: tokens.isDark ? 0.84 : 0.88,
          shadow: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
            child: Row(
              children: [
                Icon(
                  themedIcon(context, payload.severity.icon),
                  size: 20,
                  color: accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    payload.message,
                    style: tokens.textTheme.bodyMedium?.copyWith(
                      color: tokens.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (payload.actionLabel != null)
                  TextButton(
                    onPressed: () {
                      payload.onAction?.call();
                      onDismiss();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: themedAccentTextColor(context),
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      payload.actionLabel!,
                      style: TextStyle(fontWeight: accessibleFontWeight(context, FontWeight.w600)),
                      // 只有动作确实是「撤销」时才拼撤销前缀，避免误读其它动作。
                      semanticsLabel: payload.actionLabel == strings.undo
                          ? '${strings.undo}: ${payload.message}'
                          : payload.actionLabel,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final fg = payload.severity.foreground(tokens);
    final bg = payload.severity.background(tokens);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: bg,
        borderRadius: tokens.shapes.small,
        child: Padding(
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          child: Row(
            children: [
              Icon(
                themedIcon(context, payload.severity.icon),
                size: 20,
                color: fg,
              ),
              SizedBox(width: themedSpace(context, 8)),
              Expanded(
                child: Text(
                  payload.message,
                  style: tokens.textTheme.bodyMedium?.copyWith(color: fg),
                ),
              ),
              if (payload.actionLabel != null)
                InkWell(
                  onTap: () {
                    payload.onAction?.call();
                    onDismiss();
                  },
                  borderRadius: tokens.shapes.small,
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: themedInsets(
                        context,
                        const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Center(
                        child: Text(
                          payload.actionLabel!,
                          style: tokens.textTheme.labelLarge?.copyWith(
                            color: fg,
                            fontWeight: accessibleFontWeight(context, FontWeight.w600),
                          ),
                          semanticsLabel: '${strings.undo}: ${payload.message}',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 弹一条全局提示，浮在 Overlay 最上层（sheet / dialog 之上）。
void showActionToast(
  BuildContext context, {
  required String message,
  NoticeSeverity severity = NoticeSeverity.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  final center = ActionToastCenter.shared;
  center.show(
    message,
    severity: severity,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: duration,
  );
  _insertOverlayIfNeeded(context, center);
}

/// 弹一条带「撤销」动作的全局提示（默认 5 秒，文案跟随当前语言）。
void showUndoableActionToast(
  BuildContext context,
  String message, {
  required VoidCallback onUndo,
  String? actionLabel,
}) => showActionToast(
  context,
  message: message,
  actionLabel: actionLabel ?? KitStringsScope.of(context).undo,
  onAction: onUndo,
);

/// 弹一条写操作的结果提示，可撤销。
///
/// 文案用的是 [ActionResult.text] —— 和 agent 工具返回给模型的**同一句**
/// （「一份逻辑两处用」）。撤销闭包在数据层（[UndoRegistry]），
/// 这里只负责把令牌接到提示条上：撤销成功后再补一条结果文案。
///
/// 撤销撤不成（令牌过期 / 被清掉）时不弹任何东西 —— 静默失败比
/// 弹一句「撤销失败」更不打扰。
void showUndoableResult(
  BuildContext context,
  ActionResult result,
  UndoRegistry registry,
) {
  final token = result.undoToken;
  if (token == null) {
    showActionToast(context, message: result.text);
    return;
  }
  showUndoableActionToast(
    context,
    result.text,
    onUndo: () async {
      final message = await registry.undo(token);
      if (message == null || !context.mounted) return;
      showActionToast(context, message: message);
    },
  );
}

final _ToastOverlayBinding _binding = _ToastOverlayBinding();

void _insertOverlayIfNeeded(BuildContext context, ActionToastCenter center) {
  final overlay = Overlay.maybeOf(context);
  if (overlay != null) _binding.ensureInserted(overlay, center);
}

class _ToastOverlayBinding {
  OverlayEntry? _entry;
  VoidCallback? _listener;

  void ensureInserted(OverlayState overlay, ActionToastCenter center) {
    if (_entry != null) return;
    _entry = OverlayEntry(builder: (_) => _ActionToastOverlay(center: center));
    overlay.insert(_entry!);
    _listener = () {
      if (center.current != null) return;
      center.removeListener(_listener!);
      final entry = _entry;
      _entry = null;
      // 等退场动画结束再移除入口；退场期间提示条已 IgnorePointer 不拦截点击。
      Future<void>.delayed(
        Ios26Motion.quick + const Duration(milliseconds: 40),
      ).then((_) {
        entry?.remove();
      });
    };
    center.addListener(_listener!);
  }
}

class _ActionToastOverlay extends StatefulWidget {
  const _ActionToastOverlay({required this.center});

  final ActionToastCenter center;

  @override
  State<_ActionToastOverlay> createState() => _ActionToastOverlayState();
}

class _ActionToastOverlayState extends State<_ActionToastOverlay> {
  ActionToastPayload? _last;

  @override
  void initState() {
    super.initState();
    _last = widget.center.current;
    // OverlayEntry 不随外部重建，必须自己监听 center，dismiss 才能可靠触发退场动画。
    widget.center.addListener(_onCenterChanged);
  }

  void _onCenterChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.center.removeListener(_onCenterChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.center.current;
    if (payload != null) _last = payload;
    final visible = payload != null;
    final dissolve = ios26ReducedDissolveDuration(context);
    // HIG Motion：可取消动效，退场期间不能阻挡用户继续操作底层界面。
    final duration = dissolve > Duration.zero
        ? dissolve
        : ios26MotionDuration(
            context,
            Ios26Motion.quick,
            fallback: const Duration(milliseconds: 180),
          );
    // 上滑是位移类：禁位移 / 禁动画时只留淡入淡出，不滑。
    final allowsTransform = motionAllowsTransform(context);
    final slideDuration = allowsTransform ? duration : Duration.zero;

    return Stack(
      children: [
        Positioned(
          left: 16,
          right: 16,
          bottom:
              (KitTheme.of(context).themeStyle == ThemeStyle.ios26 ? 92 : 16) +
              MediaQuery.viewPaddingOf(context).bottom,
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: duration,
              curve: motionCurve(context, Curves.easeOutCubic),
              child: AnimatedSlide(
                offset: visible ? Offset.zero : const Offset(0, 0.15),
                duration: slideDuration,
                curve: ios26Spring(
                  context,
                  Curves.easeOutCubic,
                  spring: Ios26Motion.snappy,
                ),
                child: _last == null
                    ? const SizedBox.shrink()
                    : ActionToast(
                        payload: _last!,
                        onDismiss: widget.center.dismiss,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
