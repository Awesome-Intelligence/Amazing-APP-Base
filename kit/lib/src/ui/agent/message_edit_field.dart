import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import '../components/buttons.dart';
import '../components/text_fields.dart';

/// 消息原位编辑态组件（编辑用户提问用）：预填原文的多行输入框 +
/// 取消（次要操作） / 提交（主按钮）两个动作。
///
/// 契约：
/// - 初始文本为 [initialText]（进入编辑态由调用方按消息 id 重建本组件）；
/// - 内容为空（去首尾空白）时主按钮禁用（空内容不可提交），由组件内部
///   实时判断并同步到按钮 enabled 与读屏语义；
/// - [onCancel] 原样恢复（组件不自行改写原文，调用方直接退出编辑态）；
/// - [onSave] 回传去首尾空白后的新文本；
/// - 文案（取消 / 主按钮 / 占位提示）由调用方传入本地化文案，组件不写死
///   （如主按钮文案「改好，重新回答」）；
/// - 主按钮是明确的**主操作形态**（[PrimaryButton] 紧凑档：iOS 26 着色胶囊
///   44pt / 其它主题实心主按钮），取消是次要操作（[SmallSecondaryButton]），
///   两者靠样式而不是尺寸区分主次（HIG Buttons）；
/// - 键盘弹起 / 收起（`didChangeMetrics`）或聚焦时把整块编辑区（含主按钮）
///   滚到可见区域上方，不被键盘遮挡；只做这一层的 `ensureVisible`，输入区
///   本身不额外加键盘 padding，避免与外面 Scaffold 的键盘避让双重跳变。
///
/// 样式全部走底座主题 token / 既有输入框与按钮组件：
/// [SimpleTextField]（iOS 26 填充式圆角输入框）+ [SmallSecondaryButton] +
/// [PrimaryButton]。
class KitMessageEditField extends StatefulWidget {
  const KitMessageEditField({
    super.key,
    required this.initialText,
    required this.cancelLabel,
    required this.saveLabel,
    required this.onCancel,
    required this.onSave,
    this.hint = '',
    this.enabled = true,
    this.busy = false,
    this.autofocus = true,
  });

  final String initialText;
  final String cancelLabel;
  final String saveLabel;
  final VoidCallback onCancel;
  final ValueChanged<String> onSave;
  final String hint;

  /// false 时整块不可编辑（如正在流式生成）。
  final bool enabled;

  /// 提交中：输入框与按钮禁用（防止重复提交）。
  final bool busy;

  final bool autofocus;

  /// 取消按钮 Key。
  static const Key cancelKey = ValueKey('message-edit-cancel');

  /// 保存（主按钮）Key。
  static const Key saveKey = ValueKey('message-edit-save');

  /// 输入框 Key。
  static const Key fieldKey = ValueKey('message-edit-field');

  @override
  State<KitMessageEditField> createState() => _KitMessageEditFieldState();
}

class _KitMessageEditFieldState extends State<KitMessageEditField>
    with WidgetsBindingObserver {
  late String _text = widget.initialText;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focusNode.addListener(_handleFocusChange);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusNode.requestFocus();
        _ensureVisible(animated: true);
      });
    }
  }

  @override
  void didChangeMetrics() {
    // 键盘弹起 / 收起：ViewInsets 变化会让可见区收缩，把整块编辑区保持可见。
    _ensureVisible(animated: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus) _ensureVisible(animated: true);
  }

  /// 把整块编辑区（输入框 + 取消/主按钮）滚到滚动视口可见范围内。
  /// 只做最小滚动（keepVisibleAtEnd），已可见时不改变滚动位置。
  void _ensureVisible({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Scrollable.maybeOf(context) == null) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: animated ? const Duration(milliseconds: 180) : Duration.zero,
        curve: Curves.easeOutCubic,
      );
    });
  }

  bool get _canSave =>
      widget.enabled && !widget.busy && _text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final editable = widget.enabled && !widget.busy;
    return Material(
      color: tokens.extras.surfaceVariant,
      borderRadius: tokens.shapes.medium,
      child: Padding(
        padding: themedInsets(
          context,
          const EdgeInsets.fromLTRB(12, 10, 12, 8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SimpleTextField(
              key: KitMessageEditField.fieldKey,
              value: _text,
              onValueChange: (value) {
                if (!mounted) return;
                setState(() => _text = value);
              },
              hint: widget.hint,
              singleLine: false,
              enabled: editable,
              focusNode: _focusNode,
              contentDescription: widget.hint.isEmpty ? null : widget.hint,
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SmallSecondaryButton(
                  key: KitMessageEditField.cancelKey,
                  text: widget.cancelLabel,
                  enabled: !widget.busy,
                  onPressed: widget.onCancel,
                ),
                SizedBox(width: themedSpace(context, 8)),
                PrimaryButton(
                  key: KitMessageEditField.saveKey,
                  text: widget.saveLabel,
                  enabled: _canSave,
                  compact: true,
                  onPressed: _canSave
                      ? () => widget.onSave(_text.trim())
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
