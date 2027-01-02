import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/palettes.dart' show Swiss;
import 'liquid_glass.dart';

/// 项目统一输入框圆角 —— 默认 4（iOS 26 走 12，直角风格走 0，见 [themedControlRadius]）。
BorderRadius textFieldCorner(BuildContext context) => themedControlRadius(
  context,
  BorderRadius.circular(themedRadius(context, 4)),
);

/// 输入框的边框/聚焦色。
///
/// 不同风格规范不同，所以不能全交给 M3 默认值：
/// - 瑞士：聚焦边框是信号红（规范原文 `focus:border-red`）；
/// - 其余：主色。
InputDecoration themedInputDecoration(
  BuildContext context, {
  String? label,
  String? hint,
  String? helper,
  String? error,
  Widget? suffix,
  Widget? prefix,
  bool forceError = false,
}) {
  final tokens = KitTheme.of(context);
  final scheme = tokens.colorScheme;
  final focused = switch (tokens.themeStyle) {
    ThemeStyle.swiss => Swiss.redBlock,
    _ => scheme.primary,
  };
  final corner = textFieldCorner(context);

  if (tokens.themeStyle == ThemeStyle.ios26) {
    // iOS 26 填充式输入框：三级灰填充 `rgba(118,118,128,0.12)`（`tokens.extras.surfaceVariant`），
    // 常态无边框，圆角与 themedControlRadius 统一为 12（同心分组容器内缩圆角）；
    // label 放在框外上方小灰字（iOS 表单标题样式），不浮在框内压字。
    final fill = tokens.extras.surfaceVariant;
    final iosCorner = corner;
    return InputDecoration(
      labelText: null,
      hintText: (hint != null && hint.isNotEmpty) ? hint : null,
      hintStyle: tokens.textTheme.bodyLarge?.copyWith(
        fontWeight: accessibleFontWeight(context, FontWeight.w400),
        color: tokens.colorScheme.onSurfaceVariant,
      ),
      helperText: error == null ? helper : null,
      errorText: error,
      suffixIcon: suffix,
      prefixIcon: prefix,
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: iosCorner,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: iosCorner,
        borderSide: forceError
            ? BorderSide(color: scheme.error)
            : BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: iosCorner,
        borderSide: BorderSide(
          color: forceError ? scheme.error : scheme.primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: iosCorner,
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: iosCorner,
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
    );
  }

  return InputDecoration(
    labelText: (label != null && label.isNotEmpty) ? label : null,
    hintText: (hint != null && hint.isNotEmpty) ? hint : null,
    helperText: error == null ? helper : null,
    errorText: error,
    suffixIcon: suffix,
    prefixIcon: prefix,
    border: OutlineInputBorder(borderRadius: corner),
    enabledBorder: OutlineInputBorder(
      borderRadius: corner,
      borderSide: BorderSide(color: scheme.outline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: corner,
      borderSide: BorderSide(color: focused, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: corner,
      borderSide: BorderSide(color: scheme.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: corner,
      borderSide: BorderSide(color: scheme.error, width: 2),
    ),
  );
}

/// 简单文本输入框 —— M3 OutlinedTextField 等价物。
///
/// 受控组件：`value` 是唯一真相，外部重置 `value` 时输入框会跟着变。
/// （Flutter 的 `TextField` 自己管光标，所以内部同步 controller —— 不这样做的话，
/// 「清空输入框」这类操作只会改外部 state，屏幕上文字不动。）
///
/// [singleLine] = false 时起手 3 行（不是 1 行），否则多行框会先挤成一条再跳高。
/// [helperText] 在有 [isError] 时按错误色显示。
class SimpleTextField extends StatefulWidget {
  const SimpleTextField({
    super.key,
    required this.value,
    required this.onValueChange,
    this.label = '',
    this.hint = '',
    this.singleLine = true,
    this.enabled = true,
    this.isError = false,
    this.helperText,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.contentDescription,
    this.focusNode,
  });

  final String value;
  final ValueChanged<String> onValueChange;
  final String label;
  final String hint;
  final bool singleLine;
  final bool enabled;
  final bool isError;

  /// 辅助说明；[isError] 时改按错误色显示。
  final String? helperText;

  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// 无障碍描述（表单里 label 已足够时可留空）。
  final String? contentDescription;

  final FocusNode? focusNode;

  @override
  State<SimpleTextField> createState() => _SimpleTextFieldState();
}

class _SimpleTextFieldState extends State<SimpleTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(SimpleTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部改了 value 才回灌；输入过程中的 value 变化与 controller 已经一致，不会动光标。
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  bool get _hasHelperText => (widget.helperText ?? '').trim().isNotEmpty;

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final single = widget.singleLine;
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final strings = KitStringsScope.of(context);

    // HIG Text fields：单行非密码输入框有内容时提供尾部一键清除按钮（≥44pt 热区）。
    final Widget? clearSuffix =
        ios26 &&
            single &&
            !widget.obscureText &&
            widget.enabled &&
            _controller.text.isNotEmpty
        ? IconButton(
            onPressed: () {
              _controller.clear();
              widget.onValueChange('');
            },
            tooltip: strings.clear,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            icon: Icon(
              themedIcon(context, Icons.cancel),
              size: 18,
              color: tokens.colorScheme.onSurfaceVariant,
            ),
          )
        : null;

    Widget field = TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      onChanged: widget.onValueChange,
      enabled: widget.enabled,
      obscureText: widget.obscureText,
      keyboardType:
          widget.keyboardType ??
          (single ? TextInputType.text : TextInputType.multiline),
      textInputAction:
          widget.textInputAction ??
          (single ? TextInputAction.done : TextInputAction.newline),
      onSubmitted: widget.onSubmitted,
      minLines: single ? 1 : 3,
      maxLines: single ? 1 : null,
      style: tokens.textTheme.bodyLarge,
      decoration: themedInputDecoration(
        context,
        label: widget.label,
        hint: widget.hint,
        // iOS 26 的辅助/错误文案由外层按标签同一条左对齐线绘制（InputDecoration
        // 自带的 helper/error 会被 contentPadding 缩进 16pt，与标签错位）。
        helper: ios26 ? null : widget.helperText,
        error: ios26
            ? null
            : (widget.isError ? (widget.helperText ?? ' ') : null),
        forceError: ios26 && widget.isError,
        suffix: clearSuffix,
      ),
    );

    if (widget.contentDescription != null) {
      field = Semantics(label: widget.contentDescription, child: field);
    }
    if (ios26 && (widget.label.isNotEmpty || _hasHelperText)) {
      // MergeSemantics 让外置 label / 辅助文案与输入框合并成一个读屏节点。
      return MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.label.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  widget.label,
                  style: tokens.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            field,
            if (_hasHelperText)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Semantics(
                  liveRegion: widget.isError,
                  child: Text(
                    widget.helperText!,
                    style: tokens.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      color: widget.isError
                          ? tokens.colorScheme.error
                          : tokens.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return field;
  }
}

/// 聊天输入条 —— 56 高填充胶囊（surfaceContainerHigh），文字和语音键都在里面。
///
/// 和搜索框同一套视觉语言；**表单里的方框输入框别用它**。
/// [onSubmit] 给了就在键盘上显示「发送」，不给就是普通换行输入。
class ComposerField extends StatefulWidget {
  const ComposerField({
    super.key,
    required this.value,
    required this.onValueChange,
    required this.placeholder,
    required this.onMicTap,
    required this.micContentDescription,
    this.onSubmit,
    this.focusNode,
    this.controller,
    this.inlineSend = true,
    this.busy = false,
    this.onStop,
    this.stopLabel,
    this.allowEmptySend = false,
    this.sendKey,
    this.stopKey,
    this.enabled = true,
    this.showMic = true,
    this.semanticLabel,
    this.leading,
  });

  final String value;
  final ValueChanged<String> onValueChange;
  final String placeholder;
  final VoidCallback onMicTap;

  /// 是否在输入条内部把语音键换成发送键；false 时内部始终保留语音入口，
  /// 发送由外部圆形按钮（如 `ChatComposerBar`）承担。
  final bool inlineSend;

  /// 是否正在生成（流式回复中）。为 true 且给了 [onStop] 时，框内发送位
  /// 原位切为停止钮（同一位置、同一 44pt 热区），点击调用 [onStop]；
  /// 此时 [onSubmit] 不响应（点按与键盘发送动作都停用）。
  final bool busy;

  /// 生成中「停止」回调（配合 [busy]）。
  final VoidCallback? onStop;

  /// 停止钮的无障碍标签 / 工具提示（如「停止生成」）；busy 时未传则不显示钮。
  final String? stopLabel;

  /// 文字为空也允许提交（如附件待发送态：只发附件/默认问题）。
  /// 默认 false 保持既有口径：空文字时框内发送钮隐藏。
  final bool allowEmptySend;

  /// 框内发送钮的 key（便于调用方测试定位）。
  final Key? sendKey;

  /// 框内停止钮的 key（便于调用方测试定位）。
  final Key? stopKey;

  /// false 时输入框禁用（忙碌 / 只读）。
  final bool enabled;

  /// 是否显示内置语音键（没有语音能力时可关掉）。
  final bool showMic;

  /// 读屏描述（可选）。
  final String? semanticLabel;

  /// 输入框前置槽位（如附件 / 导入按钮）：放在文本输入框左侧、与发送/语音键
  /// 同一行；由调用方给完整按钮（含 tooltip / 禁用态）。默认 null 不占位。
  final Widget? leading;

  /// 语音键的无障碍描述（必需，纯图标按钮没有文字标签）。
  final String micContentDescription;

  final VoidCallback? onSubmit;

  /// 外部托管输入内容时传它（发送后要 `clear()` 的场景）。
  /// 不传就用内部 controller，靠 [value] 回灌。
  final TextEditingController? controller;

  final FocusNode? focusNode;

  @override
  State<ComposerField> createState() => _ComposerFieldState();
}

class _ComposerFieldState extends State<ComposerField> {
  late final TextEditingController _own = TextEditingController(
    text: widget.value,
  );

  TextEditingController get _controller => widget.controller ?? _own;

  @override
  void didUpdateWidget(ComposerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部托管 controller 时由调用方负责清空，这里别抢。
    if (widget.controller == null && widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);
    // busy（流式生成中）时提交停用：键盘发送动作与点按都不再触发 onSubmit，
    // 框内原位切停止钮（仅 iOS 26 输入条）。
    final hasSubmit = widget.onSubmit != null && !widget.busy;
    // 禁用态（如流式生成中）：文字与占位提示统一走底座禁用 token 压暗，
    // 让人一眼看出「可见但不可输入」；停止钮由 busy 分支独立渲染，不受影响。
    final disabledColor = themedDisabledContentColor(context);

    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 消息输入条：液态玻璃胶囊 + 单色麦克风图标（主操作留给右侧蓝色发送钮）。
      return LiquidGlass(
        borderRadius: BorderRadius.circular(25),
        blurSigma: 28,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        shadow: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(widget.leading != null ? 6 : 16, 2, 4, 2),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              // 多行输入框撑高时按钮贴底对齐（与 iOS Messages 一致），不悬在中间。
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (widget.leading != null) widget.leading!,
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: widget.focusNode,
                    enabled: widget.enabled,
                    onChanged: widget.onValueChange,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    textInputAction: hasSubmit
                        ? TextInputAction.send
                        : TextInputAction.newline,
                    onSubmitted: hasSubmit ? (_) => widget.onSubmit!() : null,
                    style: tokens.textTheme.bodyLarge?.copyWith(
                      color: widget.enabled
                          ? scheme.onSurface
                          : disabledColor,
                    ),
                    cursorColor: scheme.primary,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      hintText: widget.placeholder,
                      hintStyle: tokens.textTheme.bodyLarge?.copyWith(
                        fontWeight: accessibleFontWeight(
                          context,
                          FontWeight.w400,
                        ),
                        color: widget.enabled
                            ? tokens.colorScheme.onSurfaceVariant
                            : disabledColor,
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (context, value, _) {
                    // 同一框内位置的状态机：生成中 → 停止钮；可发送 → 发送钮；
                    // 空输入且无附件（不可发）→ 隐藏（沿用底座既有口径）；
                    // 无内置语音键时占 8pt 空位。
                    if (widget.busy) {
                      final stopLabel = widget.stopLabel;
                      if (widget.onStop == null || stopLabel == null) {
                        return const SizedBox(width: 8);
                      }
                      return _ComposerActionButton(
                        key: widget.stopKey,
                        icon: Icons.stop,
                        iconSize: 16,
                        label: stopLabel,
                        onTap: widget.onStop,
                      );
                    }
                    final canSend =
                        widget.inlineSend &&
                        hasSubmit &&
                        (widget.allowEmptySend ||
                            value.text.trim().isNotEmpty);
                    if (canSend) {
                      return _ComposerActionButton(
                        key: widget.sendKey,
                        icon: Icons.arrow_upward,
                        iconSize: 18,
                        label: strings.send,
                        onTap: widget.onSubmit,
                      );
                    }
                    if (!widget.showMic) {
                      return const SizedBox(width: 8);
                    }
                    return IconButton(
                      onPressed: widget.enabled ? widget.onMicTap : null,
                      tooltip: widget.micContentDescription,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 44,
                        height: 44,
                      ),
                      icon: Icon(
                        themedIcon(context, Icons.mic_none),
                        size: 20,
                        color: widget.enabled
                            ? scheme.onSurfaceVariant
                            : disabledColor,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: tokens.shapes.extraLarge,
      ),
      padding: themedInsets(
        context,
        EdgeInsets.fromLTRB(widget.leading != null ? 8 : 20, 4, 4, 4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (widget.leading != null) widget.leading!,
          Expanded(
            child: Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(vertical: 12),
              ),
              child: TextField(
                controller: _controller,
                focusNode: widget.focusNode,
                enabled: widget.enabled,
                onChanged: widget.onValueChange,
                minLines: 1,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
                textInputAction: hasSubmit
                    ? TextInputAction.send
                    : TextInputAction.newline,
                onSubmitted: hasSubmit ? (_) => widget.onSubmit!() : null,
                style: tokens.textTheme.bodyLarge?.copyWith(
                  color: widget.enabled ? scheme.onSurface : disabledColor,
                ),
                cursorColor: scheme.primary,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: widget.placeholder,
                  hintStyle: tokens.textTheme.bodyLarge?.copyWith(
                    color: widget.enabled
                        ? scheme.onSurfaceVariant
                        : disabledColor,
                  ),
                ),
              ),
            ),
          ),
          if (widget.showMic)
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                onPressed: widget.enabled ? widget.onMicTap : null,
                tooltip: widget.micContentDescription,
                iconSize: 22,
                color: widget.enabled ? scheme.primary : disabledColor,
                icon: Icon(themedIcon(context, Icons.mic_none)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 输入条框内动作钮（发送 / 停止共用）：44pt 热区 + 32pt 强调色圆钮，
/// 同一位置切换图标与无障碍标签，不改变输入条布局。
class _ComposerActionButton extends StatelessWidget {
  const _ComposerActionButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final double iconSize;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = KitTheme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            // HIG Buttons：自定义发送/停止按钮必须有按压态；iOS 26 关闭水波纹。
            highlightColor: ios26PressHighlightColor(context),
            splashColor: Colors.transparent,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    themedIcon(context, icon),
                    size: iconSize,
                    color: scheme.onPrimary,
                    // 32pt 圆钮内固定视觉尺寸，不随 Dynamic Type 撑爆。
                    applyTextScaling: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
